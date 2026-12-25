local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local address = "discord.gg/Party"
local announcement = "Sign up at " .. address .. "\nMeet at the bridge.\nBring your key."

local function withGuild(check, restore)
    local g, copy = core:GetModule("GuildChat"), core:GetModule("ChatCopy")
    local trade = core:GetModule("TradeChat")
    local realm, regional, joined, board = GetRealmName, RegionalUniqueNamesEnabled, IsInGuild, trade.tradeBoard
    local size = core:GetModule("Config").options.args.chat.args.appearance.args.typography.args.messageFontSize
    local oldSize, oldUnread, oldGuild = size.get(), g.unread, g.currentGuild
    local saved = core.db.char.guildChat
    local previous = saved and CopyTable(saved)
    local previousGuild, awaiting = g.lastKnownGuild, g.awaitingGuildRoster
    local history, snapshot = core.db.char.guildRoomHistory, core.db.char.guildVisit
    local visit, reminders, signal = g.guildVisit, g.guildReminders, g.guildChangeSignal
    local grouping, pane, stars = g.infoGrouping, g.infoOverviewPane, core.db.char.whisperFavorites
    local level, cap, zone = UnitLevel, GetMaxPlayerLevel, GetRealZoneText
    local guild, motd, count, member = GetGuildInfo, GetGuildRosterMOTD, GetNumGuildMembers, GetGuildRosterInfo
    local groups, channels, fetch = GetChatWindowMessages, GetChatWindowChannels, C_GuildInfo and C_GuildInfo.GuildRoster
    local slot = FCF_GetNextOpenChatWindowIndex()
    local wm = core.Components.WindowManager
    local previousChoice, previousTab = wm.lastTabChoice, core.db.profile.selectedTab
    local names = {"Tala Whiteriver", "Mira Emberforge"}
    local notice = announcement
    assertNil(g.frame, "Expected an unused Guild room")
    local ok, failure = pcall(function()
        -- Forever v0.1.41 may offer Combat Log and return a table instead of varargs.
        if slot == 2 then SetChatWindowShown(2, true) end
        local function nativeList(read)
            if not read then return end
            return function(id)
                local result = {read(id)}
                if #result == 1 and type(result[1]) == "table" then return unpack(result[1]) end
                return unpack(result)
            end
        end
        GetChatWindowMessages, GetChatWindowChannels = nativeList(groups), nativeList(channels)
        GetGuildInfo = function() return "Embers of Autumn", "Member", 2 end
        if restore == "regional" then
            GetGuildInfo = function() return "Ember Company", "Member", 2 end
            GetRealmName = function() return "" end
            RegionalUniqueNamesEnabled = function() return true end
            IsInGuild = function() return true end
        end
        GetGuildRosterMOTD = function() return notice end
        GetNumGuildMembers = function() return #names end
        GetGuildRosterInfo = function(i)
            return names[i], "Member", 2, 60, "Mage", "Ironforge", "", nil, i == 1, 0, "MAGE"
        end
        if C_GuildInfo then C_GuildInfo.GuildRoster = function() end end
        core.db.char.guildRoomHistory, core.db.char.guildVisit = nil, nil
        g.guildVisit, g.guildReminders = nil, nil
        size.set(nil, 16)
        if restore then
            -- Seed the native cache, without priming Guild via its Open action.
            local frame = assert(FCF_OpenNewWindow("Guild Chat", true))
            assertTrue(frame:GetID() >= 3)
            frame:RemoveAllMessageGroups()
            frame:RemoveAllChannels()
            frame:AddMessageGroup("GUILD")
            if not frame.isDocked then FCF_DockFrame(frame) end
            FCF_SelectDockFrame(frame)
            wm.lastTabChoice = nil
            if g.closedSlots then g.closedSlots[frame] = nil end
            core.db.char.guildChat = {frameID=frame:GetID(), open=false}
            g:RestoreWindow()
            assert(g.frame == frame and not frame.isDocked, "Guild left its native tab in the dock")
        else
            g:Open(true)
        end
        assertNotNil(g.frame, "Guild did not open")
        -- The simulator can start in another guild. Publish our own roster
        -- only once the corresponding client event has identified it.
        g.events:GetScript("OnEvent")(g.events, "GUILD_ROSTER_UPDATE")
        g:RefreshRoster()
        g.room:LayoutHub()
        check(g, copy, function(text)
            notice = text
            g.room:LayoutHub()
        end, names)
    end)
    GetGuildInfo, GetGuildRosterMOTD, GetNumGuildMembers, GetGuildRosterInfo = guild, motd, count, member
    GetRealmName, RegionalUniqueNamesEnabled, IsInGuild, trade.tradeBoard = realm, regional, joined, board
    GetChatWindowMessages, GetChatWindowChannels = groups, channels
    if C_GuildInfo then C_GuildInfo.GuildRoster = fetch end
    if copy.webFrame then copy.webFrame:Hide(); copy.webBox:SetText("") end
    if g.infoMode then g:CloseGuildInfo() end
    if g.frame then FCF_Close(g.frame) end
    if saved then
        wipe(saved)
        for key, value in pairs(previous) do saved[key] = value end
    else
        core.db.char.guildChat = nil
    end
    core.db.char.guildRoomHistory, core.db.char.guildVisit = history, snapshot
    g.guildVisit, g.guildReminders, g.guildChangeSignal = visit, reminders, signal
    g.infoGrouping, g.infoOverviewPane, core.db.char.whisperFavorites = grouping, pane, stars
    UnitLevel, GetMaxPlayerLevel, GetRealZoneText = level, cap, zone
    if slot == 2 then SetChatWindowShown(2, false) end
    wm.lastTabChoice, core.db.profile.selectedTab = previousChoice, previousTab
    g.unread, g.currentGuild = oldUnread, oldGuild
    g.lastKnownGuild, g.awaitingGuildRoster = previousGuild, awaiting
    size.set(nil, oldSize)
    assert(ok, failure)
