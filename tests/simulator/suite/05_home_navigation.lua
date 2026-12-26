-- The simulator renders SetText but does not mirror it to GameTooltipTextLeft1.
-- Observe the actual first line without replacing the tooltip or its rendering.
local function hoverChoice(row, menu)
    local firstLine, setText = nil, GameTooltip.SetText
    GameTooltip.SetText = function(tip, text, ...)
        firstLine = text
        return setText(tip, text, ...)
    end
    local ok, err = pcall(row:GetScript("OnEnter"), row)
    GameTooltip.SetText = setText
    assert(ok, err)
    assertTrue(GameTooltip:IsShown() and GameTooltip:IsOwned(row))
    assertTrue(GameTooltip:GetBottom() >= menu:GetTop() or GameTooltip:GetTop() <= menu:GetBottom(),
        "The menu can cover a clamped tooltip")
    return firstLine
end

test("Clipped profile choices reveal their full names before switching", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local gui = core.Libs.AceGUI
    local picker = gui:Create(core.OptionDropdown)
    picker.frame:SetParent(UIParent)
    picker.frame:SetPoint("CENTER")
    picker:SetWidth(210)
    picker.frame:Show()
    local stem = string.rep("W", 30)
    local names = {"Default", stem.."A", stem.."B"}
    picker:SetList(names, {1, 2, 3}, core.OptionChoice)
    picker:SetValue(1)
    picker.button:Click()
    for index, item in ipairs(picker.pullout.items) do
        local row = item.frame
        assertTrue(row:IsVisible())
        if index == 1 then
            row:GetScript("OnEnter")(row)
            assertFalse(GameTooltip:IsOwned(row))
        else
            assertEquals(names[index], hoverChoice(row, picker.pullout.frame))
        end
        assertEquals(1, picker:GetValue())
        if index == 3 then picker.button:Click() else row:GetScript("OnLeave")(row) end
        assertFalse(GameTooltip:IsShown() and GameTooltip:IsOwned(row))
    end
    picker:Release()
end)

