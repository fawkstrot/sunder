-- The identity and directory shortcuts stay above the scrolling charts.
local Core=unpack(select(2,...))
local G=Core:GetModule("GuildChat")
local wm=Core.Components.WindowManager
local scopes={"online","offline","all"}

local function accessible(value)
  return (not canaccessvalue or canaccessvalue(value)) and (not issecretvalue or not issecretvalue(value))
end
local function place(region,x,y,w,h)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT",x,-y)
  region:SetSize(math.max(1,w),math.max(1,h))
end

local function makeTotal(summary,index,label)
  local b
  b=G.CreateGuildFilterButton(summary,label,function()
    local held=b.heldRevision
    b.heldRevision=nil
    if held and held~=summary.revision or not b:IsVisible() or G.infoMode~="guild" or G.infoTab~="overview"
      or summary.guild~=G.currentGuild or summary.roster~=G.members then return end
    G:OpenGuildDirectory(nil,nil,scopes[index])
  end)
  b:GetFontString():Hide()
  b.value=b:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
  b.caption=b:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
  b.caption:SetText(label)
  b.onlineValue=index==1
  b.tip=label
  if index>1 then
    b.rule=b:CreateTexture(nil,"BORDER")
    b.rule:SetWidth(1);b.rule:SetPoint("LEFT")
  end
  b:HookScript("OnMouseDown",function(_,mouse)
    if mouse=="LeftButton" then b.heldRevision=summary.revision end
  end)
  return b
end

local function createSummary(p)
  local s=CreateFrame("Frame",nil,p)
  s.wash=s:CreateTexture(nil,"BACKGROUND");s.wash:SetAllPoints()
  s.rule=s:CreateTexture(nil,"BORDER");s.rule:SetHeight(1)
  s.rule:SetPoint("BOTTOMLEFT");s.rule:SetPoint("BOTTOMRIGHT")
  s.banner=s:CreateTexture(nil,"BORDER")
  s.banner:SetColorTexture(.33,.09,.045,.86)
  s.keep=s:CreateTexture(nil,"ARTWORK")
  s.keep:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\guild.tga")
  s.stats={}
  for i,label in ipairs({"Online","Offline","Members"})do s.stats[i]=makeTotal(s,i,label)end
  s.revision=0
  s:SetScript("OnHide",function()
    s.revision=s.revision+1
    if s:IsShown() then return end -- Only an ancestor hid. Keep the controls ready on return.
    s.roster=nil
    for _,b in ipairs(s.stats)do b:Hide()end
  end)
  p.guildRank=p:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
  p.guildRank:SetJustifyH("LEFT");p.guildRank:SetTextColor(.68,.72,.78)
  p.summary=s
  return s
end

