local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")

test("Whispers filters keep their title font across mouse and selection states", function()
    local w = core:GetModule("Whispers")
    local cfg, profile = w:Settings(), core.db.profile
    local title = core:GetModule("Config").options.args.chat.args.appearance.args.typography.args.windowTitleFontSize
    local size, old, layout, match = profile.windowTitleFontSize, w.peopleFilter, cfg.conversationLayout, cfg.hubMatchChat
    local wasOpen = w.hub and w.hub:IsShown()
    local ok, failure = pcall(function()
        cfg.conversationLayout, cfg.hubMatchChat = "list", true
        w:OpenMessages()
        title.set(nil, 17)
        local bar = w.peopleFilters
        local face, height = w.hubTitle:GetFont()
        assertEquals(17, height)
        local function check(label)
            local path, actual = label:GetFont()
            assertEquals(face, path)
            assertEquals(height, actual)
        end
        for _, button in ipairs(bar.buttons) do
            check(button:GetNormalFontObject())
            check(button:GetHighlightFontObject())
            check(button:GetDisabledFontObject())
            check(button:GetFontString())
            for _, script in ipairs({"OnEnter","OnMouseDown","OnMouseUp","OnClick","OnLeave"}) do
                button:GetScript(script)(button, "LeftButton")
                check(button:GetFontString())
                check(bar.unread)
            end
        end
    end)
    GameTooltip:Hide()
    if w.peopleFilters then w:SetPeopleFilter(old or "all") end
    w.peopleFilter=old
    cfg.conversationLayout, cfg.hubMatchChat = layout, match
    title.set(nil, size)
    if not wasOpen then w:CloseMessages() end
    assert(ok, failure)
end)

test("Whispers keeps the empty prompt clear of filters in short and tall rooms", function()
    local w = core:GetModule("Whispers")
    local cfg, profile = w:Settings(), core.db.profile
    local layout, match, minW, minH = cfg.conversationLayout, cfg.hubMatchChat, profile.windowMinWidth, profile.windowMinHeight
    local open, selected = w.hub and w.hub:IsShown(), w.selected
    local width, height
    local ok, failure = pcall(function()
        cfg.conversationLayout, cfg.hubMatchChat = "list", true
        profile.windowMinWidth, profile.windowMinHeight = 280, 160
        w:OpenMessages()
        width, height = w.hub:GetSize()
        w.selected = nil
        for _, size in ipairs({201, 380, 201}) do
            w.hub:SetSize(315, size)
            w:LayoutHub()
            local bar = w.peopleFilters
            assertTrue(w.hubEmpty:IsVisible() and bar:IsVisible(), "Missing empty prompt or filter bar")
            assertEquals(size > 201, w.hubEmptyIcon:IsShown())
            local top = size > 201 and w.hubEmptyIcon:GetTop() or w.hubEmpty:GetTop()
            assertTrue(top <= bar:GetBottom() - 5, "Prompt touches filter rule")
            assertTrue(w.hubEmpty:GetBottom() > w.hub:GetBottom(), "Prompt runs outside room")
        end
    end)
    w.selected = selected
    cfg.conversationLayout, cfg.hubMatchChat = layout, match
    profile.windowMinWidth, profile.windowMinHeight = minW, minH
    if width then w.hub:SetSize(width, height); w:LayoutHub() end
    if not open then w:CloseMessages() end
    assert(ok, failure)
end)

