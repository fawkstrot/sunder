"""Windows inspector behavior independent of the live frame adapters."""

from work.settings_fixture import enable_inputs, register_ellesmere, settings_runtime


def run():
    real = settings_runtime()
    real.execute("""
    local wm=core.Components.WindowManager
    for _,id in ipairs({"party","guild"}) do
      local page=options.args.chat.args[id].args
      local opt=page.enabled
      page.collapse.set(nil,"TOP")
      opt.set(nil,true)
      assert(not wm:SizeWindow(id).frame,"enumeration opened a cold window")
      assert(wm:MatchWindowSize(id,"main","width",true))
      assert(wm:MatchWindowSize("messages",id,"width",true))
      local start=wm:WindowSize(id)
      opt.set(nil,false)
      assert(not wm:SizeWindow(id))
      page.collapse.set(nil,"BOTTOM")
      assert(page.collapse.get()=="BOTTOM" and not wm:SizeWindow(id),id.." ignored a disabled room preference")
      assert(wm:SetWindowDimension("main","width",start+45))
      assert(wm:WindowSize("messages")==start)
      opt.set(nil,true)
      assert(wm:WindowSize(id)==start+45 and wm:WindowSize("messages")==start+45,
        id.." link chain did not recover on re-enable")
      assert(not wm:SizeWindow(id).frame and not wm:SizeWindow("messages").frame)
      assert(wm:SizeWindow(id).settings.minimizeEdge=="BOTTOM")
      wm:UnlinkWindowSize(id,"width")
      wm:UnlinkWindowSize("messages","width")
    end
    local p=core.db.profile.whispers
    local page=options.args.chat.args.whispers.args.visibility.args
    p.enabled=false
    page.collapse.set(nil,"BOTTOM")
    assert(page.collapse.get()=="BOTTOM" and not wm:SizeWindow("messages"))
    assert(page.windowSettings.disabled() and not modules.Config.inspector)
    page.windowSettings.func()
    assert(not modules.Config.inspector)
    p.enabled=true
    assert(not page.windowSettings.disabled() and wm:SizeWindow("messages").settings.minimizeEdge=="BOTTOM")
    modules.Whispers.previewActive=true
    assert(page.windowSettings.disabled())
    modules.Whispers.previewActive=nil
    local inspect=options.args.chat.args.windows.args.inspector.args
    assert(inspect.unlinkWidth.width=="full" and inspect.unlinkHeight.width=="full",
      "An optional single unlink action must not displace lock/layout or match/copy")
    assert(inspect.idle.order>inspect.advanced.order and inspect.edge.order>inspect.advanced.order,
      "An absent native collapse control must not displace the layout actions")
    inspect.target.set(nil,"messages")
    assert(wm:MatchWindowSize("messages","main","width",true))
    inspect.lock.set(nil,true)
    assert(inspect.summary.name():find("Matching paused") and not inspect.summary.name():find("Unlock this window"),
      "One locked match should have just one unlock hint")
    inspect.unlinkWidth.func()
    assert(inspect.summary.name():find("Unlock this window"))
    """)
    lua = settings_runtime()
    lua.execute("""
    local C, wm = modules.Config, core.Components.WindowManager
    assert(C.BuildWindowInspector, "Missing Windows inspector")
    local main = {id="main", name="General", kind="main", settings={}, token={}, opacityID="main"}
    local room = {id="guild", name="Guild", kind="room", settings={}, token={}}
    local log = {id="ChatFrame2", name="Log", kind="native", settings={}, token={}}
    local windows={main,room,log}
    function wm:SizeWindows() return windows end
    function wm:SizeWindow(id)
      for _, win in ipairs(self:SizeWindows()) do if win.id == id then return win end end
    end
    local width, owner, external, called = 601
    function wm:WindowSize(id)
      if id == "main" then return width, 300 end
      return 410, 240
    end
    function wm:SizeOwner(id, axis)
      if axis == "width" and owner then return "General", "main", external end
    end
    function wm:CanEditSizeAxis(id, axis)
      return not (self:SizeWindow(id).settings.movementLocked or self:SizeOwner(id,axis))
    end
    function wm:SetWindowDimension(id, axis, n)
      assert(id=="main" and axis=="width" and n==713)
      width=n
      return true
    end
    function wm:PreviewWindowSize(id, source, axis, keep)
      if self:SizeWindow(id).settings.movementLocked then return nil,nil,"Locked" end
      if source=="ChatFrame2" then return nil,nil,"Unavailable" end
      return width, 320, true
    end
    function wm:MatchWindowSize(id, source, axis, keep)
      assert(id=="guild" and source=="main" and axis=="width" and keep)
      owner=true
      return true
    end
    function wm:SetWindowLocked(id, locked) self:SizeWindow(id).settings.movementLocked=locked end
    function wm:UnlinkWindowSize(id, axis)
      assert(id=="guild" and axis=="width" and not external)
      owner=nil
    end
    function wm:CopyWindowSize(id, selected, axis)
      assert(id=="main" and selected.guild==true and not selected.ChatFrame2 and not selected.main and axis=="both")
      called=true
      return true
    end
    function wm:CanPositionWindow(id) return not self:SizeWindow(id).settings.movementLocked, "Unlock to move." end
    function wm:WindowPosition() return "CENTER",11,-12 end
    function wm:SetWindowPosition(id,point,x,y)
      assert(id=="main" and point=="CENTER" and x==-41 and y==-12)
      called=true
    end
    function C:OpenSettings(page, sub) assert(page=="windows" and sub==nil) end
    local a = options.args.chat.args.windows.args.inspector.args
    assert(a.target.get()=="main" and a.source.hidden() and a.destinations.hidden() and a.x.hidden())
    assert(a.width.get()=="601" and a.height.get()=="300" and a.summary.name():find("601"))
    function InCombatLockdown() return true end
    assert(a.width.disabled() and a.height.disabled())
    function InCombatLockdown() return false end
    assert(type(a.width.validate(nil,"0"))=="string" and a.width.validate(nil,"730")==true)
    assert(type(a.height.validate(nil,"720.4"))=="string" and a.x.validate(nil,"-41")==true)
    a.width.set(nil,"n/a")
    a.width.set(nil,"1e309")
    a.width.set(nil,"713")
    assert(a.width.get()=="713" and a.summary.name():find("713"))
    windows={main}
    a.match.func()
    assert(a.source.disabled() and a.apply.disabled() and a.preview.name():find("No other window"))
    windows={main,room,log}
    a.advanced.func()
    a.x.set(nil,"-41")
    assert(called)
    called=nil
    C:InspectWindow("guild","match")
    room.limits={minimumWorkspaceWidth=857}
    assert(a.summary.name():find("857"),"Cold room minimum ignored")
    room.limits=nil
    assert(not a.source.hidden() and not a.source.values().guild and not a.keep.get())
    local function choice(option,label)
      for key,text in pairs(option.values()) do
        if text==label or text:sub(1,#label+2)==label.."  " then return key end
      end
      error("Missing "..label)
    end
    a.source.set(nil,choice(a.source,"Log"))
    assert(a.apply.disabled() and a.preview.name():find("Unavailable"))
    a.source.set(nil,"main")
    a.axis.set(nil,"width")
    a.keep.set(nil,true)
    assert(not a.apply.disabled() and a.preview.name():find("713") and a.preview.name():find("320"))
    a.apply.func()
    assert(a.width.disabled() and not a.height.disabled() and not a.unlinkWidth.hidden())
    assert(a.summary.name():find("General"))
    external=true
    assert(a.unlinkWidth.hidden())
    external=nil
    a.lock.set(nil,true)
    assert(a.height.disabled() and a.summary.name():lower():find("paus"))
    assert(a.reset.disabled() and a.summary.name():find("Unlock to move."))
    a.unlinkWidth.func()
    assert(a.unlinkWidth.hidden())
    a.lock.set(nil,false)
    C:InspectWindow("main","copy")
    assert(a.source.hidden() and not a.destinations.hidden() and a.apply.disabled())
    local logKey=choice(a.destinations,"Log")
    a.destinations.set(nil,logKey,true)
    assert(not a.apply.disabled())
    log.settings.movementLocked=true
    assert(a.apply.disabled() and not a.destinations.values()[logKey])
    log.settings.movementLocked=false
    log.token={}
    assert(a.apply.disabled())
    a.destinations.set(nil,"guild",true)
    a.apply.func()
    assert(called)
    a.target.set(nil,"guild")
    room.token={}
    assert(a.width.disabled())
    a.width.set(nil,"400")
    local group={id="group1",kind="room",token={},settings={},name="Group"}
    windows={main,room,log,group}
    for _,row in ipairs({group,log}) do
      for _,action in ipairs({"target","source","destinations"}) do
        C:InspectWindow("main",action=="source" and "match" or "copy")
        local field=a[action]
        local stale=choice(field,row.name)
        row.name,row.token=row.name.." replacement",{}
        local current=choice(field,row.name)
        field.set(nil,stale,true)
        assert(a.target.get()=="main" and not a.source.get() and a.apply.disabled(),
          "Recycled "..row.kind.." accepted in "..action)
        assert(current~=stale and not a.destinations.get(nil,stale))
        field.set(nil,current,true)
        if action=="destinations" then
          assert(field.get(nil,current) and not a.apply.disabled())
          field.set(nil,stale,false)
          assert(field.get(nil,current))
        else
          assert(field.get()==current)
        end
      end
    end
    C:InspectWindow("main")
    """)
    register_ellesmere(lua)
    enable_inputs(lua)
    lua.execute("""
    local function render() return renderNative("chat","Windows") end
    local fields=render()
    assert(fields.Window.value=="main" and inputs.Width:GetText()=="713" and inputs.Height:GetText()=="300")
    assert(#dualRows>=2,"related inspector actions need to share a row in a wide panel")
    assert(not fields["Match from"] and not fields.Dimensions)
    -- Stale native callbacks remain callable after another panel has refreshed.
    local inspector=options.args.chat.args.windows.args.inspector.args
    local group=core.Components.WindowManager:SizeWindow("group1")
    local function recycle(dropdown)
      local key
      for id,label in pairs(dropdown.values) do
        if type(label)=="string" and label:sub(1,#group.name)==group.name then key=id end
      end
      group.name,group.token=group.name.." next",{}
      render()
      dropdown.set(assert(key))
    end
    recycle(fields.Window)
    assert(inspector.target.get()=="main")
    render()["Match size…"].set()
    recycle(render()["Match from"])
    assert(not inspector.source.get() and inspector.apply.disabled())
    render()["Copy size to…"].set()
    local checkbox=assert(render()[group.name])
    group.name,group.token="Another group",{}
    render()
    checkbox.set(true)
    assert(inspector.apply.disabled())
    modules.Config:InspectWindow("main")
    fields=render()
    local initial=inputs.Width
    fields.Window.set("guild")
    initial:SetText("401")
    initial:fire("OnEnterPressed")
    assert(render().Window.value=="guild" and inputs.Width:GetText()=="410")
    controls["Match size…"].set()
    local expanded=render()
    assert(expanded["Match from"].values.main=="General  713 × 300" and expanded.Dimensions.value=="both")
    expanded["Match from"].set("main")
    expanded.Dimensions.set("width")
    expanded["Keep matched"].set(true)
    render()["Apply match"].set()
    assert(render()["Unlink width"] and not controls["Match from"])
    """)


if __name__ == "__main__":
    run()
