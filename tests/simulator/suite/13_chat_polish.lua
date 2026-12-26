local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local copy = core:GetModule("ChatCopy")

test("Main width notifications keep room data through all synchronous native tab callbacks", function()
    local wm, dock = core.Components.WindowManager, core:GetModule("UIManager").dock
    local width = core.db.profile.frameWidth
    local target = width > 520 and width - 40 or width + 40
    dock:UpdateTabOrder()
    local previous = assert(dock.preparedRoomTabs)
    local ok = wm:SetWindowDimension("main", "width", target)
    local same = previous == dock.preparedRoomTabs
    local changed = math.abs(dock:GetWidth() - target) < 1
    wm:SetWindowDimension("main", "width", width)
    assertTrue(ok and changed, "Width fixture did not change the main window")
    assertTrue(same, "Unexpected full room data refresh on a width change")
    dock:UpdateTabOrder()
    assertTrue(previous ~= dock.preparedRoomTabs, "An unknown update reused old room data")
end)

-- Exercise the live renderer without appending synthetic lines to native history.
local function withTranscript(check)
    local renderer = core:GetModule("UIManager"):GetSlidingMessageFrame(ChatFrame1)
    renderer:SetDemoMode(true)
    local ok, failure = pcall(check, renderer)
    renderer:SetDemoMode(false)
    assert(ok, failure)
end

local function render(renderer)
    for i = 1, 12 do
        if not renderer.state.layoutRefreshPending and #renderer.state.incomingMessages == 0 then return end
        renderer:OnFrame()
    end
    error("Renderer did not drain its queued lines")
end

test("First new marks the exact arrival beyond the badge limit and latest clears the divider", function()
    withTranscript(function(renderer)
        for i = 1, 24 do renderer:AddDemoMessage("Earlier line " .. i) end
        render(renderer)
        renderer:GetScript("OnMouseWheel")(renderer, 1)
        renderer.state.demo = nil
        for i = 1, 103 do renderer:AddMessage(ChatFrame1, "Repeated arrival", 1, 1, 1) end
        local receipt = assert(renderer.state.incomingMessages[1])
        render(renderer)
        local overlay = renderer.overlay
        local first, latest = overlay.newMessageAlertFrame.firstNew, overlay.snapToBottomFrame
        assertTrue(first:IsVisible() and latest:IsVisible())
        first:GetScript("OnMouseDown")(first, "LeftButton")
        first:Click("LeftButton")
        local row = renderer.state.messages[25]
        assertTrue(row.whisperSourceToken == receipt and row.newDivider and row.newDivider:IsVisible())
        assertTrue(row:GetBottom() < renderer.messageClip:GetTop() and row:GetTop() > renderer.messageClip:GetBottom())
        assertTrue(latest:IsVisible() and not renderer.state.scrollAtBottom)
        latest:GetScript("OnMouseUp")(latest, "LeftButton")
        assertTrue(renderer.state.scrollAtBottom and not row.newDivider:IsShown())
    end)
end)

test("A rendered web link opens the copy box with its full address and leaves the draft intact", function()
    withTranscript(function(renderer)
        local input, address = ChatFrame1EditBox, "https://example.org/guide?room=party"
        local draft, hints = input:GetText(), core.db.profile.mouseOverTooltips
        local ok, failure = pcall(function()
            core.db.profile.mouseOverTooltips = false
            input:SetText("Unsent link draft")
            renderer.state.demo = nil
            renderer:AddMessage(ChatFrame1, "Read " .. address .. ".", 1, 1, 1)
            render(renderer)
            local row = renderer.state.messages[1]
            local markup = row.sunderDisplayText
            local link, payload = markup:match("(|H(sunderweb:.-)|h.-|h)")
            assert(link, "Missing link in rendered message")
            -- Simulate region-relative bounds for a link in a rendered line.
            row:GetScript("OnHyperlinkEnter")(row, payload, link, row.text, 5, 1, 40, 14)
            assertTrue(row.linkHighlight:IsVisible() and row.linkHighlight:GetWidth() == 40)
            assertTrue(row.linkHighlight:GetHeight() > 1 and row.linkHighlight:GetDrawLayer() == "BORDER")
            assertFalse(GameTooltip:IsShown() and GameTooltip:IsOwned(row))
            assertEquals("Unsent link draft", input:GetText())
            row:GetScript("OnHyperlinkLeave")(row, payload)
            assertFalse(row.linkHighlight:IsShown())
            row:GetScript("OnHyperlinkClick")(row, payload, link, "LeftButton")
            local box = copy.webBox.editbox
            assertTrue(box:IsVisible() and box:HasFocus())
            assertEquals(address, box:GetText())
            assertEquals("Unsent link draft", input:GetText())
        end)
        if copy.webFrame then
            copy.webFrame:Hide()
            copy.webBox:SetText("")
        end
        core.db.profile.mouseOverTooltips = hints
        input:SetText(draft)
        assert(ok, failure)
    end)
end)

async_test("Show context surrounds the archive match and Back restores the filtered results", function(done)
    copy:ShowArchive({target="Simulator", lines={{"one"}, {"two"}, {"needle"}, {"four"}, {"five"}}})
    local view = copy.searchView
    view.input:SetText("needle")
    local function verify()
        assertEquals(1, #view.results)
        local action = view.rows[1].showContext
        assertTrue(action:IsVisible())
        action:GetScript("OnMouseDown")(action, "LeftButton")
        action:Click("LeftButton")
        assertEquals(5, #view.results)
        assertTrue(view.results[3].selected and view.rows[3].accent:IsVisible())
        assertEquals("needle", view.results[3].text)
        view.back:Click("LeftButton")
        assertEquals("needle", view.input:GetText())
        assertEquals(1, #view.results)
        assertEquals("needle", view.results[1].text)
    end
    local function waitForSearch(remaining)
        if view.count ~= 1 and remaining > 0 then
            C_Timer.After(.05, function() waitForSearch(remaining - 1) end)
            return
        end
        done(function()
            local ok, failure = pcall(verify)
            view.root:Hide()
            view.input:SetText("")
            assert(ok, failure)
        end)
    end
    waitForSearch(30)
end)
