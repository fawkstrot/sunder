local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local wm = core.Components.WindowManager
local host = core:GetModule("Whispers")
local ui = core:GetModule("UIManager")

-- These cases inspect a visible header. The login hold can expire while
-- earlier suites run. Reveal it once per case, never during the interaction.
local function showDock()
    ui.dock:QuickShow()
end

local function resize(width)
    ui.container:SetWidth(width)
    ui.dock:SetWidth(width)
    ui.dock:UpdateTabOrder()
end

local function checkBubbles(combatFirst)
    local bubbles, log = wm.roomShortcut, ChatFrame2Tab.titleIcon
    assert(bubbles:IsVisible() and bubbles.icon:IsVisible() and bubbles:IsEnabled(), "Missing General picker")
    assert(log and log:IsVisible() and log.sunderTitleKey == "combat-log", "Missing Combat Log icon")
    assert(log:GetLeft() >= ChatFrame2Tab:GetLeft() - .5 and log:GetRight() <= ChatFrame2Tab.Text:GetLeft(),
        "Combat Log icon outside its title")
    assert(math.abs(bubbles.icon:GetRight() + wm:HeaderIconGap(false) - ChatFrame1Tab.Text:GetLeft()) < 1,
        "Bubbles detached from General")
    if combatFirst then
        assert(ChatFrame2Tab:GetRight() <= bubbles:GetLeft() + .5, "Bubbles covered the leading Combat Log")
    else
        assert(ChatFrame1Tab:GetRight() <= ChatFrame2Tab:GetLeft() + .5, "General did not lead Combat Log")
    end
end

local function checkArrows(room)
    local buttons = room.hubActionButtons
    local up, down, minus = buttons.CollapseTop, buttons.CollapseBottom, buttons.Minimize
    assert(up:IsVisible() and down:IsVisible(), "Expanded header needs both collapse directions")
    assert(up.actionKey == "collapse-up" and down.actionKey == "collapse-down")
    assert(up:GetLeft() > buttons.Windows:GetRight() and down:GetLeft() > up:GetRight(), "Wrong arrow order")
    assert(up:GetWidth() >= 24 and down:GetWidth() >= 24, "Small collapse target")
    if room ~= ui.mainControls then
        assert(minus:IsVisible() and minus:GetLeft() > down:GetRight(), "Minimize must follow both arrows")
    end
end

local function exerciseArrows(room)
    local buttons = room.hubActionButtons
    local up, down = buttons.CollapseTop, buttons.CollapseBottom
    for _, button in ipairs({up, down}) do
        checkArrows(room)
        button:Click()
        assert(room.minimized and room:HubSettings().minimizeEdge == (button == up and "TOP" or "BOTTOM"))
        assert(up:IsVisible() ~= down:IsVisible(), "Expected one restore arrow")
        local restore = up:IsVisible() and up or down
        assertEquals(button == up and "collapse-down" or "collapse-up", restore.actionKey)
        restore:Click()
        assert(not room.minimized, "Restore left the room collapsed")
    end
    checkArrows(room)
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

-- Collect the actual commands offered by General for the selected room.
local function mountedCommands(room)
    local menu, commands = {}, {}
    function menu:CreateButton(label, run)
        commands[label] = run or true
        return self
    end
    function menu:CreateDivider() end
    wm:AddMountedRoomActions(menu, room)
    assert(next(commands), "Missing mounted room commands")
    return commands
end

local function checkMain()
    assert(wm.activeRoomTab == host and host.inMain and host.tabMinimized and not host.minimized,
        "Whispers is not the selected main tab")
    assert(host.hub:GetParent() == ui.container and host.hub:IsVisible(), "Whispers opened outside main")
    assert(not host.hubChrome:IsVisible(), "Duplicate room header")
    assert(not ui:GetSlidingMessageFrame(ChatFrame1):IsVisible(), "General transcript still visible")
    assert(not ChatFrame1Tab.selectionLine:IsShown(), "General still selected")
    assert(not ui.combatLogBar:IsVisible(), "Combat Log filters still visible")
    local pop = assert(ui.mainControls.hubActionButtons.PopOut, "Missing Pop out action")
    assert(pop:IsVisible() and pop:IsEnabled(), "Pop out inaccessible")
    return pop
end