end

local function checkTabs(g, active)
    local x = g.room.hub:GetLeft()
    for _, key in ipairs({"chat", "overview", "members", "activity"}) do
        local tab = g.guildTabs[key]
        assertTrue(tab:IsVisible(), key .. " should stay accessible")
        assertEquals(active == key, tab.selected)
        assertTrue(math.abs(tab:GetLeft() - x) < 1, "Gap between Guild tabs")
        x = tab:GetRight()
    end
    assertTrue(math.abs(x - g.room.hub:GetRight()) < 1, "Tabs should fill the room")
end

test("Reload reclaims selected native Guild with members and Pop out before any room click", function()
    withGuild(function(g)
        local wm, ui = core.Components.WindowManager, core:GetModule("UIManager")
        local room, frame = g.room, g.frame
        assert(room.inMain and wm.activeRoomTab == room)
        checkTabs(g, "chat")
        assertTrue(g.panel:IsVisible() and g.rows[1]:IsVisible(), "Missing roster after reload")
        local mark = room.minimizedTab.roomMark
        assertTrue(mark:IsVisible() and mark.roomGlyph == "guild", "Wrong Guild mark")
        local pop = ui.mainControls.hubActionButtons.PopOut
        assertTrue(pop:IsVisible() and pop:IsEnabled(), "Pop out was unavailable")
        pop:Click()
        assertTrue(room.hub:IsVisible() and not room.tabMinimized and g.frame == frame)
        checkTabs(g, "chat")
    end, "selected")
end)

test("An empty Forever realm restores the selected Guild, Activity and guild sellers", function()
    withGuild(function(g, _, _, names)
        assertEquals("Ember Company@", g.currentGuild)
        assertTrue(g.room.inMain and g.panel:IsVisible() and g.rows[1]:IsVisible())
        checkTabs(g, "chat")
        local trade = core:GetModule("TradeChat")
        trade.tradeBoard = core.Components.NewTradeBoard()
        local seller = trade.tradeBoard:Observe(names[1], nil, "WTS ore", GetTime())
        trade.tradeBoard:Observe("Someone Else", nil, "WTS ore", GetTime())
        assertTrue(trade:IsGuildSeller(seller))
        assertEquals(1, trade:GuildOfferCount())
        g.guildTabs.activity:Click()
        assertEquals(g.currentGuild, core.db.char.guildVisit.guild)
        g.guildTabs.chat:Click()
        local pop = core:GetModule("UIManager").mainControls.hubActionButtons.PopOut
        assertTrue(pop:IsVisible() and pop:IsEnabled())
        pop:Click()
        assertTrue(g.room.hub:IsVisible() and not g.room.tabMinimized)
    end, "regional")
end)

