-- Read-only diagnostics for the already-running isolated simulator.
assert(A_Admin, "Simulator required")
local core=LibStub("AceAddon-3.0"):GetAddon("Sunder")
print("Sunder database ready:", core.db and core.db.profile ~= nil)
print("Reported frame rate:", GetFramerate())
print("Simulation time:", GetTime())
print("Instance:", IsInInstance())
local party=core:GetModule("PartyChat")
print("Party native slot:", party.frame and party.frame:GetName() or "none")