local function samplePulse(button, label, burst, finish)
    local light, pulse = label.unreadGlow, label.unreadPulse
    local width, text = button:GetWidth(), label:GetText()
    local elapsed, first, second, trough, peakTime = 0, 0, 0, 1, 0
    local steady = true
    local sampler = CreateFrame("Frame", nil, UIParent)
    sampler:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        local alpha = light:GetAlpha()
        steady = steady and label:IsVisible() and light:IsVisible() and label:GetAlpha() == 1
            and button:GetWidth() == width and label:GetText() == text and label.unreadPulse == pulse
        if elapsed < .75 then
            if alpha > first then first, peakTime = alpha, elapsed end
        elseif elapsed < 1.05 then trough = math.min(trough, alpha)
        else second = math.max(second, alpha) end
        if elapsed >= .6 and elapsed - dt < .6 then burst() end
        if elapsed < 2.2 then return end
        sampler:SetScript("OnUpdate", nil)
        sampler:Hide()
        finish(function()
            assertTrue(steady and math.abs(first - .75) < .04 and math.abs(second - .60) < .04
                and math.abs(peakTime - .35) < .15 and math.abs(trough - .15) < .03,
                ("Pulse samples %.3f at %.3fs, trough %.3f, second %.3f"):format(first, peakTime, trough, second))
            assertFalse(pulse:IsPlaying())
            assertTrue(math.abs(light:GetAlpha() - .15) < .01 and not core.chatTransitions[pulse])
        end)
    end)
end

async_test("Unread light swells twice while digits stay steady and stops on read or hide", function(done)
    local manager = core.Components.WindowManager
    local parent = CreateFrame("Frame", nil, UIParent)
    parent:SetSize(180, 28)
    parent:SetPoint("CENTER")
    local button = manager:CreateUnreadIndicator(parent)
    button:SetPoint("LEFT")
    manager:StyleUnreadIndicator(button, 87)
    manager:LayoutUnreadIndicator(button)
    local label = button:GetFontString()
    local light = label.unreadGlow
    assertTrue(light and light:IsVisible())
    local original = core.db.profile.chatMotion
    assertTrue(math.abs(light:GetAlpha() - .15) < .01)
    core.db.profile.chatMotion = "normal"
    manager:PulseUnreadIndicator(button)
    local pulse = label.unreadPulse
    assertTrue(pulse and pulse:IsPlaying())
    samplePulse(button, label, function()
        manager:StyleUnreadIndicator(button, 87)
        manager:PulseUnreadIndicator(button)
    end, function(verify)
        done(function()
            local ok, failure = pcall(function()
                verify()
                manager:PulseUnreadIndicator(button)
                assertTrue(label.unreadPulse == pulse and pulse:IsPlaying())
                parent:Hide()
                assertFalse(pulse:IsPlaying())
                parent:Show()
                assertFalse(pulse:IsPlaying())
                manager:PulseUnreadIndicator(button)
                manager:StyleUnreadIndicator(button, 0)
                assertFalse(pulse:IsPlaying() or light:IsShown() or label:IsShown())
                for _, mode in ipairs({"off", "reduced"}) do
                    core.db.profile.chatMotion = mode
                    manager:StyleUnreadIndicator(button, 1)
                    manager:PulseUnreadIndicator(button)
                    assertTrue(light:IsVisible() and not pulse:IsPlaying())
                end
            end)
            core.db.profile.chatMotion = original
            parent:Hide()
            assert(ok, failure)
        end)
    end)
end)

