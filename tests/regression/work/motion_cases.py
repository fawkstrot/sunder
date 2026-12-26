"""Exercise the shared motion policy with real chat components and an instrumented easing library."""
from work.whisper_fixture import create_whispers, root


def bind_motion(lua):
    lua.execute("""
    local fake = {NewAddon=function()return {NewModule=function()end} end}
    originalLibStub=LibStub
    function LibStub(name)
      if name=="LibEasing-1.0" then return Core.Libs.LibEasing or {} end
      return fake
    end
    initVars={}
    """)
    lua.execute((root/'init.lua').read_text(encoding='utf8'), 'MotionCore', lua.globals().initVars)
    lua.execute("""
    LibStub=originalLibStub
    assert(MotionCore.defaults.profile.chatMotion=="normal", "missing chat motion default")
    initVars[2].ACTIONS=Constants.ACTIONS
    MotionCore.db=Core.db
    for _,key in ipairs({"ChatEasing","ChatDuration","chatTransitions","GetChatMotion","SetChatMotion","RefreshChatMotion"}) do
      Core[key]=MotionCore[key]
    end
    Core.Libs.LibEasing=MotionCore.Libs.LibEasing
    """)


def exercise_motion():
    lua = create_whispers()
    bind_motion(lua)
    lua.execute("""
    local lib=Core.Libs.LibEasing
    calls,changes=0,0
    function lib:Ease(update,start,target,duration,ease,done)
      assert(duration>0,"zero time must bypass LibEasing")
      calls=calls+1; seconds=duration; return calls
    end
    function lib:StopEasing(handle) stopped=handle end
    function Core:Dispatch(event,key)assert(event=="config" and key=="chatMotion");changes=changes+1 end
    """)
    for file in ('FadingFrame','SlidingMessageFrame','SlidingMessageFrameLayout','EditBox'):
        lua.execute((root/'Components'/f'{file}.lua').read_text(encoding='utf8'), 'Sunder', lua.globals().vars)
    lua.execute((root/'Modules/WhisperReply.lua').read_text(encoding='utf8'), 'Sunder', lua.globals().vars)
    lua.execute("""
    local p=Core.db.profile
    p.chatSlideInDuration=1.45;p.chatFadeInDuration=2.4;p.chatSlideInEasing="Linear"
    local wm=Core.Components.WindowManager
    local frame=CreateFrame("Frame")
    local finished,height=0
    local function animate()
      wm:AnimateHeight(frame,300,30,function(h)height=h end,function()finished=finished+1 end)
    end
    animate();assert(frame:GetScript("OnUpdate"))
    frame:Hide()
    assert(height==30 and finished==1 and not frame:GetScript("OnUpdate") and not Core.chatTransitions[frame],
      "hidden height animation retained its driver")
    frame:Show()
    finished=0
    animate();assert(frame:GetScript("OnUpdate"))
    local s=Core.Components.SlidingMessageFrameMixin
    local view=setmetatable({state={},SetSlideOffset=function(self,y)self.y=y end,
      UpdateViewportHeight=function()end},{__index=s})
    view:AnimateSlide(-50,p.chatSlideInDuration,nil,true)
    assert(calls==1 and seconds==1.45 and view.y==-50)
    local label={headerUnreadCount=5,IsVisible=function()return true end,CreateAnimationGroup=function()error("duplicate pulse")end}
    local pulse={IsPlaying=function(self)return self.playing end,Stop=function(self)self.playing=false end,
      Play=function(self)self.playing=true end}
    label.unreadPulse=pulse
    wm:PulseUnreadText(label);assert(pulse.playing)
    Core:SetChatMotion("reduced")
    wm:PulseUnreadText(label);assert(not pulse.playing)
    assert(stopped==1 and not view.state.prevEasingHandle and view.y==0 and not view.state.jumpingToBottom)
    assert(finished==1 and height==30 and not frame:GetScript("OnUpdate"))
    view:AnimateSlide(-50,.3,nil,true)
    assert(view.y==0 and calls==1)
    animate();assert(finished==2 and not frame:GetScript("OnUpdate"))
    local fade=Core.Components.FadingFrameMixin
    local row=CreateFrame("Frame");row:Show()
    for k,v in pairs(fade)do row[k]=v end
    function row:StopAnimating()end
    row:Init();row:SetFadeInDuration(p.chatFadeInDuration);row:SetAlpha(0);row:Show()
    assert(calls==2 and seconds==.1)
    Core:SetChatMotion("off");Core:SetChatMotion("off")
    assert(changes==2 and stopped==2 and row:GetAlpha()==1 and not row.fadeHandle)
    row:SetAlpha(0);row:Show();assert(calls==2 and row:GetAlpha()==1)
    p.editBoxFadeInDuration=.4;p.editBoxFadeOutDuration=.6
    local editor=setmetatable({alpha=0,GetBackgroundAlpha=function(self)return self.alpha end,
      SetBackgroundAlpha=function(self,a)self.alpha=a end},{__index=Core.Components.EditBoxMixin})
    function Core:GetThemeColor()return {a=1} end
    local done
    editor:AnimateBackgroundAlpha(1,function()done=true end)
    assert(done and editor.alpha==1 and not editor.editBoxBackgroundAlphaHandle and not editor.editBoxBackgroundAlphaTarget)
    function view:IsShown()return true end
    function view:GetParent()end
    function view:GetMessageFrameHeight()return 125 end
    function view:ApplyDynamicEditBoxHeight(h)self.config.height=h end
    view.config={height=210}
    view:UpdateDynamicEditBoxLayout()
    assert(view.config.height==125 and not view.state.editBoxTargetHeight and not view.state.editBoxEasingHandle)
    local box={HasFocus=function()return false end}
    local target={replyEditBox=box}
    W.replyEditors={[box]={target=target}}
    local after=C_Timer.After
    local release
    C_Timer.After=function(t,callback)assert(t==.05);release=callback end
    W:ReleaseReplyEditor(box)
    assert(release and target.replyEditBox==box,"released reply routing during native focus cleanup")
    release();assert(not target.replyEditBox)
    C_Timer.After=after
    now=500;cfg.visibility="timer";cfg.holdTime=45;cfg.fadeTime=3
    local preview={sunderPreview=true, IsVisible=function()return true end}
    local real={IsVisible=function()return true end}
    function view:ScheduleMessageHideCheck()end
    function wm:IsChatIdleDimEnabled()return false end
    p.chatHoldTime=38
    view:ScheduleMessageHides({preview,real})
    assert(preview.sunderHideAt==now+.75 and real.sunderHideAt==now+38, "preview timings diverged from renderer")
    local records={{lastActivity=GetTime()-44,unread=0}}
    assert(W:AlphaFor(records)==1)
    records[1].lastActivity=GetTime()-45.01
    assert(W:AlphaFor(records)==0 and W:AlphaFor(records,true)==1)
    p.chatMotion="normal";Core:RefreshChatMotion()
    assert(changes==3 and p.chatSlideInDuration==1.45 and p.chatSlideInEasing=="Linear")
    row:SetAlpha(0);row:Show();assert(calls==3 and seconds==2.4 and cfg.fadeTime==3)
    Core.db.profile=clone(p)
    Core:RefreshChatMotion("OnProfileChanged")
    assert(changes==4 and stopped==3 and not row.fadeHandle, "profile left previous motion running")
    """)
