local Core=unpack(select(2,...))
local Manager=Core.Components.WindowManager
local L=Core.Translate or string.format

-- The existing header remains the drag surface. Only the tab hit rectangles
-- and overflow button take input, leaving a gap before the window commands.
local DRAG_SPACE=20

local function presentSolo(host,show)
  if host.nativeHeader then
    Manager:SetNativeGroupTabs(host,not show)
    return
  end
  host.hubTitle:SetShown(show)
  host.hubTitleButton:SetShown(show)
  host.hubMark:SetShown(show and (Core.db.profile.chatTitleIcons~=false or not host.roomController and not host:UsesChatAppearance()))
  if host.headerConversationNavigation then host.headerConversationNavigation:SetShown(show) end
  if host.unreadBadge then
    if show then Manager:LayoutUnreadIndicator(host.unreadBadge) else host.unreadBadge:Hide() end
  end
  if not show and host.hubChrome.watchStar then host.hubChrome.watchStar:Hide() end
end

local function current(button,owner,group,profile,frame)
  local member=button.host
  return owner and group and group.active==owner and member.tabGroup==group and owner.tabGroup==group
    and button.groupOwner==owner and Core.db.profile==profile
    and (not member.nativeSource or frame==member.nativeSource())
end

local function clickTab(button,mouse)
  local owner,member=button.groupOwner,button.host
  local held=button.groupPress
  button.groupPress=nil
  if not owner or not button:IsVisible() then return end
  if held and not current(button,held.owner,held.group,held.profile,held.frame) then return end
  if not current(button,owner,owner.tabGroup,Core.db.profile,button.groupFrame) then return end
  if member.nativeSource and (mouse=="RightButton" or mouse=="MiddleButton"
    or IsShiftKeyDown and IsShiftKeyDown() or IsControlKeyDown and IsControlKeyDown()
    or IsAltKeyDown and IsAltKeyDown()) then
    Manager:ClickNativeGroupTab(member,button,mouse)
  elseif member==owner and mouse=="RightButton" then
    member:WorkspaceMenu(button)
  elseif member==owner and member.hubTitleButton and not member.roomController and (not mouse or mouse=="LeftButton") then
    -- The shared title replaces the solo conversation button. Open its
    -- picker against this visible tab only after the window is expanded.
    member.hubOpenedAt=GetTime();member.lastUserInteraction=member.hubOpenedAt
    if member.minimized then member:SetMinimized(false)
    elseif #member.hubOrder>0 then member:ShowConversationPicker(false,button) end
  elseif not mouse or mouse=="LeftButton" then
    Manager:SelectGroupTab(member)
  end
end

-- One button follows each member. Move only this presentation control when
-- another shell takes over, never a chat frame, renderer or editor.
local function prepare(owner,header,member,size,info)
  if not info then return end
  local button=member.groupTabButton
  if not button then
    button=Manager:CreateRoomTabButton(header)
    member.groupTabButton=button
    button:RegisterForClicks("LeftButtonUp","RightButtonUp","MiddleButtonUp")
    button:SetScript("OnClick",clickTab)
    button:HookScript("OnMouseDown",function(b)
      b.groupPress={owner=b.groupOwner,group=b.host.tabGroup,profile=Core.db.profile,frame=b.groupFrame}
    end)
    button:HookScript("OnHide",function(b)
      if b.groupPress then b.groupPress={} end
    end)
    Manager:BindGroupDrag(button,member)
  elseif button:GetParent()~=header then
    button:Hide()
    button:SetParent(header)
    button.layoutWidth=nil
  end
  button.groupFrame,button.groupOwner,button.selectedGroupTab=info.frame,owner,member==owner
  info.host,info.id,info.hint=member,info.roomID,info.label
  Manager:PrepareRoomTabButton(button,info,size,info.unread or 0,false)
  local marked=Core.db.profile.chatTitleIcons~=false and (not info.frame or Manager:NativeGroupIcon(info.frame))
  button.markWidth=marked and Manager:TitleIconSize()+Manager:HeaderIconGap(false) or 0
  local full=button.naturalWidth+button.markWidth
  button.insetBudget=math.min(4,math.floor((full-Manager.MINIMIZED_TAB_MIN_WIDTH)/2))
  button.tabWidth=full-button.insetBudget*2
  return button
end

local function showOverflow(more)
  local owner,profile=more.groupOwner,Core.db.profile
  if not owner or not more:IsVisible() then return end
  local group,omitted=owner.tabGroup,more.omitted
  Core:GetModule("Fonts"):CreateContextMenu(more,function(_,menu)
    for _,button in ipairs(omitted) do
      local frame=button.groupFrame
      local label=button.roomLabel
      if button.unreadCount>0 then label=label.."  ·  "..Manager:UnreadMessageText(button.unreadCount,button.roomID) end
      if button.watchSignal then label=label.."  ·  "..L("Watched item") end
      menu:CreateButton(label,function()
        if current(button,owner,group,profile,frame) and more:IsVisible() and not button:IsShown() then
          Manager:SelectGroupTab(button.host)
        end
      end)
    end
  end)
