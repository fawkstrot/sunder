-- Headless Forever simulator only. No account data, network chat or game resets.
assert(A_Admin and A_Admin.SetManualClock and A_Admin.SetPartyMemberConnected, "Simulator only")
local core = assert(LibStub("AceAddon-3.0"):GetAddon("Sunder"))
local char, gui = core.db.char, core.Libs.AceGUI
local grants = {acceptInvite = true, resetInstances = true}
char.whitelist = {["roan lake-forever"] = {name = "Roan Lake-Forever", grants = grants}}
char.whisperArchive = {["WHISPER:roan lake"] = {kind = "WHISPER", target = "Roan Lake", lines = {}}}
char.whisperPersonDetails = {["roan pine"] = {name = "Roan Pine"}}
assert(core.Whitelist:Allows("Roan Lake", "resetInstances"), "Saved -Forever grant did not resolve")
assert(not core.Whitelist:Allows("Roan Lake-Other", "resetInstances"), "Cross-realm grant")
A_Admin.SetManualClock(100)
core:GetModule("Config"):OpenSettings("whitelist")
-- AceConfigDialog defers its SelectGroup refresh to the next OnUpdate.
A_Admin.AdvanceTime(0.1)
local function characterBox()
  for i = 1, gui:GetWidgetCount("EditBox") do
    local field = _G["AceGUI-3.0EditBox"..i]
    if field and field.obj and field.obj.type == core.CharacterInput and field:IsVisible() then return field end
  end
end
local box = assert(characterBox(), "Missing character input")
box:SetFocus()
box:Insert("Roa")
A_Admin.AdvanceTime(0.05)
local function popupFor(input)
  for _, child in ipairs({UIParent:GetChildren()}) do
    if child.owner == input and child.matches and child:IsVisible() then return child end
  end
