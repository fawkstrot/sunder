local Core = unpack(select(2,...))
-- Both Ace controls forward tooltip events even for disabled Home shortcuts.
function Core.Components.BindOptionFeedback(row,paint,reset,activate)
  -- AceGUI hides before release. Keep the physical press across visual resets.
  local held,canceled
  function row:SetOptionDisabled(disabled)
    self.disabled=disabled
    self:SetEnabled(not disabled)
    if disabled then reset(self) else paint(self) end
  end
  row:SetScript("OnEnter",function(self)
    if not self.disabled then self.hover=true; paint(self) end
    if self.obj then
      self.obj:Fire("OnEnter")
      -- Ace also attaches its title to disclosures and plain actions.
      -- An item tooltip can be useful even when it fits on one line.
      if not (type(self.option)=="table" and self.option.tooltipHyperlink) then
        Core:HideRepeatedOptionTitle(self,self.label)
      end
    end
  end)
  row:SetScript("OnLeave",function(self)
    reset(self)
    if self.obj then self.obj:Fire("OnLeave") end
  end)
  row:SetScript("OnMouseDown",function(self,button)
    if self.disabled or button~="LeftButton" then return end
    held,canceled=true,nil
    self.pressed=true
    paint(self)
  end)
  row:SetScript("OnMouseUp",function(self,button)
    if button~="LeftButton" then return end
    canceled=held and not self.pressed
    held,self.pressed=nil,nil
    paint(self)
  end)
  row:SetScript("OnClick",function(self,...)
    local skip=canceled
    held,canceled=nil,nil
    if not skip and not self.disabled then activate(self,...) end
  end)
  row:SetScript("OnHide",reset)
end

local gui = Core.Libs.AceGUI
if not gui or not gui.RegisterWidgetType then return end

local icons = "Interface\\AddOns\\Sunder\\Media\\Icons\\"
local function paint(row)
  -- Home shortcuts read like destinations. Other execute actions stay framed.
  row.edge:SetAlpha(row.glyph and 0 or 1)
  row.fill:SetAlpha(row.glyph and (row.disabled or not (row.hover or row.pressed)) and 0 or 1)
  if row.disabled then
    row.edge:SetColorTexture(.23,.22,.21,1)
    row.fill:SetColorTexture(.11,.11,.11,1)
    row.label:SetTextColor(.55,.55,.55)
    row.icon:SetVertexColor(.45,.45,.45)
  elseif row.role=="destructive" then
    if row.pressed then
      row.edge:SetColorTexture(.77,.35,.24,1)
      row.fill:SetColorTexture(.16,.08,.06,1)
      row.label:SetTextColor(1,.57,.43)
    elseif row.hover then
      row.edge:SetColorTexture(.78,.43,.32,1)
      row.fill:SetColorTexture(.29,.15,.12,1)
      row.label:SetTextColor(1,.85,.77)
    else
      row.edge:SetColorTexture(.55,.29,.23,1)
      row.fill:SetColorTexture(.20,.12,.10,1)
      row.label:SetTextColor(1,.72,.61)
    end
  elseif row.pressed or row.hover then
    local color=Core:GetThemeColor("tabHighlightTextColor")
    local r,g,b=color.r,color.g,color.b
    local strength=row.pressed and .07 or .16
    row.edge:SetColorTexture(.2+.46*r,.2+.46*g,.2+.46*b,1)
    row.fill:SetColorTexture(.08+strength*r,.08+strength*g,.08+strength*b,1)
    local light=row.pressed and .2 or .45
    row.icon:SetVertexColor(light+(1-light)*r,light+(1-light)*g,light+(1-light)*b)
    if row.pressed then row.label:SetTextColor(1,.78,.47)
    else row.label:SetTextColor(1,.96,.82) end
  elseif row.role=="matchApply" or row.role=="primary" then
    row.edge:SetColorTexture(.67,.49,.26,1)
    row.fill:SetColorTexture(.27,.20,.12,1)
    row.label:SetTextColor(1,.90,.73)
  elseif row.role=="matchCancel" or row.role=="secondary" then
    row.edge:SetColorTexture(.31,.30,.29,1)
    row.fill:SetColorTexture(.135,.135,.135,1)
    row.label:SetTextColor(.88,.87,.85)
  else
    row.edge:SetColorTexture(.36,.30,.23,1)
    row.fill:SetColorTexture(.15,.14,.13,1)
    if row.glyph then row.label:SetTextColor(.97,.91,.82) else row.label:SetTextColor(.98,.87,.70) end
    row.icon:SetVertexColor(.86,.67,.42)
  end
end

local function reset(row)
  row.hover,row.pressed=nil,nil
  paint(row)
end

