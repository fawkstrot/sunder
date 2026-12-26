local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")
local trade, w, ui = core:GetModule("TradeChat"), core:GetModule("Whispers"), core:GetModule("UIManager")

local function checkPrompt(frame, text)
    local box = ui:GetChatWindow(frame).editBox
    assert(ui.inputFrame == frame and box:HasFocus() and box:IsVisible()
        and ChatFrameUtil.GetActiveWindow() == box, "Trade selected the seller without activating the typing field")
    assertEquals("WHISPER", box:GetChatType())
    assertEquals(frame.chatTarget, box:GetTellTarget())
    assertEquals(text, box:GetText())
end

local function checkStrip(window, terms)
    local strip = assert(window.tradeStrip, "Missing pinned Trade offer for "..terms)
    local renderer = window.slidingMessageFrame
    local viewport, rail = renderer.viewport, renderer.scrollRail
    assert(strip:IsVisible() and strip.label:IsVisible() and strip.label:GetText():find(terms, 1, true),
        "Selected terms missing from the visible strip")
    assert(strip.collapse:IsVisible() and strip.back:IsVisible(), "Missing Trade controls")
    assert(viewport:IsVisible() and viewport:GetHeight() > 20, "No visible reply space")
    assert(rail and rail:IsVisible(), "Missing transcript rail")
    assert(strip:GetBottom() >= math.max(viewport:GetTop(), rail:GetTop()) - 1,
        "Pinned offer overlaps the viewport or scroll rail")
    return strip
end

