local Core, Constants = unpack(select(2,...))
local active = {}
local height = 118

-- Both settings hosts use the same inert, synthetic sample. No chat slots,
-- editor, transcript or contact identity are needed to render it.
local function refresh(self)
  local manager = Core.Components.WindowManager
  local profile = Core.db.profile
  local top = manager:HeaderHeight()
  local inset = manager:BodyPadding()
  local width = self:GetWidth()
  local memberSize = manager:MemberListSize()
  -- Leave room for the transcript in compact settings hosts.
  local sidebar = width >= 240 and manager:SidebarWidth(width, 3*memberSize + 2*inset, 72, 160, 120) or 0
  manager:ApplySurface(self, {sidebarWidth=sidebar})

  local mark, chrome = self.hubMark, self.hubChrome
  local size = manager:TitleIconSize()
  chrome:SetHeight(top)
  mark:SetSize(size, size)
  mark:SetShown(profile.chatTitleIcons ~= false)
  manager:StyleTitleIcon(mark, false)
  local left, right = manager:LayoutTitleLead(chrome, nil, mark)
  manager:LayoutRoomTitle(self, left, right)
  self.title:SetTextColor(self:InterfaceAccent())
  manager:UpdateRoomTitle(self, self.title:GetText() or "")

  -- A FontString can keep the size copied from its original FontObject.
  -- Use the font owner's size-specific families even when the widget is pooled.
  local fonts = Core:GetModule("Fonts")
  manager:ApplyMemberFont(self.member)
  fonts:ApplyLabel(self.incoming, profile.messageFontSize, "messageFont")
  fonts:ApplyLabel(self.outgoing, profile.messageFontSize, "messageFont")
  self.incoming:SetTextColor(1,1,1)

  local r,g,b = Core:GetModule("TextProcessing"):WhisperReplyStyle(self, nil, true)
  self.outgoing:SetTextColor(r or 1, g or 1, b or 1)
  local available = height - top
  local line = math.min(available/2, math.ceil(profile.messageFontSize*1.2))
  local gap = math.min(available - 2*line, profile.messageLeading + 2*line*profile.messageLinePadding)
  local start = top + math.min(inset + gap/2, (available - 2*line - gap)/2)
  self.member:SetShown(sidebar > 0)
  if sidebar > 0 then
    local memberHeight = math.ceil(memberSize*1.2)
    self.member:ClearAllPoints()
    self.member:SetPoint("TOPLEFT", self, "TOPLEFT", inset, -math.min(start, height-memberHeight))
    self.member:SetSize(math.max(1, sidebar-2*inset), memberHeight)
  end
  for i, label in ipairs({self.incoming, self.outgoing}) do
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", self, "TOPLEFT", sidebar+inset, -start - (i-1)*(line+gap))
    label:SetSize(math.max(1, width-sidebar-2*inset), line)
  end
end

local function deactivate(self)
  active[self] = nil
end

local keys = {
  windowTitleFont=true, windowTitleFontSize=true, memberListFont=true, memberListFontSize=true,
  messageFont=true,
  font=true, messageFontSize=true, messageLeading=true, messageLinePadding=true,
  tabFontSize=true, bodyPadding=true, backgroundFade=true, windowFrameStyle=true,
  chatHeaderStyle=true, textLeftPadding=true, chatSelectionIndicator=true,
  chatTitleIcons=true, chatTitleIconSize=true, chatTitleIconGap=true, chatTitleIconOpacity=true,
  tabHighlightTextColor=true, headerBackgroundColor=true, chatBackgroundColor=true, whispers=true,
}
local listening
local function activate(self)
  if not listening then
    Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG, function(key)
      if keys[key] then
        for view in pairs(active) do view:Refresh() end
      end
    end)
    listening = true
  end
  active[self] = true
  self:Refresh()
end

function Core.Components.CreateChatAppearancePreview(parent)
  local frame = CreateFrame("Frame", nil, parent)
  if not frame.CreateFontString or not frame.GetHeight then return end
  frame.sunderChatAppearancePreview = true
  frame.Refresh = refresh
  frame:SetHeight(height)
  if frame.SetClipsChildren then frame:SetClipsChildren(true) end
  local function sample(text, font, owner)
    local label = (owner or frame):CreateFontString(nil, "OVERLAY")
    label:SetFontObject(font or "SunderMessageFont")
    label:SetJustifyH("LEFT")
    label:SetJustifyV("MIDDLE")
    label:SetWordWrap(false)
    label:SetText(text)
    return label
  end
  -- Supply just the room title regions, without any buttons or unread state.
  local chrome = CreateFrame("Frame", nil, frame)
  chrome:SetPoint("TOPLEFT")
  chrome:SetPoint("TOPRIGHT")
  chrome:SetFrameLevel(frame:GetFrameLevel() + 3)
  frame.hub, frame.hubChrome = frame, chrome
  frame.hubMark = chrome:CreateTexture(nil, "ARTWORK")
  frame.hubMark:SetTexture(Core.Components.WindowManager.CHAT_TITLE_TEXTURE)
  frame.title = sample(Core:Localize("Chat preview"), "SunderWindowTitleFont", chrome)
  frame.hubTitle = frame.title
  function frame:InterfaceAccent()
    local accent = Core:GetThemeColor("tabHighlightTextColor")
    return accent.r, accent.g, accent.b
  end
  frame.member = sample("Mira")
  frame.incoming = sample(Core:Localize("Mira: Ready to go?"))
  frame.outgoing = sample(Core:Localize("You: Meet you at the gate."))
  frame:SetScript("OnShow", activate)
  frame:SetScript("OnHide", deactivate)
  frame:SetScript("OnSizeChanged", refresh)
  if frame:IsVisible() then activate(frame) end
  return frame
end

local gui = Core.Libs.AceGUI
if gui and gui.RegisterWidgetType then
  gui:RegisterWidgetType("SunderChatPreview", function()
    local frame = Core.Components.CreateChatAppearancePreview(UIParent)
    local widget = {type="SunderChatPreview", frame=frame}
    function widget:OnAcquire() frame:Refresh() end
    function widget:OnRelease() frame:Hide() end
    function widget:SetText(name) Core.Components.WindowManager:UpdateRoomTitle(frame, name or "") end
    -- AceConfigDialog sets the description font after SetText. Retain chat typography.
    function widget:SetFontObject() end
    function widget:OnWidthSet() frame:Refresh() end
    return gui:RegisterAsWidget(widget)
  end, 1)
end
