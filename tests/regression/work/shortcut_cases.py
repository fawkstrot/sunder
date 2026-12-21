"""One Sunder dialog, with an optional, passive Ellesmere shortcut."""
from work.settings_fixture import enable_inputs, settings_runtime


def run():
    lua = settings_runtime()
    enable_inputs(lua)
    lua.execute("""
    local c,e,dialog=modules.Config,modules.Ellesmere,core.Libs.AceConfigDialog
    local calls,hides,creates,search,visits=0,0,0,0,0
    local api={Widgets={},shown=true,page="Quick access",key="plugin:Sunder:settings"}
    EllesmereUI=api
    function api.RegisterPlugin() error("optional plugin unavailable") end
    assert(pcall(e.RegisterOptions,e) and not e.shortcutAPI)
    local spec
    function api.RegisterPlugin(id,plugin)
      assert(id=="Sunder" and plugin.label==id and not spec)
      spec=plugin
      return true
    end
    function api.GetPluginModuleKey(id,key) return "plugin:"..id..":"..key end
    function api:IsShown() return self.shown end
    function api:GetActiveModule() return self.key end
    function api:GetActivePage() return self.page end
    function api:Hide() hides=hides+1;self.shown=false end
    function api.OpenPlugin() visits=visits+1 end
    function api.IsSearchPrebuild() return api.indexing end
    function api.Widgets:Button(parent,name,offset,click)
      assert(api.indexing and name=="Open Sunder settings")
      search=search+1
    end
    function dialog:SelectGroup(app,...) assert(app=="Sunder");self.path=table.concat({...},"/") end
    function dialog:Open(app,widget) calls=calls+1;self.last=widget end
    e:RegisterOptions()
    e:RegisterOptions()
    assert(spec and #spec.modules==1 and e.shortcutAPI==api)
    local module=spec.modules[1]
    assert(module.title=="Settings" and #module.pages==1 and module.pages[1]==api.page and not module.onReset)
    api.indexing=true
    module.buildPage(api.page,{},0)
    assert(search==1 and calls==0 and hides==0,"Search must never open a panel")
    api.indexing=false
    local frame=getmetatable(CreateFrame("Frame")).__index
    function frame:SetParent(p) self.parent=p end
    function frame:GetParent() return self.parent end
    function frame:Show() self.shown=true end
    function frame:IsVisible() return self.shown end
    function frame:SetTextColor() end
    function frame:GetWidth() return self.width or 915 end
    local button
    function core.Components.CreateOptionAction(parent)
      creates=creates+1
      button=CreateFrame("Button",nil,parent)
      function button:Bind(label,icon,click,width,style)
        assert(label=="Open Sunder settings" and not icon and width<=200 and style=="primary")
        self.activate=click
      end
      function button:SetDisabled(v) self.disabled=v end
      return button
    end
    local parent=CreateFrame("Frame")
    assert(module.buildPage(api.page,parent,0)>0)
    module.buildPage(api.page,CreateFrame("Frame"),0)
    assert(creates==1 and button.shown and not button.disabled and calls==0 and hides==0)
    api.key="other";button.activate()
    assert(calls==0 and hides==0,"Stale shortcut covered a different page")
    api.key="plugin:Sunder:settings"
    button.activate()
    assert(hides==1 and calls==1 and dialog.path=="home" and visits==0)
    button.activate()
    assert(hides==1 and calls==1,"Hidden shortcut remained active")
    -- The command hint is also actionable while the shortcut is on screen.
    api.shown=true
    c:OnSlashCommand("")
    assert(not api.shown and hides==2 and dialog.path=="home","The command left the shortcut open")
    api.shown=true;api.key="other"
    c:OpenSettings("windows")
    assert(api.shown and hides==2 and dialog.path=="chat/windows","An unrelated panel was hidden")
    api.key="plugin:Sunder:settings";api.shown=false
    local gui=core.Libs.AceGUI
    local made,skinned,visible=0,0,false
    local retained={frame={}}
    function retained:SetCallback(name,cb) assert(name=="OnClose");self.close=cb end
    function retained:Show() visible=true end
    function retained:Hide() self.frame:Hide() end
    function retained:ReleaseChildren() self.released=true end
    function retained.frame:IsShown() return visible end
    function retained.frame:Hide() visible=false;retained.close(retained) end
    function gui:Create(kind) assert(kind=="Frame");made=made+1;return retained end
    function e:SkinWindow(widget) assert(widget==retained);skinned=skinned+1 end
    function modules.Fonts:StyleTree() end
    UISpecialFrames={}
    dialog.BlizOptions={}
    e.skin={}
    c:OnSlashCommand("")
    assert(dialog.path=="home" and visible and made==1 and skinned==1)
    c:OpenSettings("whispers")
    assert(dialog.path=="chat/whispers" and dialog.last==retained and SunderSettingsFrame==retained.frame)
    assert(dialog.BlizOptions.Sunder.SunderSettingsWindow==retained)
    api.shown=true
    button.activate()
    assert(visible and hides==3 and made==1 and skinned==1 and visits==0 and #UISpecialFrames==1)
    local windows=options.args.chat.args.windows.args
    local edit=windows.ellesmereEdit
    local info={appName="Sunder",uiName="AceConfigDialog-3.0"}
    windows.layouts.func()
    assert(edit.hidden())
    windows.layouts.func()
    function api:RegisterUnlockElements() end
    function api:RegisterUnlockModeListener() end
    function api:OpenUnlockMode() end
    function api:IsUnlockModeActive() return self.editing end
    assert(edit.hidden())
    windows.layouts.func()
    assert(not edit.hidden())
    edit.func(info)
    assert(visible,"Inaccessible Edit UI dismissed settings")
    function api:OpenUnlockMode() self.editing=true end
    edit.func(info)
    assert(api.editing and not visible and retained.released,"Edit UI is covered by settings")
    api.editing=false
    c:OpenSettings("windows")
    assert(visible and dialog.path=="chat/windows" and made==1)
    -- A disappearing skin cannot leave the retained window next to a pooled one.
    e.skin=nil
    c:OpenSettings("guild")
    assert(dialog.path=="chat/guild" and not visible and not dialog.last and visits==0)
    """)
