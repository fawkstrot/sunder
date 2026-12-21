"""Register localized page names for the room/mover UI harness."""

saved_features = lua.globals().Core.features
for source in ('Features.lua', 'Modules/EllesmereOptions.lua', 'Modules/EllesmereEditMode.lua'):
    lua.execute(root.joinpath(source).read_text(encoding='utf-8'), 'Sunder', lua.globals().vars)
lua.globals().Core.features = saved_features
lua.execute("""
local function group(name, children)
 return {type="group", name=name, childGroups=children and "tab", args=children or {}}
end
local chat=group("Chat", {
 windows=group("Fenster"), appearance=group("Darstellung"),
 messages=group("Nachrichten"), visibility=group("Sichtbarkeit"),
 whispers=group("Flüstern"),
 guild=group("Gildenchat"), party=group("Gruppenchat")
})
chat.childGroups="tree"
eui:BuildOptionModules(group("Sunder",{chat=chat}))
""")
