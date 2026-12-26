local Core = unpack(select(2, ...))
local L = Core.Translate or string.format
local F = Core:GetModule("Fishing")
local function cfg() return Core.db.profile.fishing end

-- Ordered by bonus, preferring vendor stock on ties. Never interpolate saved
-- settings, item names or player text into the secure action.
local lures = {
  {6533, 100, "Aquadynamic Fish Attractor"},
  {6532, 75, "Bright Baubles"},
  {7307, 75, "Flesh Eating Worm"},
  {6530, 50, "Nightcrawlers"},
  {6811, 50, "Aquadynamic Fish Lens"},
  {6529, 25, "Shiny Bauble"},
}
local byID = {}
for _, item in ipairs(lures) do
  byID[item[1]] = item
  item.key = tostring(item[1])
  item.macro = "/stopmacro [combat]\n/use item:"..item.key.."\n/use 16"
end

function F:IsLureItem(id) return byID[id] ~= nil end

local function name(item)
  return C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item[1]) or L(item[3])
end

function F:LureChoices()
  local values = {best = L("Best available")}
  for _, item in ipairs(lures) do
    -- Keep the two long English labels within the native dropdown. The
    -- selected choice below and the live indicator keep the full item name.
    local label = name(item):gsub("^Aquadynamic ", "")
    values[item.key] = L("%s (+%d)", label, item[2])
  end
  return values
end

function F:LureChoiceDetail()
  local item = byID[tonumber(cfg().lureChoice)]
  if item then return L("Only %s (+%d) will be used.", name(item), item[2]) end
end

-- nil means the client could not establish whether the slot is clear.
local function enchant()
  if C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo then
    local info = C_PaperDollInfo.GetTemporaryEnchantmentInfo(16)
    if not info then return false end
    return true, info.hasExpirationTime ~= false and info.remainingTimeMs or nil
  end
  if C_Item and C_Item.GetWeaponEnchantInfo and Enum and Enum.WeaponSlot and Enum.ItemEnchantType then
    local list = C_Item.GetWeaponEnchantInfo(Enum.WeaponSlot.MainHand)
    if not list then return nil end
    for _, entry in pairs(list) do
      if entry.hasEnchant and entry.enchantType ~= Enum.ItemEnchantType.Permanent then
        return true, entry.timeLeft
      end
    end
    return false
  end
  if GetWeaponEnchantInfo then
    local active, ms = GetWeaponEnchantInfo()
    return active == true, ms
  end
end

local function supply(choice)
  local count = C_Item and C_Item.GetItemCount or GetItemCount
  local usable = C_Item and C_Item.IsUsableItem or IsUsableItem
  local cooldown = C_Item and C_Item.GetItemCooldown or GetItemCooldown
  if not (count and usable and cooldown) then return nil, nil end
  local best, total = nil, 0
  for _, item in ipairs(lures) do
    if choice == "best" or choice == item.key then
      local id = item[1]
      local n = count(id, false) or 0
      total = total + n
      if not best and n > 0 and usable(id) then
        local start, duration, enabled = cooldown(id)
        if enabled and enabled ~= 0 and start and duration and
            (duration == 0 or start + duration <= GetTime()) then best = item end
      end
    end
  end
  return best, total
end

local function arm(self, nextItem)
  if self.armedLure == nextItem then return end
  self.button:SetAttribute("macrotext", nextItem and nextItem.macro or nil)
  self.button:SetAttribute("type", nextItem and "macro" or "spell")
  self.armedLure = nextItem
end

local function stopClock(self)
  if self.lureClock then self.lureClock:Cancel(); self.lureClock = nil end
  self.lureExpires = nil
end

