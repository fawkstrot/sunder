local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local wm, ui = core.Components.WindowManager, core:GetModule("UIManager")
local party, trade = core:GetModule("PartyChat"), core:GetModule("TradeChat")

local function resize(width)
    ui.container:SetWidth(width)
    ui.dock:SetWidth(width)
    ui.dock:UpdateTabOrder()
end

local function snapshot(controller)
    local h = controller.room
    if not h then return {} end
    return {open=h.hub:IsShown(), minimized=h.minimized, tabbed=h.tabMinimized,
        point={h.hub:GetPoint(1)}, width=h.hub:GetWidth(), height=h.hub:GetHeight()}
end

local function restore(controller, state)
    local h = controller.room
    if not h then return end
    if h.tabGroup then wm:RemoveGroupMember(h) end
    controller:CloseRoom()
    if state.point then
        h.hub:ClearAllPoints()
        h.hub:SetPoint(unpack(state.point))
        h.hub:SetSize(state.width, state.height)
    end
    if state.open or state.tabbed then
        if controller == party then party:Open(false, true) else trade:Open(true) end
        if state.tabbed then wm:SetTabMinimized(h, true)
        elseif state.minimized then h:SetMinimized(true, true) end
    end
end

local function withRooms(check)
    local profile, char = core.db.profile, core.db.char
    local groups, mainOrder, order = char.chatWindowGroups, char.chatMainOrder, profile.tabOrder
    local p, t = snapshot(party), snapshot(trade)
    local oldParty, oldTrade = char.partyChat, char.tradeChat
    local motion, width = profile.chatMotion, ui.container:GetWidth()
    local choice, selected = wm.lastTabChoice, profile.selectedTab
    local input, previous = ui.inputFrame, SELECTED_CHAT_FRAME
    local editor, draft, caret
    local ok, failure = pcall(function()
        char.chatWindowGroups, char.chatMainOrder, profile.tabOrder = nil, nil, CopyTable(order or {})
        char.partyChat, char.tradeChat = CopyTable(oldParty or {}), CopyTable(oldTrade or {})
        profile.chatMotion = "off"
        ui.dock:QuickShow() -- The returning tabs need a visible destination.
        resize(900)
        assert(party:Open(false, true) and trade:Open(true), "Could not open Party and Trade")
        local a, b = party.room, trade.room
        editor = ui:GetChatWindow(party.frame).editBox
        draft, caret = editor:GetText(), editor:GetCursorPosition()
        local general = ui:GetChatWindow(ChatFrame1).editBox
        local focus, mainFocus = editor:HasFocus(), general:HasFocus()
        editor:SetText("Unsent Party draft")
        assert(wm:SetWindowPosition("trade", "TOPLEFT", 25, -25))
        local x, y = a.hub:GetLeft(), a.hub:GetTop()
        assert(wm:JoinWindows(b, a, a, false), "Could not join Trade before Party")
        assert(a.tabGroup == b.tabGroup and b.tabGroup.active == b, "Dropped tab was not selected")
        assert(b.tabGroup.members[1] == b and b.tabGroup.members[2] == a, "Wrong insertion order")
        assert(math.abs(b.hub:GetLeft()-x) < 1 and math.abs(b.hub:GetTop()-y) < 1, "Destination moved")
        check(a, b)
        assert(editor:GetText() == "Unsent Party draft", "Lost the inactive Party draft")
        assert(editor:HasFocus() == focus and general:HasFocus() == mainFocus, "Window action moved keyboard focus")
    end)
    if editor then
        editor:SetText(draft)
        editor:SetCursorPosition(caret)
    end
    restore(trade, t)
    restore(party, p)
    char.partyChat, char.tradeChat = oldParty, oldTrade
    char.chatWindowGroups, char.chatMainOrder, profile.tabOrder = groups, mainOrder, order
    wm.lastTabChoice, profile.selectedTab, profile.chatMotion = choice, selected, motion
    resize(width)
    ui.inputFrame, SELECTED_CHAT_FRAME = input, previous
    assert(ok, failure)
end

