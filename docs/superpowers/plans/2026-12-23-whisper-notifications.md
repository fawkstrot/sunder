# Whisper notification rows and unread light

**Goal** — Carry the chat window’s typography and frame into the notification stack. The player chose one inline sender and message with one optional wrap. Resolve the missing character favorite on a Battle.net delivery. Make the two arrival pulses faster and easier to see.

**Base** — `codex/whisper-notifications` from installed worktree `0e906a4`. Keep recipient, account, saved favorites, conversation identities, histories, controls and existing display preferences. No new settings, bindings, remote delivery or game input.

## Ten acceptance cases

1. Use effective chat text and font for both parts of the row, independent of the old tab size. Refresh a visible pooled row on font changes, including changes of face at the same size. Keep practice consistent.
2. Show sender and message together. Fit one line for a short message and a maximum of two for a long one. Use shared body padding. Keep the filled star, name, snippet, hover, rail and dismiss action legible with varied fonts, widths and padding.
3. Match the room frame, neutral or bronze, and body appearance. Use one compact stack without per-message boxes. Retain the existing queue cap, scrolling, paging, above/below placement and stale-click protection as heights change.
4. A Battle.net notification for the same verified favorite character shows the filled star just like a character whisper. An explicit account star still works. Keep the displayed star current when the favorite changes.
5. Bind this comparison to the receipt, including character, project, realm and account evidence. Reject ambiguous, conflicting, private and unrelated identities. Do not transfer a star to an alt through a later presence change. Keep Battle.net replies, saved favorites and conversation data independent.
6. Show a stronger gold rise on new unread arrivals in the shared owner. The first peak must be visibly brighter and earlier than the old 0.95 seconds and 0.48 opacity. Keep two swells, a softer second peak and a steady resting state. Complete the pair in under 2.5 seconds.
7. Confirm the faster treatment in the tab beside General and check the actual peaks, digit and button stability, burst reuse, Reduced and Off. Preserve cancel on read, hide or reuse. No false pulses from refresh, transfer or replay.

The user added Whispers tab typography and a related font audit during the same pass, before the first candidate.

8. All, Unread, Favorites and their counter use one title size and face on matched windows. Give text and the count priority over decoration when narrow. Keep the three equal targets and bottom rule.
9. Conversation tabs and their counts follow titles in floating, inline and main chat views. Names in list mode and the conversation picker retain the member override. Preserve explicit custom settings and test pooled reuse, practice and hover.
10. Keep font face and size stable across normal, hovered, held, disabled and selected button states. Audit native, adjacent room and related filter controls with intentionally different legacy, title and member sizes. Correct mismatched overflow entries without changing native routing or layout ownership.

## Validation

- [x] Reproduce the baseline in focused tests. Trace the notification paths, receiver verification and shared animation. Compare Forever and maintained addon implementations.
- [x] Implement and check the ten cases in the shared owners. Check both simulator styles with synthetic identities, short and wrapped rows, a stack and the visible unread counter. Run focused and full tests, package both ZIPs and verify the target.
- [ ] Obtain independent review and verify the committed candidate. Back up and install locally on Forever. Record automated, simulator, deployment and pending in-game evidence separately.
