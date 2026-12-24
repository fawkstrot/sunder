"""A clean, expanded Whispers room for shared layout and roster checks."""
from work.whisper_fixture import create_whispers, install_preview_widgets, root

def create_room():
    lua = create_whispers()
    install_preview_widgets(lua)
    lua.execute("""
local m=getmetatable(UIParent).__index
function m:SetFontObject(font) self.usedFont=font end
function m:SetWordWrap(value) self.wrap=value end
function m:SetColorTexture(r,g,b,a) self.rgba={r,g,b,a} end
Core.Components.PaintGradientTexture=function(texture,color,opacity,fade)
 texture.paint={r=color.r,g=color.g,b=color.b,a=opacity,fade=fade}
 texture:SetColorTexture(color.r,color.g,color.b,opacity)
end
function Core:GetThemeColor(key)
 if key=="tabMessageSeparatorColor" then return {r=.2,g=.4,b=.6,a=0} end
 return {r=.2,g=.4,b=.6,a=1}
end
Core.db.profile.tabFontSize=11;Core.db.profile.chatTitleIconSize=12
Core.db.profile.textLeftPadding=4
Core.db.profile.chatBackgroundColor={r=.1,g=.2,b=.3,a=.25}
Core.db.profile.headerBackgroundColor={r=.2,g=.3,b=.4,a=.35}
Core.db.profile.chatTitleIconOpacity=.4
secret={};cfg.singleRowHeader=true;cfg.hubMatchChat=true;cfg.conversationLayout="list";cfg.mode="hub"
""")
    for name in ["WhisperPreview","WhisperPeople","WhisperFeedback","WhisperReply","WhisperUnified"]:
        lua.execute(root.joinpath('Modules', name+'.lua').read_text(encoding='utf-8'), 'Sunder',lua.globals().vars)
    lua.execute("W:OpenMessages();W:RefreshHubStyle()")
    lua.execute("Core.Components.SlidingMessageFrameMixin={};Core.Components.SlidingMessageFrameHelpers={}")
    lua.execute(root.joinpath('Components/SlidingMessageFrameLayout.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
    return lua


lua = create_room()
