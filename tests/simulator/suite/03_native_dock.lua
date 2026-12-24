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

        visible.set(nil, false)
        FCFDock_UpdateTabs(GENERAL_CHAT_DOCK, true)
        assertEquals("ChatFrame1", FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK):GetName())
        assertEquals("ChatFrame1", core.db.profile.selectedTab)
        assertTrue(ChatFrame1Tab.selectionLine:IsVisible())
        assertFalse(ChatFrame2Tab:IsShown())
        checkSelection(ChatFrame1Tab, ChatFrame2Tab)
        assertFalse(ui.combatLogBar:IsShown())

        visible.set(nil, true)
        assertTrue(ChatFrame2Tab:IsVisible())
        assertFalse(ChatFrame2Tab.selectionLine:IsShown())
        assertFalse(ui.combatLogBar:IsShown())
    end)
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
