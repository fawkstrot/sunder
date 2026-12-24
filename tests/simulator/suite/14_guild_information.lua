local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local address = "discord.gg/Party"
local announcement = "Sign up at " .. address .. "\nMeet at the bridge.\nBring your key."

local function withGuild(check)
    local g, copy = core:GetModule("GuildChat"), core:GetModule("ChatCopy")
    local size = core:GetModule("Config").options.args.chat.args.appearance.args.typography.args.messageFontSize
    local oldSize, oldUnread, oldGuild = size.get(), g.unread, g.currentGuild
    local saved = core.db.char.guildChat
    local previous = saved and CopyTable(saved)
    local history, snapshot = core.db.char.guildRoomHistory, core.db.char.guildVisit
    local visit, reminders = g.guildVisit, g.guildReminders
    local guild, motd, count, member = GetGuildInfo, GetGuildRosterMOTD, GetNumGuildMembers, GetGuildRosterInfo
    local groups, fetch = GetChatWindowMessages, C_GuildInfo and C_GuildInfo.GuildRoster
    local slot = FCF_GetNextOpenChatWindowIndex()
    local names = {"Tala Whiteriver", "Mira Emberforge"}
    local notice = announcement
    assertNil(g.frame, "Expected an unused Guild room")
    local ok, failure = pcall(function()
        -- Forever v0.1.41 may offer Combat Log and return a table instead of varargs.
        if slot == 2 then SetChatWindowShown(2, true) end
        GetChatWindowMessages = function(id)
            local result = {groups(id)}
            if #result == 1 and type(result[1]) == "table" then return unpack(result[1]) end
            return unpack(result)
        end
        GetGuildInfo = function() return "Embers of Autumn", "Member", 2 end
        GetGuildRosterMOTD = function() return notice end
        GetNumGuildMembers = function() return #names end
        GetGuildRosterInfo = function(i)
            return names[i], "Member", 2, 60, "Mage", "Ironforge", "", nil, i == 1, 0, "MAGE"
        end
        if C_GuildInfo then C_GuildInfo.GuildRoster = function() end end
        core.db.char.guildRoomHistory, core.db.char.guildVisit = nil, nil
        g.guildVisit, g.guildReminders = nil, nil
        size.set(nil, 16)
        g:Open(true)
        assertNotNil(g.frame, "Guild did not open")
        g:RefreshRoster()
        g.room:LayoutHub()
        check(g, copy, function(text)
            notice = text
            g.room:LayoutHub()
        end, names)
    end)
    GetGuildInfo, GetGuildRosterMOTD, GetNumGuildMembers, GetGuildRosterInfo = guild, motd, count, member
    GetChatWindowMessages = groups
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
    g.guildVisit, g.guildReminders = visit, reminders
    if slot == 2 then SetChatWindowShown(2, false) end
    g.unread, g.currentGuild = oldUnread, oldGuild
    size.set(nil, oldSize)
    assert(ok, failure)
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
        local row = g.infoDrawer.dashboardRows[2]
        assertTrue(row.guildWebLabel:IsVisible())
        local _, overviewSize = row.guildWebLabel:GetFont()
        assertEquals(16, overviewSize)
        local markup = row.guildWebLabel:GetText()
        assertTrue(markup:find("Bring your key.", 1, true) ~= nil)
        local link, payload = markup:match("(|H(sunderweb:.-)|h.-|h)")
        assertEquals("sunderweb:" .. address, payload)
        row:GetScript("OnHyperlinkClick")(row, payload, link, "LeftButton")
        local box = copy.webBox.editbox
        assertTrue(box:IsVisible() and box:HasFocus())
        assertEquals(address, box:GetText())
    end)
end)

test("Guild book replaces the chat body and Back acknowledges unseen messages without resizing", function()
    withGuild(function(g)
        local hub = g.room.hub
        local width, height, sidebar = hub:GetWidth(), hub:GetHeight(), g.panel:GetWidth()
        assertTrue(g.panel:IsVisible() and g.guildBook:IsVisible() and g.captionRule:IsVisible())
        g.guildBook:Click()
        local drawer = g.infoDrawer
        local function checkBody()
            assertTrue(drawer:IsVisible() and not g.panel:IsVisible() and not g.column:IsVisible())
            assertEquals(width, hub:GetWidth())
            assertEquals(height, hub:GetHeight())
            assertTrue(math.abs(drawer:GetWidth() - width) < 1)
            local inset = drawer.tabs[1]:GetLeft() - hub:GetLeft()
            assertTrue(math.abs(inset - core.Components.WindowManager:BodyPadding()) < 1, "Expected one body inset")
        end
        checkBody()
        assertEquals(2, #drawer.tabs)
        assertEquals("overview", drawer.tabs[1].key)
        assertEquals("members", drawer.tabs[2].key)
        assertTrue(drawer.tabs[1].selected)
        drawer.tabs[2]:Click()
        checkBody()
        assertTrue(drawer.tabs[2].selected)
        drawer.scopes[3]:Click()
        assertEquals("offline", g.infoScope)
        assertEquals(1, g.infoResultCount)
        drawer.scopes[1]:Click()
        assertEquals(2, g.infoResultCount)
        g:OnGuildMessage("Tala Whiteriver", "Player-other")
        assertEquals(1, g.unread)
        assertTrue(drawer.chatBack:IsVisible() and drawer.chatBack:GetText():find("1", 1, true) ~= nil)
        drawer.chatBack:Click()
        assertTrue(g.column:IsVisible() and g.panel:IsVisible() and not drawer:IsVisible())
        assertEquals(sidebar, g.panel:GetWidth())
        assertEquals(width, hub:GetWidth())
        assertEquals(height, hub:GetHeight())
        assertEquals(0, g.unread)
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
        g.guildBook:Click()
        for i = 1, 30 do
            g.frame:AddMessage("Guild message " .. i, .3, 1, .4, ChatTypeInfo.GUILD.id)
            g:OnGuildMessage("Tala Whiteriver", "Player-other")
        end
        assertEquals(30, g.unread)
        assertFalse(g.firstNewButton:IsVisible())
        g.infoDrawer.chatBack:Click()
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

test("Guild Overview keeps a new member through alert cancellation and clears the change next visit", function()
    withGuild(function(g, _, setNotice, names)
        setNotice("")
        assertNil(core.db.char.guildVisit)
        g.guildBook:Click()
        local drawer = g.infoDrawer
        assertEquals(2, core.db.char.guildVisit.count)
        assertEquals(0, #g.infoVisitRows)
        drawer.chatBack:Click()

        names[3] = "Kira Stonebrook"
        g:RefreshRoster()
        assertEquals(2, core.db.char.guildVisit.count)
        g.guildBook:Click()
        assertEquals(3, core.db.char.guildVisit.count)
        assertEquals(1, #g.infoVisitRows)
        local member
        for _, row in ipairs(drawer.dashboardRows) do
            if row:IsVisible() and row.spec.section == "visits" and row.spec.kind == "member" then
                member = row
                break
            end
        end
        assertNotNil(member, "Missing new member in Overview")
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
        assertTrue(drawer.tabs[1].selected and drawer.chatBack:IsVisible())
        assertEquals(1, #g.infoVisitRows)
        drawer.chatBack:Click()
        g.guildBook:Click()
        assertEquals(0, #g.infoVisitRows)
    end)
end)
