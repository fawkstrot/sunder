# Trade and Guild implementation plan

> **For agentic workers:** Use superpowers:subagent-driven-development with the Sunder hillclimb rules. The coordinator owns the evidence, commits, review decisions and delivery.

**Goal.** Read the market without a scrolling transcript and reach the right guildmate without losing a conversation.

**Architecture.** Extend the shared chat room shell with a slot-free Trade controller. Keep native channel receipt, the bounded session board and rendering separate. Extend the Guild drawer in place with real announcements, online favorites, responsive people views with one-shot reminders, changes since the last visit and context on member cards.

**Stack.** Forever Lua 5.1, existing WindowManager and Ace modules, synthetic regression fixtures and wow-ui-sim. The design below and the [interface review](../../INTERFACE_REVIEW.md) govern this change.

## Global constraints

- Work in `codex/guild-trade` from `3c77aed`. Paths for Modules and Components are relative to `addon/Sunder/Sunder/`. Test paths below are relative to `tests/regression/work/`. Use parent Sunder's .venv/Scripts/python.exe with tools/sunder.py test --focus and the root name without test_. The coordinator registers new roots, manifest resources and TradeChat in init.lua. Updated contracts must be agreed across consumers.
- Use shared title, member and message fonts, Sunder hover actions, scroll rails, compact selected indicators, bronze rule and bodyPadding. Check standalone and Ellesmere. No persistent per-frame updates, no private data in tests, no gameplay, no touching SavedVariables outside addon logic. Preserve actual editors, offsets, tab selection, minimized state, locks, routing and unread feedback. No changes to binds or chat subscriptions.
- Preserve names in full, including spaces and foreign realms. Check restricted values before any operation. Validate stale clicks against live membership/record identity. Never emit player-visible chat. No outbound addon communication. No trading or automatic contact. No officer notes, raw history upload or speculative unit prices.
- Write and reproduce the new failing behavior first. Run the applicable focused suite after implementation. Retain the red and green evidence with each brief. Coordinate shared fixes. Only the coordinator stages reviewed gains. A missing dependency during authoring cannot count as a passing test.

## Review focus

1. A sender alternates products or changes price. Older matches remain reachable and repeats do not displace just-read rows.
2. A moved or localized Trade channel follows its built-in ID. A blocked author, unsupported markup or uncertain receipt leaves normal message handling in charge.
3. Layout, hidden windows, combat or a recycled row must never redirect a reply or steal a draft.
4. A guild change or pending roster update invalidates previous member actions, return alerts and favorites.
5. An empty announcement and an inaccessible source require different treatment.

## Shared contracts

TradeChat (T) owns a lazy board via `T:GetBoard()`. `Core.Components.NewTradeBoard()` yields `:Observe(name,guid,raw,now) -> seller,post,kind` (kind "new", "distinct" or "repeat", nil on refusal), `:Rows(query,scope,itemID,now,showHidden)` (array of {seller,post}, one row per advertiser, newest first by first appearance), `:Seller(key,now)`, `:Prune(now)`, `:Remove(key)`, `:HasOffers(now)`, `:SetHidden(key,bool)`. Each seller has key, name, guid, posts (newest distinct first), hidden. Each post has id, raw, text (visible plain), display (safe markup), first, last, count, tags (sell, buy, service booleans), items (array of {id,link,label}). Use GetTime seconds, "all"/"buy"/"sell"/"service"/"other" scopes. `board.sellers` maps keys. No board data in saves.

T uses `Core.db.profile.tradeChat` (enabled and moveToTrade default true) and `Core.db.char.tradeChat` for window state. `T:IsTradeOpen()` covers floating, collapsed and docked. `T:LayoutTradeBoard()` creates/layouts under T.room.hubContent below the native-height title. `T:TradeBoardChanged(seller,post,kind)` schedules coalesced work, also accepts no arguments for invalidation. `T:FocusTradeSearch()` only on explicit input. `T:InitTradeChannel()` installs receipt hooks. `T:TradeChannelStatus()` returns "joined", "away" or "unknown". `T:Open(passive)` respects T.openInMain, `T:CloseRoom()` restores normal chat routing. Controller id `trade`, action icon `trade.tga`, settings page `trade`, feature `tradeChat`, command `/sunder trade`.

GuildChat (G) owns the existing room. Overview is infoTab "overview", directory "members". Member cards return to the prior tab via directoryAnchor. `G:ShowMemberCard(person)` revalidates a live record. GuildInfo calls `G:LayoutGuildIdentity(p,width,pad,inset,line,back)` when defined after placing Back to chat. Returns the next top inset, and `G:HideGuildIdentity(p)` hides optional decorations.

