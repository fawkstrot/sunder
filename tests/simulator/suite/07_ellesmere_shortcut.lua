test("The Ellesmere shortcut opens the same Sunder window as direct navigation", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local e, c, dialog = core:GetModule("Ellesmere"), core:GetModule("Config"), core.Libs.AceConfigDialog
    local previous, registered, slot = EllesmereUI, e.shortcutAPI, e.shortcut
    local panel = CreateFrame("Frame", nil, UIParent)
    panel:SetSize(1005, 400)
    panel:SetPoint("CENTER")
    local api, page = {}, nil
    function api.RegisterPlugin(id, spec)
        assertEquals("Sunder", id)
        assertEquals(1, #spec.modules)
        page = spec.modules[1]
        return true
    end
    function api.GetPluginModuleKey(id, key) return "plugin:"..id..":"..key end
    function api:GetActiveModule() return api.GetPluginModuleKey("Sunder", page.key) end
    function api:GetActivePage() return page.pages[1] end
    function api:IsShown() return panel:IsShown() end
    function api:Hide() panel:Hide() end

    local function visit()
        EllesmereUI = api
        e:RegisterOptions()
        assertEquals(1, #page.pages)
        page.buildPage(page.pages[1], panel, 0)
        local button = e.shortcut.button
        assertTrue(button:IsVisible() and button:IsEnabled())
        assertEquals("Open Sunder settings", button.label:GetText())
        assertTrue(button:GetWidth() <= 200 and button.label:GetStringHeight() < button:GetHeight())
        assertTrue(not dialog.OpenFrames.Sunder)
        button:Click()
        assertFalse(panel:IsShown())
        local window = dialog.OpenFrames.Sunder
        assertTrue(window.frame:IsVisible())
        assertEquals("home", dialog:GetStatusTable("Sunder").groups.selected)
        panel:Show()
        c:OnSlashCommand("whispers")
        assertFalse(panel:IsShown())
        assertEquals(window, dialog.OpenFrames.Sunder)
        assertEquals("chat\001whispers", dialog:GetStatusTable("Sunder").groups.selected)
        panel:Show()
        page.buildPage(page.pages[1], panel, 0)
        assertEquals(button, e.shortcut.button)
        button:Click()
        assertEquals("home", dialog:GetStatusTable("Sunder").groups.selected)
        assertEquals(window, dialog.OpenFrames.Sunder)
    end

    local ok, reason = pcall(visit)
    panel:Hide()
    if dialog.OpenFrames.Sunder then dialog.OpenFrames.Sunder:Hide() end
    EllesmereUI, e.shortcutAPI, e.shortcut = previous, registered, slot
    assert(ok, reason)
end)