-- Find by content, not pool index. Scroll when the required row was virtualized.
local function dashboardRow(g, kind, key)
    local drawer = g.infoDrawer
    for _, spec in ipairs(g.infoDashboardSpecs) do
        if spec.kind == kind and (not key or spec.entry and spec.entry.key == key) then
            local scroll = drawer.scroll
            local top = scroll:GetVerticalScroll()
            if spec.top < top or spec.top + spec.height > top + scroll:GetHeight() then
                scroll:SetVerticalScroll(math.max(0, math.min(spec.top, drawer.child:GetHeight() - scroll:GetHeight())))
                g:RenderGuildDashboardRows()
            end
            for _, row in ipairs(drawer.dashboardRows) do
                if row:IsVisible() and row.spec == spec then return row end
            end
        end
    end
    error("Missing rendered Guild row " .. kind .. " " .. (key or ""))
end

test("Guild caps the announcement at Chat size and More opens the full copyable link", function()
    withGuild(function(g, copy, setNotice)
        setNotice("")
        assertFalse(g.motdLabel:IsVisible() or g.guildMore:IsVisible())
        setNotice("Meet at the bridge.")
        assertTrue(g.motdLabel:IsVisible() and not g.guildMore:IsVisible())
        local _, size = g.motdLabel:GetFont()
        assertEquals(16, size)
        local one = g.motdLabel:GetHeight()
        setNotice("Meet at the bridge.\nBring your key.")
        assertFalse(g.guildMore:IsVisible(), "Two complete lines do not need More")
        setNotice(announcement)
        local two = g.motdLabel:GetHeight()
        assertTrue(two > one and two <= 2 * one + 4, "Expected two lines of announcement")
        assertTrue(g.guildMore:IsVisible())
        assertTrue(g.motdLabel:GetBottom() - g.captionRule:GetTop() >= 3, "MOTD touches the bronze rule")
        local _, members = g.countLabel:GetFont()
        assertEquals(core.Components.WindowManager:MemberListSize(), members)
        g.guildMore:Click()
        checkTabs(g, "overview")
        assertTrue(g.infoExpandedMOTD)
        local row = dashboardRow(g, "text")
        assertEquals("motd", row.spec.section)
        assertTrue(row.guildWebLabel:IsVisible())
        local _, overviewSize = row.guildWebLabel:GetFont()
        assertEquals(16, overviewSize)
        local markup = row.guildWebLabel:GetText()
        assertTrue(markup:find("Bring your key.", 1, true) ~= nil)
        local link, payload = markup:match("(|H(sunderweb:.-)|h.-|h)")
        assertEquals("sunderweb:" .. address, payload)
        row:GetScript("OnHyperlinkEnter")(row, payload, link, row.guildWebLabel, 0, 2, 60, 16)
        assertTrue(row.linkLine:IsVisible())
        row:GetScript("OnHyperlinkLeave")(row)
        assertFalse(row.linkLine:IsShown())
        row:GetScript("OnHyperlinkClick")(row, payload, link, "LeftButton")
        local box = copy.webBox.editbox
        assertTrue(box:IsVisible() and box:HasFocus())
        assertEquals(address, box:GetText())
    end)
end)

test("Guild tabs replace the chat body and Chat acknowledges unseen messages without resizing", function()
    withGuild(function(g)
        local hub = g.room.hub
        local width, height, sidebar = hub:GetWidth(), hub:GetHeight(), g.panel:GetWidth()
        assertTrue(g.panel:IsVisible() and g.captionRule:IsVisible())
        assertNil(g.guildBook)
        checkTabs(g, "chat")
        local tabs = g.guildTabs
        tabs.overview:Click()
        local drawer = g.infoDrawer
        local function checkBody()
            assertTrue(drawer:IsVisible() and not g.panel:IsVisible() and not g.column:IsVisible())
            assertEquals(width, hub:GetWidth())
            assertEquals(height, hub:GetHeight())
            assertTrue(math.abs(drawer:GetWidth() - width) < 1)
            local inset = drawer.viewport:GetLeft() - hub:GetLeft()
            assertTrue(math.abs(inset - core.Components.WindowManager:BodyPadding()) < 1, "Expected one body inset")
        end
        checkBody()
        checkTabs(g, "overview")
        tabs.members:Click()
        checkBody()
        checkTabs(g, "members")
        drawer.scopes[3]:Click()
        assertEquals("offline", g.infoScope)
        assertEquals(1, g.infoResultCount)
        drawer.scopes[1]:Click()
        assertEquals(2, g.infoResultCount)
        g:OnGuildMessage("Tala Whiteriver", "Player-other")
        assertEquals(1, g.unread)
        tabs.activity:Click()
        checkBody()
        checkTabs(g, "activity")
        assertTrue(tabs.chat.counter:IsVisible() and tabs.chat.counter:GetText():find("1", 1, true) ~= nil)
        assertEquals(1, g.unread)
        tabs.chat:Click()
        checkTabs(g, "chat")
        assertFalse(tabs.chat.counter:IsVisible())
        assertTrue(g.column:IsVisible() and g.panel:IsVisible() and not drawer:IsVisible())
        assertEquals(sidebar, g.panel:GetWidth())
        assertEquals(width, hub:GetWidth())
        assertEquals(height, hub:GetHeight())
        assertEquals(0, g.unread)
    end)
end)

