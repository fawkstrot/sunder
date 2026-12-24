# Make hidden chat tabs visible and selectable

> **For agentic workers** Use Sunder hillclimb and Superpowers subagent-driven development. Keep integration, scoring, approval and verified commits with the coordinator.

**Goal** A stable single row of complete tabs and a **More (3)** action listing the hidden three in order. Keep the selected tab in view. Reserve the gold bubbles count for hidden unread messages.

**Design** Preserve the dock's saved native order, selection and button handling. RoomAccess owns eligible room identities, measurements, activation and unread state. The dock owns the viewport, More and the shared list. Budget the measured label before final placement. Use visible elements and active state only. Preserve the width-only optimization.

**Stack** Forever Lua 5.1, existing native chat templates, the Sunder CLI and wow-ui-sim.

## Reproduce and define

- [x] Start from `4125e08` in the isolated room worktree. Inspect current and previous room selection, native overflow hooks, clipping and gesture owners. Compare the Forever dock and AceGUI measurement.
- [x] Establish focused and full baseline checks. In `room_access_cases.py` vary width across a long name and shorter neighbor. In `test_global_appearance.py` include stored native order and combat-log visibility. Add a real More interaction in `12_room_access.lua`.
- [x] Capture a compact header before changes. Measure a quiet and unread case plus selection where native and room entries both overflow.

## Implement and review

- [x] Replace width-dependent skipping and unread promotion with the measured display order, respecting player reordering and disabled buttons. Retain a selected tab through scroll. Keep ordinary tabs whole, preserve drag, clear stale geometry on widening and keep badges independent.
- [x] Use one measured More control at the right. List only currently hidden eligible tabs, with their names and unread state. Protect native draft handling, group identity and combat behavior. Check open-list changes and select through the picker.
- [x] Re-run focused and complete checks, simulator tests and smoke comparisons. Review current images in standalone and Ellesmere for compact and normal widths, enlarged text, active room, picker, hover and return to the row. Ask an independent reviewer to inspect the screens and frozen patch.
- [x] Update player and development guides, Unreleased notes, dated context and the measured log. Keep verified changes on the local task branch. Distinguish packages, any authorized installation and live observations.

## Evidence

- [x] Match 95 widths in both directions for three selections and two styles. Record the results in [context](../../CONTEXT.md#main-chat-tab-overflow--2026-12-24) and retain the local synthetic evidence.
- [x] Verify the clean and manual upgrade ZIPs and check the Forever dry run. Live input and protected behavior remain unverified.
