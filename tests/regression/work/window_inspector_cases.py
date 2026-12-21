"""Windows inspector behavior independent of the live frame adapters."""

from work.settings_fixture import settings_runtime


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
    local screen=options.args.chat.args.windows.args
    local inspect=screen.inspector.args
    local config=modules.Config
    local dialog=core.Libs.AceConfigDialog
    local open,selectPage=dialog.Open,dialog.SelectGroup
    function dialog:Open(app) assert(app=="Sunder") end
    function dialog:SelectGroup(app,first,second)assert(first=="chat" and second=="windows")end
    inspect.target.set(nil,"messages")
    inspect.match.func()
    inspect.source.set(nil,"main")
    local w,h=wm:WindowSize("messages")
    config:OpenSettings("windows","tabs")
    local currentW,currentH=wm:WindowSize("messages")
    assert(inspect.cancel.hidden() and not screen.tabs.hidden() and inspect.target.get()=="messages" and
      currentW==w and currentH==h and not wm:SizeOwner("messages","width"),
      "The old tabs link stayed behind Match size or changed the destination")
    dialog.Open,dialog.SelectGroup=open,selectPage
    screen.native.func()
    assert(inspect.unlinkWidth.width=="full" and inspect.unlinkHeight.width=="full",
      "An optional single unlink action must not displace lock/idle or match/copy")
    assert(inspect.idle.order<inspect.advanced.order and inspect.edge.order>inspect.advanced.order,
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
    local equalSize
    function wm:PreviewWindowSize(id, source, axis, keep)
      if equalSize then return 410,240 end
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
    local dialog=core.Libs.AceConfigDialog
    local selected
    function dialog:SelectGroup(app,section,page)
      assert(app=="Sunder" and section=="chat" and page=="windows")
      selected=true
    end
    function dialog:Open(app)
      assert(app=="Sunder" and selected,"Inspector opened before selecting Windows")
      selected=nil
    end
    local a = options.args.chat.args.windows.args.inspector.args
    assert(a.target.get()=="main" and a.source.hidden() and a.destinations.hidden() and a.x.hidden())
    assert(a.width.get()=="601" and a.height.get()=="300" and a.summary.name():find("601"))
    assert(a.summary.hidden() and not a.idle.hidden())
    assert(a.target.width=="relative" and a.target.relWidth>0 and
      a.target.order<a.width.order and a.width.order<a.height.order,"Window and dimensions must share a row")
    assert(a.match.order+1==a.copy.order and a.match.width<1.25 and a.copy.width<1.25)
    function InCombatLockdown() return true end
    assert(a.width.disabled() and a.height.disabled())
    function InCombatLockdown() return false end
    assert(type(a.width.validate(nil,"0"))=="string" and a.width.validate(nil,"730")==true)
    assert(type(a.height.validate(nil,"720.4"))=="string" and a.x.validate(nil,"-41")==true)
    a.width.set(nil,"n/a")
    a.width.set(nil,"1e309")
    a.width.set(nil,"713")
    assert(a.width.get()=="713" and a.summary.name():find("713"))
    local page=options.args.chat.args.windows.args
    page.native.func(nil,true)
    assert(not page.tabs.hidden())
    windows={main}
    a.match.func()
    assert(a.cancel and not a.cancel.hidden() and a.title and a.title.arg=="windowDimension",
      "Match size needs its own exit and a live refresh anchor even before selection")
    for _,field in ipairs({"target","summary","width","height","unlinkWidth","unlinkHeight","lock",
        "match","copy","destinations","copyAxis","copyApply","reset","advanced","point","x","y","edge","idle"}) do
      assert(a[field].hidden and a[field].hidden(),field.." competes with matching")
    end
    for key,option in pairs(page) do
      assert(key=="inspector" or (option.hidden and option.hidden()),key.." remained on the Match size view")
    end
    assert(a.title.name():find("Match size for General",1,true))
    assert(a.apply.width<1.25 and a.cancel.width<1 and a.apply.order<a.cancel.order)
    assert(a.keep.disabled() and a.keep.name()=="Keep in sync" and a.apply.name()=="Copy once")
    assert(a.source.disabled() and a.apply.disabled() and a.preview.name():find("No other window"))
    assert(a.source.values()[a.source.get()]=="No other window is available." and #a.source.sorting()==0,
      "Empty match picker shows a blank field or offers a fake source")
    a.cancel.func()
    assert(not page.tabs.hidden() and a.cancel.hidden() and a.target.get()=="main" and not a.width.hidden())
    page.native.func()
    windows={main,room,log}
    local position={"reset","edge","point","x","y"}
    for _,key in ipairs(position) do assert(a[key].hidden(),key.." visible before opening position") end
    a.advanced.func()
    for _,key in ipairs(position) do assert(not a[key].hidden(),key.." missing from position") end
    a.x.set(nil,"-41")
    assert(called)
    called=nil
    C:InspectWindow(log.id)
    a.advanced.func()
    assert(not a.point.hidden() and a.edge.hidden(),"Native slots cannot configure collapse direction")
    C:InspectWindow("guild","match")
    room.limits={minimumWorkspaceWidth=857,minimumContentHeight=439}
    assert(a.summary.hidden() and a.summary.name():find("857") and a.width.desc():find("857") and
      a.height.desc():find("439"),"Cold room minimum ignored")
    room.limits=nil
    assert(not a.source.hidden() and not a.source.values().guild and not a.keep.get())
    local caption=a.source.get()
    assert(a.source.values()[caption]=="Choose a source window." and a.preview.hidden() and a.apply.disabled())
    local order=a.source.sorting()
    assert(#order==2 and order[1]=="main" and order[2]~=caption and a.source.values()[order[2]]:find("Log"))
    a.source.set(nil,caption)
    assert(not C.inspector.source and a.apply.disabled(),"Prompt became a real source")
    local function choice(option,label)
      for key,text in pairs(option.values()) do
        if text==label or text:sub(1,#label+2)==label.."  " then return key end
      end
      error("Missing "..label)
    end
    a.source.set(nil,choice(a.source,"Log"))
    assert(a.apply.disabled() and not a.preview.hidden() and a.preview.name():find("Unavailable"))
    a.source.set(nil,"main")
    a.axis.set(nil,"width")
    a.keep.set(nil,true)
    assert(not a.apply.disabled() and a.preview.name():find("713") and a.preview.name():find("320"))
    assert(a.preview.name():find("Guild will resize from 410 × 240 to 713 × 320.",1,true))
    equalSize=true
    assert(a.preview.name()=="Guild will stay at 410 × 240." and not a.apply.disabled())
    equalSize=nil
    assert(a.preview.name():find("Limited by window size") and a.keep.name()=="Keep width in sync with General")
    assert(a.apply.name()=="Link width" and a.axis.values.width=="Width only" and a.axis.relWidth==.44)
    a.cancel.func()
    assert(a.target.get()=="guild" and not a.width.disabled() and not a.keep.get())
    a.match.func()
    assert(a.source.get()=="" and a.axis.get()=="both" and a.apply.name()=="Copy once")
    a.source.set(nil,"main")
    a.keep.set(nil,true)
    assert(a.apply.name()=="Link size" and a.keep.name()=="Keep size in sync with General")
    a.axis.set(nil,"height")
    assert(a.apply.name()=="Link height" and a.keep.name()=="Keep height in sync with General")
    a.axis.set(nil,"width")
    a.apply.func()
    assert(a.width.disabled() and not a.height.disabled() and not a.unlinkWidth.hidden())
    assert(not a.summary.hidden() and a.summary.name():find("General"))
    external=true
    assert(a.unlinkWidth.hidden())
    external=nil
    a.lock.set(nil,true)
    assert(a.height.disabled() and a.summary.name():lower():find("paus"))
    assert(a.reset.disabled() and a.summary.name():find("Unlock to move."))
    a.unlinkWidth.func()
    assert(a.unlinkWidth.hidden() and not a.summary.hidden())
    a.lock.set(nil,false)
    assert(a.summary.hidden())
    C:InspectWindow("main","copy")
    assert(a.apply.hidden() and not a.copyApply.hidden() and a.axis.hidden() and not a.copyAxis.hidden())
    assert(a.copyAxis.values.width=="Width" and a.copyAxis.relWidth==.49 and not a.copyAxis.sorting,
      "Outbound copying must keep its original selector and option order")
    assert(a.source.hidden() and not a.destinations.hidden() and a.copyApply.disabled())
    local logKey=choice(a.destinations,"Log")
    a.destinations.set(nil,logKey,true)
    assert(not a.copyApply.disabled())
    log.settings.movementLocked=true
    assert(a.copyApply.disabled() and not a.destinations.values()[logKey])
    log.settings.movementLocked=false
    log.token={}
    assert(a.copyApply.disabled())
    a.destinations.set(nil,"guild",true)
    a.copyApply.func()
    assert(called)
    a.target.set(nil,"guild")
    a.match.func()
    a.source.set(nil,"main")
    room.token={}
    assert(a.apply.disabled() and a.title.name():find("Choose another window.",1,true))
    a.cancel.func()
    assert(a.cancel.hidden() and not a.target.hidden() and a.target.get()=="",
      "Cancel must still exit when the selected window was recycled")
    assert(a.width.disabled() and not a.summary.hidden())
    assert(a.target.values()[a.target.get()]=="Choose another window." and #a.target.sorting()==3,
      "Reused destination did not return to a named placeholder")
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
        assert(a.target.get()=="main" and a.source.get()=="" and not C.inspector.source and
          (action=="source" and a.apply or a.copyApply).disabled(),
          "Recycled "..row.kind.." accepted in "..action)
        assert(current~=stale and not a.destinations.get(nil,stale))
        field.set(nil,current,true)
        if action=="destinations" then
          assert(field.get(nil,current) and not a.copyApply.disabled())
          field.set(nil,stale,false)
          assert(field.get(nil,current))
        else
          assert(field.get()==current)
        end
        -- A valid selection can go stale while the user is reading the preview.
        row.token={}
        if action=="source" then
          assert(field.get()=="" and a.apply.disabled() and a.preview.hidden())
          a.apply.func()
        elseif action=="destinations" then
          assert(not field.get(nil,current) and a.copyApply.disabled())
          a.copyApply.func()
        else
          assert(field.get()=="" and a.width.disabled())
        end
      end
    end
    -- Submit a pending numeric edit after losing the original target or edit permission.
    C:InspectWindow("main")
    assert(a.target.get()=="main" and a.width.get()=="713" and a.height.get()=="300")
    for _,pair in ipairs({{"width","height"},{"lock","idle"}}) do
      local left,right=a[pair[1]],a[pair[2]]
      assert(left.order+1==right.order and left.relWidth+right.relWidth<=1)
    end
    local commit=a.width.set
    a.lock.set(nil,true)
    commit(nil,"401")
    assert(a.width.get()=="713")
    a.lock.set(nil,false)
    a.target.set(nil,choice(a.target,group.name))
    local stale=a.width.set
    group.token={}
    stale(nil,"401")
    assert(a.target.get()=="" and a.width.get()=="" and a.width.disabled())
    a.target.set(nil,"guild")
    assert(a.width.get()=="410" and a.height.get()=="240")
    a.match.func()
    assert(a.source.values().main=="General  713 × 300" and a.axis.get()=="both")
    a.source.set(nil,"main")
    a.axis.set(nil,"width")
    a.keep.set(nil,true)
    assert(a.apply.name()=="Link width" and a.cancel.name=="Cancel" and not a.cancel.hidden())
    a.apply.func()
    assert(not a.unlinkWidth.hidden() and a.source.hidden() and a.target.get()=="guild")
    """)


if __name__ == "__main__":
    run()