local function checkBackgroundMark(tab)
    assert(tab.roomMark and tab.roomMark:IsVisible(), "Missing background Whispers icon")
    assertEquals("whispers", tab.roomMark.roomGlyph)
    assertFalse(tab.selectionLine and tab.selectionLine:IsShown(), "Background tab kept its underline")
    assertTrue(tab.roomMark:GetLeft() >= tab:GetLeft() - .5, "Icon outside tab")
    assertTrue(tab.roomMark:GetRight() <= tab:GetFontString():GetLeft() + .5, "Icon overlaps title")
end

local function checkBackground()
    assert(not wm.activeRoomTab and not host.inMain and host.tabMinimized and host.minimized,
        "Switching to a native tab discarded the room")
    assert(host.minimizedTab:IsVisible() and not host.hub:IsVisible(), "Room body stayed visible")
    checkBackgroundMark(host.minimizedTab)
end

local function popOut(width, height)
    checkMain():Click()
    assert(not host.inMain and not host.tabMinimized and not host.minimizedTab:IsVisible())
    assert(host.hub:IsVisible() and host.hubChrome:IsVisible() and host.hub:GetParent() ~= ui.container)
    assertAlmostEquals(width, host.hub:GetWidth())
    assertAlmostEquals(height, host.hub:GetHeight())
end

