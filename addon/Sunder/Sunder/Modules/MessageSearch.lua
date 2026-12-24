local Core, _, Utils = unpack(select(2, ...))
local ChatCopy = Core:GetModule("ChatCopy")
local TextProcessing = Core:GetModule("TextProcessing")

local SEARCH_BATCH_SIZE = 200
local SEARCH_DEBOUNCE = 0.15
local MAX_PAGE_SIZE = 200

local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and (not issecretvalue or not issecretvalue(value))
end

local function readNumber(value)
  if readable(value) and type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
end

local function readString(value)
  if readable(value) and type(value) == "string" and not value:find("|K", 1, true) then return value end
end

local function plainText(value)
  local text = readString(value)
  if text then return ChatCopy.PlainMessageText(text) end
end

local function searchTerms(query)
  local terms, seen = {}, {}
  local position = 1
  while position <= #query do
    local first = query:find("%S", position)
    if not first then break end
    local quoted = query:sub(first, first) == '"'
    local close = quoted and (query:find('"', first + 1, true) or #query + 1)
    local last = close or (query:find("%s", first) or (#query + 1)) - 1
    local term = (quoted and query:sub(first + 1, last - 1) or query:sub(first, last)):match("^%s*(.-)%s*$")
    if term ~= "" and not seen[term] then
      terms[#terms + 1] = term
      seen[term] = true
    end
    position = last + 1
  end
  return terms
end

local function matchTerms(text, terms, ranges)
  if #terms == 0 then return true end
  local lower = text:lower()
  for _, term in ipairs(terms) do
    local first, last = lower:find(term, 1, true)
    if not first then return false end
    if ranges then ranges[#ranges + 1] = {first, last} end
  end
  return true
end

local function matchRanges(text, terms)
  local ranges = {}
  matchTerms(text, terms, ranges)
  table.sort(ranges, function(a, b) return a[1] < b[1] end)
  local merged = {}
  for _, range in ipairs(ranges) do
    local previous = merged[#merged]
    if previous and range[1] <= previous[2] + 1 then
      previous[2] = math.max(previous[2], range[2])
    else
      merged[#merged + 1] = range
    end
  end
  return merged
end

-- Journal character keys include the home realm even for same-realm whispers.
local function characterKey(name)
  name = name:lower()
  local realm = GetRealmName and GetRealmName()
  if realm and not name:find("-", 1, true) then
    return name.."-"..realm:lower():gsub("%s", "")
  end
  return name
end

local function peerKey(peer)
  local name = peer and peer:match("^WHISPER:(.+)$")
  -- Forever also saved "name-" when GetRealmName returned an empty string.
  return name and "WHISPER:"..characterKey((name:gsub("%-$", ""))) or peer
end

local roomChannels = {Party=true, Raid=true, Guild=true, ["Party leader"]=true,
  ["Raid leader"]=true, ["Instance chat"]=true, ["Instance chat leader"]=true}

-- Match the two writers' envelope formats. Leave message bodies byte-for-byte
-- intact, including brackets, direction-like text and capitalization.
local function journalMirrorKey(hit, text)
  if not hit.receipt then return end
  local source = hit.source
  local peer = source.peer or (source.isJournal and readString(hit.line.peer))
  local channel, rest = text:match("^%[([^%]]+)%] (.*)$")
  local context, body
  if peer then
    local direction
    if source.isJournal and (channel == "Whisper" or channel == "Bn whisper") then
      body = rest:match("^[^:]+: (.*)$")
      direction = "in"
    elseif source.isJournal and channel and channel:match("^Whisper to .+$") then
      body, direction = rest, "out"
    elseif source.peer then
      body = text:match("^%[[^%]]+%] whispers: (.*)$")
      direction = "in"
      if not body then
        body = text:match("^To %[[^%]]+%]: (.*)$")
        direction = "out"
      end
    end
    if body then context = peerKey(peer).."|"..direction end
  elseif (source.isJournal or source.room) and roomChannels[channel] then
    local sender
    if source.isJournal then sender, body = rest:match("^([^:]+): (.*)$")
    else sender, body = rest:match("^%[([^%]]+)%]: (.*)$") end
    if sender then context = channel.."|"..characterKey(sender) end
  end
  if context then return string.format("%.17g", hit.receipt).."\031"..context.."\031"..body end
end

local function buildSources(request)
  local sources, seen = {}, {}
  local function addSaved(label, record, key, context)
    local lines = type(record) == "table" and record.lines
    if type(lines) ~= "table" or seen[lines] then return end
    seen[lines] = true
    local source = {label = plainText(label) or "Saved history", key = key, context = context,
      record = record, lines = lines, count = #lines}
    sources[#sources + 1] = source
    return source
  end
  local function addNative(label, frame, key, context)
    if not frame or not frame.GetNumMessages or not frame.GetMessageInfo then return end
    local target = frame.chatTarget
    if frame.isTemporary and (not frame.inUse or not readable(target)) then return end
    local source = {label = plainText(label) or "Chat", key = key, context = context, native = frame,
      count = frame:GetNumMessages() or 0, temporary = frame.isTemporary, target = target, kind = frame.chatType}
    for _, name in ipairs({"GuildChat", "PartyChat"}) do
      local owner = Core:GetModule(name, true)
      if owner and owner.frame == frame and owner.currentGuild then
        source.owner, source.session = owner, owner.currentGuild
      end
    end
    sources[#sources + 1] = source
  end
  local function groupContext(record)
    local key = type(record) == "table" and readString(record.key)
    if key and key ~= "" then return "group:"..key end
  end

  if request.scope == "window" then
    local context = request.archive and "window" or nil
    addNative(request.label, request.frame, "1", context)
    local source = addSaved(request.label, request.archive, "2", context)
    if source then source.archiveKey = request.archiveKey end
  elseif request.scope == "archive" then
    local source = addSaved(request.label, request.archive, "archive")
    if source then source.archiveKey = request.archiveKey end
  else
    local character = Core.db.char or {}
    local journal = addSaved("Conversation log", SunderConversationLog, "1")
    if journal then journal.isJournal = true end
    for key, record in pairs(character.whisperArchive or {}) do
      if type(record) == "table" then
        local target = plainText(record.displayName) or plainText(record.target) or plainText(record.battleTag) or "Unknown"
        local identity = readString(key)
        local context = identity and identity:match("^[A-Z_]+:.+$") and "peer:"..identity
        local source = addSaved("Whisper: "..target, record, "2"..tostring(key), context)
        if source then source.peer, source.archiveKey = context and identity, key end
      end
    end
    local function addRoom(label, record, key, field, index)
      local context = field ~= "guildRoomHistory" and groupContext(record) or nil
      local source = addSaved(label, record, key, context)
      if source then
        source.room, source.session = field, record.key
        source.archiveIndex = index
        if index then source.archiveSize = #character[field] end
      end
    end
    addRoom("Guild", character.guildRoomHistory, "3", "guildRoomHistory")
    addRoom("Current group", character.partyRoomHistory, "4", "partyRoomHistory")
    for index, record in ipairs(character.partyRoomArchive or {}) do
      addRoom("Previous group", record, "5"..string.format("%09d", index), "partyRoomArchive", index)
    end
    addNative("Combat Log (this session)", ChatFrame2, "6")
  end
  return sources
end

local function readHit(source, index, terms)
  local line, text, red, green, blue, receipt, person, count
  local typeID, accessID, lineID
  if source.native then
    local target = source.native.chatTarget
    if source.temporary and (not source.native.inUse or not readable(target)
      or target ~= source.target or source.native.chatType ~= source.kind) then return end
    count = source.native:GetNumMessages()
    if index > count then return end
    text, red, green, blue, typeID, accessID, lineID = source.native:GetMessageInfo(index)
  else
    line = source.lines[index]
    if type(line) ~= "table" then return end
    text = line[1]
  end
  local plain = plainText(text)
  if not plain or plain == "" or not matchTerms(plain, terms)
    or TextProcessing:IsMessageBlacklisted(text) then return end
  if source.native then
    if Utils.frameReceipt then receipt = Utils.frameReceipt(source.native, index, count, text) end
    if source.native.GetPersonInfo then person = source.native:GetPersonInfo(index) end
    if not readable(person) then person = nil end
    if not person and Utils.framePerson then person = Utils.framePerson(source.native, index, count, text) end
    if not readable(person) then person = nil end
  else
    receipt = line.receivedAt
  end
  receipt = readNumber(receipt)
  if receipt and (receipt <= 0 or receipt >= 32503680000) then receipt = nil end
  -- Saved records can be referenced directly. Keep a snapshot of native hits,
  -- since their indices can change as Blizzard receives or clears messages.
  local hit = {source = source, index = index, receipt = receipt, line = line}
  if source.native then
    hit.text = plain
    hit.red, hit.green, hit.blue = readNumber(red), readNumber(green), readNumber(blue)
    hit.person = person
    hit.typeID, hit.accessID, hit.lineID = readNumber(typeID), readNumber(accessID), readNumber(lineID)
    if hit.lineID and hit.lineID <= 0 then hit.lineID = nil end
    local buffer = source.native.historyBuffer
    local entry = buffer and buffer:GetEntryAtIndex(count - index + 1)
    if readable(entry) and type(entry) == "table" then hit.entry = entry end
  end
  return hit, plain
end

-- A mirror is only provable for exact dated messages with a common origin.
-- Keep the maximum occurrence count across copies, so repeated messages from
-- the same source survive even when one mirror has only a partial overlap.
local function isNewOccurrence(seen, hit, text)
  if not hit.receipt then return true end
  local source = hit.source
  local context = source.context
  if source.isJournal then
    local peer = readString(hit.line.peer)
    if peer and peer:match("^[A-Z_]+:.+$") then context = "peer:"..peer end
  end
  if not context then return true end

  local matches = seen[context]
  if not matches then
    matches = {}
    seen[context] = matches
  end
  local key = string.format("%.17g", hit.receipt).."\031"..text
  local match = matches[key]
  if not match then
    matches[key] = {source = source, count = 1, maximum = 1}
    return true
  end
  if match.source ~= source then
    match.source = source
    match.count = 0
  end
  match.count = match.count + 1
  if match.count <= match.maximum then return false end
  match.maximum = match.count
  return true
end

local function isNewer(a, b)
  local aReceipt, bReceipt = a.receipt or 0, b.receipt or 0
  if aReceipt ~= bReceipt then return aReceipt > bReceipt end
  if a.source.key ~= b.source.key then return a.source.key < b.source.key end
  return a.index > b.index
end

local function pushHit(heap, hit)
  local index = #heap + 1
  while index > 1 do
    local parent = math.floor(index / 2)
    if not isNewer(hit, heap[parent]) then break end
    heap[index] = heap[parent]
    index = parent
  end
  heap[index] = hit
end

local function popHit(heap)
  local hit = heap[1]
  local last = table.remove(heap)
  if #heap == 0 then return hit end
  local index = 1
  while index * 2 <= #heap do
    local child = index * 2
    if heap[child + 1] and isNewer(heap[child + 1], heap[child]) then child = child + 1 end
    if not isNewer(heap[child], last) then break end
    heap[index] = heap[child]
    index = child
  end
  heap[index] = last
  return hit
end

local function resultFor(hit, terms)
  local line = hit.line
  local text = hit.text or plainText(line[1]) or ""
  local person = hit.person or line
  if not readable(person) or type(person) ~= "table" then person = nil end
  local label = hit.source.label
  if hit.source.isJournal then
    local channel = text:match("^%[([^%[%]]+)%]")
    if channel and #channel <= 100 then label = channel end
  end
  return {
    text = text, label = label, receivedAt = hit.receipt, matches = matchRanges(text, terms),
    sender = person and readString(person.sender), classFile = person and readString(person.classFile),
    red = hit.red or line and readNumber(line[2]),
    green = hit.green or line and readNumber(line[3]),
    blue = hit.blue or line and readNumber(line[4]),
  }
end

function ChatCopy:CancelSearch()
  self.messageSearch = nil
end

-- A mixed journal can interleave many peers. Never infer private identity
-- from a sender label, or let an unkeyed whisper collect other whispers.
local function journalConversation(hit, text)
  local peer = readString(hit.line.peer)
  if peer and peer:match("^[A-Z_]+:.+$") then return "peer:"..peer end
  if not readable(hit.line.peer) or hit.line.peer then return end
  local channel = text:match("^%[([^%[%]]+)%] ")
  if not channel or channel == "Afk" or channel == "Dnd" or channel:lower():find("whisper", 1, true) then return end
  -- These headings carry no group, guild, club or specific channel identity.
  if channel == "Group" or roomChannels[channel] or channel == "Officer" or channel == "Channel"
    or channel == "Communities channel" or channel == "Raid warning"
    or channel:match("^Battleground") or channel == "Bn conversation" then return end
  return "channel:"..channel
end

local function needsNativePeer(hit)
  if hit.source.temporary or hit.source.owner or (hit.accessID and hit.accessID > 0) then return false end
  for _, kind in ipairs({"WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM", "AFK", "DND", "CHANNEL",
    "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER",
    "BATTLEGROUND", "BATTLEGROUND_LEADER", "GUILD", "OFFICER", "COMMUNITIES_CHANNEL", "BN_CONVERSATION"}) do
    local info = ChatTypeInfo and ChatTypeInfo[kind]
    if info and info.id == hit.typeID then return true end
  end
  return false
end

local function currentSource(source)
  if source.native then
    return not source.owner or (source.owner.frame == source.native and source.owner.currentGuild == source.session)
  end
  if source.record.lines ~= source.lines then return false end
  if source.isJournal then return SunderConversationLog == source.record end
  if source.room then
    local record = Core.db.char and Core.db.char[source.room]
    if source.archiveIndex and record then
      -- PartyHistory prepends new groups. Revalidate in constant time.
      record = record[source.archiveIndex + #record - source.archiveSize]
    end
    return record and record.lines == source.lines and record.key == source.session
  end
  if source.archiveKey then
    local archives = Core.db.char and Core.db.char.whisperArchive
    local archive = archives and archives[source.archiveKey]
    return archive and archive.lines == source.lines
  end
  return true
end

-- Confirm the exact occurrence at its original position. Searching by text
-- or time after eviction could silently select another identical message.
function ChatCopy:MessageContext(result)
  local state = self.messageSearch
  local hit = state and state.pageHits and state.pageHits[result]
  if not hit or not currentSource(hit.source) then return end
  local source, index = hit.source, hit.index
  local empty = {}
  local current, text = readHit(source, index, empty)
  if not current or current.line ~= hit.line or current.receipt ~= hit.receipt or text ~= result.text then return end
  if source.native then
    local anchor = hit.entry or hit.lineID or hit.person
    if not anchor or anchor ~= (current.entry or current.lineID or current.person)
      or current.typeID ~= hit.typeID or current.accessID ~= hit.accessID or current.lineID ~= hit.lineID then return end
  end
  local selected = resultFor(current, state.terms)
  selected.selected = true
  local rows = {selected}
  if source.native and needsNativePeer(hit) then return rows end
  local conversation = source.isJournal and journalConversation(current, text)
  if source.isJournal and not conversation then
    local mirror = hit.mirror
    if not mirror or not currentSource(mirror.source) then return rows end
    local other, body = readHit(mirror.source, mirror.index, empty)
    if not other or other.line ~= mirror.line or journalMirrorKey(other, body) ~= journalMirrorKey(current, text) then
      return rows
    end
    source, index = mirror.source, mirror.index
  end
  local count = source.native and source.native:GetNumMessages() or #source.lines
  for direction = -1, 1, 2 do
    local found = 0
    for distance = 1, math.floor((SEARCH_BATCH_SIZE - 1) / 2) do
      local position = index + direction * distance
      if position < 1 or position > count then break end
      local neighbor, body = readHit(source, position, empty)
      if neighbor and (not conversation or journalConversation(neighbor, body) == conversation)
        and (not source.native or source.temporary
          or (neighbor.typeID == hit.typeID and neighbor.accessID == hit.accessID)) then
        table.insert(rows, direction < 0 and 1 or #rows + 1, resultFor(neighbor, empty))
        found = found + 1
        if found == 2 then break end
      end
    end
  end
  return rows
end

-- Scan in batches, retaining one reference per saved hit rather than one copy
-- of its text. The heap provides deterministic chronological pages without
-- having to sort or rescan the full archive when the user moves between pages.
function ChatCopy:SearchMessages(request, complete)
  local query = (readString(request.query) or ""):lower():match("^%s*(.-)%s*$")
  local page = math.max(1, math.floor(readNumber(request.page) or 1))
  local pageSize = math.max(1, math.min(MAX_PAGE_SIZE, math.floor(readNumber(request.pageSize) or 30)))
  local state = self.messageSearch
  local reuse = state and state.ready and state.page ~= page and state.pageSize == pageSize and state.query == query and state.scope == request.scope
    and state.frame == request.frame and state.archive == request.archive and state.label == request.label
    and state.archiveKey == request.archiveKey
  if not reuse then
    state = {
      query = query, scope = request.scope, frame = request.frame, archive = request.archive,
      archiveKey = request.archiveKey, label = request.label, pageSize = pageSize,
      terms = searchTerms(query), sources = buildSources(request), heap = {}, ordered = {}, count = 0,
    }
    self.messageSearch = state
  end
  local token = {}
  state.token = token
  local function current()
    return self.messageSearch == state and state.token == token
  end

  local function publish()
    if not current() then return end
    local lastPage = math.max(1, math.ceil(state.count / pageSize))
    state.page = math.min(page, lastPage)
    local first = (state.page - 1) * pageSize + 1
    local last = math.min(state.count, state.page * pageSize)
    local limit = math.min(last, #state.ordered + SEARCH_BATCH_SIZE)
    while #state.ordered < limit do state.ordered[#state.ordered + 1] = popHit(state.heap) end
    if #state.ordered < last then
      C_Timer.After(0, publish)
      return
    end
    local results = {}
    state.pageHits = {}
    for index = first, last do
      local hit = state.ordered[index]
      local result = resultFor(hit, state.terms)
      results[#results + 1] = result
      state.pageHits[result] = hit
    end
    complete(results, state.count, state.page)
  end

  if reuse then
    C_Timer.After(0, publish)
    return
  end

  local sourceIndex, index, seen, journalCopies, uniqueRoom = 1, nil, {}, {}, {}
  local function scan()
    if not current() then return end
    local remaining = SEARCH_BATCH_SIZE
    while sourceIndex <= #state.sources and remaining > 0 do
      local source = state.sources[sourceIndex]
      index = index or source.count
      if index > 0 then
        local hit, plain = readHit(source, index, state.terms)
        if hit and isNewOccurrence(seen, hit, plain) then
          local key = journalMirrorKey(hit, plain)
          local copies = key and journalCopies[key] or 0
          if key and source.isJournal then
            journalCopies[key] = copies + 1
            if not readString(hit.line.peer) then uniqueRoom[key] = copies == 0 and hit or nil end
          elseif source.room and uniqueRoom[key] then
            -- A second room occurrence invalidates the first pairing.
            uniqueRoom[key].mirror = copies == 1 and hit or nil
          end
          if key and not source.isJournal and copies > 0 then
            journalCopies[key] = copies - 1
          else
            pushHit(state.heap, hit)
            state.count = state.count + 1
          end
        end
        index = index - 1
      else
        sourceIndex, index = sourceIndex + 1, nil
      end
      remaining = remaining - 1
    end
    if sourceIndex <= #state.sources then
      C_Timer.After(0, scan)
    else
      seen = nil
      state.ready = true
      publish()
    end
  end
  C_Timer.After(SEARCH_DEBOUNCE, scan)
end

function ChatCopy:SearchSaved(query, page, complete)
  self:SearchMessages({scope = "all", query = query, page = page, pageSize = MAX_PAGE_SIZE}, function(results, count, resultPage)
    local lines = {}
    for _, result in ipairs(results) do
      local stamp = result.receivedAt and date("%Y-%m-%d %H:%M", result.receivedAt) or "Date unknown"
      local line = ("["..result.label.." · "..stamp.."] "..result.text):gsub("|", "||")
      if TextProcessing.ColorPersonNames then line = TextProcessing:ColorPersonNames(line, result) end
      lines[#lines + 1] = line
    end
    complete(lines, count, resultPage)
  end)
end
