test("Whispers divider resizes both panes clear of the scroll rail and resets on double-click", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local host = core:GetModule("Whispers")
    local cfg = host:HubSettings()
    local enabled, layout, saved = cfg.enabled, cfg.conversationLayout, cfg.peoplePaneWidth
    local cursor, pressed = GetCursorPosition, IsMouseButtonDown
    local wasOpen = host.hub and host.hub:IsShown()

    local function exercise()
        cfg.enabled, cfg.conversationLayout, cfg.peoplePaneWidth = true, "list", nil
        host:OpenMessages()
        local hub, list, body = host.hub, host.tabScroll, host.hubContent
        local divider = assert(host.peopleDivider, "Missing Whispers people divider")
        local rail = assert(list.scrollRail, "Missing people list scroll rail")
        local width, height = hub:GetWidth(), hub:GetHeight()
        local initial = host:ConversationListWidth()
        local function checkSplit(expected)
            assertTrue(list:IsVisible() and body:IsVisible(), "Missing list or transcript")
            assertTrue(divider:IsVisible(), "Hidden divider")
            assertTrue(rail:IsVisible(), "Hidden list scrollbar")
            assert(rail:GetRight() <= divider:GetLeft(), string.format(
                "Rail %.2f crosses divider %.2f at width %.2f (list %.2f, seam %.2f, hub %.2f)",
                rail:GetRight(), divider:GetLeft(), expected, list:GetRight(), host.roomStructure.divider:GetLeft(), hub:GetLeft()))
            assertEquals(expected, host:ConversationListWidth())
            assertTrue(math.abs(list:GetRight() - hub:GetLeft() - expected) < 1, "Sidebar edge")
            assertTrue(math.abs(body:GetLeft() - list:GetRight()) < 1, "Transcript edge")
            assertTrue(math.abs(divider:GetLeft() - list:GetRight()) < 1, "Divider left the seam")
            A_Admin.SetMouseOverFrame(divider)
            assertTrue(divider:IsMouseOver() and not rail:IsMouseOver())
            A_Admin.SetMouseOverFrame(rail)
            assertFalse(divider:IsMouseOver())
            assertEquals(width, hub:GetWidth())
            assertEquals(height, hub:GetHeight())
        end

        checkSplit(initial)
        local scale = hub:GetEffectiveScale()
        local x, y = divider:GetCenter()
        local held = true
        GetCursorPosition = function() return x * scale, y * scale end
        IsMouseButtonDown = function(button) return held and button == "LeftButton" end
        divider:GetScript("OnMouseDown")(divider, "LeftButton")
        x = x + 32
        divider:GetScript("OnUpdate")(divider, 0.016)
        checkSplit(initial + 32)
        assertNil(cfg.peoplePaneWidth)
        held = false
        divider:GetScript("OnMouseUp")(divider, "LeftButton")
        assertNil(divider:GetScript("OnUpdate"))
        assertEquals(initial + 32, cfg.peoplePaneWidth)
        host:LayoutHub()
        checkSplit(initial + 32)
        divider:GetScript("OnDoubleClick")(divider, "LeftButton")
        assertNil(cfg.peoplePaneWidth)
        checkSplit(initial)
    end

    local ok, failure = pcall(exercise)
    A_Admin.SetMouseOverFrame(nil)
    GetCursorPosition, IsMouseButtonDown = cursor, pressed
    cfg.enabled, cfg.conversationLayout, cfg.peoplePaneWidth = enabled, layout, saved
    if wasOpen then host:RefreshHubStyle() elseif host.hub then host:CloseMessages() end
    assert(ok, failure)
end)
