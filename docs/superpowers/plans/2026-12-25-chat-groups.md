# Chat groups implementation plan

**Goal** — Make chat tabs move and share windows predictably, correct the header actions and route official local Trade.

**Architecture** — Keep WindowManager responsible for shared header and tab presentation. RoomAccess and the native dock supply their actual content owners. Use ordered stable identities, never tab titles, to save floating arrangements. Preserve independent collapse and read state.

**Tech stack** — Lua 5.1, Ace3, WoW Forever frames, Python regression harness and wow-ui-sim.

**Spec** — [Chat tabs and shared windows](../specs/2026-12-25-chat-groups.md).

## Constraints

Use the combined branch at `b7faeee`. No game input or public delivery. Use only a verified official channel for local Trade. Never detach General or change native subscriptions to move a window. Keep the native Combat Log, public Guild history, personal information, contact routes and editor drafts with their owners. Release input on hide. Avoid ticking when idle.

### Task 1 · Header layout and routing

- [x] Reproduce the existing failures through `test_global_appearance.py`, the room/geometry fixtures, `test_glassy.py`, `test_trade_channel.py` and the named dock and Trade tests.
- [x] In `Components/WindowManager.lua`, show the up/down pair, preserve one reverse arrow and separate the room title rule from Trade's watch star. In `DetachedChatDock.lua` and `Modules/UIManager.lua`, host the detached collapse using the native content and clip.
- [x] In `Components/ChatTab.lua`, `ChatDockTabs.lua` and `RoomAccess.lua`, make the shortcut part of General’s measured slot. Suppress the singleton rule while retaining selection and unreads. Exercise width changes, overflow, hidden tabs, a native reorder and another active tab.
- [x] In `Modules/TradeChannel.lua`, resolve Trade (Local) without matching chat text. Check local aliases, related channels, malformed records and closed and minimized boards.

### Task 2 · Move and combine windows

- [x] Introduce a WindowManager group owner and ordered model, integrate through the manifest and regression harness. Test multiple groups, merge, insertion, reordering, removal, restoration and profile isolation before wiring the UI.
- [x] Reuse the real active shell, existing tab text and glyphs, input adapter and shared sizing. Exercise each destination with a room and a native member. Confirm the parked member keeps receiving without stealing input, reading messages or showing duplicate controls.
- [x] Extend the header drop driver to indicate a validated insertion before committing once on release. Test scale, lock, combat, disappearance, stale clicks, a blank-header move and dragging a tab out into its own window.
- [x] Wire group-wide minus to General and clear the relationship. Check Pop out, closed room shortcuts, profile switch, reload, late restoration and reused native or custom slots. Update the room, history, opacity, geometry and Ellesmere adapters where needed.

### Added during implementation · Unread alerts

- [x] Compare real-size samples. Use the selected glow behind unread digits in WindowManager, with no separator. In `WhisperFeedback.lua`, light the stack border and show the pending total above the frame. Keep the pager, conversation routing and dismissal behavior.
- [x] Exercise moving anchors, tab changes, reduced motion, reset on read and short windows through the feedback tests and simulator. Correct the Whispers prompt overlapping a filter divider and repeat the short and tall cases.

### Task 3 · Acceptance

- [x] Run affected roots, `tools/sunder.py test`, the named simulator suite and paired native and Ellesmere captures. Review normal, narrow, folded, reordered, grouped, selection, drag target and overflow states personally and independently. Correct and recapture defects.
- [x] Update the user guide, context, testing notes, invariants and changelog.

The [iteration log](../../../HILLCLIMB_LOG.md) records the combined review decision. Follow [local delivery](../../DEVELOPMENT.md#local-addon-delivery) after approval. The main checkout’s private `.local/forever-build.json` identifies the installed commit, archive checks and backup.

Review focus includes stranded groups, regressions in native gestures and links, click ownership, leaks across logins, measured text and accessible tab controls.
