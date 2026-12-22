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
    function frame:SetVertexColor(...) self.tint={...} end
    function frame:SetColorTexture(...) self.fill={...} end
    function frame:SetTexture(path) self.texture=path end
    function frame:IsShown() return self.shown~=false end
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
    local wm=core.Components.WindowManager
    local chrome,mark=view.hubChrome,view.hubMark
    assert(mark and mark.texture==wm.CHAT_TITLE_TEXTURE, "missing live title mark")
    local line=chrome.selectionLine
    assert(chrome.height==wm:HeaderHeight() and view.title.parent==chrome)
    assert(mark.point[4]==12 and view.title.point[4]==30 and view.title.point[5]==0)
    assert(line.shown and line.point[2]==chrome and line.point[3]=="LEFT" and line.point[4]==12)
    assert(line.point[5]==-chrome.height/2 and chrome.selectionLight.shown)
    assert(line.width==18+view.title:GetStringWidth() and line.fill[1]==view.title.color[1])
    p.chatTitleIconSize,p.chatTitleIconGap,p.chatTitleIconOpacity=17,10,.32
    change("chatHeaderStyle")
    assert(mark.width==17 and mark.alpha==.32 and view.title.point[4]==39)
    p.windowFrameStyle="bronze"
    change("windowFrameStyle")
    assert(mark.tint[1]==.95 and mark.alpha==.85)
    p.windowFrameStyle="current"
    change("windowFrameStyle")
    assert(mark.tint[1]==.74 and mark.alpha==.32)
    p.chatTitleIcons,p.chatSelectionIndicator=false,false
    change("chatHeaderStyle")
    assert(not mark.shown and not line.shown and view.title.point[4]==12)
    assert(not chrome.selectionLight.shown)
    p.chatTitleIcons,p.chatSelectionIndicator=true,true
    change("chatHeaderStyle")
    assert(mark.shown and line.shown and chrome.selectionLight.shown and line.point[4]==12)
    assert(line.width==27+view.title:GetStringWidth())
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
    p.textLeftPadding=7
    change("textLeftPadding")
    assert(mark.point[4]==12)
    change("bodyPadding")
    checkInset(view,19)
    widget:OnAcquire()
    checkInset(view,4)
    assert(mark.point[4]==15 and view.title.point[4]==42)
    assert(not view.scripts.OnUpdate)
    view:Show()
    view:SetWidth(184)
    widget:OnWidthSet()
    assert(view.incoming.width==176)
    widget:SetText(string.rep("Long title ",5))
    assert(line.width==27+view.title.width and view.title.width+42<=184)
    widget:SetText("Hi")
    assert(line.width==27+16)
    widget:SetText("Chat preview")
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
    assert(view.hubMark==mark and view.hubChrome.selectionLine==line)
    assert(not chrome.scripts.OnUpdate and not chrome.scripts.OnMouseDown)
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
