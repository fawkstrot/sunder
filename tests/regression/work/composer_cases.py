"""Shared Sunder input presentation. No real recipients, UI or message data."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime


def check_composer():
    lua = LuaRuntime(unpack_returned_tuples=True)
    root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
    lua.execute("""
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
    local core={Components={}, Libs={}, db={profile={editBoxVerticalPadding=.4}}}
    function core:GetModule(k)
      if k=="Whispers" then return W elseif k=="UIManager" then return ui end
    end
    function canaccessvalue(v) return v~="inaccessible" end
    function issecretvalue(v) return v=="secret" end
    ctx={core,{ACTIONS={},EVENTS={}},{}}
    """)
    for file in ("utils", "Components/WindowManager", "Components/EditBox", "Components/EditBoxNative", "Modules/WhisperReply", "Modules/UIManager"):
        lua.execute((root / (file + ".lua")).read_text(encoding="utf-8"), "Sunder", lua.globals().ctx)
    lua.execute("""
    local C,_,U=unpack(ctx)
    local wm,W=C.Components.WindowManager,C:GetModule("Whispers")
    local ui=C:GetModule("UIManager")
    wm.pad=8
    function wm:BodyPadding() return self.pad end
    function wm:GetChatRoom(frame) return frame.room end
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
    host.tabChild={rowStep=32}
    host.hubOrder={f}
    function host:BodyPadding() return 0 end
    function host:TabStep() return 90 end
    function row:GetPoint() return "TOPLEFT",host.tabChild,"TOPLEFT",self.x or 0,self.y or 0 end
    function row:GetHeight() return self.height or 32 end
    local name=region(43,true)
    name.text="Mira Dawn"
    function name:GetText() return self.text end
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
      assert(r==(b.expectedRight or wm.pad) and t==6 and h==6,"unexpected right or vertical inset "..r)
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
    -- The text is already shortened by the people list, so IsTruncated can
    -- return false for two different people with the same visible label.
    local other = {chatTarget="Tala Whitereed"}
    local second = region(111,true)
    local otherName = region(64,true)
    function second:GetFontString() return otherName end
    function second:GetPoint() return "TOPLEFT",host.tabChild,"TOPLEFT",self.x or 0,self.y or -32 end
    function otherName:GetPoint()
      if self.strip then return "LEFT",second,"LEFT",5,0 end
      return "TOPLEFT",second,"TOPLEFT",4,0
    end
    function otherName:GetHeight() return 15 end
    function otherName:GetText() return self.text end
    host.hubOrder,host.hubTabs[other]={f,other},second
    local function address(explicit)
      W.RefreshConversationNavigation(host,false)
      assert(editor.sunderImplicitDestination == not explicit, "Indistinguishable recipient labels hid the native address")
      assert(editor.left == wm.pad + (explicit and 97 or 0) and editor.target == f.chatTarget and host.selected == f)
    end
    f.chatTarget,editor.target="Tala Whiteriver","Tala Whiteriver"
    for _,label in ipairs({name,otherName}) do
      function label:SetText(value) self.text=value end
      function label:GetUnboundedStringWidth() return #self.text:gsub("…",".")*7 end
    end
    for _,width in ipairs({64,96}) do
      if width==96 then
        f.chatTarget,other.chatTarget="Tala Whiteriver","Tala Whiteridge"
        editor.target=f.chatTarget
      end
      name.width,otherName.width=width,width
      wm:FitPersonName(name,f.chatTarget,width)
      wm:FitPersonName(otherName,other.chatTarget,width)
      assert(name.text==otherName.text and name.text:find("…",1,true),"fixture needs two identically fitted names")
      address(true)
      local updates=editor.nInsets
      address(true)
      assert(editor.nInsets==updates,"unchanged collision moved the native cursor")
      name.text,otherName.text=f.chatTarget,other.chatTarget
      address(false)
    end
    -- Pooled controls with different widths may hide different amounts of
    -- the same prefix. When the next visible letter differs, it identifies
    -- the two rows without taking space from the draft.
    name.text,otherName.text="Tala Whiteri…","Tala Whiter…";address(true)
    name.text,otherName.text="Tala Whiter…","Tala Whiteri…";address(true)
    name.text,otherName.text="Tala Whiteriver","Tala Whiter…";address(true)
    name.text,otherName.text="Tala Whiteri…","Tala Whitere…";address(false)
    name.text,otherName.text="Tala Whi…","Tala Whi…"
    second.shown=false;address(false)
    second.shown=true;address(true)
    second.y=-88;address(false)
    row.y=-56;scroll.offset=48;address(true)
    row.y=nil;scroll.offset=nil;second.y=nil
    -- Horizontal conversation tabs use the same fitted label policy.
    host.IsConversationList=function()return false end
    name.strip,otherName.strip=true,true
    second.x=90;scroll.width=200;address(true)
    scroll.width=90;name.width=43;address(false)
    second.x=nil;scroll.width=150;name.strip=nil;otherName.strip=nil
    host.IsConversationList=function()return true end
    -- Saved people are pooled alongside native rows. Do not walk the archive
    -- or consult a control that has left the current rendered interval.
    host.hubTabs[other]=nil;host.hubOrder={f}
    host.peopleRows=setmetatable({{index=1,tab=row},{key="saved"}},{
      __index=function() error("walked beyond the realized people list") end})
    host.savedFirst,host.savedLast=1,2
    host.savedFavoriteRows={second}
    address(true)
    otherName.text="Elowen";address(false)
    otherName.text="secret";address(true)
    otherName.text="Tala Whi…";host.savedLast=1;address(false)
    host.peopleRows,host.savedFavoriteRows,host.savedFirst,host.savedLast=nil,nil,nil,nil
    f.chatTarget,editor.target="Mira Dawn","Mira Dawn"
    wm:FitPersonName(name,f.chatTarget,42);assert(name.text=="Mira…");address(false)
    name.text="inaccessible";address(true)
    name.text="Mira Dawn";address(false)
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
    -- A bottom editor running all the way into the visible grip must
    -- leave half of the remaining line for text, even with an address.
    C.db.profile.editBoxAnchor={position="BELOW"}
    local grip={shown=true}
    function grip:IsVisible()return self.shown and not self.parked end
    function grip:GetRect()return 194,2,24,24 end
    function grip:GetEffectiveScale()return 1 end
    local parent={windowResizeGrip=grip}
    function parent:GetParent()return nil end
    function editor:GetParent()return parent end
    function editor:GetRect()return 0,0,self:GetWidth(),25 end
    function editor:GetEffectiveScale()return 1 end
    function editor:GetCursorPosition()error("presentation read protected cursor")end
    function editor:SetCursorPosition()error("presentation moved the cursor")end
    editor.expectedRight=28
    check(false,92)
    local writes=editor.nInsets
    check(false,92)
    assert(editor.nInsets==writes,"unchanged grip geometry reflowed the caret")
    editor.languageHeader.shown=true
    check(false,92)
    editor.languageHeader.shown=false
    general.room=room
    check(true)
    general.room=nil
    wm.pad=0;check(false,96)
    editor.expectedRight=nil
    wm.pad=32;check(false,78)
    grip.parked=true;wm.pad=8;check(false,102)
    grip.parked=nil;grip.shown=false;check(false,102)
    editor.languageHeader.shown=true;check(false,113)
    editor.languageHeader.shown=false;check(false,102)
    grip.shown=true
    function grip:GetEffectiveScale()return "inaccessible" end
    check(false,102)
    function grip:GetEffectiveScale()return 1 end
    function grip:GetRect()return "secret",2,24,24 end
    check(false,102)
    function grip:GetRect()return 194,2,24,24 end
    grip.shown=false
    editor.kind="WHISPER";editor.target="Dara Vale"
    function editor:GetChatType()return self.kind end
    function editor:GetTellTarget()return self.target end
    function editor.header:GetTextColor()return 1,.5,1 end
    function editor:CreateFontString()
      assert(not self.testShort,"allocated another clipped label")
      local short=region(0,true)
      function short:SetPoint()end
      function short:SetShown(v)self.shown=v end
      function short:SetText(v)
        self.text=v
        local _,letters=v:gsub("[^\\128-\\191]","")
        self.width=letters*7+1
      end
      function short:GetUnboundedStringWidth()return self.width end
      function short:SetTextColor(r,g,b)self.r=r end
      function short:SetWordWrap(v)assert(not v)end
      self.testShort=short
      return short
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
    grip.shown=true
    editor.expectedRight=28
    editor.target="Tala Whiteriver"
    editor:RefreshInputPrompt()
    assert(short.shown and short.text=="Tala Wh…iver" and editor.left<=100 and editor.right==28)
    grip.shown=false;editor.expectedRight=nil
    wm.pad=18
    local home="Forever"
    function W:LocalNameAlias(key)
      if home=="Forever" then return key:match("^(.+)%-Forever$") end
    end
    local function address(target)
      editor.target=target
      editor:RefreshInputPrompt()
      assert(short.shown and editor.left<=editor:GetWidth()/2 and editor.target==target,
        "typing area or destination changed")
      return short.text
    end
    for _,span in ipairs({220,206,192,178}) do
      function editor:GetWidth()return span end
      for _,realm in ipairs({"","-Forever"}) do
        local river=address("Tala Whiteriver"..realm)
        assert(river~=address("Tala Windriver"..realm),"identical recipient prompts "..river)
        assert(river~=address("Tori Whiteriver"..realm),"lost given name "..river)
        assert(river:sub(-1)=="r" and address("Tala Whiteridge"..realm):sub(-1)=="e",
          "lost distinguishing suffix "..river)
      end
    end
    function editor:GetWidth()return 220 end
    assert(address("Tala-Forever")=="Tala-Forever","shortened a name that fit")
    local qualified="Tala Whiteriver-Forever"
    home="Elsewhere"
    assert(address(qualified)=="Tala W…rever","lost foreign realm")
    home=nil
    assert(address(qualified)=="Tala W…rever","stripped unverified realm")
    C.Whitelist={IsRegional=function()return true end}
    assert(address(qualified)=="Tala Wh…iver","regional client with unnamed realm lost surname")
    assert(address("Tala Whiteriver-Other")=="Tala W…Other","lost explicit foreign realm")
    for target,expected in pairs({
      ["Tala Whiteriver"]="Tala Wh…iver",
      ["Tala Whiteridge"]="Tala Wh…idge",
      ["Élodïë Grandpré"]="Élodïë…ndpré",
    }) do
      editor.target=target
      editor:RefreshInputPrompt()
      assert(short.shown and short.text==expected,"ambiguous compact address "..short.text)
      assert(editor.left==110 and editor.target==target,"typing area or destination changed")
    end
    wm.pad=8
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
