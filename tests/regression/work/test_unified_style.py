exec(open('work/test_window_persistence.py',encoding='utf-8').read())
lua.execute('''
local methods=getmetatable(UIParent).__index
function methods:SetFontObject(font) self.usedFont=font end
function methods:SetWordWrap(value) self.wrap=value end
function methods:SetColorTexture(r,g,b,a) self.rgba={r,g,b,a} end
Core.Components.PaintGradientTexture=function(texture,color,opacity,fade)
 texture.paint={r=color.r,g=color.g,b=color.b,a=opacity,fade=fade}
 texture:SetColorTexture(color.r,color.g,color.b,opacity)
end
function Core:GetThemeColor(key)
 if key=="tabMessageSeparatorColor" then return {r=.2,g=.4,b=.6,a=0} end
 return {r=.2,g=.4,b=.6,a=1}
end
Core.db.profile.tabFontSize=11;Core.db.profile.chatTitleIconSize=12
Core.db.profile.textLeftPadding=4
Core.db.profile.chatBackgroundColor={r=.1,g=.2,b=.3,a=.25}
Core.db.profile.headerBackgroundColor={r=.2,g=.3,b=.4,a=.35}
Core.db.profile.chatTitleIconOpacity=.4
-- A newly introduced setting applies by default to existing profiles without discarding custom values.
cfg.hubMatchChat=nil;cfg.singleRowHeader=true;cfg.headerFontSize=22;cfg.hubBorderOpacity=.8;cfg.hubBackgroundOpacity=.9
assert(W:UsesChatAppearance())
local profile=Core.db.profile
local apply=fontAdapter.ApplyLabel
function fontAdapter:ApplyLabel(label,size,role)
 label.testRole=role
 apply(self,label,size,role)
end
profile.messageFontSize=16
W:StartPreview();W:RefreshHubStyle()
assert(W:HeaderHeight()==28 and W:ConversationTabHeight()==22)
local function expect(label,size,role)
 assert(select(2,label:GetFont())==size and label.testRole==role,role.." followed a hidden or stale font")
end
local function expectPreview(title)
 expect(W.hubTitle,title,"windowTitleFont")
 expect(W.previewNavigation.all:GetFontString(),title,"windowTitleFont")
 expect(W.previewTabs[1]:GetFontString(),title,"windowTitleFont")
 expect(W.previewTabs[1].unread,title,"windowTitleFont")
end
expectPreview(16)
profile.windowTitleFontSize=11;profile.memberListFontSize=23
W:RefreshHubStyle();expectPreview(11)
profile.windowTitleFontSize=100;profile.memberListFontSize=100
W:RefreshHubStyle();expectPreview(18)
profile.windowTitleFontSize=0;profile.memberListFontSize=0;profile.messageFontSize=6
W:RefreshHubStyle();expectPreview(8)
profile.messageFontSize=13
W:RefreshHubStyle();expectPreview(13)
fontAdapter.ApplyLabel=apply
assert(W.roomStructure.header.rgba[4]==.35)
assert(W.roomStructure.fade.paint.a==.25 and W.roomStructure.fade.paint.fade)
assert(W.tabStripBackground.paint.a==0)
assert(W.roomStructure.bodyFrame.points.TOPLEFT.y==-28)
assert(W.hubRule.paint.a==0)
for _,line in ipairs(W.hubBorders) do assert(line.rgba[4]==0) end
assert(W.previewTabs[1]:GetFontString().wrap==false)
assert(W.previewTabs[1].selection.rgba[4]==0 and W.previewTabs[1].underline:GetHeight()==1)
assert(W.previewNavigation.all:GetHeight()==22 and not W.previewNavigation.all.icon)
local arrow=W.hubActionButtons.CollapseTop
assert(not W.hubActionButtons.Close:IsShown() and arrow:IsShown() and W.hubActionButtons.CollapseBottom:IsShown())
assert(arrow.plate.rgba[4]==0 and arrow.icon:GetAlpha()>=.8 and Core.db.profile.chatTitleIconOpacity==.4)
assert(arrow:GetHeight()==24 and arrow.points.RIGHT.y==0)
assert(not W.hubGrip and W.hubTitle.justifyV=="MIDDLE")
assert(W.previewNavigation.all.points.LEFT.x < W.hubTitle.points.LEFT.x)
W:SetMinimized(true,true);assert(W.hub:GetHeight()==28)
W:SetMinimized(false,true)
W:ClearPreviewData()
-- Grouped native frames supply their own scrolling background; the shell stays transparent behind them.
W.hubTabs[bob]=W.hubTabs[bob] or CreateFrame("Button",nil,W.tabChild);W.selected=bob
W:ApplyHubAppearance();assert(W.hubBackground.paint.a==0)
local f=W:GetWorkspace("group2");f:OpenMessages();f:RefreshHubStyle()
assert(f.roomStructure.header.rgba[4]==.35)
assert(f.roomStructure.bodyFrame.points.TOPLEFT.x==0)
-- Shared changes update geometry; custom overrides remain available and unchanged.
local oldDockFont,oldTab=_G.SunderChatDockFont,_G.ChatFrame1Tab
local largeFont=CreateFrame("Frame"):CreateFontString();largeFont:SetFont("Fonts/FRIZQT__.TTF",32,"")
_G.SunderChatDockFont,_G.ChatFrame1Tab=largeFont,{Text=largeFont}
profile.tabFontSize=32;profile.messageFontSize=32;W:RefreshHubStyle()
assert(W:HeaderHeight()==28 and W:ConversationTabHeight()==22)
assert(select(2,W.hubTitle:GetFont())==18 and select(2,W.conversationNavigation.all:GetFontString():GetFont())==18)
local bodyLabel=CreateFrame("Frame"):CreateFontString();W:WorkspaceFont(bodyLabel,32)
assert(select(2,bodyLabel:GetFont())==32 and Core.db.profile.tabFontSize==32)
_G.SunderChatDockFont,_G.ChatFrame1Tab=oldDockFont,oldTab
cfg.hubMatchChat=false;W:RefreshHubStyle()
assert(select(2,W.hubTitle:GetFont())==18 and cfg.headerFontSize==22)
profile.messageFontSize=nil
assert(W:HeaderHeight()==28 and W.roomStructure.fade.paint.a==.9 and W.roomStructure.edges[1].rgba[4]==.8)
assert(cfg.headerFontSize==22 and cfg.hubBorderOpacity==.8)
''')
print('Unified style passed: compact inherited typography/icons, shared opacity and fades, shared flush header, borderless tabs/navigation, no doubled native background, Favorites, collapse geometry, live shared changes and reversible custom styling.')

