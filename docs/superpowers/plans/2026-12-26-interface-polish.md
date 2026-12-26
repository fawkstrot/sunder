# Sunder interface polish implementation plan

**Goal** — Make it easier to read, switch, resize and use Sunder on Forever. Keep the existing bronze and inherited looks, native actions and user preferences. Carry the work from the 5a84956 audit through local installation.

**Design and scope** — Use the existing shared controls. A tighter universal inset would lose separation on wide windows. A smaller constant on native tabs alone would still leave unequal gaps on narrow ones. Measure native and room content before allocating spare width to both. Keep the first header aligned to the room edge. Retain the hierarchy of readable titles, smaller secondary detail and crisp gold counts. Use button-state changes for direct feedback and limit animated movement to work that already has a transition.

**Architecture** — Lua 5.1, native Forever frames, AceGUI and the optional Ellesmere integration. WindowManager and its components own shared geometry, selection, surface, pointer feedback and motion. Feature adapters own their data. Keep restricted values out of arithmetic, preserve the original full label, avoid new polling and never change chat registration, recipient choice, saved history, gear, locks or bindings to fix presentation. No vendored changes.

### Reproducible acceptance cases

Each numbered case is one point. Repeat the same cases on the original and candidate builds. A new regression fails the candidate. These checks are independent of the subjective weighted design assessment in the private comparison report.

1. Preserve the native receiving window, exact draft and original data on return from Trade, and keep both General counts independent through overflow and selection.
2. At 625 units with 13-unit titles the gaps from one complete label to the next mark agree across General, Combat Log, Whispers, Party and Trade. Preserve the left edge, divider and whole-tab mouse targets.
3. In the same row at 480 units fit Party before More, keep whole tabs at the one-unit boundary, and recover the wide layout on resize. Preserve saved order and the distinct bubbles hit area.
4. At 296 units keep the long detached title clear of Search, menu and collapse. Expand to show the full text. Preserve the native title for tooltips and re-docking.
5. Native tabs show a left-button press, including selected and hovered states, without losing the selection line, tinting unread digits or leaving the feedback behind on hide or reuse.
6. On the middle page of a 225-line Raid archive at 348 × 253, keep Older and Newer clear of the roster, heading and usable text. Reclaim unused paging space.
7. At the Trade minimum with 20-unit messages and 32-unit padding, display the complete empty state clear of the filter rule. Preserve the first offer and the user's query.
8. Keep the lure countdown and application prompt clear of the default General header at 720 and 768 units high. Retain the existing full-height placement.
9. Reverse a room collapse at 120 ms and again before completion without a jump, a changed expanded rectangle or a stale animation. Check both edges and all motion settings.
10. Keep the Whispers filter strip with its opaque body during collapse and restore. Clip the partially visible content and prevent orphan controls on the first restore frame.
11. Show more of ordinary long names in the default people pane including unread rows. Keep two actions, metadata, selection, row access, saved widths and the existing 130-unit default.
12. Make a private recipient identifiable while composing if the visible label cannot distinguish the intended contact. Preserve the implicit prompt for an identified recipient, native focus and draft content.
13. Bring the Windows and Read icons up to the existing small-icon standard. Check 10, 12 and 16 units on both surfaces and preserve distinct command meanings.
14. Make settings subtab text readable with the form labels in normal, active and disabled states. Remove redundant title-only tooltips while preserving useful hints and restoring pooled widgets.
15. Give the single-line Auctions watchlist rows at least a 22-unit target while keeping multi-line prices readable and the detail actions reachable.
16. Reduce visual competition between the light behind an unread count and the digits. Preserve the opaque number, finite arrival cue, synchronized repeating cue and steady Reduced and Off behavior.
17. Keep the unfilled extent of a low-health friendly bar discernible on dark scenes without touching the native name, visibility policy or protected health calculation.
18. At minimum Guild size and large type keep the roster filters, search, a complete member and at least one live message clear of the announcement and editor. Preserve saved widths and explicit Show actions.
19. Prevent other labels and rules from showing through standalone settings dialogs. Preserve optional host skins, user chat opacity and pooled cleanup.

### Work order and review

