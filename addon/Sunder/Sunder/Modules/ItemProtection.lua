local Core=unpack(select(2,...))
local L = Core.Translate or string.format
local P=Core:GetModule("ItemProtection")
Core.defaults.profile.itemProtection={enabled=true,tooltip=true,bagControls=true,alwaysShowControls=false}
_G.BINDING_HEADER_SUNDER="Sunder"
_G.BINDING_NAME_ROTBOT_FOREVER_PROTECT_ITEM=L("Toggle item protection (previous binding)")
_G.BINDING_NAME_SUNDER_PROTECT_ITEM=L("Toggle protection for the item under the cursor")
_G.BINDING_NAME_SUNDER_OPEN_CHAT=L("Open the selected chat")
_G.BINDING_NAME_SUNDER_OPEN_CHAT_SLASH=L("Start a chat command")

local function accessible(value)
  if _G.canaccessvalue then return _G.canaccessvalue(value) end
  return not _G.issecretvalue or not _G.issecretvalue(value)
end
local function guid(value) return accessible(value) and type(value)=="string" and value~="" and not value:find("|",1,true) end
local function sameCopy(location,id)
  local ok,current=pcall(C_Item.GetItemGUID,location)
  return ok and accessible(current) and current==id
end
local function cfg() return Core.db.profile.itemProtection end
function P:Records()
  Core.db.char.protectedItems=Core.db.char.protectedItems or {}
  return Core.db.char.protectedItems
end
function P:Available()
  return C_Item and C_Item.GetItemGUID and C_Item.LockItem and C_Item.UnlockItem and C_Item.IsLocked
    and ItemLocation and ItemLocation.CreateFromBagAndSlot and C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerNumSlots
end
function P:Notify(text)
  Core:GetModule("Config"):Print(text)
end
function P:Slot(bag,slot)
  if not self:Available() or type(bag)~="number" or type(slot)~="number" or bag<0 or bag>5 or slot<1 then return end
  local info=C_Container.GetContainerItemInfo(bag,slot)
  if not accessible(info) then return nil,false end
  if info==nil then return end
  if type(info)~="table" or not accessible(info.itemID) or not info.itemID then return nil,false end
  local location=ItemLocation:CreateFromBagAndSlot(bag,slot)
  local ok,id=pcall(C_Item.GetItemGUID,location)
  if not ok or not guid(id) then return nil,false end
  return {guid=id,bag=bag,slot=slot,location=location,info=info}
end
function P:Inventory()
  local out,complete={},true
  if not self:Available() then return out,false end
  for bag=0,5 do
    local count=C_Container.GetContainerNumSlots(bag)
    if not accessible(count) or type(count)~="number" then count=0;complete=false end
    for slot=1,count do
      local ok,item,readable=pcall(self.Slot,self,bag,slot)
      if not ok or readable==false then complete=false
      elseif item then out[item.guid]=item end
    end
  end
  return out,complete
end
function P:IsLocked(location)
  if not C_Item or not C_Item.IsLocked then return nil end
  local ok,locked=pcall(C_Item.IsLocked,location)
  if ok and accessible(locked) and type(locked)=="boolean" then return locked end
  return nil
end
-- Only a confirmed transition from unlocked to locked grants ownership.
-- A failed read can hide another addon's lock.
function P:EnsureLock(item)
  local id=item.guid
  self.errors[id]=nil
  local locked=self:IsLocked(item.location)
  if locked==nil or not sameCopy(item.location,id) then return "Native lock status unavailable" end
  if not locked then
    self.owned[id]=nil
    local ok,err=pcall(C_Item.LockItem,item.location)
    local confirmed
    if ok then
      confirmed=self:IsLocked(item.location)
      -- Retry only an unavailable confirmation on the same copy, never the
      -- initial read or the write. A readable false is a failed lock.
      if confirmed==nil and sameCopy(item.location,id) then confirmed=self:IsLocked(item.location) end
      if confirmed==nil or not sameCopy(item.location,id) then return "Native lock status unavailable" end
    end
    if not confirmed then
      self.errors[id]=ok and L("Client did not apply the native lock.") or tostring(err)
      return "Not locked"
    end
  elseif not self.owned[id] then
    return "Item busy; waiting for our lock"
  end
  self.owned[id]=item
  return "Native lock active"
