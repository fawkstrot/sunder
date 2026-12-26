local Core = unpack(select(2, ...))
local EditBoxMixin = Core.Components.EditBoxMixin
local WIDTH, HEIGHT, DURATION = 8, 3, .2

local function visible(box)
  return box:IsVisible() and box:HasFocus() and not box.sunderClearingFocus
end

local function number(value)
  return (not _G.canaccessvalue or _G.canaccessvalue(value)) and (not _G.issecretvalue or not _G.issecretvalue(value))
    and type(value) == "number" and value > -math.huge and value < math.huge
end

function EditBoxMixin:StopCaretAccent()
  local accent = self.sunderCaretAccent
  if accent then
    accent:SetScript("OnUpdate", nil)
    accent:Hide()
  end
end

local function paint(accent, intensity)
  accent.line:SetAlpha(.68 + .32 * intensity)
  accent.glow:SetAlpha(.16 * intensity)
end

local function settle(accent, elapsed)
  local box = accent.box
  if not visible(box) then return box:StopCaretAccent() end
  accent.age = accent.age + elapsed
  local remaining = math.max(0, 1 - accent.age / DURATION)
  paint(accent, remaining * remaining)
  if remaining == 0 then accent:SetScript("OnUpdate", nil) end
end

local function createAccent(box)
  local accent = CreateFrame("Frame", nil, box)
  accent.box = box
  accent:EnableMouse(false)
  accent:SetSize(WIDTH, HEIGHT)
  accent.glow = accent:CreateTexture(nil, "BACKGROUND")
  accent.glow:SetSize(WIDTH, HEIGHT)
  accent.glow:SetPoint("CENTER")
  accent.glow:SetColorTexture(1, .56, .12, 1)
  accent.line = accent:CreateTexture(nil, "ARTWORK")
  accent.line:SetSize(6, 1)
  accent.line:SetPoint("CENTER")
  accent.line:SetColorTexture(1, .78, .34, 1)
  box.sunderCaretAccent = accent
  return accent
end

-- Native cursor geometry is relative to the editor's top left, including insets.
-- Leave the blinking caret and all text handling to the edit box.
function EditBoxMixin:UpdateCaretAccent(x, y, width, height)
  local motion = Core:GetChatMotion()
  if motion == "off" or not visible(self) then return self:StopCaretAccent() end
  local w, h = self:GetWidth(), self:GetHeight()
  if not number(x) or not number(y) or not number(width) or not number(height)
    or not number(w) or not number(h) or w < WIDTH or h < HEIGHT
    or width < 0 or width > w or height < HEIGHT or x < 0 or x > w or y > 0 or height - y > h then
    return self:StopCaretAccent()
  end

  if self.GetTextInsets then
    local left = self:GetTextInsets()
    if not number(left) or x < left - 1 then return self:StopCaretAccent() end
  end

  local accent = self.sunderCaretAccent or createAccent(self)
  local left = math.max(0, math.min(w - WIDTH, x + (width - WIDTH) / 2))
  local top = math.max(HEIGHT - h, y - height + HEIGHT / 2)
  accent:ClearAllPoints()
  accent:SetPoint("TOPLEFT", self, "TOPLEFT", left, top)
  accent.age = 0
  paint(accent, motion == "normal" and 1 or 0)
  accent:SetScript("OnUpdate", motion == "normal" and settle or nil)
  accent:Show()
end
