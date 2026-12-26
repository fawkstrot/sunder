local Core=unpack(select(2,...))
local L=Core.Translate or string.format
local G=Core:GetModule("GuildChat")
local wm=Core.Components.WindowManager
local routes={"Chat","Overview","Members","Activity"}

function G:SelectGuildTab(tab)
  if tab=="chat" then
    if self.infoMode then self:CloseGuildInfo() else self:SelectInput() end
    return
  end
  -- Back keeps the held visit and card position. An explicit tap on a lit
  -- Activity tab goes straight to the new changes, even from a member card.
  if tab=="activity" and self.guildVisit and self.completeRoster and self:HasGuildChanges() then
    self:EndGuildVisit(false)
    self:ShowGuildInfo(tab)
    return
  end
  if self.infoMode=="guild" then
    if self.infoTab~=tab then self:SetGuildDashboardTab(tab) end
  elseif self.directoryAnchor and self.directoryAnchor.tab==tab then
    self:ReturnToMembers()
  else
    if self.directoryAnchor and self.directoryAnchor.tab=="activity" and self.EndGuildVisit then self:EndGuildVisit(false) end
    self.infoExpandedMOTD=nil
    self:ShowGuildInfo(tab)
  end
end

local function style(button)
  wm:StyleFilterButton(button,button.selected,button.hovered,Core:GetModule("Whispers"):InterfaceAccent())
end

local function createBar(self)
  local bar=CreateFrame("Frame",nil,self.room.hubContent)
  self.guildNavigation,self.guildTabs=bar,{}
  local rule=bar:CreateTexture(nil,"BORDER")
  rule:SetPoint("BOTTOMLEFT");rule:SetPoint("BOTTOMRIGHT");rule:SetHeight(1)
  rule:SetColorTexture(.64,.69,.76,.14)
  for _,name in ipairs(routes) do
    local key=name:lower()
    local b=CreateFrame("Button",nil,bar)
    self.guildTabs[key]=b
    b.key=key
    wm:BindTitleButtonFont(b)
    b:SetText(L(name))
    b.plate=b:CreateTexture(nil,"BACKGROUND");b.plate:SetAllPoints()
    b.indicator=b:CreateTexture(nil,"OVERLAY")
    b.indicator:SetPoint("BOTTOMLEFT");b.indicator:SetPoint("BOTTOMRIGHT");b.indicator:SetHeight(1)
    if key=="chat" then
      b.counter=b:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
      b.counter:SetJustifyH("CENTER")
      b.measure=b:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
      b.measure:SetText("99+");b.measure:Hide()
    elseif key=="activity" then
      b.dot=b:CreateTexture(nil,"ARTWORK")
      b.dot:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\unread.tga")
      b.dot:SetVertexColor(1,.77,.32)
      b.dot:SetSize(12,12)
    end
    b:SetScript("OnClick",function()self:SelectGuildTab(key)end)
    wm:BindFilterButton(b,style)
  end
end

function G:RefreshGuildNavigation()
  local tabs=self.guildTabs
  if not tabs then return end
  local active=self.directoryAnchor and self.directoryAnchor.tab or self.infoMode=="guild" and self.infoTab or "chat"
  local count=self.unread or 0
  local counter=tabs.chat.counter
  wm:StyleUnreadText(counter,count)
  counter:SetShown(count>0)
  tabs.activity.dot:SetShown(self.HasGuildChanges and self:HasGuildChanges() or false)
  local size=self.guildNavigation.labelSize
  if not size then return end
  for key,button in pairs(tabs) do
    button.selected=active==key
    local label=button:GetFontString()
    wm:LayoutTextActionLabel(button)
    local tail=button.counter or button.dot
    if tail and tail:IsShown() then
      if button.counter then
        counter:SetSize(wm:TextWidth(counter,counter:GetText(),size)+1,size+3)
      end
      local gap=tail:GetWidth()+4
      local width=math.min(button:GetWidth()-gap,wm:TextWidth(label,button:GetText(),size)+1)
      local left=(button:GetWidth()-gap-width)/2
      label:ClearAllPoints()
      label:SetPoint("TOPLEFT",button,"TOPLEFT",left,-1)
      label:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-left-gap,1)
      tail:ClearAllPoints();tail:SetPoint("LEFT",label,"RIGHT",4,0)
    end
    style(button)
  end
end

-- Size for the largest indicators once per layout. Only the affected label
-- recenters on arrival, even if another tab is hovered or held down.
local function fitTitles(self)
  local title=wm:WindowTitleSize()
  local size=title
  local fonts=Core:GetModule("Fonts")
  for _,b in pairs(self.guildTabs) do
    local label=b:GetFontString()
    wm:ApplyWindowTitle(label)
    local width=wm:TextWidth(label,b:GetText(),title)
    local available=b:GetWidth()-6
    if b.measure then
      wm:ApplyWindowTitle(b.measure)
      width=width+wm:TextWidth(b.measure,b.measure:GetText(),title)
      available=available-4
    elseif b.dot then available=available-b.dot:GetWidth()-4 end
    if width>available then size=math.min(size,math.max(11,math.floor(title*available/width))) end
  end
  for _,b in pairs(self.guildTabs) do
    local font=fonts:ApplyLabel(b:GetFontString(),size,"windowTitleFont")
    if font then wm:BindButtonFont(b,font) end
    if b.counter then
      fonts:ApplyLabel(b.counter,size,"windowTitleFont")
      b.counter:SetWordWrap(false)
    end
  end
  self.guildNavigation.labelSize=size
end

function G:RoomSurfaceLayout()
  return self.room:RoomSidebarWidth(),self.guildNavigation and self.guildNavigation:GetHeight() or 0
end

function G:GuildNavigationHeight()return math.max(26,wm:WindowTitleSize()+6) end

function G:LayoutGuildNavigation(width,top)
  if not self.guildNavigation then createBar(self) end
  local bar=self.guildNavigation
  local height=self:GuildNavigationHeight()
  bar:SetFrameLevel(self.room.hubContent:GetFrameLevel()+12)
  bar:ClearAllPoints();bar:SetPoint("TOPLEFT",0,-top);bar:SetSize(width,height)
  for index,name in ipairs(routes) do
    local button=self.guildTabs[name:lower()]
    local left=math.floor(width*(index-1)/#routes)
    button:ClearAllPoints();button:SetPoint("TOPLEFT",left,0)
    button:SetSize(math.floor(width*index/#routes)-left,height)
  end
  fitTitles(self)
  self:RefreshGuildNavigation()
  return height
end
