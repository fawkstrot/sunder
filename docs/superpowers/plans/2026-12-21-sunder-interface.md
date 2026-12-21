# Sunder interface implementation plan

> Use Superpowers executing-plans for the integrated steps and subagent-driven development for disjoint components. Follow the [run log](../../../HILLCLIMB_LOG.md) and [design](../specs/2026-12-21-sunder-interface-design.md). Only the coordinator keeps a verified increment.

Each numbered case earns one point only when the whole behavior passes. The 25-point target and baseline are fixed. Work through the stages in order. Start each behavior with a failing fixture or baseline simulator capture, implement in the shared owner, exercise all adapters and review the result. For every increment run the focused checks, then `tools/sunder.py test` through the project virtual environment, check the run log, inspect the complete diff and request independent review. Keep source frozen for checks and review. Update affected guides, commands, Unreleased and dated context alongside the behavior.

On December 21 the player chose one Sunder settings window with an Ellesmere shortcut. Keep every acceptance case. Test the same window with and without Ellesmere, including optional styling, Edit UI links and the unskinned fallback. Review one area with the player before starting the next.

## 1. Geometry, matching and the Windows inspector

1. General uses live expanded bounds, retains normal size through collapse, animation, hide and maximize, and samples again on command invocation before any combat delay.
2. Room and detached adapters expose comparable normal outer dimensions, respecting the title allowance, locks, local limits, restore anchors and persistence.
3. Direct resizing refreshes displayed dimensions with and without Ellesmere. Lock and per-axis ownership cover ordinary grips, form fields and Edit UI with a usable free axis.
4. Any eligible destination can copy both dimensions or just one from another window with per-target clamping and no incidental changes to source, positioning or visibility.
5. Keeping an axis matched follows later edits, supports independent sources, pauses on lock, catches up on unlock and keeps the latest size when unlinked.
6. Cycles, external owners, stale identities, previews, docked and unused windows cannot silently corrupt a relationship or a queued change.
7. Sunder presents one targeted Windows inspector with paired numeric inputs, live summary, clear ownership, edit layout, lock and position recovery.
8. Window commands open the right target in two clicks. Match size offers source, axis and copy or keep, a result preview and independent unlinking. A secondary action copies to selected windows.

## 2. Window chrome

9. Original shared glyphs have coherent optical size and contrast, with no individual resting boxes. Hover, press, selected, disabled and unread states remain distinct.
10. General, rooms and detached windows use restrained, capability-specific primary actions and a single directional collapse where applicable. Locked state is visible. Overflow preserves prior operations.
11. Action targets, titles, counts and dragging work together at narrow widths and large fonts. Preserve filters, collapse, restore, double click, keyboard and native tab behavior.

## 3. Chat settings

12. Both entry points expose the same seven Chat destinations with Windows first. Former links and shortcuts resolve to the relevant replacement.
13. Reduce fresh-profile visible Chat controls by at least 40 percent by counting reachable non-heading, non-description leaves before disclosures in the shared tree. Use the same conditions to measure the original and current registry.
14. Appearance groups typography and the shared surface with a meaningful preview, readable defaults and advanced overrides. Preserve saved exceptions.
15. Messages and Visibility own timestamps, message filters, motion, fade and idle policies with conditional details. Practice stays separate from normal controls.
16. Whispers, Guild and Party & Raid present routing, lists, history and room choices in player language. Permissions and active behavior agree with displayed values.

## 4. Other settings

17. Home provides direct tasks and useful status. Help & About groups tasks and diagnostics. Profiles separates current selection, transfer and destructive operations.
18. Item Protection explains protected copies with a single lock display choice. Whitelist puts the selected character and permissions first, with scoped revocation.
19. Fishing starts with mode and key state and reveals applicable lure, equipment and macro controls.
20. Auctions prioritizes results and watchlist, with secondary limits and unambiguous currency.
21. Nameplates prioritizes friendly readability and separates specialist overrides and world graphics.
22. Stun Meters starts with tracking and preview. Search and grouped disclosure make the long spell list manageable.

## 5. Localization, inspection and delivery gates

23. Updated controls, menus and states are translated in all nine shipped non-English locales. Exercise formatting and long strings.
24. Inspect every redesigned settings destination and secondary paths in the simulator in standalone and Ellesmere, including compact and large text cases. Correct actionable findings and retain a review record.
25. Visually inspect window types, menus, interaction states and busy backgrounds in both configurations. Verify integrated behavior, documentation, client-free checks, package contents and dry run, then obtain independent whole-change approval.

After the approved build is committed, deploy locally using the documented backed-up Forever workflow, verify the installation and retain the isolated branch. No client input, remote publication or merge. Record simulator, installed and in-game evidence separately.
