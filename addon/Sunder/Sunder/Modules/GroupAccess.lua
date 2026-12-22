local Core = unpack(select(2, ...))
local Groups = Core:GetModule("GroupAccess")
local Access = Core.Whitelist
local pending, cooldown, accepted = nil, 0, nil
local LOGOUT_TIMEOUT, RETURN_TIMEOUT = 60, 300
local CAPTURE_SECONDS, RECONNECT_GRACE = 4, 3

local function public(value)
  return not canaccessvalue or canaccessvalue(value)
end

local function notice(text)
  Core:GetModule("Config"):Print(text)
end

local function party(text)
  local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
  if not send then return false end
  local ok, result = pcall(send, text, "PARTY")
  return ok and result ~= false
end

local function cancel(reason, announce)
  if not pending then return end
  local attempted = pending.attempted
  pending = nil
  local message = (attempted and "Reset report canceled. " or "Reset canceled. ")..reason
  if announce then party(message) end
  notice(message)
end

Access:RegisterPermission("acceptInvite", "Auto-accept group invites", function(key, enabled)
  if not enabled and accepted == key then accepted = nil end
end, "Only outside combat. Other invitations still use the normal prompt.")
Access:RegisterPermission("resetInstances", "Allow requests to reset all instances", function(key, enabled)
  if not enabled and pending and pending.key == key then cancel("Access revoked.") end
end, '“Sunder Reset” in party chat (any case) resets all eligible instances once the requester is offline and you are leader outside an instance. On return they see the reset time and any hourly limit warning. Revoke access to cancel.')

local function invite(name, _, _, _, nativeRealm)
  accepted = nil
  if not public(name) or not public(nativeRealm) or not Access:Allows(name, "acceptInvite") then return end
  if nativeRealm == false and not Access:IsRegional() and not name:find("-", 1, true) then return end
  if InCombatLockdown() or not AcceptGroup then return end
  accepted = Access:Identity(name)
  local ok, result = pcall(AcceptGroup)
  if not ok or result == false then
    accepted = nil
    notice("Could not accept the invite from "..name..".")
  else
    notice("Accepting group invite from "..name..".")
  end
end

-- Party slots can change when leadership transfers. Compare the set of GUIDs.
local function roster(guid)
  if not IsInGroup() or IsInRaid() or
      (LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) then return end
  local count = GetNumGroupMembers()
  if not public(count) or type(count) ~= "number" or count < 2 or count > 5 then return end
  local ids, requester = {}
  for i = 1, count - 1 do
    local unit = "party"..i
    local id = UnitGUID(unit)
    if not public(id) or type(id) ~= "string" or id == "" then return end
    if id == guid then requester = unit end
    ids[i] = id
  end
  if not requester then return end
  table.sort(ids)
  return requester, table.concat(ids, ",")
end

local function blocked()
  if InCombatLockdown() then return "I am in combat." end
  if IsInInstance() then return "I must be outside the instance." end
  if UnitIsDeadOrGhost("player") then return "I must be alive." end
end

local function report(job)
  pending = nil
  local text = job.report:Summary()
  if not party(text) then notice("Could not send the reset report. "..text) end
end

local function timeoutReason(job, online)
  if job.waitedForLeader then
    return "I wasn't party leader when the requester went offline."
  end
  local leader = UnitIsGroupLeader("player")
  if not public(leader) or leader == nil then return "I couldn't confirm party leadership in time." end
  if not leader then return "I wasn't party leader when the request timed out." end
  if online == true then return "The requester was still online after "..LOGOUT_TIMEOUT.." seconds." end
  if online ~= false then return "I couldn't confirm the requester went offline in time." end
  return "The "..LOGOUT_TIMEOUT.."-second window expired."
end

local function advance(job)
  if pending ~= job then return end
  local now = GetTime()
  local unit, signature = roster(job.guid)
  if not unit or signature ~= job.signature or not Access:Allows(job.name, "resetInstances") then
    return cancel("Party or permissions changed.")
  end
  local online = UnitIsConnected(unit)
  if not public(online) then return cancel("Connection status unavailable.") end
  if job.attempted then
    -- The roster can show online while chat is still loading. A brief
    -- reconnect must not consume the only report or trigger another reset.
    if online ~= true then job.onlineSince = nil end
    if not job.onlineSince and now >= job.attempted + RETURN_TIMEOUT then
      return cancel("Requester did not return in time.")
    end
    if online ~= true then return end
    job.onlineSince = job.onlineSince or now
    if now >= job.attempted + CAPTURE_SECONDS and now >= job.onlineSince + RECONNECT_GRACE then
      report(job)
    end
    return
  end
  local reason = blocked()
  if reason then return cancel(reason) end
  if now >= job.deadline then return cancel(timeoutReason(job, online), true) end
  if online ~= false then return end
  local leader = UnitIsGroupLeader("player")
  if not public(leader) or leader == nil then return end
  if not leader then
    -- Remember the blocker for feedback if the requester reconnects before timeout.
    job.waitedForLeader = true
    return
  end
  -- Arm capture first. Native system messages can arrive during the call.
  job.attempted = now
  job.report = Groups:NewResetReport(job.guid, job.name)
  local ok, result = pcall(ResetInstances)
  local issued = ok and result ~= false
  job.report:FinishCall(issued)
  if not issued then notice(job.report:Summary()) end
