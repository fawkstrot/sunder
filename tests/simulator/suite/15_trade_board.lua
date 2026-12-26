local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local trade = core:GetModule("TradeChat")
local bar = "|cff0070dd|Hitem:12360::::::::60:::::|h[Arcanite Bar]|h|r"
local offer = "WTS " .. bar .. " 16g each"
local sender = "Mira Emberforge"

test("Enter writes to regular Trade below floating and mounted offers without touching General", function()
    local ui, wm = core:GetModule("UIManager"), core.Components.WindowManager
    local list, name = GetChannelList, GetChannelName
    local info, regional = C_ChatInfo.GetChannelInfoFromIdentifier, C_ChatInfo.IsChannelRegional
    local general, previous, saved = ChatFrame1EditBox, ChatFrame1EditBox:GetText(), core.db.char.tradeChat
    local joined, slot, draft = true, 7, "Unsent Trade offer"
    local instance, club = 0, "LocalClub"
    local service = C_ChatInfo.IsRegionalServiceAvailable
    local regionalSlot, labels = nil, {}
    local function enter(expected)
        assertFalse(GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or ChatFrameUtil.GetActiveWindow(), "Selecting Trade took focus before Enter")
        ui:HandleChatInputBinding(false)
        local box = assert(ChatFrameUtil.GetActiveWindow(), "Enter did not open a native editor")
        assert(box ~= general and box:HasFocus() and box:IsVisible(), "Enter missed the Trade editor")
        assertEquals("CHANNEL", box:GetChatType())
        assertEquals(slot, box:GetChannelTarget())
        assert(box.header:IsVisible() and box.header:GetText():find("Trade", 1, true), "Missing Trade audience")
        assertEquals(expected, box:GetText())
        local view, hub = trade.tradeView, trade.room.hub
        assert(view.rows[1]:IsVisible() and view.rows[1].post.raw == offer, "Typing hid the offer")
        assert(box:GetTop() <= view.scroll:GetBottom() + 1 and box:GetBottom() >= hub:GetBottom() - 1
            and box:GetLeft() >= hub:GetLeft() - 1 and box:GetRight() <= hub:GetRight() + 1,
            "Trade editor overlaps the list or escapes the room")
        assertEquals("Unsent General draft", general:GetText())
        return box
    end
    local ok, failure = pcall(function()
        GetChannelList = function()
            if slot == 4 then
                if joined then return 2, "Custom", false, 7, club, false, 4, labels.joined or "Trade", false end
                return 2, "Custom", false, 7, club, false
            end
            if joined then return 2, "Custom", false, slot, "Trade", false end
            return 2, "Custom", false
        end
        GetChannelName = function(id)
            if slot == 4 and (tonumber(id) == 7 or id == club) then return 7, club, 0, false end
            if tonumber(id) == slot or id == "Trade" then
                if joined then return slot, labels.header or "Trade", instance, false end
                return 0
            end
            if tonumber(id) == 2 or id == "Custom" then return 2, "Custom", 0, false end
            return name(id)
        end
        C_ChatInfo.IsChannelRegional = function(id) return id == regionalSlot end
        C_ChatInfo.IsRegionalServiceAvailable = function() return true end
        C_ChatInfo.GetChannelInfoFromIdentifier = function(id)
            if slot == 4 and (tonumber(id) == 7 or id == club) then return {name=labels.club or club, localID=7, zoneChannelID=0} end
            if joined and (tonumber(id) == slot or id == "Trade") then
                return {name=labels.record or "Trade", localID=slot, zoneChannelID=2, channelType=Enum.PermanentChatChannelType.Zone}
            end
            if tonumber(id) == 2 or id == "Custom" then return {name="Custom", localID=2, zoneChannelID=0} end
        end
        core.db.char.tradeChat = {}
        trade:ResetTradeRoom()
        ui.dock:QuickShow()
        ChatFrame1Tab:Click("LeftButton")
        general:SetText("Unsent General draft")
        assert(trade:GetBoard():Observe(sender, "Player-1-00000001", offer, GetTime()))
        assertTrue(trade:Open())
        assertFalse(trade.room.inMain)
        local box = enter("")
        box:Insert(draft)
        trade.room.hubActionButtons.Minimize:Click()
        trade.room.minimizedTab:Click()
        assert(wm.activeRoomTab == trade.room and trade.room.inMain)
        enter(draft)
        ChatFrame1Tab:Click("LeftButton")
        assertFalse(box:HasFocus())
        trade.room.minimizedTab:Click()
        box = enter(draft)
        local anchor = core.db.profile.editBoxAnchor
        local position = anchor.position
        anchor.position = "ABOVE"
        local anchored, reason = pcall(box.UpdateAnchor, box)
        anchor.position = position
        assert(anchored, reason)
        assert(math.abs(box:GetBottom() - trade.room.hub:GetBottom()) <= 1
            and box:GetTop() <= trade.tradeView.scroll:GetBottom() + 1, "Above-chat preference moved Trade input")

        -- Reuse 7 before the channel event arrives. Run only the native
        -- pre-send notification, never the send or Enter script.
        box:SetCursorPosition(6)
        slot = 4
        box:OnPreSendText()
        assertEquals("", box:GetText(), "Slot reuse left text available to the native sender")
        assert(not box:HasFocus() and not ChatFrameUtil.GetActiveWindow(), "Slot reuse reopened an editor")
        assert(trade.tradeInputNotice:IsVisible() and trade.tradeNoticeTimer, "Missing retained draft notice")
        local search = trade.tradeView.search
        search:SetFocus()
        ui:HandleChatInputBinding(false)
        local keptSearch = search:HasFocus() and not ChatFrameUtil.GetActiveWindow()
        search:ClearFocus()
        assert(keptSearch, "Enter interrupted Trade search")
        enter(draft)
        assert(box.header:GetText():find("4. Trade", 1, true), "Header retained the old channel")
        assertEquals(6, box:GetCursorPosition(), "Trade lost the insertion point")
        assert(not trade.tradeInputNotice:IsVisible() and not trade.tradeNoticeTimer, "Retained a stale draft notice")
        box:OnEscapePressed()
        assertFalse(box:HasFocus())
        enter("")
        box:Insert("Check the region")
        instance = 44
        trade:RecheckTradeInput()
        assert(not box:HasFocus() and box:GetText() == "", "Region changed under an open Trade prompt")
        enter("Check the region")
        assert(box.header:GetText():find("Trade 44", 1, true), "Header retained the old instance")
        box:OnEscapePressed()
        enter("")
        -- Commands typed inside the field remain native. A manual channel
        -- draft belongs only to that channel, never to plain Trade entry.
        assert(box:HandleChatType("", "/7", 0))
        box:Insert("Club draft")
        club = "Replacement"
        box:OnPreSendText()
        assert(not box:HasFocus() and box:GetText() == "", "Custom channel changed under a draft")
        enter("")
        assert(box:HandleChatType("", "/7", 0))
        assertEquals("", box:GetText(), "New channel inherited old draft")
        box:OnEscapePressed()
        club = "LocalClub"
        enter("")
        assert(box:HandleChatType("", "/7", 0))
        assertEquals("Club draft", box:GetText(), "Matching manual destination lost its draft")
        box:OnEscapePressed()
        enter("")
        box:SetChatType("PARTY")
        box:SetText("Group draft")
        ChatFrame1Tab:Click("LeftButton")
        trade.room.minimizedTab:Click()
        enter("")
        -- The same /p in a new group must not recover a draft from the
        -- previous group. Exercise both a stable recipient and a change.
        local party, guild = core:GetModule("PartyChat"), core:GetModule("GuildChat")
        local oldGuildKey, oldInGuild = guild.GuildKey, IsInGuild
        local beforeGroup, beforeRaid = IsInGroup, IsInRaid
        local fields = {"grouped", "sessionKey", "channel", "groupInitialized", "waitingForRoster",
            "leftSinceRefresh", "rosterComplete", "awaitingGroup"}
        local savedFields = {}
        for _, key in ipairs(fields) do savedFields[key] = party[key] end
        local groupOK, why = pcall(function()
            local guildID = "FirstGuild@Forever"
            guild.GuildKey = function() return guildID end
            IsInGuild = function() return true end
            IsInRaid = function() return party.channel == "RAID" end
            IsInGroup = function(category)
                if category == LE_PARTY_CATEGORY_INSTANCE then return party.channel == "INSTANCE_CHAT" end
                return party.channel ~= "INSTANCE_CHAT"
            end
            party.grouped, party.groupInitialized, party.rosterComplete = true, true, true
            party.waitingForRoster, party.leftSinceRefresh, party.awaitingGroup = nil, nil, nil
            for _, row in ipairs({{"PARTY","/P"}, {"RAID","/RAID"}, {"INSTANCE_CHAT","/I"}, {"GUILD","/G"}}) do
                local kind, command = row[1], row[2]
                party.channel, party.sessionKey = kind, "party:one"
                local function selectCommand()
                    assert(box:HandleChatType("", command, 0), command)
                    assertEquals(kind, box:GetChatType())
                end
                selectCommand()
                box:SetText("For the original audience")
                trade:ParkTradeInput()
                enter("")
                selectCommand()
                assertEquals("For the original audience", box:GetText(), kind .. " lost the original draft")
                trade:ParkTradeInput()
                if kind == "GUILD" then guildID = "SecondGuild@Forever" else party.sessionKey = "party:two" end
                enter("")
                selectCommand()
                assertEquals("", box:GetText(), kind .. " resumed another group's draft")
                box:Insert("Second audience only")
                if kind == "GUILD" then guildID = "ThirdGuild@Forever" else party.leftSinceRefresh = true end
                box:OnPreSendText()
                assert(not box:HasFocus() and box:GetText() == "", kind .. " retained a stale outgoing audience")
                party.leftSinceRefresh = nil
                enter("")

                -- A pending roster or guild lookup is not a recipient. A
                -- later successful lookup cannot identify the initial group.
                if kind == "GUILD" then guildID = nil else party.waitingForRoster = true end
                selectCommand()
                box:SetText("Written while the roster was loading")
                if kind == "GUILD" then
                    guildID = "JoinedGuild@Forever"
                else
                    party.waitingForRoster, party.sessionKey = nil, "party:joined"
                end
                box:OnPreSendText()
                assert(not box:HasFocus() and box:GetText() == "", kind .. " accepted an unknown initial audience")
                assert(trade.tradeInputNotice:IsVisible(), "Missing explanation for unverified audience")
                assertEquals("Couldn’t verify the group. Nothing sent.", trade.tradeInputNotice.message)
                enter("")
                selectCommand()
                assertEquals("", box:GetText(), kind .. " restored the unverified draft")
                box:SetText("Verified audience")
                box:OnPreSendText()
                assert(box:HasFocus() and box:GetText() == "Verified audience", kind .. " rejected the same group")
                if kind == "PARTY" then
                    -- Forever may retarget a Party header to Instance without
                    -- another command. A header refresh cannot redirect a draft.
                    party.channel, party.sessionKey = "INSTANCE_CHAT", "party:instance"
                    box:UpdateHeader()
                    assertEquals("INSTANCE_CHAT", box:GetChatType())
                    box:OnPreSendText()
                    assert(not box:HasFocus() and box:GetText() == "", "Automatic group retarget accepted")
                else
                    box:OnEscapePressed()
                end
                enter("")
            end
        end)
        guild.GuildKey, IsInGuild = oldGuildKey, oldInGuild
        IsInGroup, IsInRaid = beforeGroup, beforeRaid
        for _, key in ipairs(fields) do party[key] = savedFields[key] end
        assert(groupOK, why)
        -- The regional suffix may be present in just one source. Keep the
        -- other two at the base name, including a zero numeric instance.
        box:OnEscapePressed()
        instance, regionalSlot = 0, slot
        for _, source in ipairs({"record", "header", "joined", "regional"}) do
            labels[source] = "Trade - English 43"
            enter("")
            box:SetText("Only for shard 43")
            box:OnPreSendText()
            assert(box:HasFocus() and box:GetText() == "Only for shard 43", source .. " stable shard rejected")
            if source == "regional" then regionalSlot = nil else labels[source] = "Trade - English 44" end
            box:OnPreSendText()
            assert(not box:HasFocus() and box:GetText() == "", source .. " changed behind a stable channel number")
            enter("Only for shard 43")
            box:OnEscapePressed()
            labels[source] = nil
        end

        -- An explicit /7 is also tied to the original channel record.
        regionalSlot, labels.club = 7, "LocalClub - English 43"
        enter("")
        assert(box:HandleChatType("", "/7", 0))
        box:SetText("Only for the original club")
        labels.club = "LocalClub - English 44"
        trade:RecheckTradeInput()
        assert(not box:HasFocus() and box:GetText() == "", "Manual shard change ignored")
        enter("")
        assert(box:HandleChatType("", "/7", 0))
        assertEquals("", box:GetText(), "Another shard recovered a manual draft")
        box:OnEscapePressed()
        labels.club = "LocalClub - English 43"
        enter("")
        assert(box:HandleChatType("", "/7", 0))
        assertEquals("Only for the original club", box:GetText(), "Original shard lost its draft")
        box:OnEscapePressed()
        labels.club, regionalSlot = nil, nil
        enter("")
        box:SetText("Written for regular Trade")
        box:SetChannelTarget(7)
        box:UpdateHeader()
        box:OnPreSendText()
        assert(not box:HasFocus() and box:GetText() == "", "A raw target change was mistaken for a manual command")
        enter("Written for regular Trade")
        box:OnEscapePressed()
        enter("")
        joined = false
        trade:RecheckTradeInput()
        assertFalse(box:HasFocus(), "Departed channel kept the active editor")
        ui:HandleChatInputBinding(false)
        assertFalse(GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or ChatFrameUtil.GetActiveWindow(), "Unavailable Trade fell through to another editor")
        assert(trade.tradeInputNotice:IsVisible() and trade.tradeInputNotice:GetText() ~= "")
        assertEquals("Unsent General draft", general:GetText())
        ui:HandleChatInputBinding(true)
        assert(ChatFrameUtil.GetActiveWindow() == general and general:HasFocus(), "Slash missed General")
        assertEquals("Unsent General draft", general:GetText())
        assert(general.setText ~= 1, "Slash queued an overwrite of the General draft")
    end)
    GetChannelList, GetChannelName = list, name
    C_ChatInfo.GetChannelInfoFromIdentifier, C_ChatInfo.IsChannelRegional = info, regional
    C_ChatInfo.IsRegionalServiceAvailable = service
    local active = ChatFrameUtil.GetActiveWindow()
    if active then ChatFrameUtil.DeactivateChat(active) end
    trade:ResetTradeRoom()
    core.db.char.tradeChat = saved
    general:SetText(previous)
    assert(ok, failure)
end)

