local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local ui = core:GetModule("UIManager")

async_test("General reclaims the unfocused editor's space without losing its draft", function(done)
    local input = ChatFrame1EditBox
    local transcript = ui:GetSlidingMessageFrame(ChatFrame1)
    local previous, last = SELECTED_CHAT_FRAME, ChatFrameUtil.GetLastActiveWindow()
    local draft, height = input:GetText(), transcript.slider:GetHeight()
    assertTrue(transcript:IsVisible())
    assertFalse(input:HasFocus())

    -- Let the editor queue its layout change, then finish the animation as a wheel event would.
    local function afterLayout(callback)
        C_Timer.After(0, function()
            transcript:CancelDynamicEditBoxLayout(true)
            callback()
        end)
    end
    ui:OpenMessageInput(ChatFrame1)
    input:SetText("Unsent simulator draft")
    afterLayout(function()
        local typing = input:IsVisible() and input:HasFocus() and input:IsMouseEnabled()
        local openHeight = transcript.slider:GetHeight()
        input:ClearFocus()
        afterLayout(function()
            done(function()
                local closedHeight, mouse = transcript.slider:GetHeight(), input:IsMouseEnabled()
                ui:OpenMessageInput(ChatFrame1)
                local resumed, text = input:HasFocus(), input:GetText()
                ChatFrameUtil.DeactivateChat(input)
                ChatFrameUtil.SetLastActiveWindow(last)
                input:SetText(draft)
                SELECTED_CHAT_FRAME = previous

                assertTrue(typing)
                assertTrue(height - openHeight >= input:GetHeight() - 0.01)
                assertFalse(mouse)
                assertAlmostEquals(height, closedHeight)
                assertTrue(resumed)
                assertEquals("Unsent simulator draft", text)
            end)
        end)
    end)
end)

