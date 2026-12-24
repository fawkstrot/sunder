local _G = _G
local canaccessvalue = _G.canaccessvalue

local Core = unpack(select(2, ...))
local TP = Core:GetModule("TextProcessing")

local EMOTE_PATH = "Interface\\AddOns\\Sunder\\Sunder\\Assets\\Emotes\\"
-- Faces render slightly taller than the message text.
local EMOTE_SCALE = 1.15

-- Smileys typed as their own word. A typed "|" arrives doubled because it starts WoW's text codes.
local SMILEYS = {
  [":)"] = "smile", [":-)"] = "smile",
  [":("] = "sad", [":-("] = "sad",
  [":D"] = "grin", [":-D"] = "grin",
  [";)"] = "wink", [";-)"] = "wink",
  [":P"] = "tongue", [":p"] = "tongue", [":-P"] = "tongue", [":-p"] = "tongue",
  [":O"] = "wow", [":o"] = "wow", [":-O"] = "wow", [":-o"] = "wow",
  [":||"] = "neutral", [":-||"] = "neutral",
  [":/"] = "meh", [":-/"] = "meh",
  ["xD"] = "laugh", ["XD"] = "laugh",
  ["<3"] = "heart",
  ["</3"] = "brokenheart",
  ["D:"] = "horror",
  [":S"] = "confused", [":s"] = "confused", [":-S"] = "confused", [":-s"] = "confused",
  [":*"] = "kiss", [":-*"] = "kiss",
  ["B)"] = "cool", ["B-)"] = "cool",
  [":'("] = "cry",
  [">:("] = "angry", [">:-("] = "angry",
  ["^^"] = "joy", ["^_^"] = "joy",
  ["-_-"] = "unamused",
  ["o.O"] = "wtf", ["O.o"] = "wtf",
  [":3"] = "cat",
  ["T_T"] = "sob",
  [":$"] = "blush",
}

-- Shortcodes such as :smile:, including the common names earlier versions accepted.
local SHORTCODES = {
  angry = "angry", blush = "blush", brokenheart = "brokenheart", broken_heart = "brokenheart", cat = "cat",
  confused = "confused", cool = "cool", sunglasses = "cool", cry = "cry", grin = "grin", heart = "heart",
  horror = "horror", scream = "horror", joy = "joy", kiss = "kiss", laugh = "laugh", meh = "meh",
  neutral = "neutral", rage = "angry", sad = "sad", slight_frown = "sad", smile = "smile", slight_smile = "smile",
  sob = "sob", tongue = "tongue", stuck_out_tongue = "tongue", stuck_out_tongue_closed_eyes = "tongue",
  unamused = "unamused", wink = "wink", wow = "wow", open_mouth = "wow", wtf = "wtf",
}

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local strjoin = strjoin
local strsplit = strsplit
local strfind = strfind
local strlen = strlen
local strsub = strsub
local date = date
-- luacheck: pop

---
--Takes a texture escape string and adjusts its yOffset
local function adjustTextureYOffset(texture)
  -- Texture has 14 parts
  -- path, height, width, offsetX, offsetY,
  -- texWidth, texHeight
  -- leftTex, topTex, rightTex, bottomText,
  -- rColor, gColor, bColor

  -- Strip escape characters
  -- Split into parts
  local parts = {strsplit(':', strsub(texture, 3, -3))}
  local yOffset = Core.db.profile.iconTextureYOffset

  if #parts < 5 then
    -- Pad out ommitted attributes
    for i=1, 5 do
      if parts[i] == nil then
        if i == 3 then
          -- If width is not specified, the width should equal the height
          parts[i] = parts[2]
        else
          parts[i] = '0'
        end
      end
    end
  end

  -- Adjust yOffset by configured amount
  parts[5] = tostring((tonumber(parts[5]) or 0) - yOffset)

  -- Rejoin string and readd escape codes
  return '|T'..strjoin(':', unpack(parts))..'|t'
end


