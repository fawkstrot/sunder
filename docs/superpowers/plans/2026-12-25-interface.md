# Sunder interface implementation plan

> **For agentic workers** use superpowers:subagent-driven-development with the Sunder hillclimb guide. The coordinator alone records and commits independently verified gains.

**Goal** Make interactive content clear, preserve place and intent through updates, and remove visual and lifecycle faults across Sunder.

**Architecture** WindowManager owns feedback and shared rows. Existing modules bind current records and keep control of side effects. AceGUI owners handle pooled widget reset. The five feature choices have a separate design and verification step.

**Tech stack** Forever, Lua 5.1, Ace3, Python regression harness, wow-ui-sim 0.1.41.

**Spec** [Interface review](../specs/2026-12-25-interface.md)

## Global constraints

Use only the task's assigned files. Source paths are relative to `addon/Sunder/Sunder/` and tests to `tests/regression/work/`. Inspect root AGENTS.md and docs/AGENT_INVARIANTS.md first. Read actual consumers, relevant generated API and UI in the Forever mirror under the main checkout and a maintained addon pattern. Record version, paths, decision and checks in the private report. No vendored edits, new dependency, replacement of global functions, user-data reads, change of text size on hover or game input. Never change content, registered permissions, lock behavior, stored layout, recipients or selected channel. Preserve optional integration, Reduced and Off, custom accent, main and detached parity. Reuse shared primitives, keep idle work at zero, avoid speculative frameworks.

Run commands from this worktree using `../../../.venv/Scripts/python.exe -B tools/sunder.py test --focus` followed by each listed root. First write a failing assertion against actual behavior, record why it fails, then implement and rerun. Do not change existing expectations to force a pass. The coordinator freezes and reruns the full suite, packages, reviews before and after images in both hosts with an independent reviewer, updates guides and commits the gain. All UI work needs actual images. Report precise scenarios for recapture. Never stage, commit, deploy or edit the shared log as a worker.

## Review focus

- Press and scroll before release. A recycled result must not run a new action.
- Another frame now owns the tooltip. Late leave and hide must not affect it.
- Hover persists across reflow. The same selection, dimensions and font remain.
- Motion changes during a burst. Finish at the original position without stale callbacks.
- Default values disappear on logout. Cleanup must not depend on live profile data.

### Task 1: Shared feedback and person rows

- [x] In `test_chat_spacing097.py` or `motion_cases.py`, reproduce a hovered text action with no held feedback and compare selected vs unread people. Assert stable text and geometry, reset on exit, disable and hide, and preservation of click and existing press guards. Run `chat_spacing097`.
- [x] In `Components/WindowManager.lua`, extend `BindTextFeedback(button,label,show)` to preserve current enable, press, hover and tooltip behavior while adding a subtle held state and cleaning up. Keep all handlers that own actions intact. Improve the shared person selection cue with a slim accent distinct from the unread tint if it is owned here. If the consumer owns the tint, report the call site instead. Preserve title pulse, roster hierarchy and filter line. Keep hover color refresh callable after relayout.
- [x] Run `chat_spacing097 guild_overview guild_activity party_chat trade_view`. Inspect feedback on one selected and one unread person and an action at rest, hover and press.

### Task 2: Previous groups and message search

- [x] Reproduce press then recycle on a previous group, and stale tooltip on a replaced search result in `test_party_chat.py` and `test_archive.py`. Run `party_chat message_search archive`. Include another tooltip owner, empty and refilled rows, and copied result vs context.
- [x] In `Modules/PartyHistory.lua` and `Modules/MessageSearchView.lua`, guard click identity through rebind and hide, retire or update only owned hovers and hints, reuse WindowManager feedback and filter state for scopes and actions. Keep progress, click-to-copy, scrolling, result context, filter selection and keyboard interaction intact.
- [x] Rerun all three roots. Compare hover, selection, back, empty and long results at normal and large type.

### Task 3: Actual links and tooltip ownership

- [x] Use `test_chat_input.py` and where needed a case imported by that root to show a stale hyperlink leave hiding a new tooltip. Include row reuse, hide, access restrictions, normal and modified clicks and the hover preference. Run `chat_input`.
- [x] In `Components/MessageLine.lua` and `Modules/Hyperlinks.lua`, associate link enter and exit with the source row and current link. Retire only the corresponding tooltip when clearing or reusing text. Keep native item, pet, enchant and player link handlers and selected web address behavior. Reject restricted text before parsing. Provide a narrow owned hint helper for safe external addresses when useful. Do not hook global input.
- [x] Run `chat_input chat_spacing097 message_search`. Record the call signature for Trade and Guild adapters. Inspect an active link and the same spot after reuse.

### Task 4: Trade links and arrival effects

- [x] In `test_trade_view.py` and `test_trade_arrival.py` cover Compare after relayout, item and web details with tooltips off, recycled seller, and steady arrival without per-frame work. Run `trade_view trade_arrival`.
- [x] Modify `Modules/TradeView.lua` and `Modules/TradeArrival.lua`. Use WindowManager text feedback for Compare, time, clear and return. Preserve label colors under reflow and the distinction between a preview that opens a seller and active detail links. Give the latter real hover feedback. Keep normal three-second cue and its ease. With motion disabled use a cancelable expiry for the remaining time, stop on hide, rebind and motion change. No new per-frame loop.
- [x] Rerun both roots plus `trade_actions trade_tools trade_guild`. Inspect full list, detail, watched items, empty and burst states.

