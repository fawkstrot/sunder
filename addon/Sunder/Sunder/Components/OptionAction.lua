local Core = unpack(select(2,...))
local gui = Core.Libs.AceGUI
if not gui or not gui.RegisterWidgetType then return end

local icons = "Interface\\AddOns\\Sunder\\Media\\Icons\\"
local function paint(row)
  if row.disabled then
    row.edge:SetColorTexture(.23,.22,.21,1)
    row.fill:SetColorTexture(.11,.11,.11,1)
    row.label:SetTextColor(.55,.55,.55)
    row.icon:SetVertexColor(.45,.45,.45)
  elseif row.pressed then
    row.edge:SetColorTexture(.62,.41,.20,1)
    row.fill:SetColorTexture(.12,.10,.08,1)
    row.label:SetTextColor(1,.78,.47)
    row.icon:SetVertexColor(.95,.65,.30)
  elseif row.hover then
    row.edge:SetColorTexture(.66,.48,.26,1)
    row.fill:SetColorTexture(.23,.19,.14,1)
    row.label:SetTextColor(1,.96,.82)
    row.icon:SetVertexColor(1,.82,.52)
  else
    row.edge:SetColorTexture(.36,.30,.23,1)
    row.fill:SetColorTexture(.15,.14,.13,1)
    row.label:SetTextColor(.98,.87,.70)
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

gui:RegisterWidgetType("SunderAction",function()
  local row=CreateFrame("Button",nil,UIParent)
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

  row:SetScript("OnEnter",function(self)
    self.hover=true
    paint(self)
    self.obj:Fire("OnEnter")
  end)
  row:SetScript("OnLeave",function(self)
    reset(self)
    self.obj:Fire("OnLeave")
  end)
  row:SetScript("OnMouseDown",function(self,button)
    self.pressed=button=="LeftButton"
    paint(self)
  end)
  row:SetScript("OnMouseUp",function(self) self.pressed=nil; paint(self) end)
  row:SetScript("OnHide",reset)
  row:SetScript("OnClick",function(self,...)
    if self.disabled then return end
    gui:ClearFocus()
    self.obj:Fire("OnClick",...)
  end)

  local widget={type="SunderAction",frame=row}
  function widget:OnAcquire()
    Core:GetModule("Fonts"):ApplyLabel(row.label,14)
    row:SetHeight(32)
    self:SetDisabled(false)
  end
  function widget:OnRelease()
    row:Hide()
    row.label:SetText("")
    row.glyph=nil
    row.icon:SetTexture(nil)
    row.icon:Hide()
  end
  function widget:SetDisabled(value)
    row.disabled=value
    row:SetEnabled(not value)
    reset(row)
  end
  function widget:SetText(name)
    row.label:SetText(name)
  end
  -- AceConfigDialog supplies the option after text and fixed width.
  function widget:SetCustomData()
    row.glyph=Core.optionActionIcons and Core.optionActionIcons[self:GetUserData("option")]
    if row.glyph then row.icon:SetTexture(icons..row.glyph..".tga") end
    fit(row,row:GetWidth())
  end
  function widget:OnWidthSet(width) fit(row,width) end
  return gui:RegisterAsWidget(widget)
end,1)