end

local function styleOverflow(button)
  local color=Core.GetThemeColor and Core:GetThemeColor("tabTextColor")
  local r,g,b=1,.82,.4
  if not button.hovered and button.unreadCount==0 and color then r,g,b=color.r,color.g,color.b end
  for _,dot in ipairs(button.sunderDots) do dot:SetVertexColor(r,g,b) end
  button.sunderText:SetTextColor(r,g,b)
end

local function overflow(owner,header,size,count)
  local more=owner.groupOverflow
  if not more then
    more=CreateFrame("Button",nil,header)
    owner.groupOverflow=more
    more.groupOwner=owner
    more.sunderDots=Manager:CreateOverflowDots(more,"LEFT",4)
    more.sunderText=more:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
    more.sunderText:SetPoint("LEFT",more,"LEFT",11,0)
    Manager:CenterHeaderLabel(more.sunderText)
    Manager:BindFilterButton(more,styleOverflow)
    more:SetScript("OnClick",showOverflow)
  end
  Manager:ApplyWindowTitle(more.sunderText)
  local sample=string.rep("8",#tostring(count))
  more.sunderText:SetText(sample)
  local width=math.max(Manager:HeaderButtonSize(),Manager:TextWidth(more.sunderText,sample,size)+15)
  more:SetSize(width,Manager:HeaderButtonSize())
  more:SetFrameLevel(header:GetFrameLevel()+1)
  more.omitted,more.unreadCount={},0
  return more,width
end

local function clearOverflow(host)
  local more=host.groupOverflow
  if more then more:Hide();more.omitted=nil end
end

function Manager:HideGroupTabs(host)
  if not host.groupButtons then return end
  for _,button in ipairs(host.groupButtons) do
    if button.groupOwner==host then button:Hide() end
  end
  host.groupButtons=nil
  clearOverflow(host)
  presentSolo(host,true)
end

function Manager:LayoutGroupTabs(host)
  local group=host.tabGroup
  if not group or group.active~=host or #group.members<2 then return self:HideGroupTabs(host) end
  local header=self:GroupHeader(host)
  local width=(host.nativeHeader or host.hub):GetWidth()
  local size,gap=self:WindowTitleSize(),self.MINIMIZED_TAB_GAP
  local x=self:HeaderTitleInset()
  local available=width-x-(host.headerActionWidth or header.windowActionWidth or 0)-DRAG_SPACE
  local tabs,admitted,total={},{},-gap
  -- Reserve names across the entire group before measuring or overflowing.
  local rooms,native=self:GroupRoomIndex(group.members)
  for _,member in ipairs(group.members) do
    local info=native[member] or self:GroupRoomInfo(member,rooms)
    local button=prepare(host,header,member,size,info)
    if button then
      tabs[#tabs+1]=button
      admitted[button]=true
      total=total+button.tabWidth+gap
    end
  end
  local selected=host.groupTabButton
  if #tabs<2 or not admitted[selected] then
    for _,button in ipairs(tabs) do button:Hide() end
    return self:HideGroupTabs(host)
  end
  presentSolo(host,false)

  -- Reserve the selected tab first, then admit the remaining tabs in order.
  -- Paint in the original order, even when the selection follows overflow.
  local more,used,shown=nil,total,#tabs
  if total>available then
    local space
    more,space=overflow(host,header,size,#tabs-1)
    available=math.max(1,available-space-gap)
    if selected.tabWidth>available then
      if selected.markWidth>0 then
        selected.tabWidth=selected.tabWidth-selected.markWidth
        selected.markWidth=0
      end
      selected.tabWidth=math.min(available,selected.tabWidth)
    end
    used,shown=selected.tabWidth,1
    local full=false
    for _,button in ipairs(tabs) do
      if button~=selected then
        if full or used+gap+button.tabWidth>available then
          full=true
          admitted[button]=nil
          more.omitted[#more.omitted+1]=button
          more.unreadCount=more.unreadCount+button.unreadCount
          button:Hide()
        else
          used,shown=used+gap+button.tabWidth,shown+1
        end
      end
    end
  else
    clearOverflow(host)
  end
  local extra=math.max(0,math.floor((available-used)/(shown*2)))
  local visible={}
  for _,button in ipairs(tabs) do
    if admitted[button] then
      local restore=math.min(extra,button.insetBudget)
      button.compactPadding=self.MINIMIZED_TAB_PADDING-button.insetBudget+restore
      button.tabWidth=button.tabWidth+2*restore
      x=self:PlaceRoomTabButton(button,x,header,button.markWidth)+gap
      visible[#visible+1]=button
    end
  end
  for _,button in ipairs(host.groupButtons or {}) do
    if button.groupOwner==host and not admitted[button] then button:Hide() end
  end
  host.groupButtons=visible
  if more then
    more.hiddenCount=#more.omitted
    more.sunderText:SetText(tostring(more.hiddenCount))
    more:ClearAllPoints();more:SetPoint("LEFT",header,"LEFT",x,0)
    styleOverflow(more)
    more:Show()
  end
end
