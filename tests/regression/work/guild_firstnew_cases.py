# Run inside the live renderer fixture, sharing the native queue, pools and clock.
guild_firstnew_cases = """
do
 local button=CreateFrame("Button",nil,UIParent)
 local oldTypes=ChatTypeInfo
 ChatTypeInfo={GUILD={id=17}}
 local processing=Core:GetModule("TextProcessing")
 processing.IsOwnChatLine=function(_,text)return text=="Mine" end
 local function cover(value,key) renderer:SetGuildReadingCovered(value,key or "Guild",button) end
 profile.scrollbackLines=128
 cover(true)
 add("Mine");native:AddMessage("System",1,1,1,99)
 renderer:AddMessageAt(1,native,"Replay")
 assert(not renderer:FirstNewReceipt())
 for i=1,101 do add("Same") end
 local receipt=state.incomingMessages[4]
 assert(not button:IsShown() and not first:IsShown())
 cover(false)
 assert(state.scrollAtBottom and button:IsShown() and renderer:FirstNewReceipt()==receipt)
 renderer:JumpToFirstNew(receipt)
 for i=1,10 do tick(.1) end
 verifyJump(receipt)
 assert(not button:IsShown())
 local pin=state.messages[#state.messages-state.scrollIndex+1]
 cover(true);add("Waiting");tick(.1);cover(false)
 assert(first:IsShown() and not button:IsShown() and state.messages[#state.messages-state.scrollIndex+1]==pin)
 renderer:SnapToBottom()
 cover(true);add("Waiting");tick(.1);cover(false)
 local old=renderer:FirstNewReceipt()
 add("Newer");tick(.1);renderer:RefreshLayout(true)
 assert(state.scrollAtBottom and button:IsShown() and renderer:FirstNewReceipt()==old)
 cover(true);renderer:JumpToFirstNew(old);cover(false)
 assert(button:IsShown() and state.scrollAtBottom)
 renderer:SetScrollPosition(3,0)
 assert(first:IsShown() and not button:IsShown() and renderer:FirstNewReceipt()==old)
 renderer:SnapToBottom()
 cover(true);add("Same");cover(false)
 renderer:JumpToFirstNew(renderer:FirstNewReceipt())
 cover(false,"Other");tick(.1)
 assert(not state.markedRow and not button:IsShown() and not renderer:FirstNewReceipt())
 cover(true);add("Waiting");cover(false)
 for i=1,16 do add("Newer") end
 tick(.1);tick(.1)
 assert(button:IsShown())
 profile.scrollbackLines=16
 renderer:ReleaseOverflowMessages()
 assert(not button:IsShown() and not renderer:FirstNewReceipt(),"history limit kept stale caption action")
 cover(true);add("Waiting")
 for i=1,31 do add("Mine") end
 add("Waiting")
 local queued=state.incomingMessages[33]
 cover(false);tick(.1);tick(.1)
 assert(renderer:FirstNewReceipt()==queued,"intervening own lines lost the queued target")
 renderer:JumpToFirstNew(queued);tick(.1)
 assert(state.markedRow and state.markedRow.whisperSourceToken==queued)
 renderer:SnapToBottom()
 cover(true);add("Same");tick(.1);cover(false)
 for i=1,16 do add("Newer") end
 tick(.1)
 assert(not button:IsShown() and not renderer:FirstNewReceipt())
 cover(true);add("Same");cover(false);native:Clear()
 assert(not button:IsShown() and not renderer:FirstNewReceipt())
 -- Forever reuses the two history IDs ahead of event and eventArgs.
 -- Mirror the sender cache for an own event (72) and another member (91).
 processing.IsOwnChatLine=function(_,text,kind,line)
   if line==72 then return true end
   if line==91 then return false end
   return text=="Mine"
 end
 cover(true)
 native:AddMessage("Other",1,1,1,17,71,72,"CHAT_MSG_GUILD",{[11]=91})
 local other=state.incomingMessages[1]
 assert(renderer:FirstNewReceipt()==other,"history ID suppressed another member's message")
 native:AddMessage("Own",1,1,1,17,71,91,"CHAT_MSG_GUILD",{[11]=72})
 assert(state.unreadMessages==1,"history ID counted an own line")
 cover(false);tick(.1)
 assert(button:IsShown() and renderer:FirstNewReceipt()==other)
 assert(state.messages[1].sourceLineID==91 and not state.messages[1].sunderOwnMessage)
 assert(state.messages[2].sourceLineID==72 and state.messages[2].sunderOwnMessage)
 local previousInfo=native.GetMessageInfo
 function native:GetMessageInfo(i)
   if i==1 then return "Other",1,1,1,17,71,72,"CHAT_MSG_GUILD",{[11]=91} end
   return "Own",1,1,1,17,71,91,"CHAT_MSG_GUILD",{[11]=72}
 end
 renderer:ReloadMessagesFromChatFrame()
 tick(.1)
 native.GetMessageInfo=previousInfo
 assert(state.messages[1].sourceLineID==91 and not state.messages[1].sunderOwnMessage,
   "Guild reload replaced the event line with a reusable history ID")
 assert(state.messages[2].sourceLineID==72 and state.messages[2].sunderOwnMessage)
 native:Clear()
 cover(true)
 native:AddMessage("Mine",1,1,1,17,71,91,"CHAT_MSG_GUILD",{[11]="bad"})
 native:AddMessage("Other",1,1,1,17,71,72,"CHAT_MSG_GUILD","unsupported")
 assert(renderer:FirstNewReceipt()==state.incomingMessages[2],"invalid payload bypassed sender fallback")
 cover(false);tick(.1)
 assert(state.messages[1].sunderOwnMessage and not state.messages[2].sunderOwnMessage)
 native:Clear()
 local oldAccess,oldTable=canaccessvalue,canaccesstable
 local restricted=setmetatable({},{__index=function()error("read restricted payload")end})
 canaccesstable=function(t)return t~=restricted end
 canaccessvalue=function(v)return v~=72 end
 native:AddMessage("Other",1,1,1,17,71,91,"CHAT_MSG_GUILD",restricted)
 native:AddMessage("Other",1,1,1,17,71,91,"CHAT_MSG_GUILD",{[11]=72})
 canaccessvalue,canaccesstable=oldAccess,oldTable
 native:AddMessage("Bare",1,1,1,17,71,72)
 native:AddMessage("Alternate",1,1,1,17,71,91,"OTHER",{[11]=72})
 tick(.1)
 assert(not state.messages[1].sourceLineID and not state.messages[2].sourceLineID)
 assert(state.messages[3].sourceLineID==72 and state.messages[4].sourceLineID==91)
 native:Clear()
 renderer:SetGuildReadingCovered(false,nil)
 processing.IsOwnChatLine=nil
 ChatTypeInfo=oldTypes
 for i=1,8 do add("Restored") end
 tick(.1)
end
"""