end
-- Look beyond the cached bag slot if the copy moved before BAG_UPDATE.
-- An incomplete scan cannot establish that the item is absent.
local function movedLocation(self,id)
  if C_Item.GetItemLocation then
    local ok,location=pcall(C_Item.GetItemLocation,id)
    if not ok or not accessible(location) then return nil,false end
    if location then return location,sameCopy(location,id) end
  end
  local ok,items,complete=pcall(self.Inventory,self)
  if not ok then return nil,false end
  if items[id] then return items[id].location,true end
  return nil,complete
end
function P:Release(id)
  local owned=self.owned and self.owned[id]
  if not owned then return true end
  -- Never unlock an unrelated item that has since occupied this slot.
  if not C_Item or not C_Item.GetItemGUID or not C_Item.IsLocked then return false end
  local ok,current=pcall(C_Item.GetItemGUID,owned.location)
  if not ok or not accessible(current) then return false end
  local location,byGUID=owned.location,nil
  if current~=id then
    local resolved
    location,resolved=movedLocation(self,id)
    if not resolved then return false end
    byGUID=C_Item.UnlockItemByGUID
    if not location and not byGUID then
      self.errors[id]=L("The protected copy is no longer in its original slot.")
      return false
    end
  end
  local locked=true
  if location then
    locked=self:IsLocked(location)
    if locked==nil or not sameCopy(location,id) then return false end
  end
  if locked then
    local called,result=pcall(byGUID or C_Item.UnlockItem,byGUID and id or location)
    if not called then self.errors[id]=L("Could not release native lock: %s",tostring(result));return false end
    -- The native functions normally return nothing. Only an absent item
    -- leaves us without a location where we can confirm the release.
    if not accessible(result) or result==false
      or (location and (self:IsLocked(location)~=false or not sameCopy(location,id))) then
      self.errors[id]=L("Could not confirm that the native lock was released.")
      return false
    end
  end
  self.owned[id]=nil;self.errors[id]=nil
  return true
end
local function refreshLocks(self)
  local records=self:Records()
  if not cfg().enabled or not self:Available() then
    self.inventory=nil
    self.status={}
    if not cfg().enabled then
      for id in pairs(self.owned) do
        if not self:Release(id) then self.status[id]="Could not confirm unlock" end
      end
    else
      for id in pairs(records) do self.status[id]="Native lock status unavailable" end
    end
    return
  end
  local inventory,complete=self:Inventory();self.inventory=inventory
  for id in pairs(self.owned) do if not records[id] then self:Release(id) end end
  for id,record in pairs(records) do
    local item=inventory[id]
    if item then
      if accessible(item.info.hyperlink) and type(item.info.hyperlink)=="string" then record.link=item.info.hyperlink end
      self.status[id]=self:EnsureLock(item)
    else
      self.status[id]=complete and "Not currently in your bags" or "Checking item location"
    end
  end
end
function P:Refresh()
  if not Core.db or self.refreshing then return end
  self.owned=self.owned or {};self.errors=self.errors or {};self.status=self.status or {}
  self.refreshing=true
  local ok,err=pcall(refreshLocks,self)
  self.refreshing=nil
  if not ok then
    self.lastError=tostring(err)
    self.inventory=nil;self.status={}
    error(err,0)
  end
  self.lastError=nil
end
local function refreshOptions()
  if Core.RefreshFeatureOptions then Core:RefreshFeatureOptions("itemProtection") end
end
function P:Schedule(discover)
  if self.shuttingDown then return end
  if discover then self.discoveryPending=true end
  if self.scheduled then return end
  self.scheduled=true
  C_Timer.After(.15,function()
    self.scheduled=nil
    if self.shuttingDown then return end
    local ok,err=pcall(self.Refresh,self)
    if not ok then self.lastError=tostring(err) end
    if self.discoveryPending and cfg().enabled and not InCombatLockdown() then
      self.discoveryPending=nil
      self:DiscoverButtons()
    end
    self:UpdateBadges()
    refreshOptions()
  end)
