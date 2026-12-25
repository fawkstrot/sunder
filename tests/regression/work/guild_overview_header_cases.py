"""Exercise the permanent Guild identity and the three directory shortcuts."""


def run(lua):
    lua.execute("""
C_GuildInfo=C_GuildInfo or {}
G:ShowGuildInfo()
local p=G.infoDrawer
local getInfo,tabard=GetGuildInfo,C_GuildInfo.GetGuildTabardInfo
function GetGuildInfo()return currentGuildName,"Officer" end
C_GuildInfo.GetGuildTabardInfo=nil
local profile=Core.db.profile
local size=profile.windowTitleFontSize
profile.windowTitleFontSize=13
G.room.hub:SetSize(760,462)
G:SetGuildDashboardTab("overview")
local summary=assert(p.summary,"Guild identity needs a persistent row outside scroll content")
assert(summary:IsVisible() and summary:GetParent()==p and #summary.stats==3)
assert(summary.keep:IsVisible() and (not p.tabard or not p.tabard:IsVisible()),"missing guild emblem fallback")
assert(p.guildRank:IsVisible() and p.guildRank:GetText():find("Officer"))
assert(select(2,p.title:GetFont())==20 and select(2,summary.stats[1].value:GetFont())==20,"Overview needs a clearer display size")
assert(summary.keep:GetWidth()>=26 and summary.keep:GetWidth()<p.title.points.TOPLEFT.x)
assert(summary:GetHeight()<=64,"wide identity crowded the charts")
local reads=rosterReads
local online=summary.stats[1]
for i,scope in ipairs({"online","offline","all"})do
 local b=summary.stats[i]
 assert(b:IsVisible() and b.value:IsVisible() and b.caption:IsVisible())
 assert(select(2,b.value:GetFont())>=Core.Components.WindowManager:WindowTitleSize())
 assert(b.value:GetText()==tostring(({G.onlineCount,G.totalCount-G.onlineCount,G.totalCount})[i]))
 b:GetScript("OnEnter")(b)
 local value,caption=table.concat(b.value.textColor,","),table.concat(b.caption.textColor,",")
 G.room:LayoutHub()
 assert(b.hovered and GameTooltip:IsShown() and table.concat(b.value.textColor,",")==value
  and table.concat(b.caption.textColor,",")==caption,"refresh lost a hovered shortcut")
 b:GetScript("OnLeave")(b)
 b:GetScript("OnClick")(b)
 assert(G.infoTab=="members" and (G.infoScope or "all")==scope,"wrong directory shortcut")
 assert(not summary:IsVisible(),"totals overlap Members")
 G:SetGuildDashboardTab("overview")
 assert(p.summary==summary and summary.stats[i]==b,"directory shortcut was rebuilt")
end
assert(rosterReads==reads,"shortcut rescanned the roster")
local guild,members=G.currentGuild,G.members
G.currentGuild="A different guild"
online:GetScript("OnClick")(online)
assert(G.infoTab=="overview","stale guild shortcut navigated")
G.currentGuild=guild
online:GetScript("OnMouseDown")(online,"LeftButton")
G.members={unpack(members)}
G:RefreshGuildDashboard()
online:GetScript("OnMouseUp")(online,"LeftButton")
online:GetScript("OnClick")(online)
assert(G.infoTab=="overview","held shortcut acted on a replacement roster")
G.members=members
online:GetScript("OnMouseDown")(online,"LeftButton")
G:SetGuildDashboardTab("members")
G:SetGuildDashboardTab("overview")
online:GetScript("OnClick")(online)
assert(G.infoTab=="overview","held press survived hiding the summary")
G.room.hub:SetSize(490,253)
G.room:LayoutHub()
assert(summary:GetHeight()<=36 and not p.guildRank:IsVisible(),"compact identity consumed extra lines")
G:RefreshGuildIdentity(p,{online=1023,total=5032})
for _,b in ipairs(summary.stats)do
 assert(b.value:GetStringWidth()<=b.value:GetWidth(),"compact total cut off")
 assert(b.value.points.TOPLEFT.x+b.value:GetWidth()<b.caption.points.TOPLEFT.x,"compact labels overlap")
 assert(b.caption.points.TOPLEFT.x+b.caption:GetWidth()<=b:GetWidth(),"compact caption spills")
 assert(b.caption:GetText()~="" and b.caption:GetStringWidth()<=b.caption:GetWidth()+1)
end
-- Sunder's largest accepted roster has a five-digit member count.
local saved=G.members
G.members={}
for i=1,10000 do G.members[i]=true end
G:LayoutGuildIdentity(p,490,8,8)
G:RefreshGuildIdentity(p,{online=10000,total=10000})
for _,b in ipairs(summary.stats)do
 assert(b.value:GetStringWidth()<=b.value:GetWidth(),"maximum roster count cut off")
end
G.members=saved
profile.windowTitleFontSize=18
G.room.hub:SetSize(348,253)
G.room:LayoutHub()
for _,b in ipairs(summary.stats)do
 assert(b:IsVisible() and b:GetWidth()>0 and b.value:GetWidth()<=b:GetWidth())
 assert(b.caption:GetStringWidth()<=b.caption:GetWidth()+1,"narrow caption clipped")
end
GetGuildInfo,C_GuildInfo.GetGuildTabardInfo=getInfo,tabard
profile.windowTitleFontSize=size
G.room:LayoutHub()
""")
