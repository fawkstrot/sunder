"""Open the Guild room against native slot 3 for Guild and Party scenarios."""
from work.room_fixture import create_room, lua, root


def install_guild(lua, open_room=True):
    lua.execute("""
G={};local oldGet=Core.GetModule
function Core:GetModule(name,...)if name=="GuildChat" then return G end return oldGet(self,name,...)end
local m=getmetatable(UIParent).__index
function m:GetStringWidth()return #(self:GetText() or "")*7 end
function m:GetStringHeight()return math.max(1,math.ceil(#(self:GetText() or "")/math.max(1,self:GetWidth()/7)))*14 end
function m:SetFrameLevel(value)self.frameLevel=value end
function m:GetFrameLevel()return self.frameLevel or 2 end
-- Native width/height setters do not freeze the opposite anchored dimension.
function m:SetWidth(value)local change=self.width~=value;self.width=value;if change and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self)end end
function m:SetHeight(value)local change=self.height~=value;self.height=value;if change and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self)end end
function m:SetAutoFocus(v)self.autoFocus=v end
function m:SetMaxLetters(v)self.maxLetters=v end
function m:SetTextInsets(...)self.textInsets={...}end
function m:ClearFocus()self.focus=false end
function m:GetID()return self.id end
function m:RegisterEvent(event)self.events=self.events or {};self.events[event]=true end
function m:UnregisterEvent(event)if self.events then self.events[event]=nil end end
function m:IsEventRegistered(event)return self.events and self.events[event] or false end
function m:SetHyperlinksEnabled(v)self.linksEnabled=v end
function m:SetIndentedWordWrap()end
function m:GetNumMessages()return #(self.history or {})end
function m:GetMessageInfo(i)local e=self.history[i];return e.text,e.r or 1,e.g or 1,e.b or 1,e.typeID end
function m:Clear()self.history={}end
function m:BackFillMessage(value,r,g,b,typeID)table.insert(self.history,1,{text=value,r=r,g=g,b=b,typeID=typeID})end
function m:RemoveAllMessageGroups()
 for group in pairs(self.groups or {})do self:UnregisterEvent("CHAT_MSG_"..group)end
 self:UnregisterEvent("GUILD_MOTD")
 self.groups={};self.messageTypeList={}
end
function m:AddMessageGroup(group)
 self.groups[group]=true
 self.messageTypeList=self.messageTypeList or {}
 table.insert(self.messageTypeList,group)
 self:RegisterEvent("CHAT_MSG_"..group)
 if group=="GUILD"then self:RegisterEvent("GUILD_MOTD")end
end
function m:ContainsMessageGroup(group)
 for _,current in pairs(self.messageTypeList or {})do if current==group then return true end end
 return false
end
function m:RemoveAllChannels()self.channels={}end
function ui:CreateDetachedLayout(window)
 local frame=window.chatFrame;local container=CreateFrame("Frame",nil,UIParent)
 function container:GetWidth()return frame:GetWidth()end
 function container:GetHeight()return frame:GetHeight()+Constants.DOCK_HEIGHT end
 local dock=CreateFrame("Frame",nil,container)
 function dock:QuickShow()self:Show()end
 function dock:SetTab(tab)tab:SetParent(self)end
 dock:SetTab(window.tab);window.detachedLayout={container=container,dock=dock};return window.detachedLayout
end
NUM_CHAT_WINDOWS=10;nativeNames={};openCalls=0
function FCF_GetChatWindowInfo(id)return nativeNames[id]end
function FCF_SavePositionAndDimensions()savedGeometry=true end
function FCF_OpenNewWindow(name,noDefaults)
 openCalls=openCalls+1;assert(noDefaults==true)
 local frame,window=conversation("ChatFrame3",name,"GUILD")
 frame.isTemporary=false;frame.id=3;frame.groups={SAY=true};frame.channels={General=true};frame.history={}
 frame.messageTypeList={"SAY"};frame:RegisterEvent("CHAT_MSG_SAY")
 window.slidingMessageFrame.chatFrame=frame
 frame.historyBuffer={GetEntryAtIndex=function(_,i)return frame.history[#frame.history-i+1]end}
 nativeNames[3]=name;lastInput=window.editBox
 return frame,3
end
currentGuildName="Test Guild"
function GetGuildInfo()return currentGuildName end
function GetRealmName()return "Forever"end
roster={
 {"Zara Ember","Guild Master",0,60,"Mage","City","Keeps the hearth warm","OFFICER SECRET",true,0,"MAGE"},
 {"Anne Vale","Officer",1,60,"Priest","Forest","Alchemy specialist","OFFICER SECRET",true,1,"PRIEST"},
 {"Bob Stone","Officer",1,60,"Warrior","City","Tank","OFFICER SECRET",true,2,"WARRIOR"},
 {"Offline Leader","Guild Master",0,60,"Mage","City","Away","OFFICER SECRET",false,0,"MAGE"},
 {"Cara Rune","Member",9,60,"Mage","Field","Available for dungeons","OFFICER SECRET",true,0,"MAGE"}}
function GetNumGuildMembers()return #roster end
rosterReads=0
function GetGuildRosterInfo(i)rosterReads=rosterReads+1;return unpack(roster[i])end
-- Provide native slots for layout cases that construct their own member models.
function useGuildRosterFixture(list)
 local old=roster
 roster={}
 for i,member in ipairs(list)do
  member.rosterIndex=i
  roster[i]={member.name,member.rank or "",member.rankIndex or 0,member.level or 0,
    member.class or "",member.zone or "",member.note or "","",member.online,0,member.classFile or ""}
 end
 return old
end
function GuildRoster()rosterRequests=(rosterRequests or 0)+1 end
ChatTypeInfo.GUILD={id=40};ChatTypeInfo.OFFICER={id=41}
RAID_CLASS_COLORS={MAGE={r=.3,g=.7,b=.9},PRIEST={r=1,g=1,b=1},WARRIOR={r=.8,g=.6,b=.4}}
""")
    lua.execute(root.joinpath('Components/RosterRoom.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute(root.joinpath('Modules/GuildChat.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute(root.joinpath('Modules/GuildNavigation.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute(root.joinpath('Modules/GuildCaption.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute(root.joinpath('Modules/GuildInfo.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute(root.joinpath('Modules/GuildOverview.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute(root.joinpath('Modules/GuildOverviewHeader.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute(root.joinpath('Modules/GuildOverviewFavorites.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute(root.joinpath('Modules/GuildCharts.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute(root.joinpath('Modules/GuildDashboard.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    lua.execute("""
Core.db.profile.guildChat=clone(Core.defaults.profile.guildChat);gp=Core.db.profile.guildChat
Core.db.char.guildChat={};W:ClearPreviewData();combat=false
""")
    if open_room:
        lua.execute("G:Open();drain()")


def create_guild(open_room=True):
    runtime = create_room()
    install_guild(runtime, open_room)
    return runtime


install_guild(lua)
