-- Synthetic group/state only, executed in a separate simulator process.
assert(A_Admin, "This scenario must run in wow-ui-sim")
local core = assert(LibStub("AceAddon-3.0"):GetAddon("Sunder"))
assert(core.db and core.db.profile, "Sunder database did not initialize")
local module = core:GetModule("Nameplates")
local cfg = core.db.profile.nameplates
A_Admin.SetPartySize(4)
for i=1,4 do A_Admin.SetPartyMember(i,"Sunder Test "..i,i,60) end
cfg.enabled=true; cfg.mode="bars"; cfg.instanceMode="names"
A_Admin.SetInstanceInfo("Sunder Test Dungeon","party",1,5)
A_Admin.FireEvent("ZONE_CHANGED_NEW_AREA")
module:Reapply()
assert(GetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits")=="1", "Dungeon names preference failed")
A_Admin.SetInCombat(true)
cfg.instanceMode="bars"; module:Refresh()
assert(module.pending, "Combat did not defer settings")
A_Admin.SetInCombat(false)
A_Admin.FireEvent("PLAYER_REGEN_ENABLED")
assert(GetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits")=="0", "Post-combat health bars preference failed")
A_Admin.SetPartyMemberHealth(1,500,1000)
core:GetModule("Config"):OpenSettings("nameplates")
print("SUNDER_SIM_PASS: synthetic dungeon, party health and deferred nameplate preferences")
local party = core:GetModule("PartyChat")
print("SUNDER_SIM_ROOM: "..tostring(party.frame and party.frame:GetName()))