local function sampleRoomPulse(tab, refresh, finish)
    local title, badge = tab:GetFontString(), tab.badge
    local glow, back, pulse = badge.unreadGlow, badge.unreadTitleGlow, badge.unreadPulse
    assertTrue(glow:GetWidth() <= badge:GetWidth() + 8.1 and glow:GetHeight() <= 22,
        "Tab count light extends beyond the title gap")
    local red, green = glow:GetVertexColor()
    assertTrue(red > green and red <= .65, "Warm tab halo overpowers its digits")
    local width, elapsed, peak, trough = tab:GetWidth(), 0, 0, 1
    local steady, synced = true, true
    local lowTitle, highTitle, lowBack, highBack = 1, 0, 1, 0
    local function gold(label)
        local r, g, b = label:GetTextColor()
        return r > .95 and g > .75 and g < .9 and b < .1
    end
    local sampler = CreateFrame("Frame", nil, UIParent)
    sampler:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= .6 and elapsed - dt < .6 then refresh() end
        steady = steady and tab:GetWidth() == width and badge:GetText() == "1" and badge:GetAlpha() == 1
            and badge.unreadPulse == pulse and pulse:IsPlaying() and title:IsVisible() and glow:IsVisible()
            and back and back:IsVisible() and gold(title) and gold(badge)
        -- Observe another complete cycle after an ordinary arrival cue would have ended.
        if elapsed > 2.1 then
            local light, alpha = glow:GetAlpha(), title:GetAlpha()
            peak, trough = math.max(peak, light), math.min(trough, light)
            lowTitle, highTitle = math.min(lowTitle, alpha), math.max(highTitle, alpha)
            lowBack, highBack = math.min(lowBack, back:GetAlpha()), math.max(highBack, back:GetAlpha())
            -- The unread count now has a warm floor. Compare the whole cycle
            -- against the same easing as the title and its background.
            local phase = (light - .55) / .35
            synced = synced and math.abs(alpha - (.58 + phase * .42)) < .06
                and math.abs(back:GetAlpha() - (.08 + phase * .52)) < .06
            if light > .83 then synced = synced and alpha > .85 and back:GetAlpha() > .45 end
            if light < .62 then synced = synced and alpha < .75 and alpha >= .5 and back:GetAlpha() < .2 end
        end
        if elapsed < 4.6 then return end -- 2.1 seconds plus a full slow cycle and a frame margin
        sampler:SetScript("OnUpdate", nil)
        sampler:Hide()
        finish(function()
            assertTrue(steady, "Room pulse stopped, lost gold or shifted the tab")
            assert(synced and peak > .86 and trough >= .54 and trough < .59,
                ("Pulse mismatch: count %.3f–%.3f, text %.3f–%.3f, light %.3f–%.3f"):format(
                    trough, peak, lowTitle, highTitle, lowBack, highBack))
        end)
    end)
end

