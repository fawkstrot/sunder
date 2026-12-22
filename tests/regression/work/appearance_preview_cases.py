"""Live Appearance sample in Sunder settings."""
from work.settings_fixture import enable_inputs, root, settings_runtime


def run():
    lua = settings_runtime()
    lua.execute("""
    assert(core.Components.CreateChatAppearancePreview, "missing shared chat preview")
    assert(not core.Components.CreateChatAppearancePreview({}))
    """)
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
      label.face=core.db.profile[role]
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
    assert(view.title.text=="Chat preview" and view.title.font=="windowTitleFont")
    assert(view.member and view.member.text=="Mira" and view.member.font=="memberListFont")
    assert(view.member.shown and view.windowSurface.divider.shown)
    local function checkInset(sample, inset)
      assert(sample.member.point[4]==inset)
      assert(sample.incoming.point[4]==sample.windowSurface.divider.point[4]+inset)
      assert(sample.member.point[4]+sample.member.width<sample.incoming.point[4])
    end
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
    checkInset(view,19)
    local previous=view.outgoing.point[5]
    p.messageFontSize=24
    change("messageFontSize")
    assert(view.outgoing.point[5]~=previous)
    assert(view.incoming.messageSize==24 and view.outgoing.messageSize==24,
      "a live font change resized the preview slots but left sample text at its old size")
    assert(view.title.messageSize==18 and view.member.messageSize==24)
    p.windowTitleFontSize=10
    change("windowTitleFontSize")
    assert(view.title.messageSize==10 and view.member.messageSize==24)
    p.memberListFontSize=32
    change("memberListFontSize")
    assert(view.member.messageSize==32 and view.title.messageSize==10)
    p.windowTitleFont="Title"
    change("windowTitleFont")
    assert(view.title.face=="Title")
    p.memberListFont="People"
    change("memberListFont")
    assert(view.member.face=="People")
    assert(-view.member.point[5]+view.member.height<=view.height)
    widget:OnRelease()
    p.bodyPadding=4
    change("bodyPadding")
    checkInset(view,19)
    widget:OnAcquire()
    checkInset(view,4)
    assert(not view.scripts.OnUpdate)
    view:Show()
    view:SetWidth(184)
    widget:OnWidthSet()
    assert(view.incoming.width==176)
    assert(not view.member.shown and not view.windowSurface.divider.shown)
    view:SetWidth(350)
    widget:OnWidthSet()
    assert(view.member.shown and view.windowSurface.divider.shown)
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
    checkInset(view,8)
    checkInset(second,8)
    p.windowTitleFontSize,p.memberListFontSize,p.messageFontSize=0,0,14
    p.windowTitleFont,p.memberListFont="",""
    change("font")
    for _,sample in ipairs({view,second}) do
      assert(sample.title.messageSize==14 and sample.member.messageSize==14)
      assert(sample.title.face=="" and sample.member.face=="")
    end
    assert(options.args.chat.args.appearance.args.preview.dialogControl==widget.type)
    """)
