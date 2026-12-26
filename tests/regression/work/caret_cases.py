"""Native caret presentation uses only visible, accessible cursor geometry."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime


def check_caret():
    lua = LuaRuntime(unpack_returned_tuples=True)
    path = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder/Components/EditBoxCaret.lua"
    lua.execute("""
Core={Components={EditBoxMixin={}},motion="normal"}
function Core:GetChatMotion() return self.motion end
local secret={}
function canaccessvalue(v) return v~=secret end
local widget={}
local created=0
function CreateFrame(_,_,parent)
  created=created+1
  return setmetatable({parent=parent,shown=true},{__index=widget})
end
function widget:CreateTexture() return CreateFrame(nil,nil,self) end
function widget:SetSize(w,h) self.w,self.h=w,h end
function widget:SetAlpha(a) self.alpha=a end
function widget:SetPoint(p,other,relative,x,y) self.x,self.y=x,y end
function widget:SetScript(event,fn) self[event]=fn end
function widget:ClearAllPoints() end
function widget:EnableMouse(value) assert(not value) end
function widget:SetColorTexture() end
function widget:Show() self.shown=true end
function widget:Hide() self.shown=false end
box=Core.Components.EditBoxMixin
function box:IsVisible() return not self.hidden end
function box:HasFocus() return not self.blurred end
function box:GetWidth() return self.width or 100 end
function box:GetHeight() return 24 end
assert(loadstring(...))("Sunder",{Core})
local function move(x) box:UpdateCaretAccent(x,-4,1.5,16) end
box:StopCaretAccent()
Core.motion="off"
move(40)
assert(created==0)
Core.motion="normal"
move(40)
local a=box.sunderCaretAccent
assert(a.parent==box and a.shown and a.OnUpdate and created==3)
assert(a.x<=40 and a.x+a.w>=41 and a.y-a.h>=-24 and a.y<=-17)
assert(a.line.w>=5 and a.line.w<=7 and a.line.h<=2)
local peak=a.glow.alpha
a:OnUpdate(.12)
assert(a.glow.alpha>0 and a.glow.alpha<peak)
for x=41,99 do move(x) end
assert(created==3 and a.glow.alpha==peak and a.x+a.w<=100)
a:OnUpdate(.12)
assert(a.OnUpdate,"new movement inherits the old deadline")
a:OnUpdate(.1)
assert(not a.OnUpdate and a.shown and a.line.alpha>0 and a.glow.alpha<peak)
local steady=a.line.alpha
Core.motion="reduced"
move(0)
assert(a.shown and a.x>=0 and not a.OnUpdate and a.line.alpha==steady)
Core.motion="off"
move(0)
assert(not a.shown)
Core.motion="normal"
for _,bad in ipairs({{secret,-4,1,16},{4,secret,1,16},{4,-4,secret,16},{4,-4,1,secret},
  {0/0,-4,1,16},{-1,-4,1,16},{101,-4,1,16},{4,1,1,16},{4,-12,1,16},{4,-4,1,0},{}}) do
  move(10)
  box:UpdateCaretAccent(unpack(bad))
  assert(not a.shown and not a.OnUpdate)
end
for _,key in ipairs({"hidden","blurred","width"}) do
  move(10)
  box[key]=secret
  move(20)
  assert(not a.shown and not a.OnUpdate)
  box[key]=nil
end
move(10)
box.hidden=true
a:OnUpdate(.01)
assert(not a.shown and not a.OnUpdate)
box.hidden=nil
function box:GetTextInsets()return 25,8,4,4 end
move(11)
assert(not a.shown,"stale caret overlaps the visible address")
move(25)
assert(a.shown and a.x>=21,"missing mark at the empty cursor position")
move(80)
assert(a.shown and a.x>70)
move(10)
box:StopCaretAccent()
assert(not a.shown and not a.OnUpdate and created==3)
""", path.read_text(encoding="utf-8-sig"))