async_test("A new whisper keeps the visible room title and badge pulsing together until read", function(done)
    local w, ui = core:GetModule("Whispers"), core:GetModule("UIManager")
    local settings, old = w:Settings(), {}
    local changes = {enabled=true, mode="hub", autoSelect=false, showOnIncoming=false,
        soundEnabled=false, unreadBadges=true, minimizedPreviews=false}
    for key, value in pairs(changes) do old[key], settings[key] = settings[key], value end
    local wasOpen, width = w.hub and w.hub:IsShown(), ui.container:GetWidth()
    local motion, originalID = core.db.profile.chatMotion, ChatTypeInfo.WHISPER.id
    local function resize(size)
        ui.container:SetWidth(size)
        ui.dock:SetWidth(size)
        ui.dock:UpdateTabOrder()
    end
    core:SetChatMotion("normal")
    if not originalID or originalID == ChatTypeInfo.WHISPER_INFORM.id then ChatTypeInfo.WHISPER.id = 251 end
    -- The startup hold can expire before a long suite reaches this test.
    ui.dock:QuickShow()
    resize(900)
    w:OpenMessages()
    local sender = FCF_OpenTemporaryWindow("WHISPER", "Calla", nil, false)
    local function finish(verify)
        done(function()
            local ok, failure = pcall(verify)
            if w.tabMinimized then w:CloseMessages() end
            FCF_Close(sender)
            if wasOpen then w:OpenMessages() else w:CloseMessages() end
            for key in pairs(changes) do settings[key] = old[key] end
            core:SetChatMotion(motion)
            ChatTypeInfo.WHISPER.id = originalID
            resize(width)
            assert(ok, failure)
        end)
    end
    C_Timer.After(0, function()
        local ok, failure = pcall(function()
            w:SelectConversation(sender, false)
            w.hubActionButtons.Minimize:Click()
            sender:AddMessage("At the bridge", 1, .55, .86, ChatTypeInfo.WHISPER.id)
        end)
        if not ok then return finish(function() error(failure) end) end
        C_Timer.After(0, function()
            local ready, reason = pcall(function()
                local tab = w.minimizedTab
                assertTrue(w.tabMinimized and not w.hub:IsShown() and tab:IsVisible() and ChatFrame1Tab:IsVisible())
                assertTrue(tab:GetParent() == ui.dock.scrollFrame.child and tab:GetLeft() >= ChatFrame1Tab:GetRight() - .5)
                assertEquals("1", tab.badge:GetText())
                assertTrue(tab.badge.unreadPulse:IsPlaying())
                sampleRoomPulse(tab, function()
                    ui.dock:UpdateTabOrder()
                    w:PulseHeaderUnread(w.records[sender])
                end, function(verify)
                    finish(function()
                        verify()
                        local pulse = tab.badge.unreadPulse
                        for _, mode in ipairs({"off", "reduced"}) do
                            core:SetChatMotion(mode)
                            assertFalse(pulse:IsPlaying())
                            assertFalse(pulse.titlePulse:IsPlaying() or pulse.lightPulse:IsPlaying())
                            assertTrue(tab.badge.unreadGlow:IsVisible() and tab:GetFontString():GetAlpha() == 1)
                            assertTrue(math.abs(tab.badge.unreadGlow:GetAlpha() - .55) < .001)
                            assertTrue(math.abs(tab.badge.unreadTitleGlow:GetAlpha() - .08) < .001)
                        end
                        core:SetChatMotion("normal")
                        assertTrue(pulse:IsPlaying())
                        resize(240)
                        local bubbles = core.Components.WindowManager.roomShortcut
                        assertFalse(tab:IsVisible() or pulse:IsPlaying())
                        local overflow = bubbles.badge.unreadPulse
                        assertTrue(bubbles.badge:IsVisible() and overflow:IsPlaying())
                        resize(900)
                        assertTrue(pulse:IsPlaying() and not overflow:IsPlaying())
                        tab:Click()
                        assertTrue(w.hub:IsVisible() and w.selected == sender)
                        assertFalse(tab.badge:IsVisible() or pulse:IsPlaying())
                    end)
                end)
            end)
            if not ready then finish(function() error(reason) end) end
        end)
    end)
end)