lua.execute("""
local selected=W.selected
W.selected=nil;W:RefreshConversationEmptyState()
assert(W.hubEmpty:IsShown() and W.hubEmpty.wrap and W.hubEmpty:GetWidth()<=W.hub:GetWidth()-2*W:BodyPadding(),
 "empty message has no usable wrapping width")
local align,relative,edge,_,space=W.hubEmptyIcon:GetPoint()
assert(align=="BOTTOM" and relative==W.hubEmpty and edge=="TOP" and space>=5,
 "the empty icon can overlap the first line after wrapping")
local height,measure=W.hubContent.GetHeight,W.hubEmpty.GetStringHeight
W.hubContent.GetHeight=function()return 141 end
W.hubEmpty.GetStringHeight=function()return 105 end
W:RefreshConversationEmptyState()
assert(not W.hubEmptyIcon:IsShown() and W.hubEmpty:IsShown(),"short Whispers icon intruded on the filter rule")
-- A list transcript starts behind the header. Only 141 of 169 units are visible.
local list,bodyLeft=W.IsConversationList,W.ConversationBodyLeft
W.IsConversationList=function()return true end
W.ConversationBodyLeft=function()return 105 end
W.hubContent.GetHeight=function()return 141+W:HeaderHeight() end
W.hubEmpty.GetStringHeight=function()return 76 end
W:RefreshConversationEmptyState()
assert(not W.hubEmptyIcon:IsShown(),"empty-state clearance counted the covered header as usable space")
local _,_,_,_,offset=W.hubEmpty:GetPoint()
assert(offset==-W:HeaderHeight()/2,"compact empty copy was not centered below the filters")
W.hubContent.GetHeight=function()return 250 end
W:RefreshConversationEmptyState()
assert(W.hubEmptyIcon:IsShown(),"empty mark did not return after expansion")
W.hubContent.GetHeight,W.hubEmpty.GetStringHeight=height,measure
W.IsConversationList,W.ConversationBodyLeft=list,bodyLeft

W.selected=selected;W:RefreshConversationEmptyState()
local previous=cfg.previewConversations
cfg.previewConversations=20;W:StartPreview()
W:ShowConversationPicker(true,W.previewNavigation.all)
local picker=W.conversationPicker
do
 local p=Core.db.profile
 p.windowTitleFontSize=11;p.memberListFontSize=17
 W:RefreshHubStyle()
 assert(select(2,picker.title:GetFont())==11 and select(2,picker.rows[1]:GetFontString():GetFont())==17,
   "open conversation picker inherited the native tab instead of the title and name choices")
 p.windowTitleFontSize=0;p.memberListFontSize=0;W:RefreshHubStyle()
end
picker:GetScript("OnMouseWheel")(picker,-1)
local first=picker.rows[1].entry
assert(first and first.value~=picker.matches[1].value)
picker.search:GetScript("OnEnterPressed")(picker.search)
assert(not picker:IsShown() and W.previewConversations[W.previewSelected]==first.value,"Enter selected a hidden result")
W:ShowConversationPicker(true,W.previewNavigation.all)
picker.search:SetText("Dorian");picker.search:GetScript("OnTextChanged")(picker.search)
assert(#picker.matches==1 and not picker.status:GetText():lower():find("scroll",1,true),"single result advertised more pages")
assert(picker.rows[1]:GetFontString().wrap==false,"large picker labels can overlap another result")
picker.search:SetText("absent");picker.search:GetScript("OnTextChanged")(picker.search)
picker.search:GetScript("OnEnterPressed")(picker.search)
assert(picker:IsShown() and not picker.rows[1]:IsShown(),"empty search activated a previous result")
picker:Hide();W:StopPreview();cfg.previewConversations=previous
""")
print("Whispers empty-state wrapping, picker Enter after wheel scroll, single match and zero results passed.")

