"""Mixed dock ordering against the native viewport and room tab fixture."""

MAIN_TAB_ORDER = r"""
do
 assert(wm.ReorderMainTab and wm.PlaceMainMembers,"missing mixed main dock order")
 local character,profile=Core.db.char,Core.db.GetCurrentProfile
 local key="first"
 Core.db.char={}
 function Core.db:GetCurrentProfile()return key end
 guild.room.hostId="guild"
 -- RosterRoom delegates AceAddon methods including GetName to Whispers.
 function guild.room:GetName()return "Whispers" end
 resize(900)
 local function precedes(a,b)
   assert(a.points.LEFT.x+a:GetWidth()<=b.points.LEFT.x,"overlapping or misplaced dock tabs")
 end
 local room=guild.room.minimizedTab
 local whispers=assert(wm.roomLaunchers.whispers or Core:GetModule("Whispers").minimizedTab)
 assert(wm:ReorderMainTab(guild.room,ChatFrame1))
 precedes(room,tab);generalIcon()
 assert(wm:PlaceMainMembers({ChatFrame2,guild.room},ChatFrame1))
 precedes(combat,room);precedes(room,tab);generalIcon()
 assert(combat.titleIcon.points.LEFT.x==4 and room.layoutPad==8 and shortcut.icon.points.LEFT.x==8,
   "mixed native and room ordering changed leading and shared interior padding")
 assert(wm:ReorderMainTab("whispers",guild.room))
 wm:RefreshMinimizedTabs()
 precedes(combat,whispers);precedes(whispers,room);precedes(room,tab)
 assert(not wm:ReorderMainTab(ChatFrame2,"missing"))
 assert(not wm:ReorderMainTab({hostId="guild"},ChatFrame1),"stale host accepted")
 assert(GENERAL_CHAT_DOCK.selected==trailingFrame)
 local order=Core.db.char.chatMainOrder.first
 assert(order[1]==wm:GroupFrameID(ChatFrame2) and order[2]=="whispers" and order[3]=="guild")
 table.insert(order,1,"unavailable")
 dock:UpdateTabOrder()
 assert(combat.titleIcon.points.LEFT.x==4,"absent mixed-order member shifted the visible first mark")
 table.remove(order,1)
 key="second";dock:UpdateTabOrder()
 precedes(tab,combat);precedes(trailing,room)
 key="first";dock:UpdateTabOrder()
 precedes(combat,whispers);precedes(whispers,room);precedes(room,tab)
 resize(255)
 wholeNativeTabs()
 local rows={{chatFrame=ChatFrame1},{source=room},{chatFrame=ChatFrame2},{source=whispers}}
 dock:OrderMainOverflow(rows)
 assert(rows[1].chatFrame==ChatFrame2 and rows[2].source==whispers and rows[3].source==room and rows[4].chatFrame==ChatFrame1)
 dock.hiddenNativeTabs={ChatFrame2}
 dock.hiddenRoomTabs={whispers,room}
 local getTexture=methods.GetTexture
 function methods:GetTexture()return self.texture end
 dock:FilterOverflowList(overflowList)
 methods.GetTexture=getTexture
 assert(dock:MainOverflowCurrent(overflowList.sunderRows))
 local row=overflowList.sunderRows[3]
 row.host={}
 assert(not dock:MainOverflowCurrent(overflowList.sunderRows),"stale mixed menu survived reuse")
 guild.room.inMain=true
 for width=255,760,5 do
   resize(width)
   local first=viewport:GetHorizontalScroll()
   local span=width-viewport.points.LEFT.x+viewport.points.RIGHT.x
   if overflow:IsShown() then span=span-dock.windowActionWidth-overflow:GetWidth() end
   assert(room:IsShown() and room.tabX>=first and room.tabX+room:GetWidth()<=first+span,
     "mixed selection clipped at "..width)
   local previous
   for _,candidate in ipairs({combat,whispers,room,tab,trailing}) do
     local start=candidate.points.LEFT.x-first
     if candidate:IsShown() and start<span and start+candidate:GetWidth()>0 then
       if previous then precedes(previous,candidate) end
       previous=candidate
     end
   end
 end
 guild.room.inMain,guild.room.GetName=nil,nil
 Core.db.char,Core.db.GetCurrentProfile=character,profile
 guild.room.hostId=nil
 resize(275)
end
do
 -- Floating groups must reserve native names before admitting any tabs.
 local W=Core:GetModule("Whispers")
 local nativeInfo,icons,workspace=wm.NativeGroupInfo,Core.db.profile.chatTitleIcons,W.WorkspaceName
 local header=CreateFrame("Frame",nil,UIParent)
 local native={nativeHeader=header}
 local trade={room={hostId="trade"},IsRoomEnabled=function()return true end}
 local label,reads
 wm.chatRooms.trade=trade
 function W:WorkspaceName()return "Whispers" end
 function wm:NativeGroupInfo(host)
   assert(host==native)
   reads=reads+1
   return {frame=trailingFrame,label=label,roomID="ChatFrame3",unread=0}
 end
 Core.db.profile.chatTitleIcons=false
 local group={active=native,members={trade.room,guild.room,W,native}}
 for _,host in ipairs(group.members) do host.tabGroup=group end
 local fonts=Core:GetModule("Fonts")
 local menu,select=fonts.CreateContextMenu,wm.SelectGroupTab
 local actions,selected
 function fonts:CreateContextMenu(owner,build)
   build(owner,{CreateButton=function(_,title,callback)actions[title]=callback end})
 end
 function wm:SelectGroupTab(host)selected=host end
 local function layout(name,width)
   label,reads=name,0
   header:SetWidth(width)
   wm:LayoutGroupTabs(native)
   assert(reads==1,"native tab inspected repeatedly during one layout")
   assert(native.groupTabButton.roomLabel==name and native.groupTabButton.groupFrame==trailingFrame)
 end
 for _,case in ipairs({{trade.room,"trade","Trade","Trade board"},
     {guild.room,"guild","Guild","Guild Chat"},{W,"whispers","Whispers","Sunder · Whispers"}}) do
   local host,id,short,full=unpack(case)
   layout("Local",900)
   local button=host.groupTabButton
   assert(button:GetText()==short and button:IsShown())
   layout(short:upper(),900)
   assert(button:GetText()==full,"indistinguishable floating "..short.." tabs")
   assert(button.host==host and button.roomID==id and button==host.groupTabButton)
   layout(short,170)
   actions,selected={},nil
   click(native.groupOverflow)
   assert(actions[full],"overflow lost the qualified "..short.." label")()
   assert(selected==host,"qualified label switched the wrong room")
 end
 local _,_,primary=wm:WindowChoices({dock=true,used={whispers=true}})
 assert(primary=="Sunder · Whispers","main dock qualified Whispers differently")
 fonts.CreateContextMenu,wm.SelectGroupTab=menu,select
 wm:HideGroupTabs(native)
 for _,host in ipairs(group.members) do host.tabGroup,host.groupTabButton=nil,nil end
 wm.NativeGroupInfo,Core.db.profile.chatTitleIcons,W.WorkspaceName=nativeInfo,icons,workspace
 wm.chatRooms.trade=nil
end
"""
