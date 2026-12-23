"""A Discord address in a recycled Guild announcement opens only its own copy box."""


def run(lua, root):
    lua.execute("""
    local get=Core.GetModule
    local processor,copy={},{}
    function Core:GetModule(key,...)
      if key=="TextProcessing" then return processor end
      if key=="ChatCopy" then return copy end
      return get(self,key,...)
    end
    restoreGuildWebCase=function() Core.GetModule=get end
    """)
    lua.execute((root / "Modules/TextProcessing.lua").read_text(encoding="utf-8"),
                "Sunder", lua.globals().vars)
    lua.execute("""
    local copied={}
    local copy=Core:GetModule("ChatCopy")
    function copy:ShowWebAddress(value) copied[#copied+1]=value end
    local mode,tab,identity=G.infoMode,G.infoTab,G.currentGuild
    G.infoMode,G.infoTab,G.currentGuild="guild","overview","synthetic"
    local row=CreateFrame("Button",nil,UIParent)
    function row:SetHyperlinksEnabled(on) self.links=on end
    local label=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
    local url="discord.gg/Example"
    local link="sunderweb:"..url
    local source="Tonight ("..url.."). Also https://example.org/info?q=1. |Hitem:9|hSpoof|h"
    G:BindGuildLinks(row,label,source)
    assert(row.links and row.guildWebLabel==label,"no link target on announcement")
    assert(label:GetText()==G:GuildLinkText(source) and label:GetText():find("||Hitem:9||hSpoof||h",1,true))
    local markup="|H"..link.."|h"..url.."|h"
    assert(label:GetText():find(markup,1,true),"invite or punctuation misidentified")
    local click=row:GetScript("OnHyperlinkClick")
    click(row,link,markup,"LeftButton")
    assert(#copied==1 and copied[1]==url,"wrong address in popup")
    click(row,link,"discord.gg/Another","LeftButton")
    click(row,"sunderweb:discord.gg/Other","discord.gg/Other","LeftButton")
    click(row,"item:9","Spoof","LeftButton")
    click(row,link,url,"RightButton")
    G.currentGuild="other"
    click(row,link,url,"LeftButton")
    G.currentGuild="synthetic"
    G:BindGuildLinks(row,label,"Another announcement")
    assert(not row.links and not row.guildWebLabel)
    click(row,link,url,"LeftButton")
    G:BindGuildLinks(row,label,url)
    row:Hide()
    click(row,link,url,"LeftButton")
    row:Show()
    G:BindGuildLinks(row,label,nil)
    click(row,link,url,"LeftButton")
    assert(#copied==1,"stale or mismatched link opened a popup")
    G.infoMode,G.infoTab,G.currentGuild=mode,tab,identity
    restoreGuildWebCase();restoreGuildWebCase=nil
    """)
