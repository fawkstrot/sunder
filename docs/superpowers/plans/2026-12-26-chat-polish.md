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
- [x] Exercise regular Trade, Services and slot reuse in the receiver and room fixtures. Connect the existing input selection, board layout and channel owners. Verify the real native field without delivering a message.
- [x] Compare matched normal and compact simulator views, a dimmed header waking, and private inline versus external nearby previews. Record findings and next priorities.
- [x] Run the focused and standard suites, named simulator checks, log validation and independent reviews before accepting the combined work. Follow [local delivery](../../DEVELOPMENT.md#local-addon-delivery) from the verified commit. Keep the machine receipt separate. Leave actual game input to the player.

## Source checks

The local [Forever mirror](https://github.com/Gethe/wow-ui-source/tree/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns) is 1.60.1.70959. Check its assumptions against the community `forever` branch at 1.60.1.71619. Neither is a running client.

[SimpleAnimGroup](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleAnimGroupAPIDocumentation.lua#L260-L269) takes a reverse flag and offset. [PowerDependencyLine](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_FrameXMLBase/PowerDependencyLine.lua#L171-L173) multiplies progress by duration to get elapsed seconds. [ElvUI Chat](https://github.com/tukui-org/ElvUI/blob/main/ElvUI/Game/Shared/Modules/Chat/Chat.lua#L2438-L2466) consults the native overflow animation during hover. Preserve active groups and join only on start. The simulator's `animations/play.rs` reads only reverse, so compare staggered arguments directly.

[Forever chat input](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua) updates the header from a current local channel index. Details 20261210, `frames/window_report.lua`, reads joined channels as triples and retains names alongside displayed numbers. Recheck the intended audience when the list changes. Keep native filters and explicit commands under their current owners.

[Forever’s native editor](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua#L295-L325) parses an explicit command, notifies addons, then reads the text and current numeric destination. Check the channel again at that notification, including its regional instance. Abort stale input by emptying the editor before the native read. [Native activation](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua#L531-L570) changes the active and previous editors. Use one lazily created native field inside the board. Save unsent text before IM deactivation, out of saved data.

### Replan after three rejected drafts

The local number alone cannot identify an audience. A group command can name another session, and one regional channel name may contain a shard that the other two omit. Use [Forever’s channel record](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatConstantsDocumentation.lua#L197-L208) alongside the joined list and the native header. Capture scalar fields at selection and compare them again before allowing submission. Exercise each regional name independently, a change in regional status and a reused manual number. Retain the matching group tests.

## Review findings and next priorities

The synthetic before and after views show which room receives Enter. The mounted board used to disappear in favor of General. At 655 units it keeps all seven sample offers over the addressed field. At 466 with large messages it keeps two complete offers. Start live validation with the visible recipient and with a second unread tab joining the first mid-cycle.

1. Disambiguate matching prefixes before a Whisper click. Two people both read “Tala Whiteri…” at standard width. Preserve exact identities and fit a distinguishing suffix.
2. Reserve neighboring headers when paging long alerts. The preview intersects Party and General’s controls. Compare an arrival edge with the repeating frame and use one persistent count.
3. Give clipped offers one extra line when there is room. A narrow flask search leaves empty space below both results yet hides 32g and 30g. Keep the original wording and reading position.
4. Keep a message readable above a draft. Compact Party repeats the group size and leaves room for one wrapped message. Clarify which counters refer to messages and which refer to hidden tabs.
5. Keep the 240 ms surface wake distinct from the selection underline. Compare shorter travel, a stationary tint and fade alone. For nearby player speech, inline labels preserve order while a temporary strip keeps dates and offers visible. Require free space and exclude Whispers from either design. These are proposals only.
