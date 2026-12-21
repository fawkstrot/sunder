"""AceConfig actions keep their activation contract, legibility and pooled state."""
from work.settings_fixture import enable_inputs, register_ellesmere, root, settings_runtime


def run():
    lua = settings_runtime()
    register_ellesmere(lua)
    enable_inputs(lua)
    lua.execute("""
    UIParent=CreateFrame("Frame")
    local frame=getmetatable(UIParent).__index
    function frame:GetWidth() return self.width or 300 end
    function frame:GetHeight() return self.height end
    function frame:GetStringHeight() return math.ceil(self:GetStringWidth()/self.width)*18 end
    function frame:SetTexture(path) self.file=path end
    function frame:SetVertexColor(...) self.tint={...} end
    function frame:SetTextColor(...) self.tint={...} end
    function frame:SetEnabled(enabled) self.enabled=enabled end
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
    lua.execute("""
    local widget=build()
    local row,option,events=widget.frame,{},{}
    core.optionActionIcons={[option]="search"}
    function widget:GetUserData(key) assert(key=="option"); return option end
    function widget:Fire(event) events[event]=(events[event] or 0)+1 end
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
    local idle=row.label.tint[2]
    row:fire("OnEnter")
    assert(row.label.tint[2]>idle)
    row:fire("OnMouseDown","LeftButton")
    assert(row.label.tint[2]<idle)
    row:fire("OnMouseUp","LeftButton")
    row:fire("OnClick","LeftButton")
    row:fire("OnLeave")
    assert(focusCleared and events.OnClick==1 and events.OnEnter==1 and events.OnLeave==1)
    widget:SetDisabled(true)
    local disabled=row.label.tint[1]
    row:fire("OnEnter")
    row:fire("OnClick","LeftButton")
    assert(disabled<idle and row.label.tint[1]==disabled and events.OnClick==1 and not row.enabled)
    widget:OnRelease()
    widget:OnAcquire()
    assert(row.enabled and row.label.tint[2]==idle and row.label.text=="")
    widget:SetText("Help")
    widget:OnWidthSet(120)
    assert(not row.icon.shown and row.height==32 and row.label.width>120-24)
    """)
