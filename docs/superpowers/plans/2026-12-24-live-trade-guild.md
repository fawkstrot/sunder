# Live Trade and Guild navigation implementation plan

> Use Superpowers subagent-driven development under Sunder hillclimb. The coordinator alone records trials, approves integration and commits verified gains.

**Goal.** Let players see new offers immediately and understand who is online and where from the first Guild overview screen.

**Architecture.** Retain TradeBoard as the in-memory store, TradeChannel as the only channel filter and TradeView as the view owner. GuildChat and RosterRoom continue to own live state and placement. Extract new policies behind small APIs. Keep frame geometry and motion on the existing shared owners.

**Tech stack.** Lua 5.1 on Forever, Ace modules, Sunder simulator and Python regression harness.

**Spec.** [Approved behavior and constraints](../specs/2026-12-24-live-trade-guild.md). The player picked online proportions with headcounts in a location, plus single-item watch stars directly on rows.

## Global constraints

Base 5393793. First review on codex/guild-trade-live. Continue the same measured run on codex/guild-trade-ready from that clean base with the first trial preserved for comparison. Modules and Components below are under addon/Sunder/Sunder. Regression names are tests/regression/work/test_NAME.py. Use the root virtual environment with tools/sunder.py test --focus NAME. Protect live state, exact identity and full names. Never send, invite or select on arrival. Never persist board contents, guild presence or officer data. Keep native input, motion preference, idle behavior, current settings and shared controls. No new window geometry. Use synthetic data. No master or remote changes.

## Review focus

- A regional channel label is insufficient evidence of Trade. Validate color and link variants, unsupported syntax and different channels occupying slot 2.
- Moving a row beneath a held button or a menu must never act on a replacement identity or post.
- A filter or return can expose historic offers. Only fresh receipts animate. Preserve a partially visible row above expiry or reflow.
- Missing, changing and partial rosters must not clear changes, suggest membership across guilds or mislead a player with a stale crest.
- Large type in the shortest room must leave actions and content usable. Check changed interfaces for clipped text, obscured scroll rails, jumps, duplicate navigation and motion that continues after hide.

## Execution

### 1. Safely retain supported regional listings

- [x] Reproduce the unsupported valid item forms through TradeChannel.lua and TradeBoard.lua. Extend trade_board and trade_channel with colored bag sales, real zone ID versus local channel index, incomplete metadata, unsupported markup, censorship, ignore and blacklist cases.
- [x] Preserve Observe(name,guid,raw,now) and the event filter contract. Accept confirmed item fields and keep rejected input in General. Check unique, repeated and changed terms. Run both focused roots and the combined simulator filter.

### 2. Live results, item watching and contacts

- [x] Pin the former buffer, duplicate-seller Compare, appearance and guarded-click behavior in trade_view and tests/simulator/suite/15_trade_board.lua. Include motion phases and cancellation, search, detail, expiry and pressed or recycled rows.
- [x] Separate session policy into TradeTools.lua. T:IsWatchedItem(id), T:ToggleWatchedItem(id), T:TradeItemMatches(post), T:IsGuildSeller(seller), T:GuildOfferCount(), T:OpenGuildOffers(), T:TradeAgeLimit(), T:ToggleTradeAge() and T:TradeSenderColor(seller) supply exact data to TradeView and Guild. Test policies in trade_tools. Persist only item IDs on the local character.
- [x] Refactor TradeView.lua to anchor on numerical post IDs, show freshest rows automatically, keep the existing timer batch and reuse visible frames. Wire actions, individual linked items, source and return guards, counts and clear filters. Integrate menu and dimmer shortcuts in WindowManager.lua and RoomAccess.lua. Verify trade_view, trade_room and trade_entry, including narrow inputs.

### 3. Guild room and summary

- [x] Use guild_chat and guild_overview to demonstrate missing persistent navigation and inaccessible stats. Cover guild and member views, unread readback, chart drill-down in either order and clear, draft and card returns.
- [x] GuildCaption.lua, GuildInfo.lua, RosterRoom.lua and GuildChat.lua provide a persistent strip without the book. Guard full-width drawer geometry, stale identity and membership changes. GuildNavigation.lua owns the four tabs. GuildDashboard.lua owns linked summaries and the level filter. Preserve details and compact caption. Update tests/simulator/suite/14_guild_information.lua.
- [x] Extend GuildVisits.lua with non-consuming change detection. Update guild_visits and guild_activity for an incomplete roster, Activity visibility, exact membership, inherited changes, ignored sellers and old watches. Show totals from the current guild only. Recheck guild_return and party_chat.

### 4. Follow-up requested during the live-board experiment

- [x] Reproduce a reply displacing an offer. In TradeBoard classify intent at intake, prefer a matching offer per person, and sort other messages below the offers without dropping them. Reuse the decision in TradeView, TradeTools, TradeGuild and GuildActivity. Test mixed senders, chatter-only players, changing age, Other, retained detail, exact item comparison, quiet alerts and the guild shortcut. Inspect a mixed board in both styles. This adds a hard regression check to the existing target.

### 5. Room lifetime follow-up

- [x] Verify that enabled Guild during membership and primary Whispers can return to General as live tabs. Use WindowManager for the command policy and RoomAccess for the tab state. Check both floating and main menus, width overflow, disabled features, leaving a guild, native teardown, restoring a closed profile and the empty Whispers rule. Preserve actual close for custom groups, conversations, practice and Trade.
- [x] Test losing the Party or Raid tab preference on Close. Preserve that preference independently of the current group, respect explicit Close through reload and ordinary roster events, then use the last placement on a new automatic join. Keep active tabs bright with icons, grouped manual shortcuts bright without an icon, inactive states quieter and hover, selection, unread and geometry intact. Verify a solo start, partial roster, native loss, manual mode and deferred combat. Inspect both host styles.
- [x] Include these checks as additional gates before accepting the original 20 points. Keep one local install after final independent review.

### 6. Review and local delivery

- [ ] Check docs, release notes, interface evidence, regression map, agent invariants and dated context. Use the Sunder log and retain failing evidence. Verify all 45 original groups plus new tests, named simulator suite and relevant additional checks. Test standalone and Ellesmere at ordinary, narrow and oversized settings. Personally open actual before and after screenshots for both hosts and review intermediate motion and hover. Require independent review on the frozen diff and images. Correct confirmed findings and repeat.
- [ ] Package and verify both ZIP inventories. Dry-run the backed-up Forever installer. Check conflicts, then deploy validated sources and independently compare installed files and backup. Preserve SavedVariables. Distinguish local automated evidence from live observation.
