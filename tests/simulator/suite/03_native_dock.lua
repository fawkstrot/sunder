-- Blizzard's local quick-filter refresh can reset coordinates without calling
-- the global hook. Exercise a real button and the active title-size setting.
local function checkFilterFeedback(core, ui)
    local size = core:GetModule("Config").options.args.chat.args.appearance.args.typography.args.windowTitleFontSize
    local bar, originalSize, originalWidth = ui.combatLogBar, size.get(), ui.combatLogBar:GetWidth()
    local first, second = CombatLogQuickButtonFrameButton1, CombatLogQuickButtonFrameButton2
    local filters = Blizzard_CombatLog_Filters
    local secondary = filters.filters[second:GetID()]
    local name, previous = secondary.name, Blizzard_CombatLog_PreviousSettings
    local from = filters.currentFilter == first:GetID() and first or second
    local target = from == first and second or first
    local ok, failure = pcall(function()
        for _, height in ipairs({12, 18}) do
            size.set(nil, height)
            assertTrue(target:IsVisible() and from:IsVisible())
            local x, width = target:GetLeft(), target:GetWidth()
            local function check()
                local _, actual = target:GetFontString():GetFont()
                assertEquals(height, actual)
                assertTrue(math.abs(x-target:GetLeft()) < .01, "The target moved under the pointer")
                assertTrue(math.abs(width-target:GetWidth()) < .01, "Filter width changed on click")
            end
            target:GetScript("OnEnter")(target)
            check()
            target:Click()
            assertEquals(target:GetID(), filters.currentFilter)
            check()
            target:GetScript("OnLeave")(target)
            check()
            assertTrue(target:GetHighlightTexture() == target.sunderFilterLine)
            assertTrue(target.sunderFilterLine:IsShown() and not from.sunderFilterLine:IsShown())
            from:Click()
            assertEquals(from:GetID(), filters.currentFilter)
            -- The Additional filters menu and native chat OnShow call the
            -- selector directly, skipping every visible button script.
            Blizzard_CombatLog_QuickButton_OnClick(target:GetID())
            assertEquals(target:GetID(), filters.currentFilter)
            check()
            Blizzard_CombatLog_QuickButton_OnClick(from:GetID())
            check()
            -- A detached or fading parent can reveal the quick bar without
            -- calling the frame's Show method directly.
            ui.dock:QuickHide()
            ui.dock:QuickShow()
            check()
        end
        local original = second:GetText()
        bar:SetWidth(280)
        bar:StyleButtons()
        local compact = second.sunderShortTitle
        assertTrue(first:GetFontString():IsShown() and not first.sunderClipped)
        assertTrue(compact and compact:IsShown() and not second:GetFontString():IsShown())
        assertTrue(compact:GetText():sub(-3) == "…" and compact:GetUnboundedStringWidth() <= compact:GetWidth())
        assertEquals(original, second:GetText())
        second:Click()
        assertTrue(compact:IsShown() and not second:GetFontString():IsShown())
        assertEquals(original, second:GetText())
        bar:SetWidth(185)
        bar:StyleButtons()
        target:GetScript("OnEnter")(target)
        assertTrue(GameTooltip:IsVisible() and GameTooltip:IsOwned(target))
        bar:SetWidth(originalWidth)
        bar:StyleButtons()
        assertFalse(GameTooltip:IsVisible() and GameTooltip:IsOwned(target))
        assertTrue(second:GetFontString():IsShown() and not compact:IsShown())

        -- Native overflow can hide the selected button when it measures the
        -- updated title font. Only the menu is visible for that filter now.
        bar:SetWidth(280)
        -- Force native width overflow. Disabling the quick button removes
        -- the filter without opening the native overflow menu on Forever.
        secondary.name = string.rep(original .. " ", 12)
        Blizzard_CombatLog_QuickButton_OnClick(second:GetID())
        local menu = CombatLogQuickButtonFrame_CustomAdditionalFilterButton
        assertTrue(menu:IsVisible() and not second:IsVisible())
        assertTrue(menu.sunderDots and #menu.sunderDots == 3)
        assertTrue(menu.sunderText:IsVisible() and menu.sunderText:GetText() ~= "...")
        assertTrue(menu.sunderText:GetUnboundedStringWidth() <= menu.sunderText:GetWidth())
        assertTrue(menu.sunderFilterLine:IsVisible() and menu:GetLeft() >= first:GetRight() - .01)
        local _, menuSize = menu.sunderText:GetFont()
        assertEquals(18, menuSize)
        assertEquals(secondary.name, menu.sunderCaption)
        first:Click()
        assertFalse(menu.sunderFilterLine:IsVisible())
        assertFalse(menu.sunderText:IsVisible())
        local found = false
        for _, entry in ipairs(Blizzard_CombatLog_CreateFilterMenu()) do
            if entry.text == secondary.name then
                entry.func()
                found = true
                break
            end
        end
        assertTrue(found and menu.sunderFilterLine:IsVisible() and menu.sunderText:IsVisible())
        assertTrue(Blizzard_CombatLog_CurrentSettings == secondary)
        local x = first:GetLeft()
        Blizzard_CombatLog_UnitMenuClick("EVERYTHING", "Sample", "sample")
        assertTrue(Blizzard_CombatLog_CurrentSettings.isTemp)
        assertFalse(menu.sunderFilterLine:IsVisible())
        assertFalse(menu.sunderText:IsVisible())
        assertTrue(math.abs(first:GetLeft()-x) < .01)
        Blizzard_CombatLog_UnitMenuClick("RESET", "Sample", "sample")
        assertTrue(Blizzard_CombatLog_CurrentSettings == secondary)
        assertTrue(menu.sunderText:IsVisible() and menu.sunderFilterLine:IsVisible())
        first:Click()
        Blizzard_CombatLog_UnitMenuClick("EVERYTHING", "Sample", "sample")
        assertFalse(first.sunderFilterLine:IsVisible())
        Blizzard_CombatLog_UnitMenuClick("RESET", "Sample", "sample")
        assertTrue(first.sunderFilterLine:IsVisible())
        Blizzard_CombatLog_UnitMenuClick("REVERT", "Sample", "sample")
        assertTrue(Blizzard_CombatLog_CurrentSettings.isTemp)
        assertFalse(first.sunderFilterLine:IsVisible())
        Blizzard_CombatLog_UnitMenuClick("REVERT", "Sample", "sample")
        assertTrue(first.sunderFilterLine:IsVisible())
    end)
    secondary.name = name
    Blizzard_CombatLog_PreviousSettings = previous
    Blizzard_CombatLog_Update_QuickButtons()
    target:GetScript("OnLeave")(target)
    bar:SetWidth(originalWidth)
    if filters.currentFilter ~= from:GetID() then from:Click() end
    size.set(nil, originalSize)
    assert(ok, failure)
end

test("Hiding the selected Combat Log switches to General and hides the filter bar", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local ui = core:GetModule("UIManager")
    local windows = core:GetModule("Config").options.args.chat.args.windows.args
    if windows.combatLog.hidden() then windows.native.func() end
    assertFalse(windows.combatLog.hidden())
    local visible = windows.combatLog.args.combatLogVisible
    local selected = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    local docked, shown, locked = ChatFrame2.isDocked, ChatFrame2:IsShown(), ChatFrame2.isLocked
    local previous, enabled = SELECTED_CHAT_FRAME, visible.get()
    local wm, whispers = core.Components.WindowManager, core:GetModule("Whispers"):Settings()
    local controllers, whisperEnabled = wm.chatRooms, whispers.enabled
    local function checkSelection(active, inactive)
        local edge, clip = ui.container.windowSurface.headerRule, ui.dock.scrollFrame
        local line, light = active.selectionLine, active.selectionLight
        assertTrue(edge:IsVisible() and math.abs(edge:GetBottom()-ui.dock:GetBottom()) < .01,
            "Header divider missed the bottom of the dock")
        assertTrue(math.abs(line:GetBottom()-edge:GetBottom()) < .01, "Tab selection missed the divider")
        local _, screenPixels = GetPhysicalScreenSize()
        assertTrue(math.abs(line:GetHeight()-edge:GetHeight()) < .01)
        assertTrue(line:GetHeight()*screenPixels/GetScreenHeight() >= .999, "Stroke thinner than one pixel")
        assertTrue(clip:GetBottom() <= line:GetBottom()+.01 and clip.child:GetBottom() <= line:GetBottom()+.01,
            "Native scrolling clips the accent")
        assertTrue(light:IsVisible() and math.abs(light:GetBottom()-line:GetTop()) < .01)
        assertFalse(inactive.selectionLight and inactive.selectionLight:IsShown() or false)
        assertEquals(core.Components.WindowManager:HeaderRowHeight(), active:GetHeight())
    end
    local ok, failure = pcall(function()
        -- The simulator starts with only General docked. Bind the real Combat Log
        -- synchronously instead of waiting for Sunder's deferred layout refresh.
        if not enabled then visible.set(nil, true) end
        if not docked then FCF_DockFrame(ChatFrame2) end
        ui:RefreshChatFrameLayout(ChatFrame2)
        FCF_SelectDockFrame(ChatFrame2)
        assertEquals("ChatFrame2", core.db.profile.selectedTab)
        assertTrue(ChatFrame2Tab.selectionLine:IsVisible())
        assertFalse(ChatFrame1Tab.selectionLine:IsShown())
        checkSelection(ChatFrame2Tab, ChatFrame1Tab)
        assertTrue(ui.combatLogBar:IsVisible())
        checkFilterFeedback(core, ui)

        visible.set(nil, false)
        FCFDock_UpdateTabs(GENERAL_CHAT_DOCK, true)
        assertEquals("ChatFrame1", FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK):GetName())
        assertEquals("ChatFrame1", core.db.profile.selectedTab)
        assertTrue(ChatFrame1Tab.selectionLine:IsVisible())
        assertFalse(ChatFrame2Tab:IsShown())
        checkSelection(ChatFrame1Tab, ChatFrame2Tab)
        assertFalse(ui.combatLogBar:IsShown())

        -- Remove room choices too. General alone has a divider but no selected accent.
        wm.chatRooms, whispers.enabled = {}, false
        ui.dock:UpdateTabOrder()
        assertTrue(ChatFrame1Tab:IsVisible() and ui.container.windowSurface.headerRule:IsVisible())
        assertFalse(ChatFrame1Tab.selectionLine:IsShown(), "General alone kept its underline")
        assertFalse(ChatFrame1Tab.selectionLight:IsShown(), "General alone kept its glow")
        visible.set(nil, true)
        ui.dock:UpdateTabOrder()
        assertTrue(ChatFrame1Tab.selectionLine:IsVisible(), "Reopening Combat Log lost the selection")
        checkSelection(ChatFrame1Tab, ChatFrame2Tab)
        assertTrue(ChatFrame2Tab:IsVisible())
        assertFalse(ChatFrame2Tab.selectionLine:IsShown())
        assertFalse(ui.combatLogBar:IsShown())
    end)
    wm.chatRooms, whispers.enabled = controllers, whisperEnabled
    ui.dock:UpdateTabOrder()
    if visible.get() ~= enabled then visible.set(nil, enabled) end
    FCF_SelectDockFrame(selected)
    SELECTED_CHAT_FRAME = previous
    if not docked then
        FCF_UnDockFrame(ChatFrame2)
        FCF_SetLocked(ChatFrame2, locked)
        ChatFrame2:SetShown(shown)
        ui:RefreshChatFrameLayout(ChatFrame2)
    end
    assert(ok, failure)
end)