end
function P:Protect(id)
  if not cfg().enabled then return self:Notify(L("Enable Item Protection first.")) end
  if not self:Available() then return self:Notify(L("This client does not expose the required native item-lock APIs.")) end
  if InCombatLockdown() then return self:Notify(L("Change item protection after combat.")) end
  if not guid(id) then return end
  local item=self:Inventory()[id]
  if not item then return self:Notify(L("That item is no longer in your bags. Select it again.")) end
  local record={itemID=item.info.itemID}
  if accessible(item.info.hyperlink) and type(item.info.hyperlink)=="string" then record.link=item.info.hyperlink end
  self:Records()[id]=record
  self:Refresh()
  refreshOptions()
  if self.owned[id] and self:IsLocked(item.location) then self:Notify(L("Native lock applied. Unprotect this copy before moving or using it."))
  else self:Notify(L("Item saved, but not locked yet: %s",self.errors[id] or L(self.status[id] or "item busy"))) end
end
function P:Unprotect(id)
  if InCombatLockdown() then return self:Notify(L("Change item protection after combat.")) end
  self.errors=self.errors or {};self.owned=self.owned or {}
  if not self:Release(id) then return self:Notify(L("Native lock could not be released. Protection remains saved.")) end
  self:Records()[id]=nil
  if self.status then self.status[id]=nil end
  refreshOptions()
  self:Notify(L("Item protection removed."))
end
function P:Toggle(id)
  if self:Records()[id] then self:Unprotect(id) else self:Protect(id) end
end
local function buttonVisible(button)
  if button.IsVisible then return button:IsVisible() end
  return button.IsShown and button:IsShown()
end
function P:Hovered()
  local hover=self.hover
  if not hover or not GameTooltip or not GameTooltip:IsShown() then return end
  local owner,button=GameTooltip:GetOwner(),hover.button
  -- SetBagItem and our sibling padlock can own successive tooltips on different copies.
  if not owner or owner~=hover.owner or not self:IsBagButton(button) or not buttonVisible(button) then return end
  if owner~=button then
    if not self.badges or self.badges[button]~=owner or not buttonVisible(owner)
      or owner.copyGUID~=hover.guid or owner.saved~=hover.saved then return end
  end
  if not owner.IsMouseOver or not owner:IsMouseOver() then return end
  local ok,item=pcall(self.ButtonItem,self,button)
  if ok and item and item.bag==hover.bag and item.slot==hover.slot and item.guid==hover.guid
    and hover.saved==(not not self:Records()[item.guid]) then return item.guid end
end
function P:ToggleHovered()
  if CursorHasItem and CursorHasItem() then return self:Notify(L("Clear your cursor before changing item protection.")) end
  local id=self:Hovered()
  if not id then return self:Notify(L("Hover a bag item, then use the Sunder item-protection key binding. You can also select an item in /sunder items.")) end
  self:Toggle(id)
end
_G.SunderToggleHoveredItem=function() P:ToggleHovered() end
function P:OnTooltip(tooltip,bag,slot)
  if tooltip~=GameTooltip then return end
  local owner=tooltip:GetOwner()
  if not InCombatLockdown() and owner and self:IsBagButton(owner) and not (self.badges and self.badges[owner]) then
    self.badges=self.badges or {};self:AddBadge(owner)
  end
  local ok,item=pcall(self.Slot,self,bag,slot)
  self.hover=ok and item and {owner=owner,button=owner,bag=bag,slot=slot,guid=item.guid,saved=not not self:Records()[item.guid]} or nil
  if not ok or not item or not cfg().tooltip or not self:Records()[item.guid] then return end
  tooltip:AddLine(" ")
  if cfg().enabled and self.owned[item.guid] and self:IsLocked(item.location) then
    tooltip:AddLine(L("Sunder: Native item lock active"),1,.8,.35)
    tooltip:AddLine(L("Unprotect before moving or using this copy."),.72,.76,.82)
  else tooltip:AddLine(L("Sunder: Saved for protection — lock not active"),1,.45,.25) end
  tooltip:Show()
end
function P:Candidates()
  local values={__choose=L("Choose an item…")}
  for id,item in pairs(self:Inventory()) do
    if not self:Records()[id] then
      local name=accessible(item.info.hyperlink) and item.info.hyperlink or L("Item %s",tostring(item.info.itemID))
      values[id]=L("%s  (bag %d, slot %d)",name,item.bag,item.slot)
    end
  end
  return values