-- Use the real Blizzard registry. The simulator may not implement the three
-- client privacy verdicts, so supply explicit decisions for synthetic lines.
test("Trade redirects only accepted General deliveries and preserves other tabs", function()
    local censored, byName, byGuid = C_ChatInfo.IsChatLineCensored, C_FriendList.IsIgnored, C_FriendList.IsIgnoredByGuid
    local channelInfo = C_ChatInfo.GetChannelInfoFromIdentifier
    local settings = core.db.profile.tradeChat
    local previous = settings.moveToTrade
    local function send(line, zone, slot, text, frame, channel)
        channel = channel or "Handel"
        local filtered = ChatFrameUtil.ProcessMessageEventFilters(frame or ChatFrame1, "CHAT_MSG_CHANNEL",
            text or offer, sender, "Common", slot .. ". " .. channel, "", "", zone, slot, channel, 1,
            line, "Player-3-00000104", 0, false)
        return not not filtered
    end
    local ok, failure = pcall(function()
        C_ChatInfo.IsChatLineCensored = function(line) return line == 121 end
        C_FriendList.IsIgnored = function() return false end
        C_FriendList.IsIgnoredByGuid = function() return false end
        trade:ResetTradeRoom()
        assertFalse(send(1, 2, 7), "Closed board suppressed Trade")
        assertTrue(trade:Open())
        assertNil(trade.frame, "Trade took a Blizzard chat slot")
        assertFalse(send(2, 1, 2, "Local General"))
        assertFalse(send(3, 2, 7, "Another tab", ChatFrame2))
        assertFalse(send(4, 2, 7, "WTS |Hunsupported:1|h[Link]|h"))
        assertFalse(send(121, 2, 7, "Censored"))
        for i = 5, 103 do assertTrue(send(i, 2, 7), "Accepted post leaked through General") end
        local board = trade:GetBoard()
        local rows = board:Rows("", "all", nil, GetTime())
        assertEquals(1, #rows)
        assertEquals(1, #rows[1].seller.posts)
        assertEquals(100, rows[1].post.count)
        assertTrue(send(104, 2, 7, "WTS " .. bar .. " 12g each"))
        assertEquals(2, #rows[1].seller.posts)
        assertTrue(send(107, 2, 7, "LFW discord.gg/AbC"))
        assertTrue(send(108, 2, 7, "LFW discord.gg/ABc"))
        assertTrue(send(109, 2, 7, "lfw  discord.gg/AbC"))
        assertEquals(4, #rows[1].seller.posts)
        assertEquals(2, rows[1].seller.posts[2].count)
        local channel = "Trade - English 44"
        local bag = "|cnIQ3|Hitem:14156::::::::60:1::::1:28:114::::Player-9999-0123ABCD:|h[Bottomless Bag]|h|r"
        local sale = "WTS " .. string.rep("Fine travel gear. ", 5) .. bag .. " 540g!"
        assertFalse(send(110, 1, 2, sale, nil, channel), "Slot 2 isn't always Trade")
        assertTrue(send(111, 2, 2, sale, nil, channel))
        assertTrue(send(112, 2, 7, sale, nil, channel))
        local bags = board:Rows("", "all", 14156, GetTime())
        assertEquals(1, #bags)
        assertEquals(2, bags[1].post.count)
        assertEquals(sale, bags[1].post.raw)
        settings.moveToTrade = false
        assertFalse(send(105, 2, 7))
        settings.moveToTrade = true
        core.Components.WindowManager:SetTabMinimized(trade.room, true)
        assertTrue(send(113, 2, 7, sale, nil, channel))
        assertEquals(0, trade.unread or 0, "Exact repost alerted")
        local city, syntheticZone = "Trade (Local) - Ironforge", 9901
        C_ChatInfo.GetChannelInfoFromIdentifier = function(id)
            if id == "5" then
                return {name=city, localID=5, zoneChannelID=syntheticZone, channelType=Enum.PermanentChatChannelType.Zone}
            end
            if id == "7" then
                return {name=channel, localID=7, zoneChannelID=2, channelType=Enum.PermanentChatChannelType.Zone}
            end
            return channelInfo(id)
        end
        assertFalse(send(115, 0, 7, sale, nil, "Different name"))
        local changed = "WTS " .. bag .. " 525g"
        assertTrue(send(116, 0, 7, changed, nil, channel), "Missed verified regional channel")
        assertTrue(send(120, 0, 7, changed, nil, string.upper(channel)), "Regional casing mismatch")
        assertTrue(send(117, 2, 7, changed, nil, channel))
        assertTrue(send(118, 2, 7, "Thanks!", nil, channel))
        assertEquals(1, trade.unread, "A repeat or reply generated another alert")
        assertTrue(send(119, 2, 7, "WTB " .. bar .. " 14g", nil, channel))
        assertEquals(2, trade.unread)
        local services = "Trade (Services) - English 44"
        local recipe = "LFW |cffffd000|Htrade:Player-3-00000104:7411:333|h[Enchanting]|h|r"
        local request = "WTB |cff71d5ff|Hspell:20017:0|h[Enchant Shield]|h|r"
        assertTrue(send(122, 42, 4, "WTB " .. bar, nil, services))
        assertFalse(send(123, 1, 4, offer, nil, services), "A local slot or label diverted another channel")
        assertTrue(send(124, 2, 2, recipe, nil, channel))
        assertTrue(send(125, 2, 2, request, nil, channel))
        assertTrue(send(126, 2, 2, request, nil, channel))
        assertEquals(5, trade.unread, "Trade and Services should move once per distinct offer")
        assertFalse(send(128, 1, 5, "WTB Trade (Local) supplies", nil, "General"))
        assertTrue(send(129, syntheticZone, 5, "WTB linen", nil, "Trade (Local)"))
        assertTrue(send(130, 0, 5, "WTB linen", nil, city))
        assertEquals(6, trade.unread, "Local Trade should count a distinct offer once")
        assertTrue(core.Components.WindowManager:SelectRoomTab(trade.room))
        assertEquals(0, trade.unread, "Reading Trade kept its unread count")
        trade:CloseRoom()
        assertFalse(send(127, 42, 4, offer, nil, services))
        assertFalse(send(114, 2, 2, sale, nil, channel))
        assertFalse(send(106, 2, 7))
    end)
    C_ChatInfo.IsChatLineCensored, C_FriendList.IsIgnored, C_FriendList.IsIgnoredByGuid = censored, byName, byGuid
    C_ChatInfo.GetChannelInfoFromIdentifier = channelInfo
    settings.moveToTrade = previous
    trade:ResetTradeRoom()
    assert(ok, failure)
end)

test("Trade filters native posts by direction and keeps the matching listing per player", function()
    local censored, byName, byGuid = C_ChatInfo.IsChatLineCensored, C_FriendList.IsIgnored, C_FriendList.IsIgnoredByGuid
    local settings = core.db.profile.tradeChat
    local previous = settings.moveToTrade
    local item = "|cff60aaff|Hitem:12360::::::::60:::::|h[Arcanite Bar]|h|r"
    local ore = "|cff4bdc60|Hitem:12363::::::::60:::::|h[Arcane Crystal]|h|r"
    local flask = "|cff4bdc60|Hitem:13512::::::::60:::::|h[Flask of Supreme Power]|h|r"
    -- Newest first. Lira and Taran have earlier posts in the opposite direction.
    local posts = {
        {"Mira Dawn", "WTS " .. item .. " 16g each, 5 left. Ironforge bank."},
        {"Doran Pike", "WTB " .. ore .. " 12g each, need 3"},
        {"Lira Thorn", "[Selling] " .. flask .. " 32g each. Can deliver."},
        {"Taran Ember", "[Buying] " .. flask .. " 30g each"},
        {"Bren Oak", "WTSx10 stacks of Runecloth, 2g per stack"},
        {"Kiva Sun", "WTBx3 " .. item .. " 14g each"},
        {"Arden Mist", "[W.T.S.] " .. ore .. " 15g each"},
        {"Dara Willow", "WTB—" .. ore .. " 13g each, meet in town"},
        {"Taran Ember", "★WTS★ " .. item .. " 17g each", 4},
        {"Lira Thorn", "[WTB:] " .. item .. " 15g each", 3},
        {"Rynn Vale", "Price check " .. item .. " 40g?"},
        {"Aven Lake", "Thanks for the portal!"},
    }
    local ok, failure = pcall(function()
        C_ChatInfo.IsChatLineCensored = function() return false end
        C_FriendList.IsIgnored = function() return false end
        C_FriendList.IsIgnoredByGuid = function() return false end
        settings.moveToTrade = true
        trade:ResetTradeRoom()
        assertTrue(trade:Open())
        trade.room.hub:SetSize(668, 362)
        trade.room:LayoutHub()
        local view = trade.tradeView
        local channel = "Trade - English 44"
        for i = #posts, 1, -1 do
            local post = posts[i]
            local filtered = ChatFrameUtil.ProcessMessageEventFilters(ChatFrame1, "CHAT_MSG_CHANNEL",
                post[2], post[1], "Common", "2. " .. channel, "", "", 2, 2, channel, 1,
                513 - i, "Player-3-00" .. (post[3] or i), 0, false)
            assertTrue(filtered, "Missed delivery " .. i)
        end
        local function check(scope, expected)
            assertTrue(view.filters[scope]:IsVisible())
            view.filters[scope]:Click()
            assertEquals(scope, view.scope)
            assertEquals(#expected, #view.list, scope)
            for i, index in ipairs(expected) do
                local row = view.rows[i]
                assertTrue(row:IsVisible())
                assertEquals(posts[index][1], row.seller.name)
                assertEquals(posts[index][2], row.post.raw)
            end
        end
        check("sell", {1, 3, 5, 7, 9})
        check("buy", {2, 4, 6, 8, 10})
        view.search:SetText("bar arcanite")
        view.search:GetScript("OnTextChanged")(view.search, true)
        check("buy", {6, 10})
        check("sell", {1, 9})
        view.clear:Click()
        check("other", {11, 12})
    end)
    C_ChatInfo.IsChatLineCensored, C_FriendList.IsIgnored, C_FriendList.IsIgnoredByGuid = censored, byName, byGuid
    settings.moveToTrade = previous
    trade:ResetTradeRoom()
    assert(ok, failure)
end)

test("Trade keeps a corrected invite selectable in the expanded seller history", function()
    local copy = core:GetModule("ChatCopy")
    local ok, failure = pcall(function()
        trade:ResetTradeRoom()
        local board = trade:GetBoard()
        local previous, current = "discord.gg/AbC", "discord.gg/ABc"
        for _, address in ipairs({previous, current, previous}) do
            assert(board:Observe(sender, "Player-1-00000001", offer .. " " .. address, GetTime()))
        end
        assertTrue(trade:Open())
        trade.room.hub:SetSize(560, 245)
        trade.room:LayoutHub()
        local view = trade.tradeView
        assertEquals(1, #view.list)
        view.rows[1].count:Click()
        for i, address in ipairs({current, previous}) do
            local row = view.posts[i]
            local link, payload = row.pitch:GetText():match("(|H(sunderweb:.-)|h.-|h)")
            assertEquals("sunderweb:" .. address, payload)
            row:GetScript("OnHyperlinkEnter")(row, payload, link, row.pitch, 0, 3, 40, 14)
            assertTrue(row.linkHighlight:IsVisible())
            assertTrue(row.linkHighlight:GetHeight() > 1 and row.linkHighlight:GetDrawLayer() == "BORDER")
            row:GetScript("OnHyperlinkLeave")(row, payload)
            assertFalse(row.linkHighlight:IsShown())
            row:GetScript("OnHyperlinkClick")(row, payload, link, "LeftButton")
            local box = copy.webBox.editbox
            assertTrue(box:IsVisible() and box:HasFocus())
            assertEquals(address, box:GetText())
            copy.webFrame:Hide()
        end
    end)
    if copy.webFrame then copy.webFrame:Hide(); copy.webBox:SetText("") end
    trade:ResetTradeRoom()
    assert(ok, failure)
end)

async_test("Trade follows new terms and watches exact linked items without flashing on repeats", function(done)
    local previous = core.db.char.tradeWatchedItems
    local ok, failure = pcall(function()
        trade:ResetTradeRoom()
        core.db.char.tradeWatchedItems = nil
        local board = trade:GetBoard()
        assert(board:Observe(sender, "Player-1-00000001", offer, GetTime()))
        assertTrue(trade:Open())
        local view = trade.tradeView
        view.rows[1].watch:Click()
        assertTrue(trade:IsWatchedItem(12360))
        assertFalse(trade:HasTradeMatches())
        local s, p, kind = board:Observe("Luna Hart", "Player-1-00000002", "WTB " .. bar .. " 10g", GetTime())
        trade:ObserveTradeWatch(s, p, kind)
        trade:TradeBoardChanged(s, p, kind)
        assertTrue(trade:HasTradeMatches())
    end)
    C_Timer.After(.15, function()
        done(function()
            local clock = GetTime
            if ok then
                ok, failure = pcall(function()
                    local view = trade.tradeView
                    local row = view.rows[1]
                    assertEquals("Luna Hart", row.seller.name)
                    assertEquals("New", row.meta:GetText())
                    assertTrue(row.arrivalEdge:IsVisible())
                    assertTrue(row.watch.actionSelected)
                    assertTrue(row.compare:IsVisible())
                    local first = row.post.first
                    GetTime = function() return first + 29 end
                    view.filters.watched:Click()
                    assertFalse(trade:HasTradeMatches())
                    assertEquals("New", row.meta:GetText())
                    assertTrue(row.arrivalEdge:IsVisible())
                    assertNil(row:GetScript("OnUpdate"), "Filtering replayed the arrival animation")
                    assertEquals(2, #view.list)
                    local board = trade:GetBoard()
                    local s, p, kind = board:Observe(row.seller.name, row.seller.guid, row.post.raw, GetTime())
                    trade:ObserveTradeWatch(s, p, kind)
                    trade:TradeBoardChanged(s, p, kind)
                    assertEquals("repeat", kind)
                    assertFalse(trade:HasTradeMatches())
                    trade:LayoutTradeBoard()
                    assertTrue(row.arrivalEdge:IsVisible())
                    assertNil(row:GetScript("OnUpdate"), "A repeat restarted the animation")
                    GetTime = function() return first + 30 end
                    trade:LayoutTradeBoard()
                    assertFalse(row.meta:GetText() == "New", "A repeat extended the New label")
                    assertFalse(row.arrivalEdge:IsVisible())
                    row.count:Click()
                    view.posts[1].items[1].watch:Click()
                    assertFalse(trade:IsWatchedItem(12360))
                end)
            end
            GetTime = clock
            core.db.char.tradeWatchedItems = previous
            trade:ResetTradeRoom()
            assert(ok, failure)
        end)
    end)
end)

test("Trade keeps offers above replies and excludes chatter from watches and Compare", function()
    local previous = core.db.char.tradeWatchedItems
    local ok, failure = pcall(function()
        trade:ResetTradeRoom()
        core.db.char.tradeWatchedItems = nil
        local board = trade:GetBoard()
        local function receive(name, guid, text)
            local seller, post, kind = board:Observe(name, guid, text, GetTime())
            assert(seller, text)
            trade:ObserveTradeWatch(seller, post, kind)
            return post
        end
        local guid = "Player-1-00000001"
        receive(sender, guid, offer)
        local swap = receive("Luna Hart", "Player-1-00000002", "WTT " .. bar .. " for cloth")
        local sale = receive(sender, guid, bar .. " 15g")
        assertEquals(true, swap.offer)
        assertEquals(true, sale.offer)
        assertTrue(trade:ToggleWatchedItem(12360))
        assertFalse(trade:HasTradeMatches())
        local reply = receive(sender, guid, "Thanks for the tip!")
        local question = receive("Joren Farstrider", "Player-1-00000003", "where does " .. bar .. " drop?")
        local valuation = receive("Joren Farstrider", "Player-1-00000003", "Price check: is " .. bar .. " worth 15g?")
        assertEquals(false, valuation.offer)
        assertEquals(false, reply.offer)
        assertEquals(false, question.offer)
        assertFalse(trade:HasTradeMatches(), "An item question triggered a watch")

        assertTrue(trade:Open())
        local view = trade.tradeView
        assertEquals("all", view.scope)
        assertEquals(3, #view.list)
        assertEquals(sale, view.rows[1].post)
        assertEquals(swap, view.rows[2].post)
        assertEquals(valuation, view.rows[3].post)
        assertEquals(question, view.rows[3].seller.posts[2])
        view.rows[1].count:Click()
        assertEquals(sale, view.posts[1].post)
        assertEquals(reply, view.posts[2].post)
        local function checkIndent(width, indent)
            trade.room.hub:SetSize(width, 410)
            trade.room:LayoutHub()
            local first, second = view.posts[1], view.posts[2]
            assertTrue(math.abs(first:GetLeft() - view.child:GetLeft() - indent) < .5)
            assertTrue(math.abs(first:GetRight() - view.child:GetRight()) < .5)
            assertTrue(math.abs(second:GetLeft() - first:GetLeft()) < .5)
            assertTrue(math.abs(second:GetTop() - first:GetBottom()) < .5)
            assertTrue(first.whisper:GetRight() <= first:GetRight())
            assertTrue(first.pitch:GetRight() <= first:GetRight())
            assertEquals(sale, first.post)
            assertEquals(reply, second.post)
        end
        local width, height = trade.room.hub:GetSize()
        checkIndent(560, 20)
        checkIndent(352, 12)
        trade.room.hub:SetSize(width, height)
        trade.room:LayoutHub()
        view.rows[1].count:Click()
        assertEquals(sale, view.rows[1].post)
        assertEquals(2, view.counts[12360])
        assertTrue(view.rows[1].compare:IsVisible())
        view.rows[1].compare:Click()
        assertEquals(12360, view.itemID)
        assertEquals(2, #view.list)
        assertEquals(sale, view.rows[1].post)
        assertEquals(swap, view.rows[2].post)
        view.back:Click()
        assertEquals(3, #view.list)
        assertEquals(sale, view.rows[1].post)
    end)
    core.db.char.tradeWatchedItems = previous
    trade:ResetTradeRoom()
    assert(ok, failure)
end)

async_test("Trade comparison survives deferred search callbacks and returns to the same results", function(done)
    local ok, failure = pcall(function()
        trade:ResetTradeRoom()
        local board = trade:GetBoard()
        assert(board:Observe("Joren Farstrider", "Player-1-00000002", "WTS " .. bar .. " 20g", GetTime()))
        assert(board:Observe("Another Sender", "Player-1-00000003", "WTS [Arcanite Bar] 25g", GetTime()))
        assert(board:Observe(sender, "Player-1-00000001", offer, GetTime()))
        assertTrue(trade:Open())
        trade.room.hub:SetSize(560, 245)
        trade.room:LayoutHub()
        local view = trade.tradeView
        assertTrue(view:IsVisible() and view.scroll:GetHeight() >= 4 * view.rowHeight)
        assertEquals(3, #view.list)
        assertTrue(view.rows[1].compare:IsVisible())
        view.rows[1].count:Click()
        assertEquals(sender, view.detail.name)
        assertTrue(view.search:IsVisible() and view.rows[1]:IsVisible() and view.posts[1].whisper:IsVisible())
        view.posts[1].items[1]:Click()
    end)
    C_Timer.After(0, function()
        done(function()
            local input = ChatFrame1EditBox
            local previous = input:GetText()
            if ok then
                ok, failure = pcall(function()
                    local view = trade.tradeView
                    assertEquals(12360, view.itemID)
                    assertEquals(2, #view.list, "Lookalike text entered the item comparison")
                    assertTrue(view.back:IsVisible() and not view.rows[1].compare:IsVisible())
                    view.rows[1].count:Click()
                    local selected = view.match
                    trade.room.hubContent:Hide()
                    assertFalse(view.ticker or view.match or view.posts[1].post)
                    assertEquals(0, #view.list)
                    trade.room.hubContent:Show()
                    assertEquals(selected, view.match)
                    view.back:Click()
                    assertEquals(3, #view.list)
                    assertEquals("", view.search:GetText())
                    view.filters.sell:Click()
                    local field = view.search
                    local icon, hint = field.icon, field.hint
                    assertTrue(icon and icon:IsVisible() and hint:IsVisible(), "Missing Trade search icon or prompt")
                    local textLeft = field:GetLeft() + field:GetTextInsets()
                    assertTrue(icon:GetLeft() >= field:GetLeft() and icon:GetRight() < textLeft)
                    assertTrue(math.abs(hint:GetLeft() - textLeft - 4) < 1, "Search hint touches the caret")
                    assertTrue(math.abs(select(2, icon:GetCenter()) - select(2, hint:GetCenter())) < 1)
                    input:SetText("Unsent delivery question")
                    trade:FocusTradeSearch()
                    assertTrue(field:HasFocus())
                    local function edit(text)
                        field:SetText(text)
                        field:GetScript("OnTextChanged")(field, true)
                    end
                    edit("20g")
                    trade.room.hub:SetSize(336, 245)
                    trade.room:LayoutHub()
                    assertTrue(field:HasFocus() and icon:IsVisible() and not hint:IsShown())
                    assertEquals("20g", field:GetText())
                    assertEquals(1, #view.list)
                    assertEquals("Joren Farstrider", view.rows[1].seller.name)
                    assertEquals("Unsent delivery question", input:GetText())
                    trade.room.hub:SetSize(560, 245)
                    trade.room:LayoutHub()
                    edit(bar)
                    assertEquals(12360, view.itemID)
                    assertEquals(2, #view.list)
                    assertEquals("[Arcanite Bar]", field:GetText())
                    view.rows[1].count:Click()
                    view.posts[1].items[1]:Click()
                    assertTrue(view.back:IsVisible())
                    view.back:Click()
                    assertEquals("sell", view.scope)
                    assertEquals(12360, view.itemID)
                    view.clear:Click()
                    assertTrue(icon:IsVisible() and hint:IsVisible() and not view.itemID)
                    assertEquals("", field:GetText())
                    assertEquals(3, #view.list)
                    assertEquals("Unsent delivery question", input:GetText())
                    field:ClearFocus()
                    view.rows[1].count:Click()
                    view.hide:Click()
                    assertEquals(2, #view.list)
                    assertTrue(view.filters.hidden:IsVisible())
                    view.filters.hidden:Click()
                    assertEquals(1, #view.list)
                    view.rows[1].count:Click()
                    view.hide:Click()
                    assertEquals(0, trade:GetBoard():HiddenCount())
                end)
            end
            trade:ResetTradeRoom()
            input:SetText(previous)
            assert(ok, failure)
        end)
    end)
end)
