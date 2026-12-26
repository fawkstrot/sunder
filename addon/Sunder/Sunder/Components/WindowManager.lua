local Core, Constants = unpack(select(2,...))
local L = Core.Translate or string.format
-- Shared chrome policy; adapters keep native input, rendering and geometry ownership.
local Manager={}
Core.Components.WindowManager=Manager

-- Lighten the surface by the same amount on either room style. Each
-- field keeps its own focus handling, hint, icon and hit target.
function Manager:StyleInputFill(field,focused,hovered)
  if not field.fill then
    field.fill=field:CreateTexture(nil,"BACKGROUND")
    field.fill:SetAllPoints()
  end
  field.fill:SetColorTexture(1,1,1,focused and .07 or hovered and .055 or .04)
end

function Manager:BodyPadding()
  return math.max(0, math.min(32, tonumber(Core.db.profile.bodyPadding) or 8))
end
function Manager:FrameStyle()
  local choice = Core.db.profile.windowFrameStyle
  if choice == "bronze" then return "bronze" end
  if choice == nil or choice == "inherit" then
    local ellesmere = Core:GetModule("Ellesmere", true)
    if ellesmere and ellesmere.renderedWindowLook == "forever" then return "bronze" end
  end
  return "current"
end
-- Shared geometry preferences. Content/header metrics can require more room.
Manager.WINDOW_MIN_WIDTH=360
Manager.WINDOW_MIN_HEIGHT=220
Manager.MINIMUM_WIDTH_FLOOR=280
Manager.MINIMUM_HEIGHT_FLOOR=160
Manager.HEADER_TITLE_GAP=3
Manager.HEADER_ICON_SIZE=12
Manager.TAB_COMPACT_PADDING=4
Manager.MINIMIZED_TAB_PADDING=8
Manager.MINIMIZED_TAB_MIN_WIDTH=44
Manager.MINIMIZED_TAB_GAP=1
function Manager:TabInsetBudget(width)
  local spare=self.MINIMIZED_TAB_PADDING-self.TAB_COMPACT_PADDING
  return math.min(spare,math.max(0,math.floor((width-self.MINIMIZED_TAB_MIN_WIDTH)/2)))
end
function Manager:TitleIconSize()
  return math.max(10,math.min(18,tonumber(Core.db.profile.chatTitleIconSize) or self.HEADER_ICON_SIZE))
end
-- The bevel and its cut corners sit inside the window. Clip the actual list
-- above them, even on profiles with no content padding.
function Manager:PeopleListBottomInset() return math.max(5,self:BodyPadding()) end
function Manager:HeaderHeight() return Constants.DOCK_HEIGHT end
function Manager:HeaderRowHeight() return Constants.DOCK_ROW_HEIGHT end
function Manager:HeaderRowInset() return (self:HeaderHeight()-self:HeaderRowHeight())/2 end
function Manager:HeaderButtonSize() return 24 end
function Manager:HeaderButtonGap() return 1 end
function Manager:HeaderTitleInset() return 8 end
function Manager:HeaderTextPadding()
  return math.max(0,tonumber(Core.db.profile.textLeftPadding) or Core.defaults.profile.textLeftPadding or 4)
end
function Manager:HeaderIconGap(hasUnread)
  if hasUnread then return self.HEADER_TITLE_GAP end
  return math.max(2,math.min(12,tonumber(Core.db.profile.chatTitleIconGap) or 6))
end
function Manager:HeaderFontSize(size) return math.min(size, self:HeaderRowHeight()-4) end
-- Follow the actual message size, even on profiles with a different dock font.
local function chatSize(key)
  local p=Core.db.profile
  local override=tonumber(p[key]) or 0
  return math.max(8,override>0 and override or tonumber(p.messageFontSize) or 13)
end
function Manager:WindowTitleSize() return self:HeaderFontSize(chatSize("windowTitleFontSize")) end
function Manager:MemberListSize() return math.min(32,chatSize("memberListFontSize")) end
function Manager:ApplyWindowTitle(label,button)
  local font=Core:GetModule("Fonts"):ApplyLabel(label,self:WindowTitleSize(),"windowTitleFont")
  if font and button then self:BindButtonFont(button,font)end
  label:SetWordWrap(false)
end
function Manager:ApplyGuildName(label,featured)
  local size=featured and math.min(23,self:WindowTitleSize()+7) or math.min(18,self:WindowTitleSize()+2)
  Core:GetModule("Fonts"):ApplyLabel(label,size,"windowTitleFont")
  label:SetWordWrap(false)
  local accent=Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor")
  if accent then
    -- Keep the name brighter than rank text even with a dark custom accent.
    label:SetTextColor(.74+.26*accent.r,.68+.24*accent.g,.44+.38*accent.b)
  else label:SetTextColor(1,.82,.48) end
  return size
end
local function paintTextFeedback(manager,button)
  local held=button.actionHeld
  local tone=held and "held" or button.hoverTone
  manager:HighlightText(button.actionHoverLabel,true,tone)
  if button.actionFill then button.actionFill:SetColorTexture(1,.77,.41,held and .12 or .09) end
end

function Manager:BindButtonFont(button,font)
  -- A native hover or press can reapply the button's font to its label.
  -- Match the face and size used for layout, including while held.
  button:SetNormalFontObject(font)
  button:SetHighlightFontObject(font)
  button:SetDisabledFontObject(font)
  button:SetPushedTextOffset(0,0)
  if button.actionHoverLabel then paintTextFeedback(self,button)
  elseif button.hoverTone=="ivory" then button:GetFontString():SetTextColor(.95,.78,.46) end
end
function Manager:BindTitleButtonFont(button)
  self:BindButtonFont(button,"SunderWindowTitleFont")
end
function Manager:ApplyMessageFont(label,button)
  local size=tonumber(Core.db.profile.messageFontSize) or 13
  local font=Core:GetModule("Fonts"):ApplyLabel(label,size,"messageFont")
  if font and button then self:BindButtonFont(button,font) end
  return size
end
function Manager:ApplyMemberFont(label,size,button)
  local font=Core:GetModule("Fonts"):ApplyLabel(label,size or self:MemberListSize(),"memberListFont")
  if font and button then self:BindButtonFont(button,font) end
end
function Manager:CenterHeaderLabel(label)
  label:SetHeight(self:HeaderRowHeight())
  label:SetJustifyV("MIDDLE")
end
local function readableCoordinate(value)
  return (not issecretvalue or not issecretvalue(value)) and (not canaccessvalue or canaccessvalue(value))
    and type(value)=="number" and math.abs(value)<math.huge
end
-- Extra room for readable content should never demand more screen space
-- than the maximized reading view. Explicit shared limits still apply.
function Manager:ReadingWidth()
  local width=UIParent and UIParent.GetWidth and UIParent:GetWidth()
  return readableCoordinate(width) and width>0 and math.min(1100,width-32) or 1100
end
function Manager:ReadingHeight()
  local height=UIParent and UIParent.GetHeight and UIParent:GetHeight()
  return readableCoordinate(height) and height>0 and math.min(720,height-64) or 720
end
function Manager:FloatingRoster(host)
  -- Practice and mounted rooms inherit another owner's available area.
  if host.isolatedRoom or host.inMain or host.dockTransition then return end
  local room=host.roomController or host
  if room.RosterContentHeight then return room end
end
function Manager:RosterExpandedHeight(host)
  local size=math.max(host:InterfaceTextSize(),self:MemberListSize())
  local room=self:FloatingRoster(host)
  local required=room and math.min(room:RosterContentHeight(),self:ReadingHeight()) or 0
  return math.max(required,self:HeaderHeight()+size*4+self:BodyPadding()*5+30)
end
function Manager:RoomHeaderMinimumWidth(host,titleInset)
  return titleInset+host:HeaderPadding()+math.max(42,self:WindowTitleSize()*3)
end
function Manager:MinimumTextWidth(size)
  return size*14+self:BodyPadding()*2
end
function Manager:MinimumWindowSize(host)
  local p=Core.db.profile
  local size=math.max(tonumber(p.messageFontSize) or 13,tonumber(p.tabFontSize) or 13)
  local width=math.max(self.MINIMUM_WIDTH_FLOOR,tonumber(p.windowMinWidth) or self.WINDOW_MIN_WIDTH,self:MinimumTextWidth(size))
  local height=math.max(self.MINIMUM_HEIGHT_FLOOR,tonumber(p.windowMinHeight) or self.WINDOW_MIN_HEIGHT,
    self:HeaderHeight()+size*4+self:BodyPadding()*2)
  if host then
    width=math.max(width,host.minimumWorkspaceWidth or 0)
    height=math.max(height,host.minimumContentHeight or 0)
    local people=host.HasExpandedPeopleList and host:HasExpandedPeopleList()
      or not host.HasExpandedPeopleList and host.IsConversationList and host:IsConversationList()
    if people then
      -- This size describes the floating restore rectangle even when the
      -- mounted list uses General's actual viewport for its live layout.
      local limits=host
      if not host.isolatedRoom and host.roomController and host.roomController.RosterContentHeight then
        limits=host.roomController
      end
      height=math.max(height,self:RosterExpandedHeight(limits))
      if self:FloatingRoster(limits) then width=math.max(width,self:MinimumRosterWidth(limits)) end
    end
  end
  return width,height
end
function Manager:ClampWindowSize(width,height,host)
  local minimumWidth,minimumHeight=self:MinimumWindowSize(host)
  return math.max(minimumWidth,tonumber(width) or minimumWidth),math.max(minimumHeight,tonumber(height) or minimumHeight)
end
-- Native detached frames exclude the Sunder header from their height. Keep
-- engine limits and requested geometry in that coordinate space, from one policy.
-- Native shells contain input space just like roster/Whispers rooms. The root
-- remains the visible resize boundary; editor growth consumes transcript space.
function Manager:ContainedEditorSpace(root,editor)
  if not root or not root.containsChatEditor or not editor then return 0,0 end
  local anchor=Core.db.profile.editBoxAnchor
  local extent=math.max(0,editor:GetHeight()+(anchor.position=="ABOVE" and anchor.yOfs or -anchor.yOfs))
  if anchor.position=="ABOVE" then return extent,0 end
  return 0,extent
end
function Manager:NativeWindowMinimumSize()
  local width,height=self:MinimumWindowSize()
  return width,math.max(1,height-Constants.DOCK_HEIGHT)
end
function Manager:ApplyNativeWindowMinimums(frame)
  if InCombatLockdown() then return end
  local width,height=self:NativeWindowMinimumSize()
  if frame.SetResizeBounds then frame:SetResizeBounds(width,height)
  elseif frame.SetMinResize then frame:SetMinResize(width,height) end
end
function Manager:ClampNativeWindowSize(width,height)
  local minimumWidth,minimumHeight=self:NativeWindowMinimumSize()
  return math.max(minimumWidth,tonumber(width) or minimumWidth),math.max(minimumHeight,tonumber(height) or minimumHeight)
end
function Manager:RefreshWindowMinimums()
  if InCombatLockdown() then
    if not self.minimumEvents then
      self.minimumEvents=CreateFrame("Frame")
      self.minimumEvents:SetScript("OnEvent",function(frame)frame:UnregisterEvent("PLAYER_REGEN_ENABLED");self:RefreshWindowMinimums()end)
    end
    self.minimumEvents:RegisterEvent("PLAYER_REGEN_ENABLED");return
  end
  local config=Core:GetModule("Config",true)
  if config and config.RefreshWindowSizeOptions then config:RefreshWindowSizeOptions() end
  local ui=Core:GetModule("UIManager",true)
  local p=Core.db.profile
  p.frameWidth,p.frameHeight=self:ClampWindowSize(p.frameWidth,p.frameHeight)
  Core:Dispatch(Constants.ACTIONS.UpdateConfig("frameWidth"));Core:Dispatch(Constants.ACTIONS.UpdateConfig("frameHeight"))
  local whispers=Core:GetModule("Whispers",true)
  local hosts={}
  for _,host in pairs(whispers and whispers.workspaces or {})do hosts[host]=true end
  for _,room in pairs(self.chatRooms or {})do if room.room then hosts[room.room]=true end end
  for host in pairs(hosts)do
    local cfg=host:HubSettings()
    if not host.inMain then
      cfg.hubWidth,cfg.hubHeight=self:ClampWindowSize(cfg.hubWidth,cfg.hubHeight,host)
      if host.hub and not host.minimized and not host.collapseAnimation then
        host.hub:SetSize(cfg.hubWidth,cfg.hubHeight);host:LayoutHub()
      end
    end
  end
  for _,window in pairs(ui and ui.state and ui.state.windows or {})do
    local frame=window.chatFrame
    if frame and window.active~=false and not frame.isDocked and not self:GetChatRoom(frame) and not (whispers and whispers.IsGrouped and whispers:IsGrouped(frame)) then
      self:ApplyNativeWindowMinimums(frame)
      frame:SetSize(self:ClampNativeWindowSize(frame:GetWidth(),frame:GetHeight()))
      ui:RefreshChatFrameLayout(frame)
    end
  end
  if self.WindowGeometryChanged then self:WindowGeometryChanged() end
end
local ICONS="Interface\\AddOns\\Sunder\\Media\\Icons\\"
Manager.CHAT_TITLE_TEXTURE=ICONS.."chat-title.tga"
function Manager:CreateOverflowDots(button,side,offset)
  local dots={}
  for i=1,3 do
    local dot=button:CreateTexture(nil,"ARTWORK")
    dot:SetTexture(ICONS.."unread.tga")
    dot:SetSize(4,4)
    dot:SetPoint(side,button,side,offset,(2-i)*4)
    dots[i]=dot
  end
  return dots
end
-- Whispers and its custom groups share one mark. Party can convert to a
-- raid without replacing its host, so resolve the current mode on refresh.
function Manager:RoomGlyph(id,owner)
  if owner and id=="trade" then return "trade" end
  if owner and id=="guild" then return "guild" end
  if owner and id=="party" then return owner.raid and "raid" or "party" end
  return "whispers"
end

function Manager:ApplyRoomIcon(texture,host,id,controller)
  if host then id,controller=host.hostId,host.roomController end
  local glyph=self:RoomGlyph(id,controller)
  if texture.roomGlyph~=glyph then
    texture:SetTexture(ICONS..glyph..".tga")
    texture.roomGlyph=glyph
  end
end

