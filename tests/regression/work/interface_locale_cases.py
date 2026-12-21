"""Regression cases for translated settings in the shared registry."""
import re

from lupa.lua51 import LuaRuntime
from work.settings_fixture import enable_inputs, register_ellesmere, root, settings_runtime


LOCALES = ("deDE", "esES", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW")


def check_catalogs():
    # Inspect the actual Lua values, including escaped paths and newlines.
    lua = LuaRuntime()
    reader = lua.eval("""
    function(locale, source)
      local env={ Locale=locale }
      function env:RegisterTranslations() end
      function env:RegisterCompactTranslations() end
      function env:RegisterInterfaceTranslations(tag, values)
        assert(tag==self.Locale and not self.catalog)
        self.catalog=values
      end
      assert(loadstring(source))("Sunder",{env})
      return assert(env.catalog)
    end
    """)
    keys = None
    for locale in LOCALES:
        path = root / "Sunder" / "Locales" / (locale + ".lua")
        catalog = reader(locale, path.read_text(encoding="utf-8-sig"))
        if keys is None:
            keys = set(catalog)
            assert {"Match size…", "Width follows %s", "Copy once", "Apply match",
                    "Test · %d:%02d · %s", "Spell name or ID", "8 hours"} <= keys
        assert set(catalog) == keys, (locale, set(catalog) ^ keys)
        for source, phrase in catalog.items():
            context = locale, source, phrase
            assert phrase.strip() == phrase and phrase and "\ufffd" not in phrase, context
            assert source.count("\n") == phrase.count("\n"), context
            for pattern in (r"\|c[\da-fA-F]{8}|\|r", r"/sunder [a-z]+", r"Sunder Fish|SUNDER1:"):
                assert re.findall(pattern, source) == re.findall(pattern, phrase), context
            # Compare each specifier to its source argument even if reordered.
            slots = r"%(?:(\d+)\$)?([0-9.]*[sdf%])"
            original = [spec for _, spec in re.findall(slots, source) if spec != "%"]
            actual = [pair for pair in re.findall(slots, phrase) if pair[1] != "%"]
            assert phrase.count("%%") == source.count("%%"), context
            if any(index for index, _ in actual):
                assert all(index for index, _ in actual), context
                assert {int(i) for i, _ in actual} == set(range(1, len(original)+1)), context
                assert all(spec == original[int(i)-1] for i, spec in actual), context
            else:
                assert [spec for _, spec in actual] == original, context


def check_locale(lua):
    lua.execute("""
    for module,spec in pairs(nativeModules) do
      local seen={}
      for _,page in ipairs(spec.pages) do
        assert(not seen[page],locale.." duplicate tab in "..module..": "..page)
        seen[page]=true
        renderNative(module,page)
      end
    end
    local chat=options.args.chat.args
    for index,key in ipairs({"windows","appearance","messages","visibility","whispers","guild","party"}) do
      local module,page=modules.Ellesmere:GetOptionsDestination(core:GetSettingsPath(key))
      assert(module=="chat" and page==chat[key].name,locale.." route "..key)
      assert(nativeModules.chat.pages[index]==page)
    end
    local function check(actual,source)
      assert(actual==core:Localize(source) and actual~=source,locale.." missing "..source)
    end
    local a=chat.windows.args.inspector.args
    check(a.match.name(),"Match size…")
    check(a.axis.values.both,"Width and height")
    check(a.width.validate(nil,"invalid"),"Enter a whole number from 1 to 9999.")
    assert(a.summary.name():find(core:Localize("Normal size"),1,true))
    local window=renderNative("chat",chat.windows.name)
    assert(window[a.match.name()] and window[a.target.name].values._noLoc)
    a.match.func()
    check(a.apply.name(),"Copy once")
    a.keep.set(nil,true)
    check(a.apply.name(),"Apply match")
    assert(renderNative("chat",chat.windows.name)[a.apply.name()])
    a.match.func()
    check(options.args.auctions.args.duration.values[8],"8 hours")
    check(options.args.stunMeters.args.filters.args.search.name,"Spell name or ID")
    local display=core.Translate("Width follows %s","Home 100% %s")
    assert(display:find("Home 100% %s",1,true) and not display:find("Width follows",1,true))
    local label=vars[3].chatWindowLabel
    local frame={GetName=function()return "ChatFrame8" end}
    assert(label(frame,"Home")=="Home" and label(frame,"Window")=="Window")
    local fallback=label(frame)
    assert(fallback==core.Translate("Chat window %s","8") and fallback~="Chat window 8")
    check(label({GetName=function()end}),"Chat window")
    local sample=core.Translate("Test · %d:%02d · %s",3,4,"Name")
    assert(sample:find("3:04",1,true) and sample:find("Name",1,true))
    """)


def check_dropdown_fit():
    lua = settings_runtime("frFR")
    register_ellesmere(lua)
    enable_inputs(lua)
    lua.execute("""
    local widgets=EllesmereUI.Widgets
    local original=widgets.Dropdown
    local width,title,button,menu,value
    local function region(w)
      return {IsObjectType=function(_,kind)return kind=="FontString"end,
        GetStringWidth=function()return w end,SetWidth=function(self,n)self.width=n end,
        SetWordWrap=function()end, SetMaxLines=function()end}
    end
    function widgets:Dropdown(parent,label,y,labels,get,...)
      original(self,parent,label,y,labels,get,...)
      if button then return nil,50 end
      menu=labels._menuOpts
      value=region(168)  -- measured selected value in the French Whispers panel
      button={width=200,
        IsObjectType=function(_,kind)return kind=="Button"end,
        GetRegions=function()return value end,GetWidth=function(self)return self.width end,
        SetWidth=function(self,n)self.width=n end}
      return {GetChildren=function()return button end, GetWidth=function()return width end,
        GetRegions=function()return region(title) end},50
    end
    local function render(rowWidth,titleWidth)
      width,title,button=rowWidth,titleWidth,nil
      renderNative("chat",options.args.chat.args.whispers.name)
      assert(button and value.width<=button.width-40)
    end
    render(915,224)
    assert(value.width>=168 and button.width<400,"The selected translation is cut off")
    render(440,180)
    assert(button.width<=208,"Value covers the row label")
    render(915,670)
    assert(button.width==200,"Widening clipped the existing label")
    canaccessvalue=function(w)return w~=title end
    render(915,8)
    assert(button.width==200,"Used a restricted label measurement")
    assert(menu and menu.maxTextWidthPct<1)
    local item={_label=region(300)}
    function item._label:IsTruncated()return self.truncated end
    function item._label:GetText()return "A long profile 100% %s" end
    GameTooltip={SetOwner=function(self,owner)self.owner=owner end,
      SetText=function(self,text)self.text=text end,Show=function(self)self.shown=true end,
      IsOwned=function(self,owner)return owner==self.owner end,Hide=function(self)self.shown=false end}
    menu.onItemHover("key",item)
    assert(not GameTooltip.shown)
    item._label.truncated=true
    menu.onItemHover("key",item)
    assert(GameTooltip.shown and GameTooltip.text==item._label:GetText())
    menu.onItemLeave("key",{})
    assert(GameTooltip.shown)
    menu.onItemLeave("key",item)
    assert(not GameTooltip.shown)
    """)


def run():
    check_catalogs()
    check_dropdown_fit()
    # Deliberately unlike the packaged text, to catch a hardcoded word or a
    # translated data value even when that word happens to be identical.
    lua = settings_runtime()
    lua.execute("""
    core:RegisterInterfaceTranslations("different", { ["Alpha"] = "ignored" })
    assert(core:Localize("Alpha")=="Alpha")
    core:RegisterInterfaceTranslations("enUS", {
      ["Alpha"]="Alfa", ["Go to %s at %d%%."]="%2$02d%% • %1$s • %1$s",
      ["Swap %s / %s"]="%2$s / %1$s",
      ["Are you sure?"]="Proceed?", ["Input rejected"]="Bad input",
    })
    local translate=core.Translate
    assert(translate("Alpha")=="Alfa")
    assert(translate("Alpha %.")=="Alpha %.")
    assert(translate("Go to %s at %d%%.", "User %2$s", 9)=="09% • User %2$s • User %2$s")
    assert(translate("Swap %s / %s", "First", "Second")=="Second / First")
    assert(translate("Fallback %.1f%%", 4)=="Fallback 4.0%")
    local values={Alpha="Alpha", [2]="B", [false]="Alpha"}
    local fonts={Alpha="Alpha"}
    local tree={args={
      media={type="select",name="font",dialogControl="LSM30_Font",values=fonts},
      pick={type="select",name="Alpha",values=values,usage="Alpha",confirmText="Are you sure?"},
      check={type="multiselect",values=values},
      dynamic={type="select",name=function()return "Alpha"end,nameLocalized=true,
        values=function()return values end, confirm=function(info,a,b)
          info.seen=b
          if a then return "Are you sure?" end
          return false
        end},
      input={type="input",validate=function(_,v) return v=="valid" or "Input rejected" end},
      method={type="input",validate="Alpha",confirm="Alpha"},
    }}
    core:LocalizeOptions(tree)
    local a=tree.args
    fonts.New="registered.ttf"
    assert(a.media.values==fonts and a.media.values.Alpha=="Alpha" and a.media.values.New,
      "Localization copied the live media registry or changed a font path")
    assert(a.pick.name=="Alfa" and a.pick.usage=="Alfa" and a.pick.confirmText=="Proceed?")
    assert(a.pick.values.Alpha=="Alfa" and a.pick.values[2]=="B" and a.check.values[false]=="Alfa")
    assert(values.Alpha=="Alpha" and a.dynamic.values()==values and a.dynamic.name()=="Alpha")
    assert(not a.dynamic.nameLocalized and a.method.validate=="Alpha" and a.method.confirm=="Alpha")
    local info={}
    assert(a.dynamic.confirm(info,true,123)=="Proceed?" and info.seen==123)
    assert(a.dynamic.confirm(info,false,456)==false and info.seen==456)
    assert(a.input.validate(nil,"invalid")=="Bad input" and a.input.validate(nil,"valid")==true)
    """)
