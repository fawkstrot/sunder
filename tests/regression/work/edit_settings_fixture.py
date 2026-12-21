"""Exercise the public Edit UI shortcut using the real Sunder registration."""

for source in ('Modules/EllesmereOptions.lua', 'Modules/EllesmereEditMode.lua'):
    lua.execute(root.joinpath(source).read_text(encoding='utf-8'), 'Sunder', lua.globals().vars)
lua.execute("""
function registerEditShortcut(api)
 local registered
 function api.RegisterPlugin(id,spec)
  assert(id=="Sunder" and #spec.modules==1 and spec.modules[1].key=="settings")
  registered=true
  return true
 end
 function api.GetPluginModuleKey(id,key)
  assert(id=="Sunder" and key=="settings")
  return "plugin:"..id..":"..key
 end
 function api:IsShown()return self.visible end
 function api:GetActiveModule()return self.activeModule end
 function api:GetActivePage()return self.activePage end
 function api:Hide()self.visible=false end
 eui:RegisterOptions()
 assert(registered,"Sunder did not register its settings shortcut")
end

function checkEditShortcut(link,section,window)
 assert(link.module=="plugin:Sunder:settings" and link.page=="Quick access")
 local api,cfg=EllesmereUI,Core:GetModule("Config")
 local after,open,inspect=C_Timer.After,cfg.OpenSettings,cfg.InspectWindow
 local pending,calls=nil,{}
 C_Timer.After=function(delay,fn)assert(delay==0 and not pending);pending=fn end
 cfg.OpenSettings=function(_,key)table.insert(calls,"section/"..key)end
 cfg.InspectWindow=function(_,key)table.insert(calls,"window/"..key)end
 local function selectPage(shown,module,page,expected)
  link.preSelectFn()
  assert(pending and #calls==0,"mover must wait for Ellesmere navigation")
  api.visible,api.activeModule,api.activePage=shown,module,page
  local run=pending;pending=nil;run()
  assert(#calls==(expected and 1 or 0) and calls[1]==expected,"unexpected mover destination: "..tostring(calls[1]))
  assert(api.visible==(shown and not expected),"mover closed the wrong page or left both windows open")
  calls={}
 end
 selectPage(false,link.module,link.page)
 selectPage(true,"other",link.page)
 selectPage(true,link.module,"other")
 if window then
  selectPage(true,link.module,link.page,"window/"..window)
  cfg.InspectWindow=nil
 end
 selectPage(true,link.module,link.page,"section/"..section)
 C_Timer.After,cfg.OpenSettings,cfg.InspectWindow=after,open,inspect
end
""")
