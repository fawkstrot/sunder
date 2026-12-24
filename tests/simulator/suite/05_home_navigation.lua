test("Standalone navigation keeps row indents and Home owns its heading rules", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    config:OpenSettings("whispers")
    local tree
    for _, child in ipairs(dialog.OpenFrames.Sunder.children) do
        if child.type == "TreeGroup" then tree = child end
    end
    assertNotNil(tree)
    tree:RefreshTree(true, true)
    local offsets = {}
    for _, row in ipairs(tree.buttons) do
        if row:IsShown() then
            assertEquals("LEFT", row.text:GetJustifyH())
            for i = 1, row.text:GetNumPoints() do
                local point, _, _, x = row.text:GetPoint(i)
                if point == "LEFT" then offsets[row.level] = x end
            end
        end
    end
    assertTrue(offsets[1] ~= nil and offsets[2] ~= nil and offsets[2] > offsets[1])

    config:OpenSettings()
    local headings = 0
    local function check(widget)
        if widget.type == "SunderHomeHeading" then
            headings = headings + 1
            assertEquals("LEFT", widget.label:GetJustifyH())
            assertEquals("LEFT", (widget.label:GetPoint(1)))
            assertFalse(widget.left:IsShown())
            assertTrue(widget.right:IsShown())
        end
        for _, child in ipairs(widget.children or {}) do check(child) end
    end
    check(dialog.OpenFrames.Sunder)
    assertEquals(4, headings)
    dialog.OpenFrames.Sunder:Hide()
    local heading = core.Libs.AceGUI:Create("Heading")
    heading:SetText("Another page")
    assertEquals("CENTER", heading.label:GetJustifyH())
    assertTrue(heading.left:IsShown())
    heading:Release()
end)

async_test("Home shortcuts show left-aligned icons and hover feedback after Ace layout", function(done)
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local dialog = core.Libs.AceConfigDialog
    core:GetModule("Config"):OpenSettings()
    -- Relative-width actions have no usable label width until the Ace layout pass.
    C_Timer.After(0, function()
        done(function()
            local found, actions = 0, {}
            local function inspect(widget)
                if widget.type == "SunderAction" then
                    local button = widget.frame
                    local option = assert(widget:GetUserData("option"))
                    assertFalse(actions[option] == true, "Duplicate Home action")
                    actions[option] = true
                    assertTrue(button:IsVisible() and button.icon:IsVisible())
                    assertEquals("LEFT", button.label:GetJustifyH())
                    assertTrue(button.label:GetStringHeight() <= button:GetHeight())
                    assertEquals(0, button.edge:GetAlpha())
                    assertEquals(0, button.fill:GetAlpha())
                    if button:IsEnabled() then
                        button:GetScript("OnEnter")(button)
                        assertTrue(button.fill:GetAlpha() > 0)
                        button:GetScript("OnLeave")(button)
                        assertEquals(0, button.fill:GetAlpha())
                    end
                    found = found + 1
                end
                for _, child in ipairs(widget.children or {}) do inspect(child) end
            end
            local window = dialog.OpenFrames.Sunder
            inspect(window)
            local home = core:GetModule("Config").options.args.home.args
            assertTrue(actions[home.trade] and actions[home.tradeSettings], "Missing Trade entry points")
            window:Hide()
            assertEquals(10, found)
        end)
    end)
end)

test("Disabled Home shortcuts explain the current requirement and stay inert", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local c, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    local cfg = core.db.profile.whispers
    local enabled, layout = cfg.enabled, cfg.conversationLayout
    local function check(key)
        c:OpenSettings()
        local function find(widget)
            if widget.type == "SunderAction" and widget:GetUserData("option") == c.options.args.home.args.favorites then
                return widget.frame
            end
            for _, child in ipairs(widget.children or {}) do
                local found = find(child)
                if found then return found end
            end
        end
        local window = dialog.OpenFrames.Sunder
        local row = assert(find(window), "Missing Favorites shortcut")
        assertFalse(row:IsEnabled())
        assertTrue(row:GetMotionScriptsWhileDisabled())
        row:GetScript("OnEnter")(row)
        assertTrue(dialog.tooltip:IsOwned(row))
        assertEquals(core:Localize(c:CommandAction(key).unavailable()), AceConfigDialogTooltipTextLeft2:GetText())
        row:Click()
        assertTrue(window.frame:IsVisible() and not row:IsEnabled())
        row:GetScript("OnLeave")(row)
        window:Hide()
        assertFalse(row:GetMotionScriptsWhileDisabled())
    end
    local ok, failure = pcall(function()
        cfg.enabled = false
        check("messages")
        cfg.enabled, cfg.conversationLayout = true, "tabs"
        check("favorites")
    end)
    cfg.enabled, cfg.conversationLayout = enabled, layout
    if dialog.OpenFrames.Sunder then dialog.OpenFrames.Sunder:Hide() end
    assert(ok, failure)
end)