test("Held Search recognizes a recycled native whisper slot without a managed record", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local ui, w = core:GetModule("UIManager"), core:GetModule("Whispers")
    local settings, selected = w:Settings(), FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    local enabled, previous, current = settings.enabled, SELECTED_CHAT_FRAME
    settings.enabled = false
    local search = ui.mainControls.hubActionButtons.Search
    local function acquire(name)
        current = assert(FCF_OpenTemporaryWindow("WHISPER", name, nil, false))
        if not current.isDocked then FCF_DockFrame(current) end
        ui:RefreshChatFrameLayout(current)
        FCF_SelectDockFrame(current)
        assertTrue(GENERAL_CHAT_DOCK.selected == current and not (w.records and w.records[current]))
        return current, search.windowSource()
    end
    local ok, failure = pcall(function()
        local frame, source = acquire("Tala Whiteriver")
        assertTrue(source and source == search.windowSource())
        FCF_Close(frame)
        current = nil
        local reused, newSource = acquire("Tala Windriver")
        assertTrue(frame == reused, "Expected Forever's recently released slot")
        assertTrue(newSource and source ~= newSource, "Search retained the previous recipient")
    end)
    if current then FCF_Close(current) end
    settings.enabled = enabled
    FCF_SelectDockFrame(selected)
    SELECTED_CHAT_FRAME = previous
    assert(ok, failure)
end)

