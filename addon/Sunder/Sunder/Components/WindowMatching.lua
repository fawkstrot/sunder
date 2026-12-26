local Core = unpack(select(2, ...))
local Manager = Core.Components.WindowManager
local axes = {"width", "height"}
local L = Core.Translate or string.format

-- Room IDs are per character. Separate profiles as well, so a change in one
-- layout cannot follow a link created in another. Native slots are recycled,
-- so those links live only until the slot is released, docked or reused.
local function savedLinks(create)
  local db = Core.db
  local key = db.GetCurrentProfile and db:GetCurrentProfile() or "Default"
  if create then
    db.char.windowSizeLinks = db.char.windowSizeLinks or {}
    db.char.windowSizeLinks[key] = db.char.windowSizeLinks[key] or {}
  end
  return db.char.windowSizeLinks and db.char.windowSizeLinks[key]
end

function Manager:ChangeSizeProfile(event, name)
  local db = Core.db
  if event == "OnProfileDeleted" or event == "OnProfileReset" or event == "OnProfileCopied" then
    local key = event == "OnProfileDeleted" and name or db:GetCurrentProfile()
    -- A reset or import can replace the layout in place. A new profile of
    -- the same name must never adopt its predecessor's relationships.
    if db.char.windowSizeLinks then db.char.windowSizeLinks[key] = nil end
    for _, character in pairs(db.sv and db.sv.char or {}) do
      if character.windowSizeLinks then character.windowSizeLinks[key] = nil end
    end
  end
  if event == "OnProfileDeleted" then return end
  self.sessionSizeLinks = nil
  if self.pendingChatWindowCommands then self.pendingChatWindowCommands.sizes = {} end
end

local function forget(links, id, axis)
  local row = links and links[id]
  if not row then return end
  row[axis] = nil
  if not next(row) then links[id] = nil end
end

local function clearReferences(links, id)
  if not links then return end
  links[id] = nil
  for dest, row in pairs(links) do
    for axis, link in pairs(row) do
      if link == id or type(link) == "table" and link.id == id then forget(links, dest, axis) end
    end
  end
end

function Manager:ForgetWindowSize(id)
  if type(id) ~= "string" then return end
  if self.nativeSizeOwners then self.nativeSizeOwners[id] = nil end
  clearReferences(self.sessionSizeLinks, id)
  if not id:match("^ChatFrame%d+$") then
    for _, links in pairs(Core.db.char.windowSizeLinks or {}) do clearReferences(links, id) end
  end
  local pending = self.pendingChatWindowCommands
  if pending and pending.sizes then
    for key, command in pairs(pending.sizes) do
      if command.id == id or command.from == id then pending.sizes[key] = nil end
    end
  end
end

local function setLink(window, axis, source)
  forget(savedLinks(), window.id, axis)
  forget(Manager.sessionSizeLinks, window.id, axis)
  if not source then return end
  local links, value
  if source.kind == "native" or window.kind == "native" then
    Manager.sessionSizeLinks = Manager.sessionSizeLinks or {}
    links = Manager.sessionSizeLinks
    value = {id=source.id, source=source.token, target=window.token, profile=Core.db.profile}
  else
    links, value = savedLinks(true), source.id
  end
  links[window.id] = links[window.id] or {}
  links[window.id][axis] = value
end

local function linkID(window, axis, windows)
  local live = Manager.sessionSizeLinks and Manager.sessionSizeLinks[window.id]
  if live and live[axis] then
    local entry = live[axis]
    local source = Manager:SizeWindow(entry.id, windows)
    -- A temporary preview or a disabled room suspends an owner. Only a
    -- different identity, profile change or explicit retirement ends it.
    if entry.target == window.token and (not source or entry.source == source.token) and entry.profile == Core.db.profile then
      return entry.id
    end
    forget(Manager.sessionSizeLinks, window.id, axis)
  end
  local links = savedLinks()
  return links and links[window.id] and links[window.id][axis]
end

local function externalOwner(window, axis)
  local api = Core:GetModule("Ellesmere", true)
  if api and api.WindowMatchOwner and window.frame then return api:WindowMatchOwner(window.frame, axis) end
end

function Manager:SizeOwner(id, axis, windows)
  windows = windows or self:SizeWindows()
  local window = self:SizeWindow(id, windows)
  if not window then return end
  local external = externalOwner(window, axis)
  if external then return external, nil, true end
  local from = linkID(window, axis, windows)
  if not from then return end
  local source = self:SizeWindow(from, windows)
  return source and source.name or L("Unavailable window"), from, false
end

local function groupEditable(window)
  local host=Manager:GroupedWindowHost(window)
  return not host or not Manager:IsParked(host) and not Manager:GroupLocked(host)
end

