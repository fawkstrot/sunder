"""Use the shipped registry, AceDB profiles and Sunder feature tree in both hosts."""

import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(os.environ["SUNDER_ADDON_ROOT"]).resolve()


def settings_runtime(locale="enUS"):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.globals().locale = locale
    lua.execute("""
    function GetLocale() return locale end
    function GetRealmName() return "Home" end
    function UnitNameUnmodified() return "Player" end
    function UnitClass() return "Mage", "MAGE" end
    function UnitRace() return "Human", "Human" end
    function UnitFactionGroup() return "Alliance" end
    function GetCurrentRegionName() return "US" end
    function GetCurrentRegion() return 1 end
    function InCombatLockdown() return false end
    function FCF_GetChatWindowInfo() end
    function geterrorhandler() return error end
    function securecallfunction(callback,...) return callback(...) end
    function strlenutf8(text) return select(2, text:gsub("[^\\128-\\191]", "")) end
    strmatch=string.match
    C_AddOns={GetAddOnMetadata=function() return "0.1.0" end}
    C_Timer={After=function(_,callback) callback() end}
    NORMAL_FONT_COLOR_CODE,FONT_COLOR_CODE_CLOSE="|cffffd100","|r"
    StaticPopupDialogs={}
    function StaticPopup_Show(key,text,_,data)
      popup={text=text,accept=function() StaticPopupDialogs[key].OnAccept(nil,data) end}
    end
    function CreateFrame(...) return makeFrame(...) end
    function makeFrame() return {RegisterEvent=function()end,SetScript=function()end} end
    function copy(t)
      if type(t)~="table" then return t end
      local values={}; for k,v in pairs(t) do values[k]=copy(v) end
      return values
    end
    """)
    for library in (
        "LibStub/LibStub.lua", "CallbackHandler-1.0/CallbackHandler-1.0.lua",
        "AceDB-3.0/AceDB-3.0.lua", "AceDBOptions-3.0/AceDBOptions-3.0.lua",
        "AceConfig-3.0/AceConfigRegistry-3.0/AceConfigRegistry-3.0.lua",
    ):
        lua.execute((root / "libs" / library).read_text(encoding="utf-8-sig"), name=library)
    lua.execute("""
    vars,modules={},{}
    core={NewModule=function(_,name) modules[name]={} end,
      GetModule=function(_,name) return assert(modules[name],name) end}
    LibStub:NewLibrary("AceAddon-3.0",1).NewAddon=function() return core end
    local media=LibStub:NewLibrary("LibSharedMedia-3.0",1)
    function media:GetDefault() return "Game default" end
    function media:HashTable() return {["Game default"]="Native.ttf"} end
    function media:Fetch(_,name) return self:HashTable()[name] end
    local dialog=LibStub:NewLibrary("AceConfigDialog-3.0",1)
    function dialog:SetDefaultSize() end
    function dialog:AddToBlizOptions() end
    local config=LibStub:NewLibrary("AceConfig-3.0",1)
    function config:RegisterOptionsTable(name,options)
      LibStub("AceConfigRegistry-3.0"):RegisterOptionsTable(name,options)
    end
    for _,lib in ipairs({"AceGUI-3.0","AceHook-3.0","LibEasing-1.0","lodash.wow"}) do
      LibStub:NewLibrary(lib,1)
    end
    """)
    for line in (root / "Sunder.toc").read_text(encoding="utf-8").splitlines():
        path = line.replace("\\", "/")
        if path.startswith("Sunder/") and path.endswith(".lua"):
            lua.execute((root / path).read_text(encoding="utf-8-sig"), "Sunder", lua.globals().vars, name=path)
    lua.execute("""
    function modules.Config:RegisterChatCommand() end
    function modules.Config:Print(text) notice=text end
    core:OnInitialize()
    before=copy(core.db.profile)
    modules.Config:OnEnable()
    options=core.Libs.AceConfigRegistry:GetOptionsTable("Sunder","dialog","AceConfigDialog-3.0")
    """)
    return lua