end
-- A saved copy or a cached successful lock alone cannot confirm current protection.
local function savedState(self,id)
  if not self:Available() then return "Native lock status unavailable" end
  local state=self.status and self.status[id]
  if not cfg().enabled then
    return state=="Could not confirm unlock" and state or "Protection disabled"
  end
  local item=self.inventory and self.inventory[id]
  if item and not sameCopy(item.location,id) then return "Checking item location" end
  if state=="Native lock active" then
    local locked=item and self.owned and self.owned[id] and self:IsLocked(item.location)
    if item and not sameCopy(item.location,id) then return "Checking item location" end
    if not locked then return "Lock not confirmed",item end
  end
  return state or "Checking native lock",item
end
local function savedCounts()
  local saved,active=0,0
  for id in pairs(Core.db.char.protectedItems or {}) do
    saved=saved+1
    if cfg().enabled and savedState(P,id)=="Native lock active" then active=active+1 end
  end
  return saved,cfg().enabled and saved-active or 0
end
local function protectionSummary()
  local saved,attention=savedCounts()
  if saved==0 then return "Protect one copy of an item without locking other copies." end
  if not cfg().enabled then return L("Saved copies: %d. Protection is off.",saved) end
  if attention==0 then return L("Saved copies: %d. Active locks: %d.",saved,saved) end
  return L("Saved copies: %d. Active locks: %d. Needs attention: %d.",saved,saved-attention,attention)
