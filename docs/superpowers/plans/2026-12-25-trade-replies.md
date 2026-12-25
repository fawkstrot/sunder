# Trade replies and window opacity implementation plan

Use Superpowers subagent-driven development with the Sunder coordinator's combined review gate.

**Goal** — Click an offer to reach the character's own Whispers conversation. Keep the exact offer at hand. Make idle and combat opacity changes quick and smooth.

**Design** — The chosen pinned offer is one line above the transcript, with a small shop mark beside the seller. Dismissing the line leaves the mark to restore it. A separate post count reveals the seller's other listings within Trade. No messages, saved labels, auto-filled offers or extra chat rooms. Respect the current room, draft, focus, readback and exact character identity. Preserve Compare, linked items, watches, guild features and the player menu. Whole-window fades have one owner, keep glyphs at native size and respect Normal, Reduced and Off. The selected treatment C expands a gold highlight along the existing header divider during a normal wake. Set the product idle default and the user's current profile to 85%, keeping unrelated overrides.

**Architecture** — Lua 5.1 and the Forever native chat frames. Trade owns live offers. Whispers owns the recipient, layout and reply editor. WindowManager owns opacity. Use the actual renderer, pooled controls, regression fixtures and private Forever simulator. See the [Trade guide](../../TRADE.md) and [window guide](../../WINDOW_MANAGEMENT.md).

## Global constraints

One combined change in the existing isolated checkout at `fddfb94`. No global chat hooks or game input. Revalidate identity, ownership, profile, combat and live post at invocation and after deferred work. No new timers per message, permanent update loops, or persisted offer text. Only the coordinator stages, records a decision, commits or installs. No publication.

## Review focus

- A held click must never address a different player, including after a native slot is recycled.
- A second price from the same player must leave the first clicked post unchanged until explicitly selected.
- Closing, ignoring, hiding or expiring a seller must not leave stale content attached to another conversation.
- Short windows, tall type, scrolled views and open editors must keep the latest reply readable.
- Hover during a combat transition must reverse smoothly without a flash or changing input ownership.

## Source checks

The local Forever mirror is 1.60.1.70959, commit `3d8abb1`. The community mirror's [Forever source](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L814) reports 1.60.1.71619. Both have the temporary-window helper with a separate selection argument. Confirm the returned WHISPER recipient before attaching anything. [SimpleFrame](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L1081) exposes alpha and [FrameUtil](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXMLBase/FrameUtil.lua#L314) demonstrates finite fade updates. Installed EllesmereUIChat 10.2.3 uses separate target and applied values in EUI_Chat_Visibility.lua and observes whisper events in EUI_Chat_Init.lua. Keep the existing Sunder opacity and character routing owners, test interruptions and do not copy external code. None of these sources confirms live behavior.

### Task 1 — Trade board

- [x] In `tests/regression/work/test_trade_view.py` and affected Trade board fixtures, reproduce the row detour. Assert that a primary row click calls `T:WhisperTradeSeller(seller,post)` once and the count never calls it.
- [x] In `Modules/TradeView.lua` make the count an inline expansion control. Include access for one post, narrow results and self posts. Preserve links and item actions. Keep the list, filters and scroll intact, with stale and held presses rejected. Include original seller menu access and combat feedback.
- [x] Run the Trade roots with both current and older offers, expansion, reuse, Compare and return.

### Task 2 — Exact recipient and context

- [x] Extend `test_trade_actions.py` and targeted whisper tests with a failing check for a stale recipient, delayed creation and two prices.
- [x] In `Modules/TradeActions.lua`, `TradeChannel.lua` and `WhisperUnified.lua` reuse the verified character conversation, including grouped, detached and new native targets. Keep unrelated contacts, drafts and editor focus safe. Bind only after successful selection.
- [x] Expose `T:TradeOfferFor(frame)` returning seller, post and collapsed flag for the current profile and valid visible seller, `T:ToggleTradeOffer(frame,post)` and `T:ReturnToTrade(frame,post)`. On change call `W:RefreshTradeOffer(frame)` when available. Clear obsolete associations even while the board is parked. Test expiry, hiding, ignore, replacement, reset and ordinary right-click.

### Task 3 — Pinned presentation

- [x] Exercise an actual native conversation and failing pinned-strip geometry in the simulator and renderer fixtures. Include filters, docked, detached and compact views.
- [x] Add `Modules/WhisperTrade.lua` and integrate with the Whispers layout, people list and shared renderer. Show a gold shop mark, the clicked terms with age when it fits, and a collapse action. Keep a way back on compact, alternate and detached presentations. Reserve space outside messages, scroll rail and editor without changing saved dimensions. Test selected, collapsed, switched and restored states.
- [x] Inspect matched standalone and Ellesmere captures with synthetic data, including hover and long wording. Correct any clipping or ambiguity and compare again.

### Task 4 — Shared opacity

- [x] Reproduce immediate jumps and the old idle default in `test_chat_window_opacity.py` and `tests/simulator/chat_opacity.lua`. Add timing, reversal, cancellation, ownership and idle cleanup checks.
- [x] Update `init.lua`, `Modules/ConfigChatPages.lua`, and the opacity section of `Components/WindowManager.lua`. Target idle 85%, retain 5% combat and 100% normal. Ease over 120 ms on wake, 180 ms on idle and 140 ms entering combat. Respect chat motion and existing exemptions, with no geometry changes. Verify transitions, including rapid changes and profile changes.
- [x] Update the existing profile separately from release defaults, with individual backup and no unrelated saved changes.

### Follow-up from integrated review

- [x] Reproduce a seller hidden behind Trade in General, a clipped native tab and a folded detached conversation. Restore only the chosen recipient through the existing window controls. Test both fold directions and a previously selected recipient.
- [x] Protect the active input and retained drafts. A focused search can report focus locally when the global query returns nothing. Name the recipient without a keyboard instruction in the empty state. Verify the hint after a subsequent input change.

### Task 5 — Combined validation and delivery

1. Review guidance, commands, invariant changes, context and Unreleased notes. Run 18 focused roots and full CLI tests twice, plus the isolated Forever simulator. Freeze evidence and require independent visual and whole-change review. Resolve findings through the hillclimb loop.
2. Commit the verified gain. Fast-forward clean local master. Compare both ZIPs to source, run dry-run and backed-up deploy, verify installed hashes, record the commit and separate live observations.

The final review outcome belongs in the [hillclimb log](../../../HILLCLIMB_LOG.md). The main checkout’s local Forever record identifies the exact installed commit, ZIP hashes and backup after delivery. Live observations are separate.