-- A shallow bevel with lit top/left edges and subdued bottom/right edges.
-- Points are relative to the actual surface so the rim follows resize and clipping.
local bronzeSegments={
  {"TOPLEFT",5,-1,"TOPRIGHT",-5,-1},
  {"TOPRIGHT",-5,-1,"TOPRIGHT",-1,-5},
  {"TOPRIGHT",-1,-5,"BOTTOMRIGHT",-1,5},
  {"BOTTOMRIGHT",-1,5,"BOTTOMRIGHT",-5,1},
  {"BOTTOMRIGHT",-5,1,"BOTTOMLEFT",5,1},
  {"BOTTOMLEFT",5,1,"BOTTOMLEFT",1,5},
  {"BOTTOMLEFT",1,5,"TOPLEFT",1,-5},
  {"TOPLEFT",1,-5,"TOPLEFT",5,-1},
}
local bronzeBevel={
  {.78,.59,.39},{.65,.43,.25},{.45,.29,.17},{.46,.30,.18},
  {.51,.35,.22},{.59,.40,.23},{.65,.46,.29},{.81,.61,.41},
}
-- The mask's six-pixel slices meet the outer stroke at (5, 1) and (1, 5).
local function BronzeBackingMask(surface)
  if surface.bronzeMask~=nil then return surface.bronzeMask end
  local frame=surface.frame
  if not (frame.CreateMaskTexture and surface.header.AddMaskTexture and surface.header.RemoveMaskTexture) then
    surface.bronzeMask=false
    return
  end
  local mask=frame:CreateMaskTexture()
  if not mask.SetTextureSliceMargins then
    surface.bronzeMask=false
    return
  end
  mask:SetTexture("Interface\\AddOns\\Sunder\\Media\\Brand\\ChamferMask.tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
  mask:SetTextureSliceMargins(6,6,6,6)
  if mask.SetTextureSliceMode and Enum and Enum.UITextureSliceMode then
    mask:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
  end
  mask:SetAllPoints(frame)
  surface.bronzeMask=mask
  return mask
end
local windowBackingKeys={"headerBacking","header","body","fade","sidebar","headerRule","headerShadow","divider"}
local function ShapeWindowBacking(surface,mask)
  if not mask then
    for texture in pairs(surface.maskedBacking or {}) do texture:RemoveMaskTexture(surface.bronzeMask) end
    surface.maskedBacking=nil
    return
  end
  local attached=surface.maskedBacking or {}
  surface.maskedBacking=attached
  local function attach(texture)
    if not attached[texture] then
      texture:AddMaskTexture(mask)
      attached[texture]=true
    end
  end
  for _,key in ipairs(windowBackingKeys) do attach(surface[key]) end
  for _,texture in pairs(surface.fade.sunderGradientParts or {}) do attach(texture) end
end
local function CreateBronzeBorder(surface)
  local frame, lines=surface.frame,{}
  for layer=1,2 do
    local stroke=layer==1 and 2 or 1
    local function offset(value) return math.abs(value)==1 and value*layer or value end
    for _,segment in ipairs(bronzeSegments) do
      local line=frame:CreateLine(nil,"OVERLAY",nil,layer)
      line:SetThickness(stroke)
      line:SetStartPoint(segment[1],frame,offset(segment[2]),offset(segment[3]))
      line:SetEndPoint(segment[4],frame,offset(segment[5]),offset(segment[6]))
      lines[#lines+1]=line
    end
  end
  return lines
end
local function PaintWindowBorder(surface,bronze,alpha)
  local stamp=(bronze and "bronze:" or "current:")..alpha
  if surface.borderStamp==stamp then return end
  surface.borderStamp=stamp
  for _,line in ipairs(surface.edges)do
    line:SetShown(not bronze)
    if not bronze then line:SetColorTexture(.64,.69,.76,alpha)end
  end
  if bronze then surface.bronzeBorder=surface.bronzeBorder or CreateBronzeBorder(surface)end
  for index,line in ipairs(surface.bronzeBorder or {}) do
    line:SetShown(bronze and alpha>0)
    if bronze then
      if index<=#bronzeSegments then line:SetColorTexture(.17,.105,.064,alpha)
      else
        local color=bronzeBevel[index-#bronzeSegments]
        line:SetColorTexture(color[1],color[2],color[3],alpha)
      end
    end
  end
end
-- Sample only the field of the quest header. Its baked lower stripe moves
-- when stretched, so both finishes use the same explicit divider instead.
local function HeaderBand(manager)
  if manager.headerBand~=nil then return manager.headerBand end
  local info=C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("ui-questtracker-primary-objective-header")
  if info and (info.file or info.filename) and info.leftTexCoord and info.rightTexCoord and info.topTexCoord and info.bottomTexCoord then
    local left,top=info.leftTexCoord,info.topTexCoord
    local width,height=info.rightTexCoord-left,info.bottomTexCoord-top
    manager.headerBand={info.file or info.filename,left+width*(64/300),left+width*(176/300),top+height*(9/40),top+height*(31/40)}
  else
    manager.headerBand=false
  end
  return manager.headerBand
end
-- All title bars use UIParent's scale. A single UI unit can fall between
-- pixels at small scales. Grow both strokes inward, keeping the bottom fixed.
local headerStrokes=setmetatable({},{__mode="k"})
local strokeEvents,strokeHeight
local function RefreshStrokeHeight()
  local height=1
  if GetScreenHeight and GetPhysicalScreenSize then
    local _,pixels=GetPhysicalScreenSize()
    if pixels>0 then height=math.max(1,GetScreenHeight()/pixels) end
  end
  if height==strokeHeight then return end
  strokeHeight=height
  for line in pairs(headerStrokes) do line:SetHeight(height) end
end
local function SizeHeaderStroke(stroke)
  if not strokeEvents and GetScreenHeight and GetPhysicalScreenSize then
    strokeEvents=CreateFrame("Frame")
    strokeEvents:RegisterEvent("UI_SCALE_CHANGED")
    strokeEvents:RegisterEvent("DISPLAY_SIZE_CHANGED")
    strokeEvents:SetScript("OnEvent",RefreshStrokeHeight)
  end
  RefreshStrokeHeight()
  if not headerStrokes[stroke] then
    headerStrokes[stroke]=true
    stroke:SetHeight(strokeHeight)
  end
end
local function PaintWindowHeader(surface,height,bronze,band,r,g,b,alpha)
  local header,rule,shadow=surface.header,surface.headerRule,surface.headerShadow
  local inset=band and 3 or 0
  if surface.headerInset~=inset then
    surface.headerInset=inset
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT",surface.frame,"TOPLEFT",0,-inset)
    header:SetPoint("TOPRIGHT",surface.frame,"TOPRIGHT",0,-inset)
    header:SetHeight(height-inset)
  end
  if band then
    if surface.headerBand~=band then
      header:SetTexture(band[1]);header:SetTexCoord(band[2],band[3],band[4],band[5])
    end
    header:SetVertexColor(1,1,1,alpha)
  else
    if surface.headerBand then header:SetTexCoord(0,1,0,1)end
    header:SetVertexColor(1,1,1,1)
    header:SetColorTexture(r,g,b,alpha)
  end
  if bronze then rule:SetColorTexture(.68,.49,.31,alpha*(band and .52 or .45))
  else rule:SetColorTexture(.64,.69,.76,alpha*.32)end
  if shadow.SetGradient and CreateColor then
    shadow:SetColorTexture(1,1,1,1)
    shadow:SetGradient("VERTICAL",CreateColor(0,0,0,alpha*.4),CreateColor(0,0,0,0))
  else
    shadow:SetColorTexture(0,0,0,alpha*.4)
  end
  surface.headerBand=band
  rule:SetShown(alpha>0)
  shadow:SetShown(alpha>0)
end
-- Give the passive rule and its hit target the same root coordinates. A button
-- anchored through a moving texture can lag behind the list during a drag.
function Manager:AnchorPeopleDivider(region, root, width, top)
  region:ClearAllPoints()
  local start, inset = top + 6, 7
  region:SetPoint("TOPLEFT", root, "TOPLEFT", width, -start)
  region:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", width, inset)
  return start + inset
end

-- When the room is shorter than the toolbar and the two divider insets,
-- the anchors cross. Keep the rail mounted without drawing into the title.
local function UpdateDividerBounds(surface,height)
  if not surface.dividerInset then return end
  local inverted=height<=surface.dividerInset
  if surface.dividerInverted~=inverted then
    surface.dividerInverted=inverted
    surface.divider:SetAlpha(inverted and 0 or 1)
  end
end

-- One surface implementation for every chat type. Adapters supply geometry only.
function Manager:ApplySurface(root,options)
  options=options or {}
  local t=root.windowSurface
  if not t then
    local panel=CreateFrame("Frame",nil,root);panel:SetAllPoints();panel:SetFrameLevel(root:GetFrameLevel())
    t={frame=panel,edges={}};root.windowSurface=t
    -- Native detached docks can construct their grip before registering the surface.
    -- Its final anchor must follow the body extent that also bounds the scrollbar.
    if root.windowResizeGrip then
      root.windowResizeGrip:ClearAllPoints()
      root.windowResizeGrip:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-2,2)
    end
    t.bodyFrame=CreateFrame("Frame",nil,panel);t.bodyFrame:SetFrameLevel(panel:GetFrameLevel())
    t.body=t.bodyFrame:CreateTexture(nil,"BACKGROUND",nil,-2);t.body:SetAllPoints()
    t.fade=t.bodyFrame:CreateTexture(nil,"BACKGROUND");t.fade:SetAllPoints();t.bodyFrame.fill=t.fade
    t.sidebar=t.bodyFrame:CreateTexture(nil,"ARTWORK")
    t.divider=t.bodyFrame:CreateTexture(nil,"OVERLAY")
    t.headerBacking=panel:CreateTexture(nil,"BACKGROUND",nil,-2)
    t.headerBacking:SetPoint("TOPLEFT");t.headerBacking:SetPoint("TOPRIGHT")
    t.headerBacking:SetHeight(self:HeaderHeight())
    t.header=panel:CreateTexture(nil,"BACKGROUND");t.headerRule=panel:CreateTexture(nil,"BORDER")
    t.headerShadow=panel:CreateTexture(nil,"BORDER")
    -- Keep the visible title centered on the same 28-unit band as its buttons.
    -- Shade the inside of the lower edge without extending into the body.
    t.headerRule:SetPoint("BOTTOMLEFT",t.headerBacking,"BOTTOMLEFT",1,0)
    t.headerRule:SetPoint("BOTTOMRIGHT",t.headerBacking,"BOTTOMRIGHT",-1,0)
    t.headerShadow:SetPoint("BOTTOMLEFT",t.headerRule,"TOPLEFT");t.headerShadow:SetPoint("BOTTOMRIGHT",t.headerRule,"TOPRIGHT")
    t.headerShadow:SetHeight(3)
    for _,edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"})do
      local line=panel:CreateTexture(nil,"OVERLAY");t.edges[#t.edges+1]=line
      if edge=="TOP" or edge=="BOTTOM" then line:SetPoint(edge.."LEFT");line:SetPoint(edge.."RIGHT");line:SetHeight(1)
      else line:SetPoint("TOP"..edge);line:SetPoint("BOTTOM"..edge);line:SetWidth(1)end
    end
  end
  local profile=Core.db.profile
  local color=options.color or profile.chatBackgroundColor or {r=.035,g=.04,b=.05,a=.5}
  local header=options.headerColor or profile.headerBackgroundColor or color
  local alpha=math.max(0,math.min(1,options.opacity or color.a or .5))
  local headerAlpha=math.max(0,math.min(1,options.headerOpacity or header.a or alpha))
  local top=options.headerless and 0 or self:HeaderHeight()
  local sidebar=options.sidebarWidth or 0
  local listTop=options.listTop or top
  local extent=options.bottomExtent or 0
  local visible=options.bodyVisible~=false
  local mask=self:FrameStyle()=="bronze" and t.frame.CreateLine and BronzeBackingMask(t)
  local bronze=not not mask
  local borderAlpha=options.borderOpacity or (alpha>0 and (bronze and .86 or .16) or 0)
  local headerRed,headerGreen,headerBlue=header.r,header.g,header.b
  local defaultHeader=Core.defaults.profile.headerBackgroundColor
  local band
  if bronze and not options.headerColor and defaultHeader
    and headerRed==defaultHeader.r and headerGreen==defaultHeader.g and headerBlue==defaultHeader.b then
    headerRed,headerGreen,headerBlue=.076,.054,.043
    band=HeaderBand(self)
  end
  local stamp=table.concat({root:GetWidth(),root:GetHeight(),root:GetFrameLevel(),top,listTop,sidebar,extent,
    color.r,color.g,color.b,alpha,headerRed,headerGreen,headerBlue,headerAlpha,
    borderAlpha,tostring(bronze),tostring(not not band),tostring(visible),tostring(options.fade~=false),
    profile.backgroundFadeLeftPercent or 0,profile.backgroundFadeRightPercent or 0},":")
  SizeHeaderStroke(t.headerRule)
  if t.paintStamp==stamp then return t end
  t.paintStamp=stamp
  t.bodyTop=top;t.bottomExtent=extent
  t.frame:ClearAllPoints();t.frame:SetPoint("TOPLEFT",root,"TOPLEFT");t.frame:SetPoint("BOTTOMRIGHT",root,"BOTTOMRIGHT",0,-extent)
  t.frame:SetFrameLevel(root:GetFrameLevel());t.bodyFrame:SetFrameLevel(t.frame:GetFrameLevel())
  t.bodyFrame:ClearAllPoints()
  if top==0 then
    -- A notification stack can grow and shrink without repainting each tick.
    t.bodyFrame:SetAllPoints(t.frame)
  else
    t.bodyFrame:SetPoint("TOPLEFT",root,"TOPLEFT",0,-top);t.bodyFrame:SetPoint("TOPRIGHT",root,"TOPRIGHT",0,-top)
    t.bodyFrame:SetHeight(math.max(1,root:GetHeight()-top+extent))
  end
  t.bodyFrame:SetShown(visible)
  -- The animated body frame gates all its paints, including on the first restore tick.
  -- The transcript paint starts below a room toolbar. An opaque, unfaded
  -- view (Practice or Search) needs solid backing there as well.
  local backing=alpha==1 and options.fade==false and 1 or alpha*.85
  t.body:SetColorTexture(color.r,color.g,color.b,backing)
  -- Continue the same backing behind the translucent title art. Its tapered
  -- lower edge blends into the window instead of exposing a strip of world.
  t.headerBacking:SetColorTexture(color.r,color.g,color.b,backing)
  -- The fade always overlays the backing, never a second independent column paint.
  local paint=Core.Components.PaintGradientTexture or function(texture,c,a)texture:SetColorTexture(c.r,c.g,c.b,a)end
  -- Keep people columns neutral and uniform; transcript edge fades must not
  -- change the apparent list color as room/sidebar widths change.
  t.fade:ClearAllPoints();t.fade:SetPoint("TOPLEFT",t.bodyFrame,"TOPLEFT",sidebar,-math.max(0,listTop-top));t.fade:SetPoint("BOTTOMRIGHT",t.bodyFrame,"BOTTOMRIGHT")
  paint(t.fade,color,alpha,options.fade~=false)
  t.sidebar:ClearAllPoints();t.sidebar:SetPoint("TOPLEFT",root,"TOPLEFT",1,-listTop);t.sidebar:SetPoint("BOTTOMLEFT",root,"BOTTOMLEFT",1,1);t.sidebar:SetWidth(math.max(1,sidebar-1))
  t.sidebar:SetColorTexture(.025,.03,.04,alpha+(1-alpha)*math.min(.4,alpha*.7));t.sidebar:SetShown(sidebar>0)
  t.dividerInset=self:AnchorPeopleDivider(t.divider,root,sidebar,listTop)
  UpdateDividerBounds(t,root:GetHeight())
  t.divider:SetWidth(1)
  t.divider:SetColorTexture(.64,.69,.76,alpha>0 and .18 or 0);t.divider:SetShown(sidebar>0)
  t.headerBacking:SetShown(top>0);t.header:SetShown(top>0)
  if top>0 then PaintWindowHeader(t,top,bronze,band,headerRed,headerGreen,headerBlue,headerAlpha)
  else t.headerRule:Hide();t.headerShadow:Hide() end
  ShapeWindowBacking(t,mask)
  PaintWindowBorder(t,bronze,borderAlpha)
  return t
end
function Manager:RetirePaint(region)
  if not region then return end
  for _,part in pairs(region.sunderGradientParts or {})do part:Hide()end
  for _,key in ipairs({"leftBg","centerBg","rightBg","bodyBase"})do if region[key]then region[key]:Hide()end end
  if region.SetColorTexture then
    if Core.Components.PaintGradientTexture then Core.Components.PaintGradientTexture(region,{r=0,g=0,b=0},0,false)else region:SetColorTexture(0,0,0,0)end
  end
end
local function mountedRoom()
  local room=Manager.activeRoomTab
  return room and room.inMain and room or nil
end

function Manager:ApplyNativeSurface(root,header)
  header:SetFrameStrata(root:GetFrameStrata());header:SetFrameLevel(root:GetFrameLevel()+3)
  if header.scrollFrame then header.scrollFrame:SetFrameStrata(header:GetFrameStrata());header.scrollFrame:SetFrameLevel(header:GetFrameLevel()+1)end
  if header.windowControls then self:RaiseNativeActions(header) end
  if header.tab then header.tab:SetFrameStrata(header:GetFrameStrata());header.tab:SetFrameLevel(header:GetFrameLevel()+2)end
  self:RetirePaint(header)
  self:RetirePaint(header.messageSeparator)
  if header.messageSeparator then header.messageSeparator:SetAlpha(0)end
  if header.windowControls then
    for _,button in ipairs(header.windowControls.buttons) do
      header.windowControls.style(button)
    end
    if header.windowControls.fitMainActions then header.windowControls.fitMainActions() end
    header.windowControls.lock:Refresh()
  end
  local room=mountedRoom()
  if room and root~=Core:GetModule("UIManager").container then room=nil end
  return self:ApplySurface(root,{bottomExtent=not root.mainBodyClipped and root.windowContentExtent,
    bodyVisible=not root.mainBodyHidden,sidebarWidth=room and room.inMainSidebar,listTop=room and room.inMainListTop})
end
function Manager:RegisterNativeSurface(root,header)
  root.containsChatEditor=true
  if root.windowSurfaceRegistered then return end
  root.windowSurfaceRegistered=true;root.windowHeader=header
  local update=function()self:ApplyNativeSurface(root,header)end
  update()
  root:HookScript("OnSizeChanged",function()
    if root.mainBodyClipped then
      local surface=root.windowSurface
      local height=root:GetHeight()
      surface.bodyFrame:SetHeight(math.max(1,height-surface.bodyTop))
      UpdateDividerBounds(surface,height)
    else
      update()
    end
  end)
  local relevant={chatBackgroundColor=true,headerBackgroundColor=true,backgroundFade=true,windowFrameStyle=true,
    backgroundFadeLeftPercent=true,backgroundFadeRightPercent=true,frameWidth=true,frameHeight=true,
    chatHeaderStyle=true,font=true,tabFontSize=true,messageFontSize=true,chatTitleIconSize=true,chatTitleIconOpacity=true,
    chatTitleIcons=true,tabHighlightTextColor=true,tabMessageSeparatorColor=true}
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)if relevant[key]then update()end end)
end
function Manager:UpdateContentExtent(root,height,top)
  if not root or not root.windowSurfaceRegistered or root.mainBodyClipped then return end
  local extent=math.max(0,height+top-root:GetHeight())
  if root.windowContentExtent==extent then return end
  root.windowContentExtent=extent
  self:ApplyNativeSurface(root,root.windowHeader)
end
function Manager:RaiseWindowResizer(root,content)
  local handle=root and root.windowResizeGrip
  if not handle then return end
  local level=root:GetFrameLevel()+30
  for _,region in ipairs(content or {})do
    level=math.max(level,region:GetFrameLevel()+2)
  end
  handle:SetFrameStrata(root:GetFrameStrata())
  handle:SetFrameLevel(level)
end
-- A mounted room hides its own handle and uses General's instead.
local function windowGrip(root,visibleOnly,changing)
  while root and root~=UIParent do
    local grip=root.windowResizeGrip
    if grip and (not visibleOnly or grip==changing or grip:IsVisible()) then return grip end
    root=root:GetParent()
  end
end

-- Locking General can hide the grip without resizing the focused field.
local function refreshGripEditor(grip)
  local box=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if box and not (box.IsForbidden and box:IsForbidden()) and box.sunderMixinInitialized
    and box:IsVisible() and windowGrip(box,true,grip)==grip then box:RefreshInputPrompt() end
end
function Manager:CreateWindowResizer(root,options)
  local handle=Core.Components.CreateResizeHandle(root,options)
  root.windowResizeGrip=handle
  handle:SetAlpha(.4);self:RaiseWindowResizer(root)
  for _,method in ipairs({"GetNormalTexture","GetHighlightTexture","GetPushedTexture"})do
    local texture=handle[method] and handle[method](handle)
    if texture then texture:ClearAllPoints();texture:SetSize(16,16);texture:SetPoint("BOTTOMRIGHT")end
  end
  handle:ClearAllPoints();handle:SetPoint("BOTTOMRIGHT",root.windowSurface and root.windowSurface.frame or root,"BOTTOMRIGHT",-2,2)
  handle:SetScript("OnEnter",function()handle:SetAlpha(.85)end)
  handle:SetScript("OnLeave",function()handle:SetAlpha(.4)end)
  handle:HookScript("OnShow",refreshGripEditor)
  handle:HookScript("OnHide",refreshGripEditor)
  return handle
end
function Manager:Settings(id)
  Core.db.char.windowControls=Core.db.char.windowControls or {}
  local all=Core.db.char.windowControls;all[id]=all[id] or {}
  return all[id]
end

function Manager:GetChatOpacitySettings()
  local profile = Core.db.profile
  profile.chatOpacity = profile.chatOpacity or {windows = {}}
  return profile.chatOpacity
end

function Manager:NativeChatOpacityID(frame)
  if not frame or frame == _G.ChatFrame2 then return end
  local whispers = Core:GetModule("Whispers", true)
  if whispers and whispers.IsWhisper and whispers:IsWhisper(frame) then
    local history = Core:GetModule("WhisperTabs", true)
    local identity = history and history.ArchiveKey and history:ArchiveKey(frame)
    return identity and "whisper:" .. identity or "detached-whispers"
  end
  local name = frame:GetName()
  if not frame.isTemporary and name and name:match("^ChatFrame%d+$") then return "native:" .. name end
end

function Manager:GetChatIdleDim(id, settings)
  settings = settings or self:GetChatOpacitySettings()
  local windows = settings.windows
  local isContact = id:sub(1, 8) == "whisper:"
  if isContact or id:sub(1, 10) == "workspace:" then
    local perCharacter = Core.db.char.whisperOpacity
    local override = perCharacter and perCharacter[id]
    if override ~= nil then return override end
    if not isContact then return true end
    id = "detached-whispers"
  end
  return not windows or windows[id] ~= false
end

function Manager:SetChatIdleDim(id, enabled)
  local isContact = id:sub(1, 8) == "whisper:"
  if isContact or id:sub(1, 10) == "workspace:" then
    local char = Core.db.char
    char.whisperOpacity = char.whisperOpacity or {}
    local inherited = not isContact or self:GetChatIdleDim("detached-whispers")
    if enabled == inherited then enabled = nil end
    char.whisperOpacity[id] = enabled
  else
    local settings = self:GetChatOpacitySettings()
    settings.windows = settings.windows or {}
    if enabled then settings.windows[id] = nil else settings.windows[id] = false end
  end
  self:RefreshChatOpacity()
end

local function findOpacityState(region)
  while region and region ~= UIParent do
    if region.IsForbidden and region:IsForbidden() then return end
    if region.chatOpacityState then return region.chatOpacityState end
    region = region.GetParent and region:GetParent()
  end
end

local function opacityExempt(state)
  -- Combat Log can remain Blizzard's selected frame behind a mounted room.
  if state.id=="main" and mountedRoom() then return false end
  return state.exempt and state.exempt()
end

function Manager:IsChatIdleDimEnabled(region)
  local state = findOpacityState(region)
  return state and not opacityExempt(state) and self:GetChatIdleDim(state.id)
end

local function activeKeyboardWindow()
  return findOpacityState(GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
end

local function currentMouseFocus()
  if GetMouseFoci then
    local foci = GetMouseFoci()
    return foci and foci[1]
  end
  return GetMouseFocus and GetMouseFocus()
end

local function pointerOpacityWindow()
  local focus = currentMouseFocus()
  if not focus or focus == UIParent or focus == WorldFrame then return true end
  return findOpacityState(focus) or false
end

local function clampOpacity(value, default, minimum, maximum)
  return math.min(maximum, math.max(minimum, tonumber(value) or default))
end

local function isPointerOver(region, cursorX, cursorY)
  if not region then return false end
  if cursorX and cursorY and region.GetRect and region.GetEffectiveScale then
    local x, y, width, height = region:GetRect()
    if x and y and width and height then
      local scale = region:GetEffectiveScale()
      local atX, atY = cursorX / scale, cursorY / scale
      return atX >= x and atX <= x + width and atY >= y and atY <= y + height
    end
  end
  return region.IsMouseOver and region:IsMouseOver()
end

-- One finite driver for all visible roots. Reversals begin at the last
-- displayed alpha. The hover sampler can repeat without resetting elapsed.
local fading = {}
local function writeOpacity(state, alpha)
  if state.appliedAlpha ~= alpha then
    state.root:SetAlpha(alpha)
    state.appliedAlpha = alpha
  end
end

local function stopOpacity(state)
  if not fading[state] then return end
  fading[state] = nil
  if state.accent then state.accent:Hide(); state.accent = nil end
  if not next(fading) then
    local events = Manager.chatOpacityEvents
    events:SetScript("OnUpdate", nil)
    if Core.chatTransitions then Core.chatTransitions[events] = nil end
  end
end

local function wakeStroke(surface)
  local rule = surface and surface.headerRule
  if not rule or not rule:IsShown() then return end
  if not surface.wakeRule then
    local line = surface.frame:CreateTexture(nil, "BORDER", nil, 1)
    line:SetPoint("BOTTOM", rule, "BOTTOM")
    SizeHeaderStroke(line)
    line:SetColorTexture(1, .72, .32, 1)
    line:Hide()
    surface.wakeRule = line
  end
  return surface.wakeRule
end

local function advanceOpacity(_, elapsed)
  for state in pairs(fading) do
    state.elapsed = state.elapsed + elapsed
    local t = math.min(1, state.elapsed / state.duration)
    local progress = t * t * (3 - 2 * t)
    local target = state.targetAlpha
    writeOpacity(state, t == 1 and target or state.startAlpha + (target - state.startAlpha) * progress)
    if state.accent then
      local rule = state.root.windowSurface.headerRule
      local phase = state.elapsed / .24
      if phase >= 1 or not rule:IsShown() then
        state.accent:Hide()
        state.accent = nil
      else
        local width = rule:GetWidth() * (1 - (1 - phase)^2)
        state.accent:SetWidth(math.max(1, width))
        state.accent:SetAlpha(.78 * math.min(1, phase * 5) * (1 - phase * phase))
        state.accent:Show()
      end
    end
    if t == 1 and not state.accent then stopOpacity(state) end
  end
end

local function settleOpacity()
  for state in pairs(fading) do
    stopOpacity(state)
    writeOpacity(state, state.targetAlpha)
  end
end

local function presentOpacity(state, alpha, mode, wake, timed)
  local owner = state.id == "main" and (mountedRoom() or (GENERAL_CHAT_DOCK and GENERAL_CHAT_DOCK.selected))
  local instant = not mode or not state.mode or state.owner ~= owner
  local unchanged = state.mode == mode and state.targetAlpha == alpha
  state.owner, state.mode = owner, mode
  if not instant and unchanged then return end
  stopOpacity(state)
  state.targetAlpha = alpha
  if state.appliedAlpha == alpha then return end
  local seconds = mode == "combat" and .14 or mode == "idle" and .18 or .12
  local duration = not instant and not timed and Core.ChatDuration and Core:ChatDuration(seconds, true) or 0
  if duration <= 0 then return writeOpacity(state, alpha) end
  if wake and alpha > state.appliedAlpha and Core:GetChatMotion() == "normal" then
    state.accent = wakeStroke(state.root.windowSurface)
  end
  state.startAlpha, state.duration, state.elapsed = state.appliedAlpha, duration, 0
  if not next(fading) then
    local events = Manager.chatOpacityEvents
    events:SetScript("OnUpdate", advanceOpacity)
    if Core.chatTransitions then Core.chatTransitions[events] = settleOpacity end
  end
  fading[state] = true
end

function Manager:ApplyChatWindowOpacity(state, settings, keyboardWindow, pointerWindow, cursorX, cursorY)
  local root = state.root
  local keyboardActive = state == keyboardWindow
  if keyboardActive then state.attention = nil end
  local alpha, mode, wake, timed = state.baseAlpha
  if not opacityExempt(state) then
    local active = clampOpacity(settings.activeOpacity, 1, .01, 1)
    local hovered
    if settings.wakeOnHover ~= false then
      if pointerWindow == nil then pointerWindow = pointerOpacityWindow() end
      if pointerWindow == true then
        if cursorX == nil and GetCursorPosition then cursorX, cursorY = GetCursorPosition() end
        local surface = root.windowSurface and root.windowSurface.frame
        hovered = isPointerOver(root, cursorX, cursorY) or isPointerOver(surface, cursorX, cursorY)
      else
        hovered = pointerWindow == state
      end
    end
    local idle = self:GetChatIdleDim(state.id, settings)
    local multiplier = active
    mode = "active"
    if keyboardActive or hovered or root.windowMoveStop or root.sunderResizeState
      or Core.sunderMoverUnlocked or Core.sunderEllesmereEditing then
      alpha = 1
      wake = keyboardActive or hovered
    elseif self.chatOpacityInCombat and settings.combatEnabled ~= false then
      mode = "combat"
      multiplier = clampOpacity(settings.combatOpacity, .05, 0, active)
    elseif idle and (not state.attention or settings.wakeOnMessage == false) then
      mode = "idle"
      multiplier = clampOpacity(settings.idleOpacity, .85, 0, active)
    elseif state.attention and state.mode == "idle" then
      wake = true
    end
    -- Timed Whispers already supplies its own fade samples. Interpolating
    -- them a second time would lag the native hide deadline.
    timed = not idle and mode == "active" and alpha < 1
    alpha = (idle and 1 or alpha) * multiplier
  end
  presentOpacity(state, alpha, self.visibleChatOpacityWindows[state] and mode, wake, timed)
end

function Manager:SampleChatOpacity()
  local visible = self.visibleChatOpacityWindows
  if not visible or not next(visible) then return end
  local settings, keyboardWindow = self:GetChatOpacitySettings(), activeKeyboardWindow()
  local pointerWindow, cursorX, cursorY
  if settings.wakeOnHover ~= false then
    pointerWindow = pointerOpacityWindow()
    if pointerWindow == true and GetCursorPosition then cursorX, cursorY = GetCursorPosition() end
  end
  for state in pairs(visible) do self:ApplyChatWindowOpacity(state, settings, keyboardWindow, pointerWindow, cursorX, cursorY) end
end

function Manager:RefreshChatOpacity()
  local settings = self:GetChatOpacitySettings()
  for state in pairs(self.visibleChatOpacityWindows or {}) do
    state.mode = nil
    if settings.wakeOnMessage == false or not self:GetChatIdleDim(state.id, settings) then state.attention = nil end
  end
  self:SampleChatOpacity()
  Core:Dispatch(Constants.ACTIONS.UpdateConfig("chatOpacity"))
end

function Manager:UpdateChatWindowOpacity(region)
  local state = findOpacityState(region)
  if state then self:ApplyChatWindowOpacity(state, self:GetChatOpacitySettings(), activeKeyboardWindow()) end
end

function Manager:AcknowledgeChatOpacity(region)
  local state = findOpacityState(region)
  if not state or not state.attention then return end
  state.attention = nil
  self:ApplyChatWindowOpacity(state, self:GetChatOpacitySettings(), activeKeyboardWindow())
end

function Manager:RegisterChatOpacity(root, id, exempt)
  local state = root.chatOpacityState
  if state and state.id == id then return end
  self.visibleChatOpacityWindows = self.visibleChatOpacityWindows or {}
  local visible = self.visibleChatOpacityWindows
  if state then stopOpacity(state); visible[state] = nil end
  if not id then
    if state then root.chatOpacityState = nil; root:SetAlpha(1) end
    return
  end
  if not self.chatOpacityEvents then
    self.chatOpacityInCombat = not not (InCombatLockdown and InCombatLockdown())
    local events = CreateFrame("Frame")
    self.chatOpacityEvents = events
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    if GetMouseFoci or GetMouseFocus then events:RegisterEvent("GLOBAL_MOUSE_DOWN") end
    events:SetScript("OnEvent", function(_, event)
      if event == "GLOBAL_MOUSE_DOWN" then
        self:AcknowledgeChatOpacity(currentMouseFocus())
      else
        self.chatOpacityInCombat = event == "PLAYER_REGEN_DISABLED"
        self:RefreshOwnedTooltip(self.combatTooltipOwner,self.combatTooltipRefresh)
        self:SampleChatOpacity()
      end
    end)
  end
  state = {root = root, id = id, exempt = exempt, baseAlpha = 1}
  root.chatOpacityState = state
  if not root.chatOpacityVisibilityHook then
    root.chatOpacityVisibilityHook = true
    root:HookScript("OnShow", function(frame)
      local current = frame.chatOpacityState
      if not current then return end
      visible[current] = true
      self:ApplyChatWindowOpacity(current, self:GetChatOpacitySettings(), activeKeyboardWindow())
    end)
    root:HookScript("OnHide", function(frame)
      local current = frame.chatOpacityState
      if not current then return end
      visible[current] = nil
      stopOpacity(current)
      current.mode, current.attention = nil, nil
    end)
  end
  if root:IsVisible() then visible[state] = true end
  self:ApplyChatWindowOpacity(state, self:GetChatOpacitySettings(), activeKeyboardWindow())
end

-- Legacy Whispers uses its own hide/minimize threshold. Keep that alpha
-- separate from the whole-window opacity so it cannot drive unread policy.
function Manager:GetChatWindowBaseAlpha(root)
  local state = root.chatOpacityState
  if state then return self:IsChatIdleDimEnabled(root) and 1 or state.baseAlpha end
  return root:GetAlpha()
end

function Manager:SetChatWindowBaseAlpha(root, alpha)
  local room=mountedRoom()
  if room and room.hub==root then alpha=1 end
  local state = root.chatOpacityState
  if not state then root:SetAlpha(alpha); return end
  if state.baseAlpha == alpha then return end
  state.baseAlpha = alpha
  self:ApplyChatWindowOpacity(state, self:GetChatOpacitySettings(), activeKeyboardWindow())
end

function Manager:GetChatOpacityRoot(frame)
  if not frame or frame == _G.ChatFrame2 then return end
  local ui = Core:GetModule("UIManager", true)
  if not ui then return end
  local host
  local room = self:GetChatRoom(frame)
  if room then
    host = room.room
  else
    local whispers = Core:GetModule("Whispers", true)
    local record = whispers and whispers.records and whispers.records[frame]
    if record and not record.placement then return nil, record end
    if record and record.placement == "hub" then host = whispers:HubFor(frame) end
  end
  if host then return host.tabMinimized and ui.container or host.hub end
  if frame.isDocked then return ui.container end
  local window = ui:GetChatWindow(frame)
  return window and window.detachedLayout and window.detachedLayout.container
end

function Manager:WakeChatOpacity(root)
  local state = root and root.chatOpacityState
  if not state or not self.visibleChatOpacityWindows[state] then return end
  local settings = self:GetChatOpacitySettings()
  if settings.wakeOnMessage == false or not self:GetChatIdleDim(state.id, settings) then return end
  state.attention = true
  self:ApplyChatWindowOpacity(state, settings, activeKeyboardWindow())
end

function Manager:OnLiveChatMessage(frame, typeID, lineID)
  if self.chatOpacityInCombat or (InCombatLockdown and InCombatLockdown())
    or self:GetChatOpacitySettings().wakeOnMessage == false then return end
  local text = Core:GetModule("TextProcessing", true)
  if text and text.ownLineIDs and (not canaccessvalue or canaccessvalue(lineID))
    and lineID and text.ownLineIDs[lineID] then return end
  if ChatTypeInfo and (not canaccessvalue or canaccessvalue(typeID)) then
    local whisper, battleNet = ChatTypeInfo.WHISPER_INFORM, ChatTypeInfo.BN_WHISPER_INFORM
    if (whisper and typeID == whisper.id) or (battleNet and typeID == battleNet.id) then return end
  end
  local root, unplacedWhisper = self:GetChatOpacityRoot(frame)
  if unplacedWhisper then unplacedWhisper.opacityAttention = true end
  self:WakeChatOpacity(root)
end

function Manager:CanMove(settings)return not settings.movementLocked end
-- Notify after the individual adapter has saved its final anchor. Dragging
-- never changes matches and should not rebuild unrelated settings.
function Manager:WindowPositionChanged()
  local config=Core:GetModule("Config",true)
  if config and config.inspector and config.inspector.mode=="position" then config:WindowGeometryChanged() end
end
function Manager:WindowControlsChanged()
  local config=Core:GetModule("Config",true)
  if config and config.WindowGeometryChanged then config:WindowGeometryChanged(true) end
end
function Manager:IsOpenDetachedWindow(window)
  local frame=window and window.chatFrame
  if not window or not window.active or not frame or frame==_G.ChatFrame1 or frame.isDocked or not window.detachedLayout then return false end
  if self:GetChatRoom(frame)then return false end
  local W=Core:GetModule("Whispers")
  local record=W.records and W.records[frame]
  if record then return record.placement=="detached" and frame.inUse~=false end
  if window.temporary or frame.isTemporary then return frame.inUse==true end
  if frame==_G.ChatFrame2 and Core.db.profile.combatLogHidden then return false end
  local id=tonumber((frame:GetName() or ""):match("^ChatFrame(%d+)$"))
  if id and FCF_GetChatWindowInfo then
    local ok,_,_,_,_,_,_,shown=pcall(FCF_GetChatWindowInfo,id)
    if ok then return shown==true or shown==1 end
  end
  -- Without native slot metadata, require a visible real tab instead of guessing.
  local tab=_G[(frame:GetName() or "").."Tab"]
  return not not (tab and tab:IsShown() and window.detachedLayout.container and window.detachedLayout.container:IsShown())
end
function Manager:BindDrag(region,start,stop)
  region:EnableMouse(true);region:RegisterForDrag("LeftButton")
  region:SetScript("OnDragStart",start);region:SetScript("OnDragStop",stop)
end
-- Drivers live under UIParent, never under an edit overlay or fading header.
function Manager:MoveDriver(owner)
  if not owner.windowMoveDriver then owner.windowMoveDriver=CreateFrame("Frame",nil,UIParent)end
  owner.windowMoveDriver:Show();return owner.windowMoveDriver
end
function Manager:StartNativeMove(owner,frame,update,stop)
  if owner.inMain or owner.windowMoveTarget then return end
  owner.windowMoveTarget=frame;frame.windowMoveStop=stop
  if not frame.windowMoveHideHook then
    frame.windowMoveHideHook=true
    frame:HookScript("OnHide",function()if frame.windowMoveStop then frame.windowMoveStop()end end)
  end
  frame:SetMovable(true);frame:SetClampedToScreen(true);frame:StartMoving()
  self:UpdateChatWindowOpacity(frame)
  local driver=self:MoveDriver(owner)
  driver:SetScript("OnUpdate",function()
    if update then update()end
    if not IsMouseButtonDown("LeftButton")then stop(true)end
  end)
end
function Manager:StopNativeMove(owner,frame,deferStop)
  frame.windowMoveStop=nil;owner.windowMoveTarget=nil
  if owner.windowMoveDriver then owner.windowMoveDriver:SetScript("OnUpdate",nil);owner.windowMoveDriver:Hide()end
  if deferStop then return end
  frame:StopMovingOrSizing()
  self:UpdateChatWindowOpacity(frame)
end

-- Only intentional title drops qualify. Crossing the message area while
-- positioning a floating room must never tuck it away.
function Manager:ClearRoomDrop(host)
  local hint=self.roomDropHint
  if hint and hint.owner==host then
    hint.owner,hint.target=nil,nil
    hint:Hide()
  end
end
function Manager:CanDropRoom(host)
  local ui=Core:GetModule("UIManager")
  return not host.inMain and not host.previewActive and not host.isolatedRoom and not host.transientSettings
    and not InCombatLockdown() and ui.container and ui.container:IsVisible()
    and host.hubActionButtons and host.hubActionButtons.Minimize and self:CanMove(host:HubSettings())
end
function Manager:UpdateRoomDrop(host)
  local target
  if self:CanDropRoom(host) then
    local ui=Core:GetModule("UIManager")
    if ui.dock and ui.dock:IsVisible() and ui.dock:IsMouseOver() then target=ui.dock end
  end
  if not target then self:ClearRoomDrop(host);return false end
  local hint=self.roomDropHint
  if not hint then
    hint=CreateFrame("Frame",nil,UIParent);self.roomDropHint=hint
    hint:SetFrameStrata("DIALOG")
    local fill=hint:CreateTexture(nil,"BACKGROUND")
    fill:SetAllPoints();fill:SetColorTexture(.12,.075,.03,.95)
    hint.rule=hint:CreateTexture(nil,"OVERLAY")
    hint.rule:SetPoint("BOTTOMLEFT");hint.rule:SetPoint("BOTTOMRIGHT");hint.rule:SetHeight(1)
    hint.label=hint:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
    hint.label:SetPoint("LEFT",6,0);hint.label:SetPoint("RIGHT",-6,0)
    hint.label:SetJustifyH("CENTER");hint.label:SetWordWrap(false)
    hint.label:SetText(L("Minimize to General"));hint.label:SetTextColor(1,.88,.63)
  end
  if hint.owner~=host or hint.target~=target then
    hint.owner,hint.target=host,target
    hint:ClearAllPoints()
    hint:SetPoint("TOP",target,"BOTTOM",0,-2)
    hint:SetSize(math.min(target:GetWidth(),math.max(155,self:WindowTitleSize()*12)),self:HeaderRowHeight())
    hint.rule:SetColorTexture(host:InterfaceAccent())
    self:ApplyWindowTitle(hint.label);hint:Show()
  end
  return true
end

-- Use the label's current text. Restricted measurements fall back to a bounded estimate.
function Manager:TextWidth(label,text,size)
  local measure=label.GetUnboundedStringWidth or label.GetStringWidth
  local width=measure and measure(label)
  if type(width)=="number" and (not _G.canaccessvalue or canaccessvalue(width)) and width>0 then
    return math.ceil(width)
  end
  return math.ceil(size*.72*#text)
end
-- Single-line previews only. Feed visible, accessible text, never a link
-- payload. Measuring the actual label respects per-role fonts and UI scale.
function Manager:FitPlainLabel(label,text,width,keepEnd)
  local measure=label.GetUnboundedStringWidth or label.GetStringWidth
  local function fits(value)
    label:SetText((value:gsub("|","||")))
    local measured=measure and measure(label)
    if (_G.canaccessvalue and not canaccessvalue(measured)) or type(measured)~="number" then return true end
    return measured<=width
  end
  if fits(text) then return end
  if not fits("…") then label:SetText("");return end
  if keepEnd then
    -- Keep both ends at UTF-8 boundaries. When half the budget covers
    -- the given name, favor two surname letters before the ellipsis.
    -- Preserve the original split for realm-qualified names.
    local starts,space={}
    local split=not text:find("-",1,true) and text:find(" ",1,true)
    for i in text:gmatch("()[^\128-\191]") do
      starts[#starts+1]=i
      if i==split then space=#starts end
    end
    local lo,hi,best=1,#starts-1,"…"
    starts[#starts+1]=#text+1
    while lo<=hi do
      local count=math.floor((lo+hi)/2)
      local tail=math.floor(count/2)
      if space and tail>=space-1 and count>=space+3 then tail=math.min(tail,count-space-2) end
      local left=text:sub(1,starts[count-tail+1]-1):gsub("%s+$","")
      local right=text:sub(starts[#starts-tail]):gsub("^%s+","")
      local candidate=left.."…"..right
      if fits(candidate) then best,lo=candidate,count+1 else hi=count-1 end
    end
    fits(best)
    return
  end
  local lo,hi,best=1,#text-1,""
  while lo<=hi do
    local middle=math.floor((lo+hi)/2)
    local n=middle
    while n>0 and text:byte(n+1)>=128 and text:byte(n+1)<192 do n=n-1 end
    local prefix=text:sub(1,n)
    if fits(prefix.."…") then best,lo=prefix,middle+1 else hi=n-1 end
  end
  -- Prefer the last full word. In particular, don't display part of a price.
  if text:sub(#best+1,#best+1):match("%S") then
    local words,tail=best:match("^(.*)%s(%S+)$")
    if words and (#words>=#best*.7 or tail:find("%d")) then best=words end
  end
  fits(best:gsub("%s+$","").."…")
end
-- The texture surrounds the count, never the button. Keep the glyphs fully
-- lit, including while the warm light rises and falls behind them.
local UNREAD_ATLAS="BonusChest-CircleGlow"
local UNREAD_REST=.15
local TAB_REST=.55
-- A tab already lights its title. Give the digits a smaller pool of light
-- so the two highlights do not merge in the three-unit title gap.
local function styleCountLight(label,tab)
  local glow=label.unreadGlow
  if not glow then return end
  local side=tab and 4 or 7
  glow:ClearAllPoints()
  glow:SetPoint("LEFT",label,"LEFT",-side,0)
  glow:SetPoint("RIGHT",label,"RIGHT",side,0)
  glow:SetHeight(tab and 20 or 24)
  if tab then glow:SetVertexColor(.60,.29,.025) else glow:SetVertexColor(.57,.345,.02) end
  glow:SetAlpha(tab and TAB_REST or UNREAD_REST)
end
local function forgetPulse(pulse)
  if Core.chatTransitions then Core.chatTransitions[pulse]=nil end
end
local function stopPulse(pulse)
  if not pulse then return end
  forgetPulse(pulse)
  if pulse:IsPlaying() then pulse:Stop() end
  if pulse.titlePulse then
    if pulse.titlePulse:IsPlaying() then pulse.titlePulse:Stop() end
    if pulse.lightPulse:IsPlaying() then pulse.lightPulse:Stop() end
  end
  local badge=pulse.tabBadge
  if badge then
    badge.unreadGlow:SetAlpha(UNREAD_REST)
    if badge.unreadTitleGlow then badge.unreadTitleGlow:SetAlpha(.08) end
    if badge.unreadTitle then badge.unreadTitle:SetAlpha(1) end
  end
end
local function styleUnreadGlow(label,shown)
  local glow=label.unreadGlow
  if not shown then
    stopPulse(label.unreadPulse)
    if glow then glow:Hide() end
    return
  end
  if not glow then
    if not (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(UNREAD_ATLAS)) then return end
    glow=label:GetParent():CreateTexture(nil,"BORDER")
    label.unreadGlow=glow
    glow:SetAtlas(UNREAD_ATLAS,false)
    styleCountLight(label,false)
  end
  glow:Show()
end

function Manager:UpdateUnreadBadge(label,count,size,compact,identity)
  local text=self:StyleUnreadText(label,count,nil,identity)
  local shown=label.headerUnreadCount>0
  local width=math.max(18,(size or 12)*2.2)
  if compact and shown then
    width=math.max(size or 12,self:TextWidth(label,text,size or 12))
  end
  label:SetWidth(width);label:SetHeight((size or 12)+4);label:SetJustifyH("CENTER");label:SetWordWrap(false)
  label:SetShown(shown)
  return width
end

-- Header art is a single silhouette. A continuous frame and a lit glyph
-- carry the theme, including on the bronze rim. Keep row states separate.
local function paintHeaderAction(manager,button,selected,disabled,accent)
  local bronze=manager:FrameStyle()=="bronze"
  local r,g,b=.94,.90,.82
  if bronze then r,g,b=1,.87,.64 end
  local alpha=.83
  if disabled then
    alpha=.36
  elseif selected then
    r,g,b=accent.r,accent.g,accent.b
    if button.hovered then r,g,b=.75*r+.25,.75*g+.25,.75*b+.25 end
    alpha=1
  elseif button.hovered then
    r,g,b=1,.78,.35
    alpha=1
  end
  button.plate:SetColorTexture(0,0,0,0)
  local highlight=button:GetHighlightTexture()
  if highlight then highlight:SetVertexColor(1,1,1,0)end
  button.icon:SetVertexColor(r,g,b)
  button.icon:SetAlpha(alpha)
  button.headerShadow:SetAlpha(disabled and .2 or .88)
  if button.countLabel then button.countLabel:SetTextColor(r,g,b,alpha)end
end

function Manager:StyleHeaderAction(button)
  if not button.sunderHeaderAction then
    if button.SetMotionScriptsWhileDisabled then button:SetMotionScriptsWhileDisabled(true)end
    button.icon:SetSize(self.HEADER_ICON_SIZE,self.HEADER_ICON_SIZE)
    -- Follow the glyph through press and count offsets without darkening the hit area.
    local shade=button:CreateTexture(nil,"BORDER")
    shade:SetPoint("TOPLEFT",button.icon,"TOPLEFT",-1,1)
    shade:SetPoint("BOTTOMRIGHT",button.icon,"BOTTOMRIGHT",1,-1)
    shade:SetVertexColor(.012,.009,.006)
    button.headerShadow=shade
    button.sunderHeaderAction=true
  end
  self:RefreshAction(button)
end

function Manager:RefreshAction(button)
  local selected=button.actionSelected==true
  local key=selected and button.selectedIconKey or button.actionKey
  if type(key)=="string" then
    local file=ICONS..key..".tga"
    button.icon:SetTexture(file)
    if button.headerShadow then button.headerShadow:SetTexture(file)end
  end
  local accent=Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor") or {r=.84,g=.66,b=.38}
  local disabled=button.actionDisabled==true
  local hovered=button.hovered==true
  local active=not disabled and (selected or hovered)
  if button.sunderHeaderAction then
    paintHeaderAction(self,button,selected,disabled,accent)
    return
  end
  local iconOnly=button.actionKey=="favorite" or button.actionKey=="pin"
  local r,g,b=.65,.7,.78
  if active then
    r,g,b=accent.r,accent.g,accent.b
    if iconOnly and selected and hovered then r,g,b=.72*r+.28,.72*g+.28,.72*b+.28 end
  end
  button.icon:SetVertexColor(r,g,b)
  button.icon:SetAlpha(disabled and .25 or active and 1 or button.iconOpacity or 1)
  button.plate:SetColorTexture(r,g,b,not iconOnly and active and (selected and .13 or .07) or 0)
  local highlight=iconOnly and button.GetHighlightTexture and button:GetHighlightTexture()
  if highlight then highlight:SetVertexColor(1,1,1,0) end
end
function Manager:SetActionSelected(button,selected,key)
  if not button then return end
  button.actionSelected=not not selected
  button.selectedIconKey=(key or button.actionKey).."-filled"
  self:RefreshAction(button)
end
function Manager:CreateAction(parent,key,tooltip,action,style)
  local b=CreateFrame("Button",nil,parent);b:SetSize(26,26);b.actionKey=key
  b.plate=b:CreateTexture(nil,"BACKGROUND");b.plate:SetAllPoints();b.plate:SetColorTexture(1,1,1,.035)
  local icon=b:CreateTexture(nil,"ARTWORK");b.icon=icon
  icon:SetSize(19,19);icon:SetPoint("CENTER");icon:SetTexture(ICONS..key..".tga");icon:SetVertexColor(.74,.8,.88)
  b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8");b:GetHighlightTexture():SetVertexColor(.84,.66,.38,.08)
  function b:ShowActionTooltip()
    if b.tooltipBeside then GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    else Manager:SetVerticalTooltipOwner(b,48) end
    GameTooltip:AddLine(type(tooltip)=="function" and tooltip() or L(tooltip),1,1,1);Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end
  b:SetScript("OnEnter",function()b.hovered=true;self:RefreshAction(b);b:ShowActionTooltip()end)
  b:SetScript("OnLeave",function()b.hovered=nil;self:RefreshAction(b);self:HideOwnedTooltip(b)end)
  local function release()
    icon:ClearAllPoints();icon:SetPoint("CENTER",b.iconOffsetX or 0,0)
  end
  b:SetScript("OnMouseDown",function(_,mouse)
    if b.actionDisabled or mouse and mouse~="LeftButton" then return end
    if b.windowSource then b.pressedSource=b.windowSource() end
    icon:ClearAllPoints();icon:SetPoint("CENTER",b.iconOffsetX or 0,-1)
  end)
  b:SetScript("OnMouseUp",release)
  b:SetScript("OnDisable",function()b.actionDisabled=true;release();self:RefreshAction(b)end)
  b:SetScript("OnEnable",function()b.actionDisabled=nil;self:RefreshAction(b)end)
  b:SetScript("OnHide",function()
    self:HideOwnedTooltip(b)
    b.hovered=nil;release();self:RefreshAction(b)
  end)
  b:SetScript("OnClick",function(...)
    local pressed=b.pressedSource
    b.pressedSource=nil
    if pressed and pressed~=b.windowSource() then return end
    return action(...)
  end)
  if style then style(b)end
  self:RefreshAction(b)
  return b
end
function Manager:CreateLock(parent,settings,stop,style)
  local b
  local function toggle()
    local cfg=settings()
    if not self.SetWindowLocked or not self:SetWindowLocked(cfg, not cfg.movementLocked) then
      cfg.movementLocked=not cfg.movementLocked
    end
    stop();b:Refresh()
    self:RefreshOwnedTooltip(b,b.ShowActionTooltip)
  end
  b=self:CreateAction(parent,"unlock",function()
    return settings().movementLocked and L("Unlock position and size") or L("Lock position and size")
  end,toggle,style)
  b.windowCommand=toggle
  self:StyleHeaderAction(b)
  function b:Refresh()self.actionKey=settings().movementLocked and "lock" or "unlock";Manager:SetActionSelected(self,settings().movementLocked,"lock")end
  b:Refresh();return b
end
function Manager:RaiseNativeActions(header)
  local controls = header.windowControls
  local child = header.scrollFrame and header.scrollFrame.child
  local level = math.max(header:GetFrameLevel(), child and child:GetFrameLevel() or 0,
    header.scrollFrame and header.scrollFrame:GetFrameLevel() or 0)
  controls:SetFrameStrata(header:GetFrameStrata())
  controls:SetFrameLevel(level + 5)
  if self.roomShortcut and self.roomShortcut:GetParent()==header then
    self.roomShortcut:SetFrameStrata(header:GetFrameStrata())
    self.roomShortcut:SetFrameLevel(level + 6)
  end
  for _, button in ipairs(controls.buttons or {}) do
    button:SetFrameStrata(header:GetFrameStrata())
    button:SetFrameLevel(level + 6)
  end
end

function Manager:NativeCombatBlocked(frame)
  return frame and InCombatLockdown() and frame:IsProtected()
end

function Manager:CreateNativeHeader(header,options)
  if header.windowControls then
    local controls=header.windowControls
    if controls.fitMainActions then controls.fitMainActions(true) end
    return controls
  end
  local controls=CreateFrame("Frame",nil,header);header.windowControls=controls
  header.windowTitleInset=self:HeaderTitleInset()
  if header.scrollFrame then
    -- Blank tab-strip space belongs to the header. Buttons keep their own input.
    header.scrollFrame:EnableMouse(false)
    if header.scrollFrame.child then header.scrollFrame.child:EnableMouse(false)end
  end
  controls:SetPoint("RIGHT",header,"RIGHT",-4,0);controls:SetSize(50,self:HeaderButtonSize())
  controls:SetFrameLevel(header:GetFrameLevel()+5)
  local settings=options.settings
  local style=function(b)
    local w=Core:GetModule("Whispers",true)
    if w and w.StyleWindowIcon then w:StyleWindowIcon(b)else self:StyleHeaderAction(b)end
  end
  controls.style=style
  local host=options.host or options.collapseHost or {}
  if not host.HubSettings then function host:HubSettings()return settings()end end
  host.nativeHeader=header
  host.nativeSource=options.source
  host.isMainHeader=not not options.host
  host.hubActionButtons={}
  controls.lock=self:CreateLock(controls,settings,function()
    (options.onLockChanged or options.stop)()
    controls.fitMainActions(true)
  end,style)
  host.movementLockButton=controls.lock
  if options.collapse then
    self:CreateCollapseActions(controls,host,options.collapse,style)
    local up,down=host.hubActionButtons.CollapseTop,host.hubActionButtons.CollapseBottom
    local function enabled()return not InCombatLockdown()end
    up.windowEnabled,down.windowEnabled=enabled,enabled
    -- UIManager already refreshes all main controls on combat changes.
    if not host.isMainHeader then
      controls:RegisterEvent("PLAYER_REGEN_DISABLED")
      controls:RegisterEvent("PLAYER_REGEN_ENABLED")
      controls:SetScript("OnEvent",function()
        up:SetEnabled(enabled())
        down:SetEnabled(enabled())
      end)
    end
  end
  if options.host then
    host.hubActionButtons.Maximize=self:CreateWindowAction(controls,"Maximize",host,options.maximize,style)
  end
  local function add(id,field,command)
    if not command then return end
    local button=self:CreateWindowAction(controls,id,host,command,style)
    controls[field]=button
    host.hubActionButtons[id]=button
    return button
  end
  add("Settings","settings",options.settingsAction)
  local dockAction=add("Dock","dock",options.dockAction)
  if dockAction and options.collapseHost then
    dockAction.windowAvailable=function() return not host.tabGroup end
    local minus=add("Minimize","minimize",function()self:MinimizeGroup(host)end)
    minus.windowAvailable=function() return host.tabGroup~=nil end
  end
  if options.host then
    local pop=add("PopOut","popOut",function()
      local room=mountedRoom()
      if room and not room.dockTransition then self:PopOutRoomTab(room) end
    end)
    pop.windowAvailable=mountedRoom
    pop.windowEnabled=function()return mountedRoom()~=nil and not InCombatLockdown()end
    pop:RegisterEvent("PLAYER_REGEN_DISABLED")
    pop:RegisterEvent("PLAYER_REGEN_ENABLED")
    pop:SetScript("OnEvent",function()pop:SetEnabled(pop.windowEnabled())end)
  end
  add("Search","search",options.searchAction)
  local close=add("Close","close",options.closeAction)
  if close then
    close.windowEnabled=options.closeEnabled
    close.windowAvailable=options.closeAvailable
    close:RegisterEvent("PLAYER_REGEN_DISABLED")
    close:RegisterEvent("PLAYER_REGEN_ENABLED")
    close:SetScript("OnEvent",function()
      close:SetEnabled(options.closeEnabled())
    end)
  end
  add("Windows","menu",function(owner)self:NativeWindowMenu(owner,host)end)
  controls.buttons={controls.lock}
  for _,button in pairs(host.hubActionButtons) do table.insert(controls.buttons,button) end
  for _,button in ipairs(controls.buttons) do button.windowSource=options.source end
  if controls.popOut then
    -- Do not redirect a held click to a different room after a tab switch.
    controls.popOut.windowSource=mountedRoom
    if controls.search then controls.search.windowSource=options.searchSource end
  end
  self:RaiseNativeActions(header)
  local lastWidth,lastMinimized,lastLocked,lastEdge,lastClose,lastRoom,lastReserve
  function controls.fitMainActions(force)
    local current=settings()
    if not current then return end
    local width,locked,edge=header:GetWidth(),current.movementLocked,host.collapsedEdge
    local available=not options.closeAvailable or options.closeAvailable()
    local room=host.isMainHeader and mountedRoom()
    -- Leave room for the title and capped counts on both the bubbles and
    -- the selected tab. Keep actions stable as messages arrive or are read.
    local reserve=56
    if room then reserve=reserve+self:WindowTitleSize()*(room.roomController and 7 or 9) end
    if host.isMainHeader then reserve=math.max(reserve,header.tabSelectionReserve or 0) end
    if not force and width==lastWidth and host.minimized==lastMinimized and locked==lastLocked
        and edge==lastEdge and available==lastClose and room==lastRoom and reserve==lastReserve then return end
    lastRoom,lastReserve=room,reserve
    lastWidth,lastMinimized,lastLocked,lastEdge,lastClose=width,host.minimized,locked,edge,available
    local span=self:LayoutHeaderActions(host,controls,2,reserve)
    controls:SetWidth(span)
    header.windowActionWidth=span+6
    if host.tabGroup then self:GroupHeaderChanged(host)
    elseif options.fitTitle then options.fitTitle() end
  end
  controls.fitMainActions()
  self:BindDrag(header,options.start,options.stop)
  return controls
end

function Manager:AnchorMainContainer(root,mover)
  local offset=(root.mainTopOffset or 0)+(root.sunderHeightShift or 0)
  root:ClearAllPoints()
  if root.mainBottomAnchored then
    root:SetPoint("BOTTOMLEFT",mover,"TOPLEFT",0,offset-Core.db.profile.frameHeight)
  else
    root:SetPoint("TOPLEFT",mover,"TOPLEFT",0,offset)
  end
end

function Manager:StopHeightAnimation(frame)
  frame.sunderHeightShift = nil
  frame:SetScript("OnUpdate", nil)
  if Core.chatTransitions then Core.chatTransitions[frame] = nil end
end

-- Express the current rectangle relative to the newly chosen edge. Only
-- switching edges during expansion needs a translation as well as a resize.
function Manager:RetargetHeight(frame, previous, edge, from, expanded, instant)
  local shift = frame.sunderHeightShift or 0
  self:StopHeightAnimation(frame)
  if previous and edge and previous ~= edge then
    shift = shift + (edge == "BOTTOM" and expanded - from or from - expanded)
  end
  if shift ~= 0 and not instant then frame.sunderHeightShift = shift end
  return shift
end

local function settleHiddenHeight(frame)
  local settle=Core.chatTransitions and Core.chatTransitions[frame]
  if settle then settle(frame) end
end

function Manager:AnimateHeight(frame, from, target, update, finish)
  local elapsed, shift = 0, frame.sunderHeightShift
  local function advance(_, delta)
    elapsed = elapsed + delta
    local t = math.min(1, elapsed / 0.24)
    local eased = t * t * (3 - 2 * t)
    if shift then frame.sunderHeightShift = shift * (1 - eased) end
    update(math.max(1, from + (target - from) * eased))
    if t == 1 then
      Manager:StopHeightAnimation(frame)
      finish()
    end
  end
  if (from == target and not shift) or Core.ChatDuration and Core:ChatDuration(.24) == 0 then return advance(frame, .24) end
  if not frame.sunderHeightHook then
    frame:HookScript("OnHide", settleHiddenHeight)
    frame.sunderHeightHook = true
  end
  frame:SetScript("OnUpdate", advance)
  if Core.chatTransitions then
    Core.chatTransitions[frame] = function(owner)
      if owner:GetScript("OnUpdate") == advance then advance(owner, .24) end
    end
  end
end

function Manager:CollapseEdge(host)
  return host.collapsedEdge or host:HubSettings().minimizeEdge or "TOP"
end

-- Shared, cancelable room transition; adapters supply layout and persistence only.
function Manager:SetRoomMinimized(host, minimized, instant)
  local self=host
  if not self.hub then return end
  minimized = not not minimized
  if host.inMain or host.dockTransition then return end
  if not minimized and host.tabMinimized then return Manager:SelectRoomTab(host) end
  if self.minimized == minimized and (not self.collapseAnimation or not instant) then return end
  -- An interruption keeps the drawn rectangle and the original restore size.
  if minimized and not self.collapseAnimation then self:SaveHubGeometry() end
  local previous = self.collapsedEdge
  local edge = previous or self:HubSettings().minimizeEdge or "TOP"
  if minimized and self.collapseAnimation then edge = self:HubSettings().minimizeEdge or edge end
  self:StopHubMove()
  self.hubResize:FinishResize()
  if self.peopleDivider then self.peopleDivider:Hide() end
  -- Guard adapter size callbacks before any anchoring or presentation changes.
  self.collapseAnimation = true
  self.hubContent:SetClipsChildren(true)
  if self.previewBody then self.previewBody:SetClipsChildren(true)end
  local surface = self.hub.windowSurface
  if surface then surface.frame:SetClipsChildren(true) end
  self.collapsedEdge = edge
  self.minimized = minimized
  if self.LayoutHeaderStrip then self:LayoutHeaderStrip() end
  -- The header must never enter a transient root clipping rectangle.
  self.hub:SetClipsChildren(false)
  self:PresentCollapsedHeader()
  self:UpdateTransitionBounds()
  self:PresentWindowBody(true,1)
  local scale = UIParent:GetEffectiveScale() / self.hub:GetEffectiveScale()
  local left = self.hub:GetLeft()
  local anchor = "TOPLEFT"
  local y = self.hub:GetTop() - UIParent:GetTop() * scale
  self.hub:ClearAllPoints()
  self.hub:SetPoint(anchor, UIParent, anchor, left - UIParent:GetLeft() * scale, y)
  local settings=self:HubSettings()
  local group=self.tabGroup
  local _,restoreHeight=Manager:ClampWindowSize(group and group.rect.width*scale or settings.hubWidth,
    group and group.rect.height*scale or settings.hubHeight,self)
  local target = minimized and self:HeaderHeight() or restoreHeight
  local from = self.hub:GetHeight()
  local shift = Manager:RetargetHeight(self.hub, previous, edge, from, restoreHeight, instant)
  y = y - shift
  -- Animate only while transitioning; no idle per-frame handler or new frames.
  local function resize(height)
    self.hub:SetHeight(height)
    if edge == "BOTTOM" or shift ~= 0 then
      local offset = edge == "BOTTOM" and height - from or 0
      self.hub:SetPoint(anchor, UIParent, anchor, left - UIParent:GetLeft() * scale, y + offset + (self.hub.sunderHeightShift or 0))
    end
  end
  local function finish()
    if self.finishCollapse ~= finish then return end
    Manager:StopHeightAnimation(self.hub)
    resize(target)
    if surface then surface.frame:SetClipsChildren(false) end
    if edge == "BOTTOM" then
      self.hub:ClearAllPoints()
      self.hub:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",left-UIParent:GetLeft()*scale,y+UIParent:GetTop()*scale-from-UIParent:GetBottom()*scale)
    end
    self.hub:SetClipsChildren(false)
    self.hubContent:SetClipsChildren(false)
    if self.previewBody then self.previewBody:SetClipsChildren(false)end
    self.collapseAnimation, self.finishCollapse = nil, nil
    if not minimized then self.collapsedEdge = nil end
    self:UpdateTransitionBounds()
    self:PresentWindowBody(not minimized, 1)
    self:PresentCollapsedHeader()
    if self.LayoutHeaderStrip then self:LayoutHeaderStrip() end
    Manager:RefreshRoomActions(self)
    if not minimized then
      self:LayoutHub()
      if self.previewActive then self:EnsurePreviewTabVisible(self.previewSelected) else self:EnsureHubTabVisible(self.selected) end
    end
    self:SaveMessageWindowState()
    Manager:WindowControlsChanged()
  end
  self.finishCollapse = finish
  if instant then finish(); return end
  Manager:AnimateHeight(self.hub, from, target, function(height)
    resize(height)
    Manager:UpdateRoomSurfaceGeometry(self)
    self:UpdateTransitionBounds()
    -- Reveal/collapse with geometry, not an early fade that leaves only chrome.
    self:PresentWindowBody(true, 1)
  end, finish)
end


function Manager:BindHeaderTooltip(button,host,show)
  button.showHeaderTooltip=show
  local function paint(active)
    if button==host.hubTitleButton then
      host.titleHovered=active
      self:StyleUnreadTitle(host)
    elseif host.hubMark and (active or host.markHoverOwner==button) then
      host.markHoverOwner=active and button or nil
      self:StyleTitleIcon(host.hubMark,active)
    end
  end
  button:SetScript("OnEnter",function()
    button.headerPointer=true
    if not button.IsEnabled or button:IsEnabled() then paint(true) end
    show(button)
  end)
  button:HookScript("OnDisable",function()paint(false)end)
  button:HookScript("OnEnable",function()if button.headerPointer then paint(true)end end)
  local function clear()button.headerPointer=nil;paint(false);self:HideOwnedTooltip(button)end
  button:SetScript("OnLeave",clear)
  button:HookScript("OnHide",clear)
end

function Manager:UnreadMessageText(count,roomID)
  if roomID=="trade" then return count==1 and L("%d new offer",count) or L("%d new offers",count or 0) end
  return count==1 and L("%d unread message",count) or L("%d unread messages",count or 0)
end

function Manager:CreateUnreadIndicator(parent)
  local button=CreateFrame("Button",nil,parent)
  self:BindTitleButtonFont(button)
  button:SetText("0")
  self:StyleUnreadIndicator(button,0)
  return button
end

function Manager:StyleUnreadText(label,count,owner,identity)
  count=math.max(0,tonumber(count) or 0)
  if count==0 then identity=nil end
  if label.unreadIdentity~=identity then
    if count>0 then stopPulse(label.unreadPulse) end
    label.unreadIdentity=identity
  end
  label.headerUnreadCount=count
  local text=count>99 and "99+" or tostring(count)
  owner=owner or label
  if owner:GetText()~=text then owner:SetText(text)end
  if count>0 then
    label:SetTextColor(1,.82,0,1)
  else
    label:SetTextColor(.68,.64,.57,.72)
  end
  styleUnreadGlow(label,count>0)
  return text
end

function Manager:StyleUnreadIndicator(button,count,detailsChanged)
  local previousText=button:GetText()
  local label=button:GetFontString()
  local previousCount=label.headerUnreadCount
  self:StyleUnreadText(label,count,button)
  label:SetShown(label.headerUnreadCount>0)
  if button.titleHost then self:StyleUnreadTitle(button.titleHost,button) end
  local previousWidth=button.unreadSlotWidth
  local widthChanged
  if previousWidth and previousText~=button:GetText() then
    widthChanged=self:LayoutUnreadIndicator(button)~=previousWidth
  end
  -- A stationary pointer still needs the exact count after the badge
  -- reaches 99+. Other details can change without moving a single digit.
  if detailsChanged or previousCount~=label.headerUnreadCount then
    self:RefreshOwnedTooltip(button,button.showHeaderTooltip)
  end
  return widthChanged
end

local function swell(group,order,from,to,duration)
  local alpha=group:CreateAnimation("Alpha")
  alpha:SetFromAlpha(from);alpha:SetToAlpha(to)
  alpha:SetDuration(duration);alpha:SetOrder(order);alpha:SetSmoothing("IN_OUT")
  return alpha
end

-- A tab joining halfway through the cycle catches up to the other tabs
-- without restarting them. Only the light and title move, never the digits.
local TAB_CYCLE=2.4
local function repeatingLight(region,low,high)
  local group=region:CreateAnimationGroup()
  group:SetLooping("REPEAT")
  swell(group,1,low,high,TAB_CYCLE/2)
  swell(group,2,high,low,TAB_CYCLE/2)
  return group
end

local litTabs={}
local watchingMotion
local function refreshTabPulse(label)
  local title=label.unreadTitle
  local parent=label:GetParent()
  if not litTabs[label] or not label:IsVisible() or (title and not title:IsVisible())
    or (parent.IsEnabled and not parent:IsEnabled()) or label.headerUnreadCount==0
    or (Core.GetChatMotion and Core:GetChatMotion()~="normal") then
    stopPulse(label.tabPulse)
    if litTabs[label] and label.headerUnreadCount>0 and label.unreadGlow then
      label.unreadGlow:SetAlpha(TAB_REST)
    end
    return
  end
  local pulse=label.tabPulse
  if not pulse then
    local glow=label.unreadGlow
    if not (glow and glow.CreateAnimationGroup) then return end
    pulse=repeatingLight(glow,TAB_REST,.90)
    pulse.tabBadge=label
    label.tabPulse=pulse
  end
  -- A native tab can alternate between its full label and a fitted copy.
  -- Keep one track per region and start the visible trio on the same frame.
  if pulse.trackTitle~=title then
    local track=title and pulse.titleTracks and pulse.titleTracks[title]
    if title and not track and title.CreateAnimationGroup then
      pulse.lightPulse=pulse.lightPulse or repeatingLight(label.unreadTitleGlow,.08,.60)
      pulse.titleTracks=pulse.titleTracks or {}
      track=repeatingLight(title,.58,1)
      pulse.titleTracks[title]=track
    end
    pulse.trackTitle,pulse.titlePulse=title,track
  end
  label.unreadPulse=pulse
  if not pulse:IsPlaying() then
    if Core.chatTransitions then Core.chatTransitions[pulse]=stopPulse end
    local offset=GetTime()%TAB_CYCLE
    pulse:Play(false,offset)
    if pulse.titlePulse then
      pulse.lightPulse:Play(false,offset)
      pulse.titlePulse:Play(false,offset)
    end
  end
end

local function clearTabPulse(label)
  if not litTabs[label] then return end
  stopPulse(label.tabPulse)
  styleCountLight(label,false)
  if label.unreadTitleGlow then label.unreadTitleGlow:Hide() end
  litTabs[label],label.unreadTitle,label.unreadPulse=nil,nil,label.arrivalPulse
end

function Manager:StyleUnreadTab(label,title,setColor)
  if not label or (label.headerUnreadCount or 0)==0 then
    if label then clearTabPulse(label) end
    return false
  end
  if litTabs[label] and label.unreadTitle~=title then clearTabPulse(label) end
  if title then
    local paint=setColor or title.SetTextColor
    paint(title,1,.82,0,1)
    if not litTabs[label] then title:SetAlpha(1) end
    if label.unreadGlow then
      local glow=label.unreadTitleGlow
      if not glow then
        glow=label:GetParent():CreateTexture(nil,"BORDER")
        label.unreadTitleGlow=glow
        glow:SetAtlas(UNREAD_ATLAS,false)
        glow:SetVertexColor(.57,.345,.02)
        glow:SetHeight(24)
        glow:SetAlpha(.08)
      end
      if label.unreadTitle~=title then
        glow:ClearAllPoints()
        glow:SetPoint("LEFT",title,"LEFT",-5,0)
        if not label:GetParent().titleHost then glow:SetPoint("RIGHT",title,"RIGHT",5,0) end
      end
      glow:Show()
    end
  end
  if not litTabs[label] then
    stopPulse(label.arrivalPulse)
    styleCountLight(label,true)
    litTabs[label],label.unreadTitle=true,title
    if not label.tabPulseHooks then
      label.tabPulseHooks=true
      local parent=label:GetParent()
      parent:HookScript("OnHide",function() stopPulse(label.tabPulse) end)
      parent:HookScript("OnShow",function() refreshTabPulse(label) end)
      if parent.IsEnabled then
        parent:HookScript("OnDisable",function() stopPulse(label.tabPulse) end)
        parent:HookScript("OnEnable",function() refreshTabPulse(label) end)
      end
    end
    if not watchingMotion and Core.Subscribe then
      watchingMotion=true
      Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
        if key=="chatMotion" then for badge in pairs(litTabs) do refreshTabPulse(badge) end end
      end)
    end
  end
  refreshTabPulse(label)
  return true
end

function Manager:StyleUnreadTitle(host,changed)
  local button=host.unreadBadge or host.headerConversationNavigation and host.headerConversationNavigation.all
  -- Live and practice counters share a single title. Only the active one paints it.
  if changed and changed~=button then
    clearTabPulse(changed:GetFontString())
    return
  end
  if button then button.titleHost=host end
  local title=host.hubTitle
  if not button or not self:StyleUnreadTab(button:GetFontString(),title) then
    if host.titleHovered then title:SetTextColor(1,.93,.76)
    else title:SetTextColor(host:InterfaceAccent())end
    return
  end
  -- The floating title fills the free header span. Light just the rendered name.
  local glow=button:GetFontString().unreadTitleGlow
  if glow then glow:SetWidth(math.min(title:GetWidth(),self:TextWidth(title,title:GetText() or "",self:WindowTitleSize()))+10) end
end

function Manager:PulseUnreadText(label)
  if Core.GetChatMotion and Core:GetChatMotion() ~= "normal" then return end
  if not label or not label.headerUnreadCount or label.headerUnreadCount==0 or not label:IsVisible() then return end
  if litTabs[label] then refreshTabPulse(label);return end
  local pulse=label.unreadPulse
  if not pulse then
    local glow=label.unreadGlow
    if not (glow and glow.CreateAnimationGroup) then return end
    pulse=glow:CreateAnimationGroup()
    label.unreadPulse,label.arrivalPulse=pulse,pulse
    -- Two breaths, the second softer. Bursts share one bounded cycle.
    swell(pulse,1,UNREAD_REST,.75,.35)
    swell(pulse,2,.75,UNREAD_REST,.55)
    swell(pulse,3,UNREAD_REST,.60,.40)
    swell(pulse,4,.60,UNREAD_REST,.70)
    pulse:SetScript("OnFinished",forgetPulse)
    label:GetParent():HookScript("OnHide",function() stopPulse(pulse) end)
  end
  if pulse:IsPlaying() then return end
  if Core.chatTransitions then Core.chatTransitions[pulse]=stopPulse end
  pulse:Play()
end

function Manager:PulseUnreadIndicator(button)
  self:PulseUnreadText(button:GetFontString())
end

-- Only the visible owner should pulse, including a room behind the bubbles.
function Manager:PulseRoomUnread(host,button)
  if host.tabMinimized then
    local tab=host.minimizedTab
    if tab and tab.overflow then tab=self.roomShortcut end
    if tab then self:PulseUnreadText(tab.badge) end
  elseif button then
    self:PulseUnreadIndicator(button)
  end
end

-- Semantic window commands are capabilities; glyphs never select behavior.
Manager.windowActions={
  Close={icon="close",tooltip=L("Close window")},
  Minimize={icon="minimize",tooltip=L("Minimize to General"),enabled=function(host)return not host.previewActive end},
  Settings={icon="settings",tooltip=L("Settings for this window")},
  Windows={icon="window-menu",tooltip=L("Window menu")},
  Maximize={icon="maximize",tooltip=L("Maximize window"),enabled=function(host)local cfg=host:HubSettings();return cfg and not cfg.movementLocked end},
  CollapseTop={icon="collapse-up",tooltip=L("Collapse upward")},
  CollapseBottom={icon="collapse-down",tooltip=L("Collapse downward")},
  Archive={icon="archive",tooltip=L("Previous groups"),enabled=function(host)return not host.minimized or not host.isolatedRoom end},
  Info={icon="info",tooltip=L("Guild information"),enabled=function(host)return not host.minimized end},
  Roster={icon="roster",tooltip=L("Show member roster"),enabled=function()return true end},
  Dock={icon="dock",tooltip=L("Return to General")},
  PopOut={icon="detach",tooltip=L("Pop out room")},
  Search={icon="search",tooltip=L("Search messages"),enabled=function(host)return not host.previewActive end},
}
-- The permanent rooms keep their live receiver beside General. Only the
-- presentation is minimized. Native slot teardown and practice stay separate.
local function permanentRoom(host)
  if host.previewActive or host.transientSettings or host.isolatedRoom then return false end
  if host.hostId=="messages" then return host==Core:GetModule("Whispers") and host:Settings().enabled end
  local controller=host.roomController
  return host.hostId=="guild" and controller and controller:CanOpenRoom()
end
function Manager:CanCloseWindow(host)
  local settings=host:HubSettings()
  return settings and not settings.movementLocked and not permanentRoom(host)
end

function Manager:CanUseAction(button)
  local host,id=button.windowHost,button.windowAction
  if id=="Close" and not self:CanCloseWindow(host) then return false end
  if (id=="Minimize" or id=="Maximize") and host.tabGroup and not self:CanGroup(host,true) then return false end
  if button.windowAvailable and not button.windowAvailable() then return false end
  if button.windowEnabled then return button.windowEnabled() end
  local enabled=self.windowActions[id].enabled
  return not enabled or enabled(host)
end

function Manager:CreateWindowAction(parent,id,host,action,style)
  local spec=assert(self.windowActions[id],"Unknown window capability: "..tostring(id))
  local button
  local function command(...)
    if not self:CanUseAction(button) then return end
    action(...)
    self:RefreshRoomActions(host)
    self:RefreshOwnedTooltip(button,button.ShowActionTooltip)
  end
  button=self:CreateAction(parent,spec.icon,function()
    if id=="Dock" and host.nativeSource then
      self:WatchCombatTooltip(button,button.ShowActionTooltip)
      if self:NativeCombatBlocked(host.nativeSource()) then return L("Return this window to General after combat.") end
    end
    return button.windowTooltip or spec.tooltip
  end,command,style)
  button.windowAction=id;button.windowHost=host
  button.windowCommand=command
  self:StyleHeaderAction(button)
  return button
end
function Manager:CreateCollapseActions(parent,host,collapse,style)
  if host.hostId and not host.transientSettings and not host.isolatedRoom then
    host.hubActionButtons.Minimize=self:CreateWindowAction(parent,"Minimize",host,function()self:SetTabMinimized(host,true)end,style)
  end
  for _,edge in ipairs({"TOP","BOTTOM"}) do
    local direction=edge
    local id=edge=="TOP" and "CollapseTop" or "CollapseBottom"
    host.hubActionButtons[id]=self:CreateWindowAction(parent,id,host,function()collapse(direction)end,style)
  end
end

-- Secondary commands are also the adapters for menu activation. A utility
-- shell without a window menu keeps its own visible buttons.
local secondaryActions={Close=true,Favorite=true,Pin=true,Settings=true,Maximize=true,Info=true,Archive=true,Reply=true,Detach=true}
local function primary(host,id,button)
  if id=="Minimize" and host.previewActive then return false end
  if id=="Close" and not Manager:CanCloseWindow(host) then return false end
  if id=="CollapseTop" or id=="CollapseBottom" then
    return not host.minimized or (id=="CollapseBottom")==(Manager:CollapseEdge(host)=="BOTTOM")
  end
  if id=="Lock" then return not host.hubActionButtons.Windows or host:HubSettings().movementLocked==true end
  if button.windowAvailable and not button.windowAvailable() then return false end
  if host.hubActionButtons.Windows then return not secondaryActions[id] end
  if id=="Close" then return true end
  return button:IsShown()
end

function Manager:RefreshRoomActions(host)
  local buttons=host.hubActionButtons or {}
  if host.movementLockButton and buttons.Windows then
    host.movementLockButton:Refresh()
    host.movementLockButton:SetShown(primary(host,"Lock",host.movementLockButton))
  end
  for name,button in pairs(buttons)do
    local id=button.windowAction
    if buttons.Windows or id=="Close" or id=="CollapseTop" or id=="CollapseBottom" then
      button:SetShown(primary(host,name,button) and not button.headerFolded)
    end
    if id then
      local spec=self.windowActions[id]
      button.actionKey=spec.icon;button.windowTooltip=button.windowTooltipOverride and L(button.windowTooltipOverride) or spec.tooltip
      if button.windowEnabled then button:SetEnabled(button.windowEnabled())elseif spec.enabled then button:SetEnabled(spec.enabled(host))end
      if id=="Minimize" and host.tabGroup then
        button.windowTooltip=L("Minimize all tabs to General")
        button:SetEnabled(not self:GroupLocked(host))
      end
      if id=="Maximize" and self:IsWindowMaximized(host) then button.actionKey="restore-size";button.windowTooltip=L("Restore window size") end
      if (id=="CollapseTop" or id=="CollapseBottom") and host.minimized then
        button.actionKey=self:CollapseEdge(host)=="BOTTOM" and "collapse-up" or "collapse-down"
        button.windowTooltip=L("Restore window")
      end
      if button.windowSelected then
        button.actionSelected=not not button.windowSelected()
        button.selectedIconKey=spec.icon
        if id=="Roster" then button.windowTooltip=host.minimized and L("Restore window and show members") or button.actionSelected and L("Hide member roster") or L("Show member roster") end
      end
      if button.windowCount and button.countLabel then button.countLabel:SetText(button.windowCount())end
      self:RefreshAction(button)
    end
  end
end

-- Rightmost first. Fold less frequent commands into the menu before
-- sacrificing text, pointer targets or the native tab's drag region.
local headerOrder={"Close","Dock","PopOut","Minimize","CollapseBottom","CollapseTop","Lock","Windows","Roster","Search","Settings","Maximize","Info","Archive","Detach","Reply"}
local foldOrder={"Search","Roster","Dock","CollapseTop","CollapseBottom","Minimize"}
function Manager:LayoutHeaderActions(host,parent,right,reserved)
  if host.tabGroup then reserved=math.max(128,reserved or 0) end
  self:RefreshRoomActions(host)
  local size,gap=self:HeaderButtonSize(),self:HeaderButtonGap()
  local actions,span={},right
  for _,id in ipairs(headerOrder)do
    local button=id=="Lock" and host.movementLockButton or host.hubActionButtons[id]
    if button and primary(host,id,button) then
      local label=button.windowCount and button.windowCount() or nil
      local extra=0
      if label then
        if not button.countLabel then
          button.countLabel=button:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
          self:CenterHeaderLabel(button.countLabel)
        end
        self:ApplyWindowTitle(button.countLabel)
        button.countLabel:SetText(label);extra=self:TextWidth(button.countLabel,label,self:WindowTitleSize())+6
      end
      actions[id]={button=button,extra=extra}
      span=span+size+gap+extra
    end
  end
  local minimum=span
  if reserved and actions.Windows then
    local available=(host.nativeHeader or host.hub):GetWidth()-reserved
    -- The minimum covers essential controls. Addition of an optional
    -- action must never force a wider chat window during a responsive pass.
    local foldArrows
    for _,id in ipairs(foldOrder)do
      local action=actions[id]
      if action then
        minimum=minimum-size-gap-action.extra
        -- Both directions move into Arrange together. A collapsed window
        -- has only one restore action and can fit into a smaller space.
        if id=="CollapseTop" then foldArrows=span>available end
        action.button.headerFolded=span>available or (id=="CollapseBottom" and foldArrows==true)
        action.button:SetShown(not action.button.headerFolded)
        if action.button.headerFolded then span=span-size-gap-action.extra end
      end
    end
  end
  for _,id in ipairs(headerOrder) do
    local action=actions[id]
    if action and action.button:IsShown() then
      local button,extra=action.button,action.extra
      button:ClearAllPoints();button:SetPoint("RIGHT",parent,"RIGHT",-right,0)
      if button.countLabel then
        button.countLabel:ClearAllPoints();button.countLabel:SetPoint("LEFT",button,"LEFT",size,0)
      end
      button.iconOffsetX=-extra/2
      button:SetSize(size+extra,size)
      button.icon:ClearAllPoints();button.icon:SetPoint("CENTER",button.iconOffsetX,0)
      if host.StyleWindowIcon then host:StyleWindowIcon(button) end
      self:StyleHeaderAction(button)
      right=right+size+extra+gap
    end
  end
  return right,minimum
end
function Manager:CollapseToward(host,edge)
  if host.inMain then return end
  if not host.minimized then host:HubSettings().minimizeEdge=edge end
  host:SetMinimized(not host.minimized)
end
function Manager:MaximizedSize(minWidth,minHeight)
  local width,height=self:MinimumWindowSize()
  return math.max(width,minWidth or 0,self:ReadingWidth()), math.max(height,minHeight or 0,self:ReadingHeight())
end
function Manager:IsWindowMaximized(host)
  if host.tabGroup then return not not host.tabGroup.restoreRect end
  return not not host.maximized
end
function Manager:ToggleMaximized(host,storage)
  if host.inMain then return end
  if host.tabGroup then return self:ToggleGroupMaximized(host) end
  if not self:CanMove(host:HubSettings())then return end
  if host.finishCollapse then host.finishCollapse()end
  if host.minimized then host:SetMinimized(false,true)end
  host:StopHubMove();host.hubResize:FinishResize()
  local cfg=host:HubSettings();storage=storage or cfg
  if not host.maximized then
    host:SaveHubGeometry()
    storage.roomRestore={hubPoint=cfg.hubPoint,hubX=cfg.hubX,hubY=cfg.hubY,hubWidth=cfg.hubWidth,hubHeight=cfg.hubHeight}
    host.maximized=true
    host.hub:ClearAllPoints();host.hub:SetPoint("CENTER",UIParent,"CENTER",0,0)
    host.hub:SetSize(self:MaximizedSize(self:MinimumWindowSize(host)))
  else
    local previous=storage.roomRestore;host.maximized=false
    if previous then
      for key,value in pairs(previous)do cfg[key]=value end
      host.hub:ClearAllPoints();host.hub:SetPoint(cfg.hubPoint,UIParent,cfg.hubPoint,cfg.hubX,cfg.hubY);host.hub:SetSize(self:ClampWindowSize(cfg.hubWidth,cfg.hubHeight,host))
    end
    storage.roomRestore=nil
  end
  cfg.maximized=host.maximized
  host:SaveHubGeometry();host:SaveMessageWindowState();host:LayoutHub();self:RefreshRoomActions(host)
  self:WindowControlsChanged()
end
function Manager:ClearMaximized(host)
  if host.inMain then return end
  host.maximized=false
  local cfg=host:HubSettings();cfg.maximized=false;cfg.roomRestore=nil
  if host.roomController and host.roomController.RoomGeometry then
    local _, state=host.roomController:RoomGeometry()
    state.maximized,state.roomRestore=false,nil
  end
  self:RefreshRoomActions(host)
end

function Manager:ShowAllChatWindows()
  local ui=Core:GetModule("UIManager")
  if not ui.mainControls then return end
  ui.container:Show()
  if ui.mainControls.minimized or ui.container.mainBodyClipped then ui:SetMainMinimized(false,true)end
  ui.dock:QuickShow()

  for _,window in pairs(ui.state.windows)do
    if self:IsOpenDetachedWindow(window) then
      window.chatFrame:Show()
      ui:RefreshChatFrameLayout(window.chatFrame)
    end
  end
  local whispers=Core:GetModule("Whispers")
  if whispers:Settings().enabled then
    whispers:EnsureWorkspaces()
    local function show(host)
      if host.previewActive or host.transientSettings then return end
      if host.tabMinimized then self:RemoveMinimizedTab(host)end
      host.windowManuallyClosed=false
      host:ShowRememberedWindow(false)
      host:SaveMessageWindowState()
    end
    show(whispers)
    for id in pairs(Core.db.char.messageWorkspaces)do
      if id~="favorites" then show(whispers:GetWorkspace(id))end
    end
  end
  local guild=self.chatRooms and self.chatRooms.guild
  if guild and guild:IsRoomEnabled() then guild:Open(true)end
  local party=self.chatRooms and self.chatRooms.party
  if party and party:IsRoomEnabled() then party:Open(false,true)end
  local trade=self.chatRooms and self.chatRooms.trade
  if trade and trade:IsRoomEnabled() then trade:Open(true)end
end


function Manager:NativeWindowMenu(owner,host)
  local source=host.isMainHeader and "main" or host.nativeSource and host.nativeSource()
  local window=self:SizeWindow(source)
  if not window then return end
  local room=host.isMainHeader and mountedRoom()
  local function current()
    return not host.isMainHeader or room==mountedRoom()
  end
  Core:GetModule("Fonts"):CreateContextMenu(owner,function(_,menu)
    if not current() then return end
    if room then
      if menu.CreateTitle then menu:CreateTitle(room:WorkspaceName())end
      self:AddMountedRoomActions(menu,room)
      if menu.CreateDivider then menu:CreateDivider()end
    end
    if menu.CreateTitle then menu:CreateTitle(window.name)end
    self:AddRoomMenuActions(menu,host,window,current)
  end)
end

-- A reused shell and its saved rectangle can survive a close or profile
-- change. A menu belongs only to the presentation that opened it.
function Manager:RoomMenuGuard(host)
  local profile,generation=Core.db.profile,host.menuGeneration
  return function()
    return Core.db.profile==profile and generation==host.menuGeneration
  end
end

-- Keep the main window's geometry controls separate from the selected
-- room's content commands. A menu may outlive its room or native slot.
function Manager:AddMountedRoomActions(menu,room)
  local current=self:RoomMenuGuard(room)
  local frame=room.roomController and room.roomController.frame
  local function add(id,label)
    local button=room.hubActionButtons[id]
    if not button or not button.windowCommand then return end
    local function allowed()
      return current() and mountedRoom()==room and not room.dockTransition and not InCombatLockdown()
        and (not room.roomController or room.roomController.frame==frame)
        and room.hubActionButtons[id]==button and self:CanUseAction(button)
    end
    local item=menu:CreateButton(label or button.windowTooltip or self.windowActions[id].tooltip,function()
      if allowed() then button.windowCommand(button,"LeftButton") end
    end)
    if item and item.SetEnabled then item:SetEnabled(allowed()) end
  end
  local controller=room.roomController
  if controller and controller.AddContentMenu then
    controller:AddContentMenu(menu,function()return current() and mountedRoom()==room and not room.dockTransition end)
  end
  add("Roster")
  add("Info")
  add("Archive")
  add("Settings")
  if not permanentRoom(room) then add("Close",L("Close room")) end
end

-- Resolve options, menu items and title glyphs against the same owner.
-- A pooled tab or a changed lock can invalidate an already-open menu.
function Manager:AddRoomMenuActions(menu,host,window,ownerCurrent)
  local sessionCurrent=self:RoomMenuGuard(host)
  local actions=host.hubActionButtons or {}
  local sample=host.previewActive or host.isolatedRoom
  if not sample then window=window or self:SizeWindow(host) end
  local settings=host:HubSettings()
  local function current()
    if host.inMain or not sessionCurrent() then return false end
    if ownerCurrent and not ownerCurrent() then return false end
    if sample then return settings==host:HubSettings() and (host.previewActive or host.isolatedRoom) end
    if not window then return not host.nativeHeader and not host.previewActive end
    local now=self:SizeWindow(window.id)
    if not now or now.token~=window.token then return false end
    if host.nativeSource then return host.nativeSource()==now.frame end
    return now.host==host
  end
  local function add(label,id,valid,parent)
    local button=actions[id]
    if not button or not button.windowCommand then return end
    local function allowed()
      return current() and (not valid or valid()) and self:CanUseAction(button)
    end
    local item=(parent or menu):CreateButton(label,function()
      if allowed() then button.windowCommand(button,"LeftButton") end
    end)
    if item and item.SetEnabled and not allowed() then item:SetEnabled(false) end
  end
  if host.roomController and host.roomController.AddContentMenu then
    host.roomController:AddContentMenu(menu,current)
  end
  if window then
    self:AddApplyWindowSizeAction(menu,window.id,current)
    if menu.CreateDivider then menu:CreateDivider()end
  end
  if window or sample then
    local locked=not self:CanMove(settings)
    menu:CreateButton(locked and L("Unlock position and size") or L("Lock position and size"),function()
      if not current() or self:CanMove(settings)==locked then return end
      if window then self:SetWindowLocked(window.id,not locked)
      else host.movementLockButton.windowCommand() end
    end)
  end
  if actions.CollapseTop then
    local layout=menu:CreateButton(L("Arrange window"))
    local collapsed,maximized=not not host.minimized,self:IsWindowMaximized(host)
    local bottom=self:CollapseEdge(host)=="BOTTOM"
    local function unchanged()
      return collapsed==(not not host.minimized) and bottom==(self:CollapseEdge(host)=="BOTTOM")
    end
    if actions.Maximize and self:CanMove(host:HubSettings()) then
      add(maximized and L("Restore window size") or L("Maximize window"),"Maximize",
        function()return maximized==self:IsWindowMaximized(host)end,layout)
    end
    if collapsed then
      add(L("Expand window"),bottom and "CollapseBottom" or "CollapseTop",unchanged,layout)
    else
      add(L("Collapse upward"),"CollapseTop",unchanged,layout)
      add(L("Collapse downward"),"CollapseBottom",unchanged,layout)
    end
    if not sample then add(host.tabGroup and L("Minimize all tabs to General") or L("Minimize to General"),"Minimize",nil,layout) end
  end
  for _,id in ipairs({"Search","Roster","Dock"}) do
    local button=actions[id]
    if button and button.headerFolded and primary(host,id,button) then add(button.windowTooltip,id) end
  end
  -- Live rooms add their own guarded Close command. Native tabs and
  -- sample Whispers have no such adapter, so keep theirs in this menu.
  local close=actions.Close
  if close and (host.nativeHeader or host.previewActive) and self:CanCloseWindow(host)
    and (not close.windowAvailable or close.windowAvailable()) then
    add(close.windowTooltip,"Close")
  end
  if host.previewActive then add(L("Whispers settings"),"Settings") end
  if not host.nativeHeader and menu.CreateDivider then menu:CreateDivider() end
end

function Manager:AddApplyWindowSizeAction(menu,source,valid)
  local window = self:SizeWindow((not source or source.isDocked) and "main" or source)
  if not window then return end
  local function open(mode)
    local current = self:SizeWindow(window.id)
    if current and current.token == window.token and (not valid or valid()) then
      Core:GetModule("Config"):InspectWindow(window.id,mode)
    end
  end
  menu:CreateButton(L("Window settings"),function()open()end)
  menu:CreateButton(L("Match size…"),function()open("match")end)
  menu:CreateButton(L("Copy size to…"),function()open("copy")end)
end


-- Surface animation is independent of conversation-list presentation.
function Manager:UpdateRoomSurfaceGeometry(host)
  if host.inMain then return end
  local surface=host.hub and host.hub.windowSurface
  if surface then
    local height=host.hub:GetHeight()
    surface.bodyFrame:SetHeight(math.max(1,height-(surface.bodyTop or host:HeaderHeight())+(surface.bottomExtent or 0)))
    UpdateDividerBounds(surface,height)
  end
end
function Manager:PresentRoomSurface(host,shown,alpha)
  if host.inMain then return end
  local surface=host.hub and host.hub.windowSurface
  if surface then
    self:UpdateRoomSurfaceGeometry(host)
    surface.bodyFrame:SetShown(shown);surface.bodyFrame:SetAlpha(alpha or 1)
  end
end
-- One button covers the existing mark and any visible digits. The label is
-- inset inside it so the mark keeps its own tint outside the glow.
function Manager:LayoutUnreadIndicator(button)
  local label=button:GetFontString()
  local font,size,flags=label:GetFont()
  local text=button:GetText() or "0"
  local measureKey=(font or "")..":"..(size or 13)..":"..(flags or "")..":"..text
  if button.unreadMeasureKey~=measureKey then
    button.unreadMeasureKey=measureKey
    button.unreadSlotWidth=label.headerUnreadCount>0 and math.max(12,self:TextWidth(label,text,size or 13)+2) or 0
  end
  local icon=button.headerIconWidth or 0
  local offset=icon>0 and button.unreadSlotWidth>0 and icon+self.HEADER_TITLE_GAP or 0
  local width=math.max(icon,offset+button.unreadSlotWidth)
  button:SetSize(math.max(1,width),self:HeaderRowHeight())
  button:SetShown(width>0)
  label:ClearAllPoints();label:SetPoint("LEFT",button,"LEFT",offset,0);label:SetPoint("RIGHT",button,"RIGHT")
  label:SetJustifyH("CENTER");label:SetWordWrap(false);self:CenterHeaderLabel(label)
  return button.unreadSlotWidth
end
function Manager:LayoutTitleLead(parent,indicator,mark)
  -- A docked tab starts inside the strip and then adds its own text padding.
  local start=self:HeaderTitleInset()+self:HeaderTextPadding()
  local icon,width=0,0
  if mark and mark:IsShown() then
    mark:ClearAllPoints();mark:SetPoint("LEFT",parent,"LEFT",start,0)
    icon=mark:GetWidth()
  end
  if indicator then
    indicator:ClearAllPoints();indicator:SetPoint("LEFT",parent,"LEFT",start,0)
    indicator.headerIconWidth=icon
    width=self:LayoutUnreadIndicator(indicator)
  end
  local lead=(icon>0 and icon+self:HeaderIconGap(width>0) or 0)
    +(width>0 and width+self.HEADER_TITLE_GAP or 0)
  return start+lead,start
end

Manager.TAB_PRESSED_ALPHA=.82

function Manager:StyleTabFeedback(button,hovered,pressed,accent)
  local wash=button.hoverWash
  if not wash then
    wash=button:CreateTexture(nil,"BACKGROUND")
    wash:SetAllPoints()
    button.hoverWash=wash
  end
  if pressed or (hovered and Core.db.profile.chatHoverWash) then
    wash:SetColorTexture(accent and accent.r or 1,accent and accent.g or .84,accent and accent.b or .62,
      pressed and .07 or .045)
    wash:Show()
  else
    wash:Hide()
  end
end

function Manager:StyleTitleLine(parent,selected,left,right,r,g,b)
  local line=parent.selectionLine
  if not line then
    line=parent:CreateTexture(nil,"OVERLAY")
    parent.selectionLine=line
  end
  local visible=selected and Core.db.profile.chatSelectionIndicator~=false
  line:SetShown(visible)
  local light=parent.selectionLight
  if light then light:SetShown(visible) end
  if not visible then return line end

  -- A native tab and a room tab share a centerline but have different
  -- heights. Keep the accent inside their common header's bottom edge.
  local bottom=-self:HeaderHeight()/2
  SizeHeaderStroke(line)
  line:ClearAllPoints()
  line:SetPoint("BOTTOMLEFT",parent,"LEFT",left,bottom)
  if right then line:SetPoint("BOTTOMRIGHT",parent,"RIGHT",-right,bottom) end
  if line.red~=r or line.green~=g or line.blue~=b then
    line.red,line.green,line.blue=r,g,b
    line:SetColorTexture(r,g,b,.87)
    if line.SetGradient and CreateColor then
      if not light then
        light=parent:CreateTexture(nil,"OVERLAY")
        light:SetPoint("BOTTOMLEFT",line,"TOPLEFT")
        light:SetPoint("BOTTOMRIGHT",line,"TOPRIGHT")
        light:SetHeight(6)
        light:SetColorTexture(1,1,1,1)
        parent.selectionLight=light
      end
      light:SetGradient("VERTICAL",CreateColor(r,g,b,.135),CreateColor(r,g,b,0))
    end
  end
  return line
end
function Manager:LayoutRoomTitle(host,left,right,limit)
  local title,chrome=host.hubTitle,host.hubChrome
  chrome.titleInsets,chrome.titleLimit=left+right,limit
  host.headerActionWidth=right
  title:ClearAllPoints()
  title:SetPoint("LEFT",chrome,"LEFT",left,0)
  self:CenterHeaderLabel(title)
  self:ApplyWindowTitle(title)
end
-- A pinned item matching in Trade gets a quiet star. Keep it independent
-- of unread badges so room cycling and gold chat pulses stay unchanged.
function Manager:RoomWatchStar(parent,signal)
  local star=parent.watchStar
  if not signal then
    if star then star:Hide() end
    return
  end
  if not star then
    star=parent:CreateTexture(nil,"OVERLAY")
    star:SetTexture(ICONS.."favorite-filled.tga")
    star:SetSize(12,12)
    star:SetVertexColor(1,.78,.34)
    parent.watchStar=star
  end
  star:ClearAllPoints()
  star:Show()
  return star
end
function Manager:UpdateRoomTitle(host,text)
  local chrome,title=host.hubChrome,host.hubTitle
  if host.roomController and host.hubMark then self:ApplyRoomIcon(host.hubMark,host) end
  text=text or host:WorkspaceName()
  if title:GetText()~=text then title:SetText(text) end
  local button=host.hubTitleButton
  if button then self:RefreshOwnedTooltip(button,button.showHeaderTooltip) end
  if not chrome.titleInsets then return end
  -- The anchored font string can report its uncut text width. A rename can
  -- also precede the next size callback, so bound both to the current room.
  local available=math.max(1,host.hub:GetWidth()-chrome.titleInsets)
  if chrome.titleLimit then available=math.min(available,chrome.titleLimit) end
  title:SetWidth(available)
  -- Use the localized dock name before shortening a floating roster title.
  -- WorkspaceName still supplies the full tooltip and window identity.
  if host.roomController and (host.hostId=="guild" or host.hostId=="party")
      and self:TextWidth(title,text,self:WindowTitleSize())>available then
    local short=self:FixedRoomLabel(host.hostId,host.roomController)
    self:FitPlainLabel(title,short,available)
  end
  self:StyleUnreadTitle(host)
  local signal=host.roomController and host.roomController.watchSignal
  local width=signal and self:TextWidth(title,text,self:WindowTitleSize())
  local star=self:RoomWatchStar(chrome,signal and available>=width+16)
  if star then star:SetPoint("LEFT",title,"LEFT",width+4,0) end
  if host.tabGroup then self:GroupHeaderChanged(host) end
end
function Manager:StyleTitleIcon(icon,hovered,quiet)
  if quiet and not hovered then
    -- A small, thin glyph needs more contrast than the adjacent idle label.
    local normal=self:FrameStyle()=="bronze" and .85 or math.min(1,tonumber(Core.db.profile.chatTitleIconOpacity)or .5)
    icon:SetVertexColor(.72,.77,.83)
    icon:SetAlpha(math.max(.15,normal*.86))
    return
  end
  if self:FrameStyle()=="bronze" then
    icon:SetVertexColor(.95,.82,.60)
    icon:SetAlpha(hovered and 1 or .85)
    return
  end
  local accent=Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor") or {r=.84,g=.66,b=.38}
  icon:SetVertexColor(hovered and accent.r or .74,hovered and accent.g or .8,hovered and accent.b or .88)
  local alpha=math.max(.15,math.min(1,tonumber(Core.db.profile.chatTitleIconOpacity)or .5))
  icon:SetAlpha(hovered and math.max(alpha,.9) or alpha)
end

-- Shared body lifecycle; adapters supply content/layout, never parallel animation policy.
function Manager:PresentRoomBody(host,shown,alpha)
  self:PresentRoomSurface(host,shown,alpha)
  if host.hubBackground then host.hubBackground:SetAlpha(alpha or 1)end
  for _,frame in pairs({host.hubContent,host.previewBody})do
    frame:SetAlpha(alpha or 1)
    frame:SetShown(shown and (frame==host.hubContent and not host.previewActive or frame==host.previewBody and host.previewActive))
  end
end
function Manager:SidebarWidth(width,preferred,minimum,maximum,reserve)
  return math.max(1,math.min(math.max(minimum,math.min(maximum,preferred)),math.max(1,width-reserve)))
end

-- Scroll owners supply a top-origin offset and range. Pointer geometry and
-- thumb presentation are independent of native Slider orientation.
Manager.SCROLL_RAIL_WIDTH=10
function Manager:ScrollRightInset(pad)
  return math.max(pad,self.SCROLL_RAIL_WIDTH+1)
end
local function stopRail(rail)
  rail.grab=nil
  rail:SetScript("OnUpdate",nil)
end
local function cursorDepth(rail)
  local _,y=GetCursorPosition()
  return rail:GetTop()-y/rail:GetEffectiveScale()
end
local function dragRail(rail)
  if not IsMouseButtonDown("LeftButton") then stopRail(rail);return end
  local travel=rail:GetHeight()-rail.thumb:GetHeight()
  if travel<=0 then return end
  local fraction=math.max(0,math.min(1,(cursorDepth(rail)-rail.grab)/travel))
  local nextOffset=fraction*rail.maximum
  if nextOffset~=rail.lastDrag or rail.lastMaximum~=rail.maximum then
    rail.lastDrag,rail.lastMaximum=nextOffset,rail.maximum
    rail.writeOffset(rail.owner,nextOffset)
  end
end
local function createRail(owner,writeOffset,outside)
  local rail=CreateFrame("Frame",nil,outside and owner:GetParent() or owner)
  if outside then owner:HookScript("OnHide",function()rail:Hide()end) end
  rail.owner,rail.writeOffset=owner,writeOffset
  rail.track=rail:CreateTexture(nil,"BACKGROUND")
  rail.track:SetPoint("TOP");rail.track:SetPoint("BOTTOM");rail.track:SetWidth(2)
  rail.track:SetColorTexture(.7,.75,.8,.10)
  rail.thumb=rail:CreateTexture(nil,"OVERLAY");rail.thumb:SetWidth(3)
  rail:SetScript("OnMouseDown",function(self,button)
    if button~="LeftButton" or self.maximum<=0 then return end
    local relative=cursorDepth(self)-self.thumbOffset
    local height=self.thumb:GetHeight()
    self.grab=relative>=0 and relative<=height and relative or height/2
    self.lastDrag=nil
    self:SetScript("OnUpdate",dragRail)
    dragRail(self)
  end)
  rail:SetScript("OnMouseUp",stopRail);rail:SetScript("OnHide",stopRail)
  rail:SetScript("OnMouseWheel",function(_,delta)
    local wheel=owner:GetScript("OnMouseWheel")
    if wheel then wheel(owner,delta) end
  end)
  owner.scrollRail=rail
  return rail
end

-- Convert the full hit rectangle into the nested pane's local coordinates.
local function gripBounds(owner,grip)
  local left,bottom,w,h=grip:GetRect()
  local x,y,ownerWidth,ownerHeight=owner:GetRect()
  local gripScale,ownerScale=grip:GetEffectiveScale(),owner:GetEffectiveScale()
  if not (readableCoordinate(left) and readableCoordinate(bottom) and readableCoordinate(w) and readableCoordinate(h)
      and readableCoordinate(x) and readableCoordinate(y) and readableCoordinate(ownerWidth) and readableCoordinate(ownerHeight)
      and readableCoordinate(gripScale) and gripScale>0 and readableCoordinate(ownerScale) and ownerScale>0) then return end
  local scale=gripScale/ownerScale
  return left*scale-x,bottom*scale-y,(left+w)*scale-x,(bottom+h)*scale-y,ownerWidth,ownerHeight
end

function Manager:EditorRightInset(box,pad)
  local anchor=Core.db.profile.editBoxAnchor
  if not (box.sunderParent and box.sunderParent.editorAtBottom) and (not anchor or anchor.position~="BELOW") then return pad end
  local grip=windowGrip(box,true)
  if not grip then return pad end
  local left,bottom,right,top,width,height=gripBounds(box,grip)
  if left and left<width and right>0 and bottom<height and top>0 and right>left and top>bottom then
    return math.max(pad,width-left+2),true
  end
  return pad
end

-- Keep the rail stable while locked so an unlock never moves the thumb.
local function availableRailHeight(owner,height,top,right,width)
  local grip=windowGrip(owner)
  if not grip then return height end
  local left,bottom,gripRight,gripTop,w,h=gripBounds(owner,grip)
  if not left then
    local span=grip:GetHeight()
    return readableCoordinate(span) and height-span-2 or height
  end
  local railRight=w+right
  local railTop=h-top
  if railRight>left and railRight-width<gripRight and railTop>bottom then
    return math.min(height,railTop-gripTop-2)
  end
  return height
end

function Manager:UpdateScrollRail(owner,visible,height,total,page,offset,writeOffset,top,right)
  local rail=owner.scrollRail
  if not visible or (right and right>0 and not owner:IsShown()) then
    if rail then rail:Hide() end
    return
  end
  if not rail then rail=createRail(owner,writeOffset,right and right>0) end
  top=4+(top or 0)
  right=right or -1
  height=availableRailHeight(owner,height-8,top,right,self.SCROLL_RAIL_WIDTH)
  if height<=0 then rail:Hide();return end
  rail:SetPoint("TOPRIGHT",owner,"TOPRIGHT",right,-top)
  rail:SetSize(self.SCROLL_RAIL_WIDTH,height)
  rail:SetFrameLevel(owner:GetFrameLevel()+6)
  rail.maximum=math.max(0,total-page)
  local thumbHeight=math.min(height,math.max(math.min(18,height/2),height*page/math.max(1,total)))
  rail.offset=math.max(0,math.min(rail.maximum,offset))
  rail.thumbOffset=rail.maximum>0 and (height-thumbHeight)*rail.offset/rail.maximum or 0
  local color=Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor")
  rail.thumb:SetColorTexture(color and color.r or .84,color and color.g or .66,color and color.b or .38,1)
  rail.thumb:SetHeight(thumbHeight)
  rail.thumb:SetPoint("TOP",rail,"TOP",0,-rail.thumbOffset)
  local overflow=rail.maximum>0 and height>1
  rail.thumb:SetShown(overflow);rail:EnableMouse(overflow)
  rail:EnableMouseWheel(overflow and owner:GetScript("OnMouseWheel")~=nil)
  if not overflow then stopRail(rail) end
  rail:Show()
  return rail
end

local function writeListOffset(scroll,value)
  scroll:SetVerticalScroll(value)
  if scroll.afterRailScroll then scroll.afterRailScroll() end
  Manager:UpdateListScrollIndicator(scroll,scroll.railChild,scroll:IsVisible())
end
function Manager:UpdateListScrollIndicator(scroll,child,visible)
  if not scroll.chatOpacityWheelHook and scroll.HookScript then
    scroll.chatOpacityWheelHook = true
    scroll:HookScript("OnMouseWheel", function(frame) self:AcknowledgeChatOpacity(frame) end)
  end
  if not scroll or not child then return end
  scroll.railChild=child
  local height=scroll:GetHeight()
  local total=child:GetHeight()
  local offset=scroll:GetVerticalScroll()
  local maximum=math.max(0,total-height)
  if visible and offset>maximum then
    offset=maximum
    scroll:SetVerticalScroll(offset)
  end
  return self:UpdateScrollRail(scroll,visible and scroll:IsShown(),height,total,height,offset,writeListOffset)
end

-- The stock dialog texture is translucent. Keep chat out of the reading
-- area while preserving its native border, sizing handles and title.
function Manager:PresentDialogBacking(frame,pooled)
  if not frame or not frame.CreateTexture then return end
  if not frame.sunderDialogBacking then
    local fill=frame:CreateTexture(nil,"BACKGROUND",nil,1)
    fill:SetPoint("TOPLEFT",10,-10)
    fill:SetPoint("BOTTOMRIGHT",-10,10)
    frame.sunderDialogBacking=fill
  end
  frame.sunderDialogPooled=pooled
  if pooled and not frame.sunderDialogPoolHook then
    -- AceConfig can lend this window to an entirely unrelated addon next.
    frame.sunderDialogPoolHook=true
    frame:HookScript("OnHide",function(f)
      if f.sunderDialogPooled then
        f.sunderDialogBacking:Hide()
        f.sunderDialogPooled=nil
      end
    end)
  end
  local engine=_G.ElvUI and _G.ElvUI[1]
  local color=engine and engine.media and engine.media.backdropcolor
  local fill=frame.sunderDialogBacking
  if color then
    fill:SetColorTexture(color.r or color[1],color.g or color[2],color.b or color[3],1)
  else
    fill:SetColorTexture(.045,.047,.052,1)
  end
  fill:Show()
end

-- These Sunder utility windows retain their private toolkit widget. Keep its
-- scrollbar as the value model so keyboard, editor caret and wheel still sync.
function Manager:BindWidgetScrollRail(scroll,native,child)
  if not scroll or not native or not child or scroll.sunderWidgetRail then return end
  scroll.sunderWidgetRail=true
  local function write(_,offset)
    local lo,hi=native:GetMinMaxValues()
    local range=child:GetHeight()-scroll:GetHeight()
    if range>0 then native:SetValue(lo+(hi-lo)*offset/range) end
  end
  local function refresh()
    local page=scroll:GetHeight()
    local total=child:GetHeight()
    local lo,hi=native:GetMinMaxValues()
    local offset=hi>lo and (native:GetValue()-lo)/(hi-lo)*math.max(0,total-page) or 0
    self:UpdateScrollRail(scroll,true,page,total,page,offset,write,0,self.SCROLL_RAIL_WIDTH)
  end
  native:HookScript("OnShow",function(bar)bar:Hide()end)
  native:Hide()
  native:HookScript("OnValueChanged",refresh)
  native:HookScript("OnMinMaxChanged",refresh)
  child:HookScript("OnSizeChanged",refresh)
  scroll:HookScript("OnSizeChanged",refresh)
  scroll:HookScript("OnShow",refresh)
  refresh()
end

local function detailSize(size) return math.max(9,math.floor(size*.78)) end
function Manager:MemberDetailSize()
  local size=self:MemberListSize()
  return math.min(size-1,detailSize(size))
end
-- Cards, search and history use fixed controls sized for supporting text.
function Manager:PersonDetailSize(host) return detailSize(host:InterfaceTextSize()) end
function Manager:ApplyPersonDetailFont(host,label)
  host:WorkspaceFont(label,self:PersonDetailSize(host))
  local path,_,flags=label:GetFont()
  if path then label:SetFont(path,self:PersonDetailSize(host),flags or "")end
end
function Manager:FormatPersonDetail(person)
  local token=person.classFile or person.classToken
  local localized=token and ((_G.LOCALIZED_CLASS_NAMES_MALE or {})[token] or (_G.LOCALIZED_CLASS_NAMES_FEMALE or {})[token])
  local class=localized or person.class or ""
  local level=tonumber(person.level)
  local text=level and level>0 and tostring(math.floor(level)) or ""
  if class~="" then text=text~="" and text.." · "..class or class end
  return (text:gsub("|","||"))
end
-- Live lists can change under a stationary pointer. Refresh only the visible
-- control that still owns the tooltip, without replaying mouse events.
-- Track only the latest combat-sensitive hint. A different tooltip may have
-- taken ownership by the time the next combat event arrives.
function Manager:WatchCombatTooltip(button,show)
  self.combatTooltipOwner,self.combatTooltipRefresh=button,show
end

function Manager:HideOwnedTooltip(button)
  if self.combatTooltipOwner==button then self:WatchCombatTooltip(nil,nil) end
  if button and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then
    GameTooltip:Hide()
  end
end

-- Multi-line hints need 96 UIParent units. Leave a single-line action
-- above its button when there is space, clear of the next row of controls.
function Manager:SetVerticalTooltipOwner(button,clearance)
  local top,rootTop=button:GetTop(),UIParent:GetTop()
  local scale,rootScale=button:GetEffectiveScale(),UIParent:GetEffectiveScale()
  local below=readableCoordinate(top) and readableCoordinate(rootTop)
    and readableCoordinate(scale) and readableCoordinate(rootScale)
    and top>0 and rootTop>0 and scale>0 and rootScale>0
    and rootTop-top*scale/rootScale<(clearance or 96)
  GameTooltip:SetOwner(button,below and "ANCHOR_BOTTOM" or "ANCHOR_TOP")
end

function Manager:RefreshOwnedTooltip(button, show)
  if not (button and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button)) then return end
  if not button:IsVisible() then GameTooltip:Hide()
  elseif show and GameTooltip:IsShown() then show(button) end
end

function Manager:AddPersonTooltipDetail(person)
  local detail=person and self:FormatPersonDetail(person) or ""
  if detail~="" then GameTooltip:AddLine(detail,.8,.82,.85) end
end
function Manager:BeginPersonTooltip(row,anchor,name,person)
  GameTooltip:SetOwner(row,anchor)
  GameTooltip:AddLine(self:FormatPersonName(name,person),1,1,1)
  self:AddPersonTooltipDetail(person)
end
function Manager:StylePersonDetail(host,label,person,available,memberDetail)
  person=person or {}
  local text=self:FormatPersonDetail(person)
  if memberDetail then self:ApplyMemberFont(label,memberDetail) else self:ApplyPersonDetailFont(host,label) end
  local color=self:PersonColor(person.name,person)
  label:SetText(text);label:SetWordWrap(false);label:SetJustifyH("LEFT");label:SetJustifyV("MIDDLE")
  if available and text~="" then
    local size=memberDetail or self:PersonDetailSize(host)
    if self:TextWidth(label,text,size)>available then
      local level=tonumber(person.level)
      text=level and level>0 and tostring(math.floor(level)) or ""
      label:SetText(text)
      if text~="" and self:TextWidth(label,text,size)>available then text="";label:SetText("") end
    end
  end
  label:SetTextColor(color and color.r or .6,color and color.g or .65,color and color.b or .7,person.online==false and .4 or .68)
  label:SetShown(text~="")
  return text~=""
end

-- Tint only the visible text. Never replace a button font on pointer events.
-- Restore before recycling a label so it cannot inherit the previous role.
function Manager:HighlightText(label,active,tone)
  if not label then return end
  local idle=label.sunderIdleColor
  if active then
    if not idle then
      if not label.GetTextColor then return end
      local r,g,b,a=label:GetTextColor()
      if not r then return end
      label.sunderIdleColor={r,g,b,a}
    end
    if tone=="held" then
      label:SetTextColor(1,.98,.90)
    elseif tone=="online" then
      label:SetTextColor(.74,1,.78)
    elseif tone=="gold" then
      label:SetTextColor(1,.81,.46)
    else
      label:SetTextColor(1,.93,.76)
    end
  elseif idle then
    label:SetTextColor(unpack(idle))
    label.sunderIdleColor=nil
  end
end

-- Call after setting a fresh idle color during layout.
function Manager:RefreshTextFeedback(button)
  if not button.actionHoverLabel then return end
  button.actionHoverLabel.sunderIdleColor=nil
  paintTextFeedback(self,button)
end

function Manager:ClearTextFeedback(button)
  self:HighlightText(button.actionHoverLabel,false)
  button.actionHoverLabel,button.actionHeld=nil,nil
  if button.actionFill then button.actionFill:SetColorTexture(1,1,1,.04) end
  self:HideOwnedTooltip(button)
end

function Manager:BindTextFeedback(button,label,show)
  local function clear() self:ClearTextFeedback(button) end
  button:HookScript("OnEnter",function()
    if not button.IsEnabled or button:IsEnabled() then
      button.actionHoverLabel=label
      paintTextFeedback(self,button)
    end
    if show then (button.actionTooltip or show)(button) end
  end)
  button:HookScript("OnMouseDown",function(_,mouse)
    if mouse~="LeftButton" or not button.actionHoverLabel then return end
    button.actionHeld=true
    paintTextFeedback(self,button)
  end)
  button:HookScript("OnMouseUp",function(_,mouse)
    if mouse~="LeftButton" or not button.actionHeld then return end
    button.actionHeld=nil
    paintTextFeedback(self,button)
  end)
  button:HookScript("OnLeave",clear)
  button:HookScript("OnHide",clear)
  button:HookScript("OnDisable",clear)
end

-- Filters keep their full hit area and selection line fixed while held.
function Manager:BindFilterButton(button,refresh,tooltip)
  local function clear()
    button.hovered,button.pressed=nil,nil
    self:HideOwnedTooltip(button)
    refresh(button)
  end
  button:SetScript("OnEnter",function()
    if button.IsEnabled and not button:IsEnabled() then return end
    button.hovered=true
    refresh(button)
    if tooltip then tooltip(button) end
  end)
  button:SetScript("OnMouseDown",function(_,mouse)
    if mouse~="LeftButton" or button.IsEnabled and not button:IsEnabled() then return end
    button.pressed=true
    refresh(button)
  end)
  button:SetScript("OnMouseUp",function(_,mouse)
    if button.pressed and mouse=="LeftButton" then button.pressed=nil;refresh(button) end
  end)
  button:SetScript("OnLeave",clear)
  button:SetScript("OnHide",clear)
  button:HookScript("OnDisable",clear)
end

function Manager:StyleFilterButton(button,active,hover,r,g,b)
  if button.key=="favorites"then button.icon:SetTexture(ICONS..(active and "favorite-filled" or "favorite")..".tga")end
  button.plate:SetColorTexture(active and r or 1,active and g or 1,active and b or 1,active and .075 or hover and .035 or 0)
  button.indicator:SetColorTexture(r,g,b,active and .8 or 0)
  local alpha=button.pressed and .72 or 1
  if button.icon then
    button.icon:SetVertexColor(active and r or hover and .9 or .58,active and g or hover and .92 or .63,active and b or hover and .96 or .70)
    button.icon:SetAlpha(alpha)
  end
  local label=button:GetFontString()
  if button.counter and self:StyleUnreadTab(button.counter,label) then
    local pulse=button.counter.tabPulse
    if not pulse or not pulse:IsPlaying() then label:SetAlpha(alpha) end
    return
  end
  label:SetAlpha(alpha)
  if active then label:SetTextColor(1,hover and .94 or .88,hover and .8 or .67)
  elseif hover then label:SetTextColor(1,.93,.76)
  else label:SetTextColor(.68,.72,.78) end
end

function Manager:StyleInsetPanel(panel,host)
  if not panel.insetFill then
    panel.insetFill=panel:CreateTexture(nil,"BACKGROUND");panel.insetFill:SetAllPoints()
    panel.insetRule=panel:CreateTexture(nil,"BORDER");panel.insetRule:SetPoint("TOPLEFT");panel.insetRule:SetPoint("BOTTOMLEFT");panel.insetRule:SetWidth(1)
  end
  local color=Core.db.profile.chatBackgroundColor or {r=.035,g=.04,b=.05,a=.5}
  if host and not host:UsesChatAppearance()then local cfg=host:Settings();color=cfg.hubBackgroundColor or color end
  -- Content overlays inherit the root surface; a second fill defeats its fade.
  panel.insetFill:SetColorTexture(color.r,color.g,color.b,0)
  local opacity=host and not host:UsesChatAppearance() and host:Settings().hubBackgroundOpacity or color.a or .5
  panel.insetRule:SetColorTexture(.7,.75,.8,opacity==0 and 0 or .13)
end

-- Give pooled labels vertical bounds even when a font change clears
-- their implicit height. Keep the inset inside the clickable area.
function Manager:LayoutTextActionLabel(button)
  local text=button:GetFontString()
  text:ClearAllPoints()
  text:SetPoint("TOPLEFT",button,"TOPLEFT",3,-1)
  text:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-3,1)
  text:SetJustifyH("CENTER");text:SetJustifyV("MIDDLE")
  text:SetWordWrap(false)
end

local function showTextActionTooltip(button)
  GameTooltip:SetOwner(button,"ANCHOR_TOP")
  GameTooltip:AddLine(button:GetText() or "",1,1,1)
  if button.actionDetail then GameTooltip:AddLine(button.actionDetail,.76,.80,.87) end
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end

-- A button may stay under the pointer while the offered action changes.
-- Compare the final caption and expanded detail, never an intermediate
-- measurement or the last pointer event.
function Manager:SetTextActionLabel(button,text,show,detail)
  if button:GetText()~=text then button:SetText(text) end
  if button.actionLabel==text and button.actionDetail==detail then return end
  button.actionLabel,button.actionDetail=text,detail
  self:RefreshOwnedTooltip(button,show or showTextActionTooltip)
end

-- true adds a selection plate only. The filter mode also delegates state to button:Refresh().
function Manager:CreateTextAction(parent,label,callback,mode)
  local b=CreateFrame("Button",nil,parent);b:SetNormalFontObject("SunderChatDockFont");b:SetText(label)
  b.actionLabel=label
  self:LayoutTextActionLabel(b)
  local plate=b:CreateTexture(nil,"BACKGROUND");plate:SetAllPoints();plate:SetColorTexture(1,1,1,.04)
  if mode then
    b.plate=plate
    b.indicator=b:CreateTexture(nil,"OVERLAY")
    b.indicator:SetPoint("BOTTOMLEFT");b.indicator:SetPoint("BOTTOMRIGHT");b.indicator:SetHeight(1)
  else b.actionFill=plate end
  b:SetScript("OnEnable",function()b:SetAlpha(1)end);b:SetScript("OnDisable",function()b:SetAlpha(.35)end)
  b:SetScript("OnClick",callback)
  b.hoverTone="gold"
  if mode=="filter" then
    self:BindFilterButton(b,function(button)button:Refresh()end,showTextActionTooltip)
  else
    self:BindTextFeedback(b,b:GetFontString(),showTextActionTooltip)
  end
  return b
end

-- One geometry/state owner for Guild and Whispers identities. Adapters provide
-- data and actions only; selection must never restore legacy tab anchors.
function Manager:PersonPriority(favorite,pinned)
  return favorite and (pinned and 0 or 1) or (pinned and 2 or 3)
end
local function memberRowMetrics(self,width)
  local size=self:MemberListSize()
  local detail=self:MemberDetailSize()
  -- A very narrow conversation row needs a separate line for its actions.
  -- Reserve it for the whole list so arrivals never change anyone's position.
  local narrow=width and width<14+size*3.5
  return size+detail+9+(narrow and 18 or 0),size,detail,narrow
end
function Manager:PersonRowHeight(host) return (memberRowMetrics(self,host and host:TabWidth())) end
function Manager:FitPersonName(label,name,width)
  if (_G.canaccessvalue and not canaccessvalue(name)) or (_G.issecretvalue and issecretvalue(name)) or type(name)~="string" then return end
  -- Never split native markup or protected name tokens.
  if name:find("|",1,true) then label:SetText(name)
  else self:FitPlainLabel(label,name:gsub("[\r\n]+"," "),width) end
end

function Manager:SetPersonHover(row,active)
  row.personHovered=active
  self:HighlightText(row.personDetails,active)
end

function Manager:LayoutPersonRow(host,row,options)
  if row.personRowOptions and row.personRowOptions.identity~=options.identity then
    self:SetPersonHover(row,false)
    self:HideOwnedTooltip(row)
  end
  row.personRowOptions=options
  local width=row:GetWidth()
  local height,size,detail,narrow=memberRowMetrics(self,options.unreadCount and width)
  row:SetHeight(height)
  local label=options.label or row:GetFontString()
  if not row.personDetails then row.personDetails=row.details or row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")end
  local secondary=row.personDetails
  if not row.selection then row.selection=row.selectedFill or row:CreateTexture(nil,"BACKGROUND");row.selection:SetAllPoints()end
  if not row.underline then row.underline=row.accent or row:CreateTexture(nil,"OVERLAY")end
  if not row.separator then row.separator=row:CreateTexture(nil,"BORDER")end
  local r,g,b=host:InterfaceAccent()
  -- A horizontal tab may have suppressed its wash. Restore the list target
  -- when that same button becomes a person row again.
  local wash=row:GetHighlightTexture()
  if wash then wash:SetVertexColor(r,g,b,.075) end
  row.selection:SetColorTexture(r,g,b,options.selected and .10 or options.unread and .035 or 0)
  row.underline:ClearAllPoints();row.underline:SetPoint("TOPLEFT",0,-2);row.underline:SetPoint("BOTTOMLEFT",0,2);row.underline:SetWidth(2)
  row.underline:SetColorTexture(r,g,b,.8);row.underline:SetShown(options.selected)
  row.separator:ClearAllPoints();row.separator:SetPoint("BOTTOMLEFT",2,0);row.separator:SetPoint("BOTTOMRIGHT",-2,0);row.separator:SetHeight(1)
  row.separator:SetColorTexture(.7,.75,.8,.065);row.separator:SetShown(options.separator~=false)
  -- On a narrow row reserve the first line for the name and unread badge.
  -- The actions share the second line with any available class detail.
  local compact=width<48+size*4
  -- At intermediate widths use one action column, leaving both lines wider
  -- and unknown names centered. Keep at least 16 units per target and hold
  -- the same positions as counts, metadata and selection change.
  local singleColumn=not compact and height>=32 and width<48+size*6 and options.onFavorite and options.onPin
  local right=2
  for _,entry in ipairs({{"favoriteButton","favorite","onFavorite","favorite"},{"pinControl","pin","onPin","pinned"}})do
    local field,icon,callback,state=unpack(entry)
    local control=row[field]
    if options[callback] and not control then
      control=host:IconButton(row,icon,icon=="pin" and "Pin / unpin this person" or "Favorite / unfavorite this person",function()end);row[field]=control
    end
    if control then
      control.iconOpacity=.58;control:SetFrameLevel(row:GetFrameLevel()+3)
      control:Show();control:SetEnabled(options[callback]~=nil)
      if not control.personIdentityHook then
        control.personIdentityHook=true
        control:HookScript("OnMouseDown",function()control.personPressedIdentity=row.personRowOptions and row.personRowOptions.identity end)
        -- A hidden row may be recycled before mouse-up. Cancel the press
        -- without retaining the old person or treating release as a new click.
        control:HookScript("OnHide",function()
          if control.personPressedIdentity then control.personPressedIdentity=false end
        end)
      end
      control:SetScript("OnClick",function()
        local current=row.personRowOptions;local pressed=control.personPressedIdentity;control.personPressedIdentity=nil
        if current and (pressed==nil or pressed==current.identity) and current[callback]then current[callback]()end
      end)
      control:ClearAllPoints()
      -- Anchoring over the lower pin would cover the star, count and name.
      control.tooltipBeside=not not singleColumn
      local inset=singleColumn and 2 or right
      if compact then
        control:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT",-inset,1)
        control:SetSize(18,narrow and 18 or height-size-3)
      elseif singleColumn then
        local point=icon=="favorite" and "TOPRIGHT" or "BOTTOMRIGHT"
        control:SetPoint(point,row,point,-inset,0)
        control:SetSize(18,math.floor(height/2))
      else
        control:SetPoint("RIGHT",row,"RIGHT",-inset,0)
        control:SetSize(18,height-2)
      end
      control.icon:SetSize(13,13)
      self:SetActionSelected(control,options[state],icon)
      right=inset+18
    end
  end
  local detailWidth=math.max(1,width-(narrow and 2 or right)-9)
  self:HighlightText(secondary,false)
  local shown=self:StylePersonDetail(host,secondary,options.person,detailWidth,detail)
  if shown and row.personHovered then self:HighlightText(secondary,true) end
  local stacked=compact and right>2
  if stacked then right=2 end
  if row.unread then
    local count=options.unreadCount or 0
    local badgeSize=narrow and math.max(8,math.min(detail,math.floor((width-6)/2.2))) or size
    self:ApplyMemberFont(row.unread,badgeSize)
    clearTabPulse(row.unread)
    local badgeWidth=self:UpdateUnreadBadge(row.unread,count,badgeSize,true,options.identity)
    row.unread:ClearAllPoints()
    if narrow then
      if count>0 then secondary:Hide() end
      row.unread:SetPoint("TOPLEFT",row,"TOPLEFT",4,-size-2)
    elseif shown or stacked then
      -- Reserve the count on the first line only. Class and level can use
      -- the entire second line up to the two action buttons.
      row.unread:SetHeight(size)
      row.unread:SetPoint("TOPRIGHT",row,"TOPRIGHT",-right-2,-1)
    else
      row.unread:SetPoint("RIGHT",row,"RIGHT",-right-2,0)
    end
    if count>0 and not narrow then right=right+badgeWidth+5 end
  end
  self:ApplyMemberFont(label,size,not options.label and row)
  -- Native font glyphs sit below their line-box center. Raise the identity block
  -- two pixels so the separator has balanced visible breathing room.
  local nameWidth=math.max(1,width-right-9)
  local action=options.nameAction
  if action then nameWidth=math.max(1,nameWidth-action:GetWidth()-2) end
  label:ClearAllPoints();label:SetPoint("TOPLEFT",row,"TOPLEFT",4,0);label:SetSize(nameWidth,size+2)
  label:SetJustifyH("LEFT");label:SetJustifyV("MIDDLE");label:SetWordWrap(false)
  self:FitPersonName(label,options.displayName,nameWidth)
  if action then
    local used=math.min(nameWidth,self:TextWidth(label,options.displayName or "",size))
    action:ClearAllPoints()
    action:SetPoint("LEFT",label,"LEFT",used+2,0)
    action:Show()
  end
  secondary:ClearAllPoints();secondary:SetPoint("TOPLEFT",label,"BOTTOMLEFT",0,-1);secondary:SetSize(detailWidth,detail+2)
  if not shown and not stacked then label:ClearAllPoints();label:SetPoint("LEFT",row,"LEFT",4,2)end
end

function Manager:RegisterChatRoom(id,controller)
  self.chatRooms=self.chatRooms or {};self.chatRooms[id]=controller
end
function Manager:GetChatRoom(frame)
  for _,controller in pairs(self.chatRooms or {})do if controller.IsRoom and controller:IsRoom(frame)then return controller end end
end

function Manager:CreateEmptyConversation(parent,copy,options)
  options=options or {}
  local label=parent:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  label:SetJustifyH("CENTER");label:SetJustifyV("MIDDLE")
  label:SetPoint("CENTER",0,options.icon==false and 0 or -12);label:SetText(copy);label:SetTextColor(.65,.68,.72)
  local icon=parent:CreateTexture(nil,"ARTWORK");icon:SetSize(24,24);icon:SetPoint("BOTTOM",label,"TOP",0,7)
  icon:SetTexture(ICONS.."inbox.tga");icon:SetVertexColor(.84,.66,.38,.55);icon:SetShown(options.icon~=false)
  return label,icon
end


-- Shared player actions: resolve only existing unit tokens, never target a player
-- or issue background inspection requests. Revalidate identity/range on click.
function Manager:ResolveInspectUnit(name,expectedGUID)
  if type(name)~="string" or (_G.canaccessvalue and not canaccessvalue(name)) or name:find("|K",1,true)then return end
  local tokens={"player","target","focus","mouseover"}
  for i=1,4 do tokens[#tokens+1]="party"..i end
  for i=1,40 do tokens[#tokens+1]="raid"..i end
  for _,unit in ipairs(tokens)do
    local full=GetUnitName and GetUnitName(unit,true) or UnitName and UnitName(unit)
    if type(full)=="string" and (not _G.canaccessvalue or canaccessvalue(full)) and full:lower()==name:lower()then
      local guid=expectedGUID and UnitGUID and UnitGUID(unit)
      local matches=not expectedGUID or expectedGUID~="" and (not _G.canaccessvalue or canaccessvalue(guid)) and guid==expectedGUID
      if matches
        and InspectUnit and CanInspect and CanInspect(unit) and (not UnitIsConnected or UnitIsConnected(unit))
        and (not CheckInteractDistance or CheckInteractDistance(unit,1)) then return unit end
    end
  end
end
function Manager:AddInspectAction(menu,name,eligible,expectedGUID)
  if type(name)~="string" or (_G.canaccessvalue and not canaccessvalue(name)) or name:find("|K",1,true)then return end
  local button=menu:CreateButton(L("Inspect"),function()
    if eligible and not eligible() then return end
    local unit=self:ResolveInspectUnit(name,expectedGUID)
    if unit and not (InCombatLockdown and InCombatLockdown())then InspectUnit(unit)
    else Core:GetModule("Config"):Print(L("Inspect requires an available nearby player outside combat."))end
  end)
  if button and button.SetEnabled then
    button:SetEnabled(not (InCombatLockdown and InCombatLockdown()) and (not eligible or eligible()) and self:ResolveInspectUnit(name,expectedGUID)~=nil)
  end
end
-- Names use a saved class token when present, then current known character metadata.
-- Unknown names retain the caller's neutral color.
function Manager:PersonClass(name,person)
  local token=person and (person.classFile or person.classToken)
  if (not _G.canaccessvalue or canaccessvalue(token)) and type(token)=="string" and token~="" then return token end
  local whispers=Core:GetModule("Whispers",true)
  local known=whispers and whispers.PersonDetails and whispers:PersonDetails(name)
  return known and (known.classFile or known.classToken)
end
function Manager:PersonColor(name,person)
  local token=self:PersonClass(name,person)
  return token and ((_G.CUSTOM_CLASS_COLORS or _G.RAID_CLASS_COLORS or {})[token])
end
function Manager:FormatPersonName(name,person,fallback)
  if type(name)~="string" or (_G.canaccessvalue and not canaccessvalue(name)) then return "" end
  local color=self:PersonColor(name,person) or fallback
  if not color then return name end
  return string.format("|cff%02x%02x%02x%s|r",
    math.floor(color.r*255+.5),math.floor(color.g*255+.5),math.floor(color.b*255+.5),name)
end
function Manager:RememberSender(name,guid)
  if type(name)~="string" or (_G.canaccessvalue and (not canaccessvalue(name) or not canaccessvalue(guid))) then return end
  local whispers=Core:GetModule("Whispers",true)
  if type(guid)=="string" and guid~="" and GetPlayerInfoByGUID and whispers and whispers.RememberPersonDetails then
    local ok,class,token=pcall(GetPlayerInfoByGUID,guid)
    if ok and (not canaccessvalue or canaccessvalue(class) and canaccessvalue(token)) and type(token)=="string" then
      whispers:RememberPersonDetails(name,{class=class,classFile=token})
    end
  end
  return self:PersonClass(name)
end
function Manager:StylePersonName(label,r,g,b,online)
  label:SetTextColor(r,g,b,online==false and .45 or 1)
end

-- One keyboard router for native conversations and read-only transcripts.
-- Text entry always owns its keys; hidden views cannot retain keyboard control.
function Manager:KeyboardTranscript(fallback)
  local target
  for candidate in pairs(self.keyboardViews or {})do
    if candidate:IsVisible() and candidate:IsMouseOver() and (not target or candidate:GetFrameLevel()>target:GetFrameLevel())then target=candidate end
  end
  target=target or (self.keyboardTranscript and self.keyboardTranscript:IsVisible() and self.keyboardTranscript) or fallback
  if not target then
    local ui=Core:GetModule("UIManager",true)
    target=ui and ui.GetSlidingMessageFrame and ui:GetSlidingMessageFrame(_G.SELECTED_CHAT_FRAME or _G.ChatFrame1)
  end
  return target and target:IsVisible() and target or nil
end
function Manager:PageActiveTranscript(direction,fallback)
  if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return false end
  local target=self:KeyboardTranscript(fallback)
  local page=target and self.keyboardViews and self.keyboardViews[target]
  if not page then return false end
  self:AcknowledgeChatOpacity(target)
  self.keyboardTranscript=target;page(direction);return true
end
function Manager:RegisterTranscriptKeys(view,page)
  self.keyboardViews=self.keyboardViews or setmetatable({}, {__mode="k"})
  self.keyboardViews[view]=page
  if self.keyboardDriver then return end
  local driver=CreateFrame("Frame",nil,UIParent)
  self.keyboardDriver=driver
  driver:SetAllPoints(UIParent);driver:SetFrameStrata("FULLSCREEN_DIALOG");driver:EnableMouse(false)
  -- A consumed shortcut leaves propagation off until the next key. Park the
  -- plain listener during lockdown so it can never hold gameplay bindings.
  local function syncKeyboard()
    if InCombatLockdown() then driver:Hide();return end
    driver:SetPropagateKeyboardInput(true)
    driver:EnableKeyboard(true)
    driver:Show()
  end
  driver:RegisterEvent("PLAYER_REGEN_DISABLED")
  driver:RegisterEvent("PLAYER_REGEN_ENABLED")
  driver:SetScript("OnEvent",syncKeyboard)
  syncKeyboard()
  driver:SetScript("OnKeyDown",function(frame,key)
    if InCombatLockdown() then return end
    frame:SetPropagateKeyboardInput(true)
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
    if key~="PAGEUP" and key~="PAGEDOWN" and not (key=="F" and IsControlKeyDown()) then return end
    local target=self:KeyboardTranscript()
    if not target then return end
    if key=="PAGEUP" or key=="PAGEDOWN" then
      frame:SetPropagateKeyboardInput(false)
      self:PageActiveTranscript(key=="PAGEUP" and -1 or 1,target)
    elseif key=="F" and IsControlKeyDown() then
      frame:SetPropagateKeyboardInput(false)
      Core:GetModule("ChatCopy"):ShowAllSearch()
    end
  end)
end
