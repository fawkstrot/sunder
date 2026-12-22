local Core = unpack(select(2, ...))
local Groups = Core:GetModule("GroupAccess")
local Access = Core.Whitelist
local pending, cooldown, accepted = nil, 0, nil
local suggestion
local INVITE_DIALOG = "GROUP_INVITE_CONFIRMATION"
local replies = {} -- At most one session-only failure per verified party member.
local LOGOUT_TIMEOUT, RETURN_TIMEOUT = 60, 300
local CAPTURE_SECONDS, RECONNECT_GRACE = 4, 3

local function public(value)
  return not canaccessvalue or canaccessvalue(value)
end

local function notice(text)
  Core:GetModule("Config"):Print(text)
end

local function party(text)
  local chat = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
  if not chat then return false end
  local ok, result = pcall(chat, text, "PARTY")
  return ok and result ~= false
end

Access:RegisterPermission("acceptInvite", "Auto-accept group invites", function(key, enabled)
  if not enabled and accepted == key then accepted = nil end
end, "Only outside combat. Other invitations still use the normal prompt.")
Access:RegisterPermission("acceptSuggestions", "Auto-accept party invite suggestions", function(key, enabled)
  if not enabled and suggestion and suggestion.key == key then suggestion = nil end
end, "When you lead a party, invite players this character suggests. Combat and group warnings still require confirmation.")
Access:RegisterPermission("resetInstances", "Allow requests to reset all instances", function(key, enabled)
  if enabled then return end
  if pending and pending.key == key then pending = nil end
  for guid, reply in pairs(replies) do
    if reply.key == key then replies[guid] = nil end
  end
end, '“Sunder Reset” in party chat (any case) resets all eligible instances once the requester is offline and you are leader outside an instance. The first reply includes any hourly warning. The requester sees the result on return. Revoke access to cancel.')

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
  return requester, table.concat(ids, ","), count
end

local function blocked()
  if InCombatLockdown() then return "I am in combat." end
  if IsInInstance() then return "I must be outside the instance." end
  if UnitIsDeadOrGhost("player") then return "I must be alive." end
end

local function leaderStatus(unit)
  local value = UnitIsGroupLeader(unit)
  if public(value) then return value end
end

