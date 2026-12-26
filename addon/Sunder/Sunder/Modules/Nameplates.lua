local Core = unpack(select(2, ...))
local L = Core.Translate or string.format
local N = Core:GetModule("Nameplates")
local keys = {
  visible="nameplateShowFriendlyPlayers", names="nameplateShowOnlyNameForFriendlyPlayerUnits",
  nameColor="nameplateUseClassColorForFriendlyPlayerUnitNames", barColor="nameplateShowFriendlyClassColor",
  size="nameplateSize",
}
-- A slider needs a documented UI range, a defined value domain, or observed
-- useful endpoints. "preset" exposes the client default without inferring bounds.
local groups = {
  {"distance", "Distance", {
    {"nameplateMaxDistance", "General range", 10, 45, true, "Observed Forever visibility range in yards."},
    {"nameplatePlayerMaxDistance", "Player range", "preset"},
    {"nameplateGameObjectMaxDistance", "Object range", "preset"},
    {"nameplateMaxVerticalDistance", "Vertical cutoff", "preset", nil, nil, nil, true},
    {"nameplateMaxVerticalDistanceAtMaxRange", "Far vertical cutoff", "preset", nil, nil, "Vertical cutoff at maximum range.", true},
    {"nameplateTargetBehindMaxDistance", "Behind-camera range", "preset", nil, true, "Maximum range for a target behind the camera."},
    {"nameplateCheckDistanceForTarget", "Check target range"},
  }},
  {"visibility", "Visibility", {
    {"nameplateShowAll", "Show outside combat", nil, nil, true},
    {"nameplateShowEnemies", "Enemy units", nil, nil, true},
    {"nameplateShowEnemyMinions", "Enemy minions"},
    {"nameplateShowEnemyMinus", "Minor enemies"},
    {"nameplateShowEnemyPets", "Enemy pets", nil, nil, true},
    {"nameplateShowEnemyGuardians", "Enemy guardians"},
    {"nameplateShowEnemyTotems", "Enemy totems"},
    {"nameplateShowFriendlyNpcs", "Friendly NPCs", nil, nil, true},
    {"nameplateShowFriendlyPlayerMinions", "Friendly minions", nil, nil, true},
    {"nameplateShowFriendlyPlayerPets", "Friendly pets"},
    {"nameplateShowFriendlyPlayerGuardians", "Friendly guardians"},
    {"nameplateShowFriendlyPlayerTotems", "Friendly totems"},
    {"nameplateShowFriendlyRealmName", "Friendly realm names"},
    {"nameplateShowOffscreen", "Off-screen nameplates"},
    {"clampTargetNameplateToScreen", "Keep target on screen", nil, nil, true},
    {"nameplateShowClassColor", "Enemy class colors", nil, nil, true},
  }},
  {"fade", "Fade and scale", {
    {"nameplateMinAlpha", "Minimum opacity", 0, 1, true, "Opacity fraction"},
    {"nameplateMaxAlpha", "Maximum opacity", 0, 1, true, "Opacity fraction"},
    {"nameplateMinAlphaDistance", "Min. opacity distance", "preset", nil, true},
    {"nameplateMaxAlphaDistance", "Max. opacity distance", "preset", nil, true},
    {"nameplateSelectedAlpha", "Selected opacity", 0, 1, nil, "Opacity fraction"},
    {"nameplateOccludedAlphaMult", "Obstructed opacity", 0, 1, nil, "Opacity multiplier when the nameplate is obstructed."},
    {"nameplateMinScale", "Minimum scale", "preset", nil, true},
    {"nameplateMaxScale", "Maximum scale", "preset", nil, true},
    {"nameplateMinScaleDistance", "Minimum scale distance", "preset"},
    {"nameplateMaxScaleDistance", "Maximum scale distance", "preset"},
    {"nameplateSelectedScale", "Selected scale", "preset", nil, true},
    {"nameplateOverlapH", "Horizontal overlap", "preset", nil, true},
    {"nameplateOverlapV", "Vertical overlap", "preset"},
  }},
  {"world", "World and camera", {
    {"graphicsViewDistance", "View distance", 0, 9},
    {"graphicsEnvironmentDetail", "Environment detail", 0, 9},
    {"graphicsGroundClutter", "Ground clutter", 0, 9},
    {"raidGraphicsViewDistance", "Raid view distance", 0, 9},
    {"raidGraphicsEnvironmentDetail", "Raid environment detail", 0, 9},
    {"raidGraphicsGroundClutter", "Raid ground clutter", 0, 9},
    {"cameraDistanceMaxZoomFactor", "Max. camera zoom", 1, 2},
  }},
}
local ellesmereKeys = {[keys.visible]=true, [keys.names]=true, [keys.nameColor]=true, [keys.barColor]=true, [keys.size]=true}
for _, group in ipairs(groups) do
  for _, control in ipairs(group[3]) do
    keys[control[1]] = control[1]
    ellesmereKeys[control[1]] = control[5]
  end