async_test("A simulated whisper arrival lights the right counters and its notification finds the exact line", function(done)
    local w = core:GetModule("Whispers")
    local ui = core:GetModule("UIManager")
    local settings = w:Settings()
    local old = {}
    local changes = {autoSelect=false, showOnIncoming=false, soundEnabled=false, enabled=true, mode="hub",
        unreadBadges=true, conversationLayout="list", minimizedPreviews=true, minimizedPreviewRows=5}
    for key, value in pairs(changes) do old[key], settings[key] = settings[key], value end
    local motion, originalID = core.db.profile.chatMotion, ChatTypeInfo.WHISPER.id
    local wasOpen = w.hub and w.hub:IsShown()
    core.db.profile.chatMotion = "normal"
    -- Some simulator builds leave the native chat category IDs unset.
    if not originalID or originalID == ChatTypeInfo.WHISPER_INFORM.id then ChatTypeInfo.WHISPER.id = 251 end
    w:OpenMessages()
    local point = {w.hub:GetPoint()}
    local reader = FCF_OpenTemporaryWindow("WHISPER", "Rina", nil, false)
    local sender = FCF_OpenTemporaryWindow("WHISPER", "Tala", nil, false)
    local unreadButton
    local function finish(verify)
        local ok, afterRefresh = pcall(verify)
        -- The people list and its aggregate filter update together next frame.
        C_Timer.After(0, function()
            done(function()
                if ok and afterRefresh then ok, afterRefresh = pcall(afterRefresh) end
                if unreadButton then unreadButton:GetScript("OnLeave")(unreadButton) end
                FCF_Close(sender)
                FCF_Close(reader)
                w.hub:ClearAllPoints()
                w.hub:SetPoint(unpack(point))
                for key in pairs(changes) do settings[key] = old[key] end
                core.db.profile.chatMotion, ChatTypeInfo.WHISPER.id = motion, originalID
                if wasOpen then w:RefreshHubStyle() else w:CloseMessages() end
                assert(ok, afterRefresh)
            end)
        end)
    end
    C_Timer.After(0, function()
        local ok, failure = pcall(function()
            w:SelectConversation(reader, false)
            w.hub:ClearAllPoints()
            w.hub:SetPoint("TOP", UIParent, "TOP", 0, -200)
            w:SetPeopleFilter("unread")
            -- Leave the pointer in place as the aggregate changes next frame.
            unreadButton = w.peopleFilters.buttons[2]
            unreadButton:GetScript("OnEnter")(unreadButton)
            assertTrue(GameTooltip:IsOwned(unreadButton))
            assertEquals("0 unread messages", GameTooltipTextLeft2:GetText())
            for i = 1, 8 do sender:AddMessage("At the gate", 1, .55, .86, ChatTypeInfo.WHISPER.id) end
        end)
        if not ok then return finish(function() error(failure) end) end
        C_Timer.After(0, function()
            finish(function()
                local view = ui:GetSlidingMessageFrame(sender)
                local badge = w.hubTabs[sender].unread
                local pulse = badge.unreadPulse
                local filter = w.peopleFilters.unread
                local filterPulse = filter.unreadPulse
                assertTrue(GameTooltip:IsOwned(unreadButton))
                assertEquals("8 unread messages", GameTooltipTextLeft2:GetText())
                unreadButton:GetScript("OnLeave")(unreadButton)
                unreadButton = nil
                assertTrue(filterPulse and filterPulse.titlePulse and filterPulse.titlePulse:IsPlaying())
                for _, label in ipairs({badge,filter,w.conversationNavigation.all:GetFontString()}) do
                    assertEquals("8", label:GetText())
                    assertTrue(label.unreadGlow:IsVisible() and label.unreadPulse:IsPlaying())
                end
                local tray = w.minimizedWhisperTray
                local advance = tray:GetScript("OnUpdate")
                if advance then advance(tray, .25) end
                assertTrue(tray:GetBottom() >= w.hub:GetTop() + 5, "Notifications covered the title")
                assertTrue(tray.navigation:IsVisible() and tray:GetTop() <= UIParent:GetTop() + .5)
                local first = tray.rows[1]
                assertEquals("At the gate", first.entry.text)
                assertEquals(core.db.profile.messageFontSize, select(2,first.snippet:GetFont()))
                assertTrue(first.close:GetLeft() >= first.snippet:GetRight() and first.close:GetWidth() == 24)
                assertTrue(tray.windowSurface.bodyTop == 0 and not tray.windowSurface.header:IsShown())
                -- Five compact one-line previews now fit in the original 200 units.
                -- Keep testing the actual loss of a row as the headroom shrinks.
                w.hub:ClearAllPoints()
                w.hub:SetPoint("TOP", UIParent, "TOP", 0, -150)
                w:UpdateMinimizedWhispers()
                advance = tray:GetScript("OnUpdate")
                if advance then advance(tray,.25) end
                assertTrue(tray.pageSize < 5 and tray.navigation:IsVisible())
                assertTrue(tray:GetBottom() >= w.hub:GetTop() + 5 and tray:GetTop() <= UIParent:GetTop() + .5)
                local target = tray.rows[2].entry
                w:OpenMinimizedWhisper(target)
                -- The renderer can owe the new tab a layout pass before its first batch.
                w:Tick()
                for i = 1, 3 do
                    if not w.pendingWhisperToast then break end
                    view:OnFrame()
                    w:Tick()
                end
                assertTrue(w.selected == sender and not badge:IsShown() and not pulse:IsPlaying())
                assertEquals(2, view.state.scrollIndex, ("Jump index %d, rows %d, incoming %d, pending %s, target %s, shown %s"):format(
                    view.state.scrollIndex, #view.state.messages, #view.state.incomingMessages, tostring(w.pendingWhisperToast),
                    tostring(target.nativeToken), tostring(w:IsConversationDisplayed(sender, true))))
                local cue = view.whisperJumpFlash
                assertTrue(cue:IsVisible() and cue:GetParent().whisperSourceToken == target.nativeToken)
                assertFalse(cue:IsMouseEnabled())
                cue:GetScript("OnUpdate")(cue, 1)
                assertFalse(cue:IsShown() or cue:GetScript("OnUpdate"))
                return function()
                    assertEquals("0", filter:GetText())
                    assertFalse(filterPulse:IsPlaying() or filterPulse.titlePulse:IsPlaying() or filter.unreadTitleGlow:IsShown())
                end
            end)
        end)
    end)
end)

