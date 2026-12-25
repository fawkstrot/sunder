# Interface review for Forever

Players should know what is clickable before committing a click. They should recognize which room, person or result is selected while other rows are unread. Leaving a control, scrolling under the pointer or replacing a result must never activate an unexpected record or close someone else's tooltip. Keep changes in the existing windows. No new settings sections, extra toolbars or changes to signed-in characters' stored positions.

## What the images and code show

Standalone and Ellesmere images at the Alpha 8 baseline show the selected and unread conversations using nearly the same wash. The first heading on a Guild member card outweighs the name. Several Trade actions look the same after a reflow even when hovered. A compact Stun Meters title clips, and the shine runs across the target label. The auction view spends most of its height on one item's explanation. The third result is clipped. In the compact capture the default lure panel overlaps the chat header. A simulated logout with defaults removed also reached Fishing's settings after cleanup.

The interaction review found that the Previous groups list can select a replacement record on release. Several tooltips can outlive their row or hide a new one. Trade arrivals with motion disabled run a per-frame handler while the edge is steady. Settings shortcuts, text links and filters use independent feedback rules.

## Contract

Use Sunder's existing fonts, body inset, theme and selection conventions. A pointer should change color or fill locally, never text metrics or hit area. Selected and disabled states survive hover and row reuse. Reserve gold pulse for unread tabs and time-limited arrival cues. Color alone must not carry selection, loss, or destructive intent. All counts, drafts, native links, popup handling and user settings survive. No new gameplay automation. Keep the launcher and single settings window.

Review the entire UI, including unchanged pages, transitions and the five separately chosen chat features, with synthetic data. Compare actual captures in both hosts and exercise compact or large type, rebind, focus, hover and motion controls. Report the installed build independently of repository tests. Simulator observations do not establish protected input or live server behavior.

## Sources and decisions

The local [Forever UI mirror](https://github.com/Gethe/wow-ui-source/tree/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns) identifies build 1.60.1.70959. The [later Forever revision](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/version.txt) identifies 1.60.1.71619. These are community snapshots. Use the actual client to verify capability checks, pointer timing and combat behavior. External addons below are comparisons only.

| Surface | Pattern consulted | Decision and check |
| --- | --- | --- |
| Buttons, hints and settings | Forever `SimpleButtonAPIDocumentation.lua`, `Blizzard_AutoComplete/AutoComplete.lua` and `Blizzard_BuffFrame/BuffFrame.lua`. Bundled AceGUI button v24, tabs v38 and its hide-before-release sequence. [BigWigs v431.2 options](https://github.com/BigWigsMods/BigWigs/blob/v431.2/Options/Options.lua#L1960-L1986). | Reuse the shared dialog. Keep press identity separate from hover and retire only owned hints. Recycle the button before mouse-up and check suggestions without confirming a name. |
| Links | Forever `FrameScriptDocumentation.lua`, `Blizzard_ChatFrameBase/Shared/ChatFrame.lua`, `Blizzard_StaticPopup_Game/Mainline/GameDialogDefs.lua` and `Blizzard_FrameXML/BattlePetTooltip.lua`. AceGUI tabs check the actual tooltip owner. | Check readable text, matching font string and region-relative bounds before marking. Try another frame, wrapped links, disabled tooltips, label reuse and missing geometry. |
| Combat Log | [Forever quick filters](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_CombatLog/Mainline/Blizzard_CombatLog.lua) and its XML. AceGUI tabs retain selection separately from hover. | Follow native highlight lock. Native layout can overwrite widths during selection and parent show. Test both, measuring the selected control before and after. Use the full native caption for hints and a measured label when the available width is smaller. |
| Trade | Forever `UITimerDocumentation.lua`, GudaBags 3.0.5 `Data/BagScanner.lua` and its deferred save. | A steady cue needs one cancelable deadline. Recycle before expiry and change motion mid-slide. |
| Auction results | Forever `Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseItemList.lua`, Auctionator 360 `ShoppingResultsRow.lua` and bundled AceGUI interactive label v21 and scroll frame v26. | Ace can emit a click at press. Verify the same item at release and restore its position by identity after order changes. |
| Display controls | Forever `SimpleStatusBarAPIDocumentation.lua`, `Blizzard_UIWidgetTemplateStatusBar.lua`, `CVarDocumentation.lua` and `Blizzard_Settings.lua`. DFFriendlyNameplates v2.10 `core.lua` and `extended.lua`. | Change only Sunder's presentation. Preserve default and external ownership. Exercise minimum bar width, text size 20 and mixed status. |
| Fishing | Forever `SystemDocumentation.lua` and `Blizzard_UIParentUtil/UIParentUtil.lua`. Bundled AceDB minor 40 drops defaults at shutdown. [BigWigs teardown](https://github.com/BigWigsMods/BigWigs/blob/master/Core/BossPrototype.lua#L640-L690) releases timers and events. | Cancel the lure timer without reading missing defaults. Verify shutdown with and without an active lure, and compare default placement on a short display. |