- [x] Start with `Components/ChatTab.lua`, `ChatDockTabs.lua`, `RoomAccess.lua` and `GroupTabs.lua`. Remove the test-only right inset from `test_global_appearance.py`, reproduce the gap and admission failures and add real-frame checks to `12_room_access.lua`. Use the measured title region for the line, badge and glow. Verify docked, reordered, grouped and detached tabs, custom padding, compact fonts, hover and long titles.
- [ ] Test the specific archive, Trade and Fishing failures through `party_chat`, `trade_view` and `fishing`. Correct their own layout functions. Inspect normal and minimum sizes before and after each change.
- [ ] Reproduce the room reversal through a real header action. Check the held geometry and transition registration in the Whispers and roster harnesses. Use the shared current-height transition and body owner. Compare the quarter, half, last and interrupted frames and test rapid toggles, hide, combat and motion switches.
- [ ] Check member labels in the existing `LayoutPersonRow` and reply prompt in `WhisperReply.lua`. Test tall names, identical prefixes, selected and scrolled rows, archive replay, reduced width, full and missing class data, pooled and Battle.net identities. Keep all changes presentational.
- [ ] Use the existing action mask generator and platform coverage. Scope settings improvements to Sunder hosts. Test `settings094`, `sunder_platform`, `auctions` and `nameplates` and visually compare the affected controls in both styles, including release and reuse.
- [ ] Compare light and pointer states on busy tabs, toasts, counters, hover and pressed actions. Confirm no new idle animation work. Keep an evolving list of additional findings, including simulator limitations, in the private evidence.
- [ ] Each pass needs a failing reproduction, a focused pass, full regression run and independent engineering and image review of the frozen candidate. Recheck source and documentation, including Unreleased. Preserve failures and original renders. The coordinator alone records decisions and commits.
- [ ] Verify the whole series with named tests, no-addon comparison and six smoke scenarios. Recheck original versus final images. Follow the [local delivery procedure](../../DEVELOPMENT.md#local-addon-delivery) from reviewed local master. Compare both packages, installed files and backup. No remote or game interaction.

### Sources and limits

For Trade, [Forever’s FontString API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua#L311-L323) exposes text height. [Shared UI templates](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.lua#L725-L732) check truncation. EllesmereUIOptions 10.2.3, `ActionBars_Options/BarVisibilityLayout_Options.lua` lines 67–76, measures after wrapping. Fit the translated board hint in that order and check compact and expanded forms without modifying the results layout.

For history, [Forever’s tab templates](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/Shared/TabSystem/TabSystemTemplates.lua#L14-L20) use opposing anchors available through [the region API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua). [AceGUI’s heading](https://github.com/WoWUIDev/Ace3/blob/master/AceGUI-3.0/widgets/AceGUIWidget-Heading.lua) also changes the remaining span with content. Bound the caption by the first reserved action and release the pager span for one-page histories. Exercise both directions and resize on the middle page.

For press feedback, [Forever’s script API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua#L347-L351) supports appending handlers. [Native tab clicks](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L1569-L1590) keep their own button semantics. [ElvUI chat](https://github.com/tukui-org/ElvUI/blob/main/ElvUI/Game/Shared/Modules/Chat/Chat.lua#L1205-L1226) also guards repeated hooks. Test a reused button, both mouse buttons and a canceled hold. Keep native click, alert and drag behavior in place.

The local Forever source is 1.60.1.70959 at 3d8abb1. The current [community mirror](https://github.com/Gethe/wow-ui-source/blob/forever/version.txt) reports 1.60.1.71619. [Generated FontString API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua#L381-L393) reports UI units and potentially restricted width. [Blizzard docking](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L2090-L2106) distinguishes fixed secret names from ordinary tab sizing. [ElvUI chat](https://github.com/tukui-org/ElvUI/blob/main/ElvUI/Game/Shared/Modules/Chat/Chat.lua#L951-L968) also separates native behavior from tab resizing. Preserve the native methods and Sunder's existing fallbacks. These comparisons inform behavior only. No external code or artwork is imported. Simulator text, timing and input are approximations. Verify pointer hit testing, protected values and fonts in Forever.