local function checkPair(active, other)
    local selected, background
    for _, button in ipairs(active.groupButtons) do
        if button:IsVisible() then
            if button.host == active then selected = button end
            if button.host == other then background = button end
        end
    end
    assert(selected and background, "Missing live group buttons")
    assert(selected.selectionLine and selected.selectionLine:IsVisible(), "Missing active accent")
    assert(not (background.selectionLine and background.selectionLine:IsShown()), "Duplicate accent")
    assert(wm:GroupRoot(active):IsVisible() and not wm:GroupRoot(other):IsVisible(), "Wrong body visible")
    assert(wm:IsParked(other) and not wm:IsParked(active), "Wrong parked member")
    return selected, background
end

local function checkSolo(h)
    assert(not h.tabGroup and h.hub:IsVisible() and h.hubTitle:IsVisible(), "Singleton lost its title")
    assert(not (h.hubChrome.selectionLine and h.hubChrome.selectionLine:IsShown()), "Singleton kept the accent")
    for _, button in ipairs(h.groupButtons or {}) do
        assert(not button:IsVisible(), "Singleton kept a group tab")
    end
    assert(not (h.groupOverflow and h.groupOverflow:IsVisible()), "Singleton kept group overflow")
end

test("Floating Party and Trade switch, collapse and return in order, then pop out separately", function()
    withRooms(function(a, b)
        local selected, other = checkPair(b, a)
        assert(selected:GetRight() <= other:GetLeft() + .5, "Group buttons out of order")
        local frame = party.frame
        local editor = ui:GetChatWindow(frame).editBox
        assert(not ui:IsMessageInputAvailable(frame), "Parked Party accepted Enter")
        other:Click()
        checkPair(a, b)
        assert(party.frame == frame and ui:GetChatWindow(frame).editBox == editor and editor:GetText() == "Unsent Party draft",
            "Switching replaced the Party editor or draft")
        local buttons = a.hubActionButtons
        buttons.CollapseBottom:Click()
        assert(a.minimized and not a.hubContent:IsVisible() and not b.hub:IsVisible(), "Collapse exposed a body")
        local up, down = buttons.CollapseTop, buttons.CollapseBottom
        assert(up:IsVisible() ~= down:IsVisible(), "Expected one group restore action")
        local restoreButton = up:IsVisible() and up or down
        assertEquals("collapse-up", restoreButton.actionKey)
        restoreButton:Click()
        checkPair(a, b)
        assert(not a.minimized and a.hubContent:IsVisible(), "Party failed to expand")
        buttons.Minimize:Click()
        ui.dock:UpdateTabOrder()
        assert(a.tabMinimized and b.tabMinimized and not a.tabGroup and not b.tabGroup, "Minus split the group")
        assert(a.minimizedTab:IsVisible() and b.minimizedTab:IsVisible())
        assert(b.minimizedTab:GetRight() <= a.minimizedTab:GetLeft() + .5, string.format(
            "General reordered the group, Trade right %.1f, Party left %.1f", b.minimizedTab:GetRight(), a.minimizedTab:GetLeft()))
        b.minimizedTab:Click()
        assert(wm.activeRoomTab == b)
        ui.mainControls.hubActionButtons.PopOut:Click()
        checkSolo(b)
        assert(a.tabMinimized and a.minimizedTab:IsVisible() and not a.hub:IsVisible(), "Pop out took Party along")
    end)
end)