test("Guild class and location charts link to Members with composable zone and level filters", function()
    withGuild(function(g, _, setNotice, names)
        setNotice("")
        names[3], names[4] = "Kira Stonebrook", "Hale Moonwatch"
        local levels = {60, 56, 53, 53}
        local playerLevel = 53
        local unitLevel = UnitLevel
        UnitLevel = function(unit)
            if unit == "player" then return playerLevel end
            return unitLevel(unit)
        end
        GetMaxPlayerLevel = function() return 60 end
        GetRealZoneText = function() return "Ironforge" end
        GetGuildRosterInfo = function(i)
            return names[i], "Member", 2, levels[i], i == 3 and "Rogue" or "Mage",
                i == 4 and "Stormwind" or "Ironforge", "", nil, i ~= 2, 0, i == 3 and "ROGUE" or "MAGE"
        end
        g:RefreshRoster()
        local tabs = g.guildTabs
        tabs.overview:Click()
        local drawer = g.infoDrawer
        assertTrue(drawer.summary and drawer.summary:IsVisible(), "Missing Guild totals above the charts")
        local totals = drawer.summary.stats
        assertEquals("3", totals[1].value:GetText())
        assertEquals("1", totals[2].value:GetText())
        assertEquals("4", totals[3].value:GetText())
        local mage = dashboardRow(g, "group", "MAGE")
        assertEquals("2 / 3", mage.labels[2]:GetText())
        assertTrue(math.abs(mage.bar:GetWidth() - mage.track:GetWidth() * 2 / 3) < 1)
        dashboardRow(g, "zone", "Ironforge"):Click()
        checkTabs(g, "overview")
        mage = dashboardRow(g, "group", "MAGE")
        assertEquals("1", mage.labels[2]:GetText())
        assertTrue(math.abs(mage.bar:GetWidth() - mage.track:GetWidth()) < 1)
        mage:Click()
        checkTabs(g, "members")
        assertEquals("MAGE", g.infoGroup)
        assertEquals("Ironforge", g.infoZone)
        assertEquals(1, g.infoResultCount)
        assertEquals(names[1], dashboardRow(g, "member").spec.person.name)
        tabs.overview:Click()
        dashboardRow(g, "group", "MAGE"):Click()
        local city = dashboardRow(g, "zone", "Ironforge")
        assertEquals(1, city.spec.entry.count)
        city:Click()
        checkTabs(g, "members")
        assertEquals(1, g.infoResultCount)
        drawer.clearFilter:Click()
        assertEquals(4, g.infoResultCount)
        drawer.levelFilter:Click()
        assertEquals(3, g.infoResultCount, "Include the member exactly three levels above")
        drawer.myZone:Click()
        assertEquals(1, g.infoResultCount)
        assertEquals(names[3], dashboardRow(g, "member").spec.person.name)
        playerLevel = 60
        g.room:LayoutHub()
        assertEquals("Max level", drawer.levelFilter:GetText())
        assertEquals(1, g.infoResultCount)
        assertEquals(names[1], dashboardRow(g, "member").spec.person.name)
    end)
end)