local warningSeconds = 30
local panelHeight = 26
local function display(self, seconds)
  if not self.lureText or not cfg().lureDisplay then
    if self.lurePanel then
      self.lurePanel.warning:Hide()
      self.lurePanel:Hide()
    end
    return
  end
  if not self.lurePanel then
    local panel = CreateFrame("Frame", nil, UIParent)
    panel:SetHeight(panelHeight)
    panel:EnableMouse(false)
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.045, 0.04, 0.035, 0.84)
    local warning = panel:CreateTexture(nil, "ARTWORK")
    warning:SetPoint("BOTTOMLEFT")
    warning:SetColorTexture(1, 0.73, 0.33, 1)
    panel.warning = warning
    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    Core:GetModule("Fonts"):ApplyLabel(label, 15)
    label:SetPoint("CENTER")
    label:SetWordWrap(false)
    panel.label = label
    self.lurePanel = panel
  end
  local panel = self.lurePanel
  -- Keep the warning edge six units above General's default top on short screens.
  local height = UIParent:GetHeight()
  local clearance = math.min(Core.defaults.profile.frameHeight + 6, height - panelHeight)
  local inset = math.min(155, math.floor(height * 0.15), height / 2 - clearance - panelHeight / 2)
  if panel.lureInset ~= inset then
    panel:SetPoint("CENTER", UIParent, "CENTER", 0, -inset)
    panel.lureInset = inset
  end
  panel.label:SetText(self.lureText)
  local width = math.ceil(panel.label:GetStringWidth()) + 20
  panel:SetWidth(width)
  if seconds and seconds <= warningSeconds then
    panel.warning:SetSize(width * seconds / warningSeconds, 2)
    panel.warning:Show()
  else
    panel.warning:Hide()
  end
  panel:Show()
end

local function tick(self)
  local seconds = math.ceil(self.lureExpires - GetTime())
  if seconds <= 0 then
    -- A clock is never evidence of an empty slot. Ask the client again.
    self:UpdateLure()
    return
  end
  local color = seconds <= warningSeconds and "|cffffba55" or "|cffffffff"
  self.lureText = L("Lure  %s%d:%02d|r", color, math.floor(seconds / 60), seconds % 60)
  display(self, seconds)
end

function F:StopLure()
  stopClock(self)
  self.lureText, self.lureStock, self.waitingLurePole = nil, nil, nil
  if not InCombatLockdown() then arm(self, nil) end
  if self.applied == "Apply lure" then self.applied = "Cast" end
  display(self)
end

function F:LureStatus()
  if not cfg().autoLure then return " "..L("Auto-apply lures off.") end
  if not self.lureText then return " "..L("Equip a fishing pole for lures.") end
  return " "..(self.lureStock and L("%s. Stock: %d.", self.lureText, self.lureStock) or L("%s.", self.lureText))
end

function F:UpdateLure()
  local c = cfg()
  if InCombatLockdown() then return end
  if not (self.applied and self.wanted and not self.disabled and c.autoLure) then
    self:StopLure()
    return
  end
  local pole = self:PoleEquipped()
  if not pole then
    self:StopLure()
    self.waitingLurePole = pole == nil
    return
  end
  self.waitingLurePole = nil
  local active, ms = enchant()
  local choice = c.lureChoice or "best"
  local item, stock = supply(choice)
  self.lureStock = stock
  local nextItem = active == false and self.applied ~= "Interact" and item or nil
  arm(self, nextItem)
  if self.applied ~= "Interact" then self.applied = nextItem and "Apply lure" or "Cast" end

  if c.lureAlerts and stock and stock <= 3 then
    local warning = choice..(stock == 0 and ":empty" or ":low")
    if self.lureWarning ~= warning then
      self.lureWarning = warning
      self:Notify(stock == 0 and L("Out of selected lures. Fishing will continue without one.")
        or L("Low lure supply. %d remaining.", stock))
    end
  else
    self.lureWarning = nil
  end

  if active and ms and ms >= 1 then
    self.lureExpires = GetTime() + ms / 1000
    if not self.lureClock then
      self.lureClock = C_Timer.NewTicker(1, function()
        if self.lureExpires then
          tick(self)
          if Core.RefreshFeatureOptions then Core:RefreshFeatureOptions("fishing", true) end
        end
      end)
    end
    tick(self)
    return
  end
  stopClock(self)
  if active then self.lureText = L("Pole enchant active")
  elseif active == nil or not stock then self.lureText = L("Lure check unavailable")
  elseif stock == 0 then self.lureText = L("No lures left")
  elseif not item then self.lureText = L("No usable lure")
  else self.lureText = L(nextItem and "Apply  %s  |cffffba55+%d|r" or "Next  %s  |cffffba55+%d|r", name(item), item[2]) end
  display(self)
end
