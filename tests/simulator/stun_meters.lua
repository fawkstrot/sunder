assert(A_Admin, "This scenario must run in wow-ui-sim")

local core = assert(LibStub("AceAddon-3.0"):GetAddon("Sunder"))
local meters = core:GetModule("StunMeters")
local config = core:GetModule("Config")
local view = assert(core.StunMetersView)
local settings = meters:GetSettings()
assert(core.features.stunMeters, "Stun Meters was not registered")
assert(not settings.enabled and not meters:IsPreviewing(), "Live tracking or preview started by default")
assert(settings.barStyle == "framed" and settings.showSpark, "The framed style and timer spark should be enabled by default")

core.Libs.AceConfigRegistry:ValidateOptionsTable(config.options, "Sunder")
config:OpenSettings("stunMeters")
assert(core.Libs.AceConfigDialog.OpenFrames.Sunder, "Standalone settings did not open")
core.Libs.AceConfigDialog:Close("Sunder")

A_Admin.SetManualClock(100)
A_Admin.SetTarget("Training opponent", 60, 4, true)
assert(UnitCanAttack("player", "target"), "The simulator did not assign a hostile target")
local nativeAvailable = meters:HasNativeAPI()
settings.enabled = true
meters:RefreshSettings()
if nativeAvailable then
    assert(meters.backend == "native", "The native Stun Meters container failed to mount: " .. tostring(view.NativeError))
    local lane = assert(view.native.target, "The native container was not assigned to the target")
    local container = assert(lane.container)
    assert(container:GetUnit() == "target", "Native container is bound to the wrong unit")
    assert(container:IsAuraGroupEnabled("player") and container:IsAuraGroupEnabled("other"), "Source colors did not split native groups")
    settings.colorMode = "accent"
    meters:RefreshSettings()
    assert(meters.backend == "native", "Accent colors failed to refresh the native container: " .. tostring(view.NativeError))
    assert(container:IsAuraGroupEnabled("all"), "Accent colors did not enable one native group")
    assert(not container:IsAuraGroupEnabled("player") and not container:IsAuraGroupEnabled("other"), "Accent colors left source-specific groups active")
    settings.colorMode = "source"
    meters:RefreshSettings()
    assert(not container:IsAuraGroupEnabled("all") and container:IsAuraGroupEnabled("other"), "Source color groups did not restore")

    -- The simulator's AddDebuff only seeds the player. Temporarily point the
    -- actual widget at the seeded list to exercise native button allocation.
    -- The pinned simulator does not implement the CROWD_CONTROL filter or
    -- hostile aura injection, so this cannot validate those client behaviors.
    container:SetUnit("player")
    A_Admin.AddDebuff(1833, "Cheap Shot", "132092", 14, 1)
    A_Admin.AddDebuff(118, "Polymorph", "136071", 17, 1, "Magic")
    A_Admin.AdvanceTime(0.1)
    local function nativeButtons()
        local allocated, visible, readable = 0, 0, true
        for group in pairs(lane.groups) do
            local count = container:GetAuraGroupFrameCount(group)
            allocated = allocated + count
            for index = 1, count do
                local frame = container:GetAuraGroupFrame(group, index)
                local ok, shown = pcall(frame.IsShown, frame)
                if not ok or (issecretvalue and issecretvalue(shown)) then
                    readable = false
                elseif shown then
                    visible = visible + 1
                end
            end
        end
        return allocated, visible, readable
    end
    local frames, visible, readable = nativeButtons()
    assert(frames >= 2, "Synthetic debuffs did not allocate native aura buttons")
    if readable then assert(visible == 2, "Both synthetic native aura buttons should be shown") end
    local styled = 0
    for _, group in pairs(lane.groups) do
        for _, row in ipairs(group.rows) do
            assert(row.rim and row.spark and row.clock, "A native meter was not given the cast bar artwork")
            styled = styled + 1
        end
    end
    assert(styled >= 2, "Native auras did not initialize the shared row artwork")
    A_Admin.RemoveBuff(1833)
    A_Admin.RemoveBuff(118)
    A_Admin.AdvanceTime(0.1)
    local _, remaining, canRead = nativeButtons()
    if canRead then assert(remaining == 0, "Removed auras remained visible in native buttons") end
    container:SetUnit("target")
    A_Admin.SetTarget("Training ally", 60, 4, false)
    assert(not UnitCanAttack("player", "target") and lane.enabled, "A friendly target was not tracked by default")
    settings.enemiesOnly = true
    meters:RefreshSettings()
    assert(not lane.enabled, "Enemies only left the friendly target container active")
    settings.enemiesOnly = false
    meters:RefreshSettings()
    assert(lane.enabled, "Clearing Enemies only did not restore the friendly target container")
    print(readable and canRead and "SUNDER_SIM_NATIVE: target container, native aura assignment and retirement passed"
        or "SUNDER_SIM_NATIVE: target and source settings plus button allocation passed, button visibility is protected")
else
    print("SUNDER_SIM_NATIVE: this simulator session has no native aura container API")
end
A_Admin.ClearTarget()
settings.enabled = false
settings.trackFocus = true
meters:RefreshSettings()
assert(not view.root or not view.root:IsShown(), "The live display remained after disabling it")

local function displayed(name)
    for index = 1, view.rowCount do
        local row = view.rows[index]
        if row.frame:IsShown() and row.name:GetText() == name then return row end
    end
end