local function fit(row,width)
  -- Relative controls have no measured width until AceGUI lays out the row.
  if width<=0 then return end
  local showIcon=row.glyph and width>=80
  local inset=showIcon and 36 or 10
  if showIcon then row.icon:Show() else row.icon:Hide() end
  row.label:ClearAllPoints()
  row.label:SetPoint("LEFT",row,"LEFT",inset,0)
  row.label:SetJustifyH(showIcon and "LEFT" or "CENTER")
  row.label:SetWidth(math.max(1,width-inset-10))
  local height=math.max(32,math.ceil(row.label:GetStringHeight())+12)
  if row:GetHeight()~=height then row:SetHeight(height) end
end

-- Grow a long label within the available space for the paired actions.
local function actionWidth(row,width)
  local limit=row.role=="matchApply" and 224 or row.role=="matchCancel" and 144
  if not limit then return width end
  local measured=Core.Components.WindowManager:TextWidth(row.label,row.label:GetText() or "",14)
  return math.max(width,math.min(limit,measured+24))
end

local function setAppearance(row,glyph,role,option)
  if row.glyph~=glyph or row.role~=role or row.option~=option then
    row.hover,row.pressed=nil,nil
  end
  row.option=option
  row.glyph,row.role=glyph,role
  row.icon:SetTexture(glyph and icons..glyph..".tga" or nil)
  paint(row)
end

local function createAction(parent)
  local row=CreateFrame("Button",nil,parent)
  row:Hide()
  row.edge=row:CreateTexture(nil,"BACKGROUND")
  row.edge:SetPoint("TOPLEFT",row,"TOPLEFT",2,-1)
  row.edge:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT",-2,1)
  row.fill=row:CreateTexture(nil,"BORDER")
  row.fill:SetPoint("TOPLEFT",row,"TOPLEFT",3,-2)
  row.fill:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT",-3,2)
  row.icon=row:CreateTexture(nil,"ARTWORK")
  row.icon:SetSize(16,16)
  row.icon:SetPoint("LEFT",row,"LEFT",12,0)
  row.label=row:CreateFontString(nil,"OVERLAY","GameFontNormal")
  row.label:SetWordWrap(true)
  if row.label.SetNonSpaceWrap then row.label:SetNonSpaceWrap(true) end

  Core.Components.BindOptionFeedback(row,paint,reset,function(self,...)
    if self.obj then
      gui:ClearFocus()
      self.obj:Fire("OnClick",...)
    elseif self.activate then
      self.activate()
    end
  end)

  return row
end

-- The Ellesmere shortcut uses the same button feedback as Sunder settings.
function Core.Components.CreateOptionAction(parent)
  local row=createAction(parent)
  function row:Bind(name,glyph,activate,width,role)
    self.activate=activate
    Core:GetModule("Fonts"):ApplyLabel(self.label,14)
    self.label:SetText(name)
    setAppearance(self,glyph,role,activate)
    self:SetWidth(width)
    fit(self,width)
  end
  function row:SetDisabled(disabled)
    if self.disabled==disabled then return end
    self:SetOptionDisabled(disabled)
    self:EnableMouse(not disabled)
  end
  return row
end

gui:RegisterWidgetType("SunderAction",function()
  local row=createAction(UIParent)
  local widget={type="SunderAction",frame=row}
  function widget:OnAcquire()
    Core:GetModule("Fonts"):ApplyLabel(row.label,14)
    row:SetHeight(32)
    self:SetDisabled(false)
  end
  function widget:OnRelease()
    row:Hide()
    if row.SetMotionScriptsWhileDisabled then row:SetMotionScriptsWhileDisabled(false) end
    row.label:SetText("")
    row.glyph,row.role,row.option=nil,nil,nil
    row.icon:SetTexture(nil)
    row.icon:Hide()
  end
  function widget:SetDisabled(value)
    row:SetOptionDisabled(value)
  end
  function widget:SetText(name)
    row.label:SetText(name)
  end
  -- AceConfigDialog supplies the option after text and fixed width.
  function widget:SetCustomData(role)
    local option=self:GetUserData("option")
    local glyph=Core.optionActionIcons and Core.optionActionIcons[option]
    setAppearance(row,type(glyph)=="function" and glyph() or glyph,role,option)
    -- Let AceConfigDialog read Home's current description without enabling clicks.
    if row.SetMotionScriptsWhileDisabled then row:SetMotionScriptsWhileDisabled(row.glyph~=nil and role=="openWindow") end
    local width=row:GetWidth()
    local desired=actionWidth(row,width)
    if desired>width then self:SetWidth(desired) else fit(row,width) end
  end
  function widget:OnWidthSet(width) fit(row,width) end
  return gui:RegisterAsWidget(widget)
end,5)
