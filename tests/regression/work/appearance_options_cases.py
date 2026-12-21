"""Exercise the real shared Appearance tree with saved and inherited choices."""

from work.settings_fixture import settings_runtime

lua = settings_runtime()
lua.execute("""
local appearance = options.args.chat.args.appearance
local page = appearance.args
assert(page.preview and page.preview.arg == "chatPreview" and page.preview.dialogControl == "SunderChatPreview",
  "Appearance should open with a chat preview")
local function visible(option)
  return not option.hidden or type(option.hidden) == "function" and not option.hidden()
end
local function count(group)
  local n = 0
  for _,option in pairs(group.args) do
    if option.type == "group" then assert(option.inline) end
    if visible(option) then
      if option.type == "group" then n = n + count(option)
      elseif option.type ~= "description" and option.type ~= "header" then n = n + 1 end
    end
  end
  return n
end
local controls = count(appearance)
assert(controls < 17)
print("Appearance controls on a fresh profile", controls)
local profile = core.db.profile
local typeface = page.typography.args
for _, section in pairs({typeface, page.surfaces.args}) do
  for _, option in pairs(section) do
    assert(option.type ~= "group" or not visible(option), "nested panel visible on fresh Appearance page")
  end
end
local base = typeface
assert(visible(base.fallback) and not visible(base.follow))
assert(visible(typeface.messageFontSize) and not visible(typeface.editor))
typeface.details.func()
assert(visible(typeface.editor) and visible(typeface.bubbles))
assert(not visible(typeface.editor.args.inherit))
profile.editBoxFont = "Saved face"
assert(visible(typeface.editor.args.inherit))
typeface.details.func()
assert(not visible(typeface.editor) and profile.editBoxFont == "Saved face")
assert(base.source.name():find("custom"))
function modules.Ellesmere:GetFontPath() return "Global.ttf" end
assert(visible(base.follow) and not visible(base.fallback) and base.source.name():find("Ellesmere"))
profile.followEllesmereFont = false
assert(visible(base.fallback) and profile.editBoxFont == "Saved face")
typeface.details.func()
local bubbles = typeface.bubbles.args
assert(visible(bubbles.font) and not visible(bubbles.externalFont))
EllesmereUI = {ChatBubbles={DB=function() return {enabled=true} end}}
assert(not visible(bubbles.enabled) and not visible(bubbles.font) and visible(bubbles.externalFont))
EllesmereUI = nil
profile.styleBubbleFonts = false
assert(not visible(bubbles.font) and not visible(bubbles.size) and visible(bubbles.enabled))
local surfaces = page.surfaces.args
assert(visible(surfaces.windowFrameStyle) and visible(surfaces.bodyPadding) and not visible(surfaces.editor))
surfaces.details.func()
assert(visible(surfaces.editor))
profile.whispers.distinguishReplies = false
assert(not visible(surfaces.replyColor))
profile.whispers.distinguishReplies = true
assert(visible(surfaces.replyColor))
local windows = page.windows.args
local w = profile.whispers
w.hubMatchChat, w.conversationLayout, w.conversationTabWidth = true, "tabs", 205
assert(not visible(windows.surfaces) and not visible(windows.conversationTabWidth))
w.hubMatchChat = false
assert(visible(windows.surfaces) and visible(windows.conversationTabWidth))
assert(windows.conversationTabWidth.get() == 205)
w.conversationLayout = "list"
assert(not visible(windows.conversationTabWidth) and not visible(windows.reset))
assert(w.conversationTabWidth == 205)
local saved = core:BuildOptions().args.chat.args.appearance.args.typography.args
assert(visible(saved.editor) and saved.editor.args.editBoxFont.get() == "Saved face")
function core:Dispatch() end
function modules.Whispers:RefreshHubStyle() end
profile.menuFont = "Other face"
saved.editor.args.inherit.func()
assert(profile.editBoxFont == "" and profile.menuFont == "Other face" and not visible(saved.editor.args.inherit))
""")
