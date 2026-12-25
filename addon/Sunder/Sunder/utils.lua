local Core, Constants, Utils = unpack(select(2, ...))
local L = Core.Translate or string.format

-- Retail must retain native methods used by the secure chat and Combat Log handlers.
function Utils.hookPresentation(owner, object, method, handler)
  if Constants.ENV ~= "retail" then
    owner:RawHook(object, method, handler, true)
    return
  end

  local original = object[method]
  local updating = false
  owner:SecureHook(object, method, function (...)
    if updating then return end
    updating = true
    local ok, err = pcall(handler, ...)
    updating = false
    if not ok then error(err, 0) end
  end)
  -- Existing styling callbacks use this reference to apply Sunder's final layout or color.
  owner.hooks[object][method] = original
end

local function readable(value)
  return not canaccessvalue or canaccessvalue(value)
end

-- The frame name identifies a native slot, not its player-facing title.
function Utils.chatWindowLabel(frame, preferred)
  if not frame then return Core:Localize("Chat") end
  local key = frame:GetName()
  local slot = key and key:match("^ChatFrame(%d+)$")
  local fallback = slot and L("Chat window %s", slot) or L("Chat window")
  if not readable(preferred) then return fallback end
  if type(preferred) == "string" and preferred:find("%S") then return preferred end
  local tab = key and _G[key.."Tab"]
  local title = tab and tab.Text and tab.Text:GetText()
  if not readable(title) then return fallback end
  if type(title) == "string" and title:find("%S") then return title end
  local name = frame.name
  if readable(name) and type(name) == "string" and name ~= key and name:find("%S") then return name end
  return fallback
end

function Utils.battleNetAccountID(target)
  if not readable(target) then return end
  if type(target)=="number" and target>0 then return target end
  if type(target)~="string" or target=="" or not _G.BNet_GetBNetIDAccount then return end
  local ok,id=pcall(_G.BNet_GetBNetIDAccount,target)
  if ok and readable(id) and type(id)=="number" and id>0 then return id end
end

function Utils.battleNetAccountInfo(id)
  if not id or not C_BattleNet or not C_BattleNet.GetAccountInfoByID then return end
  local ok,info=pcall(C_BattleNet.GetAccountInfoByID,id)
  if ok and readable(info) and type(info)=="table" then return info end
end

-- The native send path resolves a name token through Battle.net autocomplete.
function Utils.battleNetNativeTarget(info)
  if not info then return end
  local id=info.bnetAccountID
  if not readable(id) or type(id)~="number" or id<=0 then return end
  if not _G.BNet_GetBNetIDAccount then return id end
  local name=info.accountName
  if readable(name) and type(name)=="string" and Utils.battleNetAccountID(name)==id then return name end
  local tag=info.battleTag
  if readable(name) and name=="" and readable(tag) and type(tag)=="string" then
    local shortTag=tag:match("^[^#]+")
    if Utils.battleNetAccountID(shortTag)==id then return shortTag end
  end
end

function Utils.battleNetInputTarget(target)
  if not readable(target) then return end
  local named=type(target)=="string" and target~=""
  if named and (target:find("|K",1,true) or not _G.BNet_GetBNetIDAccount) then return target end
  local id=Utils.battleNetAccountID(target)
  if not id then return end
  if not _G.BNet_GetBNetIDAccount then return id end
  local info=Utils.battleNetAccountInfo(id)
  if info and readable(info.bnetAccountID) and info.bnetAccountID==id then
    local native=Utils.battleNetNativeTarget(info)
    if native then return native end
  end
  if named then return target end
end

function Utils.sameWhisperTarget(kind,first,second)
  if not readable(first) or not readable(second) then return false end
  if first==second then return true end
  if kind=="BN_WHISPER" then
    local id=Utils.battleNetAccountID(first)
    return id~=nil and id==Utils.battleNetAccountID(second)
  end
  return type(first)=="string" and type(second)=="string" and first:lower()==second:lower()