function Manager:CanEditSizeAxis(id, axis, fromEllesmere)
  -- Grips also serve search and practice windows, which do not participate.
  local host = type(id) == "table" and id.sunderWindowHost
  if host and host.previewActive and not host.transientSettings then return false end
  if host and host.tabGroup and (self:IsParked(host) or self:GroupLocked(host)) then return false end
  if type(id) == "table" and not next(self.sessionSizeLinks or {}) and not next(savedLinks() or {}) then
    local ui = Core:GetModule("UIManager",true)
    local name = ui and ui.moverFrame == id and "main" or id.GetName and id:GetName()
    local settings = host and host.HubSettings and host:HubSettings()
      or name and Core.db.char.windowControls and Core.db.char.windowControls[name]
    if settings and not self:CanMove(settings) then return false end
    local e = Core:GetModule("Ellesmere", true)
    return fromEllesmere or not e or not e.WindowMatchOwner or not e:WindowMatchOwner(id, axis)
  end
  local windows = self:SizeWindows()
  local window = self:SizeWindow(id, windows)
  if not window then return type(id) ~= "string" end
  if not self:CanMove(window.settings) or not groupEditable(window) then return false end
  if externalOwner(window, axis) then return not not fromEllesmere end
  return not linkID(window, axis, windows)
end

-- A parked source reads the shared rectangle in its own units. Only
-- the selected tab can update that rectangle during this propagation.
local function parkedOwner(window, windows)
  local host = Manager:GroupedWindowHost(window)
  if host and Manager:IsParked(host) then
    local active = host.tabGroup.active
    for _, candidate in ipairs(windows) do
      if active and Manager:GroupedWindowHost(candidate) == active then return candidate end
    end
  end
end

-- Follow one axis at a time. Cross-axis relationships are independent.
local function matchConflict(destination, source, axis, windows, creating)
  local visiting, checked = {[destination.id]=true}, {}
  local api = Core:GetModule("Ellesmere", true)
  local function visit(window)
    if not window then return L("A linked window is unavailable.") end
    if visiting[window.id] then return L("These windows would follow each other.") end
    if checked[window.id] then return end
    local owner = parkedOwner(window, windows)
    if owner and not creating then return visit(owner) end
    visiting[window.id] = true
    if owner then
      -- A saved link must also remain safe when this tab leaves the group.
      local conflict = visit(owner)
      if conflict then return conflict end
    end
    local external, key = externalOwner(window, axis)
    if external and api.WindowMatchKey and key then
      for _, candidate in ipairs(windows) do
        if candidate.frame and api:WindowMatchKey(candidate.frame) == key then
          local conflict = visit(candidate)
          if conflict then return conflict end
          break
        end
      end
    end
    -- A dormant Sunder match resumes when Ellesmere releases its axis.
    -- Validate both paths for new links, and only the live path on resize.
    if not external or creating then
      local id = linkID(window, axis, windows)
      if id then
        local conflict = visit(Manager:SizeWindow(id, windows))
        if conflict then return conflict end
      end
    end
    visiting[window.id], checked[window.id] = nil, true
  end
  return visit(source)
end

function Manager:UnlinkWindowSize(id, axis)
  local window = self:SizeWindow(id)
  if window and (axis == "width" or axis == "height") then
    setLink(window, axis)
    self:WindowGeometryChanged(id)
  end
end

local function preview(target, source, axis, keep, windows, snapshot)
  if not target or not source or source == target then return nil, nil, L("Choose another window.") end
  if not Manager:CanMove(target.settings) then return nil, nil, L("Unlock this window first.") end
  if not groupEditable(target) then return nil,nil,L("Select this tab and unlock the shared window first.") end
  local owner=Manager:GroupedWindowHost(target)
  local peer=Manager:GroupedWindowHost(source)
  if owner and peer and owner.tabGroup==peer.tabGroup then return nil,nil,L("These tabs already share a window.") end
  if axis ~= "both" and axis ~= "width" and axis ~= "height" then return nil, nil, L("Choose a dimension.") end
  for _, key in ipairs(axes) do
    if axis == "both" or key == axis then
      if externalOwner(target, key) then return nil, nil, L("Ellesmere controls this dimension.") end
      if linkID(target, key, windows) then return nil, nil, L("Unlink this dimension first.") end
      local reason = keep and matchConflict(target, source, key, windows, true)
      if reason then return nil, nil, reason end
    end
  end
  local width, height = Manager:ReadWindowSize(target)
  local sourceWidth, sourceHeight
  if snapshot then sourceWidth, sourceHeight = snapshot.width, snapshot.height
  else sourceWidth, sourceHeight = Manager:ReadWindowSize(source) end
  if not width or axis ~= "height" and not sourceWidth or axis ~= "width" and not sourceHeight then
    return nil, nil, L("Window size is unavailable.")
  end
  if axis ~= "height" then width = sourceWidth end
  if axis ~= "width" then height = sourceHeight end
  local w, h = Manager:ClampWindowSize(width, height, target.host or target.limits)
  return w, h, w > width or h > height