test("Reversing a group preserves the rectangle, draft and next tab", function()
    withRooms(function(a, b)
        core:SetChatMotion("normal")
        local start = b.tabGroup.rect.height
        local top = b.hub:GetTop()
        local button = b.hubActionButtons.CollapseTop
        button:Click()
        for _, delta in ipairs({.12, .04, .06}) do
            b.hub:GetScript("OnUpdate")(b.hub, delta)
            local current = b.hub:GetHeight()
            button:Click()
            assert(math.abs(current - b.hub:GetHeight()) < .5, "Reversal moved the drawn edge")
            assert(math.abs(top - b.hub:GetTop()) < .5, "Pinned group edge moved")
            assert(math.abs(start - b.tabGroup.rect.height) < .5, "Stored temporary height")
        end
        local bottom = b.hub:GetBottom()
        local down = b.hubActionButtons.CollapseBottom
        assert(down:IsShown())
        down:Click()
        assert(math.abs(bottom - b.hub:GetBottom()) < .5, "Changing direction jumped the group")
        b.hub:GetScript("OnUpdate")(b.hub, .12)
        assert(math.abs((bottom + top - start) / 2 - b.hub:GetBottom()) < .5, "Bottom edge drift")
        down:Click()
        b.hub:GetScript("OnUpdate")(b.hub, .25)
        assert(math.abs(top - b.hub:GetTop()) < .5 and math.abs(start - b.hub:GetHeight()) < .5, "Expanded rectangle changed")
        button:Click()
        b.hub:GetScript("OnUpdate")(b.hub, .09)
        button:Click()
        local _, other = checkPair(b, a)
        other:Click()
        checkPair(a, b)
        assert(not b.hub:GetScript("OnUpdate") and not core.chatTransitions[b.hub], "Parked Trade kept animating")
        assert(math.abs(start - a.tabGroup.rect.height) < .5, "Selection resized the group")
        core:SetChatMotion("off")
    end)
end)

-- Simulate the pointer only. The group button and the live shared driver
-- must handle the held drag and its release, including the insertion cue.
local function dragToLog(button, source, target)
    local header = wm:GroupHeader(target)
    local cursor, mouse, over, mainOver = GetCursorPosition, IsMouseButtonDown, header.IsMouseOver, ui.dock.IsMouseOver
    local sourceHeader = wm:GroupHeader(source)
    local sourceOver = sourceHeader.IsMouseOver
    local x, y = button:GetCenter()
    local held = true
    local ok, failure = pcall(function()
        GetCursorPosition = function() return x * UIParent:GetEffectiveScale(), y * UIParent:GetEffectiveScale() end
        IsMouseButtonDown = function(key) return held and key == "LeftButton" end
        ui.dock.IsMouseOver = function() return false end
        sourceHeader.IsMouseOver = function() return false end
        header.IsMouseOver = function() return x >= header:GetLeft() and x <= header:GetRight() end
        button:GetScript("OnDragStart")(button, "LeftButton")
        x, y = header:GetLeft()+4, select(2, header:GetCenter())
        local driver = assert(wm.groupDragDriver, "Missing group drag driver")
        driver:GetScript("OnUpdate")(driver, .016)
        local hint = wm.groupDropHint
        assert(header:IsVisible(), "Detached header is hidden")
        assert(header:IsMouseOver(), "Pointer missed detached header")
        assert(wm:CanGroup(target,true), "Detached target rejected grouping")
        assert(hint and hint:IsVisible(), "Missing insertion cue")
        assert(hint.target == header, "Wrong insertion destination")
        assert(hint.before == target, string.format("Missed first slot at %.1f, header %.1fâ€“%.1f, tab %.1fâ€“%.1f, visible %s",
            x, header:GetLeft(), header:GetRight(), header.tab:GetLeft(), header.tab:GetRight(), tostring(header.tab:IsVisible())))
        assert(not target.tabGroup and source.tabGroup, "Group changed before release")
        held = false
        button:GetScript("OnDragStop")(button, "LeftButton")
        assert(not hint:IsVisible() and not driver:GetScript("OnUpdate"), "Drag stayed active after release")
    end)
    GetCursorPosition, IsMouseButtonDown = cursor, mouse
    header.IsMouseOver, ui.dock.IsMouseOver, sourceHeader.IsMouseOver = over, mainOver, sourceOver
    if not ok and held then
        local stop = button:GetScript("OnDragStop")
        if stop then stop(button, "LeftButton") end
    end
    assert(ok, failure)
end

test("Switching rooms directly from a moved folded strip restores the expanded rectangle", function()
    withRooms(function(a,b)
        local height=b.hub:GetHeight()
        for _,edge in ipairs({"CollapseTop","CollapseBottom"}) do
            local left,top=142,UIParent:GetHeight()-99
            a,b=b,a
            a.hubActionButtons[edge]:Click()
            assert(a.minimized,"Expected a folded strip")
            a:BeginHubMove(true)
            assert(a.hubMoving,"Cannot begin a folded group move")
            local offset=edge=="CollapseBottom" and height-a.hub:GetHeight() or 0
            a.hub:ClearAllPoints()
            a.hub:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",left,top-offset)
            a:StopHubMove(true)
            assert(wm:SelectGroupTab(b),"Select a different tab without clicking restore")
            checkPair(b,a)
            assert(math.abs(b.hub:GetLeft()-left)<1 and math.abs(b.hub:GetTop()-top)<1,
                "The selected room lost its new anchor")
            assert(math.abs(b.hub:GetHeight()-height)<1,"The folded strip changed the expanded height")
        end
    end)
end)

