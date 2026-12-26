"""Regression cases for translated settings in the shared registry."""
import re

from lupa.lua51 import LuaRuntime
from work.settings_fixture import root, settings_runtime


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
                    "Match size for %s", "Keep in sync", "Keep size in sync with %s",
                    "Keep width in sync with %s", "Keep height in sync with %s",
                    "Link height", "Link width", "Link size", "Width only", "Height only",
                    "%s will resize from %s to %s.", "%s will stay at %s.",
                    "Test · %d:%02d · %s", "Spell name or ID", "8 hours",
                    "No recent Trade offers.", "Not in Trade.", "Waiting for offers.",
                    "No matches.", "No sellers in 5m.", "No buyers in 5m.",
                    "No recent sellers.", "No recent buyers."} <= keys
            assert any("Click an offer to whisper" in key for key in keys)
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
    local chat=options.args.chat.args
    local seen={}
    for index,key in ipairs({"windows","appearance","messages","visibility","whispers","guild","party","trade"}) do
      local path=core:GetSettingsPath(key)
      assert(path[1]=="chat" and path[2]==key and chat[key].order==index)
      assert(not seen[chat[key].name],locale.." duplicate page "..key)
      seen[chat[key].name]=true
    end
    local function check(actual,source)
      assert(actual==core:Localize(source) and actual~=source,locale.." missing "..source)
    end
    local access=options.args.whitelist.args
    check(access.intro.name,"On Forever, include the surname and skip the realm. Press Tab to complete a name and Enter to confirm. New characters start with no permissions.")
    check(access.add.validate(nil,"Bad#123"),"Enter a character name or Name-Realm.")
    local regional=RegionalUniqueNamesEnabled
    RegionalUniqueNamesEnabled=function() return true end
    check(access.add.validate(nil,"Bad#123"),"Enter a character’s full name.")
    RegionalUniqueNamesEnabled=regional
    local a=chat.windows.args.inspector.args
    check(a.match.name(),"Match size…")
    check(a.axis.values.both,"Width and height")
    check(a.width.validate(nil,"invalid"),"Enter a whole number from 1 to 9999.")
    assert(a.summary.name():find(core:Localize("Normal size"),1,true))
    assert(a.target.values()[a.target.get()] and not a.match.hidden())
    a.match.func()
    check(a.apply.name(),"Copy once")
    check(a.axis.values.width,"Width only")
    check(a.axis.values.height,"Height only")
    check(a.keep.name(),"Keep in sync")
    assert(a.title.name():find(core.Translate("Match size for %s",a.target.values().main),1,true))
    a.source.set(nil,"messages")
    a.keep.set(nil,true)
    check(a.apply.name(),"Link size")
    local source=core.Components.WindowManager:SizeWindow("messages")
    assert(a.keep.name()==core.Translate("Keep size in sync with %s",source.name))
    a.axis.set(nil,"height")
    check(a.apply.name(),"Link height")
    assert(a.keep.name()==core.Translate("Keep height in sync with %s",source.name))
    a.axis.set(nil,"width")
    check(a.apply.name(),"Link width")
    assert(a.keep.name()==core.Translate("Keep width in sync with %s",source.name))
    assert(not a.apply.hidden() and not a.apply.disabled())
    a.cancel.func()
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


def run():
    check_catalogs()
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