assert(meters:SetPreview(true) and view.mode == "preview", "Preview did not open")
assert(displayed("Cheap Shot") and displayed("Sap"), "Opening target and focus effects are missing")
A_Admin.AdvanceTime(2.25)
assert(displayed("Cheap Shot") and displayed("Kidney Shot"), "The two stun bars did not overlap")
A_Admin.AdvanceTime(2)
assert(not displayed("Cheap Shot"), "An expired effect remained visible")
local kidney, frostNova, sap = displayed("Kidney Shot"), displayed("Frost Nova"), displayed("Sap")
assert(kidney and frostNova and sap, "The three overlapping sample effects are missing")
assert(kidney.bar:GetValue() > 0 and kidney.bar:GetValue() < 1, "Kidney Shot did not count down")
assert(kidney.clock:GetText():match("^%d+%.%d$"), "The last second must show tenths")
assert(kidney.rim:IsShown() and kidney.spark:IsShown(), "The sample meter did not show the frame and drain edge")
local _, sparkBar, sparkEdge, sparkX = kidney.spark:GetPoint()
assert(sparkBar == kidney.bar and sparkEdge == "LEFT" and sparkX > 0 and sparkX < kidney.bar:GetWidth(),
    "A draining preview spark must sit inside the active fill track")

settings.showSpark = false
meters:RefreshSettings()
assert(displayed("Kidney Shot") == kidney and not kidney.spark:IsShown(), "Changing the spark setting should only restyle the active row")
settings.showSpark = true
settings.barStyle = "compact"
meters:RefreshSettings()
assert(displayed("Kidney Shot") == kidney and not kidney.rim:IsShown(), "Switching to compact should remove the frame without replacing the active row")
settings.barStyle = "framed"
meters:RefreshSettings()
assert(kidney.rim:IsShown() and kidney.spark:IsShown(), "The frame and drain edge were not restored")

local width, barHeight, fontSize = settings.width, settings.barHeight, settings.fontSize
settings.width, settings.barHeight, settings.fontSize = 160, 18, 20
meters:RefreshSettings()
assert(kidney.clock:GetText():match("^%d+%.%d$") and not kidney.clock:IsTruncated(), "Tenths must fit at the smallest bar size with large text")
settings.width, settings.barHeight, settings.fontSize = width, barHeight, fontSize
meters:RefreshSettings()

settings.onlyMine = true
meters:RefreshSettings()
assert(displayed("Kidney Shot") and not displayed("Frost Nova"), "Source filtering did not hide the other sample")
settings.onlyMine = false
settings.growDirection = "UP"
meters:RefreshSettings()
local _, _, _, _, offset = view.rows[2].frame:GetPoint()
assert(view.up and offset > 0, "The sample stack did not grow upward")
settings.growDirection = "DOWN"
meters:RefreshSettings()
local _, _, _, _, downwardOffset = view.rows[2].frame:GetPoint()
assert(not view.up and downwardOffset < 0, "The sample stack did not grow downward")

meters:SetPreview(false)
assert(not view.root:IsShown() and not view.root:GetScript("OnUpdate"), "Stopping preview left active bars or a frame update")
assert(meters:SetPositioning(true) and view.mode == "move" and view.header:IsShown(), "Positioning did not show a movable title")
meters:SetPositioning(false)
assert(not view.root:IsShown(), "Finishing positioning left an empty title")

-- Leave the target, focus, and separate synthetic enemy plate visible for screenshot mode.
core:GetModule("Whispers"):CloseMessages()
settings.position = { x = -140, y = 100 }
settings.nameplateMode = "other"
meters:SetPreview(true)
A_Admin.AdvanceTime(4.25)
assert(not UnitExists("target"), "The preview must work without a real target")
assert(displayed("Kidney Shot") and displayed("Frost Nova") and displayed("Sap"))
local plate = assert(view.previewPlate, "The separate enemy nameplate preview is missing")
local hammer = assert(displayed("Hammer of Justice"), "The sample nameplate crowd control is missing")
local cheapShot = assert(displayed("Cheap Shot"), "The sample nameplate's own stun is missing")
local _, firstRelative, firstEdge, _, firstY = cheapShot.frame:GetPoint()
local _, relative, edge, _, secondY = hammer.frame:GetPoint()
assert(plate:IsShown() and firstRelative == plate and firstEdge == "BOTTOMLEFT" and firstY == -settings.nameplateGap,
    "The first sample effect must sit below its enemy plate")
assert(relative == plate and edge == "BOTTOMLEFT" and secondY == firstY - settings.nameplateBarHeight - 2,
    "The second sample effect must stack below the first")
assert(not hammer.name:IsTruncated(), "The default sample plate should fit Hammer of Justice")
assert(hammer.clock:GetText():match("^%d+%.%d$") and not hammer.clock:IsTruncated(),
    "The narrow sample nameplate must show readable tenths")
settings.nameplateMode = "off"
meters:RefreshSettings()
assert(not plate:IsShown() and not displayed("Hammer of Justice"), "Turning off nameplates left a sample plate or row visible")
settings.nameplateMode = "other"
meters:RefreshSettings()
assert(plate:IsShown() and displayed("Hammer of Justice"), "Nameplate preview must reuse its holder and current timeline")
print("SUNDER_SIM_PASS: Stun Meters settings, cast bar artwork, tenths, source filtering, overlap, focus, nameplate preview and both growth directions")
