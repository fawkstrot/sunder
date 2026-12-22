exec(open('work/test_interactive_preview.py', encoding='utf-8').read())
lua.execute('''
local methods=getmetatable(UIParent).__index
function methods:SetAutoFocus() end
function methods:SetMaxLetters() end
function methods:SetFocus() self.focus=true end
function methods:ClearFocus() self.focus=false end
cfg.previewConversations=30;W:StartPreview();W.previewTabScroll:SetWidth(350)
W:RefreshConversationNavigation(true)
local nav=W.previewNavigation
assert(nav.total==30 and nav.hiddenUnread>0 and not nav.left and not nav.right)
assert(nav:GetWidth()==nav.all:GetWidth())
local wheel=W.previewTabScroll:GetScript("OnMouseWheel")
wheel(W.previewTabScroll,-1);assert(W.previewTabScroll:GetHorizontalScroll()==W:TabStep())
for i=1,40 do wheel(W.previewTabScroll,-1) end
assert(W.previewTabScroll:GetHorizontalScroll()==30*W:TabStep()-350)
W:SelectPreviewConversation(30);assert(W.previewSelected==30)
W:ShowConversationPicker(true,nav.all)
assert(#W.conversationPicker.matches==30 and W.conversationPicker.rows[9]:IsShown())
local picker=W.conversationPicker
local first=picker.rows[1]
local saved=first.entry.unread
first.entry.unread=147;W:RenderConversationPicker()
assert(first.badge and first.badge:GetText()=="99+" and first.badge:IsShown(),"picker count lost in text")
assert(first.badge.unreadGlow:IsShown() and not first.badge.unreadPulse,"opening picker replayed an alert")
local text=first:GetFontString()
assert(text.points.LEFT and text:GetWidth()+first.badge:GetWidth()+14<=first:GetWidth(),"picker did not reserve unread width")
local fitted=text:GetWidth()
first.entry.unread=0;W:RenderConversationPicker()
assert(not first.badge:IsShown() and not first.badge.unreadGlow:IsShown() and text:GetWidth()>fitted)
first.entry.unread=saved
picker.search:SetText("Dorian");W:RefreshConversationPicker()
assert(#picker.matches==1,"picker did not filter all 30 conversations")
local chosen=picker.matches[1];W:ChoosePickerConversation(chosen)
assert(W.previewConversations[W.previewSelected]==chosen.value and not picker:IsShown())
local left=(W.previewSelected-1)*W:TabStep()
assert(left>=W.previewTabScroll:GetHorizontalScroll() and left+W:TabWidth()<=W.previewTabScroll:GetHorizontalScroll()+350)
W:ShowConversationPicker(true,nav.all);picker.search:SetText("no such person");W:RefreshConversationPicker()
assert(#picker.matches==0 and not picker.rows[1]:IsShown())
picker.search:SetText("");W:RefreshConversationPicker();picker.offset=21;W:RefreshConversationPicker();assert(picker.rows[9].entry)
W.previewTabScroll:SetWidth(7000);W:RefreshConversationNavigation(true)
assert(W.previewTabScroll:GetHorizontalScroll()==0)
W:ClearPreviewData()
local native={}
for i=1,3 do
 local frame=conversation("PickerPeer"..i,"Native Person "..i)
 W:OnWindowOpened(frame);W:MoveToWorkspace(frame,"messages")
 native[i]=frame
end
drain()
W:SelectConversation(native[1],false)
W.tabScroll:SetWidth(220);W:RefreshConversationNavigation(false)
local entries=W:ConversationEntries(false)
assert(#entries>=3 and #entries==#W.hubOrder)
W.tabScroll:GetScript("OnMouseWheel")(W.tabScroll,-1);assert(W.tabScroll:GetHorizontalScroll()>0)
W:ShowConversationPicker(false,W.conversationNavigation.all)
picker.search:SetText("Native Person 3");W:RefreshConversationPicker()
assert(#picker.matches==1 and picker.matches[1].value==native[3])
W.records[native[3]].unread=5;W:UpdateBadges()
assert(first.badge:IsShown() and first.badge:GetText()=="5" and not first.badge.unreadPulse,"open picker kept a stale count")
W:MarkRead(native[3]);W:UpdateBadges();assert(not first.badge:IsShown())
W:ChoosePickerConversation(picker.matches[1])
assert(W.selected==native[3] and not picker:IsShown())
for _,frame in ipairs(native)do FCF_Close(frame)end
''')
print('Tab navigation passed: 30 conversations, wheel scrolling without page buttons, hidden unread, searchable full list, empty search, list scrolling, selection reveal and resize clamping for preview/native tabs.')

lua.execute("""
local create=CreateFrame
function CreateFrame(kind,...)
 local frame=create(kind,...)
 if kind=="Button" then
  local get,set=frame.GetFontString,frame.SetText
  function frame:GetFontString() if self.explicitText then return get(self) end end
  function frame:SetText(text) self.explicitText=text~="";return set(self,text) end
 end
 return frame
end
W.conversationPicker=nil
W:ShowConversationPicker(false,W.conversationNavigation.all)
assert(W.conversationPicker.status and #W.conversationPicker.rows==9)
W:StartPreview();assert(W.previewTabs[1].favoriteButton)
""")
print("Lazy button text initialization passed.")