test("Standalone navigation keeps row indents and Home owns its heading rules", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    config:OpenSettings("windows")
    local tree
    for _, child in ipairs(dialog.OpenFrames.Sunder.children) do
        if child.type == "TreeGroup" then tree = child end
    end
    assertNotNil(tree)
    tree:RefreshTree(true, true)
    local offsets, hovered = {}, {}
    local _, normalSize = GameFontHighlight:GetFont()
    for _, row in ipairs(tree.buttons) do
        if row:IsShown() then
            assertEquals("LEFT", row.text:GetJustifyH())
            if row.level > 1 then
                local _, size = row.text:GetFont()
                assertEquals(normalSize, size, "Nested settings navigation should match regular label text")
            end
            if not row.selected and not hovered[row.level] then
                hovered[row.level] = row
                row:LockHighlight()
                row:GetScript("OnEnter")(row)
                assertEquals("LEFT", row.text:GetJustifyH())
                assertFalse(row.text:IsTruncated(), "A default navigation caption should fit on hover")
                if row.text.IsTruncated and not row.text:IsTruncated() then
                    assertFalse(dialog.tooltip:IsShown() and dialog.tooltip:GetOwner()==row and dialog.tooltip:NumLines()==1)
                end
                row:GetScript("OnLeave")(row)
                assertEquals("LEFT", row.text:GetJustifyH())
                row:UnlockHighlight()
                assertEquals("LEFT", row.text:GetJustifyH())
            end
            for i = 1, row.text:GetNumPoints() do
                local point, _, _, x = row.text:GetPoint(i)
                if point == "LEFT" then offsets[row.level] = x end
            end
        end
    end
    assertTrue(offsets[1] ~= nil and offsets[2] ~= nil and offsets[2] > offsets[1])
    assertTrue(hovered[1] ~= nil and hovered[2] ~= nil)
    dialog.OpenFrames.Sunder:Hide()
    assertEquals(GameFontNormal, hovered[1]:GetNormalFontObject())
    assertEquals(GameFontHighlight, hovered[1]:GetHighlightFontObject())
    assertEquals(GameFontHighlightSmall, hovered[2]:GetNormalFontObject())
    assertEquals(GameFontHighlightSmall, hovered[2]:GetHighlightFontObject())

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

test("Settings tabs use normal type without duplicate help and release native fonts", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    config:OpenSettings("about", "about")
    local function find(widget)
        if widget.type == "TabGroup" then return widget end
        for _, child in ipairs(widget.children or {}) do
            local group = find(child)
            if group then return group end
        end
    end
    local group = assert(find(dialog.OpenFrames.Sunder))
    local first, nextTab = group.tabs[1], group.tabs[2]
    local _, size = GameFontNormal:GetFont()
    local function check(button)
        local label = button:GetFontString()
        assertEquals(size, (select(2, label:GetFont())))
        assertFalse(label:IsTruncated())
    end
    check(first)
    nextTab:LockHighlight()
    nextTab:GetScript("OnEnter")(nextTab)
    check(nextTab)
    assertFalse(dialog.tooltip:IsOwned(nextTab) and dialog.tooltip:IsShown())
    nextTab:GetScript("OnLeave")(nextTab)
    nextTab:UnlockHighlight()
    nextTab:Click()
    assertTrue(nextTab.selected)
    group:BuildTabs()
    check(first)
    check(nextTab)
    first:SetDisabled(true)
    assertEquals(GameFontDisable, first:GetDisabledFontObject())
    first:SetDisabled(false)
    dialog.OpenFrames.Sunder:Hide()
    assertEquals(GameFontNormalSmall, first:GetNormalFontObject())
    assertEquals(GameFontHighlightSmall, nextTab:GetHighlightFontObject())
    assertEquals(GameFontHighlightSmall, nextTab:GetDisabledFontObject())
end)

test("The chat font picker keeps SharedMedia previews at the adjacent label size", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    config:OpenSettings("appearance")
    local data = config.options.args.chat.args.appearance.args.typography.args.fallback
    local function find(parent)
        if parent:GetUserData("option") == data then return parent end
        for _, child in ipairs(parent.children or {}) do
            local picker = find(child)
            if picker then return picker end
        end
    end
    local picker = assert(find(dialog.OpenFrames.Sunder))
    local frame = picker.frame
    local stock = core.Libs.AceGUI:Create("LSM30_Font")
    stock:SetList(data.values)
    stock:SetValue(picker:GetValue())
    assertEquals(data.values, core.Libs.LSM:HashTable("font"))
    assertEquals(stock.frame.text:GetText(), frame.text:GetText())
    assertEquals((stock.frame.text:GetFont()), (frame.text:GetFont()))
    assertEquals("LEFT", frame.label:GetJustifyH())
    assertEquals("RIGHT", frame.text:GetJustifyH())
    assertEquals(select(2, GameFontNormal:GetFont()), (select(2, frame.label:GetFont())))
    assertEquals(select(2, GameFontHighlight:GetFont()), (select(2, frame.text:GetFont())))
    assertEquals(select(2, GameFontHighlightSmall:GetFont()), (select(2, stock.frame.text:GetFont())))
    stock:Release()
    frame.dropButton:Click()
    assertTrue(picker.dropdown:IsVisible())
    frame.dropButton:Click()
    assertNil(picker.dropdown)
    local long = string.rep("W", 30).." font"
    local list = {[long] = (frame.text:GetFont())}
    picker:SetList(list)
    picker:SetValue(long)
    frame.dropButton:GetScript("OnEnter")(frame.dropButton)
    assertTrue(dialog.tooltip:IsOwned(frame))
    local last = _G["AceConfigDialogTooltipTextLeft"..dialog.tooltip:NumLines()]
    assertEquals(long, last:GetText())
    frame.dropButton:GetScript("OnLeave")(frame.dropButton)
    frame.dropButton:Click()
    local row = picker.dropdown.contentRepo[1]
    assertEquals(long, hoverChoice(row, picker.dropdown))
    frame.dropButton:Click()
    assertFalse(GameTooltip:IsShown() and GameTooltip:IsOwned(row))
    for _, event in ipairs({"OnEnter", "OnLeave", "OnHide"}) do assertNil(row:GetScript(event)) end
    dialog.OpenFrames.Sunder:Hide()
end)

test("Text options hover leaves the Member size selector visible after expansion", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    config:OpenSettings("appearance")
    local option = config.options.args.chat.args.appearance.args.typography.args.details
    local function find(widget)
        if widget.type == "SunderDisclosure" and widget:GetUserData("option") == option then
            return widget.frame
        end
        for _, child in ipairs(widget.children or {}) do
            local row = find(child)
            if row then return row end
        end
    end
    local function inspect()
        local row = assert(find(dialog.OpenFrames.Sunder), "Missing Text options")
        assertTrue(row:IsVisible() and not row.label:IsTruncated())
        row:GetScript("OnEnter")(row)
        assertTrue(row.hover)
        assertFalse(dialog.tooltip:IsShown() and dialog.tooltip:IsOwned(row), "Repeated heading covers Member size")
        row:GetScript("OnLeave")(row)
        return row
    end
    local initial = core.disclosureExpanded[option]
    inspect():Click()
    assertEquals(not initial, core.disclosureExpanded[option])
    inspect():Click()
    assertEquals(initial, core.disclosureExpanded[option])
    dialog.OpenFrames.Sunder:Hide()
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
