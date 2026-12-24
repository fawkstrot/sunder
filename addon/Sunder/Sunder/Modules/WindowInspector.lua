local Core = unpack(select(2, ...))
local C = Core:GetModule("Config")
local wm = Core.Components.WindowManager
local L = Core.Translate or string.format

-- Keep selections out of SavedVariables. A native slot or group ID can be
-- recycled while the settings page is open, including during an edit.
local function selectTarget(window, mode)
  C.inspector = {id=window.id, token=window.token, mode=mode, axis="both", selected={}}
end

function C:InspectWindow(id, mode)
  local window = wm:SizeWindow(id)
  if not window then return end
  selectTarget(window, mode)
  Core.Libs.AceConfigRegistry:NotifyChange("Sunder")
  return self:OpenSettings("windows")
end

local function target(windows)
  local state = C.inspector
  if not state then return wm:SizeWindow("main",windows) end
  local window = wm:SizeWindow(state.id,windows)
  if window and state.token == window.token then return window end
end

local function changeMode(mode)
  local window = target()
  if window then selectTarget(window, mode) end
end

local function mode()
  return C.inspector and C.inspector.mode
end

local function matching() return mode()=="match" end

function C:CancelWindowMatch()
  -- The old token still belongs to the selection if a group or slot was
  -- recycled. Exit to the empty chooser without adopting its replacement.
  if matching() then selectTarget(C.inspector) end
end

-- Preserve each control's normal visibility, including open disclosures.
function C:HideDuringWindowMatch(options,keys)
  for _,key in ipairs(keys) do
    local option=options[key]
    local hidden=option.hidden
    if hidden then
      option.hidden=function(info) return matching() or hidden(info) end
    else
      option.hidden=matching
    end
  end
end

local function number(value)
  return value and string.format("%.0f",value) or ""
end

local function size(width,height)
  return width and number(width).." × "..number(height) or "—"
end

-- The fields already show the current dimensions. Keep the full readout
-- available on hover and surface it inline when a constraint needs explaining.
local function hideSummary()
  local windows=wm:SizeWindows()
  local window=target(windows)
  return window and wm:CanPositionWindow(window.id)
    and not wm:SizeOwner(window.id,"width",windows) and not wm:SizeOwner(window.id,"height",windows) or false
end