end
function P:SavedValues(attentionOnly)
  -- Ace sorts multiselect keys. Number matching names in that same order
  -- before filtering, including links whose hidden item payloads differ.
  local ids,values,keys,counts={},{},{},{}
  for id,record in pairs(self:Records()) do
    local name=record.link
    if not name or name=="" then name=L("Item %s",tostring(record.itemID or "…")) end
    local key=name:match("|h(.-)|h") or name
    ids[#ids+1]=id
    values[id],keys[id]=name,key
    counts[key]=(counts[key] or 0)+1
  end
  table.sort(ids)
  local seen={}
  for _,id in ipairs(ids) do
    local name,key=values[id],keys[id]
    if counts[key]>1 then
      seen[key]=(seen[key] or 0)+1
      name=name.." #"..seen[key]
    end
    local state,item=savedState(self,id)
    if not attentionOnly or (cfg().enabled and state~="Native lock active") then
      state=L(state)
      values[id]=item and L("%s (bag %d, slot %d) — %s",name,item.bag,item.slot,state)
        or L("%s — %s",name,state)
    else
      values[id]=nil
    end
  end
  return values,ids
end
local function attentionDetails()
  local lines={}
  local values,ids=P:SavedValues(true)
  for _,id in ipairs(ids) do
    if values[id] then lines[#lines+1]=values[id] end
  end
  if #lines==0 then return "" end
  lines[#lines+1]=L("Read-only view. Manage protection under All copies.")
  return table.concat(lines,"\n\n")
end
-- Independent controls: never replace or modify a secure bag button's click scripts.
function P:IsBagButton(button)
  if not button or button.IsForbidden and button:IsForbidden() or not button.GetID then return false end
  if type(button.GetBagID)=="function" then return true end
  -- Forever/Ellesmere also uses legacy container templates: bag ID on the parent.
  if not button.IsObjectType or not button:IsObjectType("ItemButton") then return false end
  local parent=button:GetParent()
  for i=1,5 do
    if not parent then break end
    local name=parent:GetName()
    if parent==_G.EUI_Bags or parent==_G.EUI_BagsReagent or name and (name:match("^ContainerFrame") or name=="EUI_MainBagFrame" or name=="EUI_ReagentBagFrame") then return true end
    parent=parent:GetParent()
  end
  return false
end
function P:ButtonItem(button)
  if not button or not button.GetID then return end
  local ok,bag
  if type(button.GetBagID)=="function" then ok,bag=pcall(button.GetBagID,button)
  else
    local parent=button:GetParent()
    if parent and parent.GetID then ok,bag=pcall(parent.GetID,parent) end
  end
  local good,slot=pcall(button.GetID,button)
  if ok and good then return self:Slot(bag,slot) end
end
function P:DiscoverButtons()
  if not EnumerateFrames or InCombatLockdown() then return end
  self.badges=self.badges or {}
  -- Collect first: creating new frames while enumerating can invalidate traversal.
  local pending={};local button=EnumerateFrames()
  while button do
    local ok,isBag=pcall(self.IsBagButton,self,button)
    if ok and isBag and not self.badges[button] then pending[#pending+1]=button end
    button=EnumerateFrames(button)
  end
  for _,candidate in ipairs(pending) do
    local ok,err=pcall(self.AddBadge,self,candidate)
    if not ok then self.lastError=L("Bag control: %s",tostring(err)) end
  end
end
local function showBadgeTooltip(badge)
  local saved=badge.saved
  GameTooltip:SetOwner(badge,"ANCHOR_RIGHT")
  GameTooltip:AddLine(saved and L("Unprotect item") or L("Protect item"),1,.82,.4)
  GameTooltip:AddLine(saved and L("Click to remove protection from this copy.") or L("Click to lock this copy in your bags."),.8,.82,.86)
  if saved and not badge.confirmed then GameTooltip:AddLine(L("Lock not confirmed"),1,.45,.2) end
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  P.hover={owner=badge,button=badge.itemButton,bag=badge.copyBag,slot=badge.copySlot,guid=badge.copyGUID,saved=saved}
end
local function updateBadgeState(badge,item,record)
  local saved=not not record
  local active=saved and P.owned and P.owned[item.guid] and P:IsLocked(item.location)
  if badge.copyGUID==item.guid and badge.saved==saved and badge.copyBag==item.bag and badge.copySlot==item.slot then
    if badge.confirmed==active then return end
  else
    badge.pressedGUID=nil
  end
  badge.copyGUID,badge.saved,badge.confirmed=item.guid,saved,active
  badge.copyBag,badge.copySlot=item.bag,item.slot
  badge.icon:SetTexture("Interface\\AddOns\\Sunder\\Media\\"..(saved and "ItemLocked" or "ItemUnlocked"))
  badge.icon:SetVertexColor(1,active and .82 or saved and .42 or .85,active and .32 or saved and .15 or .9)
  return true
end
function P:AddBadge(itemButton)
  local badge=CreateFrame("Button",nil,itemButton:GetParent())
  badge.itemButton=itemButton
  badge:SetSize(16,16)
  badge:SetPoint("TOPRIGHT",itemButton,"TOPRIGHT",-1,-1)
  badge:EnableMouse(true)
  if badge.SetPropagateMouseClicks then badge:SetPropagateMouseClicks(false) end
  badge:RegisterForClicks("LeftButtonUp")
  local icon=badge:CreateTexture(nil,"OVERLAY")
  icon:SetAllPoints();badge.icon=icon
  local manager=Core.Components.WindowManager
  badge:SetScript("OnMouseDown",function(_,mouseButton)
    badge.pressedGUID=nil
    if mouseButton~="LeftButton" then return end
    local item=self:ButtonItem(itemButton)
    if not item then badge:Hide();return end
    local saved=not not self:Records()[item.guid]
    -- Bag reflow can precede the next badge refresh. Never accept a different displayed action.
    if badge.copyGUID and (badge.copyGUID~=item.guid or badge.saved~=saved) then
      self:UpdateBadges()
      return
    end
    badge.pressedGUID,badge.pressedSaved=item.guid,saved
  end)
  badge:SetScript("OnClick",function(_,mouseButton)
    if mouseButton~="LeftButton" then return end
    local item=self:ButtonItem(itemButton)
    local id,saved=badge.pressedGUID,badge.pressedSaved
    badge.pressedGUID=nil
    if item and item.guid==id and saved==(not not self:Records()[id]) then
      if CursorHasItem and CursorHasItem() then self:Notify(L("Clear your cursor before changing item protection."))
      else self:Toggle(id) end
    end
    self:UpdateBadges()
  end)
  badge:SetScript("OnEnter",function()
    local item=self:ButtonItem(itemButton)
    if not item then badge:Hide();return end
    updateBadgeState(badge,item,self:Records()[item.guid])
    showBadgeTooltip(badge)
  end)
  local function retireTooltip()
    if self.hover and self.hover.owner==badge then self.hover=nil end
    manager:HideOwnedTooltip(badge)
  end
  badge:SetScript("OnLeave",retireTooltip)
  badge:SetScript("OnHide",function()
    badge.copyGUID,badge.pressedGUID=nil,nil
    retireTooltip()
  end)
  badge:Hide();self.badges[itemButton]=badge
  -- Reused bag buttons can reappear without a native bag-open event.
  if itemButton.HookScript then
    itemButton:HookScript("OnHide",function()
      if self.hover and self.hover.button==itemButton then self.hover=nil end
      badge:Hide()
    end)
    itemButton:HookScript("OnShow",function()
      if self.badgeDriver and not self.shuttingDown and cfg().enabled then self.badgeDriver:Show() end
    end)
  end
  if self.badgeDriver and not self.shuttingDown and cfg().enabled then self.badgeDriver:Show() end
end
function P:UpdateBadges()
  local active=cfg().enabled and not self.shuttingDown and not InCombatLockdown()
  local polling=false
  for button,badge in pairs(self.badges or {}) do
    local shown=active and buttonVisible(button)
    if shown then polling=true end
    local item=shown and self:ButtonItem(button)
    local saved=item and self:Records()[item.guid]
    local visible=item
      and (saved or cfg().bagControls~=false and (cfg().alwaysShowControls or button:IsMouseOver() or badge:IsMouseOver()))
    if visible then
      local changed=updateBadgeState(badge,item,saved)
      badge:SetFrameStrata(button:GetFrameStrata())
      badge:SetFrameLevel(button:GetFrameLevel()+30)
      badge:Show()
      if changed then Core.Components.WindowManager:RefreshOwnedTooltip(badge,showBadgeTooltip) end
    else badge:Hide() end
  end
  if self.badgeDriver then self.badgeDriver:SetShown(polling) end
end
-- Native bank cleanup can reject an unrelated client-side backpack lock.
-- Keep this exception synchronous and bank-only; never suspend locks for bag sort,
-- vendor, trade, pickup, or for the duration of an asynchronous operation.
function P:WithBankSortLocks(sort,...)
  local bankVisible=self.bankOpen or BankFrame and BankFrame:IsShown() or _G.EUI_Bank and _G.EUI_Bank:IsShown()
  if self.bankSortInProgress or self.refreshing or self.shuttingDown or not cfg().enabled or not self:Available()
    or not bankVisible or InCombatLockdown() or CursorHasItem and CursorHasItem() then return sort(...) end
  local inventory=self:Inventory()
  local release={}
  for id in pairs(self.owned or {}) do
    local item=inventory[id]
    if item and self:Records()[id] and self:IsLocked(item.location) then release[#release+1]=item end
  end
  if #release==0 then return sort(...) end
  self.bankSortInProgress=true
  local function pack(...)return {n=select("#",...),...}end
  local args=pack(...)
  local result=pack(pcall(function()
    for _,item in ipairs(release) do
      -- Refresh the owned location by GUID; stale slot numbers never identify a lock.
      self.owned[item.guid]=item
      if not self:Release(item.guid) or self:IsLocked(item.location) then
        self:Notify(L("Bank sort paused: an item lock could not be released."))
        return
      end
    end
    return sort(unpack(args,1,args.n))
  end))
  -- Finally: restore saved protection before returning to the UI, even if sort throws.
  -- Restore directly first, so a failure in the broader refresh cannot strand a lock.
  for _,item in ipairs(release) do
    if cfg().enabled and not self.shuttingDown and self:Records()[item.guid] then
      local ok,current=pcall(self.Slot,self,item.bag,item.slot)
      if not ok or not current or current.guid~=item.guid then
        local scanned,all=pcall(self.Inventory,self);current=scanned and all[item.guid] or nil
      end
      if current then self:EnsureLock(current) end
    end
  end
  local restored,err=pcall(self.Refresh,self)
  self.bankSortInProgress=nil
  if not restored then
    self.refreshing=nil
    self.lastError=L("Restoring item locks after bank sort: %s",tostring(err))
    self:Notify(self.lastError);self:Schedule()
  else
    for _,item in ipairs(release) do
      if self:Records()[item.guid] and not self.owned[item.guid] then
        self:Notify(L("An item could not be relocked after bank sort. Check Item Protection status."));break
      end
    end
  end
  if not result[1] then error(result[2],0) end
  return unpack(result,2,result.n)
end
function P:InstallBankSortCompatibility()
  self.bankSortHooks=self.bankSortHooks or {}
  for _,name in ipairs({"SortBank","SortBankBags","SortAccountBankBags"}) do
    if not self.bankSortHooks[name] and C_Container and type(C_Container[name])=="function" then
      local original=C_Container[name]
      local wrapper=function(...)
        -- Unknown/secret bank-type arguments retain the native path without unlocking.
        if name=="SortBank" then
          local kind=select(1,...);local types=Enum and Enum.BankType
          if not accessible(kind) or type(kind)~="number" or not types or kind~=types.Character and kind~=types.Account then return original(...) end
        end
        return self:WithBankSortLocks(original,...)
      end
      self.bankSortHooks[name]={original=original,wrapper=wrapper}
      C_Container[name]=wrapper
    end
  end
end
function P:RemoveBankSortCompatibility()
  for name,hook in pairs(self.bankSortHooks or {}) do
    if C_Container and C_Container[name]==hook.wrapper then C_Container[name]=hook.original end
  end
  self.bankSortHooks=nil;self.bankOpen=nil
end
function P:OnEnable()
  self.shuttingDown=nil;self:InstallBankSortCompatibility();self.owned={};self.errors={};self.status={}
  local events=CreateFrame("Frame");self.events=events
  for _,event in ipairs({"BAG_UPDATE_DELAYED","BAG_OPEN","BAG_CLOSED","ITEM_LOCK_CHANGED","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","MERCHANT_SHOW","MERCHANT_CLOSED","TRADE_SHOW","TRADE_CLOSED","ADDON_LOADED","BANKFRAME_OPENED","BANKFRAME_CLOSED"}) do events:RegisterEvent(event) end
  events:RegisterEvent("PLAYER_LOGOUT")
  events:SetScript("OnEvent",function(_,event)
    if event=="MERCHANT_SHOW"then self.merchantOpen=true;self:Refresh()
    elseif event=="MERCHANT_CLOSED"then self.merchantOpen=nil
    elseif event=="TRADE_SHOW"then self.tradeOpen=true;self:Refresh()
    elseif event=="TRADE_CLOSED"then self.tradeOpen=nil
    elseif event=="BANKFRAME_OPENED" then self.bankOpen=true
    elseif event=="BANKFRAME_CLOSED" then self.bankOpen=nil
    elseif event=="PLAYER_LOGOUT" then
      self.shuttingDown=true
      for id in pairs(self.owned) do self:Release(id) end
    else
      self:Schedule(event=="PLAYER_ENTERING_WORLD" or event=="BAG_OPEN" or event=="ADDON_LOADED" or event=="PLAYER_REGEN_ENABLED")
    end
  end)
  if GameTooltip and GameTooltip.SetBagItem then hooksecurefunc(GameTooltip,"SetBagItem",function(tooltip,bag,slot) self:OnTooltip(tooltip,bag,slot) end) end
  Core.db.RegisterCallback(self,"OnDatabaseShutdown",function() for id in pairs(self.owned) do self:Release(id) end end)
  for _,event in ipairs({"OnProfileChanged","OnProfileCopied","OnProfileReset"}) do
    Core.db.RegisterCallback(self,event,function() self:Refresh();self:Schedule(true) end)
  end
  if not self.bagOpenHooks then
    self.bagOpenHooks=true
    for _,name in ipairs({"OpenAllBags","ToggleAllBags","ToggleBag","OpenBag"}) do
      if type(_G[name])=="function" then hooksecurefunc(name,function()self:Schedule(true)end) end
    end
  end
  if not self.badgeDriver then
    self.badgeDriver=CreateFrame("Frame")
    local elapsed=0
    self.badgeDriver:SetScript("OnUpdate",function(_,dt)
      elapsed=elapsed+dt
      if elapsed<.1 then return end
      elapsed=0;local ok,err=pcall(self.UpdateBadges,self)
      if not ok then self.badgeDriver:Hide();self.lastError=L("Bag control: %s",tostring(err)) end
    end)
  end
  self.badgeDriver:Hide()
  self:Schedule(true)
end
function P:OnDisable()
  self.shuttingDown=true
  self:RemoveBankSortCompatibility()
  if self.badgeDriver then self.badgeDriver:Hide() end
  for _,badge in pairs(self.badges or {}) do badge:Hide() end
  if self.events then self.events:UnregisterAllEvents() end
  for id in pairs(self.owned or {}) do self:Release(id) end
end
local function controlsDisabled()
  return not cfg().enabled or InCombatLockdown() or not P:Available()
end

local function resetOptions()
  local settings={}
  for key,value in pairs(Core.defaults.profile.itemProtection) do settings[key]=value end
  Core.db.profile.itemProtection=settings
  P:Refresh()
  P:Schedule(true)
end

Core:RegisterFeature("itemProtection",{name="Item Protection",order=30,resetOptions=resetOptions,
  resetPrompt="Reset Item Protection settings? Your list of protected items will be kept.",
  buildOptions=function()
  -- Keep the filter local to settings and fall back when the last issue clears.
  local reviewing=false
  local function noAttention()
    local _,count=savedCounts()
    if count==0 then reviewing=false end
    return count==0
  end
  local function inReview() return reviewing and not noAttention() end
  return {type="group",args={
    overview={type="description",order=1,fontSize="medium",arg="liveDescription",name=protectionSummary,
      hidden=function() return not P:Available() and not next(P:Records()) end},
    enabled={type="toggle",order=2,width="full",disabled=function()return InCombatLockdown() end,
      name=function()
        local label=L("Enable item protection")
        if not P:Available() then return label.." ("..L("Unavailable")..")" end
        return label
      end,
      get=function()return cfg().enabled end,set=function(_,value)
        if InCombatLockdown() then P:Notify(L("Change item protection after combat."));return end
        cfg().enabled=value
        P:Refresh()
        P:UpdateBadges()
        if value then P:Schedule(true) end
      end},
    status={type="description",order=3,arg="liveDescription",name=function()
      if not P:Available() then return "Native item locks are unavailable on this client." end
      if InCombatLockdown() then return "You can change item locks after combat." end
      if not cfg().enabled then return "Turn on protection to lock saved copies in your bags." end
      if P.lastError then return L("Last lock error: %s",P.lastError) end
      return "Remove protection before moving, equipping or using a saved copy."
    end},
    verification={type="description",order=4,
      name="Check before selling, trading or destroying an item. Locks may not prevent these actions."},
    protect={type="select",name="Protect a bag item",order=5,width="full",values=function()return P:Candidates() end,
      get=function()return "__choose" end,set=function(_,id)if id~="__choose" then P:Protect(id)end end,disabled=controlsDisabled},
    savedHeader={type="header",name="Saved copies",order=6,hidden=function()return not noAttention()end},
    savedView={type="select",style="radio",name="Saved copies",order=6.05,width=1.25,
      hidden=noAttention,sorting={"all","attention"},
      values=function()
        local saved,count=savedCounts()
        return {all=L("All copies (%d)",saved),attention=L("Needs attention (%d)",count)}
      end,
      get=function()return inReview() and "attention" or "all" end,
      set=function(_,value)reviewing=value=="attention" and not noAttention()end},
    attention={type="description",order=6.15,arg="liveDescription",name=attentionDetails,
      hidden=function()return not inReview()end},
    empty={type="description",order=6.1,name="No copies saved yet.",
      hidden=function()return next(P:Records())~=nil end},
    saved={type="multiselect",name="Uncheck a copy to remove its protection",order=6.2,
      hidden=function()return next(P:Records())==nil or inReview() end,disabled=function()return InCombatLockdown() end,
      values=function()return P:SavedValues()end,get=function(_,id)return not not P:Records()[id]end,
      set=function(_,id,value)if not value and not reviewing and P:Records()[id] then P:Unprotect(id)end end},
    display={type="header",name="Bags and tooltips",order=7},
    tooltip={type="toggle",name="Show protection in item tooltips",order=10,
      get=function()return cfg().tooltip end,set=function(_,value)cfg().tooltip=value end},
    bagControls={type="select",name="Bag padlocks",order=8,
      values={off="Off",hover="On hover",always="Always"},sorting={"off","hover","always"},
      get=function()
        if cfg().bagControls==false then return "off" end
        return cfg().alwaysShowControls and "always" or "hover"
      end,
      set=function(_,value)
        cfg().bagControls=value~="off"
        if value~="off" then cfg().alwaysShowControls=value=="always" end
        P:UpdateBadges()
      end},
    badgeHelp={type="description",order=9,
      name="Saved copies keep their badges when padlocks are off. Choose Sunder in Key Bindings to assign a shortcut."},
  }}
end})
