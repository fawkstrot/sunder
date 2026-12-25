local Core = unpack(select(2,...))
local icons = "Interface\\AddOns\\Sunder\\Media\\Icons\\"

local function paint(row)
  local g,b = .76,.42
  if row.disabled then
    row.label:SetTextColor(.55,.55,.55)
    row.icon:SetVertexColor(.55,.55,.55)
    return
  elseif row.pressed then
    g,b = .61,.24
  elseif row.hover then
    g,b = .90,.67
  end
  row.label:SetTextColor(1,g,b)
  if row.pressed or row.hover then
    local color=Core:GetThemeColor("tabHighlightTextColor")
    row.icon:SetVertexColor(.4+.6*color.r,.4+.6*color.g,.4+.6*color.b)
  else
    row.icon:SetVertexColor(1,g,b)
  end
end

local function reset(row)
  row.hover,row.pressed=nil,nil
  paint(row)
end

local function fit(row,width)
  row.label:SetWidth(math.max(1,width-28))
  local height=math.max(28,math.ceil(row.label:GetStringHeight())+8)
  if row:GetHeight()~=height then row:SetHeight(height) end
end

local function direction(row,option)
  if row.option~=option then
    row.option=option
    reset(row)
  end
  local open=Core.disclosureExpanded[option]
  if type(open)=="function" then open=open() end
  row.icon:SetTexture(icons..(open and "collapse-up" or "collapse-down")..".tga")
end

local function bind(row,name,option,disabled,width)
  row.label:SetText(name)
  direction(row,option)
  row:SetOptionDisabled(disabled)
  fit(row,width)
end

function Core.Components.CreateOptionDisclosure(parent)
  local row=CreateFrame("Button",nil,parent)
  if not row.CreateFontString or not row.CreateTexture or not row.SetEnabled then return end
  row.SetDisclosure=bind
  row:SetHeight(28)
  row.icon=row:CreateTexture(nil,"ARTWORK")
  row.icon:SetSize(14,14)
  row.icon:SetPoint("LEFT",row,"LEFT",3,0)
  row.label=row:CreateFontString(nil,"OVERLAY","GameFontNormal")
  Core:GetModule("Fonts"):ApplyLabel(row.label,14)
  row.label:SetJustifyH("LEFT")
  row.label:SetPoint("LEFT",row,"LEFT",23,0)
  row.label:SetWordWrap(true)
  if row.label.SetNonSpaceWrap then row.label:SetNonSpaceWrap(true) end
  Core.Components.BindOptionFeedback(row,paint,reset,function(self)
    if self.activate then self.activate() end
  end)
  return row
end

local gui=Core.Libs.AceGUI
if gui and gui.RegisterWidgetType then
  gui:RegisterWidgetType("SunderDisclosure",function()
    local row=Core.Components.CreateOptionDisclosure(UIParent)
    local widget={type="SunderDisclosure",frame=row}
    function widget:OnAcquire()
      row.activate=function() self:Fire("OnClick") end
      self:SetDisabled(false)
    end
    function widget:OnRelease()
      row.activate,row.option=nil,nil
      row:Hide()
      row.label:SetText("")
    end
    function widget:SetText(name) row.label:SetText(name) end
    function widget:SetDisabled(value) row:SetOptionDisabled(value) end
    -- AceConfigDialog injects the option after setting text and disabled state.
    function widget:SetCustomData()
      direction(row,self:GetUserData("option"))
    end
    function widget:OnWidthSet(width) fit(row,width) end
    return gui:RegisterAsWidget(widget)
  end,1)
end
