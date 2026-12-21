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

-- Build Sunder's Ellesmere input on simulator frames. Stand in only for the
-- external plugin's unrelated widgets. No native suggestions are required.
local originalUI = EllesmereUI
local function spacer() return nil, 50 end
EllesmereUI = {Widgets = {SectionHeader = spacer, Toggle = spacer, Button = spacer, Dropdown = spacer}}
local root = core.Libs.AceConfigRegistry:GetOptionsTable("Sunder", "dialog", "Sunder-1.0")
local page
for _, module in ipairs(core:GetModule("Ellesmere"):BuildOptionModules(root)) do
  if module.key == "whitelist" then page = module end
end
local host = CreateFrame("Frame", nil, UIParent)
host:SetSize(860, 500)
host:SetPoint("CENTER")
page.buildPage(page.pages[1], host, 0)
local field, accept
for _, row in ipairs({host:GetChildren()}) do
  for _, child in ipairs({row:GetChildren()}) do
    if child:IsObjectType("EditBox") then field = child end
    if child:IsObjectType("Button") and child:GetText() == ACCEPT then accept = child end
  end
end
assert(field and accept and field:IsVisible(), "Missing Ellesmere character input")
char.whisperArchive["WHISPER:tala moss"] = {kind = "WHISPER", target = "Tala Moss", lines = {}}
field:SetFocus()
field:Insert("Tal")
A_Admin.AdvanceTime(0.05)
assert(popupFor(field) == popup and popup.matches[1] == "Tala Moss", "Missing archived contact")
field:GetScript("OnTabPressed")(field)
assert(field:GetText() == "Tala Moss" and not popup:IsVisible(), "Ellesmere completion failed")
accept:Click()
A_Admin.AdvanceTime(0.05)
assert(options.person.get() == "tala moss" and field:GetText() == "", "Ellesmere Accept failed")
assert(not options.resetInstances.get() and not options.acceptInvite.get(), "Unexpected new permissions")
host:Hide()
EllesmereUI = originalUI
print("SUNDER_SIM_WHITELIST: Ellesmere input, archive-only suggestion and new permissions passed")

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
for run = 1, 5 do
  local line = 100 + run
  if not oldCensored then
    C_ChatInfo.IsChatLineCensored = function(lineID) assert(lineID == line) return false end
  end
  A_Admin.SetGameTime(14, 0)
  A_Admin.FireEvent("CHAT_MSG_PARTY", "sunder reset", "Roan Lake", "Common", "", "", "", 0, 0, "", 1, line, id, 0, false, false, false, false, {userID = 0})
  C_ChatInfo.IsChatLineCensored = oldCensored
  local count = run * 2 - 1
  assert(#sent == count and sent[count] == "Roan Lake: All instances will be reset when you log off. Waiting to see you go offline...", "Wrong party confirmation")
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
if oldHour >= 0 then A_Admin.SetGameTime(oldHour, oldMinute) else A_Admin.SetGameTime(nil) end
C_ChatInfo.SendChatMessage, ResetInstances = oldSend, oldReset
-- Leave the reused standalone field open for screenshot runs.
box = assert(characterBox(), "Missing character input after refresh")
box:SetFocus()
box:Insert("Roan ")
A_Admin.AdvanceTime(0.05)
assert(popupFor(box) == popup and #popup.matches == 2, "Popup was lost after settings refresh")
print("SUNDER_SIM_PASS: Whitelist settings, five offline resets, reset timestamps and hourly warnings on return")