local function withNative(check)
    withRooms(function(a, b)
        local option = core:GetModule("Config").options.args.chat.args.windows.args.combatLog.args.combatLogVisible
        local enabled, shown = option.get(), select(7, FCF_GetChatWindowInfo(2))
        local docked, visible, locked = ChatFrame2.isDocked, ChatFrame2:IsShown(), ChatFrame2.isLocked
        local previous, selected = SELECTED_CHAT_FRAME, FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
        local width, height = ChatFrame2:GetWidth(), ChatFrame2:GetHeight()
        local points = {}
        for i = 1, ChatFrame2:GetNumPoints() do points[i] = {ChatFrame2:GetPoint(i)} end
        local native
        local ok, failure = pcall(function()
            if not enabled then option.set(nil, true) end
            SetChatWindowShown(2, true)
            if not docked then FCF_DockFrame(ChatFrame2) end
            ui:RefreshChatFrameLayout(ChatFrame2)
            local log = ui:GetSlidingMessageFrame(ChatFrame2)
            local filters = Blizzard_CombatLog_CurrentSettings
            native = assert(wm:DetachGroupFrame(ChatFrame2), "Could not detach Combat Log")
            assert(wm:PlaceGroupFrame(native, {left=25, top=UIParent:GetHeight()-50, width=720, height=360}))
            native.nativeHeader:QuickShow()
            check(a, b, native, log, filters)
        end)
        if native and native.tabGroup then wm:RemoveGroupMember(native) end
        if not ChatFrame2.isDocked then FCF_DockFrame(ChatFrame2) end
        ui:RefreshChatFrameLayout(ChatFrame2)
        if option.get() ~= enabled then option.set(nil, enabled) end
        FCF_SelectDockFrame(selected)
        SELECTED_CHAT_FRAME = previous
        if not docked then
            FCF_UnDockFrame(ChatFrame2)
            ChatFrame2:ClearAllPoints()
            for _, point in ipairs(points) do ChatFrame2:SetPoint(unpack(point)) end
            ChatFrame2:SetSize(width, height)
        end
        FCF_SetLocked(ChatFrame2, locked)
        SetChatWindowShown(2, shown == true or shown == 1)
        ChatFrame2:SetShown(visible)
        ui:RefreshChatFrameLayout(ChatFrame2)
        assert(ok, failure)
    end)
end

test("Detaching and resizing fits the native title between its inset and actions", function()
    withNative(function(_, _, native)
        local header, tab = native.nativeHeader, ChatFrame2Tab
        local original = tab.Text:GetText()
        local long = "Expedition dispatches from the Eastern Kingdoms"
        local ok, failure = pcall(function()
            assert(math.abs(tab.titleIcon:GetLeft() - tab:GetLeft() - wm:HeaderTextPadding()) < .5,
                "Detached mark kept a shared dock margin")
            tab.Text:SetText(long)
            tab:UpdateTextLayout()
            for _, width in ipairs({296, 720, 280, 720}) do
                assert(wm:PlaceGroupFrame(native, {left=25, top=UIParent:GetHeight()-50, width=width, height=260}))
                local short = tab.sunderShortTitle and tab.sunderShortTitle:IsShown()
                local label = short and tab.sunderShortTitle or tab.Text
                local edge = header:GetRight()-header.windowActionWidth
                assert(tab:GetRight() <= edge + .5 and label:GetLeft()+label:GetUnboundedStringWidth() <= edge + .5,
                    ("Detached title at %d, header %.1f, tab right %.1f, text %.1f + %.1f, edge %.1f, shortened %s")
                        :format(width, header:GetWidth(), tab:GetRight(), label:GetLeft(),
                            label:GetUnboundedStringWidth(), edge, tostring(short)))
                assert((width < 720) == (not not short) and tab.Text:GetText() == long, "Title did not refit")
                assert(label:GetWidth()+.5 >= label:GetUnboundedStringWidth(), "Native label still clipped after resize")
            end
        end)
        tab.Text:SetText(original)
        tab:UpdateTextLayout()
        assert(ok, failure)
    end)
end)

