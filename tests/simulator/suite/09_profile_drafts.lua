test("Profiles block stale drafts and pending replacements in the visible dialog", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    local transfer = config.options.args.profile.args.transfer.args
    local codec = core:GetModule("ProfileTransfer")
    local original = core.db.profile.bodyPadding
    local first = assert(codec:Export({bodyPadding = original == 11 and 12 or 11}))
    local second = assert(codec:Export({bodyPadding = 21}))

    -- Accept and confirmation both rebuild Ace's tree. Always resolve the
    -- current widget, including when an editor returns from its pool.
    local function find(widget, option)
        if widget:GetUserData("option") == option then return widget end
        for _, child in ipairs(widget.children or {}) do
            local hit = find(child, option)
            if hit then return hit end
        end
    end

    local function field(key)
        return assert(find(dialog.OpenFrames.Sunder, transfer[key]), key)
    end

    local function edit(key, text)
        local widget = field(key)
        local box = widget.editBox or widget.editbox
        box:SetFocus()
        box:HighlightText()
        box:Insert(text)
        box:GetScript("OnTextChanged")(box, true)
        assertEquals(text, box:GetText())
        return widget
    end

    local function exercise()
        config:OpenSettings("profile")
        edit("importText", first).button:Click()
        edit("newProfileName", "Example import").button:Click()
        assertTrue(field("importNew").frame:IsEnabled())
        local replace = field("replaceProfile").frame
        assertTrue(replace:IsEnabled())
        replace:Click()
        assertTrue(dialog.popup:IsShown())
        edit("importText", second)
        assertFalse(field("replaceProfile").frame:IsEnabled())
        assertFalse(field("importNew").frame:IsEnabled())
        dialog.popup.accept:Click()
        assertEquals(original, core.db.profile.bodyPadding)
        assertEquals(second, field("importText").editBox:GetText())
        assertTrue(field("importText").button:IsEnabled())
        assertFalse(field("replaceProfile").frame:IsEnabled())
        field("importText").button:Click()
        assertTrue(field("replaceProfile").frame:IsEnabled())
        assertTrue(field("importNew").frame:IsEnabled())

        local name = edit("newProfileName", "Another name")
        assertFalse(field("importNew").frame:IsEnabled())
        assertTrue(field("replaceProfile").frame:IsEnabled())
        name.button:Click()
        assertTrue(field("importNew").frame:IsEnabled())
        edit("importText", "unfinished")
        config:OpenSettings("messages")
        config:OpenSettings("profile")
        assertEquals("unfinished", field("importText").editBox:GetText())
        assertFalse(field("replaceProfile").frame:IsEnabled())
        assertFalse(field("importNew").frame:IsEnabled())
    end

    local ok, reason = pcall(exercise)
    if dialog.popup and dialog.popup:IsShown() then dialog.popup.cancel:Click() end
    if dialog.OpenFrames.Sunder then dialog.OpenFrames.Sunder:Hide() end
    transfer.newProfileName.set(nil, "")
    transfer.importText.set(nil, "")
    assert(ok, reason)
end)