test("Guild keeps a location when switching from level bands to ranks and drills into the matching members", function()
    withGuild(function(g, _, setNotice, names)
        setNotice("")
        names[3], names[4] = "Kira Stonebrook", "Hale Moonwatch"
        local levels = {60, 50, 59, 59}
        local unitLevel = UnitLevel
        UnitLevel = function(unit)
            if unit == "player" then return 60 end
            return unitLevel(unit)
        end
        GetMaxPlayerLevel = function() return 60 end
        GetGuildRosterInfo = function(i)
            return names[i], i == 1 and "Founder" or "Member", i == 1 and 0 or 2,
                levels[i], "Mage", "Ironforge", "", nil, i ~= 2, 0, "MAGE"
        end
        g:RefreshRoster()
        g.guildTabs.overview:Click()
        local p = g.infoDrawer
        assertTrue(p.overviewGroups and p.overviewGroups.level:IsVisible(), "Missing level chart control")
        p.overviewGroups.level:Click()
        assertEquals("1 / 1", dashboardRow(g, "group", "60").labels[2]:GetText())
        assertEquals("2 / 3", dashboardRow(g, "group", "50–59").labels[2]:GetText())
        dashboardRow(g, "zone", "Ironforge"):Click()
        p.overviewGroups.rank:Click()
        assertEquals("Ironforge", g.infoZone)
        local founder = dashboardRow(g, "group", 0)
        assertEquals("Founder", founder.labels[1]:GetText())
        assertEquals("1", founder.labels[2]:GetText())
        assertTrue(math.abs(founder.bar:GetWidth() * 2 - founder.track:GetWidth()) < 1,
            "The largest rank here has two people, even though it is second")
        founder:Click()
        checkTabs(g, "members")
        assertEquals(1, g.infoResultCount)
        assertEquals(names[1], dashboardRow(g, "member").spec.person.name)
    end)
end)

test("Guild Favorites keeps the chart in place, returns from cards and follows presence", function()
    withGuild(function(g, _, setNotice, names)
        setNotice("")
        core.db.char.whisperFavorites = {[names[1]:lower()] = names[1], [names[2]:lower()] = names[2]}
        local online = 1
        GetGuildRosterInfo = function(i)
            return names[i], "Member", 2, 60, "Mage", "Ironforge", "", nil, i <= online, 0, "MAGE"
        end
        g:RefreshRoster()
        g.room.hub:SetSize(760, 462)
        g.room:LayoutHub()
        g.guildTabs.overview:Click()
        local p = g.infoDrawer
        assertTrue(p.overviewPanes and p.overviewPanes.favorites:IsVisible(), "Missing online favorites control")
        local city = dashboardRow(g, "zone", "Ironforge")
        local mage = dashboardRow(g, "group", "MAGE")
        local left, top = mage:GetLeft(), mage:GetTop()
        assertTrue(city:GetLeft() >= mage:GetRight(), "Locations must share the right column with Favorites")
        p.overviewPanes.favorites:Click()
        local first = p.overviewList.rows[1]
        assertTrue(first:IsVisible() and first.whisper:IsVisible())
        assertEquals(names[1], first.person.name)
        assertFalse(p.overviewList.rows[2] and p.overviewList.rows[2]:IsVisible(), "Offline favorite leaked into Overview")
        mage = dashboardRow(g, "group", "MAGE")
        assertTrue(first:GetLeft() >= mage:GetRight() and math.abs(left - mage:GetLeft()) < 1
            and math.abs(top - mage:GetTop()) < 1, "Switching Favorites moved the class chart")
        first:Click()
        assertEquals(names[1], g:CardMember().name)
        p.back:Click()
        checkTabs(g, "overview")
        assertEquals("favorites", g.infoOverviewPane)
        online = 2
        g:RefreshRoster()
        assertEquals("2", p.summary.stats[1].value:GetText())
        assertTrue(p.overviewList.rows[2]:IsVisible(), "Favorite stayed hidden after coming online")
        p.overviewPanes.locations:Click()
        assertFalse(p.overviewList:IsVisible())
        assertEquals(2, dashboardRow(g, "zone", "Ironforge").spec.entry.count)
        assertNil(core.db.char.guildVisit, "Looking up favorites must not mark Activity as visited")
    end)
end)

test("Guild returns to latest and First new finds the first covered message", function()
    withGuild(function(g)
        local view = core:GetModule("UIManager"):GetSlidingMessageFrame(g.frame)
        local function render()
            for i = 1, 12 do
                if not view.state.layoutRefreshPending and #view.state.incomingMessages == 0 then return end
                view:OnFrame()
            end
            error("Covered Guild messages did not render")
        end
        render()
        g.guildTabs.overview:Click()
        for i = 1, 30 do
            g.frame:AddMessage("Guild message " .. i, .3, 1, .4, ChatTypeInfo.GUILD.id)
            g:OnGuildMessage("Tala Whiteriver", "Player-other")
        end
        assertEquals(30, g.unread)
        assertFalse(g.firstNewButton:IsVisible())
        g.guildTabs.chat:Click()
        render()
        assertTrue(view.state.scrollAtBottom and g.firstNewButton:IsVisible())
        assertEquals(0, g.unread)
        local first = view:FirstNewReceipt()
        assertNotNil(first)
        assertEquals("Guild message 1", first[2])
        g.firstNewButton:GetScript("OnMouseDown")(g.firstNewButton, "LeftButton")
        g.firstNewButton:Click("LeftButton")
        render()
        assertFalse(view.state.scrollAtBottom or g.firstNewButton:IsVisible())
        assertTrue(view.state.markedRow and view.state.markedRow.whisperSourceToken == first)
    end)
end)