---
-- Gets all inline textures found in the string and adjusts their yOffset
local function textureProcessor(text)
  local cursor = 1
  local origLen = strlen(text)

  local parts = {}

  while cursor <= origLen do
    local mStart, mEnd = strfind(text, '%|T.-%|t', cursor)

    if mStart then
      table.insert(parts, strsub(text, cursor, mStart - 1))
      table.insert(parts, adjustTextureYOffset(strsub(text, mStart, mEnd)))
      cursor = mEnd + 1
    else
      -- No more matches
      table.insert(parts, strsub(text, cursor, origLen))
      cursor = origLen + 1
    end
  end

  return strjoin("", unpack(parts))
end

local emoteMarkupCache = {}

local function toByte(value)
  return math.floor(math.max(0, math.min(1, value)) * 255 + 0.5)
end

-- The Sunder set is drawn in white and tinted gold, or EllesmereUI's accent; the Classic set keeps its own colors.
local function getEmoteMarkup(name)
  local profile = Core.db.profile
  local style = profile.emoteStyle == "classic" and "classic" or "glass"
  local size = math.floor((tonumber(profile.messageFontSize) or 13) * EMOTE_SCALE + 0.5)
  local tint = ""
  if style == "glass" then
    local accent = Core:GetModule("Ellesmere"):GetActiveAccent()
    tint = accent and (":"..toByte(accent.r)..":"..toByte(accent.g)..":"..toByte(accent.b)) or ":223:186:105"
  end
  local key = style..name..size..tint
  if not emoteMarkupCache[key] then
    emoteMarkupCache[key] = "|T"..EMOTE_PATH..style.."_"..name..":"..size..":"..size..":0:0:32:32:0:32:0:32"..tint.."|t"
  end
  return emoteMarkupCache[key]
end

local function emoteWord(word)
  local name = SMILEYS[word]
  if name then return getEmoteMarkup(name) end
  -- Smileys that end a sentence, such as ":)." or "<3!!"
  local smiley, trail = word:match("^(.-)([%.,!%?]+)$")
  name = smiley and SMILEYS[smiley]
  if name then return getEmoteMarkup(name)..trail end
end

local function emoteSegment(segment)
  segment = segment:gsub(":([%l_]+):", function (shortcode)
    local name = SHORTCODES[shortcode]
    return name and getEmoteMarkup(name)
  end)
  return (segment:gsub("%S+", emoteWord))
end

-- Links, textures, atlases, and protected names keep their escape sequences untouched.
local PROTECTED_SEQUENCES = {"|H.-|h.-|h", "|T.-|t", "|A.-|a", "|K.-|k"}

local function findProtectedSequence(text, cursor)
  local firstStart, firstEnd
  for _, pattern in ipairs(PROTECTED_SEQUENCES) do
    local sequenceStart, sequenceEnd = strfind(text, pattern, cursor)
    if sequenceStart and (firstStart == nil or sequenceStart < firstStart) then
      firstStart, firstEnd = sequenceStart, sequenceEnd
    end
  end
  return firstStart, firstEnd
end

