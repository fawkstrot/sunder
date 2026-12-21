local Core = unpack(select(2, ...))
local C = Core:GetModule("Config")
local wm = Core.Components.WindowManager
local L = Core.Translate or string.format

-- Keep selections out of SavedVariables. A native slot or group ID can be
-- recycled while the settings page is open, including during an edit.
local function selectTarget(window, mode)
  Core:DiscardPendingOptionEdits()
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

local function number(value)
  return value and string.format("%.0f",value) or ""
end

local function size(width,height)
  return width and number(width).." × "..number(height) or "—"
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
local fixed = {main=true, messages=true, guild=true, party=true}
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

local function choices(others)
  local labels = {}
  local current = others and target()
  for _,window in ipairs(wm:SizeWindows()) do
    if not others or current and current.id ~= window.id and (mode()~="copy" or eligible(window.id)) then
      if others and mode()=="match" then
        labels[choiceKey(window)]=window.name.."  "..size(wm:WindowSize(window.id))
      else
        labels[choiceKey(window)]=window.name
      end
    end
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
  local text = L("New size").."  "..size(width,height)
  if limited then text=text.."  ·  "..L("Limited by window size") end
  if state.keep and (from.kind=="native" or window.kind=="native") then
    text=text.."\n"..L("This match lasts for this session.")
  end
  return text,true
end

local function cannotApply()
  if not target() then return true end
  if mode()=="copy" then return not next(selection()) end
  local _,valid = preview()
  return not valid
end

local function apply()
  if cannotApply() then return end
  local state = C.inspector
  local success,reason
  if mode()=="copy" then
    success,reason = wm:CopyWindowSize(state.id,selection(),state.axis)
  else
    success,reason = wm:MatchWindowSize(state.id,state.source,state.axis,state.keep or false)
  end
  if success then changeMode(nil)
  elseif reason then C:Print(reason) end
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
  return numericField(name,order,function(id)
    local width,height=wm:WindowSize(id)
    if axis=="width" then return width end
    return height
  end,function(id,value)
    wm:SetWindowDimension(id,axis,value)
  end,function()
    local window=target()
    return not window or InCombatLockdown() or not wm:CanEditSizeAxis(window.id,axis)
  end)
end

local function unlink(axis,name,order)
  local function hidden()
    local window=target()
    if not window then return true end
    local owner,_,external=wm:SizeOwner(window.id,axis)
    return not owner or external
  end
  -- A single matched axis must not split Lock and Edit layout across rows.
  return {type="execute", name=name, order=order, width="full", hidden=hidden,
    func=function() if not hidden() then wm:UnlinkWindowSize(target().id,axis) end end}
end

local function cannotPosition()
  local window=target()
  return not window or not wm:CanPositionWindow(window.id)
end

local function hidePosition() return mode()~="position" end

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

local function disclosure(key,name,order)
  return {type="execute", order=order, width="relative", relWidth=.49,
    name=function() return mode()==key and L("Cancel") or L(name) end,
    disabled=function() return not target() end,
    func=function()
      if mode()==key then changeMode(nil) else changeMode(key) end
    end}
end

local function hideMatch() return mode()~="match" end
local function hideApply() return hideMatch() and mode()~="copy" end


function C:BuildWindowInspector()
  return {type="group",name="",inline=true,order=1,args={
    target={type="select",name="Window",order=1,width="full",
      values=function() return choices(false) end,
      get=function() return choiceKey(target()) end,
      set=function(_,key) local window=chosenWindow(key); if window then selectTarget(window) end end},
    summary={type="description",order=2,arg="windowDimension",name=summary,nameLocalized=true},
    width=dimension("width","Width",3),
    height=dimension("height","Height",4),
    unlinkWidth=unlink("width","Unlink width",5),
    unlinkHeight=unlink("height","Unlink height",6),
    lock={type="toggle",name="Lock position and size",order=7,width="relative",relWidth=.49,
      disabled=function() return not target() end,
      get=function() local window=target(); return window and window.settings.movementLocked or false end,
      set=function(_,value) local window=target(); if window then wm:SetWindowLocked(window.id,value) end end},
    layout={type="toggle",name="Edit layout",order=8,width="relative",relWidth=.49,
      disabled=function()return not not Core.sunderEllesmereEditing end,
      get=C.IsEditingLayout,
      set=function(_,value)
        if not Core.sunderEllesmereEditing and value~=C.IsEditingLayout() then C:CommandAction("lock").run() end
      end},
    match=disclosure("match","Match size…",9),
    copy=disclosure("copy","Copy size to…",10),
    source={type="select",name="Match from",order=11,hidden=hideMatch,width="full",
      disabled=function() return not next(choices(true)) end,
      values=function() return choices(true) end,
      get=function() return choiceKey(source()) end,
      set=function(_,key)
        local window,state=chosenWindow(key),C.inspector
        if window and not hideMatch() and window.id~=state.id then state.source,state.sourceToken=window.id,window.token end
      end},
    destinations={type="multiselect",name="Copy to",order=12,
      hidden=function() return mode()~="copy" end,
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
    axis={type="select",name="Dimensions",order=11.5,hidden=hideApply,
      values={both=L("Width and height"),width=L("Width"),height=L("Height")},
      get=function() return C.inspector and C.inspector.axis or "both" end,
      set=function(_,value) C.inspector.axis=value end},
    keep={type="toggle",name="Keep matched",order=14,hidden=hideMatch,width="relative",relWidth=.49,
      get=function() return C.inspector and C.inspector.keep or false end,
      set=function(_,value) C.inspector.keep=value end},
    preview={type="description",order=15,arg="windowDimension",hidden=hideMatch,
      name=function() return (preview()) end},
    apply={type="execute",order=16,hidden=hideApply,disabled=cannotApply,func=apply,
      name=function() return C.inspector and C.inspector.keep and L("Apply match") or L("Copy once") end},
    reset={type="execute",name="Reset position",order=19,width="relative",relWidth=.49,disabled=cannotPosition,
      func=function() if not cannotPosition() then wm:ResetWindowPosition(target().id) end end},
    advanced=disclosure("position","Advanced layout…",20),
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
      hidden=function() local window=target(); return not window or window.kind=="native" end,
      values=wm:CollapseEdgeValues(),
      get=function() local window=target(); return window and window.settings.minimizeEdge or "TOP" end,
      set=function(_,edge) local window=target(); if window then wm:SetWindowCollapseEdge(window.id,edge) end end},
    idle={type="toggle",name="Dim when idle",order=25,width="relative",relWidth=.49,
      hidden=function() local window=target(); return not window or not window.opacityID end,
      get=function() local window=target(); return window and window.opacityID and wm:GetChatIdleDim(window.opacityID) or false end,
      set=function(_,value)
        local window=target()
        if window and window.opacityID then wm:SetChatIdleDim(window.opacityID,value) end
      end},
  }}
end