test("Closed Whispers shares the main body with General and Combat Log and pops out at its original size", function()
    showDock()
    local root = ui.container
    local collapsed = ui.mainControls.minimized or false
    local points, width = {}, root:GetWidth()
    local savedWidth = core.db.profile.frameWidth
    for i = 1, root:GetNumPoints() do points[i] = {root:GetPoint(i)} end
    local wasOpen = host.hub and host.hub:IsShown()
    local settings = host:Settings()
    local visible = core:GetModule("Config").options.args.chat.args.windows.args.combatLog.args.combatLogVisible
    local docked, shown, locked = ChatFrame2.isDocked, ChatFrame2:IsShown(), ChatFrame2.isLocked
    local previous, selected, enabledLog = SELECTED_CHAT_FRAME, FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK), visible.get()
    local cfg = host:HubSettings()
    local pane, dockedPane, layout = cfg.peoplePaneWidth, cfg.dockedPeoplePaneWidth, cfg.conversationLayout
    local cursor, pressed = GetCursorPosition, IsMouseButtonDown
    local enabled, mouseOver = settings.enabled, ui.dock.IsMouseOver
    local oldOrder = core.db.char.chatMainOrder
    core.db.char.chatMainOrder = nil
    local editor = ui:GetChatWindow(ChatFrame1).editBox
    local draft, caret = editor:GetText(), editor:GetCursorPosition()
    local archive = core.db.char.whisperArchive
    local ok, failure = pcall(function()
        settings.enabled = true
        -- A retained conversation keeps the closed shortcut available independently of earlier tests.
        core.db.char.whisperArchive = {
            ["WHISPER:nera"] = {kind="WHISPER", target="Nera", closed=true,
                lines={{"Meet at the inn", 1, .55, .86, receivedAt=100}}},
        }
        if not enabledLog then visible.set(nil, true) end
        if not docked then FCF_DockFrame(ChatFrame2) end
        ui:RefreshChatFrameLayout(ChatFrame2)
        cfg.peoplePaneWidth, cfg.dockedPeoplePaneWidth, cfg.conversationLayout = 197, nil, "list"
        host:OpenMessages()
        root:ClearAllPoints()
        root:SetPoint("TOP", UIParent, "TOP", 0, -1)
        resize(900)
        checkBubbles(false)
        checkArrows(host)
        local floatingWidth, floatingHeight = host.hub:GetWidth(), host.hub:GetHeight()
        host:CloseMessages()
        local shortcut = assert(wm.roomLaunchers and wm.roomLaunchers.whispers, "Missing Whispers shortcut")
        assertTrue(shortcut:IsVisible(), "Closing Whispers did not reveal its shortcut")
        checkInline(shortcut)
        checkTitle(shortcut)
        assertFalse(shortcut.roomMark and shortcut.roomMark:IsShown(), "Closed shortcut kept a room icon")
        assertFalse(shortcut.selectionLine and shortcut.selectionLine:IsShown(), "Closed shortcut is underlined")
        local label = shortcut:GetFontString()
        local idle = label:GetTextColor() * label:GetAlpha()
        shortcut:GetScript("OnEnter")(shortcut)
        assertTrue(label:GetTextColor() * label:GetAlpha() > idle, "Closed shortcut did not brighten on hover")
        shortcut:GetScript("OnLeave")(shortcut)
        assertAlmostEquals(idle, label:GetTextColor() * label:GetAlpha())
        shortcut:Click()
        assertTrue(host.hub:IsVisible() and not shortcut:IsVisible(), "Shortcut did not open Whispers")

        checkMain()
        assert(host.minimizedTab.roomMark and host.minimizedTab.roomMark:IsVisible(), "Missing selected icon")
        assertEquals(197, host:ConversationListWidth())
        local divider = assert(host.peopleDivider)
        assertTrue(divider:IsVisible(), "Missing docked sidebar divider")
        local x, y = divider:GetCenter()
        local scale = host.hub:GetEffectiveScale()
        GetCursorPosition = function() return x * scale, y * scale end
        IsMouseButtonDown = function(button) return button == "LeftButton" end
        divider:GetScript("OnMouseDown")(divider, "LeftButton")
        x = x + 26
        divider:GetScript("OnUpdate")(divider, .016)
        divider:GetScript("OnMouseUp")(divider, "LeftButton")
        GetCursorPosition, IsMouseButtonDown = cursor, pressed
        assertEquals(197, cfg.peoplePaneWidth)
        local paneWidth = host:ConversationListWidth()
        assertEquals(223, paneWidth)
        assertEquals(paneWidth, cfg.dockedPeoplePaneWidth)
        cfg.peoplePaneWidth = 181
        assert(wm:SetWindowDimension("main", "width", 368))
        assertAlmostEquals(ui.container:GetWidth(), host.hub:GetWidth())
        assertTrue(host:ConversationListWidth() < paneWidth, "Narrow room kept its wide column")
        assertEquals(paneWidth, cfg.dockedPeoplePaneWidth)
        assert(wm:SetWindowDimension("main", "width", 900))
        assertAlmostEquals(ui.container:GetWidth(), host.hub:GetWidth())
        ui.dock:UpdateTabOrder()
        host:LayoutHub()
        assertEquals(paneWidth, host:ConversationListWidth(), "Docked pane borrowed the floating preference")
        editor:SetText("Unsent guild plan")
        editor:SetCursorPosition(7)
        -- The main tabs can scroll entirely out of view behind a room.
        -- Exercise the actual native overflow buttons, including General
        -- when it is already Blizzard's selected receiver.
        for _, frame in ipairs({ChatFrame1, ChatFrame2}) do
            resize(240)
            local overflow = ui.dock.overflowButton
            assertTrue(overflow:IsVisible(), "No route to hidden native tabs")
            overflow:Click("LeftButton")
            local choice
            for _, button in ipairs(overflow.list.buttons) do
                if button.chatFrame == frame and button:IsVisible() then choice = button end
            end
            assert(choice, "Missing native tab in overflow")
            choice:Click("LeftButton")
            assert(not wm.activeRoomTab and not host.hub:IsVisible(), "Overflow left the room over native chat")
            assert(FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) == frame)
            resize(900)
            host.minimizedTab:Click()
            checkMain()
        end
        for i = 1, 2 do
            ChatFrame2Tab:Click("LeftButton")
            checkBackground()
            assert(ui.combatLogBar:IsVisible() and ChatFrame2Tab.selectionLine:IsVisible())
            host.minimizedTab:Click()
            checkMain()
            ChatFrame1Tab:Click("LeftButton")
            checkBackground()
            assertEquals("Unsent guild plan", editor:GetText(), "Native IM deactivation lost the draft")
            assertEquals(7, editor:GetCursorPosition(), "Native click moved the draft cursor")
            assertFalse(editor:HasFocus(), "Tab click took keyboard focus")
            assert(ui:GetSlidingMessageFrame(ChatFrame1):IsVisible() and ChatFrame1Tab.selectionLine:IsVisible())
            host.minimizedTab:Click()
            checkMain()
            assertEquals(paneWidth, host:ConversationListWidth())
        end
        popOut(floatingWidth, floatingHeight)
        assertEquals(181, cfg.peoplePaneWidth)
        assertEquals(181, host:ConversationListWidth())

        -- Drop after the native titles. An unspecified X can now insert
        -- Whispers before General and leave that order for unrelated tests.
        ui.dock.IsMouseOver = function() return true end
        local edge, anchor = ui.dock.scrollFrame:GetRight(), ui.dock:GetTop()
        local scale = ui.dock:GetEffectiveScale()
        GetCursorPosition = function() return (edge-2)*scale, (anchor-10)*scale end
        IsMouseButtonDown = function(button) return button == "LeftButton" end
        host:BeginHubMove(true)
        host:UpdateHubMove()
        assertTrue(wm.roomDropHint and wm.roomDropHint:IsVisible())
        IsMouseButtonDown = function() return false end
        host:StopHubMove(true)
        IsMouseButtonDown = pressed
        assertTrue(host.tabMinimized and not wm.roomDropHint:IsShown())
        checkInline(host.minimizedTab)
        ui:SetMainMinimized(true, true)
        assertTrue(host.minimizedTab:IsVisible(), "Collapsing General hid the minimized room")
        checkInline(host.minimizedTab)
        checkTitle(host.minimizedTab)
        ui:SetMainMinimized(false, true)
        host.minimizedTab:Click()
        assertEquals(paneWidth, host:ConversationListWidth())
        divider:GetScript("OnDoubleClick")(divider, "LeftButton")
        assertNil(cfg.dockedPeoplePaneWidth)
        assertEquals(181, host:ConversationListWidth())
        popOut(floatingWidth, floatingHeight)
    end)
    GetCursorPosition, IsMouseButtonDown = cursor, pressed
    core.db.char.whisperArchive = archive
    ui.dock.IsMouseOver = mouseOver
    core.db.char.chatMainOrder = oldOrder
    if (ui.mainControls.minimized or false) ~= collapsed then ui:SetMainMinimized(collapsed, true) end
    if host.hubMoving then host:StopHubMove() end
    if host.tabMinimized then host:CloseMessages() end
    if core.db.profile.frameWidth ~= savedWidth then wm:SetWindowDimension("main", "width", savedWidth) end
    cfg.peoplePaneWidth, cfg.dockedPeoplePaneWidth, cfg.conversationLayout = pane, dockedPane, layout
    if visible.get() ~= enabledLog then visible.set(nil, enabledLog) end
    FCF_SelectDockFrame(selected)
    editor:SetText(draft)
    editor:SetCursorPosition(caret)
    SELECTED_CHAT_FRAME = previous
    if not docked then
        FCF_UnDockFrame(ChatFrame2)
        FCF_SetLocked(ChatFrame2, locked)
        ChatFrame2:SetShown(shown)
        ui:RefreshChatFrameLayout(ChatFrame2)
    end
    root:ClearAllPoints()
    for _, point in ipairs(points) do root:SetPoint(unpack(point)) end
    if wasOpen then host:OpenMessages() else host:CloseMessages() end
    settings.enabled = enabled
    resize(width)
    assert(ok, failure)
