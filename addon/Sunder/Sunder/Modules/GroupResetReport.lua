local Core = unpack(select(2, ...))
local Groups = Core:GetModule("GroupAccess")
local Report = {}
Report.__index = Report

-- Forever's November 20, 2026 hotfix sets five resets and entries per
-- dungeon per hour. Only our own confirmed resets are observable here.
local HOUR, LIMIT, MAX_NOTICES = 3600, 5, 12
local MAX_HISTORY = 240 -- At most one request every 15 seconds.
local lower = strlower or string.lower

-- Only completed observations survive a reload. Never save request state,
-- chat lines, party rosters or a pending action in the history.
function Groups:PruneResetHistory(now)
  local char = Core.db.char
  local history = char.groupResetHistory
  if type(history) ~= "table" then return end
  local kept = 0
  for i = math.max(1, #history - MAX_HISTORY + 1), #history do
    local entry = history[i]
    if type(entry) == "table" and type(entry.at) == "number" and entry.at > now - HOUR
        and entry.at <= now and type(entry.guid) == "string" and type(entry.dungeons) == "table" then
      kept = kept + 1
      history[kept] = entry
    end
  end
  for i = #history, kept + 1, -1 do history[i] = nil end
  if kept == 0 then char.groupResetHistory = nil return end
  return history
end

function Groups:NewResetReport(guid, name)
  local at = math.floor(GetServerTime())
  local hour, minute = GetGameTime()
  local stamp
  if hour and hour >= 0 and minute and minute >= 0 then
    stamp = string.format("%02d:%02d:%02d server time", hour, minute, at % 60)
  else
    stamp = string.format("%02d:%02d:%02d UTC", math.floor(at / 3600) % 24, math.floor(at / 60) % 60, at % 60)
  end
  return setmetatable({
    name = name, stamp = stamp,
    entry = {guid = guid, at = at, dungeons = {}}, lines = {}, seen = {},
  }, Report)
end

-- A synchronous notice may precede ResetInstances returning. Publish the
-- observation only after a successful call AND a named success. Additional
-- dungeons belong to the same action, each at most once.
local function remember(self)
  if self.saved or not self.accepted or not next(self.entry.dungeons) or not Core.Whitelist:IsRegional() then return end
  local history = Groups:PruneResetHistory(self.entry.at) or {}
  if #history >= MAX_HISTORY then table.remove(history, 1) end
  history[#history + 1] = self.entry
  Core.db.char.groupResetHistory = history
  self.saved = true
end

function Report:FinishCall(accepted)
  self.accepted = accepted
  if accepted then remember(self)
  else
    self.lines = {{text = "The client could not run Reset All Instances."}}
    self.more = nil
  end
end

local function matchNotice(text, template)
  if not template then return end
  local before, after = template:gsub("%%1%$s", "%%s"):match("^(.-)%%s(.*)$")
  if not before then return text == template end
  if #text > #before + #after and text:sub(1, #before) == before and text:sub(#text - #after + 1) == after then
    return true, text:sub(#before + 1, #text - #after)
  end
end

function Report:Capture(text)
  if self.accepted == false or type(text) ~= "string" or #text > 255 or text:find("[|%c]") or self.seen[text] then return end
  local failed = matchNotice(text, INSTANCE_RESET_FAILED) or matchNotice(text, INSTANCE_RESET_FAILED_OFFLINE)
    or matchNotice(text, INSTANCE_RESET_FAILED_ZONING)
  local message, key = text
  if not failed then
    local success, localized = matchNotice(text, INSTANCE_RESET_SUCCESS)
    local english = text:match("^([%a%d\128-\255 ':%-]+) was reset%.?$")
      or text:match("^([%a%d\128-\255 ':%-]+) has been reset%.?$")
    if not success and not english then return end
    local dungeon = english or localized
    key = dungeon and lower(dungeon)
    if key and self.entry.dungeons[key] then return end
    message = english and (english.." was reset at "..self.stamp..".") or (text.." ("..self.stamp..")")
  end
  if #self.lines >= MAX_NOTICES then self.more = true return end
  self.seen[text] = true
  self.lines[#self.lines + 1] = {text = message, key = key}
  if key then
    self.entry.dungeons[key] = true
    remember(self)
  end
end

local function warning(history, guid, dungeon, now)
  if not history or not dungeon then return "" end
  local times = {}
  for _, entry in ipairs(history) do
    if entry.guid == guid and entry.dungeons[dungeon] then times[#times + 1] = entry.at end
  end
  local count = #times
  if count < LIMIT - 1 then return "" end
  -- More than five observed resets can occur because we cannot see entries.
  -- In that case wait until enough observations expire to fall below five.
  local seconds = times[math.max(1, count - LIMIT + 1)] + HOUR - now
  local wait = string.format("%dm %02ds", math.floor(seconds / 60), seconds % 60)
  if count < LIMIT then
    return (" Near the hourly limit (%d/%d tracked). Oldest reset expires in %s."):format(count, LIMIT, wait)
  end
  local tracked = count == LIMIT and (count.."/"..LIMIT) or (count.." resets")
  return " "..tracked.." tracked in the last hour. Re-entry may be limited for ~"..wait.."."
end

function Report:Summary()
  local prefix = self.name..": "
  if #self.lines == 0 then return prefix.."No instance reset was confirmed." end
  local now = math.floor(GetServerTime())
  local history = self.saved and Groups:PruneResetHistory(now)
  -- Keep the dungeon and its warning together, ahead of routine results
  -- that might otherwise fill the entire party message.
  local results, warnings = {}, 0
  for _, line in ipairs(self.lines) do
    local alert = warning(history, self.entry.guid, line.key, now)
    if alert ~= "" then
      warnings = warnings + 1
      table.insert(results, warnings, line.text..alert)
    else
      results[#results + 1] = line.text
    end
  end
  -- Keep one party message. Drop whole notices, never cut a UTF-8 name.
  local more = " Additional results in the leader's chat."
  local text = prefix..table.concat(results, " ")
  if not self.more and #text <= 255 then return text end
  text = prefix
  for _, result in ipairs(results) do
    local separator = text == prefix and "" or " "
    if #text + #separator + #result + #more <= 255 then
      text = text..separator..result
    end
  end
  if text == prefix then return prefix.."See the leader's chat for reset results." end
  return text..more
end