end

-- Forever's Guild history ID is reused. Sender attribution needs the chat
-- event's line ID, or the structured sender link when the payload is private.
function Utils.chatLineID(fallback,event,payload)
  if not readable(event) then return end
  if event~="CHAT_MSG_GUILD" then return fallback end
  if not readable(payload) or type(payload)~="table" or (canaccesstable and not canaccesstable(payload)) then return end
  local line=payload[11]
  if readable(line) and type(line)=="number" and line>0 then return line end
end

-- Native buffers may expose either wall time or seconds on the client clock.
-- A backfilled entry's new native timestamp describes replay, not receipt.
function Utils.getMessageReceipt(entry)
  if not readable(entry) or not entry or entry.sunderUndated then return end
  local stamp=entry.serverTime
  if readable(stamp) and type(stamp)=="number" and stamp>0 then return stamp end
  stamp=entry.timestamp
  if readable(stamp) and type(stamp)=="number" and stamp>=0 then
    local age=GetTime()-stamp
    if age>=0 then return GetServerTime()-math.floor(age) end
  end
end

-- Keep the receipt alongside the native position even on clients without a readable historyBuffer.
local frameReceipts=setmetatable({}, {__mode="k"})
function Utils.clearFrameReceipts(frame)
  frameReceipts[frame]=nil
end
function Utils.trackReceipt(frame, value, receipt, oldest, person)
  local count=frame:GetNumMessages()
  if count<1 then return end
  local state=frameReceipts[frame]
  if not state then state={head=0,first=1,lines={}};frameReceipts[frame]=state end
  if not oldest then state.head=state.head+1 end
  local index=oldest and state.head-count+1 or state.head
  state.lines[index]=readable(value) and type(value)=="string" and {value,receipt,person} or nil
  if oldest then state.first=math.min(state.first,index) end
  local first=state.head-count+1
  while state.first<first do state.lines[state.first]=nil;state.first=state.first+1 end
end
function Utils.frameReceipt(frame,index,count,value)
  local state=frameReceipts[frame]
  local item=state and state.lines[state.head-count+index]
  if item and readable(value) and item[1]==value then return item[2] end
  local buffer=frame.historyBuffer
  return Utils.getMessageReceipt(buffer and buffer:GetEntryAtIndex(count-index+1))
end

function Utils.framePerson(frame,index,count,value)
  local state=frameReceipts[frame]
  local item=state and state.lines[state.head-count+index]
  if item and readable(value) and item[1]==value then return item[3] end
end

