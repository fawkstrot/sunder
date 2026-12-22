local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")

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
    local original, rest = core.db.profile.chatMotion, light:GetAlpha()
    local width = button:GetWidth()
    core.db.profile.chatMotion = "normal"
    manager:PulseUnreadIndicator(button)
    local pulse = label.unreadPulse
    assertTrue(pulse and pulse:IsPlaying())
    local elapsed, first, second, trough = 0, 0, 0, 1
    local steady = true
    parent:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        local alpha = light:GetAlpha()
        steady = steady and label:GetAlpha() == 1 and button:GetWidth() == width
        if elapsed < 2 then first = math.max(first, alpha)
        elseif elapsed < 2.6 then trough = math.min(trough, alpha)
        else second = math.max(second, alpha) end
        if elapsed >= .6 and elapsed - dt < .6 then
            manager:StyleUnreadIndicator(button, 87)
            manager:PulseUnreadIndicator(button)
        end
        if elapsed < 4.95 then return end
        parent:SetScript("OnUpdate", nil)
        done(function()
            local ok, failure = pcall(function()
                assertTrue(steady and first > second and second > rest + .12 and trough < rest + .03,
                    ("Pulse samples %.3f %.3f %.3f %.3f"):format(rest, first, trough, second))
                assertFalse(pulse:IsPlaying())
                assertTrue(math.abs(light:GetAlpha() - rest) < .01 and not core.chatTransitions[pulse])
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
    local function finish(verify)
        done(function()
            local ok, failure = pcall(verify)
            FCF_Close(sender)
            FCF_Close(reader)
            w.hub:ClearAllPoints()
            w.hub:SetPoint(unpack(point))
            for key in pairs(changes) do settings[key] = old[key] end
            core.db.profile.chatMotion, ChatTypeInfo.WHISPER.id = motion, originalID
            if wasOpen then w:RefreshHubStyle() else w:CloseMessages() end
            assert(ok, failure)
        end)
    end
    C_Timer.After(0, function()
        local ok, failure = pcall(function()
            w:SelectConversation(reader, false)
            w.hub:ClearAllPoints()
            w.hub:SetPoint("TOP", UIParent, "TOP", 0, -200)
            w:SetPeopleFilter("unread")
            for i = 1, 8 do sender:AddMessage("At the gate", 1, .55, .86, ChatTypeInfo.WHISPER.id) end
        end)
        if not ok then return finish(function() error(failure) end) end
        C_Timer.After(0, function()
            finish(function()
                local view = ui:GetSlidingMessageFrame(sender)
                local badge = w.hubTabs[sender].unread
                local filter = w.peopleFilters.unread
                for _, label in ipairs({badge,filter,w.conversationNavigation.all:GetFontString()}) do
                    assertEquals("8", label:GetText())
                    assertTrue(label.unreadGlow:IsVisible() and label.unreadPulse:IsPlaying())
                end
                local tray = w.minimizedWhisperTray
                local advance = tray:GetScript("OnUpdate")
                if advance then advance(tray, .25) end
                assertTrue(tray:GetBottom() >= w.hub:GetTop() + 5, "Notifications covered the title")
                assertTrue(tray.pageSize < 5 and tray.navigation:IsVisible())
                local target = tray.rows[2].entry
                w:OpenMinimizedWhisper(target)
                -- The renderer can owe the new tab a layout pass before its first batch.
                w:Tick()
                for i = 1, 3 do
                    if not w.pendingWhisperToast then break end
                    view:OnFrame()
                    w:Tick()
                end
                assertTrue(w.selected == sender and not badge:IsShown() and not badge.unreadPulse:IsPlaying())
                assertEquals(2, view.state.scrollIndex, ("Jump index %d, rows %d, incoming %d, pending %s, target %s, shown %s"):format(
                    view.state.scrollIndex, #view.state.messages, #view.state.incomingMessages, tostring(w.pendingWhisperToast),
                    tostring(target.nativeToken), tostring(w:IsConversationDisplayed(sender, true))))
                local cue = view.whisperJumpFlash
                assertTrue(cue:IsVisible() and cue:GetParent().whisperSourceToken == target.nativeToken)
                assertFalse(cue:IsMouseEnabled())
                cue:GetScript("OnUpdate")(cue, 1)
                assertFalse(cue:IsShown() or cue:GetScript("OnUpdate"))
            end)
        end)
    end)
end)
