# Guild reading and unread titles

The player chose the bronze rule, an open book beside the guild name, a green presence count, full-width Guild info and a repeating gold unread cue. Work on `codex/guild-and-unread` from installed base `6d4c4ef`. Retain existing role settings, windows, room controls, stored history and keyboard behavior. Keep deployment local to Forever.

## Acceptance cases

1. Open Guild info from an unboxed gold book with a tooltip in either room placement. Retain the castle on the tab and use a thin bronze rule.
2. Use the message role for a zero-to-two-line announcement. Offer More only for overflow.
3. Show a green light and online count. Give both Online and Offline totals on hover, independently of filters.
4. Replace both columns with Overview and Members. Keep the room dimensions, stored roster width, draft, roster search and scroll position.
5. Put the full announcement and guild information first. Escape player markup and allow only validated addresses to open the selected-address copy field. Follow with online totals, classes and locations.
6. Follow title, message and member settings on the respective labels. Hover, press and selection must keep the font stable.
7. Use a single directory search with direct presence choices, Favorites and My zone. Include class, zone, rank and enabled public notes. Never read officer notes or act on stale members.
8. Return from a card to the same member and offset after a roster reorder. Preserve filters and sort.
9. Avoid rebuilding identity, sorting and checking zones on ordinary search. Exercise 1,000 synthetic members.
10. Count incoming messages while Guild info covers the transcript. Show the number on Back to chat and acknowledge only when the conversation is visible.
11. Keep scrollback when already reading older messages. Otherwise return to latest with First new available. Check repeats, eviction, hidden batches and reused history identifiers.
12. Pulse visible unread titles and count glows together in Normal motion beyond the old two-second cutoff. Never fade the digits.
13. Stop on read, transfer, hide, disable and reuse. Keep Reduced and Off steady. Preserve finite person-row arrival cues.

## Integration and delivery

Check [the native and addon comparisons](../../INTERFACE_REVIEW.md#guild-reading-and-unread-titles). Exercise each owner in the [regression suite](../../TESTING.md#guild-reading-and-unread-tabs) and [simulator](../../SIMULATOR.md#current-validation), inspect standalone and Ellesmere captures and compare both package inventories. Freeze the complete diff for independent review. Record the decision in the [run log](../../../HILLCLIMB_LOG.md). After acceptance, deploy through the backed-up local installer, verify both trees and record the result separately from live gameplay.
