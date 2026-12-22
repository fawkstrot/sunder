local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local wm = core.Components.WindowManager
local host = core:GetModule("Whispers")
local ui = core:GetModule("UIManager")

local function resize(width)
    ui.container:SetWidth(width)
    ui.dock:SetWidth(width)
    ui.dock:UpdateTabOrder()
end

local function checkInline(button)
    local viewport = ui.dock.scrollFrame
    assertTrue(button:GetParent() == viewport.child, "Room tab is outside the native tab row")
    local _, y = button:GetCenter()
    local _, nativeY = ChatFrame1Tab:GetCenter()
    assertTrue(math.abs(y - nativeY) < 1, "Room and native tab centers differ")
    for _, frame in ipairs(ui.dock:GetOrderedDockFrames()) do
        local tab = _G[frame:GetName().."Tab"]
        if tab:IsVisible() then
            assertTrue(button:GetLeft() >= tab:GetRight() - .5, "Room overlaps "..frame:GetName())
        end
    end
    assertTrue(button:GetRight() <= viewport:GetRight() + .5, "Room tab is clipped")
end

local function checkTitle(button)
    local face, expected = ChatFrame1Tab.Text:GetFont()
    local width = button:GetWidth()
    local function verify(state)
        local label = button:GetFontString()
        local actual, size = label:GetFont()
        assertEquals(face, actual, "Wrong room title face during "..state)
        assertEquals(expected, size, "Wrong room title size during "..state)
        assertEquals(width, button:GetWidth(), "The room moved during "..state)
        assertTrue(label:GetWidth() + .5 >= label:GetUnboundedStringWidth(), "Stale room label width during "..state)
        assertFalse(label:IsTruncated(), "Room title truncated during "..state)
        if button.badge:IsVisible() then
            local badgeFace, badgeSize = button.badge:GetFont()
            assertEquals(face, badgeFace)
            assertEquals(expected, badgeSize)
        end
    end
    verify("normal")
    for _, event in ipairs({"OnEnter", "OnMouseDown", "OnMouseUp", "OnLeave"}) do
        button:GetScript(event)(button, "LeftButton")
        verify(event)
    end
end

test("Closed Whispers opens beside native tabs at the top screen edge", function()
    local root = ui.container
    local collapsed = ui.mainControls.minimized or false
    local points, width = {}, root:GetWidth()
    for i = 1, root:GetNumPoints() do points[i] = {root:GetPoint(i)} end
    local wasOpen = host.hub and host.hub:IsShown()
    local settings = host:Settings()
    local enabled, mouseOver = settings.enabled, ui.dock.IsMouseOver
    local ok, failure = pcall(function()
        settings.enabled = true
        host:OpenMessages()
        root:ClearAllPoints()
        root:SetPoint("TOP", UIParent, "TOP", 0, -1)
        resize(900)
        host:CloseMessages()
        local shortcut = assert(wm.roomLaunchers and wm.roomLaunchers.whispers, "Missing Whispers shortcut")
        assertTrue(shortcut:IsVisible(), "Closing Whispers did not reveal its shortcut")
        checkInline(shortcut)
        checkTitle(shortcut)
        shortcut:Click()
        assertTrue(host.hub:IsVisible() and not shortcut:IsVisible(), "Shortcut did not open Whispers")

        -- Only the pointer hit is synthetic. Exercise the actual room move and release path.
        ui.dock.IsMouseOver = function() return true end
        host:BeginHubMove(true)
        host:UpdateHubMove()
        assertTrue(wm.roomDropHint and wm.roomDropHint:IsVisible())
        host:StopHubMove(true)
        assertTrue(host.tabMinimized and not wm.roomDropHint:IsShown())
        checkInline(host.minimizedTab)
        ui:SetMainMinimized(true, true)
        assertTrue(host.minimizedTab:IsVisible(), "Collapsing General hid the minimized room")
        checkInline(host.minimizedTab)
        checkTitle(host.minimizedTab)
        ui:SetMainMinimized(false, true)
        host.minimizedTab:Click()
        assertTrue(host.hub:IsVisible())
    end)
    ui.dock.IsMouseOver = mouseOver
    if (ui.mainControls.minimized or false) ~= collapsed then ui:SetMainMinimized(collapsed, true) end
    if host.hubMoving then host:StopHubMove() end
    if host.tabMinimized then wm:SetTabMinimized(host, false) end
    root:ClearAllPoints()
    for _, point in ipairs(points) do root:SetPoint(unpack(point)) end
    if wasOpen then host:OpenMessages() else host:CloseMessages() end
    settings.enabled = enabled
    resize(width)
    assert(ok, failure)
end)

async_test("Whispers minimizes to a live gold unread tab and restores on click", function(done)
    local settings = host:Settings()
    local old, changes = {}, {enabled=true, mode="hub", autoSelect=false, showOnIncoming=false,
        soundEnabled=false, unreadBadges=true}
    for key, value in pairs(changes) do old[key], settings[key] = settings[key], value end
    local wasOpen = host.hub and host.hub:IsShown()
    local title = core:GetModule("Config").options.args.chat.args.appearance.args.typography.args.windowTitleFontSize
    local savedTitle, width = title.get(), ui.container:GetWidth()
    title.set(nil, core.db.profile.tabFontSize == 11 and 15 or 11)
    resize(900)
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
            checkInline(host.minimizedTab)
            checkTitle(host.minimizedTab)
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
                        checkTitle(tab)
                        resize(240)
                        assertFalse(tab:IsVisible(), "A partial room tab remained visible")
                        local bubbles = assert(wm.roomShortcut, "Missing overflow shortcut")
                        assertTrue(bubbles:IsVisible() and bubbles.badge:IsVisible())
                        assertEquals("1", bubbles.badge:GetText())
                        -- Change the font while the room is behind the bubbles.
                        -- A correct button rectangle can mask a stale label width.
                        title.set(nil, 18)
                        resize(900)
                        checkInline(tab)
                        checkTitle(tab)
                        resize(240)
                        assertTrue(not tab:IsVisible() and bubbles.badge:GetText() == "1")
                        bubbles:Click()
                        assertTrue(host.hub:IsVisible() and not tab:IsVisible() and host.selected == sender)
                        assertFalse(bubbles.badge:IsVisible(), "Read count lingered after restore")
                        resize(900)
                        host.hubActionButtons.Minimize:Click()
                        assertTrue(host.minimizedTab == tab and tab:IsVisible())
                        checkTitle(tab)
                        tab:Click()
                        assertTrue(host.hub:IsVisible() and not tab:IsVisible() and host.selected == sender)
                    end)
                end
                if host.tabMinimized then wm:SetTabMinimized(host, false) end
                FCF_Close(sender)
                if not wasOpen then host:CloseMessages() end
                for key in pairs(changes) do settings[key] = old[key] end
                ChatTypeInfo.WHISPER.id = originalID
                title.set(nil, savedTitle)
                resize(width)
                assert(ok, failure)
            end)
        end)
    end)
end)
