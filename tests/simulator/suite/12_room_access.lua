local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local wm = core.Components.WindowManager
local host = core:GetModule("Whispers")

test("Closed Whispers opens from the General strip below the top screen edge", function()
    local root = core:GetModule("UIManager").container
    local points = {}
    for i = 1, root:GetNumPoints() do points[i] = {root:GetPoint(i)} end
    local wasOpen = host.hub and host.hub:IsShown()
    local settings = host:Settings()
    local enabled = settings.enabled
    local ok, failure = pcall(function()
        settings.enabled = true
        host:OpenMessages()
        root:ClearAllPoints()
        root:SetPoint("TOP", UIParent, "TOP", 0, -1)
        host:CloseMessages()
        local shortcut = assert(wm.roomLaunchers and wm.roomLaunchers.whispers, "Missing Whispers shortcut")
        assertTrue(shortcut:IsVisible(), "Closing Whispers did not reveal its shortcut")
        local strip = wm.minimizedStrip
        assertTrue(strip:GetTop() <= root:GetBottom() + 1 and strip:GetBottom() >= UIParent:GetBottom(),
            "Strip did not move below General")
        shortcut:Click()
        assertTrue(host.hub:IsVisible() and not shortcut:IsVisible(), "Shortcut did not open Whispers")
    end)
    root:ClearAllPoints()
    for _, point in ipairs(points) do root:SetPoint(unpack(point)) end
    if wasOpen then host:OpenMessages() else host:CloseMessages() end
    settings.enabled = enabled
    wm:RefreshMinimizedTabs()
    assert(ok, failure)
end)

async_test("Whispers minimizes to a live gold unread tab and restores on click", function(done)
    local settings = host:Settings()
    local old, changes = {}, {enabled=true, mode="hub", autoSelect=false, showOnIncoming=false,
        soundEnabled=false, unreadBadges=true}
    for key, value in pairs(changes) do old[key], settings[key] = settings[key], value end
    local wasOpen = host.hub and host.hub:IsShown()
    local originalID = ChatTypeInfo.WHISPER.id
    if not originalID or originalID == ChatTypeInfo.WHISPER_INFORM.id then ChatTypeInfo.WHISPER.id = 251 end
    host:OpenMessages()
    local sender = FCF_OpenTemporaryWindow("WHISPER", "Aven", nil, false)
    C_Timer.After(0, function()
        local ok, failure = pcall(function()
            host:SelectConversation(sender, false)
            local action = assert(host.hubActionButtons.Minimize, "Missing Minimize action")
            assertTrue(action:IsVisible(), "Minimize is hidden in the Whispers header")
            action:Click()
            assertTrue(host.tabMinimized and not host.hub:IsShown() and host.minimizedTab:IsVisible())
            local shortcut = wm.roomLaunchers and wm.roomLaunchers.whispers
            assertFalse(shortcut and shortcut:IsVisible(), "Minimized room also has a closed shortcut")
            sender:AddMessage("At the inn", 1, .55, .86, ChatTypeInfo.WHISPER.id)
        end)
        C_Timer.After(0, function()
            done(function()
                if ok then
                    ok, failure = pcall(function()
                        local tab = host.minimizedTab
                        assertTrue(tab:IsVisible() and tab.badge:IsVisible(), "Incoming whisper did not light the minimized tab")
                        assertEquals("1", tab.badge:GetText())
                        local r, g, b = tab.badge:GetTextColor()
                        assertTrue(r > .95 and g > .75 and g < .9 and b < .1)
                        tab:Click()
                        assertTrue(host.hub:IsVisible() and not tab:IsVisible() and host.selected == sender)
                    end)
                end
                if host.tabMinimized then wm:SetTabMinimized(host, false) end
                FCF_Close(sender)
                if not wasOpen then host:CloseMessages() end
                for key in pairs(changes) do settings[key] = old[key] end
                ChatTypeInfo.WHISPER.id = originalID
                assert(ok, failure)
            end)
        end)
    end)
end)
