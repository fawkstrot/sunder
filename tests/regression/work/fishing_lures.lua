-- Extend the live Fishing fixture, then leave it ready for the gear-set checks.
local originalFrame, originalNotify = CreateFrame, F.Notify
local oldEnum, oldTimer = Enum, C_Timer
local bag, unusable, cd, alerts, clock, t = {}, {}, {}, {}, nil, 100
local enchantMS, busy
local button = F.button
function button:GetAttribute(k) return self.attrs[k] end
function UnitCastingInfo() if busy then return "Applying" end end
function F:Notify(s) alerts[#alerts+1]=s end
function GetTime() return t end
C_Timer={NewTicker=function(interval,fn)
  assert(interval==1 and not clock)
  clock={tick=fn,Cancel=function(self) assert(clock==self);clock=nil end}
  return clock
end}
function CreateFrame(...)
  local panel=originalFrame(...)
  function panel:SetPoint(...) end
  function panel:SetHeight(h) self.height=h end
  function panel:EnableMouse(v) assert(not v) end
  function panel:SetWidth(w) assert(w>20);self.width=w end
  function panel:CreateTexture()
    return {SetAllPoints=function()end,SetColorTexture=function()end,
      SetPoint=function(self,p) self.point=p end, SetSize=function(self,w,h) self.width,self.height=w,h end,
      Show=function(self) self.visible=true end,Hide=function(self) self.visible=false end}
  end
  function panel:CreateFontString()
    return {SetPoint=function()end,SetWordWrap=function()end,SetText=function(self,s) self.text=s end,
      GetStringWidth=function(self) return #self.text*6 end}
  end
  function panel:Show() self.visible=true end
  function panel:Hide() self.visible=false end
  return panel
end
C_Item.GetItemCount=function(id,bank) assert(bank==false);return bag[id] or 0 end
C_Item.IsUsableItem=function(id) return not unusable[id] end
C_Item.GetItemCooldown=function(id) return t,cd[id] or 0,true end
C_PaperDollInfo={GetTemporaryEnchantmentInfo=function(slot)
  assert(slot==16)
  if enchantMS then return {remainingTimeMs=enchantMS,hasExpirationTime=true} end
end}
local function changed() F:OnEvent("BAG_UPDATE_DELAYED") end
local function armed(id)
  assert(button.attrs.type=="macro" and F.applied=="Apply lure")
  assert(button.attrs.macrotext=="/stopmacro [combat]\n/use item:"..id.."\n/use 16")
end
local function cast()
  assert(F.applied=="Cast" and button.attrs.type=="spell" and not button.attrs.macrotext)
end
local opts=Core.feature.buildOptions().args
for key, value in pairs(Core.defaults.profile.fishing) do config[key]=value end
bag[6533]=2;bag[6532]=2
F:Command("lure off");cast()
F:Command("lure on");armed(6533)
assert(#alerts==2 and opts.lureChoice.get()=="best" and opts.lureDisplay.get())
assert(F.lurePanel.visible and F:Status():find("Attractor"))
busy=true;button:PreClick();assert(button.attrs.type==nil);button:PostClick();armed(6533);busy=false
unusable[6533]=true;changed();armed(6532)
unusable[6533]=nil;cd[6533]=4;changed();armed(6532)
cd[6533]=nil;button:PreClick();armed(6533)
opts.lureChoice.set(nil,"6532");armed(6532);assert(#alerts==3)
changed();assert(#alerts==3)
bag[6532]=nil;changed();cast();changed();assert(#alerts==4)
opts.lureChoice.set(nil,"best");armed(6533)
enchantMS=599999;button:PreClick();cast()
assert(clock and F.lurePanel.label.text:find("10:00"))
t=t+1;clock.tick();assert(F:Status():find("9:59"))
local panel=F.lurePanel
assert(panel.label.size==15 and panel.height==26,"readable lure text in the existing panel")
local warning=panel.warning
local before=#alerts
enchantMS=30001;changed()
assert(not warning.visible and panel.label.text:find("0:31"))
t=t+1;clock.tick()
assert(warning.visible and panel.label.text:find("|cffffba550:30") and warning.point=="BOTTOMLEFT")
local full=warning.width
assert(full<=panel.width and warning.height==2)
t=t+15;clock.tick()
assert(panel.warning==warning and warning.width==full/2 and panel.label.text:find("0:15") and #alerts==before)
enchantMS=120000;changed();assert(not warning.visible)
enchantMS=22000;changed();assert(warning.visible)
opts.lureDisplay.set(nil,false);assert(not F.lurePanel.visible)
assert(not warning.visible)
opts.lureDisplay.set(nil,true);assert(F.lurePanel.visible)
assert(warning.visible)
channel="Fishing";F:Refresh();assert(F.applied=="Interact")
enchantMS=nil;t=t+600;clock.tick()
assert(not warning.visible)
assert(not clock and action("SPACE")=="INTERACTTARGET" and not button.attrs.macrotext)
channel=nil;F:Refresh();armed(6533)
stateCombat();changed();assert(not F.lurePanel.visible and action("SPACE")=="JUMP")
enchantMS=30000;peace();cast();assert(clock)
assert(warning.visible)
F:Command("auto off");pole=false;F:OnEvent("PLAYER_EQUIPMENT_CHANGED",16)
assert(not warning.visible)
assert(not clock and not F.lurePanel.visible);cast()
pole=true;enchantMS=nil;unknown=true;F:OnEvent("PLAYER_EQUIPMENT_CHANGED",16);cast()
unknown=false;F:OnEvent("GET_ITEM_INFO_RECEIVED",100);armed(6533)
C_PaperDollInfo=nil;changed();cast()
Enum={WeaponSlot={MainHand=0},ItemEnchantType={Permanent=1}}
C_Item.GetWeaponEnchantInfo=function(slot)
  assert(slot==0);return {{hasEnchant=true,enchantType=1},{hasEnchant=true,enchantType=2,timeLeft=12300}}
end
F:OnEvent("WEAPON_ENCHANT_CHANGED");cast();assert(clock)
C_Item.GetWeaponEnchantInfo=function() return {} end
changed();armed(6533);assert(not clock)
opts.lureAlerts.set(nil,false)
local n=#alerts
for _, id in ipairs({6533,6532,7307,6530,6811,6529}) do
  bag={[id]=1};changed();armed(id)
end
bag={};changed();cast();assert(#alerts==n)
bag[6530]=4;changed();armed(6530)
F:Command("lure off");cast();assert(not F.lurePanel.visible)
F:Command("lure on");armed(6530)
Core.feature.resetOptions();assert(not F.wanted and not button.attrs.macrotext and not F.lurePanel.visible)
C_Item.GetWeaponEnchantInfo=nil
CreateFrame,F.Notify,Enum,C_Timer=originalFrame,originalNotify,oldEnum,oldTimer
F:Command("auto on")
