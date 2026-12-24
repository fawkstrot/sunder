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
  local size=tonumber(Core.db.profile.messageFontSize) or 13
  local font=Core:GetModule("Fonts"):ApplyLabel(label,size,"messageFont")
  if button then wm:BindButtonFont(button,font)end
  return size
end

function G:GuildCountText()
  local online=self.onlineCount or 0
  return L("%d Online · %d Offline",online,math.max(0,(self.totalCount or 0)-online))
end

function G:LayoutGuildCount(available,size)
  local title,count=self.guildLabel,self.countLabel
  title:SetText(L("Members"));count:SetText(tostring(self.onlineCount or 0))
  local titleWidth=wm:TextWidth(title,title:GetText(),size)
  local countWidth=wm:TextWidth(count,count:GetText(),size)
  title:SetWidth(titleWidth);title:SetShown(titleWidth+4+14+countWidth<=available)
  count:SetWidth(countWidth);count:SetJustifyH("RIGHT");count:Show()
  self.countHelp:SetSize(countWidth+14,size+4);self.countHelp:Show()
end

local function paintBook(button)
  if button.hovered then button.icon:SetVertexColor(1,.87,.52)
  else button.icon:SetVertexColor(.89,.68,.34)end
end

local function captionLink(parent,label,action)
  local button=wm:CreateTextAction(parent,L(label),action,true)
  button.plate:Hide();button.indicator:Hide()
  button:GetFontString():SetTextColor(.95,.78,.46)
  return button
end

function G:CreateGuildCaption()
  local help=CreateFrame("Button",nil,self.panel)
  self.countHelp=help
  help:SetPoint("RIGHT",self.countLabel,"RIGHT")
  help:SetScript("OnEnter",function()
    GameTooltip:SetOwner(help,"ANCHOR_TOP");GameTooltip:AddLine(self:GuildCountText(),1,1,1)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end)
  help:SetScript("OnLeave",function()GameTooltip:Hide()end)
  local light=help:CreateTexture(nil,"ARTWORK")
  self.countLight=light
  light:SetTexture("Interface\\FriendsFrame\\StatusIcon-Online")
  light:SetSize(12,12);light:SetPoint("LEFT")

  local caption=self.captionHelp
  local function overview()self:ShowGuildInfo()end
  local book=wm:CreateAction(caption,"guild-book","Guild info",overview)
  self.guildBook=book
  book:SetSize(24,24);book.icon:SetSize(12,12)
  book.plate:Hide();book:GetHighlightTexture():SetVertexColor(1,1,1,0)
  for _,event in ipairs({"OnEnter","OnLeave","OnHide"})do book:HookScript(event,paintBook)end
  paintBook(book)
  self.guildMore=captionLink(caption,"More",overview)
  local first=captionLink(caption,"First new",function(button)
    local receipt=button.pressedReceipt
    button.pressedReceipt=nil
    if button.renderer then button.renderer:JumpToFirstNew(receipt)end
  end)
  self.firstNewButton=first
  first:Hide()
  first:SetScript("OnMouseDown",function(button)button.pressedReceipt=button.renderer:FirstNewReceipt()end)
  first:SetScript("OnHide",function(button)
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
  local available=self.captionWidth-28-(first:IsShown() and first:GetWidth()+4 or 0)
  title:SetShown(available>0)
  title:SetWidth(math.max(1,available))
  self.fitGuildCaption(title,self.captionName,available,wm:WindowTitleSize())
  local measured=wm:TextWidth(title,title:GetText(),wm:WindowTitleSize())
  title:SetWidth(math.max(1,math.min(available,measured)))
end

local function sizeLink(button,size)
  local label=button:GetFontString()
  button:SetSize(wm:TextWidth(label,button:GetText(),size)+10,math.max(20,size+4))
end

function G:LayoutGuildCaption(renderer,covered,left,header,width,pad,name,fit)
  local first,book,more=self.firstNewButton,self.guildBook,self.guildMore
  local title,detail,help=self.conversationLabel,self.motdLabel,self.captionHelp
  first.renderer=renderer
  if renderer and renderer.SetGuildReadingCovered then renderer:SetGuildReadingCovered(covered,self.currentGuild,first)
  else first:Hide()end
  help:SetShown(not covered);title:SetShown(not covered)
  if covered then detail:Hide();return 0 end

  local available=math.max(1,width-2*pad)
  local titleHeight=math.max(24,wm:WindowTitleSize()+4)
  help:ClearAllPoints();help:SetPoint("TOPLEFT",self.room.hubContent,"TOPLEFT",left,-header)
  book:ClearAllPoints();book:SetPoint("LEFT",title,"RIGHT",4,0)
  first:ClearAllPoints();first:SetPoint("RIGHT",help,"TOPRIGHT",-pad,-pad-titleHeight/2)
  wm:ApplyWindowTitle(title)
  title:ClearAllPoints();title:SetPoint("TOPLEFT",self.room.hubContent,"TOPLEFT",left+pad,-header-pad)
  title:SetHeight(titleHeight);title:SetTextColor(.88,.84,.76)
  wm:ApplyWindowTitle(first:GetFontString());wm:BindTitleButtonFont(first)
  sizeLink(first,wm:WindowTitleSize())
  self.captionName,self.captionWidth,self.fitGuildCaption=name,available,fit
  self:FitGuildTitle()

  local message=self:GuildAnnouncement():gsub("\r\n?","\n"):gsub("|","||")
  local size=self:StyleGuildText(detail)
  local height=pad+titleHeight
  detail:ClearAllPoints();detail:SetPoint("TOPLEFT",title,"BOTTOMLEFT",0,-3)
  detail:SetWordWrap(true);detail:SetJustifyV("TOP");detail:SetTextColor(.79,.81,.85)
  if detail.SetNonSpaceWrap then detail:SetNonSpaceWrap(true)end
  detail:SetWidth(available);detail:SetHeight(0);detail:SetMaxLines(0)
  detail:SetText(message);detail:SetShown(message~="")
  if message~="" then
    local lineHeight=math.max(size+4,math.ceil(size*1.24))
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
    height=height+3+linesHeight+5
  else more:Hide()end
  self.captionRule:ClearAllPoints()
  self.captionRule:SetPoint("BOTTOMLEFT",help,"BOTTOMLEFT",pad,0)
  self.captionRule:SetPoint("BOTTOMRIGHT",help,"BOTTOMRIGHT",-pad,0)
  help:SetSize(math.max(1,width),height)
  return height
end