end)

local function checkOverflowCount(button, hidden)
    assert(button:IsVisible() and button.sunderText:IsVisible(), "Missing overflow count")
    assertEquals(tostring(hidden), button.sunderText:GetText(), "Count must match the actual hidden tabs")
    assertEquals(3, #button.sunderDots)
    for i, dot in ipairs(button.sunderDots) do
        assert(dot:IsVisible() and dot:GetLeft() >= button:GetLeft() - .5, "Missing overflow dot")
        assert(dot:GetRight() <= button.sunderText:GetLeft() + .5, "Dots overlap count")
        if i > 1 then assert(dot:GetTop() <= button.sunderDots[i-1]:GetBottom() + .5, "Dots overlap") end
    end
    assert(button.sunderText:GetLeft()+button.sunderText:GetUnboundedStringWidth() <= button:GetRight() + .5,
        "Clipped overflow count")
end

local function openWhispersPicker()
    local dock = ui.dock
    local more = dock.overflowButton
    local hidden = #(dock.hiddenNativeTabs or {}) + #(dock.hiddenRoomTabs or {})
    checkOverflowCount(more, hidden)
    more:Click("LeftButton")
    local choice, count = nil, 0
    for _, row in ipairs(more.list.buttons) do
        if row:IsVisible() then
            count = count + 1
            -- The native tab stays shown inside the clipped scroll child.
            local tab = _G[row.chatFrame:GetName().."Tab"]
            local viewport = dock.scrollFrame
            local x = tab:GetLeft() - viewport.child:GetLeft() - viewport:GetHorizontalScroll()
            assert(x + tab:GetWidth() <= .5 or x >= viewport:GetRight() - viewport:GetLeft() - .5,
                "Visible native tab duplicated in More")
        end
    end
    for _, row in ipairs(more.list.roomButtons) do
        if row:IsVisible() then
            count = count + 1
            if row.roomID == "whispers" then choice = row end
        end
    end
    assertEquals(hidden, count, "More count disagrees with selectable rows")
    assert(choice and choice:GetText():find("Whispers", 1, true), "Missing Whispers choice")
    return choice
end

async_test("Whispers minimizes to a live gold unread tab and restores on click", function(done)
    showDock()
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
    local floatingWidth, floatingHeight = host.hub:GetWidth(), host.hub:GetHeight()
    local sender = FCF_OpenTemporaryWindow("WHISPER", "Aven", nil, false)
    C_Timer.After(0, function()
        local ok, failure = pcall(function()
            host:SelectConversation(sender, false)
            local action = assert(host.hubActionButtons.Minimize, "Missing Minimize action")
            assertTrue(action:IsVisible(), "Minimize is hidden in the Whispers header")
            local close = host.hubActionButtons.Close
            assert(not close or not close:IsVisible(), "Primary Whispers still offers Close")
            action:Click()
            assertTrue(host.tabMinimized and not host.hub:IsShown() and host.minimizedTab:IsVisible())
            checkInline(host.minimizedTab)
            checkTitle(host.minimizedTab)
            checkBackgroundMark(host.minimizedTab)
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
                        local pick = openWhispersPicker()
                        assert(pick.sunderBadge and pick.sunderBadge:IsVisible(), "Missing hidden unread badge")
                        assertEquals("1", pick.sunderBadge:GetText())
                        assertEquals(1, host.records[sender].unread, "Opening More acknowledged Whispers")
                        assert(not host.hub:IsVisible() and bubbles.badge:IsVisible())
                        ui.dock.overflowButton:Click("LeftButton")
                        -- Change the font while the room is behind the bubbles.
                        -- A correct button rectangle can mask a stale label width.
                        title.set(nil, 18)
                        resize(900)
                        assertFalse(ui.dock.overflowButton:IsVisible(), "More lingered when all tabs fit")
                        checkInline(tab)
                        checkTitle(tab)
                        checkBackgroundMark(tab)
                        assertTrue(tab:GetFontString():GetRight() <= tab.badge:GetLeft() + .5, "Title overlaps unread badge")
                        resize(240)
                        assertTrue(not tab:IsVisible() and bubbles.badge:GetText() == "1")
                        bubbles:Click()
                        assertTrue(host.hub:IsVisible() and host.selected == sender)
                        assert(tab:IsVisible() and tab.selectionLine:IsShown(), "Active room lost its title at compact width")
                        local viewport = ui.dock.scrollFrame
                        -- Compare in scroll-child coordinates. The simulator reports
                        -- rectangle anchors before applying the scrolling transform.
                        local left = tab:GetLeft() - viewport.child:GetLeft() - viewport:GetHorizontalScroll()
                        assert(left >= -.5 and left + tab:GetWidth() <= viewport:GetRight() - viewport:GetLeft() + .5,
                            "Active room clipped in overflow")
                        assertFalse(bubbles.badge:IsVisible(), "Read count lingered after restore")
                        checkMain()
                        assertNil(mountedCommands(host)["Close room"], "General still offers to close Whispers")
                        assert(ui:GetSlidingMessageFrame(sender):IsVisible(), "Missing selected whisper transcript")
                        assertEquals(0, host.records[sender].unread)
                        assert(ui:IsMessageInputAvailable(sender) and ui.inputFrame == sender, "Room lost Enter")
                        local editor = ui:GetChatWindow(sender).editBox
                        assert(not editor:HasFocus(), "Tab selection stole keyboard focus")
                        resize(900)
                        assert(tab:IsVisible() and not tab.badge:IsVisible())
                        ChatFrame1Tab:Click("LeftButton")
                        checkBackground()
                        assert(not ui:IsMessageInputAvailable(sender) and ui.inputFrame == ChatFrame1)
                        resize(240)
                        assertFalse(tab:IsVisible())
                        local stale = openWhispersPicker()
                        resize(900)
                        assertFalse(ui.dock.overflowButton.list:IsVisible(), "Stale More menu after widening")
                        stale:GetScript("OnClick")(stale)
                        checkBackground()
                        resize(240)
                        openWhispersPicker():Click("LeftButton")
                        assertFalse(ui.dock.overflowButton.list:IsVisible(), "More stayed open after selection")
                        checkMain()
                        assert(tab:IsVisible() and tab.selectionLine:IsShown() and host.selected == sender)
                        assertFalse(editor:HasFocus(), "Selecting Whispers through More stole keyboard focus")
                        local savedName = host:HubSettings().name
                        host:RenameWorkspace("Mythic Dungeon Coordinators")
                        local label = tab:GetFontString()
                        assert(label:GetText():find("…", 1, true) and label:GetUnboundedStringWidth() <= label:GetWidth()+.5,
                            "The selected custom title clipped mid-letter")
                        resize(900)
                        assertEquals("Mythic Dungeon Coordinators", label:GetText())
                        host:HubSettings().name = savedName
                        host:UpdateBadges()
                        assertFalse(ui.dock.overflowButton:IsVisible())
                        ChatFrame1Tab:Click("LeftButton")
                        checkBackground()
                        tab:Click()
                        popOut(floatingWidth, floatingHeight)
                        host.hubActionButtons.Minimize:Click()
                        assertTrue(host.minimizedTab == tab and tab:IsVisible())
                        checkTitle(tab)
                        tab:Click()
                        assert(tab:IsVisible() and host.selected == sender)
                        popOut(floatingWidth, floatingHeight)
                    end)
                end
                if host.tabMinimized then host:CloseMessages() end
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

test("Party dims while solo and recovers the active mark when grouped", function()
    showDock()
    local party = core:GetModule("PartyChat")
    local width, grouped = ui.container:GetWidth(), party.grouped
    local h = party.room
    local shown, minimized, tabbed = h and h.hub:IsShown(), h and h.minimized, h and h.tabMinimized
    local ok, failure = pcall(function()
        resize(900)
        -- The dungeon fixture can leave a floating group. Keep its roster,
        -- transcript and native channels intact while testing the two states.
        party:Open(false, true)
        local room = assert(party.room)
        room.hubActionButtons.Minimize:Click()
        local tab = assert(room.minimizedTab)
        local function paint(active)
            party.grouped = active
            wm:RefreshMinimizedTabs()
            assert(tab:IsVisible() and tab.roomMark:IsVisible())
            local title = tab:GetFontString()
            return title:GetTextColor() * title:GetAlpha(), tab.roomMark:GetAlpha()
        end
        local solo, dim = paint(false)
        local live, active = paint(true)
        assert(live > solo and active > dim, "Active Party inherited the solo style")
        assert(solo < .42, "Solo Party needs a quieter title")
        party.grouped = false
        tab:Click()
        assertEquals(live, tab:GetFontString():GetTextColor() * tab:GetFontString():GetAlpha())
        assert(mountedCommands(room)["Close room"])()
        local shortcut = assert(wm.roomLaunchers.party)
        assert(shortcut:IsVisible() and not tab:IsVisible())
        assertEquals(solo, shortcut:GetFontString():GetTextColor() * shortcut:GetFontString():GetAlpha())
        party.grouped = true
        wm:RefreshMinimizedTabs()
        assert(shortcut:IsVisible() and not tab:IsVisible(), "Changing membership undid Close")
        assertEquals(live, shortcut:GetFontString():GetTextColor() * shortcut:GetFontString():GetAlpha())
    end)
    party.grouped = grouped
    if party.room then
        if shown or tabbed then
            party:Open(false, true)
            if tabbed then wm:SetTabMinimized(party.room, true)
            elseif minimized then party.room:SetMinimized(true, true) end
        else party:CloseRoom() end
    end
    resize(width)
    assert(ok, failure)
end)

test("Trade keeps Minimize at the edge and Close in the floating and mounted menus", function()
    showDock()
    local trade = core:GetModule("TradeChat")
    local width, saved = ui.container:GetWidth(), core.db.char.tradeChat
    local motion, edge = core.db.profile.chatMotion, ui.mainControls:HubSettings().minimizeEdge
    core.db.profile.chatMotion = "off"
    core.db.char.tradeChat = {}
    local ok, failure = pcall(function()
        resize(900)
        exerciseArrows(ui.mainControls)
        assertTrue(trade:Open())
        local room = trade.room
        local buttons = room.hubActionButtons
        assert(not buttons.Close:IsVisible())
        exerciseArrows(room)
        local fonts, close = core:GetModule("Fonts")
        local original = fonts.CreateContextMenu
        function fonts:CreateContextMenu(owner, build)
            local menu = {CreateTitle=function() end, CreateDivider=function() end}
            function menu:CreateButton(name, callback)
                if name == "Close window" then close = callback end
                return self
            end
            build(owner, menu)
        end
        local opened, err = pcall(room.WorkspaceMenu, room, buttons.Windows)
        fonts.CreateContextMenu = original
        assert(opened, err)
        assert(close, "Trade lost its menu Close action")()
        assertFalse(trade:IsTradeOpen())
        assertTrue(trade:Open())
        room.hubActionButtons.Minimize:Click()
        local tab = assert(room.minimizedTab)
        assert(tab:IsVisible() and trade:IsTradeOpen())
        tab:Click()
        assert(wm.activeRoomTab == room and room.hub:IsVisible())
        local command = assert(mountedCommands(room)["Close room"], "Trade lost Close under General")
        command()
        assert(not trade:IsTradeOpen() and not tab:IsVisible() and not wm.activeRoomTab)
    end)
    if ui.mainControls.minimized then ui:SetMainMinimized(false, true) end
    core.db.profile.chatMotion, ui.mainControls:HubSettings().minimizeEdge = motion, edge
    trade:CloseRoom()
    core.db.char.tradeChat = saved
    resize(width)
    assert(ok, failure)
end)

test("More preserves saved native order across resize and excludes disabled Combat Log", function()
    showDock()
    local trade, profile = core:GetModule("TradeChat"), core.db.profile
    local width, order, saved = ui.container:GetWidth(), profile.tabOrder, core.db.char.tradeChat
    local visible = core:GetModule("Config").options.args.chat.args.windows.args.combatLog.args.combatLogVisible
    local enabled, docked, shown, locked = visible.get(), ChatFrame2.isDocked, ChatFrame2:IsShown(), ChatFrame2.isLocked
    local previous, selected = SELECTED_CHAT_FRAME, FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    local viewport, more = ui.dock.scrollFrame, ui.dock.overflowButton
    local general, counts = ChatFrame1Tab, profile.tabUnreadCount
    local priorCount = general.sunderUnreadCount or 0
    local function inside(tab)
        if not tab:IsVisible() then return false end
        local x = tab:GetLeft() - viewport.child:GetLeft() - viewport:GetHorizontalScroll()
        local span = viewport:GetRight() - viewport:GetLeft()
        if x + tab:GetWidth() <= .5 or x >= span - .5 then return false end
        assert(x >= -.5 and x + tab:GetWidth() <= span + .5, "Partially visible tab")
        return true
    end
    local function checkWide()
        resize(900)
        assertFalse(more:IsVisible(), "More persisted at full width")
        assert(inside(ChatFrame2Tab) and inside(ChatFrame1Tab), "Missing full-width native tabs")
        checkBubbles(true)
        assert(ChatFrame2Tab:GetRight() <= ChatFrame1Tab:GetLeft() + .5, "Reordered native tabs")
        local seam = wm.roomShortcut.icon:GetLeft() - ChatFrame2Tab.Text:GetRight()
        assert(math.abs(seam - 17) < .5, "Reordered Combat Log to General gap was "..seam)
        local edge = general.unreadText and general.unreadText:IsShown() and general.unreadText or general.Text
        assert(math.abs(general:GetRight() - edge:GetRight() - 8) < .5, "Unequal General trailing inset")
        assertEquals("ChatFrame2,ChatFrame1", table.concat(profile.tabOrder, ","))
    end
    core.db.char.tradeChat = {}
    profile.tabOrder = {"ChatFrame2", "ChatFrame1"}
    local ok, failure = pcall(function()
        if not enabled then visible.set(nil, true) end
        if not docked then FCF_DockFrame(ChatFrame2) end
        ui:RefreshChatFrameLayout(ChatFrame2)
        resize(900)
        assertTrue(trade:Open())
        trade.room.hubActionButtons.Minimize:Click()
        trade.room.minimizedTab:Click()
        checkWide()
        local original, owner = wm.ShowRoomMenu
        function wm:ShowRoomMenu(button) owner = button end
        local clicked, err = pcall(wm.roomShortcut.Click, wm.roomShortcut, "RightButton")
        wm.ShowRoomMenu = original
        assert(clicked, err)
        assert(owner == wm.roomShortcut and wm.activeRoomTab == trade.room,
            "Reordered bubbles did not open the picker independently of tab selection")
        -- Derive the expected omissions from the full row, independently of the picker.
        local rooms = {}
        for _, button in ipairs({viewport.child:GetChildren()}) do
            if button.roomID and inside(button) then rooms[#rooms + 1] = button end
        end
        table.sort(rooms, function(a, b) return a:GetLeft() < b:GetLeft() end)
        for _, showLog in ipairs({true, false}) do
            if visible.get() ~= showLog then visible.set(nil, showLog) end
            resize(240)
            assert(inside(trade.room.minimizedTab), "Selected Trade lost its place")
            assert(not inside(ChatFrame2Tab), "Expected Combat Log in More at 240")
            assert(inside(ChatFrame1Tab) == wm.roomShortcut:IsVisible(), "General lost its bubbles at 240")
            -- At 240 the compact General can fit beside Trade. Also exercise
            -- the narrower case with both native choices forced into More.
            resize(200)
            assert(inside(trade.room.minimizedTab), "Selected Trade lost its place at 200")
            assert(not inside(ChatFrame2Tab) and not inside(ChatFrame1Tab), "Expected only Trade at 200")
            assert(not wm.roomShortcut:IsVisible() or (wm.roomShortcut:GetParent() == viewport.child and not inside(wm.roomShortcut)), "Bubbles remained when General was omitted")
            if not showLog then assertFalse(ChatFrame2Tab:IsShown()) end
            local native = showLog and {ChatFrame2, ChatFrame1} or {ChatFrame1}
            local omitted = {}
            for _, button in ipairs(rooms) do
                if not inside(button) then omitted[#omitted + 1] = button.roomID end
            end
            local count = #native + #omitted
            checkOverflowCount(more, count)
            more:Click("LeftButton")
            local rows = {}
            for _, pool in ipairs({more.list.buttons, more.list.roomButtons}) do
                for _, row in ipairs(pool) do
                    if row:IsVisible() then rows[#rows + 1] = row end
                end
            end
            table.sort(rows, function(a, b) return a:GetTop() > b:GetTop() end)
            assertEquals(count, #rows)
            for i, row in ipairs(rows) do
                if i > 1 then assert(rows[i-1]:GetBottom() >= row:GetTop() - .5, "Picker rows overlap") end
                if native[i] then
                    assert(row.chatFrame == native[i], "Native choice out of saved order")
                    local tab = _G[native[i]:GetName().."Tab"]
                    assertEquals(tab.Text:GetText(), row:GetFontString():GetText(), "Wrong native choice label")
                else
                    assertEquals(omitted[i - #native], row.roomID)
                end
            end
            more:Click("LeftButton")
            assertEquals("ChatFrame2,ChatFrame1", table.concat(profile.tabOrder, ","))
        end
        visible.set(nil, true)
        checkWide()

        -- Keep Combat Log selected so General and a hidden Trade tab can both be unread.
        ChatFrame2Tab:Click("LeftButton")
        profile.tabUnreadCount = true
        general:SetUnreadCount(105)
        trade.unread = 42
        trade:UpdateUnread()
        local badge, count = wm.roomShortcut.badge, general.unreadText
        for n = 540, 300, -10 do
            resize(n)
            if not trade.room.minimizedTab:IsVisible() then break end
        end
        assert(inside(general) and badge:IsVisible() and count:IsVisible(), "Missing simultaneous counts")
        assertEquals("42", badge:GetText())
        assertEquals("99+", count:GetText())
        assert(badge:GetRight() < general.Text:GetLeft() and general.Text:GetRight() < count:GetLeft()
            and count:GetRight() <= general:GetRight() + .5, "Expected bubbles, hidden count, General, native count")
        resize(900)
        assert(trade.room.minimizedTab:IsVisible() and not badge:IsVisible(), "Visible Trade still counted on bubbles")
        assert(count:IsVisible() and count:GetText() == "99+", "Showing Trade cleared General")
        general:Click("LeftButton")
        assertFalse(count:IsVisible(), "Selecting General retained its count")
    end)
    profile.tabUnreadCount = counts
    general:SetUnreadCount(priorCount)
    more.list:Hide()
    trade:CloseRoom()
    core.db.char.tradeChat, profile.tabOrder = saved, order
    if visible.get() ~= enabled then visible.set(nil, enabled) end
    FCF_SelectDockFrame(selected)
    SELECTED_CHAT_FRAME = previous
    if not docked then
        FCF_UnDockFrame(ChatFrame2)
        FCF_SetLocked(ChatFrame2, locked)
        ChatFrame2:SetShown(shown)
        ui:RefreshChatFrameLayout(ChatFrame2)
    end
    resize(width)
    assert(ok, failure)
end)
