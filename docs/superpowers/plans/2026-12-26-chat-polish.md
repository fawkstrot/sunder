# Chat polish implementation plan

Use Superpowers subagent-driven development with the [Sunder iteration rules](../../../.agents/skills/sunder-hillclimb/references/iteration.md). The coordinator alone owns decisions and commits.

**Goal**

Give unread tabs one calm rhythm and let players write to regular Trade without covering the board. Compare two approaches to nearby speech privately. Leave chat subscriptions and other effects unchanged.

**Architecture**

WindowManager starts native tracks at a shared phase. UIManager routes plain Enter after an explicit board choice. TradeChannel resolves a current outgoing audience separately from its broader receiver. Trade owns one native field, its temporary draft and the space below the list.

**Stack and scope**

Lua 5.1, native Forever chat controls, the regression harness and wow-ui-sim 0.1.41. Follow [room ownership](../../AGENT_INVARIANTS.md), [Trade](../../TRADE.md) and [window behavior](../../WINDOW_MANAGEMENT.md). The project decision is to keep offers visible and explain unavailability in place. Do not issue sends or channel joins, invent a slash number, change live key bindings or save message text as a new preference.

## Acceptance cases

Start at `4864664`. One point for each complete row. The two existing passes are constraints throughout. Duration and phase comparisons use 0.00001 second tolerance on the synthetic clock. Actual rendering stays on the live checklist.

| Case | Repeatable check | Base |
| --- | --- | --- |
| 1 | Keep digits solid, quiet modes steady and person arrivals finite. Stop a hidden or read title. | Pass |
| 2 | All repeating tab lights take 1.2 seconds up and 1.2 seconds down. | Missing |
| 3 | Stagger two tabs across a wrap, reflow to overflow and return. Join the current phase without restarting the first owner on refresh. | Missing |
| 4 | Automatic display and incoming offers leave input and focus alone. | Pass |
| 5 | Enter on a selected Trade room opens a native regular Trade field below visible offers, including mounted and floating rooms. | Missing |
| 6 | Resolve the actual current regular channel, including a custom channel at 2 and regular Trade elsewhere. Explain unavailability without falling back to Say. | Missing |
| 7 | Recheck the audience on channel changes and submission. Preserve unsent text if a slot is lost or reused. | Missing |
| 8 | Leave and return with the board draft intact across tab changes. Release its selection on parking. Preserve General text, search, seller replies and slash entry. | Missing |

## Review focus

Check late starts, repeated counts, reused labels, restricted channel data, an unrelated draft, a stale local slot, tiny viewports and switches between rooms. Compare actual images in both styles. Keep screenshot observations separate from clock arguments, simulator tests and native behavior.

## Work

- [x] Reproduce the fast independent starts in `test_party_chat.py`. Update `WindowManager.lua` once for docked tabs, floating names, the Whispers filter and overflow. Keep existing cancellation and avoid per-frame Lua.
- [ ] Exercise regular Trade, Services and slot reuse in the receiver and room fixtures. Connect the existing input selection, board layout and channel owners. Verify the real native field without delivering a message.
- [ ] Compare matched normal and compact simulator views, a dimmed header waking, and private inline versus external nearby previews. Record findings and next priorities.
- [ ] Run the focused and standard suites, named simulator checks, log validation and independent reviews. Verify the combined local commit, ZIPs, backup and installed files. Leave actual game input to the player.

## Source checks

The local [Forever mirror](https://github.com/Gethe/wow-ui-source/tree/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns) is 1.60.1.70959. Check its assumptions against the community `forever` branch at 1.60.1.71619. Neither is a running client.

[SimpleAnimGroup](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleAnimGroupAPIDocumentation.lua#L260-L269) takes a reverse flag and offset. [PowerDependencyLine](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_FrameXMLBase/PowerDependencyLine.lua#L171-L173) multiplies progress by duration to get elapsed seconds. [ElvUI Chat](https://github.com/tukui-org/ElvUI/blob/main/ElvUI/Game/Shared/Modules/Chat/Chat.lua#L2438-L2466) consults the native overflow animation during hover. Preserve active groups and join only on start. The simulator's `animations/play.rs` reads only reverse, so compare staggered arguments directly.

[Forever chat input](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua) updates the header from a current local channel index. Details 20261210, `frames/window_report.lua`, reads joined channels as triples and retains names alongside displayed numbers. Recheck the intended audience when the list changes. Keep native filters and explicit commands under their current owners.