test("Moving Trade onto Combat Log leaves Party alone and keeps the native filters", function()
    withNative(function(a, b, native, log, filters)
        local button = checkPair(b, a)
        dragToLog(button, b, native)
        checkSolo(a)
        local active, other = checkPair(b, native)
        assert(active:GetRight() <= other:GetLeft() + .5, "Ignored insertion marker")
        assert(not log.viewport:IsVisible() and not ui.combatLogBar:IsVisible(), "Parked log leaked")
        other:Click()
        checkPair(native, b)
        assert(log.nativeCombatLog and ui:GetSlidingMessageFrame(ChatFrame2) == log and log.viewport:IsVisible())
        assert(ui.combatLogBar:IsVisible() and Blizzard_CombatLog_CurrentSettings == filters, "Lost native filters")
        assert(not ChatFrame2.isDocked and ChatFrame1.isDocked, "Selection changed Blizzard docking")
        local minus = native.hubActionButtons.Minimize
        assert(minus:IsVisible() and not native.hubActionButtons.Dock:IsVisible(), "Wrong grouped native controls")
        minus:Click()
        ui.dock:UpdateTabOrder()
        assert(ChatFrame2.isDocked and b.tabMinimized and not b.tabGroup and not native.tabGroup,
            "Native minus did not return both tabs to General")
        assert(b.minimizedTab:IsVisible() and ChatFrame2Tab:IsVisible())
        assert(b.minimizedTab:GetRight() <= ChatFrame2Tab:GetLeft() + .5, "Mixed tabs lost their order")
        checkSolo(a)
    end)
end)

test("Moving a collapsed Combat Log keeps the full group rectangle through selection and restore", function()
    withNative(function(a,b,native)
        assert(wm:JoinWindows(native,b))
        local frame,dock=ChatFrame2,native.nativeHeader
        for index,action in ipairs({"CollapseTop","CollapseBottom"}) do
            assert(wm:SelectGroupTab(native))
            local width,height=frame:GetWidth(),frame:GetHeight()
            native.hubActionButtons[action]:Click()
            assert(native.minimized and native.tabGroup.active==native)
            local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
            local header=wm:HeaderHeight()
            local left,top=UIParent:GetWidth()-width*scale-40*index,UIParent:GetHeight()-70*index
            -- Substitute only the native pointer displacement. Release through
            -- the detached header with no insertion target.
            assert(dock:StartWindowDrag(true))
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",left/scale,(top-header)/scale)
            dock:StopWindowDrag(true)
            local expected={left=left,top=top,width=width*scale,height=height*scale+header}
            local function check(rect,phase)
                for key,value in pairs(expected) do
                    assert(math.abs(rect[key]-value)<1.5, action.." "..phase.." "..key.." expected "..value.." got "..rect[key])
                end
            end
            check({left=frame:GetLeft()*scale,top=frame:GetTop()*scale+header,
                width=frame:GetWidth()*scale,height=frame:GetHeight()*scale+header},"native")
            check(native.tabGroup.layout.rect,"saved")
            assert(wm:SelectGroupTab(a))
            local function checkRoom(phase)
                check({left=a.hub:GetLeft(),top=a.hub:GetTop(),width=a.hub:GetWidth(),height=a.hub:GetHeight()},phase)
            end
            checkRoom("selected")
            wm:ChangeGroupProfile("OnProfileChanged")
            wm:RestoreWindowGroups()
            assert(a.tabGroup and native.tabGroup==a.tabGroup and a.tabGroup.active==a)
            checkRoom("restored")
        end
    end)
end)

