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
C_ChatInfo.SendChatMessage = function(text, kind)
  if kind == "PARTY" then sent[#sent + 1] = text end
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
local confirmation = "Roan Lake: All instances will be reset when you log off. Waiting to see you go offline..."
for run = 1, 5 do
  requestReset("CHAT_MSG_PARTY", 100 + run)
  local count = run * 2 - 1
  assert(#sent == count and sent[count] == confirmation, "Wrong party confirmation")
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
  assert(resets == run and #sent == count + 1 and sent[#sent]:sub(1, #expected) == expected, "Wrong reset timestamp or report")
  if run < 4 then assert(sent[#sent] == expected, "Premature hourly warning")
  elseif run == 4 then assert(sent[#sent]:find("4/5 tracked"), "Missing near-limit warning")
  else assert(sent[#sent]:find("5/5 tracked"), "Missing limit warning") end
  A_Admin.AdvanceTime(16)
end

-- The requester stays leader through logout. Capture every destination, even
-- failed attempts to whisper while offline, and the host's local notices.
local config = core:GetModule("Config")
local oldLeader, oldPrint = UnitIsGroupLeader, config.Print
local ok, failure = pcall(function()
  local messages, notices = {}, 0
  UnitIsGroupLeader = function(unit) return unit == "party1" end
  ResetInstances = function() resets = resets + 1 end
  config.Print = function() notices = notices + 1 end
  C_ChatInfo.SendChatMessage = function(text, kind, language, target)
    messages[#messages + 1] = {text = text, kind = kind, language = language, target = target}
  end
  requestReset("CHAT_MSG_PARTY_LEADER", 106)
  assert(#messages == 1 and messages[1].kind == "PARTY" and messages[1].text == confirmation, "Missing leader confirmation")
  A_Admin.SetPartyMemberConnected(1, false)
  for i = 1, 61 do A_Admin.AdvanceTime(1) end
  assert(#messages == 1 and notices == 0 and resets == 5, "Reset or feedback during offline leadership timeout")
  A_Admin.SetPartyMemberConnected(1, true)
  A_Admin.FireEvent("UNIT_CONNECTION", "party1", true)
  for i = 1, 2 do A_Admin.AdvanceTime(1) end
  assert(#messages == 1 and notices == 0, "Reported before reconnect stabilized")
  A_Admin.AdvanceTime(1)
  local reply = messages[2]
  assert(#messages == 2 and reply.kind == "WHISPER" and reply.language == nil and reply.target == "Roan Lake", "Wrong leadership timeout recipient")
  local text = reply.text:lower()
  assert(text:find("party leader", 1, true) and not text:find("the requester", 1, true), "Expected a direct leadership explanation")
  A_Admin.FireEvent("GROUP_ROSTER_UPDATE")
  for i = 1, 5 do A_Admin.AdvanceTime(1) end
  assert(#messages == 2 and notices == 0 and resets == 5 and #char.groupResetHistory == 5, "Repeated feedback or unexpected reset")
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
print("SUNDER_SIM_PASS: Whitelist settings, five offline resets, reset timestamps, hourly warnings and private leadership timeout on return")