local function emojiProcessor(text)
  local parts = {}
  local cursor = 1
  while true do
    local sequenceStart, sequenceEnd = findProtectedSequence(text, cursor)
    if not sequenceStart then
      parts[#parts + 1] = emoteSegment(strsub(text, cursor))
      break
    end
    parts[#parts + 1] = emoteSegment(strsub(text, cursor, sequenceStart - 1))
    parts[#parts + 1] = strsub(text, sequenceStart, sequenceEnd)
    cursor = sequenceEnd + 1
  end
  return table.concat(parts)
end

-- Only decorate ordinary web addresses. Validate again at click time because
-- chat can also contain hyperlinks supplied by another addon.
local function webAddress(url)
  if #url > 2048 or url:find('[^!-~]') or url:find('[|\\<>"\']') then return false end
  local lower = url:lower()
  local address = lower:match("^https?://(.+)$")
  if not address then
    if lower:match("^discord%.gg/[%w_-]+") or lower:match("^discord%.com/invite/[%w_-]+")
      or lower:match("^discordapp%.com/invite/[%w_-]+") then return true end
    if not lower:match("^www%.") then return false end
    address = lower
  end
  local host = address:match("^[^/?#]+")
  if not host then return false end
  local port = host:match(":(%d+)$")
  if port then
    if #port > 5 or tonumber(port) > 65535 or tonumber(port) == 0 then return false end
    host = host:sub(1, -#port-2)
  end
  if #host > 253 or not host:match("^[%w][%w.-]*%.[%w]+$") or host:find("..",1,true) then return false end
  for label in host:gmatch("[^.]+") do
    if #label > 63 or label:match("^%-") or label:match("%-$") then return false end
  end
  return true
end

local WEB_PREFIX = "sunderweb:"
local function webLink(url)
  return "|H"..WEB_PREFIX..url.."|h"..url.."|h"
end

function TP:WebAddressFromLink(link, text)
  if canaccessvalue and (not canaccessvalue(link) or not canaccessvalue(text)) then return end
  if #link > 2048 + #WEB_PREFIX then return end
  local url = link:sub(#WEB_PREFIX+1)
  if not webAddress(url) then return end
  local markup = webLink(url)
  if text == url or text == markup or text == "|cff66ccff"..markup.."|r" then return url end
end

-- A closing bracket may belong to a wiki path or query (such as tags[]).
-- Count just the delimiter at the end, and only for words with such a tail.
local opening = {[")"]="(", ["]"]="[", ["}"]="{"}
local function unmatchedClosers(url, tail)
  local count = 0
  for delimiter in url:gmatch("[%"..opening[tail].."%"..tail.."]") do
    count = count + (delimiter == tail and 1 or -1)
  end
  return count
end

local function webWord(word, addresses)
  if not word:find(".",1,true) then return end
  local prefix, url = word:match("^([%(%[%{<\"']*)(.*)$")
  local last = #url
  local extra
  while last > 0 do
    local tail = url:sub(last,last)
    if opening[tail] then
      extra = extra or {}
      local count = extra[tail] or unmatchedClosers(url, tail)
      if count <= 0 then break end
      extra[tail] = count-1
    elseif not tail:find("[.,!?;:>\"']") then break end
    last = last-1
  end
  local address = url:sub(1,last)
  if webAddress(address) then
    if addresses then
      addresses[#addresses+1] = address
      return
    end
    return prefix.."|cff66ccff"..webLink(address).."|r"..url:sub(last+1)
  end
end

local endings = {H="|h", K="|k", T="|t", A="|a", n="", r="", ["|"]=""}
local function webParts(text, addressesOnly)
  if type(text) ~= "string" or #text > 8192 or not text:find(".",1,true) then return end
  if not (text:find("://",1,true) or text:find("[Ww][Ww][Ww]%.") or text:find("[Dd][Ii][Ss][Cc][Oo][Rr][Dd]")) then return end
  -- Walk complete escape sequences once. Leave malformed/unknown tails alone.
  local parts, cursor, colored = {}, 1, false
  while cursor <= #text do
    local start = text:find("|",cursor,true)
    local plain = text:sub(cursor, start and start-1 or #text)
    if not addressesOnly then
      parts[#parts+1] = colored and plain or plain:gsub("%S+", webWord)
    elseif not colored then
      for word in plain:gmatch("%S+") do webWord(word, parts) end
    end
    if not start then break end
    local tag = text:sub(start+1,start+1)
    local close = endings[tag]
    local stop = close and (close == "" and start or text:find(close,start+2,true))
    if tag == "c" then colored, stop = true, start end
    if tag == "r" then colored = false end
    if stop and tag == "H" then stop = text:find(close,stop+2,true) end
    if not addressesOnly then parts[#parts+1] = text:sub(start, stop and stop+1 or -1) end
    if not stop then break end
    cursor = stop+2
  end
  return parts
end

function TP:DecorateWebLinks(text)
  local parts = webParts(text)
  return parts and table.concat(parts) or text
end

function TP:WebAddresses(text)
  return webParts(text, true)
end

local cachedTimestampRed
local cachedTimestampGreen
local cachedTimestampBlue
local cachedTimestampHex
local cachedBlacklistSource
local cachedBlacklistPhrases = {}

-- Protect typed pipes before matching WoW markup. Escape the prefix too so
-- arbitrary input bytes survive the same one-pass decode as the literal pipes.
local pipeEscapes = { ["\1\1"] = "\1", ["\1\2"] = "|" }

-- Decode the original string once. Filter matching separates icons and
-- ignores protected spans. Display text omits icons and marks protected spans.
local function decodeChatMarkup(text, protected, image)
  local escaped = text:find("||", 1, true)
  if escaped then
    text = text:gsub("\1", "\1\1"):gsub("||", "\1\2")
  end
  text = text:gsub("|K.-|k", protected)
  -- Some item links omit the colon after the quality. Match only at
  -- the native item boundary, before the generic hyperlink pass.
  text = text:gsub("|cnIQ%d(|Hitem:%d[^|]*|h%[[^|]+%]|h|r)", "%1")
  text = text:gsub("|H.-|h(.-)|h", "%1")
  text = text:gsub("|A.-|a", image)
  text = text:gsub("|T.-|t", image)
  text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
  text = text:gsub("|cn[%w_]+:", "")
  text = text:gsub("|r", "")
  if escaped then
    text = text:gsub("\1[\1\2]", pipeEscapes)
  end
  return text
end

function TP:PlainMessageText(text)
  if _G.canaccessvalue and not _G.canaccessvalue(text) or _G.issecretvalue and _G.issecretvalue(text) then
    return "<protected>"
  end
  if type(text) == "string" then return decodeChatMarkup(text, "<protected>", "") end
end

local function normalizeBlacklistText(text)
  return decodeChatMarkup(text, "", " "):lower():gsub("%s+", " "):match("^%s*(.-)%s*$")
end

local function getBlacklistPhrases()
  local source = Core.db.profile.messageBlacklist or ""
  if source == cachedBlacklistSource then
    return cachedBlacklistPhrases
  end

  cachedBlacklistSource = source
  cachedBlacklistPhrases = {}
  for line in source:gmatch("[^\r\n]+") do
    local phrase = normalizeBlacklistText(line)
    if phrase ~= "" then
      cachedBlacklistPhrases[#cachedBlacklistPhrases + 1] = phrase
    end
  end
  return cachedBlacklistPhrases
end

local function getTimestampColorHex(color)
  if (
    cachedTimestampHex and
    cachedTimestampRed == color.r and
    cachedTimestampGreen == color.g and
    cachedTimestampBlue == color.b
  ) then
    return cachedTimestampHex
  end

  local red = math.floor(math.max(0, math.min(1, color.r or 1)) * 255 + 0.5)
  local green = math.floor(math.max(0, math.min(1, color.g or 1)) * 255 + 0.5)
  local blue = math.floor(math.max(0, math.min(1, color.b or 1)) * 255 + 0.5)
  cachedTimestampRed = color.r
  cachedTimestampGreen = color.g
  cachedTimestampBlue = color.b
  cachedTimestampHex = string.format("%02x%02x%02x", red, green, blue)
  return cachedTimestampHex
end

local function timestampProcessor(text, frame, receivedAt, grouped)
  if type(text)~="string" or type(receivedAt)~="number" or receivedAt<=0 then return text end
  local profile=Core.db.profile
  if profile.timestampAllWindows==true and not profile.timestampsEnabled then return text end
  local whisper=profile.whispers
  local all=profile.timestampsEnabled and profile.timestampAllWindows==true
  local isWhisper=whisper and whisper.enabled and frame and (frame.chatType=="WHISPER" or frame.chatType=="BN_WHISPER")
  local whisperOnly=isWhisper and not all
  if whisperOnly and not whisper.timestamps then return text end
  if not whisperOnly then
    local frameName=frame and frame.GetName and frame:GetName()
    if not profile.timestampsEnabled or not all and (not frameName or not profile.timestampFrames or not profile.timestampFrames[frameName])then return text end
  end
  -- Strip only the recognized native prefix, never arbitrary message content.
  local util=_G.ChatFrameUtil
  local nativeFormat=util and util.GetTimestampFormat and util.GetTimestampFormat()
  if nativeFormat then
    local formatDate=_G.TimeUtil and _G.TimeUtil.BetterDate or date
    local prefix=formatDate(nativeFormat,receivedAt)
    if text:sub(1,#prefix)==prefix then text=text:sub(#prefix+1)end
  end
  local format=whisperOnly and whisper.timestampFormat or profile.timestampFormat
  local stamp=date(format,receivedAt)
  local day=date("%Y-%m-%d",receivedAt)
  if not grouped and day~=date("%Y-%m-%d") then stamp=day.." "..stamp end
  if whisperOnly then return "|cff999999"..stamp.."|r "..text end
  -- The all-window option is deliberately subdued even without a color override.
  if not profile.timestampColorEnabled then return (all and "|cff999999"..stamp.."|r" or stamp).." "..text end
  return "|cff"..getTimestampColorHex(profile.timestampColor)..stamp.."|r "..text
end

local function processSafely(processor, text, ...)
  local ok, result = pcall(processor, text, ...)
  if ok and type(result) == "string" then
    return result
  end

  return text
end

function TP:ProcessTextures(text)
  if canaccessvalue and not canaccessvalue(text) then return text end
  if type(text) ~= "string" or not strfind(text, "|T", 1, true) then
    return text
  end
  return processSafely(textureProcessor, text)
end

function TP:IsMessageBlacklisted(text)
  if not Core.db.profile.messageBlacklistEnabled then
    return false
  end
  if canaccessvalue and not canaccessvalue(text) or _G.issecretvalue and _G.issecretvalue(text) then
    return false
  end
  if type(text) ~= "string" or text == "" then
    return false
  end

  local normalized = normalizeBlacklistText(text)
  for _, phrase in ipairs(getBlacklistPhrases()) do
    if normalized:find(phrase, 1, true) then
      return true
    end
  end
  return false
end

-- Sender line IDs come from native chat filters. History may retain a structured
-- sender player-link instead; never infer authorship from message body substrings.
-- Only structured player links and the sender header are eligible; message bodies stay intact.
function TP:SenderDetails(text)
  if type(text)~="string" or canaccessvalue and not canaccessvalue(text) then return end
  local sender=text:match("|Hplayer:([^:|]+)")
  if not sender then
    local plain=text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    while plain:match("^%[[^%]]+%]%s+") do plain=plain:gsub("^%[[^%]]+%]%s+", "",1) end
    local function escape(value)return (value:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1"))end
    for _,key in ipairs({"CHAT_SAY_GET","CHAT_YELL_GET","CHAT_WHISPER_GET","CHAT_WHISPER_INFORM_GET"}) do
      local format=_G[key]
      if type(format)=="string" then
        format=format:gsub("%%1%$s","%%s")
        local first,last=format:find("%%s")
        if first and last<#format and not format:sub(last+1):find("%%s") then
          sender=plain:match("^"..escape(format:sub(1,first-1)).."(.-)"..escape(format:sub(last+1)))
          if sender then break end
        end
      end
    end
    sender=sender or plain:match("^([^:|]+): ")
    if sender then sender=sender:gsub(" whispers$",""):gsub("^To ",""):gsub("^%[(.-)%]$","%1") end
  end
  local wm=Core.Components and Core.Components.WindowManager
  local token=sender and wm and wm:PersonClass(sender)
  return sender,token
end
function TP:ColorPersonNames(text,metadata)
  local wm=Core.Components and Core.Components.WindowManager
  if not wm or not wm.FormatPersonName or type(text)~="string" then return text end
  local sender,token=self:SenderDetails(text)
  if metadata and metadata.sender then sender,token=metadata.sender,metadata.classFile end
  local linked=false
  text=text:gsub("(|Hplayer:([^:|]+)[^|]*|h)(.-)(|h)",function(open,name,label,close)
    linked=true
    return open..wm:FormatPersonName(label,{classFile=(name==sender and token) or wm:PersonClass(name)})..close
  end)
  if not linked and sender then
    local start,finish=text:find(sender,1,true)
    -- Reject matches after the sender/body delimiter or arbitrary body mentions.
    local delimiter=text:find(": ",1,true)
    local target=text:find("[Whisper to ",1,true)==1
    if start and (delimiter and finish<delimiter or target and start==13) then
      text=text:sub(1,start-1)..wm:FormatPersonName(sender,{classFile=token})..text:sub(finish+1)
    end
  end
  return text
end
function TP:RememberChatSender(lineID,guid,sender)
  local wm=Core.Components and Core.Components.WindowManager
  if wm and wm.RememberSender then wm:RememberSender(sender,guid) end
  if canaccessvalue and (not canaccessvalue(lineID) or not canaccessvalue(guid))then return end
  if type(lineID)~="number" or lineID<=0 or not UnitGUID then return end
  self.ownLineIDs=self.ownLineIDs or {};self.ownLineOrder=self.ownLineOrder or {}
  if self.ownLineIDs[lineID]==nil then table.insert(self.ownLineOrder,lineID)end
  self.ownLineIDs[lineID]=guid==UnitGUID("player")
  if #self.ownLineOrder>256 then self.ownLineIDs[table.remove(self.ownLineOrder,1)]=nil end
end
function TP:IsOwnChatLine(text,typeID,lineID)
  if canaccessvalue and (not canaccessvalue(text) or not canaccessvalue(typeID) or not canaccessvalue(lineID))then return false end
  if self.ownLineIDs and lineID and self.ownLineIDs[lineID]~=nil then return self.ownLineIDs[lineID]end
  local supported=false
  for _,kind in ipairs({"WHISPER","WHISPER_INFORM","SAY","YELL","EMOTE","TEXT_EMOTE","GUILD","OFFICER","PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING","INSTANCE_CHAT","INSTANCE_CHAT_LEADER","CHANNEL"})do
    local info=ChatTypeInfo and ChatTypeInfo[kind];if info and info.id==typeID then supported=true;break end
  end
  if not supported or type(text)~="string"then return false end
  local sender=text:match("|Hplayer:([^:|]+)")
  local unitName=_G.UnitNameUnmodified or _G.UnitName
  if not sender or not unitName then return false end
  local name,realm=unitName("player")
  if canaccessvalue and (not canaccessvalue(name) or not canaccessvalue(realm))then return false end
  if type(name)~="string"then return false end
  realm=realm or (GetRealmName and GetRealmName())
  return sender:lower()==name:lower() or type(realm)=="string" and sender:lower()==(name.."-"..realm):lower()
end
function TP:WhisperReplyStyle(frame,typeID,outgoing,text,lineID)
  local cfg=Core.db.profile.whispers
  if not cfg or not cfg.enabled or cfg.distinguishReplies==false or not frame then return end
  if canaccessvalue and not canaccessvalue(typeID)then return end
  local info=_G.ChatTypeInfo
  if not outgoing and info and (frame.chatType=="WHISPER" or frame.chatType=="BN_WHISPER") then
    outgoing=(info.WHISPER_INFORM and typeID==info.WHISPER_INFORM.id) or (info.BN_WHISPER_INFORM and typeID==info.BN_WHISPER_INFORM.id)
  end
  outgoing=outgoing or self:IsOwnChatLine(text,typeID,lineID)
  if not outgoing then return end
  local color=cfg.replyColor or {0.70,0.73,0.78}
  return color[1],color[2],color[3]
end
function TP:RememberBattleNetSender(lineID,accountID,guid)
  if canaccessvalue and (not canaccessvalue(lineID) or not canaccessvalue(accountID)) then return end
  if type(lineID)~="number" or lineID<=0 then return end
  self.battleNetSenders=self.battleNetSenders or {}
  self.battleNetSenderOrder=self.battleNetSenderOrder or {}
  if self.battleNetSenders[lineID] then return end

  local whispers=Core:GetModule("Whispers")
  local name,_,key=whispers:BattleNetCharacterName(accountID,guid)
  self.battleNetSenders[lineID]={accountID=accountID,name=name,key=key}
  table.insert(self.battleNetSenderOrder,lineID)
  if #self.battleNetSenderOrder>256 then
    self.battleNetSenders[table.remove(self.battleNetSenderOrder,1)]=nil
  end
end

function TP:BattleNetReceiptName(sender,lineID,accountID)
  if canaccessvalue and (not canaccessvalue(sender) or not canaccessvalue(lineID) or not canaccessvalue(accountID)) then return end
  if type(sender)~="string" or not self.battleNetSenders then return end
  local payload=sender:match("|HBNplayer:(.-)|h")
  local id=payload and (payload:match("^[^:]*:(%d+):") or payload:match("^[^:]*:(%d+)$"))
  local linked=payload and tonumber(payload:match("^[^:]*:%d+:(%d+):"))
  if lineID==nil then lineID=linked end
  if type(lineID)~="number" then return end
  local observed=self.battleNetSenders[lineID]
  if not observed or not observed.name then return end
  if accountID and accountID~=observed.accountID then return end
  if tonumber(id)==observed.accountID then
    if linked and linked~=lineID then return end
    return observed.name,observed.key,observed.accountID
  end
end

-- Forever passes two history IDs before the event and SafePack payload.
-- Neither history ID is a line number. Require event, sender and line to agree.
function TP:NativeBattleNetReceipt(sender,event,args)
  if canaccessvalue and (not canaccessvalue(event) or not canaccessvalue(args)) then return end
  if event==nil and args==nil then return self:BattleNetReceiptName(sender) end
  if event~="CHAT_MSG_BN_WHISPER" or type(args)~="table" or (canaccesstable and not canaccesstable(args)) then return end
  local lineID,accountID=args[11],args[13]
  if canaccessvalue and (not canaccessvalue(lineID) or not canaccessvalue(accountID)) then return end
  if type(lineID)=="number" and type(accountID)=="number" then
    return self:BattleNetReceiptName(sender,lineID,accountID)
  end
end

function TP:OnEnable()
  local util=_G.ChatFrameUtil
  local add=util and util.AddMessageEventFilter or _G.ChatFrame_AddMessageEventFilter
  if not add or self.senderFilter then return end
  self.senderFilter=function(_,event,...)
    if event=="CHAT_MSG_BN_WHISPER" then
      self:RememberBattleNetSender(select(11,...),select(13,...),select(12,...))
      return
    end
    local sender=select(2,...)
    if event=="CHAT_MSG_WHISPER_INFORM" then sender=nil end
    self:RememberChatSender(select(11,...),select(12,...),sender)
  end
  for _,kind in ipairs({"WHISPER","WHISPER_INFORM","BN_WHISPER","SAY","YELL","EMOTE","TEXT_EMOTE","GUILD","OFFICER","PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING","INSTANCE_CHAT","INSTANCE_CHAT_LEADER","CHANNEL"})do
    add("CHAT_MSG_"..kind,self.senderFilter)
  end
end

local guildTypes={"GUILD","OFFICER"}
local groupTypes={"PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING","INSTANCE_CHAT","INSTANCE_CHAT_LEADER"}
local roomLabels={
  GUILD="Guild",OFFICER="Officer",PARTY="Party",PARTY_LEADER="Party Leader",
  RAID="Raid",RAID_LEADER="Raid Leader",RAID_WARNING="Raid Warning",
  INSTANCE_CHAT="Instance",INSTANCE_CHAT_LEADER="Instance Leader",
}

-- Presentation only: native/history text and player/item hyperlink payloads stay intact.
function TP:CompactMessageLabels(text,frame,typeID,own,lineID,metadata)
  if type(text)~="string" or not frame or canaccessvalue and (not canaccessvalue(text) or not canaccessvalue(typeID))then return text end
  local function escape(value)return (value:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1"))end
  local function split(format)
    if type(format)~="string"then return end
    format=format:gsub("%%1%$s","%%s")
    local first,last=format:find("%%s")
    if not first then return end
    local prefix,suffix=format:sub(1,first-1),format:sub(last+1)
    if suffix=="" or suffix:find("%%s")then return end
    local sender,body=text:match("^"..escape(prefix).."(.-)"..escape(suffix).."(.*)$")
    return sender,body,suffix
  end
  local whisper=frame.chatType=="WHISPER" or frame.chatType=="BN_WHISPER"
  if whisper then
    local info=ChatTypeInfo or {}
    local outgoing=own==true or info.WHISPER_INFORM and typeID==info.WHISPER_INFORM.id or info.BN_WHISPER_INFORM and typeID==info.BN_WHISPER_INFORM.id
    local format=outgoing and (_G.CHAT_WHISPER_INFORM_GET or "To %s: ") or (_G.CHAT_WHISPER_GET or "%s whispers: ")
    if frame.chatType=="BN_WHISPER"then format=outgoing and (_G.CHAT_BN_WHISPER_INFORM_GET or format) or (_G.CHAT_BN_WHISPER_GET or format)end
    local sender,body=split(format)
    if not sender then return text end
    if outgoing then return body end
    if frame.chatType=="BN_WHISPER" then
      local character=metadata and metadata.battleNetCharacter or self:BattleNetReceiptName(sender,lineID)
      if (not canaccessvalue or canaccessvalue(character)) and type(character)=="string" and character~="" and not character:find("|",1,true) then
        local count
        sender,count=sender:gsub("(|HBNplayer:.-|h).-|h",function(open)
          return open..character.."|h"
        end,1)
        -- Saved BN hyperlinks are deliberately stripped on serialization.
        if count==0 then sender=character end
      end
    end
    -- Remove display brackets only; clickable identity and class color survive.
    sender=sender:gsub("|h%[","|h"):gsub("%]|h","|h"):gsub("^%[(.-)%]$","%1")
    return sender..": "..body
  end
  local manager=Core.Components and Core.Components.WindowManager
  local room=manager and manager:GetChatRoom(frame)
  if not room or not typeID then return text end
  local kinds=room.roomId=="guild" and guildTypes or room.roomId=="party" and groupTypes
  if not kinds then return text end
  for _,kind in ipairs(kinds) do
    local info=ChatTypeInfo and ChatTypeInfo[kind]
    if info and info.id==typeID then
      local subgroup=room.raid and (kind=="PARTY" or kind=="PARTY_LEADER")
      -- Match only a leading channel. A plain sender can quote player and
      -- channel links in the body. Older lines can retain a native clock.
      local stamp=text:match("^%[%d%d?:%d%d[%d:]*%s*[aApP]?[mM]?%]%s*") or ""
      text=text:sub(#stamp+1)
      local lead=text:match("^%s*|c%x%x%x%x%x%x%x%x%s*") or text:match("^%s*")
      local rest=text:sub(#lead+1)
      local link,tail=rest:match("^(|Hchannel:[^|]-|h).-|h(.*)$")
      if not link then
        local label,after=rest:match("^%[([^%]]+)%](.*)$")
        if label and (label==roomLabels[kind] or label==_G["CHAT_MSG_"..kind] or label==_G[kind]
          or kind=="PARTY_LEADER" and label=="Party") then
          tail=after
        end
      end
      if tail then
        if subgroup then
          local tag=link and link.."[Party]|h" or "[Party]"
          return stamp..lead..tag..tail
        end
        tail=tail:gsub("^%s+","")
        if tail:find("|Hplayer:",1,true) or tail:find("|HBNplayer:",1,true) then tail=tail:gsub("^|r%s+","|r") end
        return stamp..lead..tail
      end
      local sender,body,suffix=split(_G["CHAT_"..kind.."_GET"])
      return stamp..(subgroup and "[Party] " or "")..(sender and sender..suffix..body or text)
    end
  end
  return text
end

function TP:ProcessText(text, frame, receivedAt, typeID, lineID, own, grouped, metadata)
  -- Retail can supply protected text. Pass it directly to the native FontString without parsing it.
  if canaccessvalue and not canaccessvalue(text) then return text, text end
  local processedText = self:ColorPersonNames(self:CompactMessageLabels(text,frame,typeID,own,lineID,metadata),metadata)
  if frame and (frame.chatType=="WHISPER" or frame.chatType=="BN_WHISPER") and self:WhisperReplyStyle(frame,typeID,own,text,lineID) and Core.db.profile.whispers.replyMarker then
    processedText="› "..processedText
  end
  if Core.db.profile.timestampsEnabled or Core.db.profile.whispers and Core.db.profile.whispers.enabled then
    processedText = processSafely(timestampProcessor, processedText, frame, receivedAt, grouped)
  end
  processedText = self:DecorateWebLinks(processedText)
  if Core.db.profile.emojisEnabled then
    processedText = processSafely(emojiProcessor, processedText)
  end
  return self:ProcessTextures(processedText), text
end
