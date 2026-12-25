exec(open('work/test_conversation_polish.py',encoding='utf-8').read())
lua.execute('''
-- New default: one shared header surface, bounded navigation and no second row.
cfg.singleRowHeader=true; cfg.hubMatchChat=true
W:RefreshHubStyle()
assert(W:SingleRowHeader() and W:PreviewTop()==0)
assert(W:PreviewBodyTop()==W:HeaderHeight())
assert(W:ContentTop()==0 and W:ConversationTabHeight()==22)
assert(W.previewTabScroll.points.TOPLEFT.relative==W.hub)
assert(W.previewTabScroll.points.TOPLEFT.y==-3 and W.previewTabScroll.points.TOPRIGHT.y==-3)
assert(W.previewTabScroll.points.TOPRIGHT.x==-W.headerActionWidth)
assert(W.previewBody.points.TOPLEFT.y==-W:HeaderHeight()-W:BodyPadding())
assert(not W.hubActionButtons.Detach:IsShown() and W.hubActionButtons.Search:IsShown() and W.hubActionButtons.Search.disabled)
assert(W.hubActionButtons.Windows:IsShown() and W.hubActionButtons.CollapseTop:IsShown() and W.hubActionButtons.CollapseBottom:IsShown())
local width=W.hub:GetWidth()
W.hub:SetWidth(370);W:RefreshHubStyle()
local tabSpace=W.hub:GetWidth()-W.headerTitleEnd-W.headerActionWidth
assert(W.hub:GetWidth()<400 and tabSpace>=48,"compact inline header does not leave room for conversation tabs")
W.hub:SetWidth(width);W:RefreshHubStyle()
local active=W.previewConversations[W.previewSelected]
local last=W.previewConversations[#W.previewConversations]
W:PreviewAction('Pin',last)
assert(W.previewConversations[1]==last and last.pinned)
assert(W.previewConversations[W.previewSelected]==active)
for _,mode in ipairs({'name','unread','recent'}) do
 W:SortConversationTabs(mode)
 local unpinned=false
 for _,c in ipairs(W.previewConversations) do
  if not c.pinned then unpinned=true else assert(not unpinned,'sort moved pin behind unpinned') end
 end
end
W:ReorderConversation(last,31,true)
local pinCount=0;for _,c in ipairs(W.previewConversations) do if c.pinned then pinCount=pinCount+1 end end
assert(W.previewConversations[pinCount]==last)
local unpinned=W.previewConversations[pinCount+1]
W:ReorderConversation(unpinned,1,true)
assert(W.previewConversations[pinCount+1]==unpinned)
W:PreviewAction('Pin',last);assert(not last.pinned)
local host=W:GetWorkspace('sortTest')
local frame=conversation('ChatFramePinCheck','PinCheck-Realm')
W:OnWindowOpened(frame);W:MoveToWorkspace(frame,'sortTest')
local getModule=Core.GetModule
local opened
local search={ShowSearch=function(_,value)opened=value end,ShowAllSearch=function()opened="all"end}
function Core:GetModule(name,...)
 if name=="ChatCopy" then return search end
 return getModule(self,name,...)
end
local function click(button)button:GetScript("OnClick")(button,"LeftButton")end
click(W.hubActionButtons.Search);assert(not opened,"sample conversation reached real-message search")
local selected=host.selected
host.selected=frame
click(host.hubActionButtons.Search);assert(opened==frame,"Whispers search missed the selected native conversation")
host.selected=nil
click(host.hubActionButtons.Search);assert(opened=="all","empty Whispers search did not open all saved messages")
host.selected=selected;Core.GetModule=getModule
if W.records[frame].pinned then W:ToggleConversationPin(frame) end
W:ToggleConversationPin(frame)
assert(host.hubOrder[1]==frame and Core.db.char.messageTabOrders.sortTest[1]==W.records[frame].key)
host:SortConversationTabs('name');assert(W.records[host.hubOrder[1]].pinned)
host:ReorderConversation(frame,50,false);assert(W.records[host.hubOrder[1]].pinned)
-- Native and sample geometry can return to two rows without losing settings.
cfg.singleRowHeader=false;W:RefreshHubStyle()
assert(W:PreviewTop()==W:HeaderHeight())
local selected=W.previewTabs[W.previewSelected or 1]
local label=selected:GetFontString()
label:SetHeight(0)
W:StyleConversationTab(selected)
assert(label:GetHeight()==W:ConversationTabHeight(),"selected conversation tab has no visible label height")
assert(W.previewNavigation.all.points.LEFT.x<W.hubTitle.points.LEFT.x)
assert(not W.hubActionButtons.Detach:IsShown() and not W.hubActionButtons.Reply:IsShown() and W.hubActionButtons.Windows:IsShown(),"two-row mode must retain the shared compact window menu")
cfg.singleRowHeader=true;W:RefreshHubStyle()
''')
print('Pinned-first and single-row header checks passed: all sorts, drag boundaries, native persistence, sample identity, exact content insets, bounded controls and two-row fallback.')
