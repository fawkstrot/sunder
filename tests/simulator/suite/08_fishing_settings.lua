test("Fishing validates the key and drops unsubmitted edits when leaving the page", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    local key = config.options.args.fishing.args.key
    local original = key.get()

    local function findKey(widget)
        if widget:GetUserData("option") == key then return widget end
        for _, child in ipairs(widget.children or {}) do
            local found = findKey(child)
            if found then return found end
        end
    end

    local function field()
        local widget = assert(findKey(dialog.OpenFrames.Sunder), "Missing Fishing key")
        assertTrue(widget.editbox:IsVisible())
        return widget
    end

    local function edit(text)
        local widget = field()
        widget.editbox:SetFocus()
        widget.editbox:HighlightText()
        widget.editbox:Insert(text)
        widget.editbox:GetScript("OnTextChanged")(widget.editbox, true)
        assertEquals(text, widget.editbox:GetText())
        assertTrue(widget.button:IsShown())
        return widget
    end

    local function exercise()
        config:OpenSettings("fishing")
        edit("ENTER").button:Click()
        assertEquals(original, key.get())
        assertEquals("ENTER", field().editbox:GetText())
        local valid = original == "CTRL-F8" and "shift-f8" or "ctrl-f8"
        local saved = valid:upper()
        local box = edit(valid).editbox
        box:GetScript("OnEnterPressed")(box)
        assertEquals(saved, key.get())

        local draft = edit("F7")
        core:GetModule("Fishing"):RefreshFishingOptions()
        assertEquals("F7", field().editbox:GetText())
        draft.editbox:ClearFocus()
        assertEquals(saved, key.get())
        config:OpenSettings()
        config:OpenSettings("fishing")
        assertEquals(saved, field().editbox:GetText())
        assertFalse(field().button:IsShown())
        edit("F9").button:Click()
        assertEquals("F9", key.get())
    end

    local ok, reason = pcall(exercise)
    if dialog.OpenFrames.Sunder then dialog.OpenFrames.Sunder:Hide() end
    key.set(nil, original)
    assert(ok, reason)
end)