async_test("Redocked Combat Log keeps native lines, rail and full filter captions inside chat", function(done)
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local ui = core:GetModule("UIManager")
    local visible = core:GetModule("Config").options.args.chat.args.windows.args.combatLog.args.combatLogVisible
    local selected, previous = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK), SELECTED_CHAT_FRAME
    local docked, shown, locked = ChatFrame2.isDocked, ChatFrame2:IsShown(), ChatFrame2.isLocked
    local enabled, size = visible.get(), core.db.profile.tabFontSize
    local function font(value)
        core.db.profile.tabFontSize = value
        core:Dispatch("Sunder/UPDATE_CONFIG", "tabFontSize")
    end
    if not enabled then visible.set(nil, true) end
    if docked then FCF_UnDockFrame(ChatFrame2) end
    ui:RefreshChatFrameLayout(ChatFrame2)
    FCF_DockFrame(ChatFrame2)
    ui:RefreshChatFrameLayout(ChatFrame2)
    FCF_SelectDockFrame(ChatFrame2)
    ChatFrame2:AddMessage("Training Dummy misses you.", 1, .75, .4)
    C_Timer.After(.1, function()
        done(function()
            local ok, failure = pcall(function()
                local log = ui:GetChatWindow(ChatFrame2).slidingMessageFrame
                assertTrue(log.nativeCombatLog and log:GetParent() == ui.container and not log.applyingLayout)
                local function inside(region, parent, name)
                    assertTrue(region:IsVisible() and region:GetLeft() >= parent:GetLeft()-1
                        and region:GetRight() <= parent:GetRight()+1 and region:GetTop() <= parent:GetTop()+1
                        and region:GetBottom() >= parent:GetBottom()-1, name.." escaped the current body")
                end
                inside(log.viewport, ui.container, "Viewport")
                inside(log.scrollRail, ui.container, "Rail")
                local line = assert(ChatFrame2.visibleLines[1], "Missing native line")
                assertTrue((line:GetText() or "") ~= "", "Empty first native line")
                inside(line, log.viewport, "Native line")
                for _, value in ipairs({size, 18}) do
                    font(value)
                    for i = 1, 2 do
                        local button = _G["CombatLogQuickButtonFrameButton"..i]
                        local label = button:GetFontString()
                        assertTrue(button:IsVisible() and (label:GetText() or "") ~= "")
                        assertTrue(label:GetWidth() >= label:GetUnboundedStringWidth(), "Clipped filter "..i)
                        assertTrue(label:GetRight() <= button:GetRight()+1, "Filter exceeds its button")
                    end
                end
            end)
            font(size)
            if visible.get() ~= enabled then visible.set(nil, enabled) end
            FCF_SelectDockFrame(selected)
            SELECTED_CHAT_FRAME = previous
            if not docked then
                FCF_UnDockFrame(ChatFrame2)
                FCF_SetLocked(ChatFrame2, locked)
                ChatFrame2:SetShown(shown)
                ui:RefreshChatFrameLayout(ChatFrame2)
            end
            assert(ok, failure)
        end)
    end)
end)