async_test("Trade row keeps the native draft and reading position through pin, resize, switch and detach", function(done)
    local settings, old = w:Settings(), {}
    local changes = {enabled=true, mode="hub", autoSelect=false, showOnIncoming=false,
        soundEnabled=false, conversationLayout="list"}
    for key, value in pairs(changes) do old[key], settings[key] = settings[key], value end
    local previous, wasOpen = w.peopleFilter, w.hub and w.hub:IsShown()
    local savedMotion = core.db.profile.chatMotion
    local savedAnchor = core.db.profile.editBoxAnchor
    local controls = ui.mainControls:HubSettings()
    local edge, folded = controls.minimizeEdge, controls.minimized
    core.db.profile.chatMotion = "off"
    local savedWidth, savedHeight = settings.hubWidth, settings.hubHeight
    local savedTrade = core.db.char.tradeChat
    core.db.char.tradeChat = {}
    local sender, other, width, height, seller, post, offset
    local draft = "Unsent question about delivery"
    local function finish(ok, failure)
        done(function()
            ui:SetMainMinimized(not not folded,true,edge)
            controls.minimizeEdge, controls.minimized = edge, folded
            core.db.profile.chatMotion = savedMotion
            core.db.profile.editBoxAnchor = savedAnchor
            if sender then
                local box = ui:GetChatWindow(sender).editBox
                box:ClearFocus()
                box:SetText("")
                FCF_Close(sender)
            end
            if other then FCF_Close(other) end
            trade:ResetTradeRoom()
            core.db.char.tradeChat = savedTrade
            for key in pairs(changes) do settings[key] = old[key] end
            if width then
                w.hub:SetSize(width, height)
                w:SetPeopleFilter(previous)
                w:LayoutHub()
            end
            if not wasOpen then w:CloseMessages() end
            settings.hubWidth, settings.hubHeight = savedWidth, savedHeight
            assert(ok, failure)
        end)
    end

    local function inspect()
        assert(w.selected == sender, "Offer did not select the existing seller conversation")
        local window = ui:GetChatWindow(sender)
        local target, pinned = trade:TradeOfferFor(sender)
        assert(target == seller and pinned == post, "Wrong Trade association")
        assertEquals(draft, window.editBox:GetText())
        trade:CloseRoom()
        assert(not trade.tradeView:IsVisible(), "Trade stayed open before Back")
        checkPrompt(sender, draft)
        for _, size in ipairs({{640, 340}, {400, 225}, {400, 225, "ABOVE"}}) do
            core.db.profile.editBoxAnchor = size[3] and {position="ABOVE",yOfs=2} or savedAnchor
            w.hub:SetSize(size[1], size[2])
            w:LayoutHub()
            local strip = checkStrip(window, post.raw)
            local viewport, box = window.slidingMessageFrame.viewport, window.editBox
            local available = viewport:GetHeight()
            local beforeWidth, beforeHeight = settings.hubWidth, settings.hubHeight
            assert(box:IsVisible() and box:HasFocus() and box:GetText() == draft, "Lost native draft")
            assert(box:GetTop() <= viewport:GetBottom() + 1 or box:GetBottom() >= strip:GetTop() - 1,
                "Editor overlaps offer or reply")
            if size[3] then
                assert(w.peopleFilters:IsVisible() and box:GetTop() <= w.peopleFilters:GetBottom() + 1,
                    "Reply editor covers the people filters")
                assert(box:GetBottom() >= strip:GetTop() - 1, "Top reply overlaps pinned terms")
            end
            strip.collapse:Click()
            assert(not strip:IsVisible() and viewport:GetHeight() > available + 1, "Strip left a blank row")
            local mark = w.hubTabs[sender].tradeMark
            assert(mark and mark:IsVisible(), "Missing seller mark")
            mark:Click()
            checkStrip(window, post.raw)
            assert(math.abs(viewport:GetHeight() - available) < 1, "Restoring shifted the transcript")
            assert(settings.hubWidth == beforeWidth and settings.hubHeight == beforeHeight,
                "Toggling the pinned offer rewrote saved room dimensions")
            assertEquals(draft, box:GetText())
        end
        core.db.profile.editBoxAnchor = savedAnchor
        w:LayoutHub()
        -- The owner of a native edit box can differ from its current /w target.
        -- Restore from another person's row without retargeting the live draft.
        local box = window.editBox
        local function recipient()
            return box.GetTellTarget and box:GetTellTarget() or box:GetAttribute("tellTarget")
        end
        local function target(name)
            if box.SetTellTarget then box:SetTellTarget(name) else box:SetAttribute("tellTarget",name) end
            box:UpdateHeader()
        end
        local header = _G[box:GetName().."Header"]
        local padding = core.Components.WindowManager:BodyPadding()
        local function checkAddress(name, visible)
            assert(w.selected == sender and box:HasFocus() and recipient() == name and box:GetText() == draft,
                "Address refresh changed the selection, focus, recipient or draft")
            local left = box:GetTextInsets()
            if visible then
                assert(header:IsVisible() and header:GetAlpha() > 0 and header:GetText():find(name,1,true)
                    and left > padding, "Missing explicit whisper address or its inset")
            else
                assert(left == padding, "Selected whisper still reserves the address inset")
                assert(header:GetAlpha() == 0 and box.headerSuffix:GetAlpha() == 0, "Repeated whisper address")
            end
        end
        -- Finish the opening fade before checking the label's own opacity.
        box:StopBackgroundAlphaTransition()
        box:SetBackgroundAlpha(1)
        checkAddress(seller.name, false)
        target("Mira Vale")
        checkAddress("Mira Vale", true)
        target(seller.name)
        checkAddress(seller.name, false)
        w:SetPeopleFilter("favorites")
        assert(not w.hubTabs[sender]:IsShown(), "Expected the filter to hide the seller")
        checkAddress(seller.name, true)
        w:SetPeopleFilter("all")
        checkAddress(seller.name, false)
        target(other.chatTarget)
        w:RouteReplyEditor(box)
        assert(w.replyEditors[box] and w.selected == other, "Expected a live reply to another player")
        assert(header:GetText():find(other.chatTarget,1,true), "Reply header disagrees with recipient")
        assert(box:HasFocus() and recipient() == other.chatTarget and box:GetText() == draft,
            "Changing to the reply recipient hid its borrowed editor or cleared its draft")
        local mark = w.hubTabs[sender].tradeMark
        assert(mark:IsVisible(), "Missing seller shop icon in the other conversation")
        mark:Click()
        assert(w.selected == sender and recipient() == other.chatTarget and box:GetText() == draft,
            "Restoring an offer changed the recipient or text of a reply")
        box:ClearFocus()
        w:ReleaseReplyEditor(box,true)
        target(sender.chatTarget)
        w:SelectConversation(other, false)
        assert(not window.tradeStrip:IsVisible() and not trade:TradeOfferFor(other), "Offer followed another recipient")
        w:SelectConversation(sender, false)
        checkStrip(window, post.raw)
        w:Place(sender, "detached", true)
        assert(window.slidingMessageFrame:GetParent() == window.detachedLayout.container)
        checkStrip(window, post.raw).back:Click()
        local view = trade.tradeView
        assert(view:IsVisible() and view.scope == "sell", "Trade filter lost")
        assert(math.abs(view.scroll:GetVerticalScroll() - offset) < 1 and view.rows[2].post == post,
            "Back lost the Trade reading position")
        -- Native frames can be shown behind Trade or inside a folded root.
        -- A confirmed reply has to reveal this exact conversation first.
        local wm, detached = core.Components.WindowManager, window.detachedLayout
        local box = window.editBox
        box:ClearFocus()
        box:Hide()
        box:SetText(draft)
        local function contact(root)
            trade:ForgetTradeOffer(sender)
            local offer
            for _, row in ipairs(view.rows) do
                if row.post == post and row:IsVisible() then offer = row end
            end
            assert(offer, "Missing seller before native selection"):Click()
            assert(not root.mainBodyClipped and not root.mainBodyHidden, "Seller still clipped after explicit selection")
            assert(not wm.activeRoomTab and window.slidingMessageFrame:GetParent() == root, "Seller still behind a room")
            assert(trade:TradeOfferFor(sender) == seller and ui.inputFrame == sender, "Wrong native seller")
            local strip = checkStrip(window, post.raw)
            assert(strip:GetTop() <= root:GetTop() + 1 and strip:GetBottom() >= root:GetBottom() - 1,
                "Pinned trade outside the native shell")
            checkPrompt(sender, draft)
            ui:ParkWindowEditor(window)
        end
        for _,edge in ipairs({"TOP", "BOTTOM"}) do
            detached.dock:SetDetachedMinimized(true,edge,true)
            assert(detached.container.mainBodyClipped, "Expected a folded seller")
            contact(detached.container)
        end
        w:Place(sender, "main", true)
        for _,edge in ipairs({"TOP", "BOTTOM"}) do
            ui:SetMainMinimized(true,true,edge)
            assert(ui.container.mainBodyClipped, "Expected a folded General")
            contact(ui.container)
        end
        wm:SetTabMinimized(trade.room,true)
        for _,selected in ipairs({sender,ChatFrame1}) do
            FCF_SelectDockFrame(selected)
            assert(wm:SelectRoomTab(trade.room) and wm.activeRoomTab == trade.room)
            assert(view:IsVisible() and GENERAL_CHAT_DOCK.selected == selected)
            contact(ui.container)
            assert(GENERAL_CHAT_DOCK.selected == sender, "Whispers did not replace Trade")
        end
    end

    local ok, failure = pcall(function()
        trade:ResetTradeRoom()
        w:OpenMessages()
        width, height = w.hub:GetSize()
        w:SetPeopleFilter("all")
        local board = trade:GetBoard()
        for i = 1, 16 do
            assert(board:Observe("Mira Ember" .. string.char(96 + i), string.format("Player-1-%08d", 500 + i),
                "WTS silk " .. i .. "g", GetTime()))
        end
        assertTrue(trade:Open())
        trade.room.hub:SetSize(560, 245)
        trade.room:LayoutHub()
        local view = trade.tradeView
        view.filters.sell:Click()
        view.scroll:GetScript("OnMouseWheel")(view.scroll, -2)
        offset = view.scroll:GetVerticalScroll()
        assert(offset > 0, "Expected scrolled Trade results")
        seller, post = view.rows[2].seller, view.rows[2].post
        sender = FCF_OpenTemporaryWindow("WHISPER", seller.name, nil, false)
        other = FCF_OpenTemporaryWindow("WHISPER", "Mira Riverstone", nil, false)
    end)
    if not ok then return finish(ok, failure) end
    C_Timer.After(0, function()
        ok, failure = pcall(function()
            w:SelectConversation(other, false)
            ui:GetChatWindow(sender).editBox:SetText(draft)
            local row = trade.tradeView.rows[2]
            assert(row:IsVisible() and row.post == post, "Unexpected recycled Trade row")
            row:Click()
        end)
        if not ok then return finish(ok, failure) end
        C_Timer.After(0, function() finish(pcall(inspect)) end)
    end)
end)