test("Scrolled General holds its row on arrival until a left click jumps to latest", function()
    local transcript = ui:GetSlidingMessageFrame(ChatFrame1)
    local overlay = transcript.overlay
    local alert, button = overlay.newMessageAlertFrame, overlay.snapToBottomFrame
    -- Only the replacement display receives these rows. Restore it from native history.
    transcript:SetDemoMode(true)
    local ok, failure = pcall(function()
        for i = 1, 24 do transcript:AddDemoMessage("Simulator line " .. i) end
        -- Allow a pending reflow and two message batches.
        for i = 1, 3 do transcript:OnFrame() end
        local rows = transcript.state.messages
        assertEquals(24, #rows)
        local height = transcript.slider:GetHeight()
        transcript:GetScript("OnMouseWheel")(transcript, 1)
        assertTrue(button:IsVisible() and button:IsMouseEnabled())
        assertEquals(core:Localize("Jump to latest"), alert.text:GetText())
        assertAlmostEquals(height - button:GetHeight(), transcript.slider:GetHeight())
        assertAlmostEquals(transcript.slider:GetBottom(), rows[23]:GetBottom())
        assertTrue(transcript.datePin:IsShown() and transcript.messageClip:DoesClipChildren())
        assertAlmostEquals(transcript.datePin:GetBottom(), transcript.messageClip:GetTop())
        assertAlmostEquals(transcript.slider:GetBottom(), transcript.messageClip:GetBottom())

        transcript.state.demo = nil
        transcript:AddMessage(ChatFrame1, "New simulator line", 1, 1, 1)
        transcript:OnFrame()
        assertEquals(core:Localize("Jump to latest"), alert.text:GetText())
        assertEquals("1", alert.badge:GetText())
        assertTrue(alert.badge:IsShown() and alert.text:GetLeft() > alert.badge:GetRight())
        assertTrue(rows[25]:GetBottom() < transcript.slider:GetBottom())
        local release = button:GetScript("OnMouseUp")
        release(button, "RightButton")
        assertAlmostEquals(transcript.slider:GetBottom(), rows[23]:GetBottom())
        assertEquals(core:Localize("Jump to latest"), alert.text:GetText())
        assertEquals("1", alert.badge:GetText())
        assertTrue(alert.badge:IsShown() and alert.text:GetLeft() > alert.badge:GetRight())
        release(button, "LeftButton")
        assertAlmostEquals(transcript.slider:GetBottom(), rows[25]:GetBottom())
        assertAlmostEquals(height, transcript.slider:GetHeight())
        assertTrue(not alert.badge:IsShown() and not transcript.messageClip:DoesClipChildren())
        assertEquals(core:Localize("Jump to latest"), alert.text:GetText())
    end)
    transcript:SetDemoMode(false)
    assert(ok, failure)
end)

test("Reused message rows and wrapped height follow the current chat font", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local option = core:GetModule("Config").options.args.chat.args.appearance.args.typography.args.messageFontSize
    local before = option.get()
    local renderer = core:GetModule("UIManager"):GetSlidingMessageFrame(ChatFrame1)
    local row = renderer.messageFramePool:Acquire()
    local ok, failure = pcall(function()
        row.text:SetTextColor(.8, .3, .65, 1)
        row:SetDisplayText(("A long message that wraps. "):rep(6))
        row:UpdateFrame()
        for _, size in ipairs({24, 13}) do
            option.set(nil, size)
            row:UpdateFrame()
            local _, actual = row.text:GetFont()
            assertEquals(size, actual)
            local height = row.text:GetStringHeight()
            assertTrue(height > size, "Expected multiline text")
            assertTrue(math.abs(row.sunderHeight - height - 2 * row.sunderTextPadding) < 1,
                "Visible and measured line heights disagree")
            local r, g, b = row.text:GetTextColor()
            assertTrue(math.abs(r-.8) < .01 and math.abs(g-.3) < .01 and math.abs(b-.65) < .01,
                "Changing the font lost the sender color")
        end
    end)
    renderer.messageFramePool:Release(row)
    option.set(nil, before)
    assert(ok, failure)
end)

test("Open chat titles and member rows follow messages and independent size choices", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local options = core:GetModule("Config").options.args.chat.args.appearance.args.typography.args
    local host = core:GetModule("Whispers")
    local saved, layout = {}, host:Settings().conversationLayout
    local open = host.hub and host.hub:IsShown()
    local function set(key, value)
        local option = options[key]
        if saved[key] == nil then saved[key] = option.get() end
        option.set(nil, value)
        assertEquals(value, option.get())
    end
    local function exercise()
        host:Settings().conversationLayout = "list"
        host:StartPreview()
        local row = host.previewTabs[1]
        local action = host.previewNavigation.all
        local dock = core:GetModule("UIManager").dock
        for _, entry in ipairs(host.previewConversations) do entry.unread = 0 end
        host:UpdatePreviewBadges()
        local function near(a, b, message)
            assertTrue(math.abs(a - b) < 1, message)
        end
        local function verify(title, member)
            local face = SunderMessageFont:GetFont()
            local function check(label, expected)
                local path, size = label:GetFont()
                assertEquals(face, path)
                assertEquals(expected, size)
            end
            check(ChatFrame1Tab.Text, title)
            local text = ChatFrame1Tab.Text
            assertTrue(text:GetWidth() + .5 >= text:GetUnboundedStringWidth(), "General kept its old text width")
            assertTrue(text:GetStringHeight() <= text:GetHeight() + .5, "General title wrapped")
            check(host.hubTitle, title)
            check(action:GetFontString(), title)
            local left, mark = host.hubChrome:GetLeft(), host.hubMark
            local bubbles = core.Components.WindowManager.roomShortcut
            assertTrue(bubbles:IsVisible() and bubbles.icon:IsVisible(), "General lost the room picker")
            assertFalse(ChatFrame1Tab.titleIcon:IsShown(), "Duplicate General mark")
            near(mark:GetLeft()-left, bubbles.icon:GetLeft()-dock:GetLeft(), "Title icons differ")
            near(bubbles.icon:GetRight()+core.Components.WindowManager:HeaderIconGap(false), text:GetLeft(), "Wrong bubble gap")
            near(host.hubTitle:GetLeft()-left, text:GetLeft()-dock:GetLeft(), "Empty count shifted the title")
            assertFalse(action:GetFontString():IsShown(), "Empty count displayed")
            assertTrue(action:IsVisible() and action:IsEnabled(), "Bubbles lost the picker")
            near(action:GetLeft(), mark:GetLeft(), "Click target missed the icon")
            near(action:GetRight(), mark:GetRight(), "Click target crossed the title")
            local line = host.hubChrome.selectionLine
            assertTrue(line:IsVisible())
            near(line:GetLeft(), mark:GetLeft(), "Underline missed the icon")
            near(line:GetRight(), host.hubTitle:GetLeft()+host.hubTitle:GetUnboundedStringWidth(), "Underline missed the text")
            near(line:GetBottom()-host.hubChrome:GetBottom(), ChatFrame1Tab.selectionLine:GetBottom()-dock:GetBottom(), "Underline baseline differs")
            local edge = host.hub.windowSurface.headerRule
            assertTrue(edge:IsVisible() and math.abs(line:GetBottom()-edge:GetBottom()) < .01,
                "Whispers selection missed its divider")
            local filters = host.peopleFilters
            assertTrue(math.abs(filters.buttons[1].indicator:GetBottom()-filters.rule:GetBottom()) < .01,
                "All filter moved off its divider")
            assertTrue(host.hubChrome.selectionLight:IsVisible())
            check(row:GetFontString(), member)
            assertTrue(select(2, row.personDetails:GetFont()) < member)
            assertEquals(core.Components.WindowManager:PersonRowHeight(), row:GetHeight())
        end
        set("messageFontSize", 16)
        verify(16, 16)
        set("windowTitleFontSize", 11)
        set("memberListFontSize", 20)
        set("messageFontSize", 24)
        verify(11, 20)
        set("windowTitleFontSize", 0)
        verify(18, 20)
        set("memberListFontSize", 0)
        verify(18, 24)
        set("messageFontSize", 12)
        verify(12, 12)
        action:Click()
        assertTrue(host.conversationPicker:IsVisible() and host.conversationPicker.preview)
        host.conversationPicker:Hide()
        for _, count in ipairs({1, 111}) do
            host.previewConversations[1].unread = count
            host:RefreshConversationNavigation(true)
            assertTrue(action:GetFontString():IsVisible())
            assertEquals(count == 1 and "1" or "99+", action:GetText())
            near(action:GetLeft(), host.hubMark:GetLeft(), "Unread detached from bubbles")
            near(action:GetFontString():GetLeft(), host.hubMark:GetRight()+3, "Count overlapped bubbles")
            near(action:GetRight()+3, host.hubTitle:GetLeft(), "Count overlapped name")
            local line = host.hubChrome.selectionLine
            near(line:GetRight(), host.hubTitle:GetLeft()+host.hubTitle:GetUnboundedStringWidth(), "Count left a short underline")
            assertTrue(math.abs(line:GetBottom()-host.hub.windowSurface.headerRule:GetBottom()) < .01)
        end
        host.previewConversations[1].unread = 0
        host:RefreshConversationNavigation(true)
        verify(12, 12)
    end
    local ok, failure = pcall(exercise)
    host:ClearPreviewData()
    host:Settings().conversationLayout = layout
    for key, value in pairs(saved) do options[key].set(nil, value) end
    if not open then host:CloseMessages() end
    assert(ok, failure)
end)