test("A refused late Combat Log restore leaves its two live siblings usable", function()
    withNative(function(a,b,native)
        assert(wm:JoinWindows(native,b))
        wm:ChangeGroupProfile("OnProfileChanged")
        local hosts, place = wm.NativeGroupHosts, wm.PlaceGroupFrame
        wm.NativeGroupHosts = function() return {} end
        local ok, reason = pcall(wm.RestoreWindowGroups,wm)
        wm.NativeGroupHosts = hosts
        assert(ok,reason)
        local group = assert(b.tabGroup)
        assert(group == a.tabGroup and #group.members==2 and not native.tabGroup)
        wm.PlaceGroupFrame = function() return false end
        ok, reason = pcall(wm.RestoreWindowGroups,wm)
        wm.PlaceGroupFrame = place
        assert(ok,reason)
        assert(group == b.tabGroup and group == a.tabGroup and #group.members==2 and not native.tabGroup,
            "Late placement failure removed a healthy group")
        wm:RestoreWindowGroups()
        assert(group == b.tabGroup and group == native.tabGroup and group.active==native)
        checkPair(native,b)
    end)
end)

test("A native tab with a different scale preserves the outer group rectangle", function()
    withNative(function(a,b,native)
        local scale=ChatFrame2:GetScale()
        local rect=b.tabGroup.rect
        local ok, reason=pcall(function()
            ChatFrame2:SetScale(1.25)
            assert(wm:JoinWindows(native,b))
            for i=1,3 do
                assert(wm:SelectGroupTab(b) and wm:SelectGroupTab(native))
                local result=b.tabGroup.rect
                for _,key in ipairs({"width","height","top","left"}) do
                    assert(math.abs(result[key]-rect[key])<1.5,
                        "Scale drift in "..key.." from "..rect[key].." to "..result[key])
                end
            end
        end)
        ChatFrame2:SetScale(scale)
        assert(ok,reason)
    end)
end)

test("Closing an active room cannot dissolve a remaining native and room pair during combat", function()
    withNative(function(a,b,native)
        assert(wm:JoinWindows(native,b,a))
        assert(wm:SelectGroupTab(b))
        local oldCombat=InCombatLockdown
        InCombatLockdown=function()return true end
        local ok,reason=pcall(wm.RemoveGroupMember,wm,b)
        InCombatLockdown=oldCombat
        assert(ok,reason)
        assert(not b.tabGroup and a.tabGroup and a.tabGroup==native.tabGroup,"Removing the active room lost both sibling tabs")
        checkPair(a,native)
        assert(wm:SelectGroupTab(native))
        checkPair(native,a)
    end)
end)

-- A refused placement may leave a visible shell in the wrong parent even
-- when the saved membership still looks right. Check both presentations.
local function unchanged(host)
    local root = wm:GroupRoot(host)
    local parent, shown = root:GetParent(), root:IsVisible()
    -- A parked presentation can have no resolved screen coordinates.
    -- Check its actual anchor owner too, including a native body.
    local frame = host.nativeHeader and host.nativeSource() or root
    local point = {frame:GetPoint(1)}
    local x, y, width, height = root:GetLeft(), root:GetBottom(), root:GetWidth(), root:GetHeight()
    local function same(a, b) return a == b or a and b and math.abs(a-b) < 1 end
    return function()
        assert(wm:GroupRoot(host) == root and root:GetParent() == parent and root:IsVisible() == shown,
            "Rejected transfer changed the presentation owner")
        local left, bottom, w, h = root:GetLeft(), root:GetBottom(), root:GetWidth(), root:GetHeight()
        assert(same(left,x) and same(bottom,y) and same(width,w) and same(height,h),
            "Rejected transfer changed the window geometry of "..tostring(wm:GroupID(host)).." from "
            ..tostring(x)..","..tostring(y)..","..tostring(width)..","..tostring(height).." to "
            ..tostring(left)..","..tostring(bottom)..","..tostring(w)..","..tostring(h))
        if not x or not y then
            local current = {frame:GetPoint(1)}
            for i = 1, 5 do assert(point[i] == current[i], "Rejected transfer changed the parked anchor") end
        end
    end
end

local function refuseDock(active, frame)
    local original, calls = FCF_DockFrame, 0
    local selected = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    local order = table.concat(core.db.profile.tabOrder, ",")
    FCF_DockFrame = function(target, ...)
        if target ~= frame then return original(target, ...) end
        calls = calls + 1
    end
    local ok, result = pcall(wm.MinimizeGroup, wm, active)
    FCF_DockFrame = original
    assert(ok, result)
    assert(calls == 1 and not result and not frame.isDocked, "Dock refusal was ignored")
    assert(FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) == selected, "Rejected return changed the main selection")
    assertEquals(order, table.concat(core.db.profile.tabOrder, ","), "Rejected return changed the native order")
