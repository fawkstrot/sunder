"""Window position controls share the final guild bulk-command fixture."""


def run(lua):
    lua.execute("""
local wm=Core.Components.WindowManager
local profile=Core.db.profile
local oldAnchor,dispatch,save=profile.positionAnchor,Core.Dispatch,FCF_SavePositionAndDimensions
local resolve=wm.SizeWindow

local main=CreateFrame("Frame",nil,UIParent)
main:SetSize(600,250)
local native=CreateFrame("Frame",nil,UIParent)
native:SetSize(504,316);native:Hide()
local cold={hubWidth=420,hubHeight=270}
local room=G.room
local geometry,state=G:RoomGeometry()
local oldMax,restore=room.maximized,state.roomRestore
room.maximized=true
local oldPoint,oldX,oldY=geometry.hubPoint,geometry.hubX,geometry.hubY
local point,parent,relative,x,y=room.hub:GetPoint()

local windows={
  main={kind="main",host=ui.mainControls,frame=main,settings={}},
  guild={kind="room",host=room,frame=room.hub,settings=geometry,state=state},
  cold={kind="room",settings=cold,state=cold},
  native={kind="native",window={chatFrame=native},frame=native,settings={}},
}
function wm:SizeWindow(id)return windows[id]end

local calls=0
function Core:Dispatch(event,key)
  assert(event=="config" and key=="framePosition")
  calls=calls+1
end
local saved=0
FCF_SavePositionAndDimensions=function(frame)assert(frame==native);saved=saved+1 end
local function at(id,p,h,v)
  local a,b,c=wm:WindowPosition(id)
  assert(a==p and b==h and c==v,id.." anchor mismatch")
end
profile.positionAnchor={point="BOTTOMLEFT",xOfs=10,yOfs=20}
assert(not wm:CanPositionWindow("missing"))
assert(not wm:SetWindowPosition("main","BAD",0,0))
assert(not wm:SetWindowPosition("main","CENTER",0/0,0))
assert(not wm:SetWindowPosition("main","CENTER",0,math.huge))
combat=true
assert(not wm:ResetWindowPosition("main"))
combat=false
main.sunderResizeState={}
assert(not wm:ResetWindowPosition("main"))
main.sunderResizeState=nil
at("main","BOTTOMLEFT",10,20)
assert(calls==0 and wm:SetWindowPosition("main","TOPRIGHT",-71,-38))
assert(calls==1)
at("main","TOPRIGHT",-71,-38)
assert(wm:ResetWindowPosition("main"))
at("main","CENTER",0,0)
local allowed,reason=wm:CanPositionWindow("guild")
assert(not allowed and reason and not wm:ResetWindowPosition("guild"))
room.maximized,state.roomRestore=false,nil
local minimized=room.minimized
room.minimized=true
assert(not wm:ResetWindowPosition("guild"))
room.minimized=false
assert(wm:SetWindowPosition("guild","TOPLEFT",51,-76))
at("guild","TOPLEFT",51,-76)
local a,owner,r,b,c=room.hub:GetPoint()
assert(a=="TOPLEFT" and owner==UIParent and r==a and b==51 and c==-76 and geometry.hubX==51)
assert(wm:SetWindowPosition("cold","BOTTOMLEFT",-10,9999))
at("cold","BOTTOMLEFT",0,UIParent:GetHeight()-270)
assert(not windows.cold.frame and cold.hubWidth==420 and cold.hubHeight==270)
windows.native.settings.movementLocked=true
assert(not wm:ResetWindowPosition("native"))
windows.native.settings.movementLocked=false
assert(wm:SetWindowPosition("native","TOPRIGHT",-10,0))
at("native","TOPRIGHT",-10,-wm:HeaderHeight())
assert(saved==1 and not native:IsShown())
native.isTemporary=true
assert(wm:ResetWindowPosition("native"))
assert(saved==1)
native.isTemporary=nil
local layouts=Core.db.char.whisperLayouts
native.inUse=true
W.records[native]={key="positionTest",placement="detached"}
function native:GetEffectiveScale()return 2 end
assert(wm:SetWindowPosition("native","BOTTOMLEFT",9999,9999))
local layout=Core.db.char.whisperLayouts.positionTest
assert(layout.point=="BOTTOMLEFT" and layout.x==UIParent:GetWidth()/2-native:GetWidth())
assert(layout.y==UIParent:GetHeight()/2-native:GetHeight()-wm:HeaderHeight())
assert(W.records[native].saved.y==layout.y and saved==2)
W.records[native]=nil
native:SetHeight(600)
assert(wm:ResetWindowPosition("native"))
at("native","CENTER",0,UIParent:GetHeight()/4-native:GetHeight()/2-wm:HeaderHeight())
Core.db.char.whisperLayouts=layouts

room.hub:ClearAllPoints();room.hub:SetPoint(point,parent,relative,x,y)
geometry.hubPoint,geometry.hubX,geometry.hubY=oldPoint,oldX,oldY
room.maximized,state.roomRestore,room.minimized=oldMax,restore,minimized
profile.positionAnchor,Core.Dispatch,FCF_SavePositionAndDimensions=oldAnchor,dispatch,save
wm.SizeWindow=resolve
""")
