local Core, Constants, Utils = unpack(select(2, ...))
local Hyperlinks = Core:GetModule("Hyperlinks")

local OpenNews = Constants.ACTIONS.OpenNews
local NEWS_LINK = "addon:Sunder:opennews"
local OLD_NEWS_LINK = "garrmission:Sunder:opennews"
local L = function (text) return Core:Localize(text) end

local HYPERLINK_CLICK = Constants.EVENTS.HYPERLINK_CLICK
local HYPERLINK_ENTER = Constants.EVENTS.HYPERLINK_ENTER
local HYPERLINK_LEAVE = Constants.EVENTS.HYPERLINK_LEAVE

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local BattlePetToolTip_ShowLink = BattlePetToolTip_ShowLink
local BattlePetTooltip = BattlePetTooltip
local GameTooltip = GameTooltip
local ShowUIPanel = ShowUIPanel
local strsplit = strsplit
-- luacheck: pop

local linkTypes = {
  item = true,
  enchant = true,
  spell = true,
  quest = true,
  achievement = true,
  currency = true,
  battlepet = true,
}

-- Recipes linked from a profession window can be tracked straight from chat on clients with recipe tracking.
local function showRecipeMenu(recipeID, text)
  local TradeSkill, MenuUtil = _G.C_TradeSkillUI, _G.MenuUtil
  if not (TradeSkill and TradeSkill.SetRecipeTracked and TradeSkill.IsRecipeTracked
    and MenuUtil and MenuUtil.CreateContextMenu) then
    return false
  end
  local name = type(text) == "string" and text:match("%[(.-)%]") or nil
  Core:GetModule("Fonts"):CreateContextMenu(nil, function (_, rootDescription)
    if name then rootDescription:CreateTitle(name) end
    local tracked = TradeSkill.IsRecipeTracked(recipeID, false)
    rootDescription:CreateButton(L(tracked and "Untrack Recipe" or "Track Recipe"), function ()
      TradeSkill.SetRecipeTracked(recipeID, not tracked, false)
    end)
  end)
  return true
end

local function eachElement(rootDescription, text, callback)
  if not rootDescription.EnumerateElementDescriptions then return end
  for _, description in rootDescription:EnumerateElementDescriptions() do
    if _G.MenuUtil.GetElementText(description) == text and description.SetResponder then
      callback(description)
    end
  end
end

-- Menus opened from Sunder links lack the chat frame they came from, and only Blizzard's own menus
-- may write to the clipboard, so these entries are redirected while Sunder handles a click.
function Hyperlinks:ModifyLinkMenus()
  local Menu, MenuUtil = _G.Menu, _G.MenuUtil
  if not (Menu and Menu.ModifyMenu and MenuUtil and MenuUtil.GetElementText) then return end

  local copyText = _G.COPY_CHARACTER_NAME
  local whisperWindowText = _G.MOVE_TO_WHISPER_WINDOW
  local function redirectUnitMenu(_, rootDescription, contextData)
    if not self.handlingClick or not contextData then return end
    Core:GetModule("Fonts"):StyleMenu(rootDescription)
    local name = contextData.name
    -- Battle.net names arrive as protected |K strings that only Blizzard's copy can resolve.
    local copyable = (not _G.canaccessvalue or _G.canaccessvalue(name)) and type(name) == "string"
      and not name:find("|K", 1, true)
    if copyText and copyable then
      eachElement(rootDescription, copyText, function (description)
        description:SetResponder(function ()
          Core:GetModule("ChatCopy"):ShowText(L("Sunder: Copy name"), name)
        end)
      end)
    end
    if copyable then
      local hasInspect=false
      if rootDescription.EnumerateElementDescriptions then
        for _,entry in rootDescription:EnumerateElementDescriptions()do
          if MenuUtil.GetElementText(entry)==(_G.INSPECT or "Inspect")then hasInspect=true;break end
        end
      end
      if not hasInspect then Core.Components.WindowManager:AddInspectAction(rootDescription,name)end
    end
    -- Blizzard moves the conversation out of the menu's chat frame, which Sunder's right-clicks leave empty.
    local chatFrame = self.clickedChatFrame
    if whisperWindowText and chatFrame and _G.FCF_OpenTemporaryWindow then
      eachElement(rootDescription, whisperWindowText, function (description)
        description:SetResponder(function ()
          _G.FCF_OpenTemporaryWindow(contextData.chatType, contextData.chatTarget, chatFrame, true)
        end)
      end)
    end
  end
  for _, which in ipairs({"FRIEND", "FRIEND_OFFLINE", "BN_FRIEND", "BN_FRIEND_OFFLINE", "CHAT_ROSTER", "PLAYER",
    "PARTY", "RAID_PLAYER", "GUILD", "GUILD_OFFLINE", "COMMUNITIES_WOW_MEMBER", "COMMUNITIES_GUILD_MEMBER"}) do
    Menu.ModifyMenu("MENU_UNIT_"..which, redirectUnitMenu)
  end

  local moveText = _G.MOVE_TO_NEW_WINDOW
  local ChatFrameUtil = _G.ChatFrameUtil
  local popOutChat = ChatFrameUtil and ChatFrameUtil.PopOutChat
  if moveText and popOutChat then
    Menu.ModifyMenu("MENU_CHAT_FRAME_CHANNEL", function (_, rootDescription)
      local chatFrame, link = self.clickedChatFrame, self.clickedLink
      if not self.handlingClick or not chatFrame or type(link) ~= "string" then return end
      -- Links read "channel:CHANNEL:2" or "channel:GUILD"; PopOutChat expects the upper-case type.
      local _, chatType, chatTarget = strsplit(":", link)
      if not chatType then return end
      eachElement(rootDescription, moveText, function (description)
        description:SetResponder(function ()
          popOutChat(chatFrame, chatType:upper(), chatTarget)
        end)
      end)
    end)
  end