def register_ellesmere(lua):
    """Collect the actual row callbacks and values EUI receives for each page."""
    lua.execute("""
    local widgets={}
    local function row(label,get,set)
      local control={name=label,get=get,set=set}
      controls[label]=control
      if get then control.value=get() end
      return control
    end
    function widgets:SectionHeader() return nil,30 end
    function widgets:Button(_,label,_,action) row(label,nil,action); return nil,50 end
    function widgets:DualRow(_,_,left,right)
      assert(left.type=="button" and right.type=="button")
      dualRows[#dualRows+1]={left,right}
      row(left.text,nil,left.onClick); row(right.text,nil,right.onClick)
      return nil,50
    end
    function widgets:Toggle(_,label,_,get,set) row(label,get,set); return nil,50 end
    widgets.Checkbox=widgets.Toggle
    widgets.ColorPicker=widgets.Toggle
    function widgets:Slider(_,label,_,minimum,maximum,step,get,set)
      local r=row(label,get,set)
      r.minimum,r.maximum,r.step=minimum,maximum,step
      assert(type(r.value)=="number","Missing slider value for "..label)
      return nil,50
    end
    function widgets:Dropdown(_,label,_,values,get,set,order)
      local r=row(label,get,set)
      r.values,r.order=values,order
      return nil,50
    end
    nativeModules={}
    EllesmereUI={Widgets=widgets,IsSearchPrebuild=function() return true end,
      RegisterPlugin=function(id,spec)
        assert(id=="Sunder")
        for _,module in ipairs(spec.modules) do
          assert(not nativeModules[module.key],"Duplicate module "..module.key)
          nativeModules[module.key]=module
        end
        return true
      end}
    modules.Ellesmere:RegisterOptions()
    function renderNative(module,page,width)
      local group=assert(nativeModules[module],module)
      controls,dualRows={},{}
      group.buildPage(page or group.pages[1],{GetWidth=function() return width or 850 end},0)
      return controls
    end
    """)


def enable_inputs(lua):
    """Expose Enter, focus loss and Accept on the adapter's native input rows."""
    lua.execute("""
    EllesmereUI.IsSearchPrebuild=function() return false end
    function modules.Fonts:ApplyLabel() end
    local frame={}
    for _,key in ipairs({"SetPoint","SetTexture","SetColorTexture","SetAutoFocus","SetFontObject",
      "SetJustifyH","SetWordWrap","SetMultiLine","SetScrollChild","EnableMouse","GetFont","SetAlpha",
      "SetAllPoints","SetFrameLevel"}) do
      frame[key]=function() end
    end
    function frame:ClearAllPoints() self.point,self.anchors=nil,nil end
    function frame:SetPoint(...)
      self.point={...}
      self.anchors=self.anchors or {}
      self.anchors[self.point[1]]=self.point
    end
    function frame:SetAlpha(value) self.alpha=value end
    function frame:SetJustifyH(h) self.horizontal=h end
    function frame:SetJustifyV(v) self.vertical=v end
    function frame:GetStringWidth() return #(self.text or "")*8 end
    function frame:GetFrameLevel() return 1 end
    function frame:SetSize(w,h) self.width,self.height=w,h end
    function frame:SetWidth(w) self.width=w end
    function frame:SetHeight(h) self.height=h end
    function frame:GetStringHeight() return 18 end
    function frame:GetText() return self.text end
    function frame:SetText(text) self.text=text end
    function frame:CreateFontString() self.label=makeFrame("Label",nil,self);return self.label end
    function frame:CreateTexture() return makeFrame("Texture",nil,self) end
    function frame:SetScript(event,callback) self.scripts[event]=callback end
    function frame:GetScript(event) return self.scripts[event] end
    function frame:HookScript(event,callback)
      local previous=self.scripts[event]
      self.scripts[event]=function(...) if previous then previous(...) end; callback(...) end
    end
    function frame:fire(event,...) if self.scripts[event] then self.scripts[event](self,...) end end
    function frame:ClearFocus() self:fire("OnEditFocusLost") end
    inputs={}
    function makeFrame(kind,_,parent)
      local widget=setmetatable({scripts={},parent=parent},{__index=frame})
      if kind=="Button" then parent.accept=widget end
      if kind=="EditBox" then
        while not parent.label do parent=parent.parent end
        inputs[parent.label:GetText()]=widget
        widget.accept=parent.accept
      end
      return widget
    end
    """)
