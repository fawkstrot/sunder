-- Simulator-only. Never installed in the production addon.
assert(A_Admin, "This scenario must run in wow-ui-sim")
local core = assert(LibStub("AceAddon-3.0"):GetAddon("Sunder"))
assert(core.db and core.db.profile, "Sunder database did not initialize")
assert(core.features.nameplates, "Nameplates feature missing")
core:GetModule("Config"):OpenSettings("nameplates")
print("SUNDER_SIM_PASS: Sunder initialized and nameplate settings opened")
