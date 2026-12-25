"""Exercise wrapping and reuse of the Sunder disclosure widget."""
from work.option_action_cases import check_option_release
from work.settings_fixture import enable_inputs, root, settings_runtime


def run():
    lua = settings_runtime()
    lua.execute("""
    args={detail={type="toggle",order=2,name="Detail",get=function() return false end}}
    core:AddDisclosure(args,"more",1,"Show details","Hide details",{"detail"})
    assert(args.more.dialogControl=="SunderDisclosure" and args.more.width=="full")
    """)
    enable_inputs(lua)
    lua.execute("""
    UIParent=CreateFrame("Frame")
    local frame=getmetatable(UIParent).__index
    function frame:GetWidth() return self.width or 300 end
    function frame:GetHeight() return self.height end
    function frame:GetParent() return self.parent end
    function frame:SetParent(parent) self.parent=parent end
    function frame:SetTexture(file) self.file=file end
    function frame:SetVertexColor(...) self.color={...} end
    function frame:SetColorTexture(...) self.color={...} end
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
    function gui:RegisterAsWidget(widget) widget.frame.obj=widget; return widget end
    """)
    component = "Sunder/Components/OptionDisclosure.lua"
    lua.execute((root / component).read_text(encoding="utf-8"), "Sunder", lua.globals().vars, name=component)
    check_option_release(lua)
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
    core.db.profile.tabHighlightTextColor={r=.2,g=.7,b=.9,a=1}
    local resting=button.label.color[2]
    button:fire("OnEnter")
    assert(button.label.color[2]>resting)
    assert(button.icon.color[3]>button.icon.color[1],"Disclosure ignores custom accent")
    button:fire("OnMouseDown","LeftButton")
    assert(button.label.color[2]<resting)
    widget:OnRelease()
    widget:OnAcquire()
    assert(button.label.color[2]==resting)
    widget:SetText(args.more.name())
    widget:SetDisabled(true)
    widget:SetCustomData(args.more.arg)
    button:fire("OnClick")
    button:fire("OnEnter")
    button:fire("OnMouseDown","LeftButton")
    assert(not button.hover and not button.pressed and button.label.color[1]==.55)
    assert(args.detail.hidden() and not button.enabled)
    widget:SetDisabled(false)
    button:fire("OnClick")
    assert(not args.detail.hidden())

    widget:OnRelease()
    button:fire("OnClick")
    assert(not args.detail.hidden() and button.label.text=="" and not button.shown)
    widget:OnAcquire()
    widget:SetText(args.more.name())
    widget:SetCustomData(args.more.arg)
    assert(button.enabled and button.label.text=="Hide details" and button.icon.file:find("collapse%-up"))
    button:fire("OnClick")
    assert(args.detail.hidden())
    """)

    lua.execute("""
    local frame=getmetatable(UIParent).__index
    function frame:SetFrameStrata() popup=self end
    function frame:SetClampedToScreen() end
    function frame:SetShown(value) self.shown=value end
    function frame:RegisterForClicks(event) self.click=event end
    function frame:SetCursorPosition() end
    core.db.char.whisperFavorites={a="Roan Lake",b="Roan Oak"}
    local box=CreateFrame("EditBox")
    local commits=0
    box:SetScript("OnEnterPressed",function() commits=commits+1 end)
    core:BindCharacterInput(box)
    box:SetText("roan ")
    box:fire("OnTextChanged",true)
    local first,second=popup.rows[1],popup.rows[2]
    assert(first.accent.shown and first.accent.color[3]>first.accent.color[1])
    second:fire("OnEnter")
    assert(not first.accent.shown and second.accent.shown)
    assert(second.marker and second.marker.shown and not first.marker.shown,
      "The current suggestion needs a visible shape as well as color")
    second:fire("OnMouseDown","LeftButton")
    assert(second.click=="LeftButtonDown")
    second:fire("OnClick")
    assert(not popup.shown and box.text:find("Roan Oak",1,true) and commits==0)
    box:SetText("roan ")
    box:fire("OnTextChanged",true)
    assert(first.accent.shown and not second.accent.shown)
    box:fire("OnHide")
    second:fire("OnClick")
    assert(not popup.shown and commits==0 and box.text=="roan ")
    """)