### Task 5: Settings and input feedback

- [x] In `option_action_cases.py` and appropriate existing cases imported from `test_settings094.py` cover pooled Home shortcut role change, accent, disclosure and name suggestion selection with enter, press, disable and hide. Run `settings094 entry_points`.
- [x] In `Components/OptionAction.lua`, `Components/OptionDisclosure.lua` and `CharacterInput.lua` unify feedback using existing theme tokens and small shared helpers in the existing owner. Keep destructive and secondary roles distinct, respect disabled states, maintain left alignment and the unboxed shortcut grid. Preserve accessibility, width, input and suggestion semantics.
- [x] Run `settings094 entry_points global_appearance`. Compare Home, a disclosure, a disabled action and suggestions across both hosts.
- [x] Repeat the expanded Text options hover from the first review in `05_home_navigation.lua`. Confirm the shared feedback handler removes a redundant title on plain actions and disclosures and retains help, item links and clipped labels. Check both states, including the Member size dropdown and the second of two suggested characters.

### Task 6: Compact Stun Meters

- [x] Reproduce narrow preview title clipping and spark crossing a label in `test_stun_meters_view.py`. Test width 160, height 18, font 20 and standard width with target and focus. Run `stun_meters_view`.
- [x] In `Modules/StunMetersView.lua` keep the preview name readable with a short title when necessary, leave the close target intact, keep time and identity clear and draw the spark below readable text or limit its painted area. Avoid arithmetic on restricted display values. Keep real and preview paths consistent without changing saved sizes.
- [x] Run `stun_meters_view stun_meters stun_meters_nameplates`. Inspect compact and normal, expired and target plus focus.

### Task 7: Fishing shutdown and compact HUD

- [x] In `test_fishing.py` simulate the default profile losing its Fishing subtable before logout, with and without a running lure. Verify shutdown cancels pending work and hides the display without recreating settings or touching protected bindings in combat. Run `fishing`.
- [x] In `Modules/Fishing.lua` and `Modules/FishingLures.lua` give shutdown a safe cleanup path. Inspect default center placement at 1152 × 768. Ensure the lure label uses an unobtrusive proportional default vertical inset on short screens so it clears the default General header. Leave equipment, binds and explicit layout choices alone.
- [x] Rerun `fishing`. Compare normal warning, compact time remaining and hidden state.

### Task 8: Auction results and return

- [x] In `test_auctions.py` cover choosing a lower row and returning to its scroll position, selection through a re-sort, and press across a rebind. Run `auctions`.
- [x] In `Modules/AuctionView.lua` separate detailed explanation from scanning the list using compact disclosure or return navigation within the existing view. Keep a clear visual action for each result, preserve all safety and pricing copy, full details, disabled reasons, history and manual entry. Recover the same item and offset when possible. Reuse AceGUI and shared feedback, prevent stale activation. Preserve default behavior where tests depend on it.
- [x] Rerun `auctions auction_trades auction_refresh`. Inspect first scan, watchlist below fold, detail, back and Trade log.

### Task 9: Integration and full audit

- [x] Review captures of all routes, options, actual rooms, browser, secondary modules and transitions. Add regression assertions for any additional confirmed failures under the real owner. Compare Whispers selected and unread rows and Guild member identity with the corresponding detail heading.
- [x] Integrate the shared feedback, repair remaining confirmed contrast, focus, click and layout issues at their owners, and keep public notes, role and class styling readable. Check that reserved content bounds, drafts and stored room state survive reflow and host changes.
- [x] In `Modules/Fishing.lua` and `Modules/ItemProtection.lua`, put missing requirements before the affected controls. In `Modules/Nameplates.lua` and `Modules/StunMetersOptions.lua` separate paired scales and label default values without obscuring exceptions. Exercise `fishing item_clicks093 nameplates stun_meters`.
- [x] In `Features.lua`, `Modules/Config.lua`, `Modules/Minimap.lua` and `Whitelist.lua`, check real shortcut eligibility, hint ownership and confirmation through `entry_points sunder_platform settings094 group_access`. Inspect compact Home, navigation, menus and Whitelist.
- [x] Check `Modules/GuildInfo.lua`, `GuildCaption.lua` and `GuildDashboard.lua` against member font settings, disabled actions, untouched press guards, visible links and selected rows. Use `guild_overview guild_chat guild_activity`. Bring link cues under the same owner for chat lines, Guild and Trade with native bounds and ownership checks.
- [x] Exercise `Modules/Fonts.lua` and `Components/CombatLogBar.lua` with `fonts chat_input` and the native dock simulator. Compare 12 and 18, selection, parent show, narrow hover and the native menu selector. Since Blizzard's local updater bypasses the button script on menu clicks, use a secure post-hook on the native selector alongside the existing updater. Keep Blizzard’s handlers and selection intact. When the selection moves to Additional Filters, show its caption and rule on that menu. Share the three-dot artwork with `Components/ChatDockTabs.lua`.
- [x] Run focused tests, the stable full suite and simulator regressions with a no-addon baseline. Repeat the image comparisons with an independent reviewer. Record evidence and remaining live checks in `docs/INTERFACE_REVIEW.md`, `docs/TESTING.md`, `docs/CONTEXT.md` and relevant guides. Update Unreleased notes. Check both ZIP contents and the Forever deployment dry run.

The coordinator records independent code and visual approval of the frozen candidate in the [run log](../../../HILLCLIMB_LOG.md). Inspect the staged diff, including this plan, before the local commit.