function Utils.restoreChatLine(frame,line)
  local buffer=frame.historyBuffer
  local before=frame:GetNumMessages()
  local previous=buffer and before>0 and buffer:GetEntryAtIndex(before)
  local window=Core:GetModule("UIManager"):GetChatWindow(frame)
  local smf=window and window.slidingMessageFrame
  local pending=smf and smf.state.incomingScrollbackMessages
  local count=pending and #pending
  frame:BackFillMessage(line[1],line[2],line[3],line[4],line.typeID)
  local receipt=type(line.receivedAt)=="number" and line.receivedAt>0 and line.receivedAt or nil
  local after=frame:GetNumMessages()
  local entry=buffer and after>0 and buffer:GetEntryAtIndex(after)
  if readable(entry) and entry and entry~=previous then
    entry.serverTime=receipt
    entry.sunderUndated=not receipt or nil
  end
  local person
  if after>before or entry and entry~=previous then
    person={sender=line.sender,classFile=line.classFile,battleNetCharacter=line.battleNetCharacter}
    Utils.trackReceipt(frame,line[1],receipt,true,person)
  end
  if pending and #pending>count then
    pending[#pending].receivedAt=receipt
    pending[#pending].sender,pending[#pending].classFile=line.sender,line.classFile
    pending[#pending].battleNetCharacter=line.battleNetCharacter
  end
  return person
end

-- A reminder is advisory and appears at most once per store per login.
local warned={}
local reviewTargets={["Conversation log"]="log",Whispers="whispers",Group="party"}
function Utils.addonLink(action,label)
  local links=_G.LinkUtil
  local native=links and type(links.IsLinkHandlerRegistered)=="function" and links.IsLinkHandlerRegistered("addon")
  return "|cFFFFFF00|H"..(native and "addon" or "garrmission")..":Sunder:"..action.."|h["..label.."]|h|r"
end
function Utils.reviewHistory(link)
  -- A retained or unrelated player link must never choose an arbitrary route.
  for store,target in pairs(reviewTargets) do
    if warned[store] and (link=="addon:Sunder:history:"..target or link=="garrmission:Sunder:history:"..target) then
      if target=="log" then Core.Components.ConversationLog:Open()
      else Core:GetModule("Config"):OpenSettings(target) end
      return
    end
  end
end
function Utils.warnHistorySize(bytes,store,help)
  if bytes<4*1024*1024 or warned[store] or not DEFAULT_CHAT_FRAME then return end
  warned[store]=true
  -- Guild Control walks Blizzard's popup list during world transitions. Keep
  -- automatic notices in chat, including when a store is already large at login.
  local target=reviewTargets[store]
  local review=target and Utils.addonLink("history:"..target,L("Review history")) or L(help)
  DEFAULT_CHAT_FRAME:AddMessage(L("Sunder: %s history is about 4 MiB or larger. %s Recording continues.",L(store),review))
end

-- Extend a durable transcript with a chronologically ordered native window.
-- Only compare its tail. Identical text at different receipt times remains distinct.
function Utils.appendHistoryTail(lines,recent)
  local overlap=math.min(#lines,#recent)
  while overlap>0 do
    local matches=true
    for i=1,overlap do
      local a,b=lines[#lines-overlap+i],recent[i]
      if a[1]~=b[1] or a.typeID~=b.typeID or a.receivedAt~=b.receivedAt then matches=false;break end
    end
    if matches then break end
    overlap=overlap-1
  end
  local bytes=0
  for i=overlap+1,#recent do
    lines[#lines+1]=recent[i]
    bytes=bytes+#recent[i][1]+64
  end
  return bytes
end

-- Utility functions
Utils.super = function (obj)
  return getmetatable(obj).__index
end

---
-- Print to VDT
Utils.print = function (str, t)
  if _G.ViragDevTool_AddData then
    _G.ViragDevTool_AddData(t, str)
  else
    -- Buffer print messages until ViragDevTool loads
    table.insert(Core.printBuffer, {str, t})
  end
end

---
-- Prints Sunder' notification messages
Utils.notify = function (message)
  print("|c00DFBA69Sunder|r: ", message)
end

-- Same release forms as tools/release.py, ordered within each numeric version.
local releaseStage = {alpha = 1, beta = 2, rc = 3}
local function parseVersion(version)
  if type(version) ~= "string" then
    return nil
  end

  local major, minor, patch, suffix = version:match("^(%d+)%.(%d+)%.(%d+)(.*)$")
  if major == nil or (suffix ~= "" and suffix:sub(1, 1) ~= "-") then
    return nil
  end

  local stage, build = suffix:match("^%-(%a+)%.(%d+)$")
  local rank = suffix == "" and 4 or releaseStage[stage] or 0
  return {tonumber(major), tonumber(minor), tonumber(patch), rank, tonumber(build) or 0}
end

---
-- Returns true if version is newer
Utils.versionGreaterThan = function (current, previous)
  local cur = parseVersion(current)
  local prev = parseVersion(previous)

  if cur == nil or prev == nil then
    return tostring(current) ~= tostring(previous)
  end

  for index = 1, #cur do
    if cur[index] ~= prev[index] then return cur[index] > prev[index] end
  end
  return false
end
