"""Shared Sunder input presentation. No real recipients, UI or message data."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime


def check_composer():
    lua = LuaRuntime(unpack_returned_tuples=True)
    root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
    lua.execute("""
    local wm = {pad=8}
    function wm:BodyPadding() return self.pad end
    function wm:GetChatRoom(frame) return frame.room end
    local ui,W={state={}},{ready=true,records={},replyEditors={}}
    function W:GetInputDestination(f) if f.valid then return f.chatType,f.chatTarget end end
    function W:IsConversationDisplayed(f) return f.visible and f.available end
    function W:IsWhisper(f) return self.records[f]~=nil end
    function W:Settings() return {enabled=true} end
    function W:IsGrouped(f) return f.grouped end
    function W:HubFor(f) return f.hub end
    function W:ApplySettings() end
    function W:OnWindowClosed() end
    function W:RefreshConversationNavigation() end
    local core={Components={WindowManager=wm}, Libs={}, db={profile={editBoxVerticalPadding=.4}}}
    function core:GetModule(k)
      if k=="Whispers" then return W elseif k=="UIManager" then return ui end
    end
    function canaccessvalue(v) return v~="inaccessible" end
    function issecretvalue(v) return v=="secret" end
    ctx={core,{ACTIONS={},EVENTS={}},{}}
    """)
    for file in ("Utils", "Components/EditBox", "Components/EditBoxNative", "Modules/WhisperReply", "Modules/UIManager"):
        lua.execute((root / (file + ".lua")).read_text(encoding="utf-8"), "Sunder", lua.globals().ctx)
    lua.execute("""
    local C,_,U=unpack(ctx)
    local wm,W=C.Components.WindowManager,C:GetModule("Whispers")
    local ui=C:GetModule("UIManager")
    function ui:GetChatWindow(f) return f and f.window end
    function ui:IsMessageInputAvailable(f) return f.available end
    local function region(w,shown)
      return {shown=shown,width=w,alpha=1,
        GetWidth=function(r)return r.width end, GetStringWidth=function(r)return 190 end,
        GetLineHeight=function()return 15 end, IsShown=function(r)return r.shown end,
        IsVisible=function(r)return r.shown end, SetAlpha=function(r,a)r.alpha=a end,
        GetTop=function(r)return r.top or 80 end,GetBottom=function(r)return r.bottom or 50 end,
        GetLeft=function()return 3 end,GetRight=function()return 63 end}
    end
    local f={chatType="WHISPER",chatTarget="Mira Dawn",inUse=true,valid=true,visible=true,available=true,grouped=true}
    local editor=setmetatable({sunderChatFrame=f,chatFrame=f,kind="WHISPER",target="Mira Dawn",
      header=region(90,true),headerSuffix=region(7,false),languageHeader=region(11,false),
      sunderHooks={hooks={}},sunderEntryVisible=true},{__index=C.Components.EditBoxMixin})
    local function window(frame,box)
      frame.window={active=true,chatFrame=frame,editBox=box,slidingMessageFrame=region(220,true)}
      return frame.window
    end
    window(f,editor)
    W.records[f]={placement="hub"}
    local row=region(70,true)
    local host={hubTabs={[f]=row},tabScroll=region(150,true),selected=f,
        IsConversationList=function()return true end}
    f.hub=host
    local scroll=host.tabScroll
    host.tabChild={}
    function row:GetPoint() return "TOPLEFT",host.tabChild,"TOPLEFT",self.x or 0,self.y or 0 end
    function row:GetHeight() return self.height or 32 end
    local name=region(43,true)
    function name:GetHeight() return 15 end
    function name:GetPoint()
      if self.strip then return "LEFT",row,"LEFT",37,0 end
      if self.center then return "LEFT",row,"LEFT",4,2 end
      return "TOPLEFT",row,"TOPLEFT",4,self.y or 0
    end
    function row:GetFontString()return name end
    function scroll:GetHeight() return 80 end
    function scroll:GetVerticalScroll() return self.offset or 0 end
    function scroll:GetHorizontalScroll() return self.offset or 0 end
    function editor:GetWidth()return 220 end
    function editor:GetChatType()return self.kind end
    function editor:GetTellTarget()return self.target end
    function editor:GetAttribute(key)return ({chatType=self.kind,tellTarget=self.target})[key] end
    function editor:HasFocus()return true end
    function editor:IsShown()return true end
    function editor:IsVisible()return true end
    function editor:UpdateSunderBackground()end
    function editor:SetText()error("presentation changed draft")end
    function editor:SetAttribute()error("presentation changed destination")end
    function editor:GetText()error("presentation read the draft")end
    editor.sunderHooks.hooks[editor]={SetTextInsets=function(b,l,r,t,h)
      b.left,b.right,b.top,b.bottom=l,r,t,h
      b.nInsets=(b.nInsets or 0)+1
      assert(r==wm.pad and t==6 and h==6,"insets")
    end}
    local function check(hidden,inset)
      editor:RefreshInputPrompt()
      local expected=hidden and 0 or editor:GetBackgroundAlpha()
      assert(editor.header.alpha==expected and editor.headerSuffix.alpha==expected,"wrong audience opacity")
      assert(editor.left==wm.pad+(inset or 0),"incorrect prompt width "..tostring(editor.left))
    end
    function editor:GetTextInsets()return self.left,self.right,self.top,self.bottom end
    check(true)
    for i=1,20 do check(true) end
    assert(editor.nInsets==1,"unchanged prompt reflowed the cursor")
    editor.left=150
    check(true)
    editor.headerSuffix.shown=true
    check(true)
    editor:SetBackgroundAlpha(.43)
    assert(editor.header.alpha==0 and editor.headerSuffix.alpha==0,"fade restored suppressed header")
    for _,value in ipairs({"Mira Vale","Mira Dawn-Other","inaccessible","secret",""})do
      editor.target=value;check(false,97)
    end
    editor.target=nil;check(false,97)
    editor.target=f.chatTarget
    editor.languageHeader.shown=true;check(false,108)
    editor.languageHeader.shown=false;check(true)
    row.shown=false;check(false,97)
    row.shown=true;row.top=139;row.bottom=109;row.y=-89;check(false,97)
    -- The engine can report scroll-child bounds with no scroll transform.
    scroll.offset=54;check(true)
    -- With a member detail line the whole name can scroll away before
    -- the center of the row. The same applies above the action line.
    scroll.offset=105;check(false,97)
    row.height=50;check(false,97)
    row.height=nil;scroll.offset=89;check(true)
    scroll.offset=90;check(false,97)
    scroll.offset=24;check(true)
    scroll.offset=23;check(false,97)
    name.center=true
    scroll.offset=95;check(true)
    scroll.offset=97;check(false,97)
    name.center=nil;scroll.offset=89
    name.shown=false;check(false,97);name.shown=true
    name.y="secret";check(false,97);name.y=nil
    scroll.offset=148;check(false,97)
    scroll.offset="secret";check(false,97)
    host.IsConversationList=function()return false end
    name.strip=true
    row.width=90
    row.x=183;scroll.offset=0;check(false,97)
    -- Center of tab visible but the name at the right edge is clipped.
    scroll.offset=100;check(false,97)
    scroll.offset=150;check(true)
    scroll.offset=225;check(false,97)
    name.strip=nil
    host.IsConversationList=function()return true end
    scroll.offset=nil;row.y=nil;row.x=nil;row.top=nil;row.bottom=nil;check(true)
    editor.headerSuffix.shown=false
    f.valid=false;check(false,90)
    f.valid=true;f.visible=false;check(false,90)
    f.visible=true;editor.kind="BN_WHISPER";check(false,90)
    f.chatType="BN_WHISPER";editor.target=42;f.chatTarget=42;check(true)
    f.valid=false;check(false,90)
    f.valid=true;f.chatTarget=43;check(false,90)
    f.chatTarget="|Khidden|k";editor.target=f.chatTarget;check(false,90)
    f.chatType="WHISPER";f.chatTarget="Mira Dawn";editor.target=f.chatTarget;editor.kind="WHISPER"
    editor.GetChatType=false;editor.GetTellTarget=false;check(true)
    editor.target="Mira Vale";check(false,90)
    editor.target=f.chatTarget
    local general={available=true}
    ChatFrame1=general
    local source=window(general,editor)
    editor.sunderChatFrame=general;editor.chatFrame=general
    f.window.editBox={}
    check(false,90)
    W.replyEditors[editor]={target=f.window,source=source};f.window.replyEditBox=editor;check(true)
    f.window.replyEditBox=nil;check(false,90)
    W.replyEditors[editor]=nil;check(false,90)
    editor:SetBackgroundAlpha(1)
    local room={frame=general,shown=true}
    function room:GetInputChannel()return self.kind end
    function room:CanSend()return self.frame.available end
    function room:IsRoomConversationVisible()return self.shown end
    ChatFrame1={};general.room=room
    for _,kind in ipairs({"GUILD","PARTY","INSTANCE_CHAT","RAID"})do
      editor.kind=kind;room.kind=kind;check(true)
      editor.kind="WHISPER";check(false,90)
      room.shown=false;editor.kind=kind;check(false,90);room.shown=true
      general.available=false;check(false,90);general.available=true
    end
    editor.kind="PARTY";check(false,90)
    wm.pad=0;editor.kind="RAID";check(true)
    wm.pad=15;check(true)
    general.room=nil;check(false,90)
    -- Changing width while typing does not force a native UpdateHeader.
    -- Reserve at least half the inner field for text and keep the suffix.
    function editor.header:SetWidth(v) self.width=v>0 and v or 190 end
    function editor.header:GetUnboundedStringWidth()return 190 end
    function editor.headerSuffix:SetShown(v)self.shown=v end
    editor.header.width=190
    wm.pad=8
    check(false,102)
    assert(editor.header.width==95 and editor.headerSuffix.shown)
    editor.kind="WHISPER";editor.target="Dara Vale"
    function editor:GetChatType()return self.kind end
    function editor:GetTellTarget()return self.target end
    function editor.header:GetTextColor()return 1,.5,1 end
    function editor:CreateFontString()
      assert(not self.testShort,"allocated another clipped label")
      local short=region(0,true)
      function short:SetPoint()end
      function short:SetShown(v)self.shown=v end
      function short:SetText(v)self.text=v end
      function short:SetTextColor(r,g,b)self.r=r end
      function short:SetWordWrap(v)assert(not v)end
      self.testShort=short
      return short
    end
    function wm:FitPlainLabel(label,text,limit)
      assert(text=="Dara Vale" and limit==95)
      label.width=64
      label:SetText(text)
    end
    editor:RefreshInputPrompt()
    local short=editor.testShort
    assert(short and short.shown and short.text=="Dara Vale" and short.r==1 and editor.left==79,
      "narrow prompt wastes space on the Tell prefix")
    assert(editor.header.alpha==0 and short.alpha==1)
    editor:SetBackgroundAlpha(.3)
    assert(short.alpha==.3 and editor.header.alpha==0)
    editor:SetBackgroundAlpha(1)
    editor.target="secret"
    check(false,102)
    assert(not short.shown,"stale character label remained on a restricted target")
    editor.target="Dara Vale"
    editor:RefreshInputPrompt()
    function editor:GetWidth()return 416 end
    check(false,190)
    assert(not editor.headerSuffix.shown and editor.header.width==190 and not short.shown)
    C.db.profile.editBoxAnchor={position="ABOVE",yOfs=2}
    ctx[2].DOCK_HEIGHT=28
    function editor:ClearAllPoints()end
    function editor:SetPoint(anchor,ref,edge,x,y)
      self.pin,self.edge,self.shift=anchor,edge,y
    end
    editor.sunderParent={}
    editor.sunderAboveInset=28
    editor:UpdateAnchor()
    assert(editor.pin=="BOTTOMLEFT" and editor.shift==-26,"editor overlaps room controls")
    editor.sunderParent.containsChatEditor=true
    editor:UpdateAnchor()
    assert(editor.pin=="TOPLEFT" and editor.shift==-30,"nested inset on native editor")
    C.db.profile.editBoxAnchor={position="BELOW",yOfs=-2}
    editor.sunderParent.containsChatEditor=nil
    editor:UpdateAnchor()
    assert(editor.pin=="TOPLEFT" and editor.shift==-2,"room inset leaked to bottom")
    """)
