"""The two settings hosts share a wrapping, reusable disclosure button."""
from work.settings_fixture import enable_inputs, register_ellesmere, root, settings_runtime


def run():
    lua = settings_runtime()
    lua.execute("""
    args={detail={type="toggle",order=2,name="Detail",get=function() return false end}}
    core:AddDisclosure(args,"more",1,"Show details","Hide details",{"detail"})
    assert(args.more.dialogControl=="SunderDisclosure" and args.more.width=="full")
    options.args.chat.args.windows={type="group",name="Details",args=args}
    """)
    register_ellesmere(lua)
    lua.execute('assert(renderNative("chat","Details")["Show details"])')
    enable_inputs(lua)
    lua.execute("""
    UIParent=CreateFrame("Frame")
    local frame=getmetatable(UIParent).__index
    function frame:GetWidth() return self.width or 300 end
    function frame:GetHeight() return self.height end
    function frame:GetParent() return self.parent end
    function frame:SetParent(parent) self.parent=parent end
    function frame:SetTexture(file) self.file=file end
    function frame:SetVertexColor() end
    function frame:SetTextColor(...) self.color={...} end
    function frame:SetEnabled(value) self.enabled=value end
    function frame:Show() self.shown=true end
    function frame:Hide() self.shown=false; self:fire("OnHide") end
    function frame:GetStringHeight() return self.width<100 and 42 or 18 end
    local gui=core.Libs.AceGUI
    function gui:RegisterWidgetType(name,constructor)
      assert(name=="SunderDisclosure")
      build=constructor
    end
    function gui:RegisterAsWidget(widget) return widget end
    """)
    component = "Sunder/Components/OptionDisclosure.lua"
    lua.execute((root / component).read_text(encoding="utf-8"), "Sunder", lua.globals().vars, name=component)
    lua.execute("""
    local widget=build()
    function widget:GetUserData(key) assert(key=="option"); return args.more end
    function widget:Fire(event) if event=="OnClick" then args.more.func() end end
    widget:OnAcquire()
    widget:SetText(args.more.name())
    widget:SetDisabled(false)
    widget:SetCustomData(args.more.arg)
    widget:OnWidthSet(115)
    local button=widget.frame
    assert(button.height>=42 and button.icon.file:find("collapse%-down"))
    widget:OnWidthSet(310)
    assert(button.height==28)
    local resting=button.label.color[2]
    button:fire("OnEnter")
    assert(button.label.color[2]>resting)
    button:fire("OnMouseDown","LeftButton")
    assert(button.label.color[2]<resting)
    widget:OnRelease()
    widget:OnAcquire()
    assert(button.label.color[2]==resting)
    widget:SetText(args.more.name())
    widget:SetDisabled(true)
    widget:SetCustomData(args.more.arg)
    button:fire("OnClick")
    assert(args.detail.hidden() and not button.enabled)
    widget:SetDisabled(false)
    button:fire("OnClick")
    assert(not args.detail.hidden())

    local page=nativeModules.chat
    local parent=CreateFrame("Frame")
    controls={}
    page.buildPage("Details",parent,0)
    local row=parent.accept
    assert(row.label.text=="Hide details" and row.icon.file:find("collapse%-up"))
    assert(controls.Detail)
    local changes=0
    function EllesmereUI.GetActiveModule() return "chat" end
    function EllesmereUI.GetPluginModuleKey(id,key) return key end
    function EllesmereUI:RefreshPage(rebuild)
      assert(rebuild)
      changes=changes+1
    end
    row:fire("OnClick")
    assert(args.detail.hidden() and changes==1)
    local nextParent=CreateFrame("Frame")
    page.buildPage("Details",nextParent,0)
    assert(row.parent==nextParent and row.label.text=="Show details" and row.shown)
    args.more.disabled=true
    page.buildPage("Details",nextParent,0)
    assert(not row.enabled)
    row:fire("OnClick")
    assert(changes==1)
    args.more.disabled=false
    args.more.hidden=true
    page.buildPage("Details",nextParent,0)
    assert(not row.shown)
    row:fire("OnClick")
    assert(changes==1)
    """)
