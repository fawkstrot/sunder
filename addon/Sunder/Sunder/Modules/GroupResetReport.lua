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
    self.lines = {"The client could not run Reset All Instances."}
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
  local message, key, dungeon = text
  if not failed then
    local success, localized = matchNotice(text, INSTANCE_RESET_SUCCESS)
    local english = text:match("^([%a%d\128-\255 ':%-]+) was reset%.?$")
      or text:match("^([%a%d\128-\255 ':%-]+) has been reset%.?$")
    if not success and not english then return end
    dungeon = english or localized
    key = dungeon and lower(dungeon)
    if key and self.entry.dungeons[key] then return end
    message = english and (english.." was reset at "..self.stamp..".") or (text.." ("..self.stamp..")")
  end
  if #self.lines >= MAX_NOTICES then self.more = true return end
  self.seen[text] = true
  self.lines[#self.lines + 1] = message
  if key then
    -- Keep the original spelling for the next request. Older entries store true.
    self.entry.dungeons[key] = dungeon
    remember(self)
  end
end

-- Reset All Instances has no dungeon argument. Consider each dungeon this
-- requester actually reset, preferring an exhausted limit, then the longest wait.
local function risk(history, guid, now)
  local buckets = {}
  for _, entry in ipairs(history) do
    if entry.guid == guid then
      for key, value in pairs(entry.dungeons) do
        if value and type(key) == "string" and #key > 0 and #key <= 255 and not key:find("[|%c]") then
          local times = buckets[key] or {}
          buckets[key] = times
          times[#times + 1] = entry.at
          if type(value) == "string" and lower(value) == key then times.label = value end
        end
      end
    end
  end
  local best
  for key, times in pairs(buckets) do
    local count = #times
    if count >= LIMIT - 1 then
      table.sort(times)
      -- At four wait for the oldest. At five or more, wait until fewer than five remain.
      local wait = times[math.max(1, count - LIMIT + 1)] + HOUR - now
      local priority = math.min(count, LIMIT)
      if not best or priority > best.priority or (priority == best.priority and
          (wait > best.wait or (wait == best.wait and key < best.key))) then
        best = {key = key, label = times.label or key:gsub("^%l", string.upper),
          count = count, priority = priority, wait = wait}
      end
    end
  end
  return best
end

function Groups:ResetConfirmation(guid, name, needsLeader, timeout)
  local prefix = name..": "
  local status = (needsLeader and "I need party lead. " or "").."Reset request active for "..timeout.."s."
  local now = math.floor(GetServerTime())
  local history = Core.Whitelist:IsRegional() and self:PruneResetHistory(now)
  local alert = history and risk(history, guid, now)
  if not alert then return prefix..status end

  local count = alert.count > LIMIT and tostring(alert.count) or alert.count.."/"..LIMIT
  local wait = ("%dm %02ds"):format(math.floor(alert.wait / 60), alert.wait % 60)
  local warning = alert.count >= LIMIT and " Re-entry may be blocked." or ""
  local text = prefix..count.." resets tracked for "..alert.label.." this hour."..warning
    .." I recommend waiting about "..wait..". "..status
  if #text <= 255 then return text end
  -- A long translated dungeon name must never cut off the estimate or a character name.
  return prefix..count.." resets this hour. I recommend waiting ~"..wait..". "..status
end

function Report:Summary()
  local prefix = self.name..": "
  local results = self.lines
  if #results == 0 then return prefix.."No instance reset was confirmed." end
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