end
local function ellesmereOwns(key)
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  return ellesmereKeys[key] and loaded and loaded("EllesmereUINameplates")
end
local function same(a, b)
  return a == b or (tonumber(a) ~= nil and tonumber(a) == tonumber(b))
end
local function readable(value)
  return not (issecretvalue and issecretvalue(value)) and (not canaccessvalue or canaccessvalue(value))
end
local function readValue(fn, key)
  if not fn then return nil end
  local ok, value = pcall(fn, key)
  if ok and readable(value) and value ~= nil then return tostring(value) end
  return nil
end
local function defaultValue(key)
  return readValue(C_CVar and C_CVar.GetCVarDefault or GetCVarDefault, key)
end
local function clientReadOnly(key)
  if not (C_CVar and C_CVar.SetCVar or SetCVar) then return true end
  if not (C_CVar and C_CVar.GetCVarInfo) then return false end
  local ok, _, _, _, _, locked, _, readOnly = pcall(C_CVar.GetCVarInfo, key)
  if not ok or not readable(locked) or not readable(readOnly) then return true end
  return locked == true or readOnly == true
end
local function source(key, value)
  if value == nil then return "Unavailable on this client" end
  if ellesmereOwns(key) then return "Ellesmere Nameplates" end
  if same(value, defaultValue(key)) then return "Matches Blizzard default" end
  return "Current game setting (source unknown)"
end
local function requested(control, value)
  if value == nil or value == "" then return end
  local minimum, maximum = control[3], control[4]
  if minimum == "preset" then
    if value == "default" then
      local default = defaultValue(control[1])
      if tonumber(default) then return default end
    end
    if control[7] and value == "0" then return value end
    return
  end
  if minimum == nil then
    if value == "0" or value == "1" then return value end
    return
  end
  local number = tonumber(value)
  if number and number >= minimum and number <= maximum
    and (not control[1]:lower():match("^%a*graphics") or number % 1 == 0) then return tostring(number) end
end
local function read(key)
  return readValue(C_CVar and C_CVar.GetCVar or GetCVar, key)
end
local function write(key, value)
  local fn = C_CVar and C_CVar.SetCVar or SetCVar
  if not fn then return false end
  local ok, success = pcall(fn, key, value)
  -- The legacy global does not return a success flag.
  return ok and readable(success) and (success == true or (success == nil and fn == SetCVar))
end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function config() return Core.db.profile.nameplates end
local function displayMode(c)
  if IsInInstance then
    local _, instance = IsInInstance()
    if instance=="party" or instance=="raid" then
      if c.instanceMode~="inherit" then return c.instanceMode,instance,true end
      return c.mode,instance
    end
  end
  return c.mode
end

local function filtered(mode) return mode=="group" or mode=="subgroup" end
local function bounded(value, default, low, high)
  return math.max(low, math.min(high, tonumber(value) or default))
end

-- Never request forbidden bases. Track tokens as well as plates because both recycle.
local bars, owners, pool, known = {}, {}, {}, {}
local allocated = 0
local function query(fn,...)
  if not fn then return end
  local ok,value = pcall(fn,...)
  if ok and readable(value) then return value end
end
local function publicPlate(plate)
  return readable(plate) and plate and query(function() return not plate:IsForbidden() end)==true
