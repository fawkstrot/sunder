exec(open('work/test_tab_navigation.py', encoding='utf-8').read())
lua.execute('''
W:ClearPreviewData();cfg.enabled=true;cfg.keepMessagesOpen=true;cfg.visibility="always"
local group=W:GetWorkspace("group1")
local favorite=W:GetWorkspace("group2")
W:OpenMessages();favorite:OpenMessages()
W:MoveToWorkspace(bob,group.hostId);group:CloseMessages()
favorite:SetMinimized(true,true)
local states=Core.db.char.messageWindowStates
assert(states.messages.open and states.group2.open and states.group2.minimized)
assert(not states[group.hostId].open)
W:BeginMessageWindowRestore()
W.hub:Hide();group.hub:Show();favorite:SetMinimized(false,true)
assert(W.pendingWindowStates.messages.open and not W.pendingWindowStates[group.hostId].open)
W:RestoreMessageWindows()
assert(W.hub:IsShown() and favorite.hub:IsShown() and favorite.minimized)
assert(not group.hub:IsShown() and group.windowManuallyClosed)
W:Place(bob,"hub",false)
assert(not group.hub:IsShown(),"restoring a late conversation reopened a closed group")
group:OpenMessages();assert(states[group.hostId].open)
group:CloseMessages();assert(not states[group.hostId].open)
W:CloseMessages();W:BeginMessageWindowRestore();W.hub:Show();W:RestoreMessageWindows()
assert(not W.hub:IsShown(),"closed Messages reopened on restore")
local wm=Core.Components.WindowManager
assert(W.tabMinimized and wm.minimizedHosts[W] and not W.windowManuallyClosed,
 "previously closed Whispers did not return to General")
assert(states.messages.open and states.messages.tabMinimized and not W.inMain)
W:CloseMessages()
assert(not W.tabMinimized and not states.messages.open,"hard cleanup retained the tab")
cfg.mode="inline"
W:BeginMessageWindowRestore();W:RestoreMessageWindows()
assert(not W.tabMinimized and not W.hub:IsShown(),"inline Whispers created a room")
local dormant={open=true,minimized=true,tabMinimized=true}
states.messages=dormant
local width,height=cfg.hubWidth,cfg.hubHeight
W:BeginMessageWindowRestore();W:RestoreMessageWindows()
assert(not W.tabMinimized and not W.hub:IsShown(),"inline Whispers resurrected a saved tab")
assert(states.messages==dormant and cfg.hubWidth==width and cfg.hubHeight==height)
assert(favorite.hub:IsShown() and favorite.minimized and not group.hub:IsShown())
cfg.mode="hub"
for _,snapshot in ipairs({dormant,{open=false}}) do
 states.messages=snapshot
 W:BeginMessageWindowRestore();assert(W:OpenMessages());W:RestoreMessageWindows()
 assert(W.hub:IsShown() and not W.tabMinimized and not W.minimized and states.messages.open
  and not states.messages.tabMinimized,"startup undid explicit floating Open")
 W:CloseMessages()
end
local shows=0
W.hub:HookScript("OnShow",function() shows=shows+1 end)
W:BeginMessageWindowRestore();W:RestoreMessageWindows()
assert(W.tabMinimized and not W.hub:IsShown() and shows==0,"closed Whispers flashed on restore")
W:BeginMessageWindowRestore();W:RestoreMessageWindows()
assert(W.tabMinimized and not W.hub:IsShown() and shows==0,"saved tab flashed on restore")
W:BeginMessageWindowRestore();assert(wm:SelectRoomTab(W));W:RestoreMessageWindows()
assert(W.inMain and wm.activeRoomTab==W,"startup undid an early tab selection")
wm:LeaveRoomTab()
W:CloseMessages()
states.messages={open=true,minimized=false}
W:BeginMessageWindowRestore();wm:SetTabMinimized(W,true);W:RestoreMessageWindows()
assert(W.tabMinimized and not W.hub:IsShown() and not W.inMain,"startup undid manual minimize")
W:CloseMessages()
favorite:OpenMessages();local saved=states.group2
W.windowStateShutdown=true;favorite.hub:Hide();assert(states.group2==saved and saved.open)
W.windowStateShutdown=nil
cfg.enabled=false;W:BeginMessageWindowRestore();W:RestoreMessageWindows()
assert(states.group2.open,"disabled feature erased remembered open state")
assert(not W.tabMinimized and not states.messages.open,"disabled Whispers gained a tab")
cfg.enabled=true
cfg.keepMessagesOpen=false
states.messages=nil
W:BeginMessageWindowRestore();W:RestoreMessageWindows()
assert(not W.tabMinimized and not W.hub:IsShown(),"first upgrade ignored keep-open off")
cfg.keepMessagesOpen=true
Core.db.char.messageWindowStates.messages=nil
W:BeginMessageWindowRestore();W:RestoreMessageWindows();assert(W.hub:IsShown(),"first-upgrade keep-open migration failed")
''')
print('Window persistence passed: independent open/closed/minimized state, startup snapshot, late tab restoration, explicit close/open, shutdown protection, feature disable and first-upgrade fallback.')
