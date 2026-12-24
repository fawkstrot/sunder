"""Verify Guild drawer button labels retain a drawable area through reflow."""


def run(lua):
    lua.execute("""
local function check(button)
  local label=button:GetFontString()
  assert(label:GetText() and label:GetText()~="" and label:GetText()==button:GetText())
  local top,bottom=label.points.TOPLEFT,label.points.BOTTOMRIGHT
  assert(top and bottom,button:GetText().." needs vertical bounds")
  assert(top.relative==button and bottom.relative==button)
  assert(top.rpoint=="TOPLEFT" and bottom.rpoint=="BOTTOMRIGHT")
  local width=button:GetWidth()+bottom.x-top.x
  local height=button:GetHeight()+top.y-bottom.y
  assert(width>0 and width<=button:GetWidth() and height>0 and height<=button:GetHeight())
  local tail=button.counter or button.dot
  local gap=tail and tail:IsShown() and tail:GetWidth()+4 or 0
  assert(math.abs(top.x+bottom.x+gap)<.01 and top.y==-bottom.y and label.justifyV=="MIDDLE",button:GetText())
end
G.room.minimized=false
G.room.hub:Show()
G:ShowGuildInfo()
local p=G.infoDrawer
-- The fixture's horizontal justification setter is a no-op. Record the
-- caller's alignment after each font change, as a font can reset it.
local theme=Core:GetModule("Whispers")
local font=theme.WorkspaceFont
local alignment={}
for _,label in ipairs({p.title,p.body})do
  label.SetJustifyH=function(self,value)alignment[self]=value end
end
function theme:WorkspaceFont(label,...)
  alignment[label]=nil
  return font(self,label,...)
end
local member={name="Synthetic",guildKey=G.currentGuild,key="synthetic",rank="Member",
  zone=string.rep("Stormwind ",12),online=true}
local saved=G.memberByName[member.key]
G.memberByName[member.key]=member
local previous=useGuildRosterFixture({member})
for _,width in ipairs({560,850})do
  G.room.hub:SetWidth(width)
  G:SetGuildDashboardTab("members")
  for _,button in pairs(G.guildTabs)do check(button)end
  for _,button in ipairs(p.sortButtons)do check(button)end
  for _,button in ipairs(p.scopes)do check(button)end
  check(p.myZone)
  check(p.clearFilter)
  G:ShowMemberCard(member)
  check(p.whisper)
  check(p.invite)
  assert(p.body:GetText():find(member.zone,1,true))
  assert(alignment[p.body]=="LEFT" and p.body.justifyV=="TOP","member text lost its reading origin")
  assert(alignment[p.title]=="LEFT" and p.title.points.TOPLEFT.x==p.detail.points.TOPLEFT.x,
    "member heading and class details should line up")
  assert(p.body:GetStringHeight()>0 and p.body:GetHeight()==p.body:GetStringHeight(),
    string.format("member details height %s expected %s mode %s",p.body:GetHeight(),p.body:GetStringHeight(),G.infoMode))
  assert(p.child:GetHeight()>=p.body:GetHeight())
  G:ShowGuildInfo()
end
G.memberByName[member.key]=saved
roster=previous
theme.WorkspaceFont=font
p.title.SetJustifyH=nil
p.body.SetJustifyH=nil
G:CloseGuildInfo()
""")
