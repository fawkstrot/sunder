local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local trade = core:GetModule("TradeChat")
local bar = "|cff0070dd|Hitem:12360::::::::60:::::|h[Arcanite Bar]|h|r"
local offer = "WTS " .. bar .. " 16g each"
local sender = "Mira Emberforge"

-- Use the real Blizzard registry. The simulator may not implement the three
-- client privacy verdicts, so supply explicit decisions for synthetic lines.
test("Trade redirects only accepted General deliveries and preserves other tabs", function()
    local censored, byName, byGuid = C_ChatInfo.IsChatLineCensored, C_FriendList.IsIgnored, C_FriendList.IsIgnoredByGuid
    local settings = core.db.profile.tradeChat
    local previous = settings.moveToTrade
    local function send(line, zone, slot, text, frame)
        local filtered = ChatFrameUtil.ProcessMessageEventFilters(frame or ChatFrame1, "CHAT_MSG_CHANNEL",
            text or offer, sender, "Common", slot .. ". Handel", "", "", zone, slot, "Handel", 1,
            line, "Player-1-00000001", 0, false)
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
        settings.moveToTrade = false
        assertFalse(send(105, 2, 7))
        settings.moveToTrade = true
        trade:CloseRoom()
        assertFalse(send(106, 2, 7))
    end)
    C_ChatInfo.IsChatLineCensored, C_FriendList.IsIgnored, C_FriendList.IsIgnoredByGuid = censored, byName, byGuid
    settings.moveToTrade = previous
    trade:ResetTradeRoom()
    assert(ok, failure)
end)

test("Trade keeps a corrected invite selectable on the same seller's card", function()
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
        view.rows[1]:Click()
        for i, address in ipairs({current, previous}) do
            local row = view.posts[i]
            local link, payload = row.pitch:GetText():match("(|H(sunderweb:.-)|h.-|h)")
            assertEquals("sunderweb:" .. address, payload)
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
        view.rows[1]:Click()
        assertEquals(sender, view.detail.name)
        view.posts[1].items[1]:Click()
    end)
    C_Timer.After(0, function()
        done(function()
            if ok then
                ok, failure = pcall(function()
                    local view = trade.tradeView
                    assertEquals(12360, view.itemID)
                    assertEquals(2, #view.list, "Lookalike text entered the item comparison")
                    assertTrue(view.back:IsVisible() and not view.rows[1].compare:IsVisible())
                    view.rows[1]:Click()
                    local selected = view.match
                    trade.room.hubContent:Hide()
                    assertFalse(view.ticker or view.match or view.posts[1].post)
                    assertEquals(0, #view.list)
                    trade.room.hubContent:Show()
                    assertEquals(selected, view.match)
                    view.back:Click()
                    view.back:Click()
                    assertEquals(3, #view.list)
                    assertEquals("", view.search:GetText())
                    view.filters.sell:Click()
                    view.search:SetText(bar)
                    view.search:GetScript("OnTextChanged")(view.search, true)
                    view.rows[1]:Click()
                    view.posts[1].items[1]:Click()
                    assertTrue(view.back:IsVisible())
                    view.back:Click()
                    assertEquals("sell", view.scope)
                    assertEquals(12360, view.itemID)
                    view.clear:Click()
                    view.rows[1]:Click()
                    view.hide:Click()
                    assertEquals(2, #view.list)
                    assertTrue(view.filters.hidden:IsVisible())
                    view.filters.hidden:Click()
                    assertEquals(1, #view.list)
                    view.rows[1]:Click()
                    view.hide:Click()
                    assertEquals(0, trade:GetBoard():HiddenCount())
                end)
            end
            trade:ResetTradeRoom()
            assert(ok, failure)
        end)
    end)
end)