local function summary()
  local windows = wm:SizeWindows()
  local window = target(windows)
  if not window then return L("Choose another window.") end
  local lines = {
    L("Normal size").."  "..size(wm:WindowSize(window.id)).."     "..L("Minimum").."  "..size(wm:MinimumWindowSize(window.host or window.limits)),
  }
  local matched
  for _,axis in ipairs({"width","height"}) do
    local name, _, external = wm:SizeOwner(window.id,axis,windows)
    if name then
      lines[#lines+1] = (axis=="width" and L("Width follows %s",name) or L("Height follows %s",name))
        ..(external and "  ·  "..L("Managed by Ellesmere") or "")
      if not external then matched=true end
    end
  end
  local paused = matched and window.settings.movementLocked
  if paused then lines[#lines+1]=L("Matching paused until you unlock this window.") end
  local movable,reason,code = wm:CanPositionWindow(window.id)
  if not movable and reason and not (paused and code=="locked") then lines[#lines+1]=reason end
  return table.concat(lines,"\n")
end

local function eligible(id)
  local state = C.inspector
  return state and state.mode=="copy" and state.id~=id and wm:PreviewWindowSize(id,state.id,state.axis,false)
end

-- A menu can outlive its rows. Bind recyclable entries to the identity shown
-- when rendered, even if another host has rebuilt its choices since then.
local fixed = {main=true, messages=true, guild=true, party=true, trade=true}
local serials, serial = setmetatable({}, {__mode="k"}), 0
local function choiceKey(window)
  if not window then return end
  if fixed[window.id] then return window.id end
  if not serials[window.token] then
    serial = serial + 1
    serials[window.token] = serial
  end
  return window.id.."@"..serials[window.token]
end

local function chosenWindow(key)
  for _,window in ipairs(wm:SizeWindows()) do
    if key==choiceKey(window) then return window end
  end
end

local function choices(others, orderOnly)
  local labels = {}
  local windows = wm:SizeWindows()
  local current = others and target(windows)
  for _,window in ipairs(windows) do
    if not others or current and current.id ~= window.id and (mode()~="copy" or eligible(window.id)) then
      if orderOnly then
        labels[#labels+1]=choiceKey(window)
      elseif others and mode()=="match" then
        labels[choiceKey(window)]=window.name.."  "..size(wm:WindowSize(window.id))
      else
        labels[choiceKey(window)]=window.name
      end
    end
  end
  return labels
end

-- The closed caption is never a menu item. The empty key cannot name a
-- window, even after a native slot or group has been recycled.
local function pickerLabels(others)
  local labels = choices(others)
  if others then
    labels[""] = next(labels) and L("Choose a source window.") or L("No other window is available.")
  else
    labels[""] = L("Choose another window.")
  end
  return labels
end

local function source()
  local state = C.inspector
  local window = state and state.source and wm:SizeWindow(state.source)
  if window and window.token == state.sourceToken then return window end
end

local function selection()
  local ids = {}
  local state = C.inspector
  if state and state.mode == "copy" then
    for _,window in ipairs(wm:SizeWindows()) do
      if state.selected[window.id] == window.token and eligible(window.id) then ids[window.id]=true end
    end
  end
  return ids
end

local function preview()
  local window, from = target(), source()
  if not window then return L("Choose another window."),false end
  if not from then
    if not next(choices(true)) then return L("No other window is available."),false end
    return L("Choose a source window."),false
  end
  local state = C.inspector
  local width,height,limited = wm:PreviewWindowSize(window.id,from.id,state.axis,state.keep or false)
  if not width then return limited,false end
  local before,after = size(wm:WindowSize(window.id)),size(width,height)
  local text = before==after and L("%s will stay at %s.",window.name,after)
    or L("%s will resize from %s to %s.",window.name,before,after)
  if limited then text=text.."  ·  "..L("Limited by window size") end
  if state.keep and (from.kind=="native" or window.kind=="native") then
    text=text.."\n"..L("This match lasts for this session.")
  end
  return text,true
end

local function cannotApply()
  if not matching() then return true end
  local _,valid = preview()
  return not valid
end

local function finish(success,reason)
  if success then changeMode(nil)
  elseif reason then C:Print(reason) end
end

local function apply()
  if cannotApply() then return end
  local state = C.inspector
  finish(wm:MatchWindowSize(state.id,state.source,state.axis,state.keep or false))
end

local function copy()
  local state = C.inspector
  local selected = selection()
  if next(selected) and target() then finish(wm:CopyWindowSize(state.id,selected,state.axis)) end
end

local function matchTitle()
  local window=target()
  if not window then return L("Choose another window.") end
  return "|cffffd886"..L("Match size for %s",window.name).."|r"
end

local function syncLabel()
  local from=source()
  if not from then return L("Keep in sync") end
  local axis=C.inspector.axis
  if axis=="width" then return L("Keep width in sync with %s",from.name) end
  if axis=="height" then return L("Keep height in sync with %s",from.name) end
  return L("Keep size in sync with %s",from.name)
end

local function applyLabel()
  local state=C.inspector
  if not state or not state.keep then return L("Copy once") end
  if state.axis=="width" then return L("Link width") end
  if state.axis=="height" then return L("Link height") end
  return L("Link size")
end

local function numericField(name,order,read,write,disabled,hidden)
  return {type="input", name=name, order=order, arg="windowDimension", width="relative", relWidth=.49,
    hidden=hidden, disabled=disabled,
    validate=function(_,text)
      local value=tonumber(text)
      if not value or value~=math.floor(value) or math.abs(value)>9999 or not hidden and value<1 then
        return hidden and L("Enter a whole number from -9999 to 9999.") or L("Enter a whole number from 1 to 9999.")
      end
      return true
    end,
    get=function()
      local window=target()
      return window and number(read(window.id)) or ""
    end,
    set=function(_,text)
      if disabled() then return end
      local value=tonumber(text)
      if value and math.abs(value)<math.huge then write(target().id,value) end
    end}
end

local function dimension(axis,name,order)
  local field=numericField(name,order,function(id)
    local width,height=wm:WindowSize(id)
    if axis=="width" then return width end
    return height
  end,function(id,value)
    wm:SetWindowDimension(id,axis,value)
  end,function()
    local window=target()
    return not window or InCombatLockdown() or not wm:CanEditSizeAxis(window.id,axis)
  end)
  field.relWidth=.24
  field.desc,field.descLocalized=summary,true
  return field
end

local function unlink(axis,name,order)
  local function hidden()
    local window=target()
    if not window then return true end
    local owner,_,external=wm:SizeOwner(window.id,axis)
    return not owner or external
  end
  -- A single matched axis must not split the two size actions across rows.
  return {type="execute", name=name, order=order, width="full", hidden=hidden,
    func=function() if not hidden() then wm:UnlinkWindowSize(target().id,axis) end end}
end

local function cannotPosition()
  local window=target()
  return not window or not wm:CanPositionWindow(window.id)
end

local function hidePosition() return mode()~="position" or not target() end

local function offset(axis,name,order)
  return numericField(name,order,function(id)
    local _,x,y=wm:WindowPosition(id)
    return axis=="x" and x or y
  end,function(id,value)
    local point,x,y=wm:WindowPosition(id)
    if axis=="x" then x=value else y=value end
    wm:SetWindowPosition(id,point,x,y)
  end,cannotPosition,hidePosition)
end

local function sizeAction(key,name,order,role)
  return {type="execute", order=order, width=.94, arg=role,
    name=function() return mode()==key and L("Cancel") or L(name) end,
    disabled=function() return not target() end,
    func=function()
      if mode()==key then changeMode(nil) else changeMode(key) end
    end}
end

local function hideMatch() return not matching() end
local function hideCopy() return mode()~="copy" end

-- Inbound matching shares the row with its source. Outbound copying keeps
-- its existing picker. Both edit the same temporary choice.
local function dimensionChoice(inbound)
  return {type="select",name="Dimensions",order=11.5,width="relative",relWidth=inbound and .44 or .49,
    hidden=inbound and hideMatch or hideCopy,
    values={both="Width and height",width=inbound and "Width only" or "Width",height=inbound and "Height only" or "Height"},
    sorting=inbound and {"both","width","height"} or nil,
    get=function() return C.inspector and C.inspector.axis or "both" end,
    set=function(_,value) C.inspector.axis=value end}
end

function C:BuildWindowInspector()
  local fields={
    target={type="select",name="Window",order=1,width="relative",relWidth=.50,
      values=function() return pickerLabels(false) end,
      sorting=function() return choices(false,true) end,
      get=function() return choiceKey(target()) or "" end,
      set=function(_,key) local window=chosenWindow(key); if window then selectTarget(window) end end},
    width=dimension("width","Width",2),
    height=dimension("height","Height",3),
    summary={type="description",order=4,arg="windowDimension",name=summary,nameLocalized=true,hidden=hideSummary,width="full"},
    unlinkWidth=unlink("width","Unlink width",5),
    unlinkHeight=unlink("height","Unlink height",6),
    match=sizeAction("match","Match size…",7,"primary"),
    copy=sizeAction("copy","Copy size to…",8,"secondary"),
    sizeGap={type="description",name=" ",width="full",order=8.5},
    lock={type="toggle",name="Lock position and size",order=9,width="relative",relWidth=.49,
      disabled=function() return not target() end,
      get=function() local window=target(); return window and window.settings.movementLocked or false end,
      set=function(_,value) local window=target(); if window then wm:SetWindowLocked(window.id,value) end end},
    -- Keep a live dimension row even before the source is picked. It lets
    -- the inspector refresh the choices when another window resizes.
    title={type="description",arg="windowDimension",name=matchTitle,nameLocalized=true,
      order=10.5,hidden=hideMatch,fontSize="large",width="full"},
    titleGap={type="description",name=" ",width="full",order=10.6,hidden=hideMatch},
    source={type="select",name="Match from",order=11,hidden=hideMatch,width="relative",relWidth=.54,
      disabled=function() return not next(choices(true)) end,
      values=function() return pickerLabels(true) end,
      sorting=function() return choices(true,true) end,
      get=function() return target() and choiceKey(source()) or "" end,
      set=function(_,key)
        local window,state=chosenWindow(key),C.inspector
        if window and not hideMatch() and window.id~=state.id then state.source,state.sourceToken=window.id,window.token end
      end},
    destinations={type="multiselect",name="Copy to",order=12,
      hidden=hideCopy,
      values=function() return choices(true) end,
      get=function(_,key)
        local window=chosenWindow(key)
        return window and mode()=="copy" and C.inspector.selected[window.id]==window.token or false
      end,
      set=function(_,key,value)
        local window=chosenWindow(key)
        if window and mode()=="copy" then C.inspector.selected[window.id]=value and window.token or nil end
      end},
    unavailable={type="description",name="No windows can accept these dimensions. Try one dimension or unlock another window.",
      order=12.5,hidden=function() return mode()~="copy" or next(choices(true))~=nil end},
    axis=dimensionChoice(true),
    copyAxis=dimensionChoice(false),
    keep={type="toggle",name=syncLabel,nameLocalized=true,order=14,hidden=hideMatch,width="full",
      disabled=function() return not source() or not target() end,
      get=function() return C.inspector and C.inspector.keep or false end,
      set=function(_,value) C.inspector.keep=value end},
    preview={type="description",order=15,arg="windowDimension",fontSize="medium",
      hidden=function() return hideMatch() or not source() or not target() end,
      nameLocalized=true,name=function() return (preview()) end},
    actionGap={type="description",name=" ",width="full",order=15.5,hidden=hideMatch},
    apply={type="execute",order=16,hidden=hideMatch,disabled=cannotApply,func=apply,
      arg="matchApply",name=applyLabel,width=.94},
    cancel={type="execute",order=17,hidden=hideMatch,func=C.CancelWindowMatch,
      arg="matchCancel",name="Cancel",width=.67},
    copyApply={type="execute",order=18,hidden=hideCopy,name="Copy once",func=copy,
      disabled=function() return not target() or not next(selection()) end},
    advanced={type="execute",name="Position and collapse",order=19,width="full",arg="disclosure",dialogControl="SunderDisclosure",
      disabled=function() return not target() end,
      func=function()
        if mode()=="position" then changeMode(nil) else changeMode("position") end
      end},
    reset={type="execute",name="Reset position",order=25,width=1,hidden=hidePosition,disabled=cannotPosition,
      func=function() if not cannotPosition() then wm:ResetWindowPosition(target().id) end end},
    point={type="select",name="Anchor",order=21,hidden=hidePosition,disabled=cannotPosition,width="full",
      values={TOPLEFT=L("Top left"),TOP=L("Top"),TOPRIGHT=L("Top right"),LEFT=L("Left"),CENTER=L("Center"),
        RIGHT=L("Right"),BOTTOMLEFT=L("Bottom left"),BOTTOM=L("Bottom"),BOTTOMRIGHT=L("Bottom right")},
      get=function() local window=target(); return window and wm:WindowPosition(window.id) end,
      set=function(_,point)
        if cannotPosition() then return end
        local id=target().id
        local _,x,y=wm:WindowPosition(id)
        wm:SetWindowPosition(id,point,x,y)
      end},
    x=offset("x","Horizontal offset",22),
    y=offset("y","Vertical offset",23),
    -- Native slots omit collapse, so keep optional fields after paired actions.
    edge={type="select",name="Collapse toward",order=24,
      hidden=function() local window=target(); return mode()~="position" or not window or window.kind=="native" end,
      values=wm:CollapseEdgeValues(),
      get=function() local window=target(); return window and window.settings.minimizeEdge or "TOP" end,
      set=function(_,edge) local window=target(); if window then wm:SetWindowCollapseEdge(window.id,edge) end end},
    idle={type="toggle",name="Dim when idle",order=10,width="relative",relWidth=.49,
      hidden=function() local window=target(); return not window or not window.opacityID end,
      get=function() local window=target(); return window and window.opacityID and wm:GetChatIdleDim(window.opacityID) or false end,
      set=function(_,value)
        local window=target()
        if window and window.opacityID then wm:SetChatIdleDim(window.opacityID,value) end
      end},
  }
  -- Changing window, opening a header action or switching profiles resets
  -- the position view. Its chevron must always follow that same selection.
  Core.disclosureExpanded[fields.advanced]=function() return mode()=="position" end
  self:HideDuringWindowMatch(fields,{"target","summary","width","height","unlinkWidth","unlinkHeight",
    "lock","sizeGap","match","copy","reset","advanced","edge","idle"})
  return {type="group",name="",inline=true,order=1,args=fields}
end
