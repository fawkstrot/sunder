"""Finite Trade cues on actual pooled Button fixtures."""
from work.room_fixture import lua, root

lua.execute("""
T={}
local previous=Core.GetModule
function Core:GetModule(name,...)
  if name=="TradeChat" then return T end
  return previous(self,name,...)
end
local mode="normal"
function Core:GetChatMotion() return mode end
function Core:ChatDuration(seconds) return mode=="normal" and seconds or 0 end
function motion(value) mode=value end
""")
source = root / "Modules/TradeArrival.lua"

lua.execute(source.read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
assert(T.StartTradeArrival and T.StopTradeArrival,"missing live Trade arrival driver")
local r=CreateFrame("Button",nil,UIParent)
r:SetSize(320,42)
r:SetPoint("TOPLEFT",UIParent,"TOPLEFT",22,-40)
r.post={id=7}
r.name=r:CreateFontString()
r.pitch=r:CreateFontString()
r.meta=r:CreateFontString()
r.name:SetPoint("TOPLEFT",r,"TOPLEFT",16,-20)
r.pitch:SetPoint("TOPLEFT",r,"TOPLEFT",8,-3)
r.meta:SetPoint("TOPLEFT",r,"TOPLEFT",270,-3)
r:Show()
local now,timer=0
function GetTime()return now end
function C_Timer.NewTimer(delay,callback)
  timer={due=now+delay,callback=callback,Cancel=function(self)self.cancelled=true end}
  return timer
end
local function advance(dt)
  assert(not r:GetScript("OnUpdate"),"steady Trade edge still updates every frame")
  now=now+dt
  if timer and not timer.cancelled and timer.due<=now then timer.callback() end
end
local refresh=0
function r:RefreshTradeLabels() refresh=refresh+1 end
local function x(label) return (select(4,label:GetPoint(1))) end
local function tick(dt) r:GetScript("OnUpdate")(r,dt) end
local function settled()
  assert(not r.arrivalID and not r.arrivalEdge:IsShown() and not r:GetScript("OnUpdate"))
  assert(x(r.pitch)==8 and x(r.name)==16 and x(r)==22 and x(r.meta)==270)
end
T:StartTradeArrival(r,7)
local edge=r.arrivalEdge
assert(r.arrivalID==7 and edge:IsVisible() and edge:GetWidth()<=2)
local start=x(r.pitch)
assert(start>8 and start<=16 and x(r.name)==start+8)
tick(.06)
assert(x(r.pitch)>8 and x(r.pitch)<start and x(r)==22 and x(r.meta)==270)
-- Native anchor offsets can round-trip through a float.
r.pitch:SetPoint("TOPLEFT",r,"TOPLEFT",x(r.pitch)+.000001,-3)
tick(.14)
assert(x(r.pitch)==8 and x(r.name)==16)
local alpha=edge:GetAlpha()
tick(.34)
assert(edge:GetAlpha()~=alpha and edge:GetAlpha()>.25)
tick(2)
T:StartTradeArrival(r,7)
assert(x(r.pitch)==8 and r.arrivalID==7)
tick(.5)
settled()
assert(refresh==1)
for _,mode in ipairs({"reduced","off"}) do
  motion(mode)
  T:StartTradeArrival(r,7)
  assert(edge==r.arrivalEdge and edge:IsShown() and x(r.pitch)==8)
  local steady=edge:GetAlpha()
  advance(.32)
  T:StartTradeArrival(r,7)
  assert(math.abs(T:TradeArrivalAge(r)-.32)<.001)
  assert(edge:GetAlpha()==steady and x(r.pitch)==8)
  advance(2.69)
  settled()
end
motion("normal")
T:StartTradeArrival(r,7)
motion("off")
tick(.04)
assert(x(r.pitch)==8)
local steady=edge:GetAlpha()
advance(.3)
assert(math.abs(timer.due-now-2.66)<.001)
assert(edge:GetAlpha()==steady)
T:StopTradeArrival(r,true)
settled()
assert(refresh==3 and timer.cancelled)
T:StartTradeArrival(r,7)
local stale=timer
r:Hide()
assert(stale.cancelled)
r:Show()
T:StartTradeArrival(r,7)
stale.callback()
assert(r.arrivalID==7)
T:StopTradeArrival(r,true)
assert(timer.cancelled)
motion("normal")
T:StartTradeArrival(r,7)
r:Hide()
settled()
T:StartTradeArrival(r,7)
settled()
r:Show()
T:StartTradeArrival(r,7)
r.post={id=8}
tick(.01)
settled()
T:StartTradeArrival(r,7)
settled()
T:StartTradeArrival(r,8)
assert(r.arrivalID==8)
T:StopTradeArrival(r)
settled()
""")