end
local function release(unit)
  local entry = bars[unit]
  if not entry then return end
  bars[unit], owners[entry.plate] = nil,nil
  local bar = entry.bar
  if pcall(function()
    bar:Hide()
    bar:ClearAllPoints()
    bar:SetParent(UIParent)
  end) then pool[#pool+1]=bar end
end
local function acquire()
  if #pool>0 then return table.remove(pool) end
  if allocated>=40 then return end
  local bar = CreateFrame("StatusBar",nil,UIParent)
  allocated=allocated+1
  bar:Hide()
  bar:EnableMouse(false)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  local back=bar:CreateTexture(nil,"BACKGROUND",nil,-1)
  back:SetPoint("TOPLEFT",-1,1)
  back:SetPoint("BOTTOMRIGHT",1,-1)
  back:SetColorTexture(.025,.025,.025,.88)
  -- Keep the remaining span visible against dark terrain inside the thin rim.
  local track=bar:CreateTexture(nil,"BACKGROUND")
  track:SetAllPoints()
  track:SetColorTexture(.20,.21,.23,.95)
  return bar
end
local function anotherBar(unit)
  local ns = _G.EllesmereNameplates_NS
  if type(ns)=="table" and type(ns.friendlyPlates)=="table" then return ns.friendlyPlates[unit] end
end
local function eligible(unit,mode)
  if query(UnitIsPlayer,unit)~=true or query(UnitIsUnit,unit,"player")~=false
    or query(UnitCanAttack,"player",unit)~=false or query(UnitIsFriend,"player",unit)~=true then return false end
  local raid=query(IsInRaid)
  if raid==false then return query(UnitInParty,unit)==true end
  if raid~=true or not query(UnitInRaid,unit) then return false end
  return mode=="group" or query(UnitInSubgroup,unit)==true
end
local function health(bar,unit)
  -- Pass health directly to native widgets without comparing or doing arithmetic on it.
  bar:SetMinMaxValues(0,UnitHealthMax(unit))
  bar:SetValue(UnitHealth(unit))
end
local function paint(bar,plate,unit,c)
  bar:SetParent(plate)
  bar:ClearAllPoints()
  bar:SetPoint("TOP",plate,"BOTTOM",0,-2)
  bar:SetSize(bounded(c.barWidth,110,50,220),bounded(c.barHeight,8,4,20))
  local _,class=UnitClass(unit)
  local useClass=c.barColor=="class" or (c.barColor=="keep" and read(keys.barColor)=="1")
  local color=useClass and readable(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if color then bar:SetStatusBarColor(color.r,color.g,color.b) else bar:SetStatusBarColor(.2,.82,.38) end
  health(bar,unit)
  bar:Show()
end
local function token(unit)
  return readable(unit) and type(unit)=="string" and unit:match("^nameplate%d+$")
end
local function update(unit,mode)
  if not token(unit) then return end
  local plate=query(C_NamePlate.GetNamePlateForUnit,unit,false)
  if not publicPlate(plate) then known[unit]=nil; release(unit); return end
  known[unit]=true
  local old=owners[plate]
  if old and old~=unit then known[old]=nil; release(old) end
  if bars[unit] and bars[unit].plate~=plate then release(unit) end
  if anotherBar(unit) or not eligible(unit,mode) then release(unit); return end
  local bar=bars[unit] and bars[unit].bar or acquire()
  if not bar then return end
  bars[unit],owners[plate]={bar=bar,plate=plate},unit
  if not pcall(paint,bar,plate,unit,config()) then release(unit) end
end
local function seed(mode)
  local plates=query(C_NamePlate.GetNamePlates)
  if type(plates)=="table" and (not canaccesstable or canaccesstable(plates)) then
    for _,plate in pairs(plates) do
      if publicPlate(plate) then
        local unit=query(function() return plate:GetUnit() end)
        if token(unit) then known[unit]=true end
      end
    end
  end
  for unit in pairs(known) do
    if bars[unit] and not eligible(unit,mode) then release(unit) end
  end
  for unit in pairs(known) do update(unit,mode) end
end
local barEvents={"NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","GROUP_ROSTER_UPDATE",
  "UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_FACTION","PLAYER_LEAVING_WORLD"}
function N:SyncBars(mode)
  if not self.events then return end
  if filtered(mode) and C_NamePlate and C_NamePlate.GetNamePlateForUnit
    and not self.blocked[keys.visible] and not self.blocked[keys.names]
    and read(keys.visible)=="1" and read(keys.names)=="1" then
    if not self.barMode then
      for _,event in ipairs(barEvents) do self.events:RegisterEvent(event) end
    end
    self.barMode=mode
    seed(mode)
  elseif self.barMode then
    self.barMode=nil
    for _,event in ipairs(barEvents) do self.events:UnregisterEvent(event) end
    for unit in pairs(bars) do release(unit) end
    known={}
  end
end
function N:Ledger()
  -- Persist original values across reloads; never capture our own applied value
  -- as the baseline on the next login. Only known keys are ever written.
  Core.db.char.nameplateOverrides = Core.db.char.nameplateOverrides or {}
  return Core.db.char.nameplateOverrides
end
function N:Desired()
  local c = config()
  local desired = {}
  if self.disabled then return desired end
  if c.advancedEnabled then
    for _, group in ipairs(groups) do
      for _, control in ipairs(group[3]) do
        local key = control[1]
        local value = c.overrides and c.overrides[key]
        desired[key] = requested(control, value)
      end
    end
  end
  if not c.enabled then return desired end
  local mode = displayMode(c)
  desired[keys.visible] = mode == "off" and "0" or "1"
  if mode ~= "off" then
    desired[keys.names] = (mode == "names" or filtered(mode)) and "1" or "0"
    if c.nameColor ~= "keep" then desired[keys.nameColor] = c.nameColor == "class" and "1" or "0" end
    if not filtered(mode) and c.barColor ~= "keep" then desired[keys.barColor] = c.barColor == "class" and "1" or "0" end
    if c.size and c.size > 0 then desired[keys.size] = tostring(c.size) end
  end
  return desired
end
function N:Refresh()
  if combat() then
    self.pending=true
    if self.disabled or not config().enabled or self.barMode~=displayMode(config()) then self:SyncBars(nil) end
    return
  end
  self.pending=false
  self.blocked=self.blocked or {}
  self.missing={}; self.failed={}
  local desired, ledger, preferences = self:Desired(), self:Ledger(), config()
  self.applying=true
  for _, key in pairs(keys) do
    local current, lease, wanted = read(key), ledger[key], desired[key]
    if lease and current ~= nil and not same(current, lease.applied) then
      -- Another owner wins, including changes made while we were unloaded.
      ledger[key]=nil; lease=nil; self.blocked[key]=true
    end
    -- A temporary mode change can suspend a preference. An explicitly removed
    -- preference has nothing left to reapply, including after the next login.
    if self.blocked[key] and not wanted and (
      (keys[key] and not (preferences.overrides and preferences.overrides[key]))
      or (key == keys.nameColor and preferences.nameColor == "keep")
      or (key == keys.barColor and preferences.barColor == "keep")
      or (key == keys.size and preferences.size == 0)) then self.blocked[key]=nil end
    if (lease or wanted) and (current == nil or clientReadOnly(key)) then
      self.missing[key]=true
    elseif not wanted then
      if lease then
        if not same(current, lease.original) and (not write(key, lease.original) or not same(read(key), lease.original)) then
          self.failed[key]=true
        else ledger[key]=nil end
      end
    elseif not self.blocked[key] then
      if lease and same(lease.adjustedRequest, wanted) then
        self.failed[key]=true
      else
        local actual = current
        if not same(current, wanted) and write(key, wanted) then actual = read(key) end
        local matches = same(actual, wanted)
        -- If the write succeeded but readback failed, keep the old baseline.
        -- A later read must match the request or we yield to the observed value.
        if matches or not same(actual, current) then
          ledger[key]={original=lease and lease.original or current, applied=actual or wanted,
            source=lease and lease.source or source(key,current), adjustedRequest=actual and not matches and wanted or nil}
        end
        if not matches then self.failed[key]=true end
      end
    end
  end
  self.applying=false
  self:SyncBars(not self.disabled and preferences.enabled and displayMode(preferences))
end
local function describe(key, format, defaults, label)
  local current = read(key)
  if current == nil then return L("Unavailable on this client.") end
  local lease = N:Ledger()[key]
  local value = format(current)
  if lease and same(current, lease.applied) then
    local owner = lease.adjustedRequest and "Adjusted by the client" or "Sunder override"
    return L("Current: %s · %s\nInherited: %s · %s", value, L(owner), format(lease.original), L(lease.source or source(key, lease.original)))
  end
  if clientReadOnly(key) then
    return L("Current: %s · %s\nLocked by the client.", value, L(source(key,current)))
  end
  if N.blocked and N.blocked[key] and N:Desired()[key] then
    return L("Current: %s · Changed outside Sunder. Use Apply preferences in Friendly display to take over again.", value)
  end
  local origin = source(key,current)
  if defaults and origin=="Matches Blizzard default" then
    defaults[#defaults+1] = label.." · "..value
    return
  end
  return L("Current: %s · %s.", value, L(origin))
end
local function refreshOptions()
  if Core.RefreshFeatureOptions then return Core:RefreshFeatureOptions("nameplates") end
  local registry = Core.Libs and Core.Libs.AceConfigRegistry
  if registry then registry:NotifyChange("Sunder") end
end
function N:Reapply()
  -- First reconcile outside edits so they become the new restoration baseline.
  self:Refresh()
  self.blocked={}
  Core.db.char.nameplateYielded=self.blocked
  for _, lease in pairs(self:Ledger()) do lease.adjustedRequest=nil end
  self:Refresh()
end
function N:OnEvent(event, name)
  if self.barMode then
    if event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH" then
      local entry=token(name) and bars[name]
      if entry and (anotherBar(name) or not pcall(health,entry.bar,name)) then release(name) end
      return
    elseif event=="NAME_PLATE_UNIT_REMOVED" then
      if token(name) then known[name]=nil; release(name) end
      return
    elseif event=="NAME_PLATE_UNIT_ADDED" or event=="UNIT_FACTION" then
      update(name,self.barMode)
      -- A second renderer can claim the same unit later in the add event.
      if event=="NAME_PLATE_UNIT_ADDED" and token(name) and bars[name] and C_Timer and C_Timer.After
        and ellesmereOwns(keys.visible) then
        local entry=bars[name]
        C_Timer.After(0,function() if bars[name]==entry and anotherBar(name) then release(name) end end)
      end
      return
    elseif event=="GROUP_ROSTER_UPDATE" then seed(self.barMode); return
    elseif event=="PLAYER_LEAVING_WORLD" then self:SyncBars(nil); return end
  end
  if event == "CVAR_UPDATE" then
    if self.applying then return end
    for _, key in pairs(keys) do
      if type(name)=="string" and name:lower()==key:lower() then
        local lease=self:Ledger()[key]
        local current = lease and read(key)
        if current ~= nil and not same(current, lease.applied) then
          self:Ledger()[key]=nil; self.blocked=self.blocked or {}; self.blocked[key]=true
        end
        if self.barMode and (key==keys.visible or key==keys.names or key==keys.barColor) then
          self:SyncBars(self.barMode)
        end
        refreshOptions()
        break
      end
    end
    return
  end
  if event == "ADDON_LOADED" and name ~= "EllesmereUINameplates" then return end
  self:Refresh()
  refreshOptions()
  if self.disabled and not self.pending then self.events:UnregisterAllEvents() end
end
function N:OnEnable()
  self.disabled=false
  Core.db.char.nameplateYielded=Core.db.char.nameplateYielded or {}
  self.blocked=Core.db.char.nameplateYielded
  if not self.events then self.events=CreateFrame("Frame"); self.events:SetScript("OnEvent",function(_,...) self:OnEvent(...) end) end
  for _, event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_ENABLED","CVAR_UPDATE","ADDON_LOADED"}) do self.events:RegisterEvent(event) end
  if not self.profileCallbacks then
    self.profileCallbacks=true
    for _, event in ipairs({"OnProfileChanged","OnProfileCopied","OnProfileReset"}) do
      Core.db.RegisterCallback(self,event,function() self:Refresh() end)
    end
  end
  self:Refresh()
end
function N:OnDisable() self.disabled=true; self:Refresh(); if not self.pending and self.events then self.events:UnregisterAllEvents() end end
function N:Status(warningsOnly)
  if self.pending then return "Changes will apply after combat." end
  if self.failed and next(self.failed) then return "Some settings could not be applied or restored. Try again outside combat." end
  if self.missing and next(self.missing) then return "Some nameplate settings are unavailable on this client." end
  if self.blocked and next(self.blocked) then
    local desired = self:Desired()
    for key in pairs(self.blocked) do
      if desired[key] then return "The game or another addon changed a setting. Use Apply preferences in Friendly display to take control again." end
    end
  end
  if warningsOnly then return nil end
  if config().enabled or config().advancedEnabled then return "Enabled overrides apply where supported." end
  return "Sunder overrides are off."
end
Core:RegisterFeature("nameplates",{name="Nameplates",order=45,buildOptions=function()
  local function get(info) return config()[info[#info]] end
  local function set(info,value) config()[info[#info]]=value; N:Refresh() end
  local function unsupported(key) return function() return not config().enabled or read(keys[key])==nil or clientReadOnly(keys[key]) end end
  local displays={off="Hidden",names="Names only",group="Party and raid bars",subgroup="My subgroup bars",bars="Blizzard bars for everyone"}
  local instances={inherit="Use default display"}
  for id,label in pairs(displays) do instances[id]=label end
  local function custom() return config().enabled and filtered(displayMode(config())) end
  local function hideDimensions()
    local c=config()
    return not c.enabled or not (filtered(c.mode) or filtered(c.instanceMode))
  end
  local function report()
    if not config().enabled then return "Friendly display is off." end
    local mode,area,override=displayMode(config())
    local scope=L("Default display here")
    if area then
      if override then
        scope=L(area=="party" and "Dungeon override" or "Raid override")
      else
        scope=L(area=="party" and "Dungeon" or "Raid").." · "..L("Default display")
      end
    end
    local status=scope.." · "..L(displays[mode] or "Unknown display")
    if N.pending then return status end
    if mode=="bars" then
      status=status.."\n"..L("WoW controls whether native bars appear.")
    elseif filtered(mode) then
      local count=0
      for _ in pairs(bars) do count=count+1 end
      status=status.."\n"..L("Sunder bars attached: %d",count)
      if count==0 then status=status..". "..L("Try Blizzard bars for everyone.") end
    end
    return status
  end
  local friendly={
    intro={type="description",order=0,name="Group filters affect health bars only. Where WoW blocks custom bars, you may see just names."},
    enabled={type="toggle",name="Set friendly nameplates",order=1,get=get,set=set},
    status={type="description",order=2,arg="liveDescription",name=function() return N:Status() end,
      hidden=function() return not N:Status(true) end},
    overlap={type="description",order=4.015,name="Sunder yields to changes from Ellesmere Nameplates. Turn off its friendly player display to test Sunder alone.",
      hidden=function() return not ellesmereOwns(keys.visible) end},
    mode={type="select",name="Default display",order=3,values=displays,get=get,set=set,disabled=unsupported("visible")},
    instanceMode={type="select",name="Dungeons and raids",order=4,values=instances,get=get,set=set,disabled=unsupported("visible")},
    report={type="description",name=report,order=4.01,arg="liveDescription"},
    check={type="execute",name="Check bars",order=4.02,desc="Rescan visible players and refresh the count without taking back game settings.",
      func=function() if N.barMode then seed(N.barMode) end; refreshOptions() end},
    dimensions={type="header",name="Sunder group bars",order=4.03,hidden=hideDimensions},
    barWidth={type="range",width="full",name="Bar width",min=50,max=220,step=1,order=4.04,get=get,set=set,hidden=hideDimensions},
    barHeight={type="range",width="full",name="Bar height",min=4,max=20,step=1,order=4.05,get=get,set=set,hidden=hideDimensions},
    colorHeader={type="header",name="Class colors",order=4.5},
    nameColor={type="select",name="Name color",order=5,values={keep="Keep game setting",class="Class color",native="Native color"},get=get,set=set,disabled=unsupported("nameColor")},
    barColor={type="select",name="Health-bar color",order=6,values=function()
      return {keep="Keep game setting",class="Class color",native=custom() and "Friendly green" or "Native color"}
    end,get=get,set=set,disabled=function() return not config().enabled or (not custom() and unsupported("barColor")()) end},
    sizeHeader={type="header",name="Blizzard nameplates",order=6.5},
    size={type="select",name="Friendly and enemy size",desc="Changes Blizzard plates only. Use Bar width and Bar height for Sunder bars. Keep game setting restores the previous value if Sunder still controls it.",order=7,values=function()
      local e=Enum and Enum.NamePlateSize
      local values={[0]=L("Keep game setting")}
      if e then for _, pair in ipairs({{"Small","Small"},{"Medium","Medium"},{"Large","Large"},{"ExtraLarge","Extra large"},{"Huge","Huge"}}) do if e[pair[1]] then values[e[pair[1]]]=L(pair[2]) end end end
      return values
    end,get=get,set=set,disabled=function() return unsupported("size")() or not (Enum and Enum.NamePlateSize) end},
    reapply={type="execute",name="Apply preferences",order=8,desc="Reapply all enabled settings, including world and camera overrides and settings changed by another addon.",
      disabled=function()return not (config().enabled or config().advancedEnabled) end},
  }
  local function onOff(value) return L(value == "1" and "On" or "Off") end
  local sizeValues = friendly.size.values
  local function nativeSize(value)
    local values = sizeValues()
    return values[tonumber(value)] or value
  end
  local sources = {}
  for index, entry in ipairs({
    {"visibleSource", keys.visible, onOff, "Friendly players"},
    {"namesSource", keys.names, onOff, "Names only"},
    {"nameColorSource", keys.nameColor, onOff, "Class-colored names"},
    {"barColorSource", keys.barColor, onOff, "Class-colored bars"},
    {"sizeSource", keys.size, nativeSize, "Friendly and enemy size"},
  }) do
    sources[#sources+1]=entry[1]
    friendly[entry[1]]={type="description",order=9+index,fontSize="small",arg="liveDescription",
      name=function() return L(entry[4]) .. "\n" .. describe(entry[2],entry[3]) end}
  end
  friendly.barColorSource.hidden=custom
  Core:AddDisclosure(friendly,"showSources",9,"Show current and inherited values","Hide current and inherited values",sources)
  local args = {friendly={type="group",name="Friendly display",order=1,args=friendly}}
  local advanced = {
    advancedHelp={type="description",order=1.5,name="This switch also controls World and camera. Turning it off restores values Sunder still controls and keeps your choices."},
    status=friendly.status,
    overlap={type="description",order=2.5,name="Ellesmere Nameplates also manages some of these settings. Sunder yields if another addon changes them.",
      hidden=friendly.overlap.hidden},
  }
  args.advanced={type="group",name="Plate overrides",order=2,args=advanced}
  local sections = {
    distance={"showDistance","Show distance settings","Hide distance settings"},
    visibility={"showVisibility","Show unit visibility","Hide unit visibility"},
    fade={"showFade","Show fade and scale","Hide fade and scale"},
  }
  local help = {
    distance = "Distances are in yards. Enable the general range slider to choose 10–45 yards.",
    visibility = "Choose Force on or Force off for individual settings. Inherit leaves the choice to the game or another addon.",
    fade = "Opacity ranges from 0 (invisible) to 1 (full strength). Inherit keeps the game setting.",
    world = "Graphics values 0–9 match quality levels 1–10. Raid settings apply when the raid graphics profile is active.",
  }
  for groupIndex, group in ipairs(groups) do
    local unavailableChecks, inherited = {}, {}
    local options = {
      help={type="description",order=10,name=help[group[1]]},
      unavailable={type="description",order=11,fontSize="small",name="Some settings are unavailable on this client.",
        hidden=function()
          for _, check in ipairs(unavailableChecks) do if check() then return false end end
          return true
        end},
    }
    if group[1]=="world" then
      args.world={type="group",name=group[2],order=3,args=options}
      options.enableHelp={type="description",order=1,name="Turn on advanced overrides in Plate overrides to change these settings.",
        hidden=function() return config().advancedEnabled end}
      options.openOverrides={type="execute",name="Open plate overrides",order=1.5,arg="navigation",
        hidden=options.enableHelp.hidden,func=function() Core:GetModule("Config"):OpenSettings("nameplates","advanced") end}
      options.status=friendly.status
      options.inherited={type="description",order=11.5,fontSize="medium",arg="liveDescription",
        hidden=function() return config().advancedEnabled end,
        name=function()
          local lines, defaults = {}, {}
          for _, append in ipairs(inherited) do append(lines, defaults) end
          if #defaults>0 then
            lines[#lines+1] = L("Matches Blizzard default").."\n"..table.concat(defaults,"\n")
          end
          return table.concat(lines,"\n\n")
        end}
      -- A saved world preference shares the original master switch. Bind
      -- consent to the current profile and its world settings in both hosts.
      local function confirmWorld(info, active)
        if not active then return end
        local saved, snapshot = config().overrides or {}, {}
        for _,item in ipairs(group[3]) do snapshot[item[1]]=saved[item[1]] end
        if next(snapshot) then
          info.targetSettings,info.worldValues=config(),snapshot
          return "Apply saved plate overrides and saved world or camera settings? You can review them first in World and camera."
        end
      end
      local function stillCurrent(info)
        local target,snapshot=info.targetSettings,info.worldValues
        info.targetSettings,info.worldValues=nil,nil
        if target and target~=config() then return false end
        local saved=config().overrides or {}
        for _,item in ipairs(group[3]) do
          if saved[item[1]]~=(snapshot and snapshot[item[1]]) then return false end
        end
        return true
      end
      friendly.reapply.confirm=function(info) return confirmWorld(info,config().advancedEnabled) end
      friendly.reapply.func=function(info)
        if not config().advancedEnabled then
          if not info.targetSettings then N:Reapply() end
        elseif stillCurrent(info) then N:Reapply() end
      end
      advanced.advancedEnabled={type="toggle",name="Enable advanced overrides",order=1,get=get,
        confirm=confirmWorld,
        set=function(info,value)
          if not value or stillCurrent(info) then set(info,value) end
        end}
    else
      local section=sections[group[1]]
      local order=groupIndex*10
      advanced[group[1]]={type="group",name="",inline=true,order=order+1,args=options}
      Core:AddDisclosure(advanced,section[1],order,section[2],section[3],{group[1]})
    end
    for index, control in ipairs(group[3]) do
      local key, label = unpack(control)
      local translated = L(label)
      local subject = translated == label and label:lower() or translated
      local minimum, maximum = control[3], control[4]
      local preset = minimum == "preset"
      local slider = type(minimum) == "number"
      local function preferred() return config().overrides and config().overrides[key] end
      local function active() return preferred() ~= nil and preferred() ~= "" end
      -- Group inherited world settings only. Saved overrides must stay
      -- individually visible before confirmation.
      local function summarize() return group[1]=="world" and not config().advancedEnabled and not active() end
      local function unavailable() return read(key)==nil or clientReadOnly(key)
        or (preset and not control[7] and tonumber(defaultValue(key))==nil) end
      local function unusable() return unavailable() or (active() and not requested(control,preferred())) end
      unavailableChecks[#unavailableChecks+1] = unavailable
      local function store(value, reacquire)
        if value ~= "" and (not config().advancedEnabled or unavailable() or not requested(control, value)) then return end
        local c = config()
        c.overrides = c.overrides or {}
        c.overrides[key] = value ~= "" and value or nil
        if (reacquire or value == "") and N.blocked then N.blocked[key]=nil end
        N:Refresh()
      end
      local function format(value)
        if not minimum then return onOff(value) end
        return tostring(tonumber(value) or value)
      end
      local option = {
        type=slider and "range" or "select", name=label, order=12+index*3,
        hidden=unavailable,
        desc=control[6] or (preset and "The client API does not publish numeric bounds for this setting.")
          or (slider and "Range from Blizzard's Forever settings.") or nil,
        disabled=function() return not config().advancedEnabled or unavailable() or (slider and not active()) end,
        get=function() return requested(control, preferred()) and preferred() or "" end,
        set=function(_, value) if not slider or (active() and not unusable()) then store(tostring(value), not slider) end end,
      }
      if slider then
        option.hidden=function() return not active() or unusable() end
        option.min, option.max = minimum, maximum
        option.step = (key:find("Alpha") and not key:find("Distance") and 0.05)
          or (key=="cameraDistanceMaxZoomFactor" and 0.1) or 1
        option.get=function()
          local value = tonumber(preferred()) or tonumber(read(key)) or minimum
          return math.max(minimum,math.min(option.max,value))
        end
        options[key.."Override"]={type="toggle",name=L("Override %s", subject),order=11+index*3,
          get=active,hidden=function() return summarize() or unusable() end,
          disabled=function() return not config().advancedEnabled or unavailable() end,
          set=function(_, enabled) if not unusable() then store(enabled and tostring(option.get()) or "",enabled) end end,
        }
      elseif preset then
        option.values=function()
          local values={[""]=L("Inherit")}
          local default=defaultValue(key)
          if tonumber(default) then values.default=L("Blizzard default (%s)", format(default)) end
          if control[7] then values["0"]=L("Disable vertical check") end
          return values
        end
      else
        option.values={[""]="Inherit",["0"]="Force off",["1"]="Force on"}
      end
      if group[1]=="world" then
        inherited[#inherited+1]=function(lines, defaults)
          if not summarize() or unavailable() then return end
          local detail = describe(key,format,defaults,translated)
          if detail then lines[#lines+1] = translated.."  "..detail end
        end
      end
      options[key] = option
      options[key.."Source"]={type="description",order=13+index*3,fontSize="small",arg="liveDescription",
        hidden=function() return summarize() or (unavailable() and not active()) end,
        name=function()
          if active() and unusable() then
            return L("%s · Saved value %s is unavailable.\n%s", translated, preferred(), describe(key,format))
          end
          if summarize() then return translated.."  "..describe(key,format) end
          return describe(key,format)
        end}
      options[key.."Clear"]={type="execute",order=13.5+index*3,name=L("Clear saved override for %s", subject),
        hidden=function() return not active() or not unusable() end,
        func=function() if active() and unusable() then store("") end end}
    end
  end
  return {type="group",childGroups="tab",args=args}
end})
