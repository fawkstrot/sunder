# Recover Sunder rooms on reload

> **For agentic workers** Use the Sunder hillclimb loop with Superpowers subagent-driven development. The coordinator owns integration, validation, the run table and local commits.

**Goal** Restore the actual Guild room and Pop out action on reload, with a stable Party icon even before the first click. Preserve the existing layout, chat history, room features and manual settings.

**Design** Stay within GuildChat and the shared native room, dock and title owners. Recover a verified native slot only. Keep delayed work bounded, cancelable and responsive to later user input. No extra window, settings, timer polling or change to the saved subscriptions of unrelated tabs.

**Stack** WoW Forever Lua 5.1, AceAddon, the Sunder CLI, existing UI fixtures and wow-ui-sim. Use the project virtual environment for Python.

## 1. Establish the failure

- [x] Compare the installed build with the package at 3d5c943. Inspect the supplied screenshot. Trace the native slot, dock selection, mounted room and action paths. Review the Forever frame implementation and a maintained addon's guild event handling.
- [x] Reproduce an existing selected and docked Guild-only slot with a saved closed flag. Vary title and subscription readiness, membership, stale slots and combat. Exercise real timer and event paths with synthetic characters. Capture the compact layout before changes.
- [x] Check the solo launcher without allocating a room. Establish a failing icon test in the Party fixture. Verify the existing managed pop-out path across rooms.

## 2. Reconcile native room state

- [x] In the Guild and shared room owners recover late eligible slots after native updates and recheck docking on an existing receiver. Preserve selection intent, cancel stale work and avoid taking unrelated, closed or ambiguous windows. Cover unexpected event order, combat, roster readiness, filters, unread, movement and draft safety.
- [x] In RoomAccess and WindowManager measure and paint a membership shortcut with its controller glyph, including the dim solo state. Recheck grouped and raid transitions, disabled icons and overflow.
- [x] Run focused tests through `tools/sunder.py test --focus guild_chat party_chat` and extend integration coverage to the compact selected body, switches, Pop out and return.

## 3. Verify and deliver

- [x] Inspect fresh private simulator captures of actual standalone and Ellesmere windows in compact and ordinary states. Compare Guild navigation, roster, castle, cold Party, active mark, actions and overflow against pre-fix views. Open the whole image first. Replay an Ellesmere position callback after returning a room to General. Check both rails, the filters and the next floating position. Require the same visual review independently.
- [ ] Update current user and developer guidance, changelog, test map and context. Run focused and full regression checks, named simulator tests, smoke comparisons with a no-addon control and frozen whole-change review. Do not assume simulator results prove real client timing.
- [ ] Keep only reviewed gains. Verify both local packages, inspect the dry run and back up and install the matching build on Forever. Confirm source, backup and installed hashes. No gameplay input, remote publication or branch merge.