### Task 1: Trade data and matching

Files: Modules/TradeBoard.lua and test_trade_board.py.

- [x] Reproduce spam, price, quantity, intent, realm, variant, punctuation, Unicode and markup cases through trade_board. Assert A posts ore 100 times, B once, A posts cloth and repeats ore. Two sellers, A still leads with cloth, 101 ore sightings, both match ore.
- [x] Implement the shared model above. Keep 250 advertisers, eight distinct posts per person, individual 900-second lifetime. Preserve price, quantity and item variant distinctions. Normalize safe color, whitespace and case noise without treating link payloads as visible text. Allow multiple tags. Use bounded matching for common buying, selling and service phrasing. Keep unknowns. Validate link markup, refuse restricted input. Search literal visible text and full names, all terms independent of order, or exact linked item ID. No single high-volume sender may evict other people's offers.
- [x] Verify flood, stable ordering, expiry, aliases, collision safety, search against earlier posts, link integrity, hidden toggle, malformed input and actual retention bounds in trade_board.

### Task 2: Trade channel

Files: Modules/TradeChannel.lua and test_trade_channel.py.

- [x] Reproduce Trade on slot 7 and a non-Trade channel on slot 2. Test closed, failed, disabled, minimized, other windows, ignored, censored, reported and inaccessible events through trade_channel.
- [x] Implement InitTradeChannel, GetBoard and TradeChannelStatus. Use a single ChatFrameUtil or legacy filter for ChatFrame1, CHAT_MSG_CHANNEL arg7 static 2 only. No channel mutations or parallel raw listener. Accept accessible safe posts synchronously, prefill recent posts quietly while closed when enabled. Only suppress in ChatFrame1 after successful acceptance into a usable open board with moveToTrade enabled. Fail open on uncertainty. Respect earlier filters and Sunder blacklist. Avoid duplicate handling of the same delivery. Retire reported/ignored senders. Coalesce view invalidation and refresh dim shortcut when availability changes. No sender or text outside the bounded session board. Never label a zone unavailable without evidence.
- [x] Verify argument positions, privacy, lifecycle, error containment, no other chat effects and repeat counts in trade_channel.

### Task 3: Trade shell and access

Files: Components/RosterRoom.lua, RoomAccess.lua, WindowManager.lua, WindowSizing.lua, Modules/TradeChat.lua, UIManager.lua, EllesmereEditMode.lua, test_trade_room.py. Coordinate edits to related tests.

- [x] Reproduce missing slot-free Trade access in trade_room via guild_fixture. Guard all existing roster room behavior.
- [x] Factor the common hub creation and chrome out of RosterRoom for a slot-free controller. No duplicate chat-window implementation, roster, native slot, editor, receipt handler, unread pulse or chat focus. Register TradeChat and defaults plus feature with enabled, moveToTrade, open and collapse actions using shared methods. Use per-character saved geometry. Keep cold menu access, closed shortcut only with recent offers, selected/minimized tab even when empty, Pop out, floating state, restore, lock, opacity, sizing, collapse, search and Edit UI. Route active search to FocusTradeSearch. Honor last explicit intent in combat, hide when disabled, never auto-open before chosen. Call InitTradeChannel on enable. Accommodate view/filter methods from other tasks without taking their ownership.
- [x] Verify trade_room plus guild_chat, party_chat, favorites095, chat_spacing097, edit_registration0910 and chat_window_opacity. Test cold, held drafts, no receiver, closed, minimize, pop out, narrow and hidden states.

### Task 4: Trade board presentation

Files: Modules/TradeView.lua and test_trade_view.py. Use T and shared methods above.

- [x] Reproduce the missing Trade surface with real UI fixtures in trade_view. Include offer churn during a held press.
- [x] Create a compact usable board in LayoutTradeBoard. One search strip with scope choice, no sidebar. One stable two-line row per seller. Display the actual matching pitch with seller, age, sightings and distinct post count when relevant. Category shortcuts/filter, free-text search, pasted linked item and a direct way to compare the same linked item across sellers. Keep raw amounts visible in context. Show a seller's complete recent posts in place with validated native links, copyable web links, explicit Whisper, Hide for session with a route to restore, Back restoring exact filters and scroll. No auto-send. Use shared typography and rails. Retain anchor when paused over results, reading back or viewing detail. Offer a compact new-post cue for buffered additions. Expiry must not redirect clicks. Provide truthful empty/away states and no idle hidden drivers. Expose at least four complete rows at 560 × 245 and eight at 680 × 430 at default fonts with active results. Ensure controls remain operable at narrow widths.
- [x] Verify trade_view against tools, search, sticky position, display reflow, expiry, long and malformed ads, recycling, clipping and incoming floods. Keep UI code separate from model and native event filtering.

