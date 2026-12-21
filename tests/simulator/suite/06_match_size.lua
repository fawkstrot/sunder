async_test("Standalone Match size keeps Whispers selected after Cancel and Link width", function(done)
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local config, dialog = core:GetModule("Config"), core.Libs.AceConfigDialog
    local wm = core.Components.WindowManager
    local fields = config.options.args.chat.args.windows.args.inspector.args
    local width, height = wm:WindowSize("messages")
    local previous = config.inspector

    -- Ace releases and reuses widgets on every click. Resolve the current
    -- controls by registry option and read the labels the player sees.
    local function panel()
        local controls, labels = {}, {}
        local function visit(widget)
            local option = widget:GetUserData("option")
            if option then controls[option] = widget.frame end
            local label = widget.type == "CheckBox" and widget.text or widget.label or widget.frame.label
            if label and label.GetText and label:IsVisible() then
                labels[#labels+1] = label:GetText() or ""
            end
            for _, child in ipairs(widget.children or {}) do visit(child) end
        end
        visit(dialog.OpenFrames.Sunder)
        return controls, table.concat(labels, "\n")
    end

    local function inspector()
        local controls = panel()
        assertEquals("messages", fields.target.get())
        assertNotNil(controls[fields.width])
        assertNotNil(controls[fields.height])
        assertNotNil(controls[fields.copy])
        assertNil(controls[fields.source])
        return controls[fields.match]
    end

    local function focused()
        local controls, labels = panel()
        assertNil(controls[fields.copy])
        assertNil(controls[fields.width])
        assertNil(controls[fields.height])
        assertNotNil(controls[fields.source])
        assertNotNil(controls[fields.cancel])
        return controls, labels
    end

    local function prepare()
        config:InspectWindow("messages")
        inspector():Click()
        local controls = focused()
        assertFalse(controls[fields.apply]:IsEnabled())
        controls[fields.cancel]:Click()
        local match = inspector()
        local w, h = wm:WindowSize("messages")
        assertEquals(width, w)
        assertEquals(height, h)
        assertNil((wm:SizeOwner("messages", "width")))
        assertNil((wm:SizeOwner("messages", "height")))
        match:Click()
        fields.source.set(nil, "main")
        fields.axis.set(nil, "width")
        fields.keep.set(nil, true)
        dialog:Open("Sunder")
    end

    local function confirm()
        local controls, labels = focused()
        assertTrue(labels:find("Match size for Whispers", 1, true) ~= nil, labels)
        assertTrue(labels:find("Keep width in sync with General", 1, true) ~= nil, labels)
        local apply, cancel = controls[fields.apply], controls[fields.cancel]
        assertEquals("Link width", apply.label:GetText())
        assertEquals("Cancel", cancel.label:GetText())
        assertTrue(apply:GetHeight() >= 32 and cancel:GetHeight() >= 32)
        assertTrue(math.abs(apply:GetTop() - cancel:GetTop()) < 1)
        local gap = cancel:GetLeft() - apply:GetRight()
        assertTrue(gap >= -1 and gap <= 12)
        apply:Click()
        inspector()
        local _, source = wm:SizeOwner("messages", "width")
        assertEquals("main", source)
        assertNil((wm:SizeOwner("messages", "height")))
    end

    local ready, failure = pcall(prepare)
    C_Timer.After(0, function()
        done(function()
            if ready then ready, failure = pcall(confirm) end
            if dialog.OpenFrames.Sunder then dialog.OpenFrames.Sunder:Hide() end
            wm:UnlinkWindowSize("messages", "width")
            wm:WriteWindowSize(wm:SizeWindow("messages"), width, height)
            config.inspector = previous
            assert(ready, failure)
        end)
    end)
end)