async_test("Filtering Whispers keeps the active reply and reveals its recipient when editing", function(done)
    local w, ui = core:GetModule("Whispers"), core:GetModule("UIManager")
    local settings, old = w:Settings(), {}
    local changes = {autoSelect=false, showOnIncoming=false, soundEnabled=false, enabled=true,
        mode="hub", conversationLayout="list", unreadBadges=true}
    for key, value in pairs(changes) do old[key], settings[key] = settings[key], value end
    local previous, wasOpen, chatID = w.peopleFilter, w.hub and w.hub:IsShown(), ChatTypeInfo.WHISPER.id
    ChatTypeInfo.WHISPER.id = 251
    w:OpenMessages()
    local selected = FCF_OpenTemporaryWindow("WHISPER", "Tala Whiteriver", nil, false)
    local other = FCF_OpenTemporaryWindow("WHISPER", "Elowen Summersong", nil, false)
    C_Timer.After(0, function()
        local ok, failure = pcall(function()
            w:SelectConversation(selected, false)
            selected:AddMessage("|Hplayer:Tala Whiteriver|h[Tala Whiteriver]|h whispers: Are you coming?", 1, .55, .86, 251)
            w:SetPeopleFilter("unread")
            local counter=w.conversationNavigation.all
            counter:GetScript("OnEnter")(counter)
            assertTrue(GameTooltip:IsOwned(counter))
            assertEquals("0 unread messages", GameTooltipTextLeft1:GetText())
            other:AddMessage("At the gate", 1, .55, .86, 251)
        end)
        C_Timer.After(0, function()
            done(function()
                if ok then
                    ok, failure = pcall(function()
                        assertTrue(w.selected == selected and not w.hubTabs[selected]:IsShown())
                        assertTrue(w.hubTabs[other]:IsShown() and w.records[other].unread == 1)
                        local counter=w.conversationNavigation.all
                        assertTrue(GameTooltip:IsOwned(counter))
                        assertEquals("1 unread message", GameTooltipTextLeft1:GetText())
                        counter:GetScript("OnLeave")(counter)
                        assertTrue(ui:OpenMessageInput(w.selected))
                        local box = ui:GetChatWindow(selected).editBox
                        assertTrue(box:HasFocus())
                        assertEquals("Tala Whiteriver", box.GetTellTarget and box:GetTellTarget() or box:GetAttribute("tellTarget"))
                        assertTrue(w.peopleFilter == "all" and w.hubTabs[selected]:IsShown())
                        assertEquals(1, w.records[other].unread)
                    end)
                end
                core.Components.WindowManager:HideOwnedTooltip(w.conversationNavigation.all)
                ui:GetChatWindow(selected).editBox:ClearFocus()
                FCF_Close(other)
                FCF_Close(selected)
                ChatTypeInfo.WHISPER.id = chatID
                for key in pairs(changes) do settings[key] = old[key] end
                w:SetPeopleFilter(previous)
                if not wasOpen then w:CloseMessages() end
                assert(ok, failure)
            end)
        end)
    end)
end)
