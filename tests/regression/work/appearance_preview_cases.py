"""Live Appearance sample shared by standalone and embedded settings."""
from work.settings_fixture import enable_inputs, register_ellesmere, root, settings_runtime


def run():
    lua = settings_runtime()
    lua.execute("""
    assert(core.Components.CreateChatAppearancePreview, "missing shared chat preview")
    assert(not core.Components.CreateChatAppearancePreview({}))
    """)
    register_ellesmere(lua)
    enable_inputs(lua)
    lua.execute("""
    local frame=getmetatable(CreateFrame("Frame")).__index
    function frame:GetWidth() return self.width or 300 end
    function frame:GetHeight() return self.height end
    function frame:SetTextColor(...) self.color={...} end
    function frame:SetFontObject(font) self.font=font end
    function modules.Fonts:ApplyLabel(label, size, role)
      label.font=role
      label.messageSize=size
    end
    function frame:SetJustifyV() end
    function frame:GetParent() return self.parent end
    function frame:SetGradient() end
    function frame:SetVertexColor() end
    function CreateColor(...) return {...} end
    function frame:SetShown(value) self.shown=value end
    function frame:Show() self:fire("OnShow") end
    function frame:Hide() self:fire("OnHide") end
    function frame:IsVisible() return true end
    local gui=core.Libs.AceGUI
    function gui:RegisterWidgetType(name,constructor)
      assert(name=="SunderChatPreview")
      build=constructor
    end
    function gui:RegisterAsWidget(widget) return widget end
    """)
    component = "Sunder/Components/ChatAppearancePreview.lua"
    lua.execute((root / component).read_text(encoding="utf-8"), "Sunder", lua.globals().vars, name=component)
    lua.execute("""
    local widget=build()
    widget:OnAcquire()
    widget:SetText("Chat preview")
    widget:SetFontObject("Interface")
    local view=widget.frame
    local p=core.db.profile
    local function change(key) core:Dispatch(vars[2].ACTIONS.UpdateConfig(key)) end
    assert(view.title.text=="Chat preview" and view.title.font=="SunderWindowTitleFont")
    assert(view.incoming.text~=view.outgoing.text and view.incoming.font=="messageFont")
    local stamp=view.windowSurface.paintStamp
    p.backgroundFadeLeftPercent=.31
    change("backgroundFade")
    assert(view.windowSurface.paintStamp~=stamp)
    p.whispers.enabled=true
    p.whispers.replyColor={.21,.32,.43}
    change("whispers")
    assert(view.outgoing.color[1]==.21 and view.incoming.color[1]~=.21)
    p.whispers.distinguishReplies=false
    change("whispers")
    assert(view.outgoing.color[1]==view.incoming.color[1])
    p.bodyPadding=19
    change("bodyPadding")
    assert(view.incoming.point[4]==19)
    local previous=view.outgoing.point[5]
    p.messageFontSize=24
    change("messageFontSize")
    assert(view.outgoing.point[5]~=previous)
    assert(view.incoming.messageSize==24 and view.outgoing.messageSize==24,
      "a live font change resized the preview slots but left sample text at its old size")
    widget:OnRelease()
    p.bodyPadding=4
    change("bodyPadding")
    assert(view.incoming.point[4]==19)
    widget:OnAcquire()
    assert(view.incoming.point[4]==4 and not view.scripts.OnUpdate)
    view:Show()
    view:SetWidth(184)
    widget:OnWidthSet()
    assert(view.incoming.width==176)
    local listeners=core.listeners[vars[2].EVENTS.UPDATE_CONFIG]
    local count=#listeners
    local second=core.Components.CreateChatAppearancePreview({})
    for i=1,5 do
      widget:OnRelease()
      widget:OnAcquire()
      view:Show()
    end
    assert(#listeners==count)
    p.bodyPadding=8
    change("bodyPadding")
    assert(view.incoming.point[4]==8 and second.incoming.point[4]==8)
    assert(not next(inputs))
    """)
