local Core=unpack(select(2,...))
local T=Core:GetModule("TradeChat")
local L=Core.Translate or string.format

local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and (not issecretvalue or not issecretvalue(value))
end

-- The board replaces a seller on GUID conflict. Even a retained seller can
-- lose an individual post through expiry or eviction while a menu is open.
function T:ValidTradeSeller(seller,post)
  if not seller or not post or not readable(seller.guid) or not readable(seller.name)
    or self:GetBoard():Seller(seller.key,GetTime())~=seller then return false end
  for _,current in ipairs(seller.posts) do
    if post==current then return true end
  end
  return false
end

local function active(seller,post)
  return T.room and not T.room.minimized and T:IsTradeOpen() and T.tradeView and T.tradeView:IsVisible()
    and T:ValidTradeSeller(seller,post) and Core.Whitelist:Identity(seller.name)==seller.key
end

function T:WhisperTradeSeller(seller,post)
  if InCombatLockdown() or not active(seller,post) then return false end
  local whispers=Core:GetModule("Whispers")
  local key=seller.name:lower()
  -- OpenSavedFavorite also rechecks the native target on its deferred move.
  -- Reject a pooled native frame whose old record still points at this name.
  for frame,record in pairs(whispers.records or {}) do
    if frame.inUse and record.key==key and whispers:Key(frame)~=key then return false end
  end
  whispers:OpenSavedFavorite({key=key,target=seller.name})
  return true
end

function T:HideTradeSeller(seller,post)
  if not active(seller,post) or not self:GetBoard():SetHidden(seller.key,not seller.hidden) then return false end
  if seller.hidden then
    for _,offer in ipairs(seller.posts) do self:AcknowledgeTradeMatches(offer,true) end
    self:RefreshTradeSignal()
  end
  local guild=Core:GetModule("GuildChat",true)
  if guild and guild.MemberActivityChanged then guild:MemberActivityChanged() end
  self:AfterTradeHide(seller,post)
  return true
end

local function invitePermission(seller)
  local party=C_PartyInfo
  if InCombatLockdown() or not party or not party.InviteUnit or not party.CanInvite then return false end
  local allowed=party.CanInvite()
  local full=party.IsPartyFull and party.IsPartyFull()
  if not readable(allowed) or not allowed or not readable(full) or full then return false end
  local guid=UnitGUID("player")
  if not readable(guid) or guid and guid==seller.guid or Core.Whitelist:UnitIdentity("player")==seller.key then return false end
  local member=UnitInParty and UnitInParty(seller.name)
  local raid=UnitInRaid and UnitInRaid(seller.name)
  if not readable(member) or member or not readable(raid) or raid then return false end
  if not GetDisplayedInviteType then return true end
  local display=GetDisplayedInviteType(seller.guid)
  return readable(display) and display=="INVITE"
end

-- Group state can be unavailable during a transition. Only Invite depends
-- on these optional APIs. Check it again on click without deferring an invite.
local function canInvite(seller)
  local ok,allowed=pcall(invitePermission,seller)
  return ok and allowed==true
end

function T:TradePlayerMenu(owner,seller,post)
  if not owner or not active(seller,post) then return false end
  local board,room,v,profile=self:GetBoard(),self.room,self.tradeView,Core.db.profile
  local name,guid,hidden=seller.name,seller.guid,seller.hidden
  local detail,scope,query,item=v.detail,v.scope,v.query,v.itemID
  local age,match=self.shortTradeAge,v.match
  local function current()
    return self.room==room and self.tradeView==v and Core.db.profile==profile
      and owner:IsVisible() and owner.seller==seller and owner.post==post
      and v.detail==detail and v.scope==scope and v.query==query and v.itemID==item
      and self.shortTradeAge==age and v.match==match
      and active(seller,post) and self:GetBoard()==board
      and seller.name==name and seller.guid==guid and seller.hidden==hidden
  end
  if not current() then return false end
  Core:GetModule("Fonts"):CreateContextMenu(owner,function(_,menu)
    if not current() then return end
    menu:CreateTitle(name)
    menu:CreateButton(L("Whisper"),function()
      if current() then self:WhisperTradeSeller(seller,post) end
    end)
    if canInvite(seller) then
      menu:CreateButton(L("Invite"),function()
        if current() and canInvite(seller) then C_PartyInfo.InviteUnit(name) end
      end)
    end
    menu:CreateButton(L("Copy player name"),function()
      if current() then Core:GetModule("ChatCopy"):ShowText(L("Sunder: Copy name"),name) end
    end)
    menu:CreateButton(L(hidden and "Restore" or "Hide from Trade"),function()
      if current() then self:HideTradeSeller(seller,post) end
    end)
  end)
  return true
end