end

function Hyperlinks:OnInitialize()
  self.state = {}
end

local function readable(value)
  return (not _G.canaccessvalue or _G.canaccessvalue(value))
    and (not _G.issecretvalue or not _G.issecretvalue(value))
end

local function publicString(value)
  return readable(value) and type(value) == "string"
end

function Hyperlinks:HideLinkHint(row, link)
  local state = self.state
  if not row or state.row ~= row or not readable(link) or link and row.hotLink ~= link then return end
  local tooltip = state.tooltip
  row.hotLink, state.row, state.tooltip, state.label = nil, nil, nil, nil
  if row.linkHighlight then row.linkHighlight:Hide() end
  -- The native pet panel also anchors through GameTooltip.
  if tooltip and GameTooltip:IsOwned(row) then tooltip:Hide() end
end

-- The hit rectangle is not a text baseline. A quiet tint behind the
-- characters stays legible across typefaces and wrapped lines.
local function finite(n)
  return readable(n) and type(n)=="number" and math.abs(n)<math.huge
end

local function markLink(state, row, label, region, left, bottom, width, height)
  if not label or not readable(region) or region~=label or not finite(left) or not finite(bottom)
    or not finite(width) or not finite(height) or left<0 or width<=0 or height<3 then return end
  local span, extent=label:GetWidth(), label:GetHeight()
  if not finite(span) or not finite(extent) or span<=left or extent<3 then return end
  -- Native clients can report a negative offset from the top edge.
  if bottom<0 then bottom=extent+bottom end
  if bottom<0 or bottom>=extent then return end
  height=math.min(height,extent)
  if not row.linkHighlight then
    row.linkHighlight=row:CreateTexture(nil,"BORDER")
    row.linkHighlight:SetColorTexture(1,.76,.37,.18)
  end
  local fill=row.linkHighlight
  fill:ClearAllPoints()
  fill:SetPoint("BOTTOMLEFT",label,"BOTTOMLEFT",left,math.min(bottom,extent-height))
  fill:SetSize(math.min(width,span-left),height)
  fill:Show()
  state.label,state.width,state.height=label,span,extent
  state.face,state.size,state.flags=label:GetFont()
  return true
end

