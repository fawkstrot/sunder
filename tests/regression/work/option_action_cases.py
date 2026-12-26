"""AceConfig actions keep their activation contract, legibility and pooled state."""
from work.settings_fixture import enable_inputs, root, settings_runtime


def check_option_release(lua):
    lua.execute("""
    local widget=build()
    local row,option,clicks=widget.frame,{},0
    function widget:GetUserData() return option end
    function widget:Fire(event) if event=="OnClick" then clicks=clicks+1 end end
    local function bind()
      widget:SetDisabled(false)
      widget:SetText("Settings")
      widget:SetCustomData("primary")
      row:Show()
    end
    local function release()
      row:fire("OnMouseUp","LeftButton")
      row:fire("OnClick","LeftButton")
    end
    widget:OnAcquire()
    bind()
    -- Every Ace execute row shares hover behavior, including text-only actions
    -- and a disclosure rebound after it expands.
    local dialog=core.Libs.AceConfigDialog
    local old=dialog.tooltip
    local tip={lines=1,shown=true,owner=row}
    function tip:GetOwner() return self.owner end
    function tip:NumLines() return self.lines end
    function tip:Hide() self.shown=false end
    dialog.tooltip=tip
    function row.label:IsTruncated() return self.clipped or false end
    row:fire("OnEnter")
    assert(not tip.shown,widget.type.." covered the adjacent setting with its own title")
    tip.shown=true; row.label.clipped=true; row:fire("OnEnter")
    assert(tip.shown,"Retain a clipped label")
    tip.lines=2; row.label.clipped=false; row:fire("OnEnter")
    assert(tip.shown,"Retain descriptive help")
    tip.lines=1; option.tooltipHyperlink="item:12360"; row:fire("OnEnter")
    assert(tip.shown,"Do not dismiss an item tooltip")
    option.tooltipHyperlink=nil; tip.owner={}; row:fire("OnEnter")
    assert(tip.shown,"Do not hide another widget's help")
    row:fire("OnLeave")
    dialog.tooltip=old
    for _,scenario in ipairs({"pool","leave","disable","rebind"}) do
      local before=clicks
      row:fire("OnMouseDown","LeftButton")
      if scenario=="pool" then
        row:Hide() -- AceGUI:Release hides the frame first.
        widget:OnRelease()
        widget:OnAcquire()
        option={}
        bind()
      elseif scenario=="leave" then
        row:fire("OnLeave")
        row:fire("OnEnter")
      elseif scenario=="disable" then
        widget:SetDisabled(true)
        widget:SetDisabled(false)
      else
        option={}
        bind()
      end
      release()
      assert(clicks==before,widget.type.." activated after "..scenario)
      row:fire("OnMouseDown","LeftButton")
      bind()
      release()
      assert(clicks==before+1,"An unchanged control must still activate")
      row:fire("OnClick")
      assert(clicks==before+2,"Allow activation without a mouse press")
    end
    """)


