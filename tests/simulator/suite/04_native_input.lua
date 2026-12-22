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

        transcript:AddDemoMessage("New simulator line")
        transcript:OnFrame()
        assertEquals(core:Localize("Unread messages"), alert.text:GetText())
        assertTrue(rows[25]:GetBottom() < transcript.slider:GetBottom())
        local release = button:GetScript("OnMouseUp")
        release(button, "RightButton")
        assertAlmostEquals(transcript.slider:GetBottom(), rows[23]:GetBottom())
        assertEquals(core:Localize("Unread messages"), alert.text:GetText())
        release(button, "LeftButton")
        assertAlmostEquals(transcript.slider:GetBottom(), rows[25]:GetBottom())
        assertAlmostEquals(height, transcript.slider:GetHeight())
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
            check(host.previewNavigation.all:GetFontString(), title)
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
    end
    local ok, failure = pcall(exercise)
    host:ClearPreviewData()
    host:Settings().conversationLayout = layout
    for key, value in pairs(saved) do options[key].set(nil, value) end
    if not open then host:CloseMessages() end
    assert(ok, failure)
end)
