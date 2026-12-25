-- Transfer while two windows are waking. A shared driver must release only
-- the recycled root, then stop after the remaining divider settles.
test("A transferred window releases its wake without interrupting another window", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local wm, profile = core.Components.WindowManager, core.db.profile
    local settings, motion = profile.chatOpacity, profile.chatMotion
    local function shell(y)
        local root = CreateFrame("Frame", nil, UIParent)
        root:SetSize(420, 200)
        root:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, y)
        wm:ApplySurface(root, {headerOpacity=.8})
        return root
    end
    local a, b = shell(-10), shell(-220)
    local ok, failure = pcall(function()
        profile.chatOpacity = {idleOpacity=.85, activeOpacity=1, wakeOnHover=false, windows={}}
        profile.chatMotion = "normal"
        wm:RefreshChatOpacity()
        wm:RegisterChatOpacity(a, "test-first")
        wm:RegisterChatOpacity(b, "test-other")
        wm:WakeChatOpacity(a)
        wm:WakeChatOpacity(b)
        local events = wm.chatOpacityEvents
        local update = assert(events:GetScript("OnUpdate"))
        update(events, .06)
        local line = assert(a.windowSurface.wakeRule)
        local divider = a.windowSurface.headerRule
        assert(line:IsVisible() and math.abs(line:GetCenter() - divider:GetCenter()) < 1)
        assert(math.abs(line:GetBottom() - divider:GetBottom()) < 1)
        assert(a:GetAlpha() > .85 and a:GetAlpha() < 1)
        wm:RegisterChatOpacity(a, nil)
        assert(a:GetAlpha() == 1 and not line:IsShown() and not a.chatOpacityState)
        wm:RegisterChatOpacity(a, "test-next")
        assert(not a.chatOpacityState.attention and math.abs(a:GetAlpha() - .85) < .01)
        assert(b.windowSurface.wakeRule:IsVisible())
        assert(events:GetScript("OnUpdate"))(events, .20)
        assert(not events:GetScript("OnUpdate") and not b.windowSurface.wakeRule:IsShown())
        assert(math.abs(a:GetAlpha() - .85) < .01 and b:GetAlpha() == 1)
    end)
    wm:RegisterChatOpacity(a, nil)
    wm:RegisterChatOpacity(b, nil)
    a:Hide()
    b:Hide()
    profile.chatOpacity, profile.chatMotion = settings, motion
    wm:RefreshChatOpacity()
    assert(ok, failure)
end)
