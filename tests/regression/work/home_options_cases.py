"""Exercise direct actions and help destinations on the shared settings registry."""
from work.settings_fixture import register_ellesmere, settings_runtime


def run():
    lua = settings_runtime()
    register_ellesmere(lua)
    lua.execute("""
    local home=options.args.home.args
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
    local panel=renderNative("home")
    panel[home.windows.name].set()
    home.appearance.func()
    assert(table.concat(calls,",")=="main,appearance")
    assert(home.windows.arg=="navigation" and home.appearance.arg=="navigation")
    assert(not modules.GuildChat.room and not modules.PartyChat.room)
    local about=options.args.about.args
    assert(about.about.order==1 and about.compatibility.name=="Diagnostics")
    assert(about.compatibility.args.report and about.compatibility.args.more)
    local diag=about.compatibility.args
    assert(diag.pratHistory.hidden())
    diag.more.func()
    assert(not diag.pratHistory.hidden())
    function modules.Config:OnDebugCommand() diagnosticCalled=true end
    local diagnostic=renderNative("about","Diagnostics")
    diagnostic[diag.report.name].set()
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
    modules.Config:CombatAvailabilityChanged()
    assert(refreshes.stunMeters==1 and refreshes.itemProtection==1)
    for _,page in ipairs({"distance","visibility","fade"}) do
      local path=core:GetSettingsPath("nameplates",page)
      assert(path[1]=="nameplates" and path[2]=="advanced")
    end
    """)
