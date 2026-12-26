local Core, _, Utils = unpack(select(2, ...))
local UI = Core:GetModule("UIManager")
local wm = Core.Components.WindowManager

-- Observe Blizzard's resolved destination. Never parse ordinary messages,
-- choose a recipient from a prefix or replace the client's send function.
local rooms = {GUILD="GuildChat", PARTY="PartyChat", RAID="PartyChat", INSTANCE_CHAT="PartyChat"}
local public = {SAY=true, YELL=true, CHANNEL=true}
local function readable(v)
  return (not issecretvalue or not issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
end

local function address(box,kind)
  if kind=="WHISPER" or kind=="BN_WHISPER" then return box:GetTellTarget() end
  if kind=="CHANNEL" then return box:GetChannelTarget() end
end

local function matches(box,kind,target)
  local current=box:GetChatType()
  if not readable(current) or current~=kind then return false end
  local value=address(box,kind)
  if not readable(value) then return false end
  if kind=="WHISPER" then
    local id=Core.Whitelist:Identity(target)
    return id and id==Core.Whitelist:Identity(value)
  end
  if kind=="BN_WHISPER" then return UI:InputMatchesDestination(box,kind,target) end
  return value==target
end

local function permitted()
  return not InCombatLockdown() and not Core.sunderMoverUnlocked and not Core.sunderEllesmereEditing
    and not (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown())
end

local function otherFocus(source)
  local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  local util=_G.ChatFrameUtil
  local active=util and util.GetActiveWindow and util.GetActiveWindow()
  return focus and focus~=source or active and active~=source and active:HasFocus()
    or util and util.GetChatFocusOverride and util.GetChatFocusOverride()
end

-- Revalidate on the next frame and after asynchronous whisper placement.
-- A bare slash command submitted with Enter finishes native ClearChat first.
local function current(r)
  local box=r.box
  if box.sunderChatRequest~=r or not permitted() or Core.db.profile~=r.profile
    or UI:GetChatWindow(box.sunderChatFrame)~=r.owner or r.owner.editBox~=box
    or r.sender and not r.sender() or UI.inputFrame~=r.claim or otherFocus(box) then return false end
  local text=box:GetText()
  if not readable(text) or type(text)~="string" or text:sub(1,1)=="/" then return false end
  if r.submitted then
    return not box:HasFocus() and text==""
  end
  return box:HasFocus() and box:IsVisible() and matches(box,r.kind,r.target)
end

-- Never overwrite a parked message. Resume only a compatible draft, and
-- only when no message text followed the command in the original field.
local function ready(r,frame)
  if not current(r) then return false end
  local source=r.box
  local text=source:GetText()
  local window=frame and UI:GetChatWindow(frame)
  local input=window and UI:GetLayoutEditBox(window)
  if window and not input then return false end
  if window and UI:NeedsRoomEditor(frame) and not window.replyEditBox then
    -- Keep the original command field focused if its destination is busy.
    input=Core:GetModule("Whispers"):RoomEditorCandidate()
    if not input then return false end
  end
  if input and input~=source then
    local draft=input:GetText()
    if not readable(draft) or draft~="" and (text~="" or not matches(input,r.kind,r.target)) then return false end
  end
  r.text=text
  r.cursor=source:GetCursorPosition()
  return true
end

local function activate(r,frame)
  local source=r.box
  if not frame or not permitted() or otherFocus(source) or not UI:IsMessageInputAvailable(frame) then return end
  local window=UI:GetChatWindow(frame)
  local input=UI:GetLayoutEditBox(window)
  if not input then return end
  if input==source and source:HasFocus() then
    UI.inputFrame=frame
    source:RefreshInputPrompt()
    return
  end
  if source:HasFocus() then UI:ParkWindowEditor(r.presentation) end
  if otherFocus(source) or not UI:OpenMessageInput(frame) then return end
  input=UI:GetLayoutEditBox(window)
  if not input or not input:HasFocus() or not input:IsVisible() then return end
  UI.inputFrame=frame
  -- A party command in Raid is intentionally narrower than the room's
  -- default. Do not change sticky type or broaden that audience.
  if public[r.kind] or r.kind=="PARTY" then
    if r.kind=="CHANNEL" then input:SetChannelTarget(r.target) end
    input:SetChatType(r.kind)
    input:UpdateHeader()
  end
  local remaining=input:GetText()
  if r.text~="" and source~=input and readable(remaining) and remaining=="" and matches(input,r.kind,r.target) then
    local original=source:GetText()
    if readable(original) and original==r.text then
      input:SetText(r.text)
      local copied=input:GetText()
      if readable(copied) and copied==r.text then
        if readable(r.cursor) and r.cursor then input:SetCursorPosition(r.cursor) end
        source:SetText("")
      end
    end
  end
  input:RefreshInputPrompt()
end

local function openRoom(r)
  local guild=r.kind=="GUILD"
  local room=Core:GetModule(rooms[r.kind],true)
  local settings=guild and r.profile.guildChat or r.profile.partyChat
  if not room or not settings or not settings.enabled then return end
  if guild then
    if not IsInGuild() then return end
  else
    if not room.groupInitialized then room:RefreshRoster() end
    if not room.grouped or room.waitingForRoster
      or r.kind~=room.channel and not (r.kind=="PARTY" and room.channel=="RAID") then return end
  end
  if not ready(r,room.frame) then return end
  if room.historyMode then room:ToggleHistory(false) end
  if not room.frame or not room:IsRoomConversationVisible() then
    if not room.frame and not (room.room and room.room.tabGroup) then room.openInMain=true end
    -- Creating a native chat window can hide the previous box and clear
    -- its text in IM mode. Preserve it through the synchronous open.
    local restore=UI:PreserveEditorDraft(r.box)
    local opened=room:Open()
    if restore then restore() end
    if not opened then return end
  end
  if room:CanSend() and room:IsRoomConversationVisible() then activate(r,room.frame) end
end

local function openGeneral(r)
  local frame=_G.ChatFrame1
  if not frame then return end
  if r.kind=="CHANNEL" then
    local channel,name=GetChannelName(r.target)
    if not readable(channel) or not readable(name) or channel~=r.target or name~=r.channelName then return end
  end
  -- Native Reply may be displaying General's own box inside Whispers.
  if r.box==frame.editBox and r.presentation~=r.owner then
    Core:GetModule("Whispers"):ReleaseReplyEditor(r.box,true)
  end
  if not ready(r,frame) then return end
  wm:CancelRoomSelection(frame)
  if wm.activeRoomTab then wm:LeaveRoomTab() end
  if wm.activeRoomTab then return end
  if UI.mainControls and UI.mainControls.minimized then UI:SetMainMinimized(false,true) end
  if frame.isDocked and GENERAL_CHAT_DOCK.selected~=frame then
    local restore=UI:PreserveNativeDraft(frame)
    FCF_SelectDockFrame(frame)
    if restore then restore() end
  end
  activate(r,frame)
end

local function openWhisper(r)
  local w=Core:GetModule("Whispers",true)
  if not w or not w.ready or not w:Settings().enabled then return end
  local character=r.kind=="WHISPER"
  local id
  if character then id=Core.Whitelist:Identity(r.target)
  else id=Utils.battleNetAccountID(r.target) end
  if not id then return end
  local function recipient(frame)
    local kind,peer=w:GetInputDestination(frame)
    if kind~=r.kind or not readable(peer) then return false end
    if character then return Core.Whitelist:Identity(peer)==id end
    return Utils.battleNetAccountID(peer)==id
  end
  local function findRecipient()
    local found
    for frame,record in pairs(w.records or {}) do
      if frame.inUse and recipient(frame) then
        if found or character and w:Key(frame)~=record.key then return false end
        found=frame
      end
    end
    return found
  end
  local found=findRecipient()
  if found==false then return end
  local function pending(frame,before)
    if not permitted() or Core.db.profile~=r.profile or frame and not recipient(frame) then return false end
    if before then return findRecipient()==frame and ready(r,frame) end
    return r.box.sunderChatRequest==r
  end
  local function selected(frame)
    if pending(frame) then activate(r,frame) end
  end
  if not ready(r,found) then return end
  return w:OpenCommandContact(found,r.kind,r.target,pending,selected)
end

local function resolve(r)
  if r.autocomplete then
    local kind=r.box:GetChatType()
    if not readable(kind) or kind~="WHISPER" and kind~="BN_WHISPER" then return end
    r.kind=kind
  end
  if not current(r) then return end
  if rooms[r.kind] then openRoom(r)
  elseif public[r.kind] then openGeneral(r)
  else return openWhisper(r) end
end

local function schedule(box,kind,target,submitted,autocomplete)
  if not permitted() or not box:HasFocus() or not readable(target) then return end
  local owner=UI:GetChatWindow(box.sunderChatFrame)
  if not owner or owner.editBox~=box then return end
  local w=Core:GetModule("Whispers",true)
  local loan=w and w.replyEditors and w.replyEditors[box]
  local r={box=box,owner=owner,presentation=loan and loan.target or owner,profile=Core.db.profile,
    kind=kind,target=target,claim=UI.inputFrame,submitted=submitted,autocomplete=autocomplete}
  if w and w.records and w.records[owner.chatFrame] then r.sender=w:ConversationGuard(owner.chatFrame) end
  if kind=="CHANNEL" then
    local id,name=GetChannelName(target)
    if not readable(id) or not readable(name) or id~=target or type(name)~="string" or name=="" then return end
    r.channelName=name
  end
  box.sunderChatRequest=r
  local function finish()
    if box.sunderChatRequest==r then box.sunderChatRequest=nil end
  end
  C_Timer.After(0,function()
    -- A newly created private frame is placed on the following tick.
    if resolve(r) then C_Timer.After(0,finish) else finish() end
  end)
end

function UI:ObserveChatCommand(box,msg,command,send)
  if not readable(command) or not readable(msg) or not readable(send) or type(command)~="string" then return end
  local kind=box:GetChatType()
  if not readable(kind) then return end
  local submitted=send==1
  if submitted and msg~="" then return end
  local index=hash_ChatTypeInfoList and hash_ChatTypeInfoList[command]
  if not readable(index) then return end
  if kind=="CHANNEL" then
    local n=tonumber(command:match("^/(%d+)$"))
    if not n or not matches(box,kind,n) then return end
  elseif kind=="WHISPER" or kind=="BN_WHISPER" then
    if submitted or index~="WHISPER" and index~="SMART_WHISPER" then return end
  elseif index~=kind or not rooms[kind] and not public[kind] then return end
  local text=box:GetText()
  if not readable(text) or type(text)~="string" or text:sub(1,1)=="/" then return end
  local target=address(box,kind)
  if readable(target) and (not submitted or text=="") then schedule(box,kind,target,submitted) end
end

-- The native autocomplete callback sets the target directly, bypassing
-- HandleChatType. Wait for Blizzard to consume the original /w first.
function UI:ObserveTellTarget(box,target)
  if not box:HasFocus() or not readable(target) or not target then return end
  local text=box:GetText()
  if not readable(text) or type(text)~="string" then return end
  local command=text:match("^(/%S+)%s")
  local index=command and hash_ChatTypeInfoList and hash_ChatTypeInfoList[command:upper()]
  if readable(index) and (index=="SMART_WHISPER" or index=="WHISPER") then
    schedule(box,nil,target,false,true)
  end
end