### Task 5: Guild Overview and directory

Files: Modules/GuildDashboard.lua, test_guild_overview.py. Coordinate updates to existing assertions with coordinator.

- [x] Reproduce ignored C_GuildInfo.GetInfoText, missing favorites, short and misleading narrow layouts through guild_overview. Keep validated links, public note privacy, search and sorted index costs.
- [x] Implement LayoutGuildIdentity/HideGuildIdentity using real native guild tabard when available and room permits. Never fabricate heraldry. Keep guild name, rank, green count and Back. Lead Overview with full MOTD, bronze divider and click-through online favorites in compact class colors with zone and a route to all favorites. Avoid empty sections and incorrect absent-data claims. Retrieve real guild information from GetInfoText with valid legacy fallback. Replace blocky count tiles with a compact interactive roster summary. Preserve class/zone drill-downs.
- [x] Make Members compact and responsive with visible search and meaningful filters. Align value and header anchors. Stacked rows on narrow views need identity, level/class and location or Offline, no misaligned headers. Keep sorting available, clarify direction, maintain offsets and clickable actions. Use quiet separators, no heavy fills. At 560 × 245 show at least three complete member rows at 13. Verify large type at 348 and full behavior with guild_overview, guild_chat.

### Task 6: Guild member cards, local return alerts and caption

Files: Modules/GuildChat.lua, GuildInfo.lua, GuildCaption.lua, test_guild_return.py. Preserve the existing full-width and narrow overlay rules.

- [x] Reproduce stale and missing offline controls, hidden-room return and lost card anchors through guild_return.
- [x] Keep book close to the measured guild name, two-line MOTD and bronze rule. Coordinate the drawer title and cleanup calls with Task 5. Return a card opened from Overview or Members to that exact origin including scroll and member offset. The card should fit identity, status, zone when relevant, rank and public note in useful reading order. Prevent action and resize-grip conflicts. Preserve real profile settings.
- [x] Offer a one-shot cancellable session reminder from a confirmed Offline member card. Track only explicit requests by guild and exact character. Notify locally once when the same identity is verified Online, including while the room is closed. Use roster events with bounded work and no repeated hidden full UI scans. Invalidate on change, confirmed departure, logout or disable. Never fire on startup, uncertain data or recycled records.
- [x] Verify guild_return, guild_chat, party_chat and cost fixtures including stale native slot clicks and an uncertain roster.

### Task 7: Entry points and shared settings

Files: Features.lua, Modules/Config.lua, Modules/ConfigChatPages.lua, Modules/ConfigSupportPages.lua, Modules/Minimap.lua, Modules/WindowInspector.lua as needed, and test_trade_entry.py. Coordinator owns init.lua, translations, tests outside this list and TOC.

- [x] Reproduce inaccessible Trade action and missing route in trade_entry.
- [x] Integrate the tradeChat feature under Chat > Trade, /sunder trade and the minimap room list. Use the same entry owner as other rooms, settings navigation and searchable command list. Place a compact accessible shortcut on Home without breaking its alignment. Coordinate TradeChat:Open and RoomGeometry with Task 3. Do not duplicate a separate Ellesmere panel. Guard active, disabled and stale choices. Retain existing explicit aliases.
- [x] Verify trade_entry, settings094 and entry_points, reporting exact conflicts with previous counts to coordinator.

### Task 8: Guild changes since the last visit

Files: Modules/GuildVisits.lua and test_guild_visits.py. Task 6 supplies G.completeRoster and calls G:EndGuildVisit(changedGuild) upon drawer dismissal, 5 consumes G:ObserveGuildVisit() on visible Overview. Coordinate fixes with those owners, no edits to their files.

- [x] Reproduce the absence of visit-specific activity, an interrupted scan and an old roster reused after a temporary guild change in guild_visits.
- [x] Implement G:ObserveGuildVisit() returning an array of {person=liveRosterMember,label=short summary} from a complete roster comparison scoped to the current character and guild. Keep only the latest small snapshot of full names, levels and ranks in SavedVariables. No notes, online data, log, message history or new tracking. Keep first visit quiet. Show newly observed members, real rank promotions, and newly crossed ten-level milestones on later visits. Use honest wording and do not infer departures or exact event times. Avoid false promotions when a rank order or label changed globally. Count a visible visit once, preserving its changes through reflow and navigation. Never advance the saved baseline from hidden, canceled, partial, duplicate or restricted roster data. Retire the active comparison on EndGuildVisit. Keep work bounded for 1,000+ members. Avoid doing a scan on each layout.
- [x] Verify guild_visits including persistent round trip, invalid payloads, offline membership, churn, known guild change and mid-scan cancellation, rank and level edges, scope and save shape.

