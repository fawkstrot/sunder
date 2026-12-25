-- Controls live on the scroll child once. The two charts share the drawer's
-- row pool, hit testing and scroll position, regardless of the grouping.
local Core=unpack(select(2,...))
local G=Core:GetModule("GuildChat")
local wm=Core.Components.WindowManager
local groups={{"class","Classes"},{"level","Levels"},{"rank","Ranks"}}
local panes={{"locations","Locations"},{"favorites","Favorites"}}
local function place(region,x,y,w,h)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT",x,-y)
  region:SetSize(math.max(1,w),math.max(1,h))
end

function G:GuildOverviewFavorites()
  local order=self.rosterOrder
  if not order or order.members~=self.members or order.guild~=self.currentGuild then order=nil end
  if order and order.onlineFavorites then return order.onlineFavorites end
  local list={}
  for _,person in ipairs(order and order.sorted or self.members or {})do
    if person.online and (order and order.favorites[person] or not order and self:IsMemberFavorite(person)) then
      list[#list+1]=person
    end
  end
  if order then order.onlineFavorites=list end
  return list
end

local function choose(p,button,key,grouping)
  if not button:IsVisible() or button.selected or G.infoMode~="guild" or G.infoTab~="overview"
    or G.currentGuild~=G.infoDashboardGuild or G.infoSnapshot~=G.members then return end
  if grouping then
    G.infoGroup=nil
    G.infoGrouping=key
  else
    G.infoOverviewPane=key
  end
  G:RefreshGuildDashboard()
end
local function createSelectors(p,items)
  local bar=CreateFrame("Frame",nil,p.child)
  bar.buttons={}
  bar.rule=bar:CreateTexture(nil,"BACKGROUND")
  bar.rule:SetColorTexture(.63,.67,.72,.24)
  bar.rule:SetHeight(1);bar.rule:SetPoint("BOTTOMLEFT");bar.rule:SetPoint("BOTTOMRIGHT")
  bar.metric=bar:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
  bar.metric:SetJustifyH("RIGHT");bar.metric:SetTextColor(.65,.69,.75)
  for _,item in ipairs(items)do
    local key,label=unpack(item)
    local b
    b=G.CreateGuildFilterButton(bar,label,function()choose(p,b,key,items==groups)end)
    b.key=key
    if key=="favorites" then
      b.icon=b:CreateTexture(nil,"OVERLAY");b.icon:SetSize(12,12)
    end
    bar.buttons[key]=b
  end
  return bar
end
local function ensureCharts(p)
  if p.groupBar then return end
  p.groupBar=createSelectors(p,groups)
  p.paneBar=createSelectors(p,panes)
  p.overviewGroups=p.groupBar.buttons
  p.overviewPanes=p.paneBar.buttons
  p.chartDivider=p.child:CreateTexture(nil,"BORDER")
  p.chartDivider:SetColorTexture(.62,.68,.72,.24)
end
function G:HideGuildCharts(p)
  if p.groupBar then p.groupBar:Hide();p.paneBar:Hide();p.chartDivider:Hide()end
  if p.overviewList then p.overviewList:Hide()end
end

local function measureBar(bar,items,selection,metric,favorites)
  local title=wm:WindowTitleSize()
  wm:ApplyWindowTitle(bar.metric)
  bar.metric:SetText(metric)
  bar.metricWidth=wm:TextWidth(bar.metric,metric,title)+3
  local total=0
  for _,item in ipairs(items)do
    local key,label=unpack(item)
    if key=="favorites" then label=label.." ("..favorites..")" end
    local b=bar.buttons[key]
    local font=b:GetFontString()
    wm:ApplyWindowTitle(font,b)
    b.fullText=label
    b:SetText(label)
    b.textWidth=wm:TextWidth(font,label,title)
    b.minWidth=b.textWidth+10
    total=total+b.minWidth
    b.selected=selection==key
    b:Refresh()
  end
  bar.minimum=total
  return total
end

local function layoutBar(bar,items,spec)
  local width,height=spec.width,spec.height-spec.gap
  place(bar,spec.x,spec.top+spec.gap,width,height)
  local star=bar.buttons.favorites and width>=bar.minimum+18 and 17 or 0
  local total=bar.minimum+star
  local free=width-total
  local metric=free>=bar.metricWidth+12
  if metric then
    place(bar.metric,width-bar.metricWidth,0,bar.metricWidth,height)
    free=free-bar.metricWidth-10
  end
  bar.metric:SetShown(metric)
  local extra=math.min(28,math.max(0,free/#items))
  local x=0
  for _,item in ipairs(items)do
    local b=bar.buttons[item[1]]
    local icon=b.icon and star or 0
    local cell=math.min(1,width/total)*(b.minWidth+icon)+extra
    place(b,x,0,cell,height)
    local label=b:GetFontString()
    place(label,3,1,cell-6,height-2)
    label:SetJustifyH("CENTER");label:SetJustifyV("MIDDLE")
    if b.icon then
      b.icon:SetShown(icon>0)
      if icon>0 then
        local left=(cell-b.textWidth-icon)/2
        place(b.icon,left,(height-12)/2,12,12)
        place(label,left+icon,0,b.textWidth+2,height)
      end
    end
    if cell<b.textWidth+6 then
      wm:FitPlainLabel(label,b.fullText,math.max(1,cell-6))
      b:SetFilterTip(b.fullText)
    else
      label:SetText(b.fullText)
      b:SetFilterTip(nil)
    end
    x=x+cell
  end
  bar:Show()
end

-- The common compact room still has space for both charts. Measure each
-- selector independently, so more space can go to the longer column.
function G:MeasureGuildCharts(p,width,height,size,model)
  ensureCharts(p)
  local favorites=self:GuildOverviewFavorites()
  local metric=model.location and "Online" or "Online / total"
  local left=measureBar(p.groupBar,groups,model.mode,metric,#favorites)
  local right=measureBar(p.paneBar,panes,self.infoOverviewPane or "locations","Online",#favorites)
  local tight=height<220 or width<570
  local gap=tight and 18 or 32
  local minimum=math.max(left,200,size*13)
  local side=math.max(right,176,size*12)
  local split=width>=minimum+gap+side
  local chart={split=split,gap=gap,tight=tight,left=width,right=width,
    title=wm:WindowTitleSize(),groups=#model.groups,zones=#model.zones}
  if split then
    chart.left=math.max(minimum,math.min(math.floor((width-gap)*(tight and .55 or .51)),width-gap-side))
    chart.right=width-gap-chart.left
  end
  return chart
end

function G:PresentGuildCharts(p)
  local chart=p.chartLayout
  if not chart or self.infoTab~="overview" then self:HideGuildCharts(p);return end
  layoutBar(p.groupBar,groups,chart.groupsHeader)
  layoutBar(p.paneBar,panes,chart.locationsHeader)
  p.chartDivider:SetShown(chart.split)
  if chart.split then
    local top=chart.groupsHeader.top+chart.groupsHeader.gap
    place(p.chartDivider,chart.left+math.floor(chart.gap/2),top,1,chart.bottom-top)
  end
  if chart.list then self:LayoutOverviewFavorites(p,chart.list)
  elseif p.overviewList then p.overviewList:Hide()end
end

local function drawClassIcon(row,spec,y)
  if not spec.iconCoords then return end
  if not row.classIcon then
    row.classIcon=row:CreateTexture(nil,"ARTWORK")
    row.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
  end
  place(row.classIcon,0,y,16,16)
  row.classIcon:SetTexCoord(unpack(spec.iconCoords))
  row.classIcon:Show()
end

function G:DrawGuildChartRow(row,spec,size)
  local name,count=row.labels[1],row.labels[2]
  local width=spec.width
  local band=spec.kind=="group"
  local left=spec.iconWidth or 0
  local y=band and (spec.graphWidth and math.floor((spec.height-spec.line)/2) or 3) or spec.previewHeight>0 and 8 or 4
  place(name,left,y,spec.nameWidth or width-left-spec.countWidth-8,spec.line)
  place(count,width-spec.countWidth,y,spec.countWidth,size+4)
  name:SetJustifyV("MIDDLE");name:SetWordWrap(not spec.nameWidth)
  count:SetJustifyH("RIGHT");count:SetJustifyV("MIDDLE")
  name:SetText(spec.label);name:Show();count:SetText(spec.count);count:Show()
  if band then
    drawClassIcon(row,spec,y+math.floor((spec.line-16)/2))
    local color=spec.entry.classFile and wm:PersonColor(nil,spec.entry)
    local n=spec.entry.count
    local alpha=n>0 and 1 or .75
    name:SetTextColor(color and color.r or .87,color and color.g or .89,color and color.b or .91)
    name:SetAlpha(alpha);count:SetAlpha(alpha)
    local h=spec.height<=27 and 5 or 7
    local x=spec.graphLeft or 0
    local top=spec.graphWidth and math.floor((spec.height-h)/2) or spec.height-h-3
    local length=spec.graphWidth or width
    place(row.track,x,top,length,h);row.track:Show()
    if n>0 then
      place(row.bar,x,top,length*n/spec.maximum,h)
      row.bar:SetColorTexture(color and color.r or .9,color and color.g or .64,color and color.b or .36,.91)
      row.bar:Show()
    end
  else
    name:SetTextColor(.86,.88,.91);count:SetTextColor(.95,.78,.46)
    row.rule:SetColorTexture(.65,.7,.75,.16);row.rule:Show()
    if spec.previewHeight>0 then
      place(row.sub,0,y+spec.line+3,width,spec.previewHeight)
      self:StyleGuildText(row.sub)
      row.sub:SetWordWrap(true);row.sub:SetText(spec.entry.preview)
      row.sub:SetTextColor(.75,.8,.85);row.sub:Show()
    end
  end
end
