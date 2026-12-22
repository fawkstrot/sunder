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
    local lineHeight = self.text:GetLineHeight() or Core.db.profile.messageFontSize
    local rowHeight = math.max(MIN_UNREAD_ROW_HEIGHT, math.ceil(lineHeight + UNREAD_VERTICAL_PADDING))
    self:SetUnread(self.unread)
    self:SetHeight(rowHeight)
    self:GetParent():SetUnreadRowHeight(rowHeight)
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
    local size = Core.db.profile.messageFontSize
    manager:UpdateUnreadBadge(self.badge, unread or 0, size, true)
    self.text:ClearAllPoints()
    self.text:SetPoint("LEFT", unread and self.badge or self:GetParent().icon, "RIGHT", unread and 8 or 5, 0)
    self.text:SetPoint("RIGHT", self, "RIGHT", -5, 0)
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
    self.text:SetJustifyH("LEFT")
    self.badge = self:CreateFontString(nil, "OVERLAY", "SunderMessageFont")
    self.badge:SetPoint("LEFT", self:GetParent().icon, "RIGHT", 8, 0)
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
