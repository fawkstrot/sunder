-- Discovered by upstream run-tests; never included in a release package.
test("Sunder initializes its database and nameplate feature", function()
    assertNotNil(A_Admin)
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    assertNotNil(core.db.profile)
    assertNotNil(core.features.nameplates)
end)

test("The standalone dialog selects Home, features and nested chat destinations", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    local sample = core.Libs.AceGUI:Create("Frame")
    local original = {sample.frame:GetResizeBounds()}
    sample:Release()
    dialog:SetDefaultSize("Sunder", 400, 540)
    local function expectPage(section, expected)
        config:OpenSettings(section)
        local frame = dialog.OpenFrames.Sunder
        assertNotNil(frame)
        assertTrue(frame.frame:IsShown())
        assertTrue(frame.frame:GetWidth() >= 680, "An undersized tree clips profile and visibility labels")
        assertEquals(expected, dialog:GetStatusTable("Sunder").groups.selected)
    end
    expectPage("nameplates", "nameplates")
    expectPage("whispers", "chat\001whispers")
    expectPage("party", "chat\001party")
    expectPage("opacity", "chat\001visibility")
    expectPage("visibility", "chat\001visibility")
    expectPage("windows", "chat\001windows")
    expectPage("messages", "chat\001messages")
    expectPage("appearance", "chat\001appearance")
    expectPage("guild", "chat\001guild")
    expectPage("itemProtection", "itemProtection")
    expectPage("profile", "profile")
    expectPage(nil, "home")
    local backing = dialog.OpenFrames.Sunder.frame.sunderDialogBacking
    assertNotNil(backing)
    assertTrue(backing:IsShown())
    -- AceConfigDialog:Close defers to OnUpdate. Hide now through the same
    -- path the Close button uses, so this test also checks the returned frame.
    dialog.OpenFrames.Sunder:Hide()
    assertNil(dialog.OpenFrames.Sunder)
    assertFalse(backing:IsShown())
    local borrowed = core.Libs.AceGUI:Create("Frame")
    borrowed:Show()
    assertEquals(table.concat(original, ","), table.concat({borrowed.frame:GetResizeBounds()}, ","))
    dialog:SetDefaultSize("Sunder", 900, 650)
    assertFalse(backing:IsShown())
    borrowed:Release()
end)

test("Matching General reads a live resize and keeps only the requested axis", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    local wm = core.Components.WindowManager
    local fields = config.options.args.chat.args.windows.args.inspector.args
    local mover = core:GetModule("UIManager").moverFrame
    local resize = assert(mover.resizeOptions)
    local function drag(w, h)
        resize.apply(w, h)
        resize.finish()
        wm:WindowGeometryChanged(mover)
    end
    local width, height = wm:WindowSize("main")
    local roomWidth, roomHeight = wm:WindowSize("messages")
    local ok, failure = pcall(function()
        config:InspectWindow("messages", "match")
        assertEquals("messages", fields.target.get())
        assertEquals("Choose a source window.", fields.source.values()[fields.source.get()])
        assertTrue(fields.apply.disabled())
        fields.source.set(nil, "main")
        fields.axis.set(nil, "width")
        fields.keep.set(nil, true)
        drag(734, 312)
        assertTrue(fields.preview.name():find("734", 1, true) ~= nil)
        assertFalse(fields.apply.disabled())
        fields.apply.func()
        assertEquals("734", fields.width.get())
        assertTrue(fields.width.disabled())
        assertFalse(fields.height.disabled())
        fields.lock.set(nil, true)
        drag(705, 285)
        assertEquals("734", fields.width.get())
        fields.lock.set(nil, false)
        assertEquals("705", fields.width.get())
        fields.unlinkWidth.func()
        drag(777, 315)
        assertEquals("705", fields.width.get())
        assertEquals(string.format("%.0f", roomHeight), fields.height.get())
    end)
    wm:SetWindowLocked("messages", false)
    wm:UnlinkWindowSize("messages", "width")
    wm:WriteWindowSize(wm:SizeWindow("messages"), roomWidth, roomHeight)
    drag(width, height)
    if dialog.OpenFrames.Sunder then dialog.OpenFrames.Sunder:Hide() end
    config.inspector = nil
    assert(ok, failure)
end)

