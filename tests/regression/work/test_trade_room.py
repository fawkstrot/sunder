"""Trade borrows shared chrome and a General tab without a native receiver."""
from work.guild_fixture import lua, root

lua.execute("""
T={}
local modules={TextProcessing={},ChatCopy={},Config={SettingsValues={},Pages={}}}
local get=Core.GetModule
function Core:GetModule(name,...)
 if name=="TradeChat" then return T end
 return modules[name] or get(self,name,...)
end
function FCF_OpenNewWindow()error("Trade allocated a native chat slot")end
function RegionalUniqueNamesEnabled()return true end
-- The room fixture keeps time fixed. Capture deferred expiry separately
-- from the immediate delivery queue so we can check cancellation.
function C_Timer.NewTimer(delay,run)
 return {due=GetTime()+delay,run=run,Cancel=function(self)self.cancelled=true end}
end
function UnitGUID(unit) if unit=="player" then return "Player-1-10" end end
function GetUnitName(unit) if unit=="player" then return "Other Hero" end end
local callbacks={}
function Core.db.RegisterCallback(owner,name,fn)callbacks[name]=function()fn(owner)end end
function switchProfile()callbacks.OnProfileChanged()end
local m=getmetatable(UIParent).__index
function m:SetFocus()self.focus=true end
""")
for name in ("Whitelist", "Modules/TradeBoard", "Modules/TradeChannel", "Modules/TradeChat", "Modules/TradeInput", "Modules/TextProcessing",
             "Modules/TradeTools", "Modules/TradeGuild", "Modules/TradeArrival", "Modules/TradeActions",
             "Modules/TradeView", "Modules/ConfigChatPages"):
    lua.execute(root.joinpath(name+'.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
exec(open('work/edit_settings_fixture.py',encoding='utf-8').read())
lua.execute("""
local wm=Core.Components.WindowManager
assert(wm.chatRooms.trade==T,"missing slot-free Trade room")
Core.db.profile.tradeChat=clone(Core.defaults.profile.tradeChat)
local options=Core.features.tradeChat.buildOptions().args
assert(options.intro.name:find("offer to whisper") and options.intro.name:find("arrow to see all posts"),
 "Trade settings must distinguish opening a conversation from expanding posts")
T:OnEnable()
assert(filters.CHAT_MSG_CHANNEL and not T.room and not T:IsTradeOpen() and options.moveToTrade.get())
do
 local char=Core.db.char
 local group={name="Market",hubWidth=435,hubHeight=240}
 local existing={name="Trade",hubWidth=580,hubHeight=350,hubPoint="CENTER",hubX=0,hubY=0}
 char.messageWorkspaces={group1=existing,trade=group}
 local oldState={open=true,minimized=true}
 local order={"synthetic","other"}
 char.messageWindowStates={trade=oldState}
 char.messageTabOrders={trade=order}
 char.whisperOpacity={["workspace:trade"]=false}
 char.windowSizeLinks={Default={trade={width="guild"},messages={height="trade"}}}
 char.whisperLayouts={synthetic={workspace="trade"},other={workspace="group1"}}
 char.whisperTabs={{layout={workspace="trade"}}}
 local lines={{text="trade"}}
 char.whisperArchive={synthetic={layout={workspace="trade"},lines=lines}}
 assert(wm:SizeWindow("trade").settings==T:RoomGeometry() and not T.room,
   "legacy group stole the Trade controller's settings")
 W:EnsureWorkspaces()
 assert(not W:IsCustomWorkspace("trade") and not char.messageWorkspaces.trade)
 assert(char.messageWorkspaces.group1==existing and char.messageWorkspaces.group2==group)
 assert(wm:SizeWindow("group2").settings==group and #W:WorkspaceGroups()==2)
 assert(char.messageWindowStates.group2==oldState and not char.messageWindowStates.trade)
 assert(char.messageTabOrders.group2==order and not char.messageTabOrders.trade)
 assert(char.whisperOpacity["workspace:group2"]==false and char.whisperOpacity["workspace:trade"]==nil)
 assert(char.windowSizeLinks.Default.group2.width=="guild" and char.windowSizeLinks.Default.messages.height=="group2")
 assert(char.whisperLayouts.synthetic.workspace=="group2" and char.whisperLayouts.other.workspace=="group1")
 assert(char.whisperTabs[1].layout.workspace=="group2" and char.whisperArchive.synthetic.layout.workspace=="group2")
 assert(char.whisperArchive.synthetic.lines==lines and lines[1].text=="trade")
 wm:SetWindowLocked("trade",true)
 assert(T:RoomGeometry().movementLocked and not group.movementLocked)
 wm:SetWindowLocked("trade",false)
end
local input=ui.inputFrame
lastInput:SetText("held draft")
local draft=lastInput
wm:EnableRoomTabs()
local function layout() wm:LayoutRoomTabs(ui.dock,160,900)end
layout()
assert(not wm.roomLaunchers.trade)
do
 local seller=T:GetBoard():Observe("Mira Oak","Player-1-42","WTS ore 10g",GetTime())
 layout()
 local button=assert(wm.roomLaunchers.trade)
 local mark=assert(button.roomMark,"the first offer must paint Trade before the room or pointer exists")
 assert(button:IsVisible() and mark:IsVisible() and mark.roomGlyph=="trade" and not T.room)
 local glyphSpace=wm:TitleIconSize()+wm:HeaderIconGap(false)
 local alpha,width=mark:GetAlpha(),button:GetWidth()
 assert(alpha>=.15 and width==button.naturalWidth+glyphSpace)
 assert(button:GetFontString().points.LEFT.x==wm.MINIMIZED_TAB_PADDING+glyphSpace)
 wm:LayoutRoomTabs(ui.dock,160,190,"frameWidth")
 assert(not button:IsShown() and ui.dock.hiddenRoomTabs[#ui.dock.hiddenRoomTabs]==button)
 wm:LayoutRoomTabs(ui.dock,160,900,"frameWidth")
 assert(button:IsVisible() and mark:IsVisible() and mark:GetAlpha()==alpha and button:GetWidth()==width)
 button:GetScript("OnEnter")(button)
 assert(mark:GetAlpha()>alpha)
 button:GetScript("OnLeave")(button)
 assert(mark:IsVisible() and mark:GetAlpha()==alpha and button:GetWidth()==width)
 local enabled=Core.db.profile.chatTitleIcons
 Core.db.profile.chatTitleIcons=false
 layout()
 assert(not mark:IsShown() and button:GetWidth()==button.naturalWidth)
 Core.db.profile.chatTitleIcons=enabled
 layout()
 assert(mark:IsVisible() and button:GetWidth()==width)
 T:GetBoard():Remove("mira oak")
 T.tradeBoard=nil
 layout()
 assert(not button:IsShown() and not T.room)
end
local menu,fonts={},Core:GetModule("Fonts")
local create=fonts.CreateContextMenu
function fonts:CreateContextMenu(owner,build)
  build(owner,{CreateButton=function(_,label,click)
    assert(not menu[label],"duplicate room choice: "..label)
    menu[label]=click
  end})
end
local captureMenu=fonts.CreateContextMenu
local groups=Core.db.char.messageWorkspaces
do
 local original,dock=W:HubSettings().name,wm.roomShortcut:GetParent()
 local offsets=dock.nativeTabOffsets
 W:HubSettings().name="Ore"
 groups.group2.name="Whispers: Ore"
 dock.nativeTabOffsets={[{GetName=function()return "ChatFrame7" end,name="Ore"}]=1}
 wm:ShowRoomMenu(wm.roomShortcut)
 local label=wm:SizeWindow("group2").name
 assert(menu["Whispers: Ore  ·  Floating"] and label~="Whispers: Ore" and menu[label.."  ·  Closed"],
   "a docked name transferred the group's choice to the primary window")
 local slots,info=ui.state.windows,FCF_GetChatWindowInfo
 ui.state.windows={ChatFrame9={active=true,detachedLayout={},chatFrame={GetName=function()return "ChatFrame9" end}}}
 function FCF_GetChatWindowInfo(slot)
   if slot==9 then return "Whispers: Ore",nil,nil,nil,nil,nil,true end
   if info then return info(slot) end
 end
 assert(wm:SizeWindow("ChatFrame9").name=="Detached: Whispers: Ore",
   "a detached tab took the name of the primary Whispers shortcut")
 ui.state.windows,FCF_GetChatWindowInfo=slots,info
 menu={}
 groups.group2.name,W:HubSettings().name,dock.nativeTabOffsets="Market",original,offsets
end
do
 groups.group3={name="Market"}
 local options=Core.features.whispers.buildOptions().args.workspaces.args
 local function label(id) return options["workspace_"..id].name end
 local windows=wm:SizeWindows()
 assert(label("group2")=="Market" and label("group3")=="Market (2)","the second group could look like the first one from the dimming picker")
 assert(label("group2")==wm:SizeWindow("group2",windows).name and label("group3")==wm:SizeWindow("group3",windows).name)
 groups.group3=nil
end
groups.group3,groups.group4={name="Whispers"},{name="Trade"}
wm:ShowRoomMenu(wm.roomShortcut)
assert(menu["Whisper group: Whispers  ·  Closed"] and menu["Whisper group: Trade (2)  ·  Closed"])
-- A docked native tab can take an earlier sibling's exact caption. Leave
-- the second sibling at (2) rather than moving both suffixes by one.
do
 local choices=wm:WindowChoices({dock=true,used={["whisper group: trade"]=true}})
 local labels={}
 for _,g in ipairs(choices) do labels[g.id]=g.label end
 assert(labels.group1=="Whisper group: Trade (3)" and labels.group4=="Whisper group: Trade (2)",
   "docked native caption displaced an unrelated group")
end
do
 local old,info=ui.state.windows,FCF_GetChatWindowInfo
 ui.state.windows={ChatFrame9={active=true,detachedLayout={},chatFrame={GetName=function()return "ChatFrame9" end}}}
 local titles={[4]="Detached: Trade (2)",[5]="Trade",[6]="Trade",[7]="General"}
 for slot in pairs(titles) do
   local id="ChatFrame"..slot
   ui.state.windows[id]={active=true,detachedLayout={},chatFrame={GetName=function()return id end}}
 end
 function FCF_GetChatWindowInfo(slot)
   if titles[slot] then return titles[slot],nil,nil,nil,nil,nil,true end
   if slot==9 then return "MARKET",nil,nil,nil,nil,nil,true end
   if info then return info(slot) end
 end
 groups.group5,groups.group6={name="general"},{name="Whisper group: Trade"}
 groups.group7={name="tRaDe"}
 local windows=wm:SizeWindows()
 local function choice(id) return wm:SizeWindow(id,windows) end
 assert(choice("trade").name=="Trade" and choice("group1").name=="Whisper group: Trade",
   "Copy size to offers "..choice("trade").name.." and "..choice("group1").name)
 assert(choice("group1").token==groups.group1 and groups.group1.name=="Trade")
 assert(choice("group3").name=="Whisper group: Whispers" and choice("group4").name=="Whisper group: Trade (2)")
 assert(choice("group5").name=="Whisper group: general" and choice("group7").name=="Whisper group: tRaDe (3)")
 assert(choice("group6").name=="Whisper group: Trade (4)",choice("group6").name)
 -- The saved card keeps its name across detach. The arriving tab takes
 -- the qualified form, including its own original capitalization.
 assert(choice("group2").name=="Market" and choice("ChatFrame9").name=="Detached: MARKET")
 assert(choice("group2").token==groups.group2 and groups.group2.name=="Market")
 assert(Core.features.whispers.buildOptions().args.workspaces.args.workspace_group2.name==choice("group2").name)
 assert(choice("ChatFrame9").frame==ui.state.windows.ChatFrame9.chatFrame)
 assert(choice("ChatFrame5").name=="Detached: Trade",choice("ChatFrame5").name)
 assert(choice("ChatFrame6").name=="Detached: Trade (3)" and choice("ChatFrame7").name=="Detached: General")
 assert(choice("ChatFrame5").token==wm:SizeWindow("ChatFrame5").token)
 local used={}
 for _,win in ipairs(windows) do
   assert(not used[win.name:lower()],"duplicate window choice: "..win.name)
   used[win.name:lower()]=true
 end
 assert(windows[1].id=="main" and windows[2].id=="messages" and windows[3].id=="group5"
   and windows[#windows].id=="ChatFrame9")
 groups.group5,groups.group6,groups.group7=nil,nil,nil
 Core.db.char.messageWorkspaces={}
 assert(wm:SizeWindow("ChatFrame6").name=="Detached: Trade (3)")
 Core.db.char.messageWorkspaces=groups
 ui.state.windows,FCF_GetChatWindowInfo=old,info
 assert(wm:SizeWindow("group2").name=="Market")
end
groups.group3,groups.group4=nil,nil
menu={}
wm:ShowRoomMenu(wm.roomShortcut)
fonts.CreateContextMenu=create
local openTrade=menu["Trade  ·  Closed"]
local openGroup=menu["Whisper group: Trade  ·  Closed"]
assert(openTrade and openGroup and menu["Market  ·  Closed"] and not T.room and not T.tradeBoard)
combat=true
openTrade()
T:CloseRoom()
combat=false
wm.tabStateEvents:GetScript("OnEvent")(wm.tabStateEvents)
assert(not T.room,"cold menu reopened Trade after Close")
assert(ui.inputFrame==input and draft:GetText()=="held draft","passive Trade changed input")
openGroup()
local custom=W.workspaces.group1
assert(custom and wm.activeRoomTab==custom and custom:WorkspaceName()=="Trade" and not T.room)
openTrade()
assert(T.room and wm.activeRoomTab==T.room)
T:CloseRoom()
wm:SelectRoomTab(custom)
layout()
assert(custom.minimizedTab.roomLabel=="Trade","a lone group tab needs no qualifier")
local tab,addLine,tip=custom.minimizedTab,GameTooltip.AddLine
function GameTooltip:AddLine(line) tip=tip or line end
tab:GetScript("OnEnter")(tab)
assert(tip=="Trade")
tip=nil
local seller=T:GetBoard():Observe("Ella Lake","a","WTS ore 10g",GetTime())
layout()
local shortcut=wm.roomLaunchers.trade
assert(shortcut and shortcut:IsShown())
assert(shortcut.roomMark:IsVisible() and shortcut.roomMark.roomGlyph=="trade" and
  custom.minimizedTab.roomMark.roomGlyph=="whispers","a renamed group must keep its own symbol")
local function closedInk()return shortcut:GetFontString().textColor[1]*shortcut:GetFontString():GetAlpha() end
assert(closedInk()>=.40 and closedInk()<.49,"closed Trade tab should be clearly dimmer than a background tab")
shortcut:GetScript("OnEnter")(shortcut)
assert(closedInk()>.75,"closed Trade tab hover should still be clearly actionable")
shortcut:GetScript("OnLeave")(shortcut)
assert(custom.minimizedTab.roomLabel=="Whisper group: Trade")
assert(tip==tab.roomLabel,"hover stayed on the old group name when Trade appeared")
tab:GetScript("OnLeave")(tab)
tip=nil
tab:GetScript("OnEnter")(tab)
assert(tip==tab.roomLabel,"truncated group tab lacks its full qualified title")
tab:GetScript("OnLeave")(tab)
GameTooltip.AddLine=addLine
shortcut:GetScript("OnClick")(shortcut,"LeftButton")
local h=T.room
assert(h.inMain and wm.activeRoomTab==h and T:IsTradeOpen() and T.tradeView and T.tradeView.rows[1].seller==seller)
local marker=T.tradeView.rows[1].arrivalTimer
assert(marker and marker.due==seller.posts[1].first+30 and not T.tradeView.rows[1]:GetScript("OnUpdate"),
 "Opening Trade should show the remaining fresh cue without replaying the pulse")
assert(not T.frame and not T.panel and not h.hubActionButtons.Roster and h.unreadBadge and not h.unreadBadge:GetFontString():IsShown())
menu={}
wm:AddMountedRoomActions({CreateButton=function(_,name,run)menu[name]=run end},h)
assert(menu["Last 5 minutes"] and T:TradeAgeLimit()==900)
menu["Last 5 minutes"]()
assert(T:TradeAgeLimit()==300,"missing mounted Trade filter")
T:ToggleTradeAge()
do
 local v=T.tradeView
 assert(T:ToggleWatchedItem(19))
 local function watch(price)
   local s,p,k=T:GetBoard():Observe("Mira Oak","Player-1-42","WTS |Hitem:19|h[Amber]|h "..price.."g",GetTime())
   T:ObserveTradeWatch(s,p,k)
   T:TradeBoardChanged(s,p,k)
 end
 watch(2)
 watch(3)
 layout()
 assert(T:HasTradeMatches() and h.minimizedTab.watchStar:IsVisible() and h.minimizedTab.unreadCount==0)
 assert(h.minimizedTab.reserve>=12,"no room beside Trade label")
 local scans,check=0,T.HasTradeMatches
 function T:HasTradeMatches() scans=scans+1;return check(self) end
 v.filters.watched:GetScript("OnClick")(v.filters.watched)
 T.HasTradeMatches=check
 assert(scans==1,"visible watch matches should clear in one scan, got "..scans)
 assert(marker.cancelled,"Reused result retained an earlier timer")
 assert(#v.list==1 and not T:HasTradeMatches() and not h.minimizedTab.watchStar:IsShown(),"unseen older offer stuck on same seller")
 watch(3)
 assert(not T:HasTradeMatches(),"repeat lit Trade")
 v.filters.all:GetScript("OnClick")(v.filters.all)
 watch(4)
 assert(h.minimizedTab.watchStar:IsShown())
 local indicator=Core.db.profile.chatSelectionIndicator
 Core.db.profile.chatSelectionIndicator=false
 wm:PopOutRoomTab(h)
 assert(h.hubChrome.watchStar:IsVisible() and h.hubMark.roomGlyph=="trade" and not h.hubChrome.selectionLine)
 T:ToggleWatchedItem(19)
 assert(not h.hubChrome.watchStar:IsShown())
 Core.db.profile.chatSelectionIndicator=indicator
 T:GetBoard():Remove("mira oak")
 wm:SelectRoomTab(h)
end
local search,header= nil,wm.CreateNativeHeader
function wm:CreateNativeHeader(dock,opts)
 search=opts.searchAction
 opts.host.hubActionButtons={Maximize={},CollapseTop={},CollapseBottom={}}
end
local main=setmetatable({moverFrame={CreateStandardResizer=function()end},
 dock={ScheduleTabOrder=function()end},container=CreateFrame("Frame"),
 RefreshMainResizeGrips=function()end},{__index=ui})
main:InstallMainControls()
wm.CreateNativeHeader=header
assert(not T.tradeView.search:HasFocus())
search()
assert(T.tradeView.search:HasFocus(),"mounted Search did not select the Trade field")
T.tradeView.search:ClearFocus()
T:GetBoard():Remove(seller.key)
layout()
assert(h.minimizedTab:IsShown())
wm:LeaveRoomTab()
layout()
assert(h.minimizedTab:IsShown() and T:IsTradeOpen())
do
 local board=T:GetBoard()
 local function receive(text,guid)
   local s,p,k=board:Observe("Mira Oak",guid or "Player-1-42",text,GetTime())
   T:ObserveTradeWatch(s,p,k)
   T:TradeBoardChanged(s,p,k)
   return s
 end
 assert(T:ToggleWatchedItem(19))
 local amber="WTS |Hitem:19|h[Amber]|h "
 local unitGUID=UnitGUID
 UnitGUID=function() return "Player-1-41" end
 receive("WTS boxes","Player-1-41")
 assert((T.unread or 0)==0,"own advert counted as unread")
 local secret,previousSecret={},issecretvalue
 UnitGUID=function() return secret end
 issecretvalue=function(value) return value==secret end
 receive("WTS hidden identity","Player-1-42")
 assert((T.unread or 0)==0,"restricted local identity compared with seller")
 issecretvalue=previousSecret
 UnitGUID=function() return nil end
 receive("WTS ore 1g","Player-1-42")
 UnitGUID=function() return "" end
 receive("WTS ore 2g","Player-1-42")
 assert((T.unread or 0)==0,"unknown local identity counted as a distinct sender")
 UnitGUID=unitGUID
 local s=receive(amber.."2g")
 receive(amber.."2g")
 receive("thanks")
 receive(amber.."3g")
 layout()
 assert(T.unread==2 and h.minimizedTab.unreadCount==2,"background Trade counts only fresh offers")
 assert(h.minimizedTab.watchStar:IsVisible(),"missing simultaneous watch and unread")
 local tab=h.minimizedTab
 assert(tab.reserve>=tab.badge:GetWidth()+tab.watchStar:GetWidth())
 assert(select(4,tab.watchStar:GetPoint())+tab.badge:GetWidth()<=select(4,tab.badge:GetPoint()),"watch overlaps count")
 board:SetHidden(s.key,true)
 receive(amber.."4g")
 assert(T.unread==0,"hidden seller left unread")
 board:SetHidden(s.key,false)
 for n=5,14 do receive(amber..n.."g") end
 assert(T.unread==8,"capacity eviction left stale unread")
 receive("WTS ore 3g","Player-1-43")
 assert(T.unread==1,"replaced seller left stale unread")
 board:Prune(GetTime()+901)
 T:TradeBoardChanged()
 assert(T.unread==0,"expired posts left stale unread")
 receive(amber.."7g")
 assert(T:CanRecallUnread() and wm:CycleUnreadRooms() and wm.activeRoomTab==h)
 assert(T.unread==0 and T.watchSignal,"reading Trade should preserve the Watched signal")
 receive(amber.."8g")
 assert(T.unread==0,"foreground offer counted")
 T:ToggleWatchedItem(19)
 board:Remove(s.key)
end
wm:SelectRoomTab(h)
wm:PopOutRoomTab(h)
assert(h.hub:IsShown() and not h.tabMinimized and h.hubMark.roomGlyph=="trade")
assert(h.hub.chatOpacityState.id=="trade")
local function checkTradeHeader()
 local a=h.hubActionButtons
 local arrow=a.CollapseBottom
 assert(a.CollapseTop:IsShown() and arrow.points.RIGHT.x-a.CollapseTop.points.RIGHT.x==wm:HeaderButtonSize()+wm:HeaderButtonGap())
 assert(not a.Close:IsShown() and a.Minimize:IsShown() and arrow:IsShown(),"Trade must have collapse and minimize without X")
 assert(a.Minimize.points.RIGHT.x-arrow.points.RIGHT.x==wm:HeaderButtonSize()+wm:HeaderButtonGap() and
   a.CollapseTop.points.RIGHT.x>a.Windows.points.RIGHT.x,"wrong Trade header order")
end
checkTradeHeader()
local function leaveCombat()
 combat=false
 wm.tabStateEvents:GetScript("OnEvent")(wm.tabStateEvents,"PLAYER_REGEN_ENABLED")
 local button=T.tradeView
 if button:IsEventRegistered("PLAYER_REGEN_ENABLED") then button:GetScript("OnEvent")(button,"PLAYER_REGEN_ENABLED")end
end
do
 local profile=Core.db.profile
 local old={windowMinWidth=280,windowMinHeight=160,bodyPadding=32,memberListFontSize=24,windowTitleFontSize=18,messageFontSize=13}
 for key,value in pairs(old)do profile[key],old[key]=value,profile[key] or false end
 local width,height=h.hub:GetWidth(),h.hub:GetHeight()
 T:GetBoard():Observe("Ella Lake","a","WTS ore 10g",GetTime())
 h.hub:SetSize(280,160);h:LayoutHub()
 checkTradeHeader()
 local v=T.tradeView
 assert(v.scroll:GetHeight()>=v.rowHeight and v.rows[1].seller.name=="Ella Lake")
 combat=true
 v.rows[1].count:GetScript("OnClick")(v.rows[1].count,"LeftButton")
 assert(v.posts[1].whisper.disabled and v.scroll:GetHeight()>=v.size+v.metaSize+15)
 leaveCombat()
 assert(not v.posts[1].whisper.disabled,"Whisper still unavailable after leaving combat on an expanded offer")
 v.rows[1].count:GetScript("OnClick")(v.rows[1].count,"LeftButton")
 T:GetBoard():Remove(seller.key)
 for key,value in pairs(old) do profile[key]=value or nil end
 h.hub:SetSize(width,height);h:LayoutHub()
end
local minimize=h.hubActionButtons.Minimize
combat=true
T:Open()
assert(wm:CanUseAction(minimize))
minimize.windowCommand()
leaveCombat()
assert(h.tabMinimized and not h.inMain and h.minimized and not h.hub:IsShown(),
 "deferred Trade Open overrode later Minimize")
wm:SetTabMinimized(h,false)
combat=true
minimize.windowCommand()
T:Open()
leaveCombat()
assert(not h.tabMinimized and not h.inMain and h.hub:IsShown(),
 "deferred Minimize redirected later floating Open")
combat=true
wm:SelectRoomTab(G.room)
minimize.windowCommand()
leaveCombat()
assert(wm.activeRoomTab==G.room and h.tabMinimized and not h.inMain,
 "Trade Minimize canceled a different room's pending selection")
wm:PopOutRoomTab(G.room)
wm:SetTabMinimized(h,false)
h.hubActionButtons.Search.windowCommand()
assert(T.tradeView.search:HasFocus())
local registry={}
EllesmereUI={RegisterUnlockElements=function(_,list)
 for _,element in ipairs(list)do registry[element.key]=element end
end,UnregisterUnlockElement=function(_,key)registry[key]=nil end}
registerEditShortcut(EllesmereUI)
eui:RefreshEditElements()
local edit=assert(registry.Sunder_TradeChat)
assert(edit.getFrame()==h.hub)
local width=h.hub:GetWidth()
wm:SetWindowLocked("trade",true)
edit.setWidth("Sunder_TradeChat",width+100)
assert(h.hub:GetWidth()==width)
wm:SetWindowLocked("trade",false)
edit.setWidth("Sunder_TradeChat",width+100)
assert(h.hub:GetWidth()==width+100)
h.hub:SetSize(360,220)
h:SetMinimized(true,true)
assert(T:IsTradeOpen() and Core.db.char.tradeChat.minimized)
do
 local function offer(n)
   T:TradeBoardChanged(T:GetBoard():Observe("Ari Vale","Player-1-44","WTS ore "..n.."g",GetTime()))
 end
 local badge=h.unreadBadge
 local title
 function GameTooltip:AddLine(line)title=title or line end
 offer(1)
 badge:ShowPresenceTooltip()
 assert(badge:GetFontString():IsVisible() and badge:GetText()=="1" and title=="1 new offer",tostring(title))
 title=nil
 offer(2)
 badge:ShowPresenceTooltip()
 assert(badge:GetText()=="2" and title=="2 new offers",tostring(title))
 GameTooltip.AddLine=addLine
 T:CloseRoom()
 offer(3)
 layout()
 assert(not T:CanRecallUnread() and T.unread==0 and wm.roomLaunchers.trade.unreadCount==0)
 T:Open()
 assert(T.unread==0,"reopened Trade replayed existing offers")
 h:SetMinimized(true,true)
 offer(4)
 assert(T.unread==1)
end
h.hubActionButtons.Search.windowCommand()
assert(not h.minimized and T.tradeView.search:HasFocus() and T.unread==0)
assert(ui.inputFrame==h.hub and draft:GetText()=="held draft","explicit Trade selection must leave the native draft alone")
ui:HandleChatInputBinding(false)
assert(T.tradeView.search:HasFocus() and not T.tradeInputBar and draft:GetText()=="held draft")
T:CloseRoom()
assert(not ui.inputFrame and draft:GetText()=="held draft","closed Trade retained Enter or touched the draft")
assert(not T:IsTradeOpen() and not Core.db.char.tradeChat.open)
eui:RefreshEditElements()
assert(not registry.Sunder_TradeChat)
assert(not T.tradeView:IsVisible())
combat=true
T:Open()
T:CloseRoom()
combat=false
if wm.tabStateEvents then wm.tabStateEvents:GetScript("OnEvent")(wm.tabStateEvents) end
assert(not T:IsTradeOpen())
options.open.func()
assert(T:IsTradeOpen())
local saved=Core.db.char.tradeChat
assert(saved.open and not saved.board)
local actions={}
function actions:CreateButton(label,fn)self[label]=fn;return self end
wm:AddRoomMenuActions(actions,h)
local minimizeOld=assert(actions["Minimize to General"])
Core.db.profile=clone(Core.db.profile)
switchProfile()
minimizeOld()
assert(not T:IsTradeOpen(),"old-profile Minimize reopened Trade")
T:Open()
wm:AddRoomMenuActions(actions,h)
T:CloseRoom()
T:Open()
actions["Minimize to General"]()
assert(not h.tabMinimized,"stale menu changed a newly reopened board")
wm:AddRoomMenuActions(actions,h)
actions["Minimize to General"]()
assert(h.tabMinimized,"current menu cannot minimize")
do
 local profile=Core.db.profile
 local enabled,list=profile.messageBlacklistEnabled,profile.messageBlacklist
 T:TradeBoardChanged(T:GetBoard():Observe("Ari Vale","Player-1-44","WTS bags",GetTime()))
 T:TradeBoardChanged(T:GetBoard():Observe("Ari Vale","Player-1-44","WTS herbs",GetTime()))
 assert(T.unread==2)
 profile.messageBlacklistEnabled,profile.messageBlacklist=true,"herbs"
 T:RecheckTradeBlacklist()
 assert(T.unread==1,"blacklisted offer left unread")
 profile.messageBlacklistEnabled,profile.messageBlacklist=enabled,list
end
switchProfile()
assert(T.unread==0,"profile change retained unread")
assert(not T:IsTradeOpen() and not T.tradeBoard and T.tradeView.search:GetText()=="")
T:Open()
h:SetMinimized(true,true)
T:TradeBoardChanged(T:GetBoard():Observe("Ari Vale","Player-1-44","WTS bags",GetTime()))
assert(T.unread==1)
options.enabled.set(nil,false)
assert(not T.tradeBoard and T.unread==0)
assert(not T:IsTradeOpen() and not h.hub:IsShown())

-- A literal prefix and ordinal can also be generated for another group.
-- Open the last sibling first, while its earlier siblings lack visible tabs.
groups.group1.name="Other"
local function group(name)
 return {name=name,hubWidth=580,hubHeight=350,hubPoint="CENTER",hubX=0,hubY=0}
end
groups.group3,groups.group4,groups.group5=group("Trade"),group("Trade (2)"),group("Whisper group: Trade")
options.enabled.set(nil,true)
T:Open()
wm:SelectRoomTab(T.room)
layout()
fonts.CreateContextMenu=captureMenu
local whisperOptions=Core.features.whispers.buildOptions().args.workspaces.args
local visibility=Core:GetModule("Config").Pages.opacity().args.windows.values()
local windows=wm:SizeWindows()
local tabNames={}
for _,id in ipairs({"group5","group4","group3"}) do
 local name=wm:SizeWindow(id,windows).name
 assert(name==visibility["workspace:"..id] and name==whisperOptions["workspace_"..id].name,
   "a Whisper group lost its prefix in another view: "..name.." vs "..visibility["workspace:"..id])
 menu={}
 wm:ShowRoomMenu(wm.roomShortcut)
 local open=assert(menu[name.."  ·  Closed"],"missing bubbles choice "..name)
 open()
 layout()
 local host=W.workspaces[id]
 assert(host and wm.activeRoomTab==host,"bubbles opened another group for "..name)
 for _,other in ipairs({"group3","group4","group5"}) do
  assert(other==id or visibility["workspace:"..other]:lower()~=name:lower(),
    "Visibility assigns "..name.." to "..other.." but bubbles opens "..id)
  assert(other==id or whisperOptions["workspace_"..other].name:lower()~=name:lower(),
    "Whispers assigns "..name.." to "..other.." but bubbles opens "..id)
 end
 local active=host.minimizedTab
 assert(active:IsShown() and active.roomID==id and active.roomLabel)
 tabNames[id]=active.roomLabel
end
for id,caption in pairs(tabNames) do
 local name=wm:SizeWindow(id,windows).name
 assert(caption==name,
   "tab for "..name.." shows "..caption)
end
fonts.CreateContextMenu=create
T:CloseRoom()
""")


# Fresh controller sessions restore only a previously opened shell.
for mode in ("tab", "collapsed", "floating", "clickFirst", "restoreFirst", "close", "disable", "profile"):
    lua.execute("T={};Core.db.profile.tradeChat.enabled=true")
    for name in ("TradeChannel", "TradeChat", "TradeInput", "TradeTools", "TradeGuild", "TradeArrival", "TradeActions", "TradeView"):
        lua.execute(root.joinpath('Modules', name+'.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute("""
    local mode=...
    local wm=Core.Components.WindowManager
    combat=mode~="tab" and mode~="collapsed" and mode~="floating"
    local scenario=mode
    if combat then mode="tab" end
    Core.db.char.tradeChat={open=true,tabMinimized=mode=="tab",minimized=mode=="collapsed",
      roomGeometry={hubWidth=570,hubHeight=270,hubPoint="CENTER",hubX=20,hubY=8,minimizeEdge="TOP"}}
    T:OnEnable()
    if combat then
      assert(not T.room,"Trade created a shell in combat")
      local restore=assert(T.restoreEvents)
      local other=assert(wm.activeRoomTab==W.workspaces.group3 and W.workspaces.group4 or W.workspaces.group3)
      local previous=wm.activeRoomTab
      wm:SelectRoomTab(other)
      assert(wm.pendingRoomAction and wm.pendingRoomAction.host==other)
      if scenario=="close" then T:CloseRoom()
      elseif scenario=="disable" then T:OnDisable()
      elseif scenario=="profile" then Core.db.profile=clone(Core.db.profile);switchProfile() end
      combat=false
      local events=wm.tabStateEvents
      local function click()events:GetScript("OnEvent")(events,"PLAYER_REGEN_ENABLED")end
      if scenario~="restoreFirst" then click() end
      if restore.events.PLAYER_REGEN_ENABLED then
        restore:GetScript("OnEvent")(restore,"PLAYER_REGEN_ENABLED")
      end
      if scenario=="restoreFirst" then click() end
      assert(not restore.events.PLAYER_REGEN_ENABLED and not restore:GetScript("OnEvent"),
        "Trade kept its startup listener")
      local expected=scenario=="profile" and previous or other
      assert(wm.activeRoomTab==expected,"wrong foreground room after "..scenario)
      if scenario~="clickFirst" and scenario~="restoreFirst" then
        assert(not T.room and not T:IsTradeOpen(),"stale restore after "..scenario)
        return
      end
      assert(T:IsTradeOpen(),"a deferred click cancelled Trade startup")
    end
    local h=T.room
    assert(T:IsTradeOpen() and h and not T.frame)
    assert(h.hub:IsShown()==(mode~="tab"))
    assert((not not h.tabMinimized)==(mode=="tab"))
    assert(h.minimized==(mode~="floating"))
    assert(h:HubSettings().hubWidth==570 and h:HubSettings().hubHeight==270)
    T:CloseRoom()
    """, mode)
