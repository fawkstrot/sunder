local Core=unpack(select(2,...))
local L=Core.Translate or string.format
local G=Core:GetModule("GuildChat")
local wm=Core.Components.WindowManager

function G:GuildAnnouncement()
  local read=GetGuildRosterMOTD or C_GuildInfo and C_GuildInfo.GetMOTD
  if not read then return "" end
  local value=read()
  if _G.canaccessvalue and not canaccessvalue(value) or _G.issecretvalue and issecretvalue(value) then return "" end
  return type(value)=="string" and not value:find("|K",1,true) and value:find("%S") and value or ""
end

function G:StyleGuildText(label,button)
  return wm:ApplyMessageFont(label,button)
end

function G:GuildCountText()return self:PresenceCountText()end

local function captionLink(parent,label,action)
  local button=wm:CreateTextAction(parent,L(label),action,true)
  button.hoverTone="ivory"
  button.plate:Hide();button.indicator:Hide()
  button:GetFontString():SetTextColor(.95,.78,.46)
  return button
end

function G:CreateGuildCaption()
  local caption=self.captionHelp
  self.guildMore=captionLink(caption,"More",function()
    self.infoExpandedMOTD=true
    self:ShowGuildInfo("overview")
  end)
  local first=captionLink(caption,"First new",function(button)
    local receipt=button.pressedReceipt
    button.pressedReceipt=nil
    if button.renderer then button.renderer:JumpToFirstNew(receipt)end
  end)
  self.firstNewButton=first
  first:Hide()
  first:HookScript("OnMouseDown",function(button,mouse)
    if mouse=="LeftButton" and button.renderer then button.pressedReceipt=button.renderer:FirstNewReceipt()end
  end)
  first:HookScript("OnHide",function(button)
    button.pressedReceipt=nil
    if not self.layingOut and caption:IsVisible() then self:FitGuildTitle()end
  end)
  first:SetScript("OnShow",function()
    if not self.layingOut then self:FitGuildTitle()end
  end)
  local rule=caption:CreateTexture(nil,"ARTWORK")
  self.captionRule=rule
  rule:SetColorTexture(.72,.48,.24,.48);rule:SetHeight(1)
end

function G:FitGuildTitle()
  local first,title=self.firstNewButton,self.conversationLabel
  if not self.captionName then return end
  local available=self.captionWidth-(first:IsShown() and first:GetWidth()+4 or 0)
  local pad=self.captionPadding
  title:SetShown(available>0)
  title:SetWidth(math.max(1,available))
  self.fitGuildCaption(title,self.captionName,available,self.captionNameSize)
  local visible=title:GetText() or ""
  local measured=wm:TextWidth(title,visible,self.captionNameSize)
  -- Never shorten the guild name just to display the tabard.
  local full=visible==self.captionName:gsub("|","||")
  local offset=self:LayoutGuildTabard(self.captionHelp,full and available or 0,pad,pad,title:GetHeight(),measured)
  available=available-offset
  title:ClearAllPoints();title:SetPoint("TOPLEFT",self.captionHelp,"TOPLEFT",pad+offset,-pad)
  title:SetWidth(math.max(1,math.min(available,measured)))
end

local function sizeLink(button,size)
  local label=button:GetFontString()
  button:SetSize(wm:TextWidth(label,button:GetText(),size)+10,math.max(20,size+4))
end

local TITLE_HEIGHT,ANNOUNCEMENT_GAP,RULE_GAP=24,3,5
local function announcementLineHeight(size)
  return math.max(size+4,math.ceil(size*1.24))
end
function G:GuildCaptionLimit(size,pad)
  return pad+TITLE_HEIGHT+ANNOUNCEMENT_GAP+2*announcementLineHeight(size)+RULE_GAP
end

function G:LayoutGuildCaption(renderer,covered,left,header,width,pad,name,fit)
  local first,more=self.firstNewButton,self.guildMore
  local title,detail,help=self.conversationLabel,self.motdLabel,self.captionHelp
  first.renderer=renderer
  if renderer and renderer.SetGuildReadingCovered then renderer:SetGuildReadingCovered(covered,self.currentGuild,first)
  else first:Hide()end
  help:SetShown(not covered);title:SetShown(not covered)
  if covered then detail:Hide();return 0 end

  local available=math.max(1,width-2*pad)
  self.captionNameSize=wm:ApplyGuildName(title)
  local titleHeight=math.max(TITLE_HEIGHT,self.captionNameSize+4)
  help:ClearAllPoints();help:SetPoint("TOPLEFT",self.room.hubContent,"TOPLEFT",left,-header)
  first:ClearAllPoints();first:SetPoint("RIGHT",help,"TOPRIGHT",-pad,-pad-titleHeight/2)
  title:SetHeight(titleHeight)
  wm:ApplyWindowTitle(first:GetFontString());wm:BindTitleButtonFont(first)
  sizeLink(first,wm:WindowTitleSize())
  self.captionName,self.captionWidth,self.captionPadding,self.fitGuildCaption=name,available,pad,fit
  self:FitGuildTitle()

  local message=self:GuildAnnouncement():gsub("\r\n?","\n"):gsub("|","||")
  local size=self:StyleGuildText(detail)
  local height=pad+titleHeight
  detail:ClearAllPoints();detail:SetPoint("TOPLEFT",help,"TOPLEFT",pad,-titleHeight-pad-ANNOUNCEMENT_GAP)
  detail:SetWordWrap(true);detail:SetJustifyV("TOP");detail:SetTextColor(.79,.81,.85)
  if detail.SetNonSpaceWrap then detail:SetNonSpaceWrap(true)end
  detail:SetWidth(available);detail:SetHeight(0);detail:SetMaxLines(0)
  detail:SetText(message);detail:SetShown(message~="")
  if message~="" then
    local lineHeight=announcementLineHeight(size)
    local limit=2*lineHeight
    local measured=detail:GetStringHeight()
    local lines=detail.GetNumLines and detail:GetNumLines()
    detail:SetMaxLines(2)
    local clipped=lines and lines>2 or (not lines and measured>limit) or message:find("\n[^\n]*\n")
    more:SetShown(not not clipped)
    if clipped then
      self:StyleGuildText(more:GetFontString(),more);sizeLink(more,size)
      more:ClearAllPoints();more:SetPoint("BOTTOMRIGHT",help,"BOTTOMRIGHT",-pad,3)
      detail:SetWidth(math.max(1,available-more:GetWidth()-4))
    end
    local linesHeight=(clipped or lines==2) and limit or math.min(limit,math.max(lineHeight,measured))
    detail:SetHeight(linesHeight)
    height=height+ANNOUNCEMENT_GAP+linesHeight+RULE_GAP
  else more:Hide()end
  self.captionRule:ClearAllPoints()
  self.captionRule:SetPoint("BOTTOMLEFT",help,"BOTTOMLEFT",pad,0)
  self.captionRule:SetPoint("BOTTOMRIGHT",help,"BOTTOMRIGHT",-pad,0)
  help:SetSize(math.max(1,width),height)
  return height
end
