local Core, Constants = unpack(select(2, ...))

local Colors = Constants.COLORS
local L = function(text) return Core:Localize(text) end
local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG
local CreateSeparatorFrame = Core.Components.CreateSeparatorFrame

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local CreateFrame = CreateFrame
local Mixin = Mixin
-- luacheck: pop

local NewMessageAlertFrameMixin = {}
local MIN_UNREAD_ROW_HEIGHT = 24
local UNREAD_VERTICAL_PADDING = 8

function NewMessageAlertFrameMixin:UpdateLayout()
    local width = self:GetParent():GetParent().config.width
    for _,label in ipairs({self.text,self.firstNew.label,self.badge}) do
      label:SetFontObject("SunderMessageFont")
      local path,size,flags = label:GetFont()
      if path and size then label:SetFont(path,math.min(size,width < 270 and 12 or 15),flags) end
    end
    self.layoutWidth = width
    local lineHeight = self.text:GetLineHeight() or Core.db.profile.messageFontSize
    local rowHeight = math.max(MIN_UNREAD_ROW_HEIGHT, math.ceil(lineHeight + UNREAD_VERTICAL_PADDING))
    self.rowHeight = rowHeight
    self:SetUnread(self.unread)
end

function NewMessageAlertFrameMixin:SetHighlighted(highlighted)
    self.highlighted = highlighted
    local color = Core:GetThemeColor(highlighted and "tabHighlightTextColor" or "tabTextColor") or Colors.apache
    self.text:SetTextColor(color.r, color.g, color.b, 1)
    self.text:SetAlpha(color.a or 1)
    local icon = self:GetParent().icon
    if icon then
      icon:SetVertexColor(color.r, color.g, color.b)
      icon:SetAlpha(color.a or 1)
    end
end

function NewMessageAlertFrameMixin:SetUnread(unread)
    self.unread = unread
    local manager = Core.Components.WindowManager
    local first = self.firstNew
    local _, size = self.badge:GetFont()
    size = size or 12
    local badge = manager:UpdateUnreadBadge(self.badge, unread or 0, size, true)
    local firstWidth = badge + manager:TextWidth(first.label,first.label:GetText(),size) + 26
    local right = self:GetParent():LatestTextInset()
    local latestWidth = manager:TextWidth(self.text,self.text:GetText(),size) + right + 8
    local stacked = unread and firstWidth + latestWidth > self.layoutWidth
    first:SetShown(not not unread)
    first:SetHeight(self.rowHeight)
    first:SetWidth(stacked and self.layoutWidth or firstWidth)
    local height = self.rowHeight * (stacked and 2 or 1)
    if self.alertHeight ~= height then
      self.alertHeight = height
      self:SetHeight(height)
      self:GetParent():SetUnreadRowHeight(height)
    end
    self.text:ClearAllPoints()
    if unread and not stacked then
      self.text:SetPoint("LEFT",first,"RIGHT",2,0)
    else
      self.text:SetPoint("LEFT",self,"BOTTOMLEFT",8,self.rowHeight/2)
    end
    self.text:SetPoint("RIGHT",self,"BOTTOMRIGHT",-right,self.rowHeight/2)
end

function NewMessageAlertFrameMixin:Init()
    self:SetPoint("BOTTOMLEFT")
    self:SetPoint("BOTTOMRIGHT")
    self:SetFadeInDuration(0.15)
    self:SetFadeOutDuration(0.15)

    -- New messages text
    if self.text == nil then
      self.text = self:CreateFontString(nil, "ARTWORK", "SunderMessageFont")
    end
    self.text:SetText(L("Jump to latest"))
    self.text:SetWordWrap(false)
    self.text:SetJustifyH("RIGHT")
    local first = CreateFrame("Button",nil,self)
    self.firstNew = first
    first:SetPoint("TOPLEFT")
    self.badge = first:CreateFontString(nil,"OVERLAY","SunderMessageFont")
    self.badge:SetPoint("LEFT",first,"LEFT",8,0)
    first.label = first:CreateFontString(nil,"ARTWORK","SunderMessageFont")
    first.label:SetText(L("First new"))
    first.label:SetWordWrap(false)
    first.label:SetJustifyH("LEFT")
    first.label:SetPoint("LEFT",self.badge,"RIGHT",6,0)
    first.label:SetPoint("RIGHT",first,"RIGHT",-4,0)
    local renderer = self:GetParent():GetParent()
    local function highlight(active)
      local color = Core:GetThemeColor(active and "tabHighlightTextColor" or "tabTextColor") or Colors.apache
      first.label:SetTextColor(color.r,color.g,color.b,1)
    end
    highlight(false)
    first:SetScript("OnEnter",function() highlight(true) end)
    first:SetScript("OnLeave",function() highlight(false) end)
    first:SetScript("OnHide",function()
      first.pressed = nil
      if renderer.state then renderer.state.pendingFirst = nil end
      highlight(false)
    end)
    first:SetScript("OnMouseDown",function(_,button)
      first.pressed = button == "LeftButton" and renderer:FirstNewReceipt() or nil
    end)
    first:SetScript("OnClick",function(_,button)
      local token = first.pressed
      first.pressed = nil
      if button == "LeftButton" then renderer:JumpToFirstNew(token) end
    end)
    self:SetHighlighted(false)
    self:UpdateLayout()

    -- Alert line
    if self.bottomLine == nil then
      self.bottomLine = CreateSeparatorFrame(self)
      self.bottomLine:SetPoint("BOTTOMLEFT")
      self.bottomLine:SetPoint("BOTTOMRIGHT")
    end
    self.bottomLine:SetSeparatorColor(Core:GetThemeColor("unreadMessageSeparatorColor"))

    if self.subscriptions == nil then
      self.subscriptions = {
        Core:Subscribe(UPDATE_CONFIG, function (key)
          if key == "font" or key == "messageFontSize" then
            self:UpdateLayout()
          end

          if key == "backgroundFade" or key == "unreadMessageSeparatorColor" then
            self.bottomLine:SetSeparatorColor(Core:GetThemeColor("unreadMessageSeparatorColor"))
          end

          if key == "tabHighlightTextColor" or key == "tabTextColor" then
            self:SetHighlighted(self.highlighted)
            highlight(false)
          end
        end)
      }
    end
end

local function CreateNewMessageAlertFrame(parent)
  local FadingFrameMixin = Core.Components.FadingFrameMixin

  local frame = CreateFrame("Frame", nil, parent)
  local object = Mixin(frame, FadingFrameMixin, NewMessageAlertFrameMixin)

  FadingFrameMixin.Init(object)
  NewMessageAlertFrameMixin.Init(object)

  return object
end

Core.Components.CreateNewMessageAlertFrame = CreateNewMessageAlertFrame