end

test("Rejected Combat Log docking preserves the active mixed group and allows a retry", function()
    withNative(function(a, b, native, log)
        assert(wm:JoinWindows(native, b, nil, false))
        local room, parked, active = unchanged(b), unchanged(a), unchanged(native)
        refuseDock(native, ChatFrame2)
        local group = assert(native.tabGroup, "Rejected return dissolved the group")
        assert(group.active == native and a.tabGroup == group and b.tabGroup == group)
        assert(#group.members == 3 and group.members[1] == b and group.members[2] == a and group.members[3] == native)
        room()
        parked()
        active()
        checkPair(native, b)
        assert(log.viewport:IsVisible() and ui.combatLogBar:IsVisible())
        native.hubActionButtons.Minimize:Click()
        assert(ChatFrame2.isDocked and a.tabMinimized and b.tabMinimized, "Retry failed")
    end)
end)

test("Rejected native placement leaves the standalone Combat Log and both room tabs intact", function()
    withNative(function(a, b, native)
        local room, parked, log = unchanged(b), unchanged(a), unchanged(native)
        local original, attempted = wm.PlaceGroupFrame, false
        function wm:PlaceGroupFrame(host, rect)
            if host ~= native then return original(self, host, rect) end
            attempted = true
            return false
        end
        local ok, result = pcall(wm.JoinWindows, wm, native, b, a, false)
        wm.PlaceGroupFrame = original
        assert(ok, result)
        assert(attempted and not result, "Native placement did not report rejection")
        assert(not native.tabGroup and ChatFrame2Tab:IsVisible(), "Rejected placement stranded Combat Log")
        assert(b.tabGroup == a.tabGroup and b.tabGroup.active == b and #b.tabGroup.members == 2)
        assert(b.tabGroup.members[1] == b and b.tabGroup.members[2] == a)
        room()
        parked()
        log()
        checkPair(b, a)
        assert(wm:JoinWindows(native, b, a, false), "Native placement could not be retried")
        checkPair(native, b)
    end)
end)

test("A second native refusal rolls back the first dock and preserves room selection", function()
    withNative(function(a, b, native)
        local serials = core.db.char.nativeGroupSerials
        core.db.char.nativeGroupSerials = CopyTable(serials or {})
        local second, extra
        local ok, failure = pcall(function()
            second = assert(FCF_OpenNewWindow("Group test", true))
            assert(second ~= ChatFrame2 and second ~= ChatFrame1)
            if not second.isDocked then FCF_DockFrame(second) end
            ui:RefreshChatFrameLayout(second)
            extra = assert(wm:DetachGroupFrame(second), "Could not detach the second receiver")
            assert(wm:JoinWindows(native, b, nil, false))
            assert(wm:JoinWindows(extra, native, nil, false))
            assert(wm:SelectGroupTab(b))
            local room, log, other = unchanged(b), unchanged(native), unchanged(extra)
            refuseDock(b, second)
            local group = assert(b.tabGroup, "Partial refusal dissolved the group")
            assert(group.active == b and a.tabGroup == group and native.tabGroup == group and extra.tabGroup == group)
            assert(#group.members == 4 and group.members[1] == b and group.members[2] == a
                and group.members[3] == native and group.members[4] == extra)
            assert(not ChatFrame2.isDocked and wm:NativeGroupValid(native) and wm:NativeGroupValid(extra))
            room()
            log()
            other()
            assert(wm:MinimizeGroup(b) and ChatFrame2.isDocked and second.isDocked and b.tabMinimized and a.tabMinimized)
        end)
        if extra and extra.tabGroup then wm:RemoveGroupMember(extra) end
        if second and second ~= ChatFrame1 and second ~= ChatFrame2 then FCF_Close(second) end
        core.db.char.nativeGroupSerials = serials
        assert(ok, failure)
    end)
end)