lua.execute("""
local wm=Core.Components.WindowManager
local tab=CreateFrame("Button",nil,UIParent)
local title,badge=tab:GetFontString(),tab:CreateFontString()
local motion=Core.GetChatMotion
for _,mode in ipairs({"off","reduced"}) do
 Core.GetChatMotion=function()return mode end
 local width=wm:UpdateUnreadBadge(badge,4,13,true,tab)
 local glow=badge.unreadGlow
 local ordinary=glow:GetAlpha()
 local side,height,tint=glow.points.RIGHT.x,glow:GetHeight(),glow.tint[1]
 assert(wm:StyleUnreadTab(badge,title))
 assert(glow:GetAlpha()>=.4 and glow:GetAlpha()>ordinary and glow.tint[1]>glow.tint[2],
  "steady unread tab lacks a warm halo behind the number")
 assert(glow.points.RIGHT.x<=4 and glow.points.LEFT.x==-glow.points.RIGHT.x and glow:GetHeight()<=22
   and glow.tint[1]<=.65,"tab light spills onto the mark or overpowers the gold number")
 assert(glow.points.LEFT.relative==badge and glow.points.RIGHT.relative==badge and
  badge:GetAlpha()==1 and badge:GetWidth()==width and not badge.unreadPulse)
 wm:UpdateUnreadBadge(badge,12,13,true,tab)
 wm:StyleUnreadTab(badge,title)
 assert(badge.unreadGlow==glow and badge:GetText()=="12" and glow:IsVisible())
 wm:StyleUnreadText(badge,0)
 assert(not wm:StyleUnreadTab(badge,title) and not glow:IsShown() and glow:GetAlpha()==ordinary,
  "read or recycled tab kept its halo")
 assert(glow.points.RIGHT.x==side and glow:GetHeight()==height and glow.tint[1]==tint,
   "reusing a tab changed the ordinary arrival light")
end
Core.GetChatMotion=motion
tab:Hide()
""")
