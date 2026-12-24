def verify_practice_tray(lua):
    lua.execute("""
local practice=Core.Components.ChatPractice
local width,height=UIParent:GetWidth(),UIParent:GetHeight()
UIParent:SetSize(1600,1100)
practice:Start("All")
local room,bar=practice.owner.room,practice.controls
local hub=room.hub
-- Simulate native movement in the fixture, which ignores anchor offsets.
local oldBar,oldHub=rawget(bar,"GetTop"),rawget(hub,"GetTop")
function bar:GetTop()return UIParent:GetTop()-16 end
local roomTop=bar:GetBottom()-16
function hub:GetTop()return roomTop end
for i=2,5 do practice:Step() end
local tray=room.minimizedWhisperTray
assert(tray:IsShown() and tray.below==hub)
bar.draft:SetText("Keep my reply")
bar.draft:GetScript("OnTextChanged")(bar.draft)
bar:GetScript("OnDragStart")(bar,"LeftButton")
assert(bar.windowMoveTarget==bar)
local barTop=hub:GetBottom()-6
function bar:GetTop()return barTop end
bar:GetScript("OnDragStop")(bar,"LeftButton")
assert(tray:IsShown() and not tray.below,"controller covered the paused notification after release")
-- Dropping across the edge still covers a tray outside that edge.
bar:GetScript("OnDragStart")(bar,"LeftButton")
barTop=hub:GetTop()+bar:GetHeight()-8
bar:GetScript("OnDragStop")(bar,"LeftButton")
assert(tray.below==hub,"controller overlapping the top edge covered the tray")
bar:GetScript("OnDragStart")(bar,"LeftButton")
barTop=hub:GetBottom()+8
bar:GetScript("OnDragStop")(bar,"LeftButton")
assert(not tray.below,"controller overlapping the bottom edge covered the tray")
room:BeginHubMove(true)
assert(room.hubMoving)
roomTop=UIParent:GetTop()-16
room:StopHubMove(true)
assert(tray:IsShown() and tray.below==hub,"room drag left notification above screen")
assert(practice.paused and practice.index==5 and not practice.timer and bar.pause:GetText()=="Resume")
assert(bar.draft:IsVisible() and bar.draft:GetText()=="Keep my reply" and not bar.windowMoveTarget)
local pause=bar.pause
local add,lines=GameTooltip.AddLine,{}
function GameTooltip:AddLine(value)lines[#lines+1]=value end
pause:GetScript("OnEnter")(pause)
assert(lines[1]=="Resume")
lines={}
pause:GetScript("OnClick")(pause)
assert(pause:GetText()=="Pause" and lines[1]=="Pause","practice tooltip suggested the opposite action")
lines={}
practice:Status()
assert(#lines==0,"unchanged practice hint was redrawn")
GameTooltip:SetOwner(bar,"ANCHOR_TOP");GameTooltip:Show()
practice:Pause(true)
pause:GetScript("OnLeave")(pause)
assert(not next(lines) and GameTooltip:IsShown() and GameTooltip:IsOwned(bar),"unrelated tooltip replaced")
GameTooltip:Hide()
bar:SetWidth(380)
practice:Start("All")
local actions={{bar.live,"Live UI","Check live UI"},{bar.step,"Next","Next event"},{bar.exit,"Exit","Exit practice"}}
for _,entry in ipairs(actions) do
  local button,short,full=unpack(entry)
  lines={}
  button:GetScript("OnEnter")(button)
  assert(button:GetText()==short and lines[1]==short and lines[2]==full,"compact hint missing "..full)
  lines={}
  practice:Status()
  assert(#lines==0 and GameTooltip:IsOwned(button),"stationary compact hint changed")
  button:GetScript("OnLeave")(button)
end
bar:SetWidth(600)
practice:Start("All")
for _,entry in ipairs(actions) do
  local button=entry[1]
  lines={}
  button:GetScript("OnEnter")(button)
  assert(button:GetText()==entry[3] and lines[1]==entry[3] and #lines==1,"wide hint kept compact detail")
  button:GetScript("OnLeave")(button)
end
GameTooltip.AddLine=add
bar.GetTop,hub.GetTop=oldBar,oldHub
practice:Stop()
UIParent:SetSize(width,height)
""")
