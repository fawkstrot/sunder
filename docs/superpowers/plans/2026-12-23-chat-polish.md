# Chat polish implementation plan

Use the project’s subagent-driven workflow and coordinator-owned hillclimb log.

**Goal** — Deliver the [agreed ten outcomes](../specs/2026-12-23-chat-polish.md) on Forever locally.

**Architecture** — Keep presentation in shared room, action and renderer owners. Separate live changes from geometry and use verified message identities for reading and searching. Local transient views may read data but never take ownership of native histories or item locks.

**Stack** — Lua 5.1, Ace3, Python regression harness, generated TGA masks and wow-ui-sim.

## Global constraints

Preserve native input, event subscriptions, conversation and profile data, locks, active-room access, saved geometry and theme overrides. Work only in the isolated checkout. The coordinator runs the standard suite on frozen inputs and commits reviewed gains locally.

## Review focus

Test recycled names and native slots, an unread increment during a width change, two identical messages beside a history boundary, copied URLs next to WoW markup and saved items with identical names. Check compact and normal layouts under both styles.

## Tasks

For every task, run the named regression with `tools/sunder.py test --focus` in the repository virtual environment. Reproduce the missing behavior first, implement the smallest change in the named owners, then rerun for a pass. Paths below are relative to the production Lua directory unless indicated.

- [x] **Icons and controls.** In the repository’s `tools/build_action_states.py`, `Media/Icons`, WindowManager, ChatTab, RoomAccess, WhisperHub, WhisperUnified, RosterRoom and Features, share one room icon choice. Test symbol and click ownership, state, compact overflow and conversion in global_appearance, party_chat and entry_points.
- [x] **Hover.** In WhisperHub and WhisperPreview reuse the shared leave behavior. Check 100 hovers, a real toggle and a second unread conversation under favorites095. Improve roster and Whispers tooltip details through the shared person formatter and test recycled rows in guild_chat and party_chat.
- [x] **Reading.** In SlidingMessageFrame and NewMessageAlertFrame use one first-arrival reference per renderer. Test real row placement, eviction, duplicates, stale clicks and Jump to latest under chat_spacing097.
- [x] **Rooms.** In RoomAccess and ChatDockTabs present the four labels. Limit data reuse to known width changes and re-fit visibility every time. Test repeated widths, arrivals, reads, replacement and overflow under party_chat.
- [x] **Search.** In MessageSearch and MessageSearchView add Show context and Back to results. Test bounded read-only neighbors, repeated text, separate sources and expired results under message_search.
- [x] **Items.** Filter savedState in ItemProtection by individual copy, including missing items. Test the positive count, zero, two identical names, read-only interaction and unchanged locks under item_clicks093.
- [x] **Web addresses.** Use TextProcessing for display and Hyperlinks for user activation. Exercise punctuation, invitations, multiple URLs, inaccessible text, native links, drafts and exact selected text under chat_input or a linked regression.
- [x] **Delivery.** Update guides and tests. Compare baseline and candidate, run check and the complete suite, package, run the simulator and inspect both styles. Record independent review and keep verified changes. Run deploy --dry-run, deploy and compare installed files, backups and both ZIP inventories. Record client-only checks separately.
