"""Trade handoff through live Whispers records and native window fixtures."""
from work.room_fixture import create_room, root


def exercise_contacts():
    lua = create_room()
    lua.execute("""
T={room={},tradeView=CreateFrame("Frame",nil,UIParent)}
local modules={TextProcessing={},TradeChat=T}
local get=Core.GetModule
function Core:GetModule(name,...) return modules[name] or get(self,name,...) end
Core.db.profile.tradeChat={enabled=true}
function T:IsTradeOpen() return self.tradeView:IsVisible() end
function T:AfterTradeHide() end
function T:Open() self.tradeView:Show(); return true end
function RegionalUniqueNamesEnabled()return true end
function GetUnitName()return "Other Player" end
function UnitGUID()return "Player-1" end
function GetCurrentKeyBoardFocus()return focus end
""")
    for path in ("Whitelist", "Modules/TextProcessing", "Modules/TradeBoard", "Modules/TradeTools",
                 "Modules/TradeChannel", "Modules/TradeActions"):
        lua.execute((root / (path + ".lua")).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
    lua.execute("""
local activations={}
function ChatFrameUtil.ActivateChat(box)
 assert(not focus,"Trade replaced keyboard focus")
 assert(not box.disableActivate,"Trade activated an unavailable editor")
 activations[#activations+1]=box
 box:Show()
 box.focus=true
 focus=box
end
local function verifyPrompt(frame,text)
 local box=frame.editBox
 assert(#activations==1 and activations[1]==box and focus==box and box:HasFocus(),"No prompt for Trade seller")
 assert(ui.inputFrame==frame and box.inputType=="WHISPER" and box.inputTarget==frame.chatTarget)
 assert(box:GetText()==text and not repliedTo,"Opening the prompt overwrote the draft")
 activations={}
 box.focus=false
 focus=nil
end
local b=T:GetBoard()
local s,p=b:Observe("Seller Person","Player-3","WTS ore 5g",now)
local other=conversation("OtherWindow","Seller Person-Elsewhere")
W:MoveToWorkspace(other,"messages")
local group=W:CreateWorkspace("Friends")
local frame=conversation("SellerWindow","Seller Person-Forever")
W:MoveToWorkspace(frame,group.hostId)
local friend=conversation("FriendWindow","Friend Person")
W:MoveToWorkspace(friend,group.hostId)
frame.editBox:SetText("keep")
friend.editBox:SetText("their draft")
focus=CreateFrame("EditBox",nil,UIParent)
local previous=ui.inputFrame
cfg.enabled=false
assert(not T:CanWhisperTradeSeller(s,p) and not T:WhisperTradeSeller(s,p))
cfg.enabled=true
assert(T:WhisperTradeSeller(s,p))
assert(group.selected==frame and W.selected==other and W:HubFor(frame)==group,"did not reuse the regional seller's group")
assert(ui.inputFrame==previous and not repliedTo and frame.editBox:GetText()=="keep" and friend.editBox:GetText()=="their draft")
focus=nil
W:SelectConversation(friend,false)
friend.editBox:Show()
focus=friend.editBox
friend.editBox:HookScript("OnHide",function(box) if focus==box then focus=nil end end)
assert(ui.inputFrame==friend and friend.editBox.inputTarget=="Friend Person")
assert(T:WhisperTradeSeller(s,p) and group.selected==frame)
assert(ui.inputFrame==friend and not repliedTo,"hiding the sibling editor redirected its draft")
assert(friend.editBox:GetText()=="their draft" and friend.editBox.inputTarget=="Friend Person")
assert(frame.editBox:GetText()=="keep" and frame.editBox.inputTarget=="Seller Person-Forever")
focus=nil
-- WoW can put a different player's reply in the seller's own native box.
-- Neither global keyboard focus nor GetLayoutEditBox is sufficient on its own.
W:SelectConversation(frame,false)
local box=frame.editBox
box.focus=true
box:SetChatType("WHISPER")
box:SetTellTarget("Friend Person")
function box:ClearFocus() self.focus=false end
function box:GetChatType() return self.inputType end
function box:GetTellTarget() return self.inputTarget end
function ui.state.windows.SellerWindow.slidingMessageFrame:SetTyping(v) self.typing=v end
W:RouteReplyEditor(box)
assert(W.replyEditors[box] and group.selected==friend)
assert(ui:GetLayoutEditBox(ui:GetChatWindow(frame))==false)
W:SelectConversation(frame,false)
assert(box:GetTellTarget()=="Friend Person" and box:GetText()=="keep","Selecting the source stole a borrowed reply")
assert(not ui:OpenMessageInput(frame),"Opening the source activated a loaned reply")
for _,global in ipairs({true,false}) do
 box.focus=true
 focus=global and box or nil
 assert(T:WhisperTradeSeller(s,p) and group.selected==frame)
 assert(box:GetTellTarget()=="Friend Person" and box:GetChatType()=="WHISPER" and box:GetText()=="keep",
     "Trade redirected a focused reply from Friend Person to "..tostring(box:GetTellTarget()))
end
focus=nil
box.focus=false
W:ReleaseReplyEditor(box,true)
W:SelectConversation(frame,false)
assert(box:GetTellTarget()=="Friend Person" and box:GetText()=="keep","Plain selection redirected a parked reply")
assert(T:WhisperTradeSeller(s,p))
assert(box:GetTellTarget()=="Friend Person","Trade redirected a parked draft")
box:SetTellTarget(frame.chatTarget)
box:SetChatType("PARTY")
assert(T:WhisperTradeSeller(s,p) and box:GetChatType()=="PARTY","Trade repurposed a parked group draft")
box:SetChatType("WHISPER")
box:SetTellTarget("Unknown Player")
for _,global in ipairs({true,false}) do
 box.focus=true
 focus=global and box or nil
 assert(T:WhisperTradeSeller(s,p))
 assert(box:GetTellTarget()=="Unknown Player" and box:GetText()=="keep","Trade retargeted an unrouted reply")
end
box.focus=false
focus=nil
assert(#activations==0,"Trade focused a borrowed or parked editor")
box:SetTellTarget(frame.chatTarget)
local _,second=b:Observe(s.name,s.guid,"WTS ore 6g",now)
local function pinned(expected,folded)
 local seller,post,collapsed=T:TradeOfferFor(frame)
 assert(seller==s and post==expected and collapsed==folded)
end
pinned(p,false)
assert(T:ToggleTradeOffer(frame,p))
pinned(p,true)
combat=true
assert(not T:ReturnToTrade(frame,p) and T:ToggleTradeOffer(frame,p))
combat=false
pinned(p,false)
assert(not T:ToggleTradeOffer(frame,second))
T.tradeView.query="ore";T.tradeView:Hide()
assert(T:ReturnToTrade(frame,p) and T.tradeView:IsVisible() and T.tradeView.query=="ore")
W:Place(frame,"detached",false)
assert(T:WhisperTradeSeller(s,second))
assert(W.records[frame].placement=="detached" and ui.inputFrame==frame and frame.editBox:GetText()=="keep")
verifyPrompt(frame,"keep")
pinned(second,false)
assert(not T:ReturnToTrade(frame,p))
local held=T:TradeWhisperGuard(s)
frame.chatTarget="Another Person"
assert(not held() and not T:WhisperTradeSeller(s,p) and not T:TradeOfferFor(frame))
frame.chatTarget="Seller Person-Forever"
assert(not T:TradeOfferFor(frame))
FCF_Close(frame)

-- A native slot can change hands after creation but before the queued placement.
function FCF_OpenTemporaryWindow() return other end
assert(not T:WhisperTradeSeller(s,p) and not T:TradeOfferFor(other))
function FCF_OpenTemporaryWindow() return nil end
assert(not T:WhisperTradeSeller(s,p))
local created=0
function FCF_OpenTemporaryWindow(kind,target,source,selectWindow)
 assert(kind=="WHISPER" and target==s.name and source==nil and selectWindow==false)
 created=created+1
 frame=conversation("NewSeller"..created,target)
 frame.editBox:SetText("keep")
 return frame
end
assert(T:WhisperTradeSeller(s,p))
frame.chatTarget="Other Person"
drain()
assert(W.selected==other and not T:TradeOfferFor(frame) and frame.editBox:GetText()=="keep")
FCF_Close(frame)
assert(T:WhisperTradeSeller(s,p))
combat=true;drain();combat=false
assert(W.selected==other and not T:TradeOfferFor(frame))
FCF_Close(frame)
assert(T:WhisperTradeSeller(s,p))
frame.chatType="BN_WHISPER"
drain()
assert(W.selected==other and not T:TradeOfferFor(frame))
FCF_Close(frame)
assert(T:WhisperTradeSeller(s,p))
T.tradeView:Hide()
drain()
assert(W.selected==other and not T:TradeOfferFor(frame),"closed Trade still redirected Enter")
T.tradeView:Show()
FCF_Close(frame)
assert(T:WhisperTradeSeller(s,p))
local profile=Core.db.profile
Core.db.profile=clone(profile)
drain()
Core.db.profile=profile
assert(W.selected==other and not T:TradeOfferFor(frame))
FCF_Close(frame)
assert(T:WhisperTradeSeller(s,p))
ui:GetChatWindow(frame).chatFrame=other
drain()
assert(W.selected==other and not T:TradeOfferFor(frame))
FCF_Close(frame)
assert(T:WhisperTradeSeller(s,p))
local retired=frame
FCF_Close(frame)
retired.inUse=true
W:Record(retired)
drain()
assert(W.selected==other and not T:TradeOfferFor(retired))
FCF_Close(retired)
-- The native hook schedules ordinary placement before the contact callback.
local open=FCF_OpenTemporaryWindow
function FCF_OpenTemporaryWindow(...)
 local fresh=open(...)
 W:OnWindowOpened(fresh)
 return fresh
end
assert(T:WhisperTradeSeller(s,p))
local duplicate=conversation("Duplicate","Seller Person-Forever")
W:Record(duplicate)
drain()
assert(W.selected==other and not T:TradeOfferFor(frame),"ambiguous recipient acquired the offer")
FCF_Close(duplicate)
FCF_Close(frame)
assert(T:WhisperTradeSeller(s,p))
local third=conversation("Third","Another Person")
W:MoveToWorkspace(third,"messages")
W:SelectConversation(third,false)
drain()
assert(W.selected==third and ui.inputFrame==third and not T:TradeOfferFor(frame),"late Trade click replaced a newer selection")
FCF_Close(frame)
assert(T:WhisperTradeSeller(s,p))
assert(ui:ClaimMessageInput(friend))
drain()
assert(W.selected==third and ui.inputFrame==friend and not T:TradeOfferFor(frame),"late Trade click replaced a newer input claim")
FCF_Close(frame)
T.tradeView:SetScript("OnHide",function(v) v.suspendGeneration=(v.suspendGeneration or 0)+1 end)
assert(T:WhisperTradeSeller(s,p))
T.tradeView:Hide()
T.tradeView:Show()
drain()
assert(W.selected==third and ui.inputFrame==friend and not T:TradeOfferFor(frame),"pending choice survived a Trade suspension")
FCF_Close(frame)
FCF_Close(third)
FCF_Close(other)
assert(not W.selected and #W.hubOrder==0)
assert(#activations==0,"An invalid Trade route changed focus")
assert(T:WhisperTradeSeller(s,p))
frame.chatTarget="Other Sender"
drain()
assert(not W.selected and #W.hubOrder==0 and not T:TradeOfferFor(frame),"stale native placement selected a recycled slot")
FCF_Close(frame)
assert(T:WhisperTradeSeller(s,p))
drain()
assert(W.selected==frame and ui.inputFrame==frame and frame.editBox:GetText()=="keep" and not repliedTo)
verifyPrompt(frame,"keep")
SunderOpenChatInput(false)
verifyPrompt(frame,"keep")
pinned(p,false)
ui:GetChatWindow(frame).chatFrame=other
assert(not T:TradeOfferFor(frame),"offer was accessible after the chat window changed owner")
ui:GetChatWindow(frame).chatFrame=frame
FCF_Close(frame)
assert(not T:TradeOfferFor(frame))
cfg.mode="tabs"
assert(T:WhisperTradeSeller(s,p))
drain()
assert(frame.isDocked and W.records[frame].placement=="main" and GENERAL_CHAT_DOCK.selected==frame)
assert(ui.inputFrame==frame and frame.editBox.inputTarget==s.name and frame.editBox:GetText()=="keep")
verifyPrompt(frame,"keep")
pinned(p,false)
FCF_Close(frame)
cfg.mode="hub"
assert(T:WhisperTradeSeller(s,p))
assert(T:WhisperTradeSeller(s,second))
drain()
assert(W.selected==frame and frame.editBox:GetText()=="keep" and not repliedTo)
verifyPrompt(frame,"keep")
pinned(second,false)
assert(T:WhisperTradeSeller(s,p))
pinned(p,false)
assert(T:HideTradeSeller(s,p) and T:HideTradeSeller(s,p) and not T:TradeOfferFor(frame))
assert(T:WhisperTradeSeller(s,p))
b:Observe(s.name,"Player-4","WTS ore 7g",now)
assert(not T:TradeOfferFor(frame))
s,p=b:Observe(s.name,"Player-4","WTS ore 7g",now)
assert(T:WhisperTradeSeller(s,p))
T.tradeView:Hide()
T:ResetTradeChannel()
assert(not T:TradeOfferFor(frame))

-- Exercise the normal filter and its single expiry wake while Trade is parked.
ChatFrame1={}
local ignored,expiry
C_FriendList={IsIgnored=function()return false end,IsIgnoredByGuid=function(guid)return guid==ignored end}
C_ChatInfo={IsChatLineCensored=function()return false end}
local after=C_Timer.After
C_Timer.After=function(delay,fn)
 if delay==900 then assert(not expiry);expiry=fn else after(delay,fn) end
end
T:InitTradeChannel()
local refreshed,refreshCount=nil,0
function W:RefreshTradeOffer(target)
 assert(target==frame)
 refreshCount=refreshCount+1
 refreshed=(select(2,T:TradeOfferFor(target))) or false
end
local function send(line,guid)
 filters.CHAT_MSG_CHANNEL(ChatFrame1,"CHAT_MSG_CHANNEL","WTS ore 11g",s.name,"Common","Trade","","",2,2,"Trade",1,line,guid)
end
local function bind(line,guid)
 send(line,guid)
 s=assert(T:GetBoard():Seller("seller person",now))
 p=s.posts[1]
 T.tradeView:Show()
 assert(T:WhisperTradeSeller(s,p) and refreshed==p)
 T.tradeView:Hide()
end
bind(1,"Player-5")
ignored="Player-5"
T.tradeEvents:GetScript("OnEvent")(T.tradeEvents,"IGNORELIST_UPDATE")
assert(refreshed==false,"ignore left the old pin visible")
bind(2,"Player-6")
send(3,"Player-7")
assert(refreshed==false,"replaced seller kept a pin")
bind(4,"Player-7")
now=now+900
local before=refreshCount
assert(not T:TradeOfferFor(frame),"a lazy reader exposed expired terms")
expiry()
drain()
assert(refreshed==false and refreshCount==before+1,"did not retire the expired pin exactly once")
""")