function Hyperlinks:RefreshLinkHint(row)
  local state = self.state
  if state.row ~= row or not state.label then return end
  local face, size, flags = state.label:GetFont()
  local span, extent = state.label:GetWidth(), state.label:GetHeight()
  if not finite(span) or not finite(extent) or span ~= state.width or extent ~= state.height
    or face ~= state.face or size ~= state.size or flags ~= state.flags then
    self:HideLinkHint(row)
  end
end

function Hyperlinks:ShowLinkHint(row, link, text, label, region, left, bottom, width, height)
  if not row or not publicString(link) or not publicString(text) then return end
  local kind = link:match("^([^:]+):")
  local web = kind == "sunderweb"
  if web then
    if not Core:GetModule("TextProcessing"):WebAddressFromLink(link, text) then return end
  elseif not linkTypes[kind] and kind ~= "player" and kind ~= "BNplayer" and kind ~= "channel" then
    return
  end

  local state = self.state
  if state.row then self:HideLinkHint(state.row) end
  local marked = markLink(state, row, label, region, left, bottom, width, height)
  local hint = Core.db.profile.mouseOverTooltips and (web or linkTypes[kind])
  if not marked and not hint then return end
  state.row, row.hotLink = row, link
  if not hint then return true end
  local tooltip = GameTooltip
  if kind == "battlepet" then
    if not BattlePetTooltip or not BattlePetToolTip_ShowLink then return end
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
    if not BattlePetToolTip_ShowLink(text) then return end
    tooltip = BattlePetTooltip
  else
    if kind ~= "sunderweb" then ShowUIPanel(GameTooltip) end
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
    if kind == "sunderweb" then
      GameTooltip:AddLine(L("Copy web address"), 1, 1, 1)
    else
      GameTooltip:SetHyperlink(link)
    end
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
    GameTooltip:Show()
  end
  state.tooltip = tooltip
  return true
end

function Hyperlinks:NewsLink()
  return Utils.addonLink("opennews",L("See what's new"))
end

function Hyperlinks:OnEnable()
  -- Older notices may still be present in retained chat. Leave unrelated
  -- links to the game, including real missions and other addons' actions.
  _G.hooksecurefunc("SetItemRef", function(link,_,button)
    if _G.canaccessvalue and not _G.canaccessvalue(link) then return end
    if link == NEWS_LINK or link == OLD_NEWS_LINK then Core:Dispatch(OpenNews())
    elseif button=="LeftButton" and type(link)=="string" and link:find(":Sunder:history:",1,true) then
      Utils.reviewHistory(link)
    end
  end)

  Core:Subscribe(HYPERLINK_CLICK, function (payload)
    local link, text, button, chatFrame = unpack(payload)
    local accessible = publicString(link)
    if accessible and link:sub(1,10) == "sunderweb:" then
      if not publicString(text) then return end
      local address = Core:GetModule("TextProcessing"):WebAddressFromLink(link, text)
      if address and button == "LeftButton" then Core:GetModule("ChatCopy"):ShowWebAddress(address) end
      return
    end
    if accessible and button == "RightButton" and publicString(text) then
      local recipeID = tonumber(link:match("^enchant:(%d+)"))
      if recipeID and showRecipeMenu(recipeID, text) then return end
    end

    -- Right-click menus would anchor to the hidden native chat frame and not show, so only
    -- left clicks receive it. The channel menu gets it below for "Move to New Window".
    self.clickedChatFrame, self.clickedLink = chatFrame, accessible and link or nil
    self.handlingClick = true
    -- Use global reference in case some addon has hooked into it for custom
    -- hyperlinks (e.g. Mythic Dungeon Tools, Prat)
    local ok, err = pcall(_G.SetItemRef, link, text, button, button ~= "RightButton" and chatFrame or nil)
    self.handlingClick = false
    if not ok then _G.geterrorhandler()(err) end
  end)

  self:ModifyLinkMenus()

  Core:Subscribe(HYPERLINK_ENTER, function (payload)
    self:ShowLinkHint(payload[3], payload[1], payload[2], payload[3].text, payload[4], payload[5], payload[6], payload[7], payload[8])
  end)

  Core:Subscribe(HYPERLINK_LEAVE, function (payload)
    self:HideLinkHint(payload[2], payload[1])
  end)
end