end
local popup = assert(popupFor(box), "No visible name suggestions after insertion")
assert(popup.matches[1] == "Roan Lake" and popup.matches[2] == "Roan Pine", "Missing surname suggestions")
assert(popup.rows[1]:IsVisible() and popup.rows[1]:GetHeight() > 0 and popup:GetWidth() >= 220)
box:GetScript("OnTabPressed")(box)
A_Admin.AdvanceTime(0.05)
assert(box:GetText() == "Roan Lake", "Tab did not fill the character name")
box.obj.button:Click()
local options = core.Libs.AceConfigRegistry:GetOptionsTable("Sunder", "dialog", "Sunder-1.0").args.whitelist.args
assert(options.person.get() == "roan lake" and #options.person.sorting() == 1, "Duplicate whitelist entry")
assert(options.resetInstances.get() and options.acceptInvite.get(), "Existing permissions were lost")
print("SUNDER_SIM_WHITELIST: visible suggestions, Tab, accept and saved permissions passed")

-- The refreshed AceGUI field must pick up a new archive contact.
A_Admin.AdvanceTime(0.1)
local field = assert(characterBox(), "Missing refreshed character input")
assert(field:GetText() == "", "Accepted name was retained")
field:SetFocus()
field:Insert("Bad#123")
field.obj.button:Click()
assert(field:GetText() == "Bad#123" and options.person.get() == "roan lake", "Invalid name changed selection")
assert(#options.person.sorting() == 1, "Invalid name added a character")
field:SetText("")
char.whisperArchive["WHISPER:tala moss"] = {kind = "WHISPER", target = "Tala Moss", lines = {}}
field:SetFocus()
field:Insert("Tal")
A_Admin.AdvanceTime(0.05)
assert(popupFor(field) == popup and popup.matches[1] == "Tala Moss", "Missing archived contact")
field:GetScript("OnTabPressed")(field)
assert(field:GetText() == "Tala Moss" and not popup:IsVisible(), "Archive completion failed")
assert(options.person.get() == "roan lake" and #options.person.sorting() == 1, "Tab added a character")
field.obj.button:Click()
A_Admin.AdvanceTime(0.05)
assert(options.person.get() == "tala moss" and assert(characterBox()):GetText() == "", "Accept failed")
assert(not options.resetInstances.get() and not options.acceptInvite.get(), "Unexpected new permissions")
assert(#options.person.sorting() == 2, "Expected two distinct characters")
print("SUNDER_SIM_WHITELIST: archive-only suggestion and new permissions passed")

local sent, resets = {}, 0
local oldSend, oldReset = C_ChatInfo.SendChatMessage, ResetInstances
C_ChatInfo.SendChatMessage = function(text, kind, language, target)
  -- Count every attempt, including whispers. GroupAccess protects the call with pcall.
  sent[#sent + 1] = kind == "PARTY" and language == nil and target == nil and text or false
end
ResetInstances = function()
  assert(UnitIsConnected("party1") == false and UnitIsGroupLeader("player"), "Early reset")
  resets = resets + 1
end
-- Model the player's open Combat Log. The simulator's empty slot 2 otherwise
-- reproduces the separate native-slot issue covered by suite/02_dungeon.lua.
SetChatWindowShown(2, true)
assert(FCF_IsChatWindowIndexActive(2), "Expected Combat Log in slot two")
A_Admin.SetPartySize(1)
A_Admin.SetPartyMember(1, "Roan Lake", 4, 60)
A_Admin.AdvanceTime(0.3)
local party = core:GetModule("PartyChat")
assert(party.frame and party.frame ~= ChatFrame2, "Party Chat did not get a transcript slot")
local id = assert(UnitGUID("party1"))
-- Exercise Blizzard's PopupOpened dispatch and the next timer tick. Only the
-- server's pending confirmation and response APIs use synthetic data.
do
  local which, previous = "GROUP_INVITE_CONFIRMATION", options.person.get()
  assert(PopupEventManager and StaticPopupDialogs[which], "Simulator lacks native invite dialogs")
  assert(not StaticPopup_FindVisible(which), "Unexpected existing confirmation")
  local oldNext, oldInfo, oldRespond = GetNextPendingInviteConfirmation, GetInviteConfirmationInfo, RespondToInviteConfirmation
  local oldReferral, oldQueues = C_PartyInfo.GetInviteReferralInfo, C_PartyInfo.GetInviteConfirmationInvalidQueues
  local oldSuggest, oldRequest = LE_INVITE_CONFIRMATION_SUGGEST, LE_INVITE_CONFIRMATION_REQUEST
  LE_INVITE_CONFIRMATION_SUGGEST = oldSuggest or 101
  LE_INVITE_CONFIRMATION_REQUEST = oldRequest or 102
  local pending, kind, suggester, responses = nil, nil, nil, {}
  GetNextPendingInviteConfirmation = function() return pending end
  GetInviteConfirmationInfo = function(key)
    assert(key == pending)
    return kind, "Tala Moss", "Player-1-00000042", false, false, 60, 0, 0, false
  end
  C_PartyInfo.GetInviteReferralInfo = function(key)
    assert(key == pending)
    return id, suggester, nil, false
  end
  C_PartyInfo.GetInviteConfirmationInvalidQueues = function(key) assert(key == pending) return {} end
  RespondToInviteConfirmation = function(key, accepted)
    responses[#responses + 1] = {key, accepted}
    if key == pending then pending = nil end
  end
  local function show(key, inviteType, source, automatic)
    pending, kind, suggester = key, inviteType, source
    local dialog = assert(StaticPopup_Show(which, "Synthetic invitation", nil, key))
    assert(dialog:IsShown() and #responses == 0, "Responded before popup setup completed")
    A_Admin.AdvanceTime(0.1)
    if automatic then
      assert(#responses == 1 and responses[1][1] == key and responses[1][2] == true, "Expected one suggestion approval")
      assert(not dialog:IsShown(), "Approved confirmation remained open")
    else
      assert(#responses == 0 and dialog:IsShown(), "Manual confirmation was handled")
      pending = nil -- OnHide checks for the next pending confirmation.
      StaticPopup_Hide(which, key)
    end
  end
  local passed, reason = pcall(function()
    options.person.set(nil, "roan lake")
    assert(not options.acceptSuggestions.get(), "Existing permissions enabled suggestions")
    show("101", LE_INVITE_CONFIRMATION_SUGGEST, "Roan Lake")
    options.acceptSuggestions.set(nil, true)
    show("102", LE_INVITE_CONFIRMATION_REQUEST, "Roan Lake")
    show("103", LE_INVITE_CONFIRMATION_SUGGEST, "Roan Pine")
    show("104", LE_INVITE_CONFIRMATION_SUGGEST, "Roan Lake-Forever", true)
  end)
  pending = nil
  StaticPopup_Hide(which)
  GetNextPendingInviteConfirmation, GetInviteConfirmationInfo, RespondToInviteConfirmation = oldNext, oldInfo, oldRespond
  C_PartyInfo.GetInviteReferralInfo, C_PartyInfo.GetInviteConfirmationInvalidQueues = oldReferral, oldQueues
  LE_INVITE_CONFIRMATION_SUGGEST, LE_INVITE_CONFIRMATION_REQUEST = oldSuggest, oldRequest
  if options.acceptSuggestions then options.acceptSuggestions.set(nil, false) end
  options.person.set(nil, previous)
  assert(passed, reason)
  print("SUNDER_SIM_WHITELIST: only the permitted suggestion was accepted and dismissed")
end
local events = core:GetModule("GroupAccess").events
assert(events:IsEventRegistered("CHAT_MSG_PARTY") and events:IsEventRegistered("CHAT_MSG_PARTY_LEADER"))
-- The 0.1.41 simulator omits this query used by Blizzard's chat formatter.
-- Only the synthetic party messages below are known to be uncensored.
local oldCensored = C_ChatInfo.IsChatLineCensored
local oldHour, oldMinute = GetGameTime()
local function requestReset(event, line)
  if not oldCensored then
    C_ChatInfo.IsChatLineCensored = function(lineID) assert(lineID == line) return false end
  end
  A_Admin.SetGameTime(14, 0)
  A_Admin.FireEvent(event, "sunder reset", "Roan Lake", "Common", "", "", "", 0, 0, "", 1, line, id, 0, false, false, false, false, {userID = 0})
  C_ChatInfo.IsChatLineCensored = oldCensored
end
local function checkRequestReply(count, prior)
  local reply = sent[count]
  assert(UnitIsConnected("party1") and #sent == count and reply and reply:match("^Roan Lake: "), "Missing addressed party reply while online")
  if prior < 4 then
    assert(reply == "Roan Lake: Reset request active for 60s.", "Wrong party confirmation")
    return
  end
  local lower = reply:lower()
  assert(not lower:find("offline") and not lower:find("log%s*off") and not lower:find("log%s*out"), "Unexpected logout cue")
  assert(reply:find(prior.."/5") and reply:find("Maraudon") and lower:find("recommend waiting") and reply:match("%d+m %d+s"), "Missing hourly wait advice at request time")
  assert(lower:find(prior == 4 and "active for 60s" or "party lead"), "Missing request status or leadership advice")
end
local config = core:GetModule("Config")
local oldLeader, oldPrint = UnitIsGroupLeader, config.Print
local notices = 0
config.Print = function() notices = notices + 1 end
for run = 1, 5 do
  requestReset("CHAT_MSG_PARTY", 100 + run)
  local count = run * 2 - 1
  checkRequestReply(count, run - 1)
  A_Admin.AdvanceTime(1)
  assert(resets == run - 1 and #sent == count, "Unexpected countdown or early reset")
  A_Admin.SetGameTime(14, run)
  A_Admin.SetPartyMemberConnected(1, false)
  A_Admin.AdvanceTime(1)
  assert(resets == run, "No reset after disconnect")
  A_Admin.SetGameTime(14, 30)
  A_Admin.FireEvent("CHAT_MSG_SYSTEM", "Maraudon was reset.")
  A_Admin.FireEvent("CHAT_MSG_SYSTEM", "Maraudon was reset.")
  for i = 1, 4 do A_Admin.AdvanceTime(1) end
  assert(#sent == count and #char.groupResetHistory == run, "Early report or duplicate count")
  if run == 1 then
    A_Admin.SetPartyMemberConnected(1, true)
    for i = 1, 2 do A_Admin.AdvanceTime(1) end
    assert(#sent == count, "Reported during reconnect")
    A_Admin.SetPartyMemberConnected(1, false)
    A_Admin.AdvanceTime(1)
    assert(resets == run and #sent == count, "Brief reconnect consumed the report or repeated the reset")
  end
  A_Admin.SetGameTime(14, 45)
  A_Admin.SetPartyMemberConnected(1, true)
  for i = 1, 6 do A_Admin.AdvanceTime(1) end
  local expected = ("Roan Lake: Maraudon was reset at 14:%02d:%02d server time."):format(run, char.groupResetHistory[run].at % 60)
  assert(resets == run and #sent == count + 1 and sent[#sent] == expected, "Wrong reset timestamp or extra advice on return")
  A_Admin.AdvanceTime(16)
end

-- The requester stays leader through logout. Wait for a stable return before replying in party.
assert(#sent == 10 and notices == 0, "Extra feedback after successful resets")
sent = {}
local ok, failure = pcall(function()
  UnitIsGroupLeader = function(unit) return unit == "party1" end
  ResetInstances = function() resets = resets + 1 end
  requestReset("CHAT_MSG_PARTY_LEADER", 106)
  checkRequestReply(1, 5)
  A_Admin.SetPartyMemberConnected(1, false)
  for i = 1, 61 do A_Admin.AdvanceTime(1) end
  assert(#sent == 1 and notices == 0 and resets == 5, "Reset or feedback during offline leadership timeout")
  A_Admin.SetPartyMemberConnected(1, true)
  A_Admin.FireEvent("UNIT_CONNECTION", "party1", true)
  for i = 1, 2 do A_Admin.AdvanceTime(1) end
  assert(#sent == 1 and notices == 0, "Reported before reconnect stabilized")
  A_Admin.AdvanceTime(1)
  assert(#sent == 2 and sent[2] == "Roan Lake: Reset canceled. I wasn't party leader when you went offline.", "Wrong party timeout reply")
  A_Admin.FireEvent("GROUP_ROSTER_UPDATE")
  for i = 1, 5 do A_Admin.AdvanceTime(1) end
  assert(#sent == 2 and notices == 0 and resets == 5 and #char.groupResetHistory == 5, "Repeated feedback or unexpected reset")
end)
UnitIsGroupLeader, config.Print, C_ChatInfo.IsChatLineCensored = oldLeader, oldPrint, oldCensored
if oldHour >= 0 then A_Admin.SetGameTime(oldHour, oldMinute) else A_Admin.SetGameTime(nil) end
C_ChatInfo.SendChatMessage, ResetInstances = oldSend, oldReset
assert(ok, failure)
-- Leave the reused standalone field open for screenshot runs.
box = assert(characterBox(), "Missing character input after refresh")
box:SetFocus()
box:Insert("Roan ")
A_Admin.AdvanceTime(0.05)
assert(popupFor(box) == popup and #popup.matches == 2, "Popup was lost after settings refresh")
print("SUNDER_SIM_PASS: Whitelist settings, hourly advice at request time, five offline resets, exact timestamps and addressed party cancellation on return")
