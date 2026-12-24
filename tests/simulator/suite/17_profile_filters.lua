test("Profile filters restart an open archive only when the active rule changes", function()
    local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
    local db, copy = core.db, core:GetModule("ChatCopy")
    local original = db:GetCurrentProfile()
    local clear, blocked = "Archive clean fixture", "Archive blocked fixture"
    assert(not db.profiles[clear] and not db.profiles[blocked])
    local rule = {messageBlacklistEnabled=true, messageBlacklist="bridge"}
    local encoded = assert(core:GetModule("ProfileTransfer"):Export(rule))
    db.profiles[blocked] = rule
    db:SetProfile(clear)
    copy:ShowArchive({target="Keva Riverwind", lines={{"Meet at the bridge.", receivedAt=GetServerTime()}}})
    local view = copy.searchView
    local request = view.requestID
    local ok, failure = pcall(function()
        db:SetProfile(blocked)
        assertEquals(request+1, view.requestID, "Profile switch")
        db:SetProfile(clear)
        assertEquals(request+2, view.requestID, "Restore")
        db:CopyProfile(blocked)
        assertEquals(request+3, view.requestID, "Profile copy")
        db:CopyProfile(blocked)
        assertEquals(request+3, view.requestID, "Identical filter")
        db:ResetProfile()
        assertEquals(request+4, view.requestID, "Reset")
        local transfer = core:GetModule("Config").options.args.profile.args.transfer.args
        transfer.importText.set({}, encoded)
        local info = {}
        assert(transfer.replaceProfile.confirm(info))
        transfer.replaceProfile.func(info)
        assertEquals("bridge", db.profile.messageBlacklist)
        assertEquals(request+5, view.requestID, "Import")
    end)
    view.root:Hide()
    db:SetProfile(original)
    db:DeleteProfile(clear)
    db:DeleteProfile(blocked)
    assert(ok, failure)
end)