async_test("Trade opens a new recipient on the chosen older terms, offers a filtered restore and retires cleanly", function(done)
    local settings = w:Settings()
    local saved = {enabled=settings.enabled, mode=settings.mode, layout=settings.conversationLayout,
        filter=w.peopleFilter, room=core.db.char.tradeChat, wasOpen=w.hub and w.hub:IsShown()}
    local name, guid = "Coral Ashen", "Player-1-00002135"
    local frame, board, post
    local function finish(ok, failure)
        done(function()
            for chat in pairs(w.records or {}) do
                if chat.chatTarget == name then FCF_Close(chat) end
            end
            trade:ResetTradeRoom()
            core.db.char.tradeChat = saved.room
            settings.enabled, settings.mode, settings.conversationLayout = saved.enabled, saved.mode, saved.layout
            if w.hub then w:SetPeopleFilter(saved.filter) end
            if not saved.wasOpen then w:CloseMessages() end
            assert(ok, failure)
        end)
    end
    local function inspect()
        frame=w.selected
        assert(frame and frame.chatType == "WHISPER" and frame.chatTarget == name,"New native recipient missing")
        local window=ui:GetChatWindow(frame)
        local strip=checkStrip(window,post.raw)
        assert(w.hubEmpty:IsVisible() and w.hubEmpty:GetText():find(name,1,true),"Prompt does not identify new recipient")
        checkPrompt(frame, "")
        local input=window.editBox
        input:Insert("Unsent test")
        assertEquals("Unsent test",input:GetText())
        input:SetText("")
        ChatFrameUtil.DeactivateChat(input)
        SunderOpenChatInput(false)
        checkPrompt(frame, "")
        ChatFrameUtil.DeactivateChat(input)
        assert(ui:ClaimMessageInput(ChatFrame1))
        w:RefreshConversationEmptyState()
        assert(ui.inputFrame==ChatFrame1 and not w.hubEmpty:GetText():find("Enter",1,true),
            "Empty Trade prompt promised Enter would address the seller after input moved")
        if w.hubEmpty:IsVisible() then
            local top=w.hubEmptyIcon:IsVisible() and w.hubEmptyIcon:GetTop() or w.hubEmpty:GetTop()
            assert(top<=strip:GetBottom()-1,"Empty conversation overlaps the selected terms")
        end
        local renderer=window.slidingMessageFrame
        local box=window.editBox
        if strip.age:IsVisible() then
            post.last=GetTime()-124
            renderer:RefreshLayoutGeometry()
            assert(strip.age:GetText()==trade.TradeAge(post))
            local _,repeated,kind=board:Observe(name,guid,post.raw,GetTime())
            assert(kind=="repeat" and repeated==post)
            trade:RecheckTradeOffers(repeated)
            assert(strip.age:GetText()==trade.TradeAge(post),"Pinned age did not follow the same offer's repeat")
        end
        assert(not box:HasFocus() and box:GetText()=="","Selecting Trade edited a new whisper")
        assert(board:Observe(name,guid,"WTS Peacebloom 14g",GetTime()))
        trade:RecheckTradeOffers()
        assert(select(2,trade:TradeOfferFor(frame))==post,"New price replaced the chosen offer")
        strip.collapse:Click()
        w:SetPeopleFilter("favorites")
        assert(not w.hubTabs[frame]:IsShown(),"Filtered contact still in Favorites")
        assert(strip.restore:IsVisible(),"Filtering the seller out removed the last way to restore the offer")
        strip.restore:Click()
        assert(window.tradeStrip==strip,"Filtered restore lost its owner")
        checkStrip(window,post.raw)
        w:SetPeopleFilter("all")
        strip.collapse:Click()
        assert(not strip.restore:IsVisible() and renderer.transcriptInset==0)
        w.hubTabs[frame].tradeMark:Click()
        assert(window.tradeStrip==strip,"Unfiltered restore lost its owner")
        checkStrip(window,post.raw)
        post.last=GetTime()-board:Lifetime()-1
        trade:RecheckTradeOffers()
        assert(not window.tradeStrip and not strip:IsVisible() and not strip.restore:IsVisible())
        assert(not w.hubTabs[frame].tradeMark:IsShown() and not renderer.transcriptHeader and renderer.transcriptInset==0)
        assert(box:GetText()=="" and not box:HasFocus(),"Expiry touched the draft")
        assert(trade:Open())
        local view=trade.tradeView
        local live=view.rows[1]
        assert(live.post~=post and live.seller.name==name)
        -- Opening the disclosure on 13g and whispering about 12g are
        -- independent. Only the 12g reference should have expired.
        assert(live.count.expanded and view.match.raw=="WTS Peacebloom 13g")
        assert(view.posts[1].post==view.match and view.posts[2].post==live.post)
        local selectedTerms=live.post.raw
        assert(selectedTerms=="WTS Peacebloom 14g" and #live.seller.posts==2)
        live.count:Click()
        assert(not live.count.expanded and live.pitch:IsVisible() and live.post.raw==selectedTerms)
        assert(trade:CanWhisperTradeSeller(live.seller,live.post),"Remaining offer no longer contactable")
        view.search:SetFocus()
        local previous=ui.inputFrame
        live:Click()
        assert(trade:TradeOfferFor(frame),"Choosing remaining price did not attach a new pin for "..selectedTerms)
        assert(view.search:HasFocus() and ui.inputFrame==previous, "Trade click took ownership of search input")
        assert(w.hubEmpty:IsVisible() and w.hubEmpty:GetText():find(name,1,true)
            and not w.hubEmpty:GetText():find("Enter",1,true), "Unclaimed input advertised the seller as an Enter target")
        view.search:ClearFocus()
        checkStrip(window,selectedTerms)
        -- When the board steps aside, it releases its own search field.
        -- The reply must become actionable without a second selection.
        local wm=core.Components.WindowManager
        wm:SetTabMinimized(w,true)
        wm:SetTabMinimized(trade.room,true)
        assert(wm:SelectRoomTab(trade.room))
        view.search:SetFocus()
        assert(view.search:HasFocus() and view.rows[1]:IsVisible())
        view.rows[1]:Click()
        assert(wm.activeRoomTab==w and not view.search:IsVisible() and not view.search:HasFocus())
        checkPrompt(frame, "")
        ChatFrameUtil.DeactivateChat(input)
        SunderOpenChatInput(false)
        checkPrompt(frame, "")
        ChatFrameUtil.DeactivateChat(input)
        wm:SetTabMinimized(w,false,true)
        FCF_Close(frame)
        assert(not trade:TradeOfferFor(frame) and not renderer.transcriptHeader and not window.tradeStrip)
    end
    local ok,failure=pcall(function()
        settings.enabled, settings.mode, settings.conversationLayout = true,"hub","list"
        core.db.char.tradeChat={}
        trade:ResetTradeRoom()
        w:OpenMessages()
        w:SetPeopleFilter("all")
        board=trade:GetBoard()
        local seller
        seller,post=board:Observe(name,guid,"WTS Peacebloom 12g",GetTime())
        assert(seller and board:Observe(name,guid,"WTS Peacebloom 13g",GetTime()))
        assert(trade:Open())
        local view=trade.tradeView
        local result=view.rows[1]
        assert(result.count:GetText()=="2 posts")
        result.count:Click()
        assert(view.posts[2].post==post and not result.pitch:IsShown())
        view.posts[2].whisper:Click()
    end)
    if not ok then return finish(ok,failure) end
    C_Timer.After(0,function() C_Timer.After(0,function() finish(pcall(inspect)) end) end)
end)
