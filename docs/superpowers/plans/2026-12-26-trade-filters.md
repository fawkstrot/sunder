# Trade filters and freshness

**Goal** — Find the right offer in Selling or Buying even when sellers decorate their ads. Give a player returning from combat 30 seconds to spot a new offer or changed terms without 30 seconds of animation.

## Starting point and constraints

Start on the isolated codex/overnight checkout at fb54115. Keep the existing native delivery checks, accepted content, identities, retention, Watch and Compare semantics, search constraints and seller actions. Do not use real messages or SavedVariables. Keep direction separate from eligibility for Trade and from whether General shows a message.

The old board gave one result per direction for five synthetic offers on each side. All held the other posts with prices. Bracket replacement discarded real action markers, quantities became part of the verb and decorative symbols stuck to the next word. Plain WTS and WTB and the original filter clicks worked. The old edge and label shared a three-second lifetime.

## Implementation

1. Test failing formats and noise controls in `test_trade_board.py`. Exercise receipt through the Blizzard registry and real filter buttons in `15_trade_board.lua`, including two people offering and buying different things. Verify the selected post, not just its seller.
2. Normalize the intent copy in `TradeBoard.lua` only. Protect links, destinations and ordinary labels. Keep ambiguous prices and barter visible in All. Check a narrow toolbar, active search, a newer message hiding an older offer in All, and direction-specific empty results.
3. Test first receipt, changed terms, 29 and 30 seconds, repeats, bursts, scroll, hide, pooled rows and all motion modes in the Trade arrival and view fixtures. Use `TradeArrival.lua` for freshness, short motion and cancellation. Bind the remaining interval from `TradeView.lua`. Never reanimate a filtered row or reschedule the deadline from a repeat.
4. Measure the eight cases in the run log. Repeat focused and full checks. Run the Forever suite. The coordinator and an independent reviewer inspect actual captures in both styles with the same data, including compact type, new, settled, expired and filtered states. Check that the action stays clear, the highlight does not cover text and older results stay readable.
5. Reconcile the guides, freeze and independently review the entire change. Only the coordinator commits a verified gain, advances clean local master, packages, backs up, installs on Forever and verifies installed hashes. No publication.

## Sources and decisions

- The local Forever mirror at 3d8abb1 (1.60.1.70959) predates the [Forever branch reference](https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/version.txt) observed at 1.60.1.71619. [ChatFrameOverrides](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua) and [ChatFrameFilters](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameFilters.lua) pass the incoming event through the filter registry. Exercise it with synthetic privacy verdicts. Do not change native subscriptions.
- [Forever timer API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/UITimerDocumentation.lua) provides a cancelable timer. Blizzard's shared RingedFrameTemplate uses a one-shot flash timer. EllesmereUIChat 10.2.3, `EUI_Chat_Init.lua`, cancels delayed fades on state changes. Apply that lifecycle to visible rows, with a fixed deadline from the offer's first receipt. Check cancellation and stale callbacks. No third-party code, assets or dependencies added. These are source references, not live verification.