def run():
    lua = settings_runtime()
    enable_inputs(lua)
    lua.execute("""
    UIParent=CreateFrame("Frame")
    local frame=getmetatable(UIParent).__index
    function frame:GetWidth() return self.width or 300 end
    function frame:GetHeight() return self.height end
    function frame:GetStringHeight() return math.ceil(self:GetStringWidth()/self.width)*18 end
    function frame:SetColorTexture(...) self.rgba={...} end
    function frame:SetTexture(path) self.file=path end
    function frame:SetVertexColor(...) self.tint={...} end
    function frame:SetTextColor(...) self.tint={...} end
    function frame:SetEnabled(enabled) self.enabled=enabled end
    function frame:SetMotionScriptsWhileDisabled(value) self.disabledMotion=value end
    function frame:Show() self.shown=true end
    function frame:Hide() self.shown=false; self:fire("OnHide") end
    local gui=core.Libs.AceGUI
    function gui:ClearFocus() focusCleared=true end
    function gui:RegisterWidgetType(name,constructor)
      assert(name=="SunderAction")
      build=constructor
    end
    function gui:RegisterAsWidget(widget) widget.frame.obj=widget; return widget end
    """)
    component = "Sunder/Components/OptionAction.lua"
    lua.execute((root / component).read_text(encoding="utf-8"), "Sunder", lua.globals().vars, name=component)
    check_option_release(lua)
    lua.execute("""
    local widget=build()
    local row,option,events=widget.frame,{},{}
    core.optionActionIcons[option]="search"
    function widget:GetUserData(key) assert(key=="option"); return option end
    function widget:Fire(event) events[event]=(events[event] or 0)+1 end
    function widget:SetWidth(w) self.frame:SetWidth(w); self:OnWidthSet(w) end
    widget:OnAcquire()
    widget:SetText("Nachrichten durchsuchen")
    row:SetWidth(0)
    widget:SetCustomData("navigation")
    assert(row.height==32)
    row:SetWidth(120)
    widget:OnWidthSet(120)
    widget:SetDisabled(false)
    widget:SetCustomData("openWindow")
    assert(row.icon.shown and row.icon.file:find("search%.tga$"))
    assert(row.height>32 and row.label.width<=120-24)
    widget:OnWidthSet(310)
    assert(row.height==32)
    assert(row.edge.alpha==0 and row.fill.alpha==0 and row.label.horizontal=="LEFT", "Flat Home shortcut at rest")
    core.db.profile.tabHighlightTextColor={r=.2,g=.7,b=.9,a=1}
    local idle=row.label.tint[2]
    row:fire("OnEnter")
    assert(row.label.tint[2]>idle and row.fill.alpha>0 and row.edge.alpha==0)
    assert(row.fill.rgba[3]>row.fill.rgba[1],"Home hover ignores custom accent")
    row:fire("OnMouseDown","LeftButton")
    assert(row.label.tint[2]<idle)
    row:fire("OnMouseUp","LeftButton")
    row:fire("OnClick","LeftButton")
    row:fire("OnLeave")
    assert(focusCleared and events.OnClick==1 and events.OnEnter==1 and events.OnLeave==1)
    row:fire("OnEnter")
    row:fire("OnMouseDown","LeftButton")
    local homeOption=option
    option={}
    widget:SetCustomData("secondary")
    assert(not row.hover and not row.pressed and not row.icon.shown and row.label.tint[2]==.87,
      "Role change kept Home feedback")
    row:fire("OnMouseUp","LeftButton")
    row:fire("OnClick","LeftButton")
    assert(events.OnClick==1,"Release after rebind fired a replacement action")
    row:fire("OnMouseDown","LeftButton")
    row:fire("OnMouseUp","LeftButton")
    row:fire("OnClick","LeftButton")
    assert(events.OnClick==2,"Fresh press should activate the new action")
    option=homeOption
    widget:SetCustomData("openWindow")
    widget:SetDisabled(true)
    local disabled=row.label.tint[1]
    row:fire("OnEnter")
    row:fire("OnClick","LeftButton")
    assert(not row.hover and not row.pressed)
    assert(disabled<idle and row.label.tint[1]==disabled and events.OnClick==2 and not row.enabled)
    widget:OnRelease()
    widget:OnAcquire()
    assert(row.enabled and row.label.tint[2]==.87 and row.label.text=="")
    assert(row.edge.alpha==1 and row.fill.alpha==1 and not row.glyph)
    widget:SetText("Help")
    widget:OnWidthSet(120)
    assert(not row.icon.shown and row.height==32 and row.label.width>120-24)
    widget:OnRelease()
    widget:OnAcquire()
    option=options.args.chat.args.windows.args.inspector.args.apply
    widget:SetWidth(160)
    widget:SetText("Copy just this one time")
    widget:SetCustomData("matchApply")
    assert(row:GetWidth()>160 and row:GetWidth()<=230 and row:GetHeight()==32,
      "Make room for a longer primary label before wrapping it")
    widget:SetWidth(160)
    widget:SetText("Link width")
    widget:SetCustomData("matchApply")
    local bright=row.label.tint[2]
    option=options.args.chat.args.windows.args.inspector.args.cancel
    widget:SetCustomData("matchCancel")
    assert(bright>row.label.tint[2] and not row.glyph and row.edge.alpha==1)
    widget:OnRelease()
    widget:OnAcquire()
    assert(row.label.tint[2]==.87,"Match button colors leaked into another action")
    widget:SetCustomData("destructive")
    local danger=row.label.tint[2]
    assert(danger<.8 and row.label.tint[1]==1 and row.edge.alpha==1)
    row:fire("OnEnter")
    assert(row.label.tint[2]>danger and row.label.tint[2]<.96)
    row:fire("OnMouseDown","LeftButton")
    assert(row.label.tint[2]<danger)
    widget:SetDisabled(true)
    row:fire("OnClick","LeftButton")
    assert(events.OnClick==2 and row.label.tint[1]==.55)
    widget:OnRelease()
    widget:OnAcquire()
    assert(row.label.tint[2]==.87 and not row.role)
    """)

    lua.execute("""
    local home=options.args.home.args
    local widget=build()
    local row=widget.frame
    local option
    function widget:GetUserData(key) assert(key=="option"); return option end
    function widget:GetUserDataTable() return {"home",option=option} end
    function widget:SetWidth(w) row:SetWidth(w); self:OnWidthSet(w) end
    local function caption()
      return type(option.name)=="function" and option.name() or option.name
    end
    local tooltip
    function widget:Fire(event)
      if event=="OnClick" then option.func()
      elseif event=="OnEnter" then
        tooltip=option.desc
        if type(tooltip)=="function" then tooltip=tooltip() end
      elseif event=="OnLeave" then tooltip=nil end
    end
    for _,key in ipairs({"whispers","favorites","guild","party","search","history","windows","appearance"}) do
      option=home[key]
      assert(option.dialogControl==widget.type and option.width=="relative" and option.relWidth==.49)
      widget:OnAcquire()
      widget:SetText(caption())
      widget:SetCustomData(option.arg)
      widget:SetWidth(180)
      assert(row.glyph and row.icon.shown and row.label.text==caption() and row.label.horizontal=="LEFT")
      if key=="whispers" or key=="guild" or key=="party" then
        assert(row.icon.file:match(key.."%.tga$"),"wrong Home shortcut glyph for "..key)
      end
      if key=="party" then
        local dialog=core.Libs.AceConfigDialog
        local registry=core.Libs.AceConfigRegistry
        local oldNotify=registry.NotifyChange
        registry.NotifyChange=function() error("Group mode rebuilt the settings panel") end
        dialog.OpenFrames={Sunder={children={widget}}}
        modules.PartyChat.raid=true
        core:RefreshFeatureOptions("home",true)
        assert(row.glyph=="raid" and row.icon.file:match("raid%.tga$") and row.label.text=="Open Raid Chat",
          "Home kept the Party shortcut during raid conversion")
        widget:OnRelease()
        widget:OnAcquire()
        widget:SetText(caption())
        widget:SetCustomData(option.arg)
        widget:SetWidth(180)
        assert(row.glyph=="raid" and row.label.text=="Open Raid Chat","opening Home while in a raid")
        dialog.OpenFrames=nil
        dialog.BlizOptions={Sunder={SunderSettingsWindow={children={widget}}}}
        modules.PartyChat.raid=false
        core:RefreshFeatureOptions("home",true)
        assert(row.glyph=="party" and row.icon.file:match("party%.tga$") and row.label.text=="Open Party Chat",
          "Home kept the Raid shortcut after leaving a raid")
        dialog.BlizOptions=nil
        registry.NotifyChange=oldNotify
      end
      assert(row.edge.alpha==0 and row.fill.alpha==0 and row.label.width<180 and row:GetHeight()>=32)
      widget:OnRelease()
    end
    local calls=0
    function modules.Whispers:OpenMessages() calls=calls+1;return true end
    option=home.whispers
    widget:OnAcquire()
    widget:SetText(option.name)
    widget:SetCustomData(option.arg)
    widget:SetDisabled(option.disabled())
    row:fire("OnClick","LeftButton")
    assert(calls==1)
    core.db.profile.whispers.enabled=false
    widget:SetDisabled(option.disabled())
    if row.enabled or row.disabledMotion then row:fire("OnEnter") end
    assert(tooltip==home.whisperHelp.name() and row.fill.alpha==0,"Disabled Whispers must receive hover")
    row:fire("OnLeave")
    assert(not tooltip)
    row:fire("OnClick","LeftButton")
    assert(calls==1 and not row.enabled and not row.hover and row.fill.alpha==0)
    core.db.profile.whispers.enabled=true
    widget:SetDisabled(option.disabled())
    assert(row.enabled and row.fill.alpha==0)
    -- Ace shows a one-line tooltip for an action with no description.
    local dialog=core.Libs.AceConfigDialog
    local old=dialog.tooltip
    local tip={lines=1,shown=true,owner=row}
    function tip:GetOwner() return self.owner end
    function tip:NumLines() return self.lines end
    function tip:Hide() self.shown=false end
    dialog.tooltip=tip
    function row.label:IsTruncated() return self.clipped or false end
    row:fire("OnEnter")
    assert(not tip.shown,"A visible shortcut should not cover its neighbor with the same title")
    tip.shown=true; row.label.clipped=true; row:fire("OnEnter")
    assert(tip.shown,"A clipped action still needs its title")
    tip.lines=2; row.label.clipped=false; row:fire("OnEnter")
    assert(tip.shown,"Help on a shortcut must remain")
    tip.lines=1; tip.owner={}; row:fire("OnEnter")
    assert(tip.shown,"Another widget owns this tooltip")
    row:fire("OnLeave")
    dialog.tooltip=old
    widget:OnRelease()
    assert(not row.disabledMotion)
    option=home.search
    widget:OnAcquire()
    widget:SetText(option.name)
    widget:SetCustomData(option.arg)
    row:fire("OnEnter")
    assert(tooltip=="Search all history")
    row:fire("OnLeave")
    widget:OnRelease()

    local fields=options.args.chat.args.windows.args.inspector.args
    fields.target.set(nil,"messages")
    fields.match.func()
    assert(fields.apply.disabled() and not fields.cancel.hidden() and fields.apply.name()=="Copy once")
    fields.source.set(nil,"main")
    fields.axis.set(nil,"width")
    fields.keep.set(nil,true)
    assert(not fields.apply.disabled() and fields.apply.name()=="Link width")
    fields.cancel.func()
    assert(fields.cancel.hidden() and fields.target.get()=="messages" and not fields.width.disabled())

    local launcher=core.Components.CreateOptionAction(UIParent)
    launcher:Bind("Open Sunder settings",nil,function() calls=calls+1 end,120,"primary")
    launcher:Show()
    assert(launcher:GetHeight()>32 and not launcher.icon.shown)
    launcher:fire("OnEnter")
    launcher:fire("OnMouseDown","LeftButton")
    launcher:Hide()
    assert(not launcher.hover and not launcher.pressed)
    launcher:Bind("Open Sunder settings",nil,function() calls=calls+2 end,260,"primary")
    launcher:Show()
    assert(launcher:GetHeight()==32)
    launcher:fire("OnClick","LeftButton")
    assert(calls==3)
    """)

    # Ace applies GameFontHighlight after setting text. Its justification can
    # replace the one from OnAcquire. Keep only Sunder descriptions aligned.
    lua.execute("""
    local gui=core.Libs.AceGUI
    gui.WidgetRegistry={Label=function()
      local label={type="Label"}
      function label:SetFontObject(font) self.font=font; self.justify="CENTER" end
      function label:SetJustifyH(value) self.justify=value end
      return label
    end}
    function gui.WidgetRegistry.Heading()
      local frame=CreateFrame("Frame")
      local heading={type="Heading",frame=frame,label=frame:CreateFontString(),
                     left=frame:CreateTexture(),right=frame:CreateTexture()}
      function heading:OnAcquire()
        self.label:SetPoint("CENTER",self.frame,"CENTER")
        self.label:SetJustifyH("CENTER")
        self.left:Show()
        self.right:SetAlpha(1)
      end
      return heading
    end
    GameFontNormal,GameFontHighlight="Normal","Highlight"
    local function field()
      local label=CreateFrame("Frame"):CreateFontString()
      function label:SetFontObject(font) self.font=font end
      return label
    end
    function gui.WidgetRegistry.Dropdown()
      return {type="Dropdown",label=field(),text=field()}
    end
    function gui.WidgetRegistry.LSM30_Font()
      local button={}
      function button:HookScript(event,fn) self[event]=fn end
      return {type="LSM30_Font",frame={dropButton=button,label=field(),text=field()}}
    end
    gui.WidgetRegistry["Dropdown-Item-Toggle"]=function()
      return {type="Dropdown-Item-Toggle",text=field()}
    end
    function gui.WidgetRegistry.EditBox()
      return {type="EditBox",label=field()}
    end
    function gui.WidgetRegistry.Slider()
      return {type="Slider",editbox=field(),lowtext=field(),hightext=field()}
    end
    function gui.WidgetRegistry.MultiLineEditBox()
      local box={}
      function box:SetJustifyH(v) self.h=v end
      function box:SetJustifyV(v) self.v=v end
      local editor={type="MultiLineEditBox",editBox=box,label=field(),numlines=5}
      function editor:SetLabel(name) self.labelHeight=name~="" and 10 or 0 end
      function editor:SetNumLines(n) self.height=n*14+41+self.labelHeight end
      return editor
    end
    function gui:RegisterWidgetType(name,constructor)
      assert(name:match("^Sunder") and not self.WidgetRegistry[name])
      self.WidgetRegistry[name]=constructor
    end
    """)
    component = "Sunder/Components/OptionText.lua"
    lua.execute((root / component).read_text(encoding="utf-8"), "Sunder", lua.globals().vars, name=component)
    lua.execute("""
    local args={single={type="input"},list={type="input",multiline=3},standard={type="description"},custom={type="description",dialogControl="SunderChatPreview"},
      other={type="description",control="Other"},heading={type="header"}}
    args.detail={type="description",fontSize="small"}
    args.value={type="select"}
    args.styled={type="select",itemControl="PreviewItem"}
    args.radio={type="select",style="radio"}
    args.lsm={type="select",dialogControl="LSM30_Font"}
    args.range={type="range"}
    local confirm=function() return true end
    args.remove={type="execute",confirm=confirm,arg="destructive"}
    args.apply={type="execute",confirm=true}
    core:PrepareOptions({args={child={type="group",args=args}}})
    assert(args.standard.fontSize=="medium" and args.detail.fontSize=="small" and not args.custom.fontSize)
    assert(args.remove.dialogControl=="SunderAction" and args.remove.confirm==confirm and args.remove.arg=="destructive")
    assert(args.apply.dialogControl=="SunderAction" and args.apply.confirm==true and not args.apply.arg)
    assert(args.standard.dialogControl=="SunderOptionLabel" and not args.heading.dialogControl)
    assert(args.custom.dialogControl=="SunderChatPreview" and not args.other.dialogControl)
    local widgets=core.Libs.AceGUI.WidgetRegistry
    assert(args.single.dialogControl and args.list.dialogControl=="SunderMultiline")
    assert(not args.radio.dialogControl and args.lsm.dialogControl=="LSM30_Font")
    local font=widgets[core.OptionFont]()
    local stock=widgets.LSM30_Font()
    assert(font.frame.label.font=="Normal" and font.frame.text.font=="Highlight")
    assert(not stock.frame.dropButton.OnClick and not stock.frame.text.font)
    local ink={}
    function ink:SetColorTexture(...) self.rgba={...} end
    font.dropdown={bgTex=ink}
    assert(font.frame.dropButton.OnClick, "The font preview menu must cover text beneath it")
    font.frame.dropButton.OnClick()
    assert(ink.rgba[4]==1 and ink.rgba[1]<.2)
    font.dropdown=nil
    font.frame.dropButton.OnClick()
    local dropdown=widgets[args.value.dialogControl]()
    assert(dropdown.type==args.value.dialogControl and dropdown.label.font=="Normal" and dropdown.text.font=="Highlight")
    local item=widgets[args.value.itemControl]()
    assert(item.type==args.value.itemControl and item.text.font=="Highlight" and item.text.horizontal=="LEFT")
    assert(not widgets["Dropdown-Item-Toggle"]().text.font and args.styled.itemControl=="PreviewItem")
    assert(not widgets.Dropdown().text.font and not widgets.EditBox().label.font)
    assert(widgets[args.single.dialogControl]().label.font=="Normal")
    local slider=widgets[args.range.dialogControl]()
    assert(slider.editbox.font=="Highlight" and slider.editbox.height>=16 and not widgets.Slider().editbox.font)
    local heading,original=widgets.SunderHomeHeading(),widgets.Heading()
    original:OnAcquire()
    for i=1,2 do
      heading:OnAcquire()
      assert(heading.type=="SunderHomeHeading" and heading.label.horizontal=="LEFT")
      assert(heading.label.point[1]=="LEFT" and not heading.left.shown and heading.right.alpha==.33)
      assert(original.label.horizontal=="CENTER" and original.left.shown and original.right.alpha==1)
    end
    local list,foreign=widgets.SunderMultiline(),widgets.MultiLineEditBox()
    assert(list.type=="SunderMultiline" and list.editBox.h=="LEFT" and list.editBox.v=="TOP")
    assert(foreign.type=="MultiLineEditBox" and not foreign.editBox.h and not foreign.editBox.v)
    list:SetLabel("Paste")
    assert(list.label.font=="Normal" and list.labelHeight>=14 and list.height==111+list.labelHeight)
    list:SetLabel("")
    assert(list.labelHeight==0 and not foreign.label.font)
    local mine,plain=widgets.SunderOptionLabel(),widgets.Label()
    assert(mine.type=="SunderOptionLabel" and plain.type=="Label")
    for _,font in ipairs({"Highlight","Large","Small"}) do
      mine:SetFontObject(font); plain:SetFontObject(font)
      assert(mine.font==font and mine.justify=="LEFT" and plain.justify=="CENTER")
    end
    """)

    lua.execute("""
    local list=core.Libs.AceGUI.WidgetRegistry.SunderMultiline()
    -- Simulate AceConfig's two rejection hosts and synchronous success refresh.
    local translated="Das Profil konnte nicht gelesen werden."
    core:RegisterInterfaceTranslations(core.Locale,{["Invalid Sunder profile string."]=translated})
    local transfer=options.args.profile.args.transfer.args
    local paste=transfer.importText
    local host={type="Frame",statustext=CreateFrame("Frame"):CreateFontString()}
    function host:SetStatusText(text) self.statustext:SetText(text) end
    local status=host.statustext
    local reason,calls,modal=nil,0,nil
    list.frame,list.button,list.events=CreateFrame("Frame"),CreateFrame("Button"),{}
    list.button:SetWidth(56)
    function list.button:Enable() self.enabled=true end
    function list:GetUserData(key) assert(key=="rootframe"); return self.host end
    function list:SetCallback(event,fn) self.events[event]=fn end
    function list:OnRelease() self.released=true end
    local function release()
      list.events.OnRelease(list,"OnRelease")
      list:OnRelease()
      list.events={}
      list.button.enabled=false
      assert(list.cleaned and list.released and not list.OnWidthSet)
    end
    local function accept(widget,event,text)
      calls=calls+1
      reason=paste.validate({},text)
      if type(reason)=="string" then
        if widget.host.SetStatusText then widget.host:SetStatusText(widget.host.override or reason)
        else modal=reason end
        return true
      end
      paste.set({},text)
      release()
    end
    local function bind(root)
      list.host,list.released,list.cleaned=root,false,false
      list:SetCallback("OnRelease",function() list.cleaned=true end)
      list:SetCallback("OnEnterPressed",accept)
      list:SetCustomData(paste.arg)
    end
    local function submit(text) return list.events.OnEnterPressed(list,"OnEnterPressed",text) end
    local function edit(text) list.events.OnTextChanged(list,"OnTextChanged",text) end
    local function resize(width)
      list.frame:SetWidth(width)
      if list.OnWidthSet then list:OnWidthSet(width) end
    end
    local region=getmetatable(list.frame).__index
    function region:IsShown() return self.shown end
    function region:IsTruncated() return self.clipped or false end
    bind(host)
    resize(600)
    assert(submit("bad") and calls==1 and paste.get()=="bad")
    local hint=list.frame.label
    assert(hint and hint.shown and hint.text==reason and reason==translated and hint.anchors.LEFT[2]==list.button,
      "Rejected paste needs its translated warning beside Accept")
    assert(not status.text,"AceConfig already displayed the same warning in the footer")
    edit("bad")
    assert(hint.shown and hint.text==reason,"A queued edit for the same rejected value cleared the hint")
    resize(120)
    assert(not hint.shown and status.text==reason)
    resize(600)
    assert(hint.shown and not status.text)
    release()
    assert(not hint.shown and not status.text)
    bind(host)
    assert(list.button.enabled and paste.get()=="bad","Preserve the pending draft on reacquire")
    assert(hint.shown and hint.text==reason,"A layout refresh lost the rejection for a pending draft")
    hint.clipped=true
    assert(submit("bad") and not hint.shown and status.text==reason)
    edit("edited")
    assert(not status.text and paste.get()=="edited" and calls==2)
    assert(submit("edited") and status.text==reason)
    host:SetStatusText("Other")
    edit("retry")
    assert(status.text=="Other" and not hint.shown)
    hint.clipped=false
    host.override="Other"
    assert(submit("retry") and status.text=="Other" and not hint.shown)
    host.override=nil
    assert(submit("retry") and hint.shown and list.frame.label==hint)
    local valid=assert(modules.ProfileTransfer:Export({bodyPadding=14}))
    edit(valid)
    assert(not hint.shown and paste.get()==valid and calls==5 and transfer.replaceProfile.disabled())
    assert(not submit(valid) and list.released and not status.text and not transfer.replaceProfile.disabled())
    bind({})
    assert(submit("bad") and modal==reason and not hint.shown and calls==7)
    release()
    bind(host)
    resize(120)
    assert(submit("bad") and status.text==reason)
    host:SetStatusText()
    resize(600)
    assert(not hint.shown and not status.text,"Never revive a retired footer warning")
    resize(120)
    assert(submit("bad") and status.text==reason)
    release()
    assert(not status.text and not hint.shown)
    host.type="Window"
    bind(host)
    resize(600)
    assert(submit("bad") and status.text==reason and not hint.shown)
    release()
    assert(status.text==reason,"Leave another host's footer alone")
    """)
