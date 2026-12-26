"""Use real room chrome and the bulk fixture's simulated native callbacks."""


def run(lua):
    lua.execute("""
local wm, p = Core.Components.WindowManager, Core.db.profile
local h, cfg = G.room, G.room:HubSettings()
local originalPadding, originalMin = p.bodyPadding, p.windowMinHeight
p.bodyPadding, p.windowMinHeight = 32, 180
p.guildChat.rosterShown = false
h.minimized, h.maximized = false, false
h.hub:Show()
h.hub:SetHeight(220)
h:SaveHubGeometry()
h:LayoutHub()
wm:SetWindowLocked("guild",false)
wm:SetWindowLocked("main",false)
ui.container:SetHeight(220)
local minimum = wm:RosterExpandedHeight(h)
assert(minimum>220)
assert(wm:MatchWindowSize("main","guild","height",true))
local config = Core:GetModule("Config")
local refresh, changes = config.WindowGeometryChanged, 0
function config:WindowGeometryChanged() changes=changes+1 end
do
 local savedWidth,minimumWidth,oldFont=p.frameWidth,p.windowMinWidth,p.messageFontSize
 local oldW=cfg.hubWidth
 p.windowMinWidth,p.messageFontSize=280,18
 cfg.hubWidth=280
 h.hub:SetWidth(280)
 h.inMain=true
 local start=wm:WindowSize("guild")
 assert(wm:MatchWindowSize("main","guild","width",true))
 assert(p.frameWidth==start)
 local before=changes
 G:SetRosterShown(true)
 local after=wm:WindowSize("guild")
 assert(after>start and p.frameWidth==after and changes>before,"docked roster failed to notify linked width")
 G:SetRosterShown(false)
 assert(p.frameWidth==start,"docked roster left the old minimum when hidden")
 wm:UnlinkWindowSize("main","width")
 -- Model the settled native width. This fixture does not apply the dispatch.
 local original=ui.container:GetWidth()
 ui.container:SetWidth(start)
 G:SetRosterShown(true)
 assert(p.frameWidth==start and cfg.hubWidth==280,"docked roster resized an unlinked window")
 G:SetRosterShown(false)
 h.inMain=nil
 p.frameWidth,p.windowMinWidth,p.messageFontSize=savedWidth,minimumWidth,oldFont
 cfg.hubWidth=oldW;h.hub:SetWidth(oldW);ui.container:SetWidth(original)
end
local prior=config.inspector
config.inspector={id="guild",mode="position"}
h.hubChrome:GetScript("OnDragStart")(h.hubChrome,"LeftButton")
assert(h.hubMoving)
h.hubChrome:GetScript("OnDragStop")(h.hubChrome,"LeftButton")
assert(changes>0,"a room drag left precise position controls stale")
config.inspector=prior
changes=0
G:ToggleRoster()
assert(h.hub:GetHeight()==minimum and p.frameHeight==minimum and changes>0,
  "showing roster did not refresh linked geometry and inspector")
-- The same deferred update as an editor-size setting must reach a linked follower.
local savedFont=p.editBoxFontSize
p.editBoxFontSize=24
h:LayoutHub()
wm:WindowGeometryChanged()
local grown=wm:RosterExpandedHeight(h)
assert(grown>minimum and h.hub:GetHeight()==grown and p.frameHeight==grown,"new draft size left a linked window behind")
p.editBoxFontSize=savedFont
h.hub:SetHeight(minimum)
h:LayoutHub()
h:SaveHubGeometry()
wm:WindowGeometryChanged()
assert(p.frameHeight==minimum)
wm:UnlinkWindowSize("main","height")

-- Changing membership display from settings and via a collapsed header
-- share constraints, without expanding rooms just to edit a preference.
local roster = Core.features.guildChat.buildOptions().args.roster
assert(wm:MatchWindowSize("guild","main","height",true))
assert(h.hub:GetHeight()==minimum)
roster.set(nil,false)
assert(h.hub:GetHeight()==220 and cfg.hubHeight==220,"hiding the roster retained the minimum")
roster.set(nil,true)
assert(h.hub:GetHeight()==minimum and cfg.hubHeight==minimum)
G:ToggleRoster()
assert(h.hub:GetHeight()==220)
h:SetMinimized(true,true)
roster.set(nil,true)
assert(h.minimized and cfg.hubHeight==minimum)
roster.set(nil,false)
assert(h.minimized and cfg.hubHeight==220)
wm:UnlinkWindowSize("guild","height")
assert(wm:MatchWindowSize("main","guild","height",true))
G:ToggleRoster()
if h.finishCollapse then h.finishCollapse() end
assert(not h.minimized and h.hub:GetHeight()==minimum and p.frameHeight==minimum)
wm:UnlinkWindowSize("main","height")

-- Before a native slot opens, the roster still imposes its height.
G.room=nil
local _,proposed,limited=wm:PreviewWindowSize("guild","main","height",false)
assert(proposed==minimum and limited and not G.room,"unopened roster minimum was absent from the preview")
G.room=h

-- An accepted field, including a clamped value, or an unchanged copy
-- must not clear a maximize restore just because a field lost focus.
p.mainChatRestore={width=623,height=minimum,anchor="CENTER"}
local saved=p.mainChatRestore
assert(wm:SetWindowDimension("main","width",623) and p.mainChatRestore==saved)
assert(wm:MatchWindowSize("main","guild","height",false) and p.mainChatRestore==saved)
assert(wm:MatchWindowSize("main","guild","height",true) and p.mainChatRestore==saved)
assert(select(2,wm:SizeOwner("main","height"))=="guild")
wm:UnlinkWindowSize("main","height")
p.mainChatRestore=nil

-- The old direct write bypassed locks, preview safety and combat guards.
local options=Core.features.whispers.buildOptions().args.visibility.args
assert(not options.reset and options.windowSettings,"keep position recovery in the guarded Windows inspector")
-- A preference never operates the window or acknowledges an unread message.
cfg.minimizeEdge="TOP"
h:SetMinimized(true,true)
G:CloseRoom()
G.unread=3
wm:SetWindowCollapseEdge("guild","BOTTOM")
assert(h.minimized and not h.hub:IsShown() and G.unread==3 and cfg.minimizeEdge=="BOTTOM",
  "changing direction restored a hidden room or acknowledged its messages")
assert(h.hubActionButtons.CollapseTop:IsShown() and h.hubActionButtons.CollapseTop.actionKey=="collapse-down"
  and not h.hubActionButtons.CollapseBottom:IsShown(),"restore lost the original collapse edge")
Core.features.guildChat.buildOptions().args.collapse.set(nil,"TOP")
assert(h.minimized and not h.hub:IsShown() and G.unread==3 and cfg.minimizeEdge=="TOP")
ui.mainControls.minimized=true
combat=true
wm:SetWindowCollapseEdge("main","BOTTOM")
assert(ui.mainControls.minimized and ui.mainControls:HubSettings().minimizeEdge=="BOTTOM",
  "selecting a future preference expanded General in combat")
combat=false
p.bodyPadding,p.windowMinHeight=originalPadding,originalMin
config.WindowGeometryChanged=refresh
""")
