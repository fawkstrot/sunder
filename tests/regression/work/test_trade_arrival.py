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
r.seller={}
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
local function tick(dt)
  now=now+dt
  r:GetScript("OnUpdate")(r,dt)
end
local function settled()
  assert(not r.arrivalID and not r.arrivalEdge:IsShown() and not r:GetScript("OnUpdate"))
  assert(not r.arrivalTimer and not r.arrivalMotion and not r.arrivalPost)
  assert(x(r.pitch)==8 and x(r.name)==16 and x(r)==22 and x(r.meta)==270)
end
local function steady()
  assert(r.arrivalID==r.post.id and r.arrivalEdge:IsVisible())
  assert(not r:GetScript("OnUpdate") and not r.arrivalMotion)
  assert(x(r.pitch)==8 and x(r.name)==16 and x(r)==22 and x(r.meta)==270)
  assert(timer==r.arrivalTimer and not timer.cancelled)
  assert(math.abs(timer.due-r.post.first-30)<.001,"freshness deadline drifted")
end
local function offer(id)
  return {id=id,offer=true,first=now,last=now}
end
r.post=offer(7)
-- Batch time counts against freshness, never against the visible slide.
local first=r.post.first
now=now+.1
T:StartTradeArrival(r,now)
assert(x(r.pitch)>13,"the batching delay swallowed the slide")
T:StopTradeArrival(r,true)
now=first
r.post=offer(7)
assert(T.IsTradeFresh and T:IsTradeFresh(r.post,r.seller),"missing first-receipt freshness policy")
T:StartTradeArrival(r,r.post.first)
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
T:StartTradeArrival(r,r.post.first)
assert(x(r.pitch)==8 and r.arrivalID==7)
tick(.5)
steady()
local original=timer
advance(26.959)
r.post.last=now
T:StartTradeArrival(r,r.post.first)
assert(now<30 and T:IsTradeFresh(r.post,r.seller) and timer==original)
steady()
-- A callback slightly ahead of the frame clock must not clear then resurrect New.
original.callback()
assert(timer~=original and refresh==0)
steady()
now=30
advance(0)
settled()
assert(refresh==1 and not T:IsTradeFresh(r.post,r.seller))
T:StartTradeArrival(r,r.post.first)
settled()
for _,mode in ipairs({"reduced","off"}) do
  motion(mode)
  r.post=offer(8)
  T:StartTradeArrival(r,r.post.first)
  steady()
  assert(edge==r.arrivalEdge)
  local opacity=edge:GetAlpha()
  advance(.32)
  motion("normal")
  T:StartTradeArrival(r,r.post.first)
  steady()
  assert(edge:GetAlpha()==opacity)
  advance(29.69)
  settled()
end
r.post=offer(9)
T:StartTradeArrival(r,r.post.first)
motion("off")
tick(.04)
advance(.3)
steady()
T:StopTradeArrival(r,true)
settled()
assert(refresh==3 and timer.cancelled)
T:StartTradeArrival(r,r.post.first)
local stale=timer
r:Hide()
assert(stale.cancelled)
r:Show()
T:StartTradeArrival(r,r.post.first)
stale.callback()
steady()
T:StopTradeArrival(r,true)
assert(timer.cancelled)
motion("normal")
T:StartTradeArrival(r,r.post.first)
r:Hide()
settled()
T:StartTradeArrival(r,r.post.first)
settled()
r:Show()
T:StartTradeArrival(r)
steady()
local oldTimer=timer
r.post=offer(10)
T:StartTradeArrival(r,r.post.first)
assert(oldTimer.cancelled and r.arrivalMotion)
oldTimer.callback()
assert(r.arrivalID==10)
r.post=offer(10) -- A replacement board can reuse the same numeric ID.
tick(.01)
settled()
now=r.post.first+1.4
T:StartTradeArrival(r,r.post.first)
assert(r.arrivalMotion and x(r.pitch)==8,"transfer restarted slide")
tick(1.61)
steady()
r.seller.hidden=true
T:StartTradeArrival(r,r.post.first)
settled()
assert(not T:IsTradeFresh(r.post,r.seller) and timer.cancelled)
r.seller.hidden=nil
assert(not T:IsTradeFresh(r.post,nil))
for _,invalid in ipairs({{id=11,first=now,offer=false},{id=11,offer=true},{offer=true,first=now}}) do
  r.post=invalid
  assert(not T:IsTradeFresh(r.post,r.seller))
  T:StartTradeArrival(r,r.post.first)
  settled()
end
""")