test("Guild Activity alone consumes roster changes and preserves them through alert cancellation", function()
    withGuild(function(g, _, setNotice, names)
        setNotice("")
        assertNil(core.db.char.guildVisit)
        local tabs = g.guildTabs
        tabs.overview:Click()
        assertNil(core.db.char.guildVisit)
        tabs.activity:Click()
        local drawer = g.infoDrawer
        assertEquals(2, core.db.char.guildVisit.count)
        assertEquals(0, #g.infoVisitRows)
        tabs.chat:Click()

        names[3] = "Kira Stonebrook"
        g:RefreshRoster()
        assertEquals(2, core.db.char.guildVisit.count)
        assertTrue(tabs.activity.dot:IsVisible())
        tabs.overview:Click()
        assertTrue(tabs.activity.dot:IsVisible())
        assertEquals(2, core.db.char.guildVisit.count)
        tabs.activity:Click()
        assertFalse(tabs.activity.dot:IsVisible())
        assertEquals(3, core.db.char.guildVisit.count)
        assertEquals(1, #g.infoVisitRows)
        local member
        for _, row in ipairs(drawer.dashboardRows) do
            if row:IsVisible() and row.spec.section == "visits" and row.spec.kind == "member" then
                member = row
                break
            end
        end
        assertNotNil(member, "Missing new member in Activity")
        assertEquals("New member", member.labels[2]:GetText())
        member:Click()
        local person = g:CardMember()
        assertEquals(names[3], person.name)
        assertTrue(drawer.remind:IsVisible() and not drawer.whisper:IsVisible())
        assertEquals("Notify when online", drawer.remind:GetText())
        drawer.remind:Click()
        assertNotNil(g:HasGuildReminder(person))
        assertEquals("Cancel alert", drawer.remind:GetText())
        drawer.remind:Click()
        assertNil(g:HasGuildReminder(person))
        assertEquals("Notify when online", drawer.remind:GetText())

        drawer.back:Click()
        checkTabs(g, "activity")
        assertEquals(1, #g.infoVisitRows)
        tabs.chat:Click()
        tabs.activity:Click()
        assertEquals(0, #g.infoVisitRows)
    end)
end)

test("Guild minimizes to a live tab and stays open under General during membership", function()
    withGuild(function(g)
        local wm, ui = core.Components.WindowManager, core:GetModule("UIManager")
        local room, frame = g.room, g.frame
        local actions = room.hubActionButtons
        assert(not actions.Close or not actions.Close:IsVisible(), "Guild still offers Close")
        assert(actions.Minimize:IsVisible() and actions.Minimize:IsEnabled())
        actions.Minimize:Click()
        local tab = assert(room.minimizedTab)
        assert(tab:IsVisible() and tab.roomMark:IsVisible() and not room.hub:IsShown())
        assertEquals("guild", tab.roomMark.roomGlyph)
        g:OnGuildMessage("Tala Whiteriver", "Player-other")
        assertEquals(1, g.unread)
        tab:Click()
        assert(wm.activeRoomTab == room and room.hub:IsVisible() and g.frame == frame)
        assertEquals(0, g.unread)
        local menu, labels = {}, {}
        function menu:CreateButton(label) labels[label] = true end
        wm:AddMountedRoomActions(menu, room)
        assert(next(labels), "Missing mounted Guild actions")
        assertNil(labels["Close room"], "General still offers to close Guild")
        ChatFrame1Tab:Click("LeftButton")
        assert(tab:IsVisible() and room.tabMinimized and not room.hub:IsShown())
        tab:Click()
        ui.mainControls.hubActionButtons.PopOut:Click()
        assert(room.hub:IsVisible() and not room.tabMinimized and g.frame == frame)
    end)
end)