end

local function tick(job)
  if pending ~= job then return end
  advance(job)
  if pending == job then C_Timer.After(1, function() tick(job) end) end
end

-- Only the local player sees verification failures. Never disclose another
-- member's permissions in party chat or answer arbitrary party messages.
local nextWarning = 0
local function ignored(reason)
  if GetTime() < nextWarning then return end
  nextWarning = GetTime() + 3
  notice("Sunder Reset ignored. "..reason)
end

local function request(text, sender, guid, discord)
  if not public(text) or type(text) ~= "string" or #text > 64
      or not text:lower():match("^%s*sunder%s+reset%s*$") then return end
  if not public(discord) or (discord and (not public(discord.userID) or (discord.userID and discord.userID ~= 0))) then
    return ignored("Requests must come from an in-game party member.")
  end
  if pending then return ignored("A reset request is already active.") end
  if not public(guid) or type(guid) ~= "string" or guid == "" then
    return ignored("The sender's player ID is unavailable.")
  end
  local key, name = Access:Identity(sender)
  if not key then return ignored("The sender's character name is unavailable.") end
  if not Access:Allows(name, "resetInstances") then
    return ignored("Check the reset permission for "..name.." in Whitelist.")
  end
  local unit, signature = roster(guid)
  if not unit then return ignored("The sender could not be verified in a normal party.") end
  if Access:UnitIdentity(unit) ~= key then return ignored("The full roster name does not match "..name..".") end
  local online = UnitIsConnected(unit)
  if not public(online) or online ~= true then return ignored("The sender must be online when requesting a reset.") end
  local now = GetTime()
  if now < cooldown then return ignored("Wait "..math.ceil(cooldown - now).." seconds before retrying.") end
  cooldown = now + 15
  local reason = blocked()
  if not ResetInstances then reason = "This client cannot reset instances."
  elseif not reason and not (UnitIsGroupLeader("player") or UnitIsGroupLeader(unit)) then
    reason = "Make me party leader before requesting a reset."
  end
  if reason then
    local message = "Reset unavailable. "..reason
    if not party(message) then notice(message.." Party chat could not be sent.") end
    return
  end
  if not party(name..": All instances will be reset when you log off. Waiting to see you go offline...") then
    return notice("Reset canceled. Could not send the party confirmation.")
  end
  pending = {guid = guid, signature = signature, name = name, key = key, deadline = now + LOGOUT_TIMEOUT}
  tick(pending)
end

local function capture(text)
  local job = pending
  if job and job.report and GetTime() < job.attempted + CAPTURE_SECONDS and public(text) then
    job.report:Capture(text)
  end
end

local function event(_, kind, ...)
  if kind == "PARTY_INVITE_REQUEST" then return invite(...) end
  if kind == "CHAT_MSG_PARTY" or kind == "CHAT_MSG_PARTY_LEADER" then
    local text, sender = ...
    return request(text, sender, select(12, ...), select(18, ...))
  end
  if kind == "CHAT_MSG_SYSTEM" then return capture(...) end
  if kind == "PLAYER_LOGOUT" then return Groups:PruneResetHistory(GetServerTime()) end
  if kind == "GROUP_JOINED" or kind == "GROUP_LEFT" or kind == "PLAYER_LEAVING_WORLD" then
    if kind == "GROUP_JOINED" and accepted and StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end
    accepted = nil
    return cancel("Group or world changed.")
  end
  if pending then advance(pending) end
end

function Groups:OnEnable()
  self:PruneResetHistory(GetServerTime())
  self.events = self.events or CreateFrame("Frame")
  self.events:SetScript("OnEvent", event)
  for _, kind in ipairs({"PARTY_INVITE_REQUEST", "GROUP_JOINED", "GROUP_LEFT", "GROUP_ROSTER_UPDATE",
      "UNIT_CONNECTION", "PARTY_LEADER_CHANGED", "PLAYER_LEAVING_WORLD", "PLAYER_REGEN_DISABLED",
      "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_SYSTEM", "PLAYER_LOGOUT"}) do
    self.events:RegisterEvent(kind)
  end
end

function Groups:OnDisable()
  self.events:UnregisterAllEvents()
  pending, accepted = nil, nil
end
