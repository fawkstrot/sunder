"""Trade borrows shared chrome and a General tab without a native receiver."""
from work.guild_fixture import lua, root

lua.execute("""
T={}
local modules={TextProcessing={},ChatCopy={}}
local get=Core.GetModule
function Core:GetModule(name,...)
 if name=="TradeChat" then return T end
 return modules[name] or get(self,name,...)
end
function FCF_OpenNewWindow()error("Trade allocated a native chat slot")end
function RegionalUniqueNamesEnabled()return true end
local callbacks={}
function Core.db.RegisterCallback(owner,name,fn)callbacks[name]=function()fn(owner)end end
function switchProfile()callbacks.OnProfileChanged()end
local m=getmetatable(UIParent).__index
function m:SetFocus()self.focus=true end
""")
for name in ("Whitelist", "Modules/TradeBoard", "Modules/TradeChannel", "Modules/TradeChat", "Modules/TextProcessing", "Modules/TradeView"):
    lua.execute(root.joinpath(name+'.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
exec(open('work/edit_settings_fixture.py',encoding='utf-8').read())
lua.execute("""
local wm=Core.Components.WindowManager
assert(wm.chatRooms.trade==T,"missing slot-free Trade room")
Core.db.profile.tradeChat=clone(Core.defaults.profile.tradeChat)
local options=Core.features.tradeChat.buildOptions().args
T:OnEnable()
assert(filters.CHAT_MSG_CHANNEL and not T.room and not T:IsTradeOpen() and options.moveToTrade.get())
do
 local char=Core.db.char
 local group={name="Market",hubWidth=435,hubHeight=240}
 local existing={name="Trade",hubWidth=580,hubHeight=350}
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
local menu,fonts={},Core:GetModule("Fonts")
local create=fonts.CreateContextMenu
function fonts:CreateContextMenu(owner,build)
  build(owner,{CreateButton=function(_,label,click)
    if label:find("Trade") and not menu.open then menu.open=click end
  end})
end
wm:ShowRoomMenu(wm.roomShortcut)
fonts.CreateContextMenu=create
assert(menu.open and not T.room and not T.tradeBoard)
combat=true
menu.open()
T:CloseRoom()
combat=false
wm.tabStateEvents:GetScript("OnEvent")(wm.tabStateEvents)
assert(not T.room,"cold menu reopened Trade after Close")
local seller=T:GetBoard():Observe("Ella Lake","a","WTS ore 10g",GetTime())
layout()
local shortcut=wm.roomLaunchers.trade
assert(shortcut and shortcut:IsShown())
shortcut:GetScript("OnClick")(shortcut,"LeftButton")
local h=T.room
assert(h.inMain and wm.activeRoomTab==h and T:IsTradeOpen() and T.tradeView and T.tradeView.rows[1].seller==seller)
assert(not T.frame and not T.panel and not h.hubActionButtons.Roster and not h.unreadBadge)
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
wm:SelectRoomTab(h)
wm:PopOutRoomTab(h)
assert(h.hub:IsShown() and not h.tabMinimized and h.hubMark.roomGlyph=="trade")
assert(h.hub.chatOpacityState.id=="trade")
local function leaveCombat()
 combat=false
 wm.tabStateEvents:GetScript("OnEvent")(wm.tabStateEvents,"PLAYER_REGEN_ENABLED")
 local button=T.tradeView.whisper
 if button:IsEventRegistered("PLAYER_REGEN_ENABLED") then button:GetScript("OnEvent")(button,"PLAYER_REGEN_ENABLED")end
end
do
 local profile=Core.db.profile
 local old={windowMinWidth=280,windowMinHeight=160,bodyPadding=32,memberListFontSize=24,windowTitleFontSize=18,messageFontSize=13}
 for key,value in pairs(old)do profile[key],old[key]=value,profile[key] or false end
 local width,height=h.hub:GetWidth(),h.hub:GetHeight()
 T:GetBoard():Observe("Ella Lake","a","WTS ore 10g",GetTime())
 h.hub:SetSize(280,160);h:LayoutHub()
 local v=T.tradeView
 assert(v.scroll:GetHeight()>=v.rowHeight and v.rows[1].seller.name=="Ella Lake")
 combat=true
 v.rows[1]:GetScript("OnClick")(v.rows[1],"LeftButton")
 assert(v.whisper.disabled and v.scroll:GetHeight()>=v.size+v.metaSize+15)
 leaveCombat()
 assert(not v.whisper.disabled,"Whisper still unavailable after leaving combat on a seller card")
 v.back:GetScript("OnClick")(v.back)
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
h.hubActionButtons.Search.windowCommand()
assert(not h.minimized and T.tradeView.search:HasFocus())
assert(ui.inputFrame==input and draft:GetText()=="held draft")
T:CloseRoom()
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
switchProfile()
assert(not T:IsTradeOpen() and not T.tradeBoard and T.tradeView.search:GetText()=="")
T:Open()
T:GetBoard()
options.enabled.set(nil,false)
assert(not T.tradeBoard)
assert(not T:IsTradeOpen() and not h.hub:IsShown())
""")


# Fresh controller sessions restore only a previously opened shell.
for mode in ("tab", "collapsed", "floating"):
    lua.execute("T={};Core.db.profile.tradeChat.enabled=true")
    for name in ("TradeChannel", "TradeChat", "TradeView"):
        lua.execute(root.joinpath('Modules', name+'.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute("""
    local mode=...
    Core.db.char.tradeChat={open=true,tabMinimized=mode=="tab",minimized=mode=="collapsed",
      roomGeometry={hubWidth=570,hubHeight=270,hubPoint="CENTER",hubX=20,hubY=8,minimizeEdge="TOP"}}
    T:OnEnable()
    local h=T.room
    assert(T:IsTradeOpen() and h and not T.frame)
    assert(h.hub:IsShown()==(mode~="tab"))
    assert((not not h.tabMinimized)==(mode=="tab"))
    assert(h.minimized==(mode~="floating"))
    assert(h:HubSettings().hubWidth==570 and h:HubSettings().hubHeight==270)
    T:CloseRoom()
    """, mode)