end

function Manager:PreviewWindowSize(id, from, axis, keep)
  local windows = self:SizeWindows()
  return preview(self:SizeWindow(id, windows), self:SizeWindow(from, windows), axis, keep, windows)
end

local function report(text)
  local config = Core:GetModule("Config", true)
  if config and config.Print then config:Print(text) end
end

-- Debounce combat handling by destination. Re-check identities on replay.
local function defer(quiet)
  local pending = Manager.pendingChatWindowCommands
  if not quiet and not (pending and pending.reported) then report(L("The window command will run after combat.")) end
  if pending then
    pending.reported = pending.reported or not quiet
    return pending
  end
  pending = {sizes={}, sequence=0, reported=not quiet}
  Manager.pendingChatWindowCommands = pending
  if not Manager.chatWindowCommandEvents then
    local events = CreateFrame("Frame")
    Manager.chatWindowCommandEvents = events
    events:SetScript("OnEvent", function(frame)
      frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
      local commands = Manager.pendingChatWindowCommands
      Manager.pendingChatWindowCommands = nil
      if commands.show then Manager:ShowAllChatWindows() end
      local ordered = {}
      for _, command in pairs(commands.sizes) do ordered[#ordered+1] = command end
      table.sort(ordered, function(a,b) return a.sequence < b.sequence end)
      for _, command in ipairs(ordered) do
        local ok, reason = Manager:ApplyWindowMatch(command)
        if not ok then report(reason) end
      end
      Manager:WindowGeometryChanged()
    end)
  end
  Manager.chatWindowCommandEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
  return pending
end

-- Setting sizes can synchronously call back through native and Ellesmere
-- hooks. Only the outer edit owns propagation.
local applying = false
local function write(window, width, height, following)
  -- A no-op field commit or match must not restore a maximized window,
  -- stop an active drag or change a collapsed window's position.
  if not following then
    local w, h = Manager:ReadWindowSize(window)
    if w and math.abs(w - width) < .01 and math.abs(h - height) < .01 then return end
  end
  local previous = applying
  applying = true
  local ok, reason = pcall(Manager.WriteWindowSize, Manager, window, width, height, following)
  applying = previous
  if not ok then error(reason, 0) end
end

function Manager:ApplyWindowMatch(command)
  local windows = self:SizeWindows()
  local target, source = self:SizeWindow(command.id, windows), self:SizeWindow(command.from, windows)
  if not source or not target or source.token ~= command.source or target.token ~= command.target
    or command.profile ~= Core.db.profile then return false, L("The window is no longer available.") end
  local width, height, reason = preview(target, source, command.axis, command.keep, windows, command)
  if not width then return false, reason end
  write(target, width, height)
  if command.keep then
    for _, axis in ipairs(axes) do
      if command.axis == "both" or command.axis == axis then setLink(target, axis, source) end
    end
  end
  self:WindowGeometryChanged(target.id)
  if command.keep then self:WindowControlsChanged() end
  return true
end

local function match(target, source, axis, keep, windows, snapshot)
  if source and not snapshot then
    local width, height = Manager:ReadWindowSize(source)
    snapshot = {width=width, height=height}
  end
  local width, height, reason = preview(target, source, axis, keep, windows, snapshot)
  if not width then return false, reason end
  local command = {id=target.id, from=source.id, target=target.token, source=source.token,
    profile=Core.db.profile, axis=axis, keep=keep, width=snapshot.width, height=snapshot.height}
  if InCombatLockdown() then
    local pending = defer()
    pending.sequence = pending.sequence + 1
    command.sequence = pending.sequence
    if axis == "both" then
      pending.sizes[target.id..":width"], pending.sizes[target.id..":height"] = nil, nil
    else
      -- Preserve the earlier choice for the other dimension only. Replaying
      -- both would install a link that blocks the player's newer command.
      local both = pending.sizes[target.id..":both"]
      if both then
        pending.sizes[target.id..":both"] = nil
        both.axis = axis == "width" and "height" or "width"
        pending.sizes[target.id..":"..both.axis] = both
      end
    end
    pending.sizes[target.id..":"..axis] = command
    return true
  end
  return Manager:ApplyWindowMatch(command)
end

function Manager:MatchWindowSize(id, from, axis, keep)
  local windows = self:SizeWindows()
  return match(self:SizeWindow(id, windows), self:SizeWindow(from, windows), axis, keep, windows)
end

function Manager:SetWindowDimension(id, axis, value)
  local window = self:SizeWindow(id)
  local number = tonumber(value)
  if not window or (axis ~= "width" and axis ~= "height") or not self:CanEditSizeAxis(id, axis)
    or not number or number ~= number or number < 1 or number > 9999 or InCombatLockdown() then return false end
  local width, height = self:ReadWindowSize(window)
  if not width then return false end
  if axis == "width" then width = number else height = number end
  write(window, self:ClampWindowSize(width, height, window.host or window.limits))
  self:WindowGeometryChanged(id)
  return true
end

function Manager:CopyWindowSize(from, selected, axis, snapshot)
  local windows = self:SizeWindows()
  local source = self:SizeWindow(from, windows)
  if not source or snapshot and snapshot.token and source.token ~= snapshot.token then
    return false, L("The window is no longer available.")
  end
  if not snapshot then
    local width, height = self:ReadWindowSize(source)
    snapshot = {width=width, height=height}
  end
  local changed, skipped, limited = 0, 0, 0
  for _, target in ipairs(windows) do
    if target ~= source and (not selected or selected[target.id]) then
      local _, _, clamped = preview(target, source, axis, false, windows, snapshot)
      if match(target, source, axis, false, windows, snapshot) then
        changed = changed + 1
        if clamped then limited = limited + 1 end
      else skipped = skipped + 1 end
    end
  end
  if not InCombatLockdown() then
    local message = L("Windows resized: %d.", changed)
    if limited > 0 then message = message.." "..L("%d used their minimum size.", limited) end
    if skipped > 0 then message = message.." "..L("%d locked or matched windows skipped.", skipped) end
    report(message)
  end
  return changed > 0, changed == 0 and L("Choose an unlocked window.") or nil
end

function Manager:ApplyChatSizeToAll(size)
  size = size or self:ChatSizeSource()
  if not size then return end
  local axis = (not size.width and "height") or (not size.height and "width") or "both"
  return self:CopyWindowSize(size.id or size.source, nil, axis, size)
end

function Manager:RunChatWindowCommand(command, argument)
  if command == "ShowAllChatWindows" then
    if InCombatLockdown() then defer().show = true else self:ShowAllChatWindows() end
  elseif command == "ApplyChatSizeToAll" then
    self:ApplyChatSizeToAll(argument)
  end
end

-- Compute both dimensions before writing. A width dependency in one
-- direction and a height dependency in the other are perfectly legal.
local function propagate(windows)
  local sizes, resolved = {}, {width={}, height={}}
  for _, window in ipairs(windows) do
    local width, height = Manager:ReadWindowSize(window)
    if width then sizes[window] = {width=width, height=height} end
  end
  local function resolve(window, axis)
    local cache = resolved[axis]
    if cache[window] then return cache[window] end
    local original = sizes[window][axis]
    cache[window] = original
    if not Manager:CanMove(window.settings) or not groupEditable(window) or externalOwner(window, axis) then return original end
    local source = Manager:SizeWindow(linkID(window, axis, windows), windows)
    if source and sizes[source] and not matchConflict(window, source, axis, windows) then
      local width, height = Manager:MinimumWindowSize(window.host or window.limits)
      local owner = parkedOwner(source, windows)
      local value
      if owner and sizes[owner] then
        -- Both snapshots describe the same rectangle at their respective scales.
        value = resolve(owner, axis) * (sizes[source][axis] / sizes[owner][axis])
      else
        value = resolve(source, axis)
      end
      cache[window] = math.max(axis == "width" and width or height, value)
    end
    return cache[window]
  end
  for window in pairs(sizes) do resolve(window, "width"); resolve(window, "height") end
  for window, original in pairs(sizes) do
    local width, height = resolved.width[window], resolved.height[window]
    if math.abs(width - original.width) > .01 or math.abs(height - original.height) > .01 then
      write(window, width, height, true)
    end
  end
end

function Manager:WindowGeometryChanged(id)
  if applying or self.changingGroups or Core.sunderEllesmereEditing then return end
  local windows = self:SizeWindows()
  if id and not self:SizeWindow(id, windows) then return end
  if next(savedLinks() or {}) or next(self.sessionSizeLinks or {}) then
    if InCombatLockdown() then defer(true) else propagate(windows) end
  end
  local config = Core:GetModule("Config", true)
  if config and config.WindowGeometryChanged then config:WindowGeometryChanged() end
end

-- Availability changes can reconnect a whole path of suspended links.
-- Re-evaluate the chain even when the returning room has no visible hub.
function Manager:WindowAvailabilityChanged()
  self:RefreshMinimizedTabs()
  self:WindowGeometryChanged()
  self:WindowControlsChanged()
end