-- Only the spacious Overview gets a display heading. The compact strip
-- and the regular Chat caption continue to use the normal title metrics.
function G:LayoutGuildIdentity(p,width,pad,inset)
  local s=p.summary or createSummary(p)
  local available=math.max(1,width-2*pad)
  local wide=p:GetHeight()>=240 and available>=520
  local nameSize=wm:ApplyGuildName(p.title,wide)
  local nameWidth=wm:TextWidth(p.title,p.guildName,nameSize)
  local size=wm:WindowTitleSize()
  local cell,compact=84,0
  local sample=self.members and #self.members>9999 and tostring(#self.members) or "8888"
  for _,b in ipairs(s.stats)do
    wm:ApplyWindowTitle(b.caption)
    wm:ApplyWindowTitle(b.value)
    local value=b.value:GetText()
    b.value:SetText(sample)
    local digits=wm:TextWidth(b.value,sample,size)
    b.value:SetText(value or "")
    b.caption:SetText(b:GetText())
    b.labelWidth=wm:TextWidth(b.caption,b:GetText(),size)+2
    cell=math.max(cell,b.labelWidth+14,digits+10)
    compact=math.max(compact,b.labelWidth+digits+12)
  end

  -- Preserve the whole name before reserving the tabard. If the shortcuts
  -- need their own line, they can use the full width below the name.
  if wide and available<nameWidth+60+3*cell then
    wide=false
    nameSize=wm:ApplyGuildName(p.title)
    nameWidth=wm:TextWidth(p.title,p.guildName,nameSize)
  end
  local line=math.max(24,nameSize+5)
  p.title:SetHeight(line)
  inset=math.min(inset,wide and 8 or 5)
  if not wide then cell=compact end
  local second=available<nameWidth+12+3*cell
  local identity=second and available or available-3*cell-12
  if second then cell=available/3 end
  local stacked=wide or cell<compact
  local height=stacked and line+size+6 or line
  local offset=self:LayoutGuildTabard(p,identity,pad,inset,second and line or height,nameWidth)
  local r,g,b=Core:GetModule("Whispers"):InterfaceAccent()
  if s.wash.SetGradient and CreateColor then
    s.wash:SetColorTexture(1,1,1)
    s.wash:SetGradient("HORIZONTAL",CreateColor(.39*r+.075,.17*g+.06,.16*b+.045,.29),CreateColor(.12,.09,.07,0))
  else s.wash:SetColorTexture(.28,.16,.07,.12)end
  s.rule:SetColorTexture(.78,.54,.31,.33)
  s.keep:Hide();s.banner:Hide()
  if wide and offset>0 then
    place(p.tabard,pad+4,inset+(height-34)/2,34,34)
    p.tabard.emblem:SetSize(24,24)
    offset=50
  elseif offset>0 then p.tabard.emblem:SetSize(16,16)
  elseif identity>=nameWidth+26 then
    local icon=wide and 28 or 16
    if wide then
      place(s.banner,pad,0,42,inset+height)
      s.banner:Show()
    end
    place(s.keep,pad+(wide and 7 or 0),inset+((second and line or height)-icon)/2,icon,icon)
    s.keep:SetVertexColor(1,.8,.48);s.keep:Show()
    offset=wide and 50 or icon+6
  end
  s.wide=wide
  s.nameSpace=identity-offset
  s.left,s.top,s.right=pad+offset,inset,width-pad-offset-s.nameSpace
  s.center=inset+(wide and (height-line)/2 or 0)
  if nameWidth>s.nameSpace then wm:FitPlainLabel(p.title,p.guildName:gsub("||","|"),s.nameSpace)end
  wm:ApplyWindowTitle(p.guildRank)
  p.guildRank:ClearAllPoints();p.guildRank:SetPoint("TOPLEFT",p.title,"BOTTOMLEFT",0,0)
  p.guildRank:SetSize(math.max(1,s.nameSpace),size+4)
  local y=inset+(second and line or 0)
  for i,button in ipairs(s.stats)do
    place(button,width-pad-(4-i)*cell,y,cell,height)
    if button.rule then
      button.rule:SetHeight(math.floor(height*.65));button.rule:SetColorTexture(.85,.65,.4,.28)
    end
    button.value:SetJustifyH("CENTER");button.caption:SetJustifyH("CENTER")
    button.value:SetJustifyV("MIDDLE");button.caption:SetJustifyV("MIDDLE")
    if stacked then
      if wide then wm:ApplyGuildName(button.value,true) end
      place(button.value,0,0,cell,line)
      place(button.caption,0,line,cell,height-line)
      if button.labelWidth>cell then wm:FitPlainLabel(button.caption,button:GetText(),cell) end
    else
      local left=cell-button.labelWidth-6
      button.value:SetJustifyH("RIGHT")
      place(button.value,0,0,left-4,height)
      place(button.caption,left,0,button.labelWidth,height)
    end
  end
  local top=y+height+inset
  place(s,0,0,width,top)
  s:Show()
  return top
end

local function refreshRank(p)
  local label=p.guildRank
  label:Hide()
  local _,rank=GetGuildInfo("player")
  if not accessible(rank) or type(rank)~="string" or rank:find("|K",1,true) or not rank:find("%S") then return "" end
  local text="Your rank · "..rank:sub(1,4096):gsub("|","||")
  label:SetText(text)
  if not p.summary.wide or wm:TextWidth(label,text,wm:WindowTitleSize())>p.summary.nameSpace then
    return "|cffabb7c4"..text.."|r"
  end
  label:Show()
  return ""
end

function G:RefreshGuildIdentity(p,model)
  local s=p.summary
  if not s then return "" end
  local valid=model and model.total>0 and accessible(self.onlineCount) and accessible(self.totalCount)
  if s.guild~=self.currentGuild or s.roster~=self.members or not valid then s.revision=s.revision+1 end
  s.guild,s.roster=self.currentGuild,self.members
  for i,b in ipairs(s.stats)do
    if valid then
      wm:HighlightText(b.value,false);wm:HighlightText(b.caption,false)
      b.value:SetText(tostring(i==1 and model.online or i==2 and model.total-model.online or model.total))
      if i==1 then
        b.value:SetTextColor(.48,.88,.58)
        local tip=self:GuildCountText()
        b:SetFilterTip(tip)
      elseif i==2 then b.value:SetTextColor(.82,.84,.87)
      else b.value:SetTextColor(.96,.86,.69)end
      b.caption:SetTextColor(.73,.78,.84)
      b:Show();b:Refresh()
    else b:Hide()end
  end
  local fallback=refreshRank(p)
  local top=p.guildRank:IsShown() and s.top or s.center
  p.title:ClearAllPoints()
  p.title:SetPoint("TOPLEFT",s.left,-top)
  p.title:SetPoint("TOPRIGHT",-s.right,-top)
  return fallback
end
