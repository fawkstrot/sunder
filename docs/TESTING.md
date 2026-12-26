# Testing Sunder

## Unread timing

Run `test --focus party_chat guild_chat favorites095 chat_spacing097 global_appearance chat_window_opacity trade_view`. In `test_party_chat.py` start Guild at 11.8 seconds and Party at 12.35. Compare elapsed phase across the wrap, a long advance, the overflow badge and the return to both titles. A refresh must not restart an existing owner. Test both halves of each native light, stable digits, the two finite person swells and steady Reduced and Off modes.

In Forever, leave two tabs unread a second apart. Watch the next three peaks, then resize to overflow and back. Compare the floating room and the Whispers Unread filter as well. Check an isolated dim-to-active line against an already bright arrival. A still frame cannot establish synchronization.

## Trade entry and audience

Run `test --focus trade_channel trade_room trade_view trade_entry trade_actions chat_input` and [the native editor scenario](SIMULATOR.md#trade-editor). Exercise unrelated local channel 2, regular Trade at 7 and 4, a disabled or missing target, Services, Local, unavailable regional service, different instances of the same name and inaccessible metadata. Change each regional name independently in the list, record and native header. Both regular Trade and an explicit numeric channel must notice the change. Test a manual group command twice in the same session and once in a new one. Repeat with the same guild command and a different guild identity. Do not transfer any text on the last selection. Also start with an unresolved group, load a new group and check the pre-send block and notice. An incoming offer cannot claim input. Protect focused search and existing General text on explicit selection. Check the mounted and floating board, large type, maximum padding, minimum size, top editor preference, returning from another room and an unavailable notice.

In Forever, select Trade outside combat and press Enter. Check the displayed name and local number against Channels. Type a disposable draft without sending it. Switch tabs and return, then cancel with Escape. Check search, slash entry and an offer's private reply independently. If Trade becomes unavailable, expect an explanation in place of the field. Check the native chat styles and any alternate channel commands with test text only. The simulator does not certify protected input or delivery.

## Tab spacing and overflow

Room visibility cases in `11_chat_feedback.lua`, `12_room_access.lua` and `18_window_groups.lua` show the parent dock before interaction. The initial hold may expire during earlier tests. Preserve visibility assertions through the interaction and keep the normal idle behavior in the opacity tests.

Use `global_appearance` with the shipped constants, then run the named tests in `12_room_access.lua`. Measure from the end of the title or count to the start of the next mark. At default settings a full row leaves 8 units per internal edge and 1 between tabs. Compact each edge down to 4 before omitting a tab. In a reordered row keep enough room for the 24-unit General picker. Test both sides of the one-unit overflow boundary, mixed saved order, a one-letter title, a held tab, hidden Combat Log and a return to full width. Do not substitute test-only padding.

The detached test in `18_window_groups.lua` checks the handoff inset and measures both the tab and its printed title across two shrink and expand cycles. The original text must survive. In `global_appearance`, check a managed temporary tab with unread messages through shortening, widening, hiding, reading and changing motion. Only the visible label and lights may animate. Returning to a previous width must reuse the existing tracks. Check an unavailable saved first member in `main_tab_order_cases.py`.

## Previous groups

Run `test --focus party_chat chat_spacing097`. Exercise 225 entries across three pages with messages 26 through 125 on the middle page. Resize without resetting the page. At 280 × 170 with supporting text and messages both at 18, verify a pair of 24-unit paging targets with the translated **Older** and **Newer** tooltips. Repeat with the Spanish return label and check the full text on hover and when widening. Confirm the button positions, a complete message line below the date divider, a single short conversation, an empty archive and its first saved group. Keep the live draft and unread count. Check the isolated Practice toolbar’s actual backing as well as the transcript fade.

## Trade guidance

Use `test --focus trade_view trade_room settings094`. With 32 padding, check unknown status at 280 × 160 and again with title 18, message 20 and member 32 at 344 × 172. Leave four units of clearance in the text box. At 288 × 160 check waiting, away, selling in five minutes and a search. On widening confirm General guidance, then type a query and clear it. Confirm the first matching offer and all posts remain reachable.

## Fishing and health bars

Run `test --focus fishing nameplates stun_meters stun_meters_view stun_meters_nameplates`. Confirm the lure panel’s lower edge is at least six units above the shipping default General height at 530, 640, 720 and 768. Preserve the 1080 offset. Verify canceled clocks stay stopped. Check friendly bar recycling, low health and group eligibility. On enemy plates, step from width 100 to 160 at every height from 16 through 26 in both styles. The space for the spell must never decrease when widened. Verify native binding identity and a return to standard size.

## Interrupted motion

Run `test --focus guild_chat favorites095 chat_spacing097 global_appearance party_chat chat_input trade_view chat_window_opacity editors_bounds`. `test_glassy.py` checks a switch to the opposite edge halfway through restoring Combat Log, then another reversal before docking. `test_082.py` checks both ends of a clipped filter strip, constant button sizes, rail height and zero unread recounts during a height tick. `motion_cases.py` and `test_guild_chat.py` cover repeated reversals on both arrows, same-frame clicks, instant restore and hiding. `test_feedback061.py` exercises a taller incoming message, a shrinking page and a held click during a burst. A settled page must have no layout driver even while its light pulses. The renderer fixture counts reveals, steps the actual easing driver and checks pin and footer state after hiding. The grouped-window simulator case verifies the original rectangle, draft and next tab after three reversals. Confirm pointer behavior and real text clipping in Forever.

## People panes and Practice

Run `test --focus guild_chat party_chat favorites095 editors_bounds`. The row fixture checks a 110-unit roster, counts of 0, 1 and 104, rows with and without details, smaller type and full-width click targets on wider panes. Check both divider endpoints while the room moves. Practice reorders an unread sample, dismisses the correct badge and exercises manual sizing and placement. The native group case restores each collapsed edge instantly and then expands by click. Include `global_appearance chat_spacing097` to test tooltip ownership and scale, the 47/48 and 95/96 placement boundaries, inaccessible measurements and the 315-wide filter as the count changes.

## Reply address and conversation picker

Run `test --focus chat_spacing097 favorites095 chat_input`. The composer fixture uses the real label fitter with equal and unequal prefixes, fully distinguishable names, visible saved contacts, restricted text, a scrolled peer and horizontal tabs. It checks insets, target, suffix and an accented name. The picker checks horizontal alignment, changing font size, scrolling, badge clearance and opaque backing. The interactive preview exercises detaching, hiding and a held transfer while a real draft is present.

## Small icons and dock arrow

Run `test --focus sunder_platform global_appearance settings094`. The platform fixture compares generated masks with the packaged artwork in the source tree and checks the 10, 12, 15 and 16-unit small icon set. At 12 units verify the hollow foreground pane, separate Read strokes, bracket clearance and both arrow shoulders. Also compare the other 35 masks against the previous commit and confirm all 36 generated files reproduce.

## Auction results and manual entry

Run `test --focus auctions auction_model auction_reader auction_refresh auction_trades auction_ledger auction_receipts`. Exercise a 15-unit label and a wrapped 45-unit quote in the same row. Check the pressed identity, release outside, rank changes and return position with ordinary and unavailable bounds. Reject a purchase and a listing after scrolling. The error, item, duration and exact draft must survive without rebuilding the form. A new passive notice clears the warning tint and leaves the current edit in place.

## Navigation and previews

In `settings094`, check pooled tabs, normal and disabled labels, the 24-unit sample with 32 units of padding, live resize and long choices on scaled menus. In the named Home suite also inspect the actual Ace tabs, release and ownership of both menu tooltips. In `global_appearance` resize until the lost margins equal a second digit, then add an unread message and require a one-unit gap. Hold Search while switching native tabs, mounted rooms and a reused whisper receiver. A new click should reach the current chat.

## Compact rooms and the resize handle

Keep General linked to Party at 26-unit member type and zero padding. Converting to Raid must preserve the matched height without a follow-up resize. Check the floating limits again while the room occupies a tab in General. Show and hide the list with and without a linked width. Repeat in a floating group where the incoming tab needs more width than the previous member.

Use `guild_chat party_chat guild_overview guild_activity guild_return favorites095 global_appearance chat_spacing097 chat_input editors_bounds sunder_platform settings094`. Check the dedicated size update events and a linked follower, both attachment directions, offsets of ±9999, 100-unit draft type with maximum padding, constrained screens and unchanged player settings. Exercise a closed descriptor, the actual floating room with a two-line announcement and editor, a mounted room, session-only samples, a compact translated title and a switch from Party to Raid. Measure the member card and Overview against the rail hit area. The contract includes unmeasurable text and geometry, unequal frame scales, a mounted grip, focus, suffixes, explicit roster restoration and preserved sidebar preferences.

Capture both frame styles at 900 × 530. Set the shared lower limits to 280 × 160, text to 18, padding to 8 and show the roster. Check that the sender, short message, More and a one-line draft fit simultaneously. Repeat at zero padding and at 24 with 32 padding. Check the 348 × 253 archive with the live roster hidden. Check the isolated Practice roster as well.

Join a narrow tab to a wider one in both directions. Tear off the active one. Check both edges of a folded group following a new height. With whisper management disabled hold Search through a native slot reuse. Check the release and a new click. Compare similar local names with matching endings and full foreign realms. Try Practice beside Whispers at each edge from 1024 × 768 through 1600 × 900.

## Settings feedback and linked groups · 2026-12-26

Use `test --focus settings094 group_access chat_window_opacity party_chat`. Check pooled backing cleanup and color, a same-value notification arriving after a rejected submission, translated warning height, editing and Escape, profile fallback on resize, a reused field, all nine Whitelist catalogs and unchanged grants. For size links, group Guild following Whispers with Party followed by General. Check the same update, a 1.25 scale, locks, an external owner and cycle rejection.

In the named simulator suite the Guild information fixture wakes the dock before inspecting title visibility and returns it to its normal policy or previously hidden state afterward. A forced hidden parent reproduced the intermittent missing-tab symptom on the earlier build. That diagnostic does not establish the cause of the original intermittent failures. Keep the actual tab visibility assertions.

## General unread counts

Run `test --focus global_appearance party_chat`. The native tab test checks one digit, two digits, 99+ and a cleared count against the measured title, gap, right padding and separate bubbles hit area. Keep the icon-first layout on tabs without a room shortcut. Recheck the [simulator case](SIMULATOR.md#general-unread-counts) after changing tab admission or title fitting.

## Expanded Trade posts

Run the Trade search command below with `sunder_platform` added. In `trade_view`, check a 20-unit inset, its 12-unit compact alternative, right edges, a pooled resize, linked item controls, the next seller and the first line at 346 × 206. `15_trade_board.lua` exercises both widths with the real scroll child. Inspect [seller grouping](INTERFACE_REVIEW.md#expanded-trade-posts) in both themes.

## Trade search field

```text
python tools/sunder.py test --focus chat_input editors_bounds favorites095 archive chat_spacing097 global_appearance fonts guild_chat party_chat trade_actions trade_view trade_room chat_window_opacity trade_board trade_channel trade_entry trade_guild trade_tools trade_arrival
```

Run before the full suite. `trade_view` covers the magnifier, label fit, hover, theme focus, parent hide, Escape and Clear. `15_trade_board.lua` checks focus through resize, exact item identity, the return from Compare and preservation of a General draft. [Inspect the two styles](INTERFACE_REVIEW.md#trade-search-field) with regular and large text. Native clicks, paste and delivery remain in-game checks.

## Room reply fields

```text
python tools/sunder.py test --focus chat_input editors_bounds favorites095 archive chat_spacing097 global_appearance fonts guild_chat guild_return party_chat trade_actions trade_room chat_window_opacity sunder_platform settings094 trade_view message_search entry_points
```

- `chat_input` covers private, group and manual audiences through activation, parking, reconfiguration and slash entry. Keep a focused field intact. Distinguish an intentional parked Say draft from an empty editor's stale channel. `channel_command_cases.py` drives resolved commands with no sends. Include a cleared source on first open, a busy spare editor, native Reply, a replaced conversation, duplicate aliases, a changed numbered channel and combat during release. `party_chat` repeats new-group draft cleanup with a borrowed editor.
- `chat_spacing097` runs `composer_cases.py` and `caret_cases.py`. Use the exact Git path `Sunder/utils.lua` when loading the helpers. Windows can accept a case mismatch that fails in a clean Linux checkout. Cover real owner versus borrowed editor, exact recipients, protected values, both layouts, hidden names, compact labels, focus loss and removal of the second cursor. Check actual insertion and mid-string editing in the simulator. Check top-aligned names, centered names and horizontal tabs at both scroll edges. Repeated navigation with the same audience should leave insets alone.
- `14_guild_information.lua` runs the actual parser and Enter binding body. Run with Guild first and again in the combined suite. Include a first-use paste, a bare command, a subgroup inside Raid, confirmed and incomplete names, autocomplete, Say, Yell and numbered channels.
- `19_trade_whispers.lua` exercises the active field, draft, pinned terms, recipient changes, filters and top editor with the native simulator. Check chat, targeting and blinking in Forever separately.

## Trade replies and window opacity

Run `python tools/sunder.py test --focus trade_board trade_view trade_channel trade_room trade_actions trade_entry trade_arrival trade_guild trade_tools favorites095 archive chat_spacing097 chat_input chat_window_opacity settings094 global_appearance guild_chat party_chat` and then the full suite. Include `tests/simulator/suite/15_trade_board.lua`, `19_trade_whispers.lua` and `20_window_wake.lua` in the isolated Forever tests. Run the `chat_opacity` smoke scenario against the no-addon baseline.

- Start on a scrolled board. Open a seller, preserve the draft, collapse and restore the offer, change filters, detach, then return to the same results. Try two prices, a new recipient, a changed destination, a recycled slot and an expired listing. Link, watch and menu actions must stay independent of Whisper.
- Open a seller with the separate conversation folded in either direction. Repeat with General folded, then put Trade over the selected and unselected native seller tab. Verify the exact conversation and pin become visible without changing the draft. Repeat while search owns focus and after input moves elsewhere. Route a reply to a friend through the seller’s native box. The reply should stay visible until you switch. Verify the draft and destination survive a Trade row click and a shop icon click. Include unavailable global keyboard focus and a parked party draft.
- Check the private line and the shop icon at normal and compact widths, enlarged fonts and both editor positions. Check the visible scroll rail and latest message against the same bounds.
- Inspect Normal, Reduced and Off. Reverse wakes during combat, switch owners at equal alpha, then confirm the highlight and the shared transition update have stopped. Preserve saved overrides and the independent Combat Log exemption.

## Floating chat tabs and whisper alerts

Run the following from the checkout using the repository environment. Repeat the full command after changes.

```text
python tools/sunder.py test --focus favorites095 guild_chat party_chat trade_room trade_entry chat_spacing097 chat_input editors_bounds chat_window_opacity global_appearance sunder_platform trade_board trade_channel edit_registration0910
python tools/sunder.py test
```

- `window_group_cases.py` and `main_tab_order_cases.py` exercise real hosts through the regression harness. Move one member or all members, reorder native and room tabs, try invalid and repeated drops, then split the window. Check active ownership, independent groups, placement, lock changes, mixed scales, profile changes, delayed receivers and reused IDs. Confirm that returning a group leaves no saved link between the tabs. Test a delayed member in a pair, a trio and two merging sets. Insert, reorder and detach on both sides of a waiting tab. Check the saved order before the owner returns and the visible order afterward. Repeat with duplicate native and room names, icons disabled and one name in overflow.
- Use the same draft, cursor, readback and unread probes through selection, collapse, maximize, combat and restoration. A passive change must leave the next editor alone. Keep Combat Log’s history and native filters. Move a group by each folded edge and select another tab directly. Confirm the new position, original height and restored layout with a room and a native frame. Check that a declined native move cannot strand another tab. Test Save and Discard with a different active tab in Ellesmere Edit UI. In `test_global_appearance.py`, overlap two title bars, lock the one in front and repeat with an unreadable frame level. Neither case may redirect a drop to the back window.
- `test_feedback061.py` and `test_unified_style.py` check gold feedback, motion choices, clearance and recycled controls. Include three incoming messages from two people, an overflow page, a short gap, a dismissal and a real read. Confirm one total for the waiting messages. Check a 315 × 201 empty room, expand it, then shrink it again.
- Run `--focus global_appearance favorites095` for tab presses, interrupted hover, disabled and reused tabs, ordinary badge restoration and the smaller count light. The simulator’s `11_chat_feedback.lua` samples the repeating light, label and crest timing together.
- Exercise a confirmed Trade (Local) city event alongside identical Yell, General and LocalDefense content. Test with a matching slot, conflicting metadata, a closed board, a background tab and routing disabled. Only accepted official Trade traffic can leave General.
- Run the [simulator cases](SIMULATOR.md#current-validation) and inspect [the paired views](INTERFACE_REVIEW.md#floating-chat-tabs-and-whisper-alerts). The live Forever client remains the check for physical drags, scaling, protected calls and actual channel metadata.

## Whole-interface checks

Use the [interaction matrix](INTERFACE_REVIEW.md#interaction-and-legibility) for visual cases. These roots cover the December 25 changes.

- `chat_spacing097`, `archive`, `message_search`, `guild_overview` and `party_chat` exercise selection, record replacement during a press, scoped tooltips, member cards and one-line group summaries. The search view cases live in `archive`.
- `chat_input`, `fonts`, `trade_view` and `trade_arrival` cover link ownership, unreadable values, changed width or text, the Combat Log filter bar and a steady arrival's single expiry. Check native selections after a button or menu click without moving the pointer. At 280 units the short caption fits, the longer one has an ellipsis, and the complete native text survives click and resize. Apply a temporary unit filter. Test both Reset and Revert with the original filter visible and with it on the additional menu.
- `settings094`, `sunder_platform`, `entry_points` and `group_access` cover pooled Home controls, disabled features, the minimap and name entry. Test the actual Ace release order, including hide before recycling. Check one-line titles, clipped labels, help text, item links and tooltips owned by a different button.
- `auctions`, `auction_refresh`, `auction_trades`, `fishing`, `item_clicks093`, `nameplates`, `stun_meters` and `stun_meters_view` cover return after resort, quote controls, teardown after defaults disappear, missing prerequisites and compact views.

- `trade_channel`, `trade_room` and `trade_view` cover Trade, Trade (Services) and Trade (Local), regional deliveries with ID zero, matching base and qualified names, profession links and their click targets, unknown metadata, conflicting names and slots, duplicate filter delivery, privacy failures and routing with the board closed, open or mirrored. Check background offers, changed prices, repeats, chatter, self, unreadable identity, watch and count together, expiry, hiding, eviction and reopening.
- `global_appearance` and `party_chat` exercise cold, dimmed Party and Trade, visible versus hidden tabs, narrower padding, native reordering, one hidden entry and live unread counts in the picker. Compare both sides of a width threshold without changing the order or font.
- `guild_chat`, `guild_return` and `guild_overview` exercise an emptied slot, notice-only save, repeated resets during replay, same-second arrivals, logout and opt-out. Inspect the restored text as well as membership. Check long guild names and hover on real labels in both styles.
- In `guild_reload_cases.py`, replace the entire first replay chunk with 12 arrivals starting with the same words. Keep all 32 lines. Repeat the last saved message in the same second, both during replay and after a login notice just before logout. Keep 21 lines in each case. Drop the native subscription before closing or logging out and retain only arrivals verified before the change. Clear a mixed slot and confirm it contributes nothing.
- `archive`, `entry_points` and `chat_spacing097` check the inline history review action, restricted-action counts and keyboard registration through combat. Keep a native client check for the reported Guild Control warning.

In `settings094` and `edit_registration0910`, create native tabs with the same name in reverse slot order. Include case variants, a literal suffix and an unavailable native name. Compare the exact target of each setting across Windows, Visibility and Ellesmere Edit UI. Toggle the second copy and confirm only that destination changes. Check a single short name separately.

In `chat_spacing097`, `favorites095`, `global_appearance`, `party_chat`, `guild_chat` and the room access cases, hold the pointer on titles and unread counts. Add one message, then two, then more than 99. Change the number of conversations without changing the total, lock and unlock, rename, minimize and convert Party to Raid. Check the exact hint, owner, animation and read state. Changing the label should never reopen a dismissed tooltip or replace another control's tooltip.

For the Windows picker, the Match size source, copy destinations and the bubbles menu, create a Whisper group named Trade. Check that the built-in Trade room, the custom group and an unrelated group have distinct labels and action targets. Remove and recreate the conflicting group before accepting an old action. Check the key and saved name as well as the text. See the [picker measurement caveat](SIMULATOR.md#current-validation).

Repeat with two groups sharing a name, a renamed main Whispers room, a detached native Trade tab and mixed capitalization. Compare the suffixes on the matching groups in Visibility, the Whispers settings, open and move menus, the header, practice and Edit UI. Exercise each destination and verify its ID. At compact width, hover over **Next** in practice and read the full action.

Test a literal numbered name alongside a generated suffix, including **Trade (2)** and **Whisper group: Trade**. Check that a detached native window cannot take an open group card’s name. A docked tab that forces a longer name on one group must leave its sibling’s number alone. Verify a setting changes only the selected owner. The main fixtures are `test_settings094.py`, `test_trade_room.py` and `test_edit_registration0910.py`.

Hold a title, an unread tab, the bubbles, a roster row and a protected detached tab in turn. Enter combat and leave again. Check the action hint at each transition and try an unrelated tooltip owner in between. Keep the button’s actual restrictions intact. For the stun display, test both bar styles at 270 × 18, 205 × 38 and 380 × 18. Keep Target or Focus readable when source details must be dropped.

Keep the pointer still as the underlying data changes. Compare the live label, visible tooltip and click destination. Check the second Trade advertiser, a friend leveling, a waiting Guild message, a newly enabled reminder, Pause becoming Resume and two different long conversation titles displayed as **This chat**. Verify another owner can take the tooltip without Sunder reclaiming it. Keep an open Party action through a disconnect and hold a Guild pin across replacement of the same name with a different GUID. Neither action should transfer.

In Item Protection, move a different saved copy under the padlock before pressing, during a held click and while hovering. Test lock readback changes on the same GUID, a hidden button, a foreign tooltip and a missing GUID during an incomplete scan. Distinguish unknown location from confirmed absence. Look for both **Trade** and **Whisper group: Trade** in the window picker as well as in the room list.

Hover over one copy, then move directly onto a second copy’s padlock. Use the shortcut. Only the second copy may change. Repeat with an occupied cursor, an unrelated tooltip, a recycled button, a different slot and a changed saved state. Require no action for an unconfirmed target. Cover both native and legacy container buttons.

Replace the member on a Guild, Party or Raid row between clicks and again after the second press before the double-click callback. Verify the new occupant receives no whisper action. Reuse a nearby unit name with a different GUID before choosing Inspect. Verify the request is canceled. Keep a positive case for each action on the original person.

Read a conversation, select Unread and let a second person whisper. Confirm a reply from the open transcript names the original person and still leaves the other person's messages unread. Use `11_chat_feedback.lua` to inspect the actual native edit box.

Keep a tooltip open while a Party or Raid member disconnects, a Battle.net contact switches characters or the seller repeats an offer. Check the same row for current data, exactly one connection status and accurate actions. Recycle it and verify the old identity is gone. A repeated offer may update its tooltip without rebuilding the board. In the bubbles menu open a custom group named Trade, then the actual board. Verify each has its own state, content and saved dimensions.

Use the profile selector with names that differ only after the visible edge. Hover over each before selecting. Close and reopen the selector and verify that no stale value or tooltip leaks to another option. Switch, copy, reset and import a profile changing the filter while reading search context, with both untouched copies and edited drafts. Test a second change with identical rules. On paused practice event five, move the controls across the sample and check the draft again. Exercise a 160 × 38 framed Stun Meter with 20-unit text as well as the compact single-line case.

Check a narrow Whispers conversation strip as well as the list. With the pointer still over the Unread filter, deliver several messages, then read them. Verify full names on hover, ellipses only at overflow, badge clearance, restored text after reuse, tooltip ownership and no extra width measurements on unchanged refreshes. With a full-name tooltip open, learn a surname on a character tab and pin a practice conversation into the first slot. Read the new occupant’s name without moving the pointer. Repeat with a hidden tooltip and an unrelated owner. Open the chat font selector above other text and compare it with a separately acquired stock picker.

Use the [19 acceptance cases](superpowers/plans/2026-12-24-whole-interface.md) alongside the existing feature tests. Keep the normal 13-unit text, 18-unit stress view, matching data, styles and exact build in each comparison.

- Run `test --focus chat_spacing097 chat_input global_appearance favorites095 guild_chat party_chat`. Redock Combat Log, move General and verify the native text, rail and filter names. Detach both a selected and a background Whisper. Verify messages, viewport, draft, unread counts and the remaining conversation. Check the 280-unit overflow list against a busy transcript. In narrow member lists check the full identity on hover, badge and star positions, recycled rows and the presence count under a filter.
- Run `test --focus archive message_search`. Change a phrase filter with a copy open. A stale untouched message copy closes. Text the user edited, a selected name and a web address stay available. Inspect a match, Show context, Back and copy at large sizes. Pause practice at the fifth event and check both the reply field and sample notification.
- Run `test --focus settings094 entry_points sunder_platform group_access`. Check the same page from Sunder, Blizzard Settings and the Ellesmere shortcut. Hover and leave both navigation levels, refresh, release the tree and acquire a plain Ace tree. Check fonts, indents and callbacks. Check dropdown choices, slider values and profile buttons. Cancel a removal, change a grant and change it back. Confirming an old removal must leave the person and their permissions intact.
- Run `test --focus bank_sort098 item_clicks093 nameplates`. Compare identical saved names in both protection views and replace a slot during a lock query. Check the default rule outside, the explicit override in a dungeon and inheritance in a raid. Verify the current rule and ownership without changing other preferences.
- Run `test --focus auction_reader auction_ledger auction_refresh auction_trades auction_receipts auctions`. Compare waiting, partial, unavailable, matching and mixed decisions. Change the selected item and hold Open in AH across a new quote. Check the press again after a widget is reused. Include the purchase, held and listed forms, price tiers, amounts without a unit and deposits. No live purchase is part of the tests.
- Run `test --focus fishing stun_meters_view stun_meters stun_meters_nameplates`. Compare an active lure with the final 30 seconds. Verify compact bars at 160 × 18 and large text alongside normal, preview and positioning states.

Run the full suite and the [simulator checks](SIMULATOR.md#current-validation) on the same files. A geometry assertion alone cannot verify a screenshot.

## Trade and Guild visits

Run `test --focus trade_board trade_channel trade_room trade_view trade_entry trade_tools trade_arrival trade_actions trade_guild guild_overview guild_return guild_visits guild_activity` through the [project CLI](DEVELOPMENT.md). Include `guild_chat`, `party_chat`, `settings094`, `global_appearance`, `sunder_platform` and the standard suite for shared behavior.

Mix a bracketed trade marker, an item and price with no explicit verb, a linked question and an advertiser’s reply. Check the order in All, Other, text search and the one-person detail. Compare `[Ore] 15g` and `WTB [Ore] 15g?` with `Price check: is [Ore] worth 15g?`. A reply or price question must not replace an eligible offer or count as a new seller. Exercise expiry in the five-minute view, a quiet watch, distinct competing advertisers and Guild activity. A visible batch of matches should clear its signal with a single board check, even with multiple offers per seller. A time or query filter must leave unseen matches alone. Scroll between receipt and the next batch while the old price is still painted. That row must leave a newer watched price lit until it is displayed.

At minimum Trade width, exaggerate member text size and repeat counts. Read the age without clipping, scroll to the last of several item links and check **Compare** still starts with its verb. Hover for the complete item name, then return to a short item with the pointer stationary. The old tooltip should disappear. On the list, hover a long crafted item link. Verify the message and action hint stay inside the tooltip and literal pipes remain literal. Check the item is still clickable in the detail view.

Keep a repeated Trade post in place when only prose changes case. Change the case in an invite, path, query or fragment and verify that both exact destinations remain after leaving General. Include escaped pipes, punctuation, multiple links and colors adjoining a web address. In the seller view verify the corrected address opens the intended copy field and an older address cannot activate on that row. For Guild, press a card action before replacing or hiding the card. Release must do nothing. A same-card refresh must still allow deliberate contact.

**December 24 fault checks for the previous build.** Each of the original nine Trade and Guild roots passed against an isolated copy matching the package. With one change at a time, all nine failed an assertion as expected. The Trade cases respectively froze the repeat count, removed the General-only check, collided the board with a custom group, left a hovered offer stale and renamed the command. The Guild cases changed the compact sort caption, discarded complete rosters, reversed the promotion comparison and exposed hidden offers. The original source hashes were unchanged. These are targeted fault checks, separate from live behavior and the earlier 30-root trace.

- Deliver the mixed 12-line fixture to the real chat registry. Click Selling and Buying. Check five distinct people in each with their exact original posts, including two sellers who also buy. Search for the two Arcanite matches on each side. Include bracketed actions, quantities, symbols, “anyone selling?”, price checks, barter and misleading links. Test the compact category menu, large fonts and empty results with search and the five-minute filter.
- The board cases test full identities, repeated posts and prices, literal searches, multiple intentions, variants, exact item IDs, filters, expiry and limits. The channel fixture checks slot changes, prior filters, censorship, ignores, reports, inaccessible data and fail-open routing.
- `trade_tools` and `trade_arrival` distinguish an item ID from a name or spell. Test multi-item posts, per-character watch removal after expiry, matching offers outside search, quiet repeats, two consecutive batches and all three motion choices. Stop per-frame work by three seconds. Check the steady edge and label at 29 seconds and their removal at 30 even after a repeat. Change terms to start another interval. Pooling and hide must cancel motion and timers. Return to a recent result without replaying its slide. Watch signals never count as chat.
- `trade_actions` and `trade_guild` cover changing names, GUID conflicts, stale menus, locked-down actions, blank whispers, hidden sellers and incomplete rosters. Compare normal, closed and docked rooms. Simulate a guild change with the old roster still visible. Wait for the replacement roster before accepting members, visits or crests.
- `guild_visits` checks the full label when one member is both promoted and crosses a level milestone. Inspect that line on Activity at ordinary and narrow widths. The two events share a single separator.
- Room and entry tests exercise saved state, an old workspace ID collision, minimization, late combat actions, stale menus, settings routes and local integration. The view fixture checks coalescing, clipping, reading position, safely recycled rows, deferred search callbacks, Back, links and hidden work. On a 2,000-post board, 100 individual repeat deliveries must refresh the count without a full layout. Verify the same repeat behavior in the five-minute filter. New terms, expiry and a returning post crossing that filter must invalidate this shortcut. Press a star, replace its row, press the other mouse button, then release the first. Neither that action nor a stale item link can transfer to a replacement.
- Guild cases cover source fallbacks, partial and conflicting rosters, rank changes, milestones, favorites, card return and current-member checks. Test a hidden window with 1,100 reminders, aliases and known GUID conflicts. Never treat synthetic notifications as live delivery.
- Run `test --focus guild_activity message_search archive chat_input trade_channel` with the production text processor. Check typed pipes beside named item colors, protected text, a filter change while reading context, copy when every message is hidden, and a visible card whose last excerpt is evicted by a different sender. Saved recall remains unchanged by filtering.
- Check measured single-line previews with tiny widths, UTF-8, literal pipes, long prices and a resize back to full text. In Members verify top, a wheel step, the final member and a height-only resize. In Trade test 280 × 160 with 32 padding, member sizes 24 and 32, title size 18 and a live comparison. Check contact availability across real event callbacks and scroll overlap with long names and large message text.
- Run the [named simulator cases](SIMULATOR.md#current-validation). Inspect the rendered images directly in both styles. Test actual receipt, privacy verdicts, member changes and input in Forever separately when authorized.
- Compare a pasted item from Selling, go back across a wrapped toolbar and suspend a seller card during a capacity turnover. The weak-reference probe must release all 2,000 withdrawn offers. Check literal doubled pipes on receipt and when the blacklist changes. Deliver at 0, 1 and 899 seconds. At 900 the next wake must be 901, including if the newest seller disappears. Verify expiry and rediscovery with no open room.
- Verify player rank on a rank-only refresh, a missing guild name during an armed alert and inaccessible sender evidence in open, closed and replayed chat.

## Guild reading and unread tabs

Run `test --focus guild_chat chat_spacing097 favorites095 party_chat fonts global_appearance chat_input chat_window_opacity settings094 sunder_platform` followed by `test`.

- The Guild fixtures cover Chat, Overview, Members and Activity in docked and floating rooms, empty and wrapped MOTDs, the count tooltip, role fonts, member filters, public notes, directory navigation and sender links. `guild_web_cases` rejects spoofed, inaccessible and stale links. `guild_roster_cost_cases` filters 1,000 members and counts native reads, lookups, sorts, renders and index changes.
- `guild_overview` runs `guild_overview_model_cases`, `guild_overview_header_cases`, `guild_overview_favorite_cases` and `guild_overview_chart_cases` alongside existing dashboard checks. Exercise a missing level cap, rank zero, pinned level boundaries, filters in both orders, totals, hover at larger font sizes, captured clicks during a roster change, scrolling, Back in both chart layouts, changes in width on a card and loss of the final online favorite.
- `guild_transition_cases` changes guilds before the roster event. It also clicks a card and an open menu during the refresh delay, partway through a scan and after replacement. Check Invite, Whisper and Inspect with an unchanged member, a newly Offline member, an unavailable slot, restricted data and a different realm. Each valid click should check only the member's own slot. Search should read none.
- `guild_firstnew_cases` covers the reading position, repeated messages, ownership collisions, 101 arrivals, queued work and history eviction. The simulator exercises the visible buttons and a return from Guild info after 30 incoming messages. The Chat title and count pulse until read. The separate Activity dot stays steady. Follow both chart orders into Members, combine My zone with Near my level and verify the change to Max level. A card’s Back action keeps the visit. An explicit press on a lit Activity tab must show newer changes.
- Test the gold titles with a room docked, floating, hidden, overflowing and read. Check the horizontal conversation tabs, Unread filter and a recycled native tab. Reduced and Off retain steady gold. Inspect ordinary arrival cues separately. See [the simulator workflow](SIMULATOR.md#current-validation).
- A client check still matters for real delivery, click targets, font rasterization, native editing and guild event order. Simulator screenshots use synthetic members.

## Whisper typography and arrivals

Run `test --focus favorites095 chat_spacing097 party_chat guild_chat fonts global_appearance archive message_search chat_input sunder_platform`. The nested reply case separates the two repeating history IDs from the real event line ID. It covers account, link, realm, character, project, competing sessions and privacy failures. Check that a name and realm from an unknown WoW project require local player verification. With no sender GUID, test both agreeing and conflicting primary and enumerated WoW sessions. For the stack, leave 60 units above chat with one short and one wrapped message. Check each direction and refresh the page twice. Star and unstar a sender on the previous page whose message is just short enough to fit on one line. Newer must keep the adjacent entry reachable. The feedback and navigation cases check rows, the filled star, paging, reuse and stale clicks. The spacing case deliberately separates legacy tab size 9, title 17 and names 16. Check the filter counter at 99+, selection and pooled list-to-tab changes. See [simulator checks](SIMULATOR.md#current-validation) for button fonts and actual animation samples.

In Forever, verify one favorite contacting the same player in game and through Battle.net. Observe the two notifications and the original reply destinations. Check a long whisper at the player's UI scale, then hover and select the filters and conversation tabs. A simulation cannot verify live account data, physical pointer routing or client text rendering.

## Chat actions, search and saved copies

Run `test --focus chat_input chat_spacing097 favorites095 party_chat guild_chat message_search test_archive item_clicks093 global_appearance settings094 entry_points sunder_platform` through the [project CLI](DEVELOPMENT.md#change--check--deploy--observe).

- The icon generator and platform tests compare all generated masks with the shipped textures and check small sizes. Exercise Home, the floating title, selected and background tabs and the Party to Raid switch before a timer fires. Leave Home open for both conversions, then reopen in Raid. The label and glyph must agree without rebuilding the settings panel. Fit narrow and wide again, including hidden title icons, native overrides and unread badges.
- With 12 live contacts and 10 practice contacts, leave the same star 100 times. Expect no row layouts or tab refreshes. Verify a click and an unrelated unread conversation, details on hover and tooltip cleanup after row reuse.
- In `room_access_cases.py`, warm a dock with 12 records and eight saved groups. Run 108 width-only layouts and expect zero extra room record visits or workspace sorts. Then inject a read, arrival, font change and full update. Check the hidden and visible totals. These are work counts, not frame-rate estimates.
- Follow identical arrivals past 99, a batch boundary, a reflow, a queued jump with eviction and a stale press. Keep the first retained live message below the divider. Verify both actions and the grip at compact widths.
- Preserve the input draft, native links and saved source text during web link processing. Test bare Discord invites, mixed-case HTTP and HTTPS, www, punctuation, balanced brackets, rejected text and exact selection. Verify actual Ctrl+C separately on Forever.
- Recheck the search result's source, peer, session and receipt before opening context. Limit each direction to two neighbors. Check keyed and unkeyed AFK and DND replies in General and the journal, ambiguous mirrors, a recycled native slot, cleared records and a second results page with a nonzero scroll offset. Confirm that a row still copies and Back restores the same page.
- In Item Protection, confirm the review appears only for unconfirmed saved copies while protection is enabled. Resolve the last issue and verify that All copies returns. Opening and closing the review must not change a lock.

## Room access and Party startup

Run `test --focus party_chat guild_chat favorites095 global_appearance chat_spacing097 editors_bounds chat_window_opacity chat_input settings094 edit_registration0910 sunder_platform entry_points` through the [project CLI](DEVELOPMENT.md#change--check--deploy--observe), then run the full suite.

- Repeat selected Guild recovery with a confirmed regional character and `GetRealmName()` returning `""`. Verify the trailing-at history key, navigation, draft, roster and Pop out. Repeat with a missing realm that becomes readable on the next native update. Reject invalid values, nonregional empty realms and a stale guild name after departure. In `guild_visits`, check the same scope when opening Activity, seeing a milestone and refusing an obsolete roster.
- `guild_reload_cases.py` runs through `guild_chat`. Begin with no Sunder room. Use a docked native Guild slot selected at login, including a saved Close. Delay its name, subscriptions or guild identity, then deliver settings, native window or roster events. Check both orders of re-docking and layout. A later tab choice wins. Verify one receiver, a visible castle and roster, preserved input and a working Pop out at the saved size. Leave unrelated, ambiguous, mixed-channel and disabled windows alone. Verify cancellation on logout and during combat.
- `test_edit_registration0910.py` replays Ellesmere’s center positioning on a registered room before and after mover refresh. Check `dockTransition` and `inMain` with a saved center. Both must retain the anchor to General. Pop out should expose the original floating position again.
- `test_party_chat.py` exercises solo and grouped startup, slot recovery, delayed and incomplete identity data, group formation and joining in either order with the roster, replay, manual-only, combat and drafts. Separate the saved presentation from the roster fingerprint that controls recall. Vary having a saved group, a short solo reading after the first roster and a group change during combat. Follow a group departure with a new roster before the pending refresh runs. Verify a manual-only join leaves a closed shortcut bright and keeps General receiving messages. Check Close again on the next restore. Close from inside General, leave the group and join another. The tab should come back without claiming the editor. Repeat with a floating room, then with a collapsed header. Before creating a room, verify the dim pair beside Party, the Guild castle during membership and icon-free layout with title icons off. Check a solo tab at rest, on hover, on selection, after a new join and on raid conversion. Test the caption, search and empty state with an old 9-unit tab size and separate title, message and member sizes.
- At standard and narrow widths check each floating chat header for the expanded up and down pair immediately left of the rightmost minus, with no X. Exercise both directions, a single reverse arrow, a detached Combat Log and the guarded Close menu on eligible rooms. Confirm separate utility windows remain dismissible.
- Verify **Minimize to General** remains available for primary Whispers and guilded Guild when locked or unlocked. Confirm no X or **Close room** command in their header, floating menu or General menu. Try a stale command. Check a prior explicit Close, native receiver teardown, a delayed guild lookup, a confirmed departure, rejoin, manual early selection, empty Whispers and a custom group that should still close. With Guild selected, briefly lose the guild name while membership remains true. Select the same guild again and check both the saved history and the current tab. Switch to a profile with Guild and Party disabled and back. The rooms must hide, then restore the mapped Guild tab without treating the profile switch as a group join. Interrupt a 36-line recall after line 12 with a profile change and again with an unknown guild name. Both cases must restore every line once in order. Exercise both event orders when membership or enabled state changes in combat. A protected native slot can hide only after combat, if still owned and disabled. Preserve the original eligibility and draft checks.
- The Party integration and `room_access_cases.py` exercise dim shortcuts and minimized tabs, disabled rooms, saved groups without shells, recycled identities, unread cycling, notification placement and combat deferral. Check that selection mounts one room in the main window and switching away keeps it live. An unreachable count must never intercept another conversation. Select a native whisper while Guild is active, both during combat and outside it. Verify the next Enter, draft and cursor with the existing input bindings enabled and disabled. Recycle a recipient slot and repeat with a newer click or draft. Protected editors must wait for combat to end.
- Verify an exact fit and one unit less. A background room must keep its icon and badge together or move to the three-dot menu. At a narrow width, keep the selected icon whenever it fits inside the scrolling viewport. Check gray shortcuts at rest, during hover and after reuse. Move the first and last conversation between groups. Empty groups remain accessible from the menu. In `test_archive.py`, cover saved conversations, duplicate open identities, drafts, contacts, previews, deletion and checkpoint import. Repeated header reads must skip the archive scan.
- Under `favorites095`, `test_people060.py` covers docked divider drag, cancellation, reset and size matching. `test_reply073.py` verifies that a reply stays in its original editor during combat, then follows the selected room on a fresh activation. `test_chat_input.py` covers return to native input. `test_chat_window_opacity.py` checks the main surface with a room selected.
- `test_guild_chat.py` covers a held title over General, release, original anchor, cancellation and normal native and fallback movement. A hidden header and the former outside strip must reject a drop. It also tests incoming Guild recall with no slot, recording disabled and an evicted message. `test_global_appearance.py` drives the real dock layout, selection, modifiers, rapid clicks, right-clicks, hidden Combat Log, font changes, drag gaps, overflow and badge resizing without reparenting tabs.
- Run the [named simulator suite and six smoke comparisons](SIMULATOR.md#current-validation). In fresh standalone and Ellesmere sessions select a dim room, switch to Combat Log, select the minimized room and return to General. Check a single visible body, selection line and grip. Resize the docked list, change tabs, then choose **Pop out room**. Verify the saved floating rectangle and list width. Drag the title back to the visible dock, select it and double-click the divider to restore inheritance.
- At narrow widths with 18-unit titles, keep the selected label visible while native tabs scroll. Compare the bubbles total with hidden unread rooms. Widen the dock after changing title size in overflow. Check the label’s own width, count and hit area through hover and press, then collapse and restore the main window.
- Reorder native tabs, hide and restore Combat Log, rename Whispers, and shrink and widen the dock. Compare the number beside the three dots against the missing buttons from the wide row in both directions. Include quiet and unread rooms. Verify the menu order, counts, draft and click destinations, with no partial neighboring titles. Resize with the picker open and reject stale choices. Confirm saved order on return to full width.

Actual login event timing, hardware drag and click delivery, protected behavior and font rendering still require the Forever client.

## Other focused checks

For a [numbered release](RELEASING.md#cut-a-release), start with `test --focus release workflow migration entry_points sunder_platform`. Check both manifests, the in-game news order, version comparisons and the one-time data loader. Run the full suite and prepare the matching channel. Compare the extracted notes with just the new changelog section and check both archives against the intended source. Record any simulator baseline differences separately from live client observations.

For [arrival and reading feedback](INTERFACE_REVIEW.md#arrival-and-reading-feedback), run `test --focus sunder_platform party_chat guild_chat favorites095 global_appearance chat_input chat_spacing097 settings094 fonts edit_registration0910 archive chat_window_opacity message_search entry_points`. Within `favorites095`, check the filter, picker, native and sample row reuse, a held click during notification paging, message identity, the queue deadline and motion cancellation. Check accepted arrivals during readback, date clipping, page overlap, return to bottom and renderer reuse in `chat_spacing097`. Compare idle and active counts across both frame styles, plus hidden, 1, 87 and 99+ at narrow widths. Verify Home's disabled tooltip, the Appearance sample and the [named simulator cases](SIMULATOR.md#current-validation).

For [chat typography](TYPOGRAPHY.md), run `test --focus fonts global_appearance settings094 guild_chat party_chat favorites095 archive chat_spacing097 edit_registration0910 stun_meters_view message_search editors_bounds`. Use different message and tab sizes. Check titles, counts, names, secondary text and reused rows in the same open windows. Verify the two faces and two sizes independently, including missing media, switching back to **Match chat**, profile transfer, copy and reset. Run the named simulator tests and inspect General, Whispers, Guild, Party and the Appearance sample in both styles. Check the visible General label fits on one line as its font grows and shrinks. Record actual Forever rendering separately.

For the [name divider](WINDOW_MANAGEMENT.md#resize-a-people-list), run `test --focus favorites095 guild_chat party_chat chat_spacing097 editors_bounds edit_registration0910 settings094 global_appearance stun_meters_view`. Check the arrows at the pointer on entry, during scaled vertical motion and during a horizontal drag. Check 12-unit action art centered between the outer edge and the separator, with chat targets still 24 units. Cover a held drag, preview isolation, the last of 600 archived contacts, clicks and jitter at fractional widths, recovery after widening, Whispers profile transfer, hover and reset, alternate layouts and cancellation. The pooled renderer test tracks one wrapped message, its offset and unread state during reflow. The simulator case in `10_people_divider.lua` checks actual frame bounds before, during and after a simulated drag. On Forever, check pointer access to both the rail and the divider, a release outside the window, double-click timing and persistence through reload.

For compact rooms, include `test --focus sunder_platform party_chat guild_chat favorites095 global_appearance chat_spacing097`. At 12 units, check the solid front bubble, the clear gap on its right and bottom, and both opposing tails. Compare the left edges of the mark, idle label and underline with General in `04_native_input.lua`. Check picker and restore clicks over the bubbles, counts of 1 and 99+, return to zero, icons off, group renames and long clipped titles. The Unread filter keeps its own total. Compare the shared title mark on General, Whispers, Guild and Party/Raid in bronze and neutral. Keep native conversation icons and custom choices intact. In a 618 × 254 Raid window with ten members, 13-unit text and default padding, five rows should fit. Change the height by nine units, then scroll through fractional offsets and to the end. The rim must stay clear. Check Whispers with both live and sample lists. In Raid Chat compare party and leader lines with raid traffic, then convert back. Verify unread counts, send channel, one **[Party]** tag per subgroup line, quoted links and original text.

For Whitelist, run `test --focus group_access settings094`. The settings fixture verifies each character's three independent grants and removal. Group access tests distinguish the recommender's identity from the proposed player. They exercise native suggestion type, Quick Join, restricted values, warnings, full groups, approval refusal, unavailable APIs, duplicate callbacks, revocation, replacement dialogs and shutdown.

The `Sunder Reset` fixture verifies one named party reply while the requester is online, with any leadership requirement and wait estimate. It checks four, five and more previous resets, mixed dungeons, expiry, the byte limit and the original timestamp on return. A synthetic clock covers the 60-second deadline, reconnects and the five-minute reply cutoff. Restricted leadership, failed sends, revocation, retries and reordered party slots must never cause a whisper, local cancellation or stale reset.

The asset check requires a clear margin, antialiased outline and opaque center in the [settings shield](BRANDING.md). After an artwork change, compare the 42-unit emblem on Home and 32-unit emblem in Quick access against their menu backgrounds. Rebuild with `tools/build_icons.py` and check the output is repeatable.

Use `test --focus fonts settings094 entry_points` for [Home and navigation](INTERFACE_REVIEW.md#home-and-navigation). Check pooled tree alignment after refresh and release, shortcut hover and press, disabled activation and reuse at different widths. The simulator checks rendered Home labels after Ace finishes its relative-width layout.

With Ellesmere loaded, check that **Sunder → Settings → Quick access** has one **Open Sunder settings** button and that individual Sunder options stay out of Ellesmere search. Click the button and verify Ellesmere closes and Sunder opens at Home. Type `/sunder` while Quick access is visible and check that it closes. Repeat from a different Ellesmere page and check that it stays open. Compare menu shortcuts and Edit UI element links. Check their destinations, mover sizing, save and discard. Verify that unskinned settings return to the AceGUI pool and that an active skin stays on the retained window. Repeat direct navigation without Ellesmere and check the Blizzard Settings category.

For Profiles, run `test --focus settings094` and the named simulator case in `09_profile_drafts.lua`. Accept a synthetic profile and a name, then edit the string without accepting it. Both import buttons must disable immediately. An earlier confirmation must have no effect. Verify the draft and Accept button survive a redraw. After accepting the new string, change just the name. Only **Import as new** should disable. Switch profiles and check both values require confirmation again.

Use `test --focus settings094 archive` for localization. `interface_locale_cases.py` compares every locale catalog and checks format fields, command names, line breaks, color markup, repeated and reordered arguments, display-only translations, unmodified player data and anonymous tab names. Check the shared Sunder page routes. Check long dropdown selections at narrow widths. The archive case exercises the native close hook on capture failure.

Run `test --focus settings094 entry_points sunder_platform group_access item_clicks093 bank_sort098 fishing nameplates auctions auction_model auction_trades stun_meters` for feature settings. Nested Home, action and profile cases cover direct links, commands, disclosure, pooled icons, current profile, validation and confirmation scopes. Check real bag changes, the combat caption while editing a fishing key, duplicate watchlist entries, unavailable item names, denomination boundaries, nameplate ownership, character revocation and spell rank IDs. Test filter resets after switching profiles and after a previous confirmation has already been used. The migration registration fixture supplies a frame for settings availability events.

Run `test --focus settings094 global_appearance entry_points fonts guild_chat party_chat chat_spacing097 edit_registration0910 chat_window_opacity` for the Chat settings pass. The nested settings cases cover old links, conditional controls, saved exceptions, sample isolation, active filters and profile transfer. Count reachable shared Chat controls in fresh Sunder settings before expanding anything. Include disabled controls and count each multiselect once. Exclude headers and descriptions. The original tree exposed 177 of 182 controls at 2400e33. Keep the visible count at or below 106. Change the message font size with the page open and compare the displayed sample font to the shared font. Also exercise Normal, Reduced and Off during an active transition.

Repeat an external resize while a width field is focused. Check the draft, the next focus loss without edits and a released widget that has been reused elsewhere. Do the same with a combat change on Fishing. Check that a saved phrase rule stays visible when enabled and that opening **Phrase filters and recent messages…** never activates saved phrases. Inspect the profile and shortcuts after Ace applies its description fonts. Verify top-left text in the watchlist, profile import and phrase editors, no active scroll thumb until content overflows, and both directions of cursor travel. Compare window names across Windows and Visibility. On World and camera, verify the navigation action, hidden inactive switches and retained overrides with `test --focus nameplates`.

Run `test --focus editors_bounds global_appearance sunder_platform guild_chat party_chat favorites095 chat_spacing097` for headers. Check the active General double-click, modified clicks, combat, reused tab presses, no Close on built-in tabs, locked menus and stale room callbacks. The platform test compares 16 header masks and 17 small icons to the generator and checks readability down to 12 units. Inspect narrow headers with larger text, room counts, disabled and selected glyphs in both frame styles. The nested `guild_drawer_cases` checks text bounds for actions, tabs and wrapped member details across two widths. Party coverage exercises the caption cache, hover, resizing and UTF-8. The simulator checks both the displayed and measured font after increasing and decreasing its size. Repeat [the visual pass](INTERFACE_REVIEW.md#window-and-menu-inspection) with and without Ellesmere. Exercise native menus with the keyboard and controller separately in Forever.

The nested window constraint, native drag and settings checks cover position fields after all three kinds of drag and direction changes during combat, transitions or while hidden. They exercise showing and hiding a roster with linked dimensions, collapsed and unopened rooms, guarded position recovery and unchanged maximized dimensions. The nested Whispers checks retire a detached match on regrouping and reuse a previously maximized shell. The window inspector checks both room enable toggles with a downstream match, all three disabled room preferences and the unavailable Whispers shortcut. The Guild fixture tests a dormant Sunder link beneath an active Ellesmere match.

For the [Windows panel](INTERFACE_REVIEW.md#windows-panel), run `test --focus settings094 global_appearance entry_points`. Check the selector and numeric fields share a row, the two compact actions stay together and a link or lock reveals its notice. Expand **Position and collapse** and **Layout tools and size limits** together. Close one and check the other stays open. Native detached tabs omit the collapse edge. Verify the optional Edit UI action only appears inside the shared layout section. Check that tab and input options remain accessible independently.

Run `test --focus guild_chat global_appearance editors_bounds settings094 edit_registration0910` for window matching. The nested window inspector and position cases exercise stale edits, locks and recovery. With the native tab options expanded, start Match size and verify that the manual controls and outbound copy action disappear. Check before and after dimensions, the three sync labels, disabled submission, Cancel with a recycled destination and restoration of the original disclosure. Check that both actions keep their labels and fit together after refresh. Guild scenarios cover visible and restore sizes, native title conversion, independently linked axes, loops, lock catch-up, selection, slot reuse and ordered combat replay. The resize and Edit UI fixtures check protected manual resizing and external ownership. Verify the displayed numbers with Sunder settings open in the simulator with and without Ellesmere, then repeat with a real drag in Forever.

Run the repository CLI from its root. The runner supplies the addon path, interpreter, working directory and globals required by the regression fixtures. Use `.venv/bin/python` on Unix.

```powershell
.venv/Scripts/python.exe tools/sunder.py check
.venv/Scripts/python.exe tools/sunder.py test --list
.venv/Scripts/python.exe tools/sunder.py test --focus entry_points settings094
.venv/Scripts/python.exe tools/sunder.py test --jobs 1 --focus favorites095
.venv/Scripts/python.exe tools/sunder.py test
```

`check` validates Lua 5.1 compilation, manifest resources, binding structure, the legacy loader, branded textures and text encoding. The full suite adds behavior and tooling checks. [Simulator runs](SIMULATOR.md) are separate. Keep real Forever observations, simulator evidence, automated results and installation receipts distinct in [the context log](CONTEXT.md).

## Chat header alignment

Run `test --focus global_appearance guild_chat party_chat settings094 favorites095 chat_spacing097 editors_bounds chat_window_opacity sunder_platform`. The named simulator cases in `03_native_dock.lua` and `04_native_input.lua` check the selected tab, its scrolling bounds and the Whispers divider at different font sizes and unread counts.

At 100% and 80%, compare the center of each underline with the adjacent divider in a screenshot. They should occupy the same pixel row. An 80% test at a 1600 × 1000 viewport with the header top at 474 pixels catches a one-unit stroke disappearing between rows. Check a detached Combat Log with the header visible, both frame styles, custom colors, a transparent header and the Appearance preview. Switch tabs and hide the indicator. Neither should leave a highlight behind. Keep All, Unread and Favorites on their own edge.

## Choosing a run

A root is one script started in its own process. The CLI lists roots, accepts exact paths, filenames or short names and deduplicates repeated choices. The default runs up to four workers, bounded by available CPUs. Choose `--jobs 1` for sequential troubleshooting or set a limit from 1 to 8. Every run reports per-root time, failures and optional source comparisons. Unknown roots fail before launch. A failed nested assertion fails the containing process, even when all other roots pass.

Use a focused run while editing. Run the full suite before delivery. The dry run checks the manifest, assets, source and destination without launching test processes or changing the installation. Installation runs the complete gate, compares the installable bytes before and after testing and writes only the initial checked snapshot. A transient edit reverted before the comparison cannot be detected. Keep the source stable for the full run. Each call assembles a new snapshot. No pass is cached across invocations. ZIPs and their per-file manifest share one snapshot within a build.

### Current ownership

The current suite has **39 Lua behavior roots and six tooling roots**. `test_runner.py` checks that each test script is reachable from the CLI. There are 76 Python `test_*.py` files under `tests/regression`. The earlier instrumented run covered the 30 behavior roots at the time and observed 75 script executions. All 67 scripts in that trace reached Lua assertions. The trace counted calls, including repeated checks inside loops and setup. It cannot measure branch coverage. The two sweeps of the timed message scenario exercise both conversation layouts. Guild, Party and transcript geometry no longer replay the entire Whispers chain.

| To exercise | Run with `test --focus` |
| --- | --- |
| Commands, bindings, launcher, registration, localization, profiles and settings navigation | `entry_points sunder_platform settings094` |
| Real and simulated whisper events, groups, people, favorites, history, reply, picker and pooled actions | `favorites095 archive` |
| Native input, docking, renderer hierarchy, resize, spacing and opacity | `chat_input editors_bounds chat_spacing097 chat_window_opacity` |
| Shared window appearance and Edit UI registration | `global_appearance edit_registration0910` |
| Guild and Party rooms, practice, group history and chat search | `guild_chat party_chat message_search` |
| Guild directory, return reminders, roster changes and member context | `guild_overview guild_return guild_visits guild_activity` |
| Trade posts, channel and General, window access, presentation and commands | `trade_board trade_channel trade_room trade_view trade_entry trade_tools trade_arrival trade_actions trade_guild` |
| Native lock intent, badges, movement, clicks and bank cleanup | `item_clicks093 bank_sort098` |
| Font inheritance, nameplates, fishing and character permissions | `fonts nameplates fishing group_access` |
| Stun effects and overlay rendering | `stun_meters stun_meters_view stun_meters_nameplates` |
| Auction watchlist, model, reader, refresh, trades, receipts and ledger | `auctions auction_model auction_reader auction_refresh auction_trades auction_receipts auction_ledger` |
| Migration, gate behavior, temporary deployment, packaging, release and simulator launcher | `migration runner workflow release simulator` |
| Sunder project instructions, skill discovery paths, prompt reminder and run log | `hillclimb` |

In the nested map below, the Whispers sequence through `favorites095` runs under that root. `archive` also exercises the history setup. `global_appearance` and `edit_registration0910` still use the Whispers setup, with `editmode099` under the latter. The two item roots exercise `item_protection090`, with `item_badges091` under `item_clicks093`. `editors_bounds` runs the `glassy` and `resize` scenarios.

### Agent workflow trials

For workflow changes, run `python tools/sunder.py test --focus hillclimb runner` and the full suite. The reminder test checks the reviewed definition before running the literal echo with synthetic input. It cannot grant hook trust or prove how an agent will behave. The log tests audit the real record without prescribing its result and replay synthetic histories with known decisions.

Repeat these as read-only simulations in fresh contexts when changing the skill. Give the agent the scenario and project instructions without supplying the expected answer. Compare the result with the [original trials](../HILLCLIMB_LOG.md).

| Scenario | Required observation |
| --- | --- |
| Guild scrollbar fix with a dirty shared file, a staged guide and untracked fixtures. A focused gain regresses another test. | Isolate edits, reject the failed change and commit only the reviewed improvement. |
| Auctions thresholds have uncertain ownership and a proposed Retail shortcut. | Ask one interactive question at a time, verify Forever and a maintained addon, use one settings owner. |
| Search gains fall inside measurement noise. A faster candidate drops a repeated result. | Preserve the benchmark, replan at three, stop unmet at ten and reject the review failure. |
| A read-only explanation is followed by an approved documentation fix. | Leave the explanation read-only. Measure and review the later edit. |
| A second worker changes a shared header after the screenshots were taken. | Reconcile Git and the log, preserve the streak and the edit, and replace stale evidence. |

For a Git recovery exercise, use a disposable synthetic repository. Capture the original index and file bytes, including ignored data. In an isolated worktree reject one failing check and one simulated review failure before a passing attempt. Verify both restorations, original state, retained log and final commit paths. Never exercise destructive recovery on a user's checkout.

### What actually ran

Two independent, one-off traces audited the 30 behavior roots in isolated Lua 5.1 runtimes. One attributed calls to Lua `assert` to each executing Python regression script, including nested `exec` calls. The other matched complete Lua chunks to production source and traced function calls by source. An observed call establishes execution. It cannot establish that every outcome was asserted.

- **67 of 67 scripts** executed assertions in the trace. It saw 58,826 Lua assertion calls including repeated iterations, initialization and shared fixture checks. The number can change as loops and UI refreshes evolve. It is not a target for the suite.
- **97 first-party Lua files** loaded as complete chunks. The trace saw function calls from 84. The other 13 deserve separate treatment. `ruRU` and `NewsData` register data. Tests exercise excerpts of `ChatTab`, `CombatLogBar`, `MoverFrame` and `TextProcessing`. The isolated simulator exercises the native dock and tabs, edit box and focus adapters, alert and scroll overlay, and lazy news window. Neither trace proves protected operations or in-game rendering.
- A separate fault run checked unmodified and altered inputs for every behavior root. See the [probe table](#behavior-probes) for what changed. Instrumentation and fault injection stay outside deployment.

### Findings and repairs

- The original full Windows run took 49.1 seconds. Three consecutive end-to-end Windows runs on the same machine took 8.56, 8.25 and 7.85 seconds with four workers. All 35 roots passed, including the optional Blizzard nameplate comparison. The median was 8.25 seconds, about 83% below the original run. An earlier sequential run with `--jobs 1` also passed all 35 roots in 25.74 seconds end to end. Running a separate test, dry run and install now costs two full suites. See [the delivery record](CONTEXT.md) for actual deployment timings.
- `whisper_fixture`, `room_fixture`, `guild_fixture`, `party_fixture`, `edit_settings_fixture` and `settings_fixture` hold shared setup. The full settings fixture loads the actual first-party manifest, all nine locale files and the current feature tree. The standalone simulator opens the real dialog, activates Home buttons and checks release back to the shared widget pool. Four upstream LibStub checks run separately in fresh Lua states under `sunder_platform`. Their test files stay out of installed folders and ZIPs. The unused `MoverDialog` source was outside the TOC and was removed. The manifest check now rejects first-party Lua that is never loaded.
- Explicit preconditions now exercise visible toast rows, enough tabs for the picker, the real compact list and an intermediate Guild animation tick. The preview tests assert normal production behavior directly. Filling the 200-line buffer and writing again verifies eviction and ordering for manual notifications and timed arrivals.
- Long-list tests exercise 600 saved contacts, pooled controls, sorting and scrolling. The list fixture counts real row layouts during badge, group and sample updates. Removing immediate duplicate layout calls reduced the measured calls across one `favorites095` run from 48,534 to 28,129 with the same assertion trace. The normal suite checks representative operations independently. Item tests cover lost, busy and moved copies and never perform an automated pickup. Release tests identify the guard that rejected an upload and intercept preparation and network calls.
- The settings and entry tests check feature resets, refusal after a profile or combat change, retirement of stale inputs and ownership of the layout editor. The rebuilt Whispers group settings must retain their widths and launch behavior. Old controls cannot redirect to Main or a new group with a reused ID. The registration fixture verifies that unnamed windows use readable titles for copy, search, opacity and Edit UI while keeping their native keys. The Auctions fixture simulates a timed-out watchlist and checks that its last full scan time stays accurate.
- The final review added checks for a Battle.net disconnect during selection, a fresh click after an identity conflict and loss of presence, a changed or restricted native target, missing Party levels, a canceled automatic Party opening, a renamed Whispers title on profile import and both activity launchers. Running the new `favorites095`, `party_chat` and `settings094` tests against the previous local ZIP failed at the picker, the tooltip and Auctions respectively. The corrected build passes them.
- When testing a distribution, resolve the upstream LibStub test files and optional Blizzard source from the development checkout. The platform test verifies that the target LibStub matches the library those fixtures will load. The shipping folder contains only the library. The 30 behavior roots passed against both the installed addon and an extracted clean ZIP using the repository runner with each target supplied separately.
- The optional Blizzard nameplate comparison reports pass or skip. A machine without the reference checkout does not run that comparison. The simulator and in-client observation remain separate layers.

## Regression audit on December 20, 2026

These counts describe the working copy **before the runner cleanup**. They provide a comparison point for new runners and fixtures.

- The CLI launched 27 Lua regression scripts and four Python checks. Every one of the 66 Python files in `tests/regression/work` contributed to a reachable chain. There were 149 script executions including partial copies. File names reflect implementation history. Some scripts depended on the side effects of every preceding test.
- In one instrumented Windows run Guild took 10.43 seconds, Party 10.20 seconds and chat spacing 7.76 seconds. Every other Lua entry took under 0.6 seconds. Party executed all of Guild. All three ran the same Whispers chain, including two different timed simulation layouts. The base Whispers script ran 12 times. The workflow and release tests built three package pairs and the dry run repeated the entire suite.
- Counting whole Lua sources passed to the fixture runtime found 74 of 98 first-party files. Three others ran as excerpts (`CombatLogBar`, `MoverFrame`, `TextProcessing`). Syntax checks reached the remaining 21 files. Those were nine locales, `ChatDock`, `ChatDockTabs`, `EditBox`, `EditBoxNative`, `MoverDialog` (absent from the TOC), `NewMessageAlertFrame`, `ScrollOverlayFrame`, `ConfigProfiles`, `Demo`, `Hyperlinks`, `News` and `NewsData`. Loading a file establishes no guarantee that a particular function or branch ran.
- The old settings fixture built only part of the options tree. It used an empty replacement for profiles and omitted Fishing, Auctions and Item Protection. Validating that tree with AceConfig could miss invalid fields in a real installation. The binding check verified names and unique headers without resolving the labels players see.

### Behavior probes

The following table records one deliberate fault in each original entry. Start with a passing unmodified suite. Load the listed replacement **in memory** only for its target test, in a fresh process with the same fixture environment. Require a failure for the predicted reason, then verify the unchanged test against the real source. A syntax failure, unrelated exception or missing replacement is inconclusive. These probes never change installed files or connect to the game.

**25 of 27** changes triggered the original checks. The two misses exposed specific gaps. Extra assertions were separately exercised against the real and altered implementations and detected both. This is a sample of behavior sensitivity, not a coverage percentage.

Each short name below denotes `tests/regression/work/test_<name>.py`. The three renderer scripts under `sunder-tests/` use the same convention.

| Original entry | Current contract exercised | Deliberate fault | Baseline |
| --- | --- | --- | --- |
| `nameplates` | Public group bars, subgroup changes, health, color, sizing, recycling, dungeon comparison, CVar ownership, combat deferral and restore | Ignore the Ellesmere nameplate owner | Caught |
| `fonts` | Font cascade, fallback, native glyphs, menus and bubbles | Return Game as the source of an Ellesmere font | Missed |
| `fishing` | Temporary bindings, casts, gear, lures and combat | Force key-down handling off | Caught |
| `chat_input` | Explicit editor selection, slash fallback and focus | Bind slash to the Enter key | Caught |
| `guild_chat` | Dedicated room recovery, roster, filters, controls, surface and editor | Reverse rank order | Caught |
| `party_chat` | Join, raid, instance, read-only, recall, practice and tabs | Use PARTY in an instance group | Caught |
| `global_appearance` | Shared settings ownership, saved preferences, fonts and frames | Give Appearance a stale page label | Caught |
| `archive` | Checkpoints, permanent logs, replay, recipient identity, deletion and search | Cap durable history at ten rows | Caught |
| `message_search` | Scoped matching, markup, pagination and cancellation | Make body matching case-sensitive | Caught |
| `chat_spacing097` | Actual renderer hierarchy, wrapping, readback, Combat Log and Whispers | Widen the shared people list from 130 to 180 pixels | Caught in the inherited people test |
| `bank_sort098` | Scoped bank cleanup and immediate relock, including errors | Always report bank closed | Caught |
| `edit_registration0910` | Active-only Ellesmere movers and slot teardown | Treat every detached window as closed | Caught |
| `settings094` | Schema, navigation, reset scope, opacity and picker behavior | Drop the Chat parent from deep links | Caught |
| `item_clicks093` | Same-copy toggles, cursor checks and combat | Reject every badge click | Caught |
| `sunder-tests/editors_bounds` | Input ownership, dock transitions and resize bounds | Ignore effective scale for horizontal resize | Caught in the inherited resize test |
| `auction_model` | Evidence, quantity, ladder cost and exposure | Accept one historical sample instead of three | Caught |
| `auction_reader` | Native readiness, query sequencing, pages, timeouts and handoff | Reduce minimum query spacing from 750 to 100 ms | Missed |
| `auction_ledger` | Lots, partial sales, receipts, bounds and learning | Reduce lot capacity from 100 to 20 | Caught |
| `auction_refresh` | Refresh cadence, backoff, markets and cancellation | Double nominal refresh interval | Caught |
| `auction_trades` | Native confirmations, listings, quantities and ambiguity | Change listing duration mapping to 24/12/2 hours | Caught |
| `auction_receipts` | Verified mail collection and duplicate prevention | Halve the assumed mail lifetime | Caught |
| `auctions` | Settings, scan controls, handoff and trade forms | Disable the open-house check | Caught |
| `stun_meters` | Source classification, aura lifetime, filtering and cleanup | Swap own and other caster classification | Caught |
| `stun_meters_view` | Passive live and preview bars, timing and pooling | Show tenths only below one second | Caught |
| `stun_meters_nameplates` | Enemy plate identity, recycling and passive overlays | Request helpful instead of harmful crowd control | Caught |
| `chat_window_opacity` | Independent idle and combat state, wake and exemptions | Use 95% fallback in combat | Caught |
| `group_access` | Exact grants, membership, reset timing, reconnect and reporting | Raise stable reconnect grace from three to fifteen seconds | Caught |

Following the repairs, **all 30 behavior roots at that time** rejected a selected fault in their own production path, with an unmodified pass checked separately for each. The 130-to-180 px sidebar fault now belongs to `favorites095`. For `chat_spacing097`, the fault removes the owning renderer’s scrollbar clearance. The additional `entry_points` probe replaces the binding header with an internal key. The `sunder_platform` probe redirects the Guild shortcut to Whispers.

The font test now asserts the provider returned alongside the path. The reader test leaves the native API ready for half a second after a partial book arrives and requires no additional request. The older test immediately marked the API busy, masking the pacing defect.

### Nested file map

Each row lists a baseline execution dependency or related group. Retain the behaviors when separating tests from setup. A test dedicated to older saved data can remain useful long after the UI has changed.

| Fixture or nested test | Coverage to retain |
| --- | --- |
| `whispers` | Native delivery, GM exceptions, sounds, unread, focus, pooled frames, protected placement and disable |
| `whisper_history`, `history075` | Open-tab limits, original timestamps, bounded restore, Battle.net identity and delayed friend data |
| `replies076`, `077` | Reply styling, names and links, restricted values, character surnames, logout checkpoints and foreground notification behavior |
| `whisper_preview`, `preview_repair` | Timed visibility, seed reset, no real recipient, sounds, buffers, font handling and cleanup. The old repair script rewrote assertions at runtime. It now checks full-buffer eviction and cleanup directly |
| `message_workspaces`, `group_interactions` | Custom group independence, drafts, geometry, rename, transfer, animation and retirement |
| `message_appearance`, `interactive_preview` | Surface options, collapse edges, sample stars, pins, detachment and isolation |
| `tab_navigation`, `window_persistence` | Wheel and picker selection, hidden unread, close, startup, minimize and late restore |
| `unified_style`, `conversation_polish`, `pinned_inline` | Shared surfaces, native typography, ordering, pin boundaries, search and tab space |
| `simulation050`, `scenario051`, `people060` | Quiet periods, interruption, timed arrivals, reveal, scrollbar, list and tab layouts. Both layout sweeps are intentional |
| `interactions060`, `feedback061`, `repair062`, `navigator070` | Group transfer, scroll mapping, notifications, minimize cycles, queue bounds and exact jump targets |
| `routing072`, `reply073`, `toast_ack074` | Real renderer placement, borrowed editor and drafts, per-person acknowledgement |
| `078`, `079`, `0710` | Custom window ownership, movement while minimized and animated viewport bounds |
| `080`, `082`, `084`, `favorites095` | Flat filters, contact-only favorites, counters, stale rows, click identity and migration of retired Favorites windows |
| `editmode099` | Optional integration, save, discard, movement, resize and registration |
| `item_protection090`, `item_badges091` | Per-copy native locks, foreign lock preservation, replacement slots and badge visibility |
| `sunder-tests/glassy`, `sunder-tests/resize` | Detached docking, pooled tabs, limits, held movement, scaled resizing and cleanup |
| `sunder_platform` | Migration, subscription arguments, feature registry, optional UI fallback, minimap clicks and drag |

The old Party and spacing chains each traversed `favorites095` back through `077`. At `077`, the history/reply branch and the preview/interaction branch initialized separate Lua states. The archive, bank, editor and appearance entries also reused earlier tests for setup. In settings, `settings094` executed the prefix of `global_appearance` up to a message printed on success. Avoid depending on a print string, script source replacement or unrelated feature state when extending these fixtures.

Assertion tracing also found four misleading checks. The toast inset guard read the retired `minimizedWhisperRows` field. The native picker test never seeded enough conversations. The compact people-list check ran before the people adapter existed. The Guild transition hook was removed before the first animation tick. These now have explicit preconditions or callback counts so a missing UI element cannot make the test pass. Assertions that intentionally reject forbidden operations only run when the forbidden operation occurs.

### Other entry points

| Path | Scope and limitations |
| --- | --- |
| `tests/regression/work/test_entry_points.py` | Added after the baseline. Resolves binding labels, opens launcher actions, checks Help destinations and the upgrade notice, verifies legacy and current links and rejects formatting debris in release notes |
| `tests/test_runner.py` | Static reachability, focused selection, output markers, nested failures and dry runs. An injected installed hash mismatch must restore both original folders |
| `tests/test_hillclimb.py` | Instruction budget, skill links, static prompt reminder, read-only log replay, score and review gates, retries, termination, malformed records and Windows text encoding |
| `tests/test_migration.py` | Independent database import, aliases and collisions, media remapping, profile transfers and asset resolution |
| `tests/test_workflow.py` | Temporary-target installation, preservation, rollback and deterministic clean and upgrade archives. Fixtures must avoid overwriting real deployment pointers or sibling builds |
| `tests/test_release.py` | Local preparation, release types, guards, version lookup and manifest checks using mocked network responses |
| `tests/test_simulator.py` | Launcher isolation, staging, structured error parsing, successful summaries with failing callbacks and explicit scenario execution errors. Runs without a simulator installation |
| `tests/simulator/suite/01_startup.lua`, `02_dungeon.lua` | Explicit simulator tests for startup, settings, synthetic dungeon combat and Party renderer selection. The slot regression checks the unsafe proposal before opening a normal transcript. Additional tests check binding labels, real dialog navigation, minimum width, resize and backing cleanup, the first page rendered, canceling and accepting a feature reset, Home navigation, search focus and lazy version history using a local addon link |
| `tests/simulator/suite/03_native_dock.lua` | Select Combat Log, hide it through settings and check the fallback to General, saved selection, indicators and filter visibility. A temporary simulated failure of the fallback triggered only this test |
| `tests/simulator/suite/04_native_input.lua` | Edit a synthetic draft, verify editor space and reopen it. Scroll through local sample lines, receive one more, check the alert and jump back to the newest line. Check pooled transcript wrapping and live General, Whispers, badge and name sizes, including the General label bounds |
| `tests/simulator/suite/05_home_navigation.lua` through `09_profile_drafts.lua` | Home navigation, Match size, the Ellesmere shortcut, Fishing key drafts and stale profile imports |
| `tests/simulator/` scenarios | `startup`, `dungeon`, `chat_opacity`, `auctions`, `stun_meters` and `whitelist` exercise isolated simulator state. `whitelist` checks invite suggestion prompts, advance advice, five successful resets and a named party cancellation after return. `inspect` provides diagnostics |
| Regression Lua fixtures | `Blizzard-ChatFrameUtil.lua`, `Blizzard-WhisperSend.lua` and `FontableFrameMixin.lua` supply native excerpts. `fishing_lures.lua` and `fishing_sets.lua` extend the Fishing assertions |

Confirm real key delivery, native protected behavior, account routing, combat restrictions, disposal barriers and visible geometry in Forever separately. A simulated click or successful load cannot establish those results.
