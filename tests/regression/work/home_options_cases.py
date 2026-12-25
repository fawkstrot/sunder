"""Exercise direct actions and help destinations on the shared settings registry."""
from work.settings_fixture import settings_runtime


def run():
    lua = settings_runtime()
    lua.execute("""
    local home=options.args.home.args
    local cfg=core.db.profile.whispers
    local enabled,layout=cfg.enabled,cfg.conversationLayout
    cfg.enabled=false
    assert(type(home.whispers.desc)=="function" and type(home.favorites.desc)=="function",
           "Unavailable Home actions must explain their current requirements on hover")
    assert(home.whispers.desc()==home.whisperHelp.name() and home.favorites.desc()==home.whispers.desc())
    cfg.enabled,cfg.conversationLayout=true,"tabs"
    assert(home.whispers.desc()==nil and home.favorites.desc():find("People list",1,true))
    cfg.conversationLayout="list"
    assert(home.favorites.desc()=="Show favorite contacts" and home.search.desc=="Search all history")
    cfg.enabled,cfg.conversationLayout=enabled,layout
    local profile=core.db:GetCurrentProfile()
    assert(home.windows and home.appearance, "Home needs direct layout and style links")
    assert(home.windows.width==home.whispers.width and home.appearance.width==home.whispers.width,
           "The four Home shortcut pairs must share a width")
    assert(home.emblem.name():find(profile,1,true))
    core.db:SetProfile("Fixture user")
    assert(home.emblem.name():find("Fixture user",1,true))
    core.db:SetProfile(profile)
    local calls={}
    function modules.Config:InspectWindow(id) calls[#calls+1]=id end
    function modules.Config:OpenSettings(page) calls[#calls+1]=page end
    home.windows.func()
    home.appearance.func()
    assert(table.concat(calls,",")=="main,appearance")
    assert(home.windows.arg=="navigation" and home.appearance.arg=="navigation")
    for key,subject in pairs({windows="size",appearance="font",tradeSettings="General"}) do
        local link=home[key]
        assert(type(link.desc)=="string" and link.desc~=link.name and link.desc:find(subject,1,true),
               key.." shortcut needs to explain the destination")
    end
    assert(not modules.GuildChat.room and not modules.PartyChat.room)
    local about=options.args.about.args
    assert(about.about.order==1 and about.compatibility.name=="Diagnostics")
    assert(about.compatibility.args.report and about.compatibility.args.more)
    local diag=about.compatibility.args
    assert(diag.pratHistory.hidden())
    diag.more.func()
    assert(not diag.pratHistory.hidden())
    function modules.Config:OnDebugCommand() diagnosticCalled=true end
    diag.report.func()
    assert(diagnosticCalled)
    local cmd=about.commands.args
    for i,group in ipairs(modules.Config.CommandGroups) do
      local list,button=cmd["commands"..i],cmd["heading"..i]
      assert(button.arg=="disclosure" and list.hidden(), "Only reveal the requested command list")
      button.func()
      assert(not list.hidden())
      for _,action in ipairs(group) do
        assert(list.name:find("/sunder"..(action.key~="" and " "..action.key or ""),1,true))
      end
      button.func()
      assert(list.hidden())
    end
    local sample=about.practice.args.preview.args
    assert(sample.previewConversations.hidden() and sample.previewLines.hidden())
    sample.customize.func()
    assert(not sample.previewConversations.hidden() and not modules.Whispers.previewActive)
    local refreshes={}
    function core:RefreshFeatureOptions(key) refreshes[key]=(refreshes[key] or 0)+1 end
    assert(modules.Config.availabilityEvents,"Combat must refresh the visible controls even if tracking is off")
    do
      local c=modules.Config
      local events=c.availabilityEvents
      local function fire(source,call)
        events:fire("OnEvent","ADDON_ACTION_FORBIDDEN",source,call)
      end
      local function report()
        local out={}
        c:AppendGuildDiagnostics(out)
        return table.concat(out," ")
      end
      local player="Private name"
      GuildControlUI={selectedTab=4,currFrame={},rankUpdate=function()end}
      local reads=0
      function issecurevariable(frame,key)
        reads=reads+1
        assert(frame==GuildControlUI)
        if key=="selectedTab" then return true end
        if key=="rankUpdate" then return false,"Sunder" end
        return false,player
      end
      function debugstack()return "Blizzard_GuildControlUI.lua "..player end
      fire("Other","GetGuildLinkStatus()")
      fire("Sunder",player)
      assert(reads==0 and not report():find("forbidden"))
      fire("Sunder","IsUserOAuthed()")
      local initial=reads
      assert(initial>0,"no field observation on first restriction")
      fire("Sunder","GetGuildLinkStatus()")
      fire("Sunder","UpdateGuildLobby()")
      fire("Sunder","UpdateDiscordServers()")
      local output=report()
      assert(reads==initial and output:find("Guild Control") and output:find("rankUpdate=Sunder") and output:find("selectedTab=secure"))
      assert(output:find("IsUserOAuthed=1") and output:find("UpdateGuildLobby=1") and not output:find(player))
      assert(GuildControlUI.selectedTab==4 and next(refreshes)==nil,"restriction observer changed the UI")
      GuildControlUI=nil;issecurevariable=nil;debugstack=nil
    end
    modules.Config:CombatAvailabilityChanged()
    assert(refreshes.stunMeters==1 and refreshes.itemProtection==1)
    for _,page in ipairs({"distance","visibility","fade"}) do
      local path=core:GetSettingsPath("nameplates",page)
      assert(path[1]=="nameplates" and path[2]=="advanced")
    end
    """)