-- Join requests can also have a referral. Only a member's explicit suggestion
-- can use their grant. Never look up permissions on the proposed player.
local function readSuggestion(dialog, id)
  if InCombatLockdown() or leaderStatus("player") ~= true then return end
  if C_QuestSession and C_QuestSession.HasJoined and C_QuestSession.HasJoined() then return end
  if not dialog:IsShown() or StaticPopup_FindVisible(INVITE_DIALOG) ~= dialog
      or not public(dialog.data) or dialog.data ~= id then return end
  local head = GetNextPendingInviteConfirmation()
  if not public(head) or head ~= id then return end
  local kind, name, target, rolesInvalid, convert = GetInviteConfirmationInfo(id)
  if not public(kind) or kind ~= LE_INVITE_CONFIRMATION_SUGGEST or not Access:Identity(name)
      or not public(target) or type(target) ~= "string" or target == ""
      or not public(rolesInvalid) or rolesInvalid or not public(convert) or convert then return end
  local by, recommender, _, quickJoin = C_PartyInfo.GetInviteReferralInfo(id)
  if not public(quickJoin) or quickJoin ~= false or not public(by) or type(by) ~= "string"
      or by == "" or by == target then return end
  local key = Access:Identity(recommender)
  if not key or not Access:Allows(recommender, "acceptSuggestions") then return end
  local unit, _, count = roster(by)
  if not unit or count >= 5 or Access:UnitIdentity(unit) ~= key then return end
  local connected = UnitIsConnected(unit)
  if not public(connected) or connected ~= true then return end
  local queues = C_PartyInfo.GetInviteConfirmationInvalidQueues(id)
  if not public(queues) or (queues and #queues > 0) then return end
  return key, by, target
end

local function suggestionOpened(_, dialog)
  if not public(dialog.which) or dialog.which ~= INVITE_DIALOG or not LE_INVITE_CONFIRMATION_SUGGEST
      or not RespondToInviteConfirmation or not StaticPopup_Hide or not C_PartyInfo then return end
  local id = dialog.data
  if not public(id) or type(id) ~= "string" or id == "" or (suggestion and suggestion.id == id) then return end
  local ok, key, by, target = pcall(readSuggestion, dialog, id)
  if not ok or not key then return end
  local request = {id = id, dialog = dialog, key = key}
  suggestion = request
  -- PopupOpened fires inside Show. Let Blizzard finish setting up the dialog,
  -- then check the same live request before responding once to its native ID.
  C_Timer.After(0, function()
    if suggestion ~= request then return end
    local valid, currentKey, currentBy, currentTarget = pcall(readSuggestion, dialog, id)
    if not valid or key ~= currentKey or by ~= currentBy or target ~= currentTarget then return end
    local sent, result = pcall(RespondToInviteConfirmation, id, true)
    if sent and result ~= false and suggestion == request and StaticPopup_FindVisible(INVITE_DIALOG) == dialog
        and public(dialog.data) and dialog.data == id then
      StaticPopup_Hide(INVITE_DIALOG, id)
    end
  end)
end

local function suggestionClosed(_, dialog)
  if suggestion and suggestion.dialog == dialog then suggestion = nil end
end

local function timeoutReason(job, online)
  if job.waitedForLeader then
    return "I wasn't party leader when you went offline."
  end
  local leader = leaderStatus("player")
  if leader == nil then return "I couldn't confirm party leadership in time." end
  if not leader then return "I wasn't party leader when the request timed out." end
  if online == true then return "You were still online after "..LOGOUT_TIMEOUT.." seconds." end
  if online ~= false then return "I couldn't confirm you went offline in time." end
  return "The "..LOGOUT_TIMEOUT.."-second window expired."
end

local function active(job)
  return pending == job or replies[job.guid] == job
end

local function retire(job)
  if pending == job then pending = nil end
  if replies[job.guid] == job then replies[job.guid] = nil end
end

-- After a cancellation only the reply can run. An absent player must not
-- hold the reset slot or allow a later leadership change to run the command.
local function fail(job, text, now)
  pending = nil
  job.failure, job.finished = text, now
  replies[job.guid] = job
end

local function deliver(job, unit, online, now)
  if online ~= true then job.onlineSince = nil end
  if not job.onlineSince and now >= job.finished + RETURN_TIMEOUT then return retire(job) end
  if online ~= true then return end
  job.onlineSince = job.onlineSince or now
  if now < job.onlineSince + RECONNECT_GRACE then return end
  if job.report and now < job.finished + CAPTURE_SECONDS then return end

  retire(job)
  if Access:UnitIdentity(unit) ~= job.key then return end
  party(job.failure or job.report:Summary())
end

local function advance(job)
  if not active(job) then return end
  local now = GetTime()
  local unit, signature = roster(job.guid)
  if not unit or signature ~= job.signature or not Access:Allows(job.name, "resetInstances") then
    return retire(job)
  end
  local online = UnitIsConnected(unit)
  local known = public(online)
  if not known then online = nil end
  if job.finished then return deliver(job, unit, online, now) end

  -- Count time already online so a requester who stayed connected hears
  -- the reason at the deadline. A partial reconnect starts a new grace period.
  if online ~= true then job.onlineSince = nil end
  local reason = not known and "I couldn't verify your connection." or blocked()
  if not reason and now >= job.deadline then reason = timeoutReason(job, online) end
  if reason then
    fail(job, job.name..": Reset canceled. "..reason, now)
    return deliver(job, unit, online, now)
  end
  if online == true then job.onlineSince = job.onlineSince or now end
  if online ~= false then return end
  local leader = leaderStatus("player")
  if leader == nil then return end
  if not leader then
    job.waitedForLeader = true
    return
  end
  -- Arm capture first. Native system messages can arrive during the call.
  job.finished = now
  job.report = Groups:NewResetReport(job.guid, job.name)
  local ok, result = pcall(ResetInstances)
  local issued = ok and result ~= false
  job.report:FinishCall(issued)
  if not issued and pending == job then
    fail(job, job.report:Summary(), now)
  end
end

local function tick(job)
  if not active(job) then return end
  advance(job)
  if active(job) then C_Timer.After(1, function() tick(job) end) end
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
  local reason, needsLeader = blocked(), false
  if not ResetInstances then reason = "This client cannot reset instances."
  elseif not reason then
    local host, requester = leaderStatus("player"), leaderStatus(unit)
    if not host and not requester then
      reason = (host == nil or requester == nil) and "I couldn't confirm party leadership."
        or "Make me party leader before requesting a reset."
    end
    needsLeader = not host
  end
  replies[guid] = nil -- A new verified request supersedes a delayed failure.
  if reason then return party(name..": Reset unavailable. "..reason) end
  if not party(Groups:ResetConfirmation(guid, name, needsLeader, LOGOUT_TIMEOUT)) then return end
  pending = {guid = guid, signature = signature, name = name, key = key,
    deadline = now + LOGOUT_TIMEOUT, onlineSince = now}
  tick(pending)
end

local function capture(text)
  local job = pending
  if job and job.report and GetTime() < job.finished + CAPTURE_SECONDS and public(text) then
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
  if kind == "PLAYER_LOGOUT" then
    pending, replies, suggestion = nil, {}, nil
    return Groups:PruneResetHistory(GetServerTime())
  end
  if kind == "GROUP_JOINED" or kind == "GROUP_LEFT" or kind == "PLAYER_LEAVING_WORLD" then
    if kind == "GROUP_JOINED" and accepted and StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end
    accepted, pending, replies, suggestion = nil, nil, {}, nil
    return
  end
  for _, reply in pairs(replies) do advance(reply) end
  if pending then advance(pending) end
end

function Groups:OnEnable()
  self:PruneResetHistory(GetServerTime())
  if PopupEventManager and PopupEventManager.RegisterCallback and PopupEventManager.UnregisterCallback then
    PopupEventManager:RegisterCallback("PopupOpened", suggestionOpened, self)
    PopupEventManager:RegisterCallback("PopupClosed", suggestionClosed, self)
  end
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
  if PopupEventManager and PopupEventManager.UnregisterCallback then
    PopupEventManager:UnregisterCallback("PopupOpened", self)
    PopupEventManager:UnregisterCallback("PopupClosed", self)
  end
  pending, accepted, replies, suggestion = nil, nil, {}, nil
end