### Task 9: Recent activity on Guild member cards

Files: Modules/GuildActivity.lua and test_guild_activity.py. Task 6 invokes G:AddMemberActivity(person,section) where section(title,plaintext) renders escaped data into the scrolling card body. Coordinate interface with Task 6.

- [x] Reproduce missing Guild and Trade context with a same-name stranger, disabled history and an expired ad through guild_activity.
- [x] Read bounded recent attributed incoming messages from existing GUILD-only sources for the current guild, plus matching visible unexpired Trade posts. No new message persistence, broad scans, input, fake data or API requests. Reuse trusted sender metadata only, handle full names with spaces, preserve explicit foreign realms, never rely on a name in message text. Respect recall disabled/hidden posters, stale records and protected content. Show a few recent readable plain-text excerpts in source order with age when available. Favor useful short phrasing. Keep scroll and actions intact. Supply G:ResetMemberActivity() if using session caches. Revalidate when new events or closed/reopened cards change the context. No per-frame monitoring.
- [x] Test guild_activity against real existing fixture history shapes, new arrivals, mismatches, privacy failures, no records, expired/disabled/hidden Trade and recycled identities.

### Task 10: Integration and feature verification

Coordinator owns the shared manifest, tests/registry, original trade glyph, compatibility, simulator checks, documentation, log, commits and delivery.

- [x] Check fixtures for the real parser, private capture and integration. Test changes against the baseline. Use an original readable 12-unit market glyph. Verify routes through the common shell in both styles. Audit the full cross-feature workflows, combining invalid and real user-shaped cases.
- [x] Validate both integrated features together before the final pass. Review the working design against original simulator views.
- [x] Reproduce independent review findings. Retain only numeric post identifiers when a view sleeps, return across toolbar changes, protect typed pipes, keep the rank visible and separate missing guild data from confirmed changes. Recheck restricted sender evidence.

### Task 10 follow-up · Filtering and readable excerpts

The third independent review found an escaped-pipe phrase which was hidden on Trade and visible on a Guild card. Earlier fixes had only covered Trade intake. Reconsider the whole path from the user's typed message through filtering, conversion and rendering. Preserve the same 26 cases and all earlier counterexamples.

- [x] Reproduce through the closed Guild writer, native and saved searches and copy. Include a typed pipe followed by a markup token, genuine named item colors and real protected values.
- [x] Give TextProcessing one decoder for user text and filter comparison. Test the original message before unescaping it for display. Keep links readable, literal pipes inert and previous protected-text handling. Recheck open readers after phrase changes. Keep saved messages intact.
- [x] Compare the same large and small views, both styles, with known expected excerpts. Rerun the whole feature gate and have a fresh reviewer challenge the result.

### Task 11: Whole-interface QA, consistency and delivery

The coordinator initiates a fresh pass after both features work together. Cover **all Sunder systems**. Inspect Home, settings navigation, every Chat page and every room, Combat Log, notifications, history/search/copy, context menus, minimap, Edit UI, Item Protection, Fishing, Nameplates, Auctions, Stun Meters, Whitelist including Group Access, Profiles and Help & about including practice. Include standalone and Ellesmere, compact and large type, end-to-end task flows and user preference compatibility. Evaluate the actual feature surfaces as well as their options. Document a review matrix with fixes and observable evidence. Separate simulator limitations from defects. Do not require game input or touch live accounts. Check fonts under hover, focus, alignment, list boundaries, affordances, copy, state restoration, clipping, hot-path work and accessibility of repeated tasks. Exercise cross-room journeys and reject styling differences without a functional reason. Address reproducible defects at the shared owner, add targeted coverage and repeat visual inspection of any changed views. Keep previous preferences intact. Require independent design and engineering review of the integrated result before installation.

- [ ] Update durable guides, commands, Unreleased, testing, dated context and implementation evidence. Review simulator captures at normal and stress sizes in both styles. Preserve baseline diagnostics. Verify hashes of the frozen working tree, full suite, isolated simulator named tests, smoke scenarios, package inventories and dry run. Independently review the complete change including untracked files. Retain only verified improvements.
- [ ] Install the approved candidate locally with the standard backed-up installer. Check prior and installed file hashes. Do not merge, publish, interact with the live client or claim a live test.