local function findOption(container, option)
    assert(option ~= nil, "Missing registry option")
    local seen = {}
    local function visit(parent)
        for _, child in ipairs(parent.children or {}) do
            local entry = child:GetUserData("option")
            if entry == option then return child end
            if entry then seen[#seen+1] = tostring(entry.name) end
            local nested = visit(child)
            if nested then return nested end
        end
    end
    local control = visit(container)
    assert(control, "Expected "..tostring(option.name).." in "..table.concat(seen, "/"))
    return control
end

test("Standalone feature resets honor cancel and reset only the named feature", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    local profile = core.db.profile
    local whispers = profile.whispers
    local previous = whispers.hubWidth
    local pad = profile.bodyPadding
    local page = config.options.args.itemProtection.args
    local option = page.resetFeature
    config:OpenSettings("itemProtection")
    assertTrue(option.hidden())
    findOption(dialog.OpenFrames.Sunder, page.manageSettings).frame:Click()
    assertFalse(option.hidden())
    local function prompt()
        local button = findOption(dialog.OpenFrames.Sunder, option)
        assertNotNil(button)
        button:Fire("OnClick")
        assertTrue(dialog.popup:IsShown())
        assertEquals(option.confirmText, dialog.popup.text:GetText())
        assertFalse(profile.itemProtection.tooltip)
    end
    profile.itemProtection.tooltip = false
    prompt()
    dialog.popup.cancel:Click()
    assertFalse(profile.itemProtection.tooltip)
    prompt()
    dialog.popup.accept:Click()
    assertFalse(dialog.popup:IsShown())
    assertTrue(profile.itemProtection.tooltip)
    assertTrue(core.db.profile == profile and profile.whispers == whispers)
    assertEquals(previous, whispers.hubWidth)
    assertEquals(pad, profile.bodyPadding)
    dialog.OpenFrames.Sunder:Hide()
end)

test("Home reveals Whispers and search after Ace redraws the panel", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    local home = config.options.args.home.args
    local cfg, whispers = core.db.profile.whispers, core:GetModule("Whispers")
    local enabled, layout = cfg.enabled, cfg.conversationLayout
    local function button(key)
        local control = findOption(dialog.OpenFrames.Sunder, home[key])
        assertNotNil(control)
        return control
    end
    local function launch(key)
        config:OpenSettings()
        button(key).frame:Click()
        -- Exercise the deferred Ace close after ActivateControl's redraw.
        local update = dialog.frame:GetScript("OnUpdate")
        assertNotNil(update)
        update(dialog.frame, 0)
        assertNil(dialog.OpenFrames.Sunder)
    end
    cfg.enabled = false
    config:OpenSettings()
    assertFalse(button("whispers").frame:IsEnabled())
    assertFalse(button("favorites").frame:IsEnabled())
    cfg.enabled, cfg.conversationLayout = true, "tabs"
    config:OpenSettings()
    assertTrue(button("whispers").frame:IsEnabled())
    assertFalse(button("favorites").frame:IsEnabled())
    cfg.conversationLayout = "list"
    launch("whispers")
    assertTrue(whispers.hub:IsVisible())
    launch("favorites")
    assertTrue(whispers.hub:IsVisible())
    assertEquals("favorites", whispers.peopleFilter)
    whispers:CloseMessages()
    cfg.enabled, cfg.conversationLayout = enabled, layout
    launch("search")
    local view = core:GetModule("ChatCopy").searchView
    assertTrue(view.root:IsVisible())
    assertTrue(view.input:HasFocus())
    view.root:Hide()
end)

test("Sunder binding labels resolve at startup", function()
    assertEquals("Sunder", BINDING_HEADER_SUNDER)
    for _, action in ipairs({"SUNDER_PROTECT_ITEM", "SUNDER_OPEN_CHAT", "SUNDER_OPEN_CHAT_SLASH", "ROTBOT_FOREVER_PROTECT_ITEM"}) do
        local label = _G["BINDING_NAME_" .. action]
        assertType("string", label)
        assertTrue(label ~= "" and not label:find("_", 1, true))
    end
end)

test("Version history builds on first use and reuses its window", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config = core:GetModule("Config")
    assertNil(SunderNewsFrame)
    local text = core:GetModule("Hyperlinks"):NewsLink()
    local link = text:match("|H([^|]+)|h")
    assertEquals("addon:Sunder:opennews", link)
    SetItemRef(link, text, "LeftButton", ChatFrame1)
    local frame = SunderNewsFrame
    assertNotNil(frame)
    assertNotNil(frame.sunderDialogBacking)
    assertTrue(frame:IsShown())
    frame:Hide()
    config:OnSlashCommand("news")
    assertEquals(frame, SunderNewsFrame)
    assertTrue(frame:IsShown())
    assertTrue(frame.sunderDialogBacking:IsShown())
    frame:Hide()
end)
