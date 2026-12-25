# Guild Chat room

Open **Chat → Guild** to enable the room, open it or adjust the roster and collapse direction. Looking at the page does not open a room. `/sunder guild` and Ctrl-clicking the minimap button use the same action. If the proposed chat slot belongs to General or Combat Log, Sunder stops before the client changes its filters.

Pressing Enter with Guild Chat selected starts in Guild every time, including after using another channel. The editor keeps its draft. Use the slash shortcut to open General for commands.

## The room

On Forever, Guild can restore even when the game returns an empty realm name. If you left Guild selected, look for the castle, member list and **Pop out room** in General. Your existing Guild history stays with that character and guild.

The room owns one native chat slot named Guild Chat and receives GUILD messages there. If a saved room loses its Guild subscription, Sunder repairs it on open and after native chat settings refresh. While the room is open, including when minimized, General hides duplicate Guild messages only while the room's receiver is ready. General keeps its saved subscriptions and resumes displaying Guild messages when the room is disabled or cannot receive them. Other windows keep their own filters and delivery. Native rendering, hyperlinks, commands and sending remain in charge. Creating a new slot or attaching protected geometry waits for combat to finish. An existing unprotected room can open during combat.

Floating Guild Chat uses the same header controls as Whispers. When you select Guild beside General, the main window supplies the header and its menu includes Guild actions. In a floating window, drag the title or an empty part of the title bar. The header offers the roster, window menu, collapse and Minimize to General. Use **Chat**, **Overview**, **Members** and **Activity** in both floating and docked Guild Chat. Use the window menu for settings. **Arrange window** contains minimize, directional collapse and maximize or restore size. Collapse uses WindowManager's shared cancelable geometric clip and preserves the expanded geometry. The shared corner resize handle is available outside global edit mode. A window lock prevents both movement and resizing, including maximize. The room is hard-clamped to screen. Ellesmere Edit UI registers this actual room root once, with size/position save/discard, minimized-state restoration and a Guild Chat settings link. The hidden native slot is excluded from duplicate movers. Shared fonts, accent, horizontal background fades and the 8 px body inset apply. Header metrics remain separate. One continuous body surface spans the message and roster columns.

Use the minus button to put Guild on a live tab beside General. Click **Guild** to return or **Pop out room** to restore the floating window. Guild has no X or **Close room** command during membership. A previously closed Guild window with a valid saved chat slot returns as a minimized tab once membership is available. If Guild was selected, it returns to the main window with its castle, four tabs and member list. Sunder respects the member list and title icon settings. A tab you choose while Guild loads stays selected. Leaving the guild removes it. A short delay reading the guild name keeps the current chat and your place. A profile with Guild disabled hides the room, just like turning the setting off. **Collapse upward** and **Collapse downward** keep the header interactive. After maximizing, choose **Restore window size** to return to the previous dimensions. Room position, expanded size, minimized/maximized status and restore geometry are stored per character. The native tab is parked out of the visible dock. If the managed source is externally docked, layout returns it to the room. Keep the managed slot and its name reserved for Guild Chat. When a saved mapping exists, Sunder verifies the slot name and subscriptions. After a rename or lost mapping, recovery requires a single open Guild-only slot. A custom channel, another message group or an ambiguous match prevents takeover. Delayed chat settings can identify an existing slot after the first restore attempt.

## A living roster

- Compact two-line rows show class-colored full names with smaller muted level/class details. Rank and optional public notes appear in the selected member card and tooltip, not a taller default row. Shared person-row metrics, separators, idle backgrounds and right-side pin/star controls match Whispers and Party.
- Sort priority is pinned favorites, favorites, pinned, then the configured stable rank/name order. Favorites are shared per character across real contact views; Guild pins are current-guild/per-character scoped. The green dot beside **Members** marks the online count. Hover for **Online** and **Offline** totals across the whole guild, even when you filter the list.
- A thin bronze line separates the guild name and message of the day from chat. The name uses your title font with a warm accent and two extra points up to size 18. The guild tabard appears beside it when available and drops away before it would shorten the name. The announcement uses your message font and member names use your member font. Change them under **Chat → Appearance**.
- Hover over a member, an Overview total, a chart bar, a location or an Activity shortcut to see its action. The text brightens in place. Class and presence colors keep their meaning. Disabled actions stay dim.
- Search matches names, classes, zones, ranks and visible public notes. Enter leaves search and Escape clears it. Offline inclusion is optional and never changes the native guild roster's global preference.
- Select a member to open their card. Opening a card never contacts anyone. Sunder cancels a held row, pin or favorite click if the roster replaces that character before release. Double-click or choose Whisper to open a conversation without sending. Both clicks must be on the same member. Inspect checks the nearby unit against the member’s GUID when available. Invite and other actions check the current identity when clicked.
- Outside combat, unlock Guild and drag the [divider beside the expanded roster](WINDOW_MANAGEMENT.md#resize-a-people-list). Guild remembers separate roster widths in the main window and its floating window.
- Short windows compact the roster. Choose **Show members** to make room for it. Clicking the member count on a collapsed header restores the room and reveals the roster.

Officer notes are discarded at the API boundary and never stored. The live roster and public notes stay in memory for the session. Activity saves a limited [roster snapshot](#since-your-last-visit). No automatic roster editing, invitations, inspect requests or messages occur.

## Guild information and member cards

Use the tabs to switch views. Guild Chat keeps receiving messages and holds your draft while you read.

### Overview

Click **Online**, **Offline** or **Members** at the top of Overview to open that part of the roster. These totals cover the whole guild and stay in view as you scroll.

Choose **Classes**, **Levels** or **Ranks**. Each bar shows the share of that group online. For example, 2 / 2 fills the bar, while 4 / 8 fills half. With a confirmed level cap of 60, the level chart groups members into 60, 50–59, 40–49 and 1–39. **Ranks** follows your guild's rank order.

- Select a bar to see where those players are. If nobody in that group is online, the full group opens in **Members**.
- Select a location to compare online headcounts there. The largest group fills its bar. Switching charts keeps the location and clears the previous group.
- Choose a bar and a location in either order to see matching online members. Click a selected row again to see just that group or location. Choose **Clear** to start over.

**Locations** and **Favorites** share the right column. **Favorites** counts all online guildmates you've starred, even when a chart filter is active. In two columns, scroll the list while the chart stays put. In a narrower window, scroll down past the chart to reach the list. Hover over a shortened name or location to see the full details. Click a name for the member card or the speech bubble to open a whisper outside combat. No message is sent. **Back to Overview** brings that guildmate back into view, even if you resized the window. If they went offline, the list keeps your place when possible. Removing a star on the card also removes that favorite in Whispers. For offline favorites, use **Activity → All favorites**.

Overview includes your rank when available. Choose **More** to read the full message of the day. If your guild has a public description, scroll down to **Guild information**. Point to a web address or Discord invite in the expanded message or description to see the link underlined when the client supplies its bounds. Click it to select the address for **Ctrl+C**. Sunder leaves your browser closed.

### Activity

Select an online favorite to open their card. **All favorites** opens Members with your starred guildmates, including those offline. Guild and Whispers share your stars on this character.

When guildmates have current [Trade offers](TRADE.md#find-guildmates), **View offers** opens their listings outside combat. The count includes each visible advertiser once, even if they posted several offers. Conversation on the Trade channel does not qualify as an offer. A guildmate’s crest can still appear beside their reply.

### Since your last visit

Your first visit to **Activity** with a complete roster saves a starting point quietly. A steady dot on Activity signals changes since then. Opening Overview leaves the dot alone. Activity needs a complete roster to update the comparison.

Look for new members, promotions and the highest ten-level milestone each member crossed. **Show all** expands the first three results. Select a name for details. **Back to Activity** keeps this visit’s results and your place. If the dot lights up while you read, tap **Activity** itself to start a new comparison, even from a member card. Leaving Activity for another tab and returning also starts a new visit.

Each character keeps one snapshot for the current guild and realm, up to 10,000 members. It contains full character names, levels, rank names and rank positions. Notes, online status, character IDs and earlier snapshots stay out of it. A confirmed guild change or departure clears it.

These are differences between two rosters. A rename can look like a new member. Sunder skips promotions when rank changes make the comparison uncertain. It cannot tell when a change happened or who left between visits.

### Members

- Search the directory, switch between **Everyone**, **Online** and **Offline**, or use the star to narrow results to favorites. **My zone** shows online members in your current zone. Toggle it off to restore your previous location and presence filters. Combine these with **Near my level** to find members within three levels of you. Hover over it to see the exact range, bounded by the known level cap. At a confirmed level cap, **Max level** shows only members at the cap. **Clear filters** resets the search and filters. Sort by name, level, rank or location. Click the same heading again to reverse the order.
- Select a member to open a full-size card. **Back to Members** keeps your search, filters and sort order and returns to the same row position when the member still matches. Otherwise it restores the previous scroll position as far as the list allows.

### Member cards and alerts

The member’s name leads the card in your [member list font](TYPOGRAPHY.md#titles-and-member-lists). Cards show available level, class, status, zone, rank and public note. Opening one sends nothing. Use the star to change a favorite. For online members, choose **Whisper** to open a conversation or **Invite** to invite them after a membership and permission check. Closing the drawer or switching cards cancels any click still held on a member action.

For an offline member, choose **Notify when online**. Sunder checks the current roster entry and waits for a guild update confirming that character is online. You get one local message, even with the room closed. If WoW briefly loses the guild name, Sunder pauses the alert until it can confirm your guild. A brief return can go unnoticed between updates. No message goes to the member.

Choose **Cancel alert** on the offline card to stop waiting. A confirmed departure, guild change, conflicting character ID, disabling Guild Chat, reloading or logging out also ends the alert.

### Recent activity

A card can show up to three short excerpts from each available source, with ages when known.

- **Recent guild messages** uses incoming messages in this character’s [recent Guild recall](#recent-recall-and-bounded-work) when **Remember recent guild messages** is on. The separate long-term chat history never supplies these excerpts.
- **Recent Trade offers** uses this session’s Trade board when enabled. Hidden sellers are excluded. Offers expire 15 minutes after their last appearance and can drop off sooner as the board fills.

Cards honor **Hide messages by phrase** under **Chat → Messages**. A matching message drops out of the card without being deleted from saved recall. When a new line pushes an older one out of recall, an open card updates even if someone else sent the new message.

Guildmates can use ordinary WoW chat without installing Sunder. Cards add no history of their own. Sunder matches full character names and rejects known character ID conflicts. Saved recall and roster snapshots omit those IDs. After a reload, Sunder can associate older messages or roster changes with a different character using the same full name.

### Catch up after reading Guild info

The gold count on **Chat** tracks incoming guild messages while the conversation is covered. Returning to visible chat clears the room count. If you were following the latest messages, you return to the bottom. Choose **First new** above the conversation to read from the first missed message still available.

If you were reading older messages, you keep your place. The count beside **Jump to latest** tracks arrivals since you scrolled up, independently of the room count. Use **First new** there to resume at the divider or **Jump to latest** to go straight to the bottom.

### Chat roster filters

Member rows now use name plus level/class only, with subtle 1 px separators. Rank/public notes remain in cards and hover tooltips. Compact Online (All when offline display is enabled), Zone and Favorites filters combine with search; Favorites includes offline favorites. Favorites share the per-character Whispers contact store; starring or unstarring here updates Whispers and vice versa, including people without an open conversation. Zone uses native local zone information, not location queries. Filters/drawer state are session-only.

## Recent recall and bounded work

When WoW rebuilds the chat windows, Sunder checks the dedicated Guild slot and the current guild before restoring missing lines. A temporarily unavailable guild name delays recovery. If the native window still has the messages and the display is empty, only the display needs to reload. A healthy display keeps its scroll position.

An empty window or a startup notice cannot erase the saved conversation. New messages arriving during recovery stay after the older messages, including on a quick logout. Sunder keeps the separate character log available through `/sunder history`. Older log entries lack a guild identity, so Sunder leaves them there. The **Guild recall** line in `/sunder debug` shows the saved and native counts and whether replay is underway.

**Remember recent guild messages** keeps up to 200 messages and 512 KiB of text per character for the most recent guild and realm. Timestamps and colors are preserved. Officer messages, inaccessible text and temporary account-name tokens are excluded. Turning off recording stops replay and preserves existing history.

Guild restores up to 12 lines at a time. Reloading during recovery keeps verified new arrivals in order. Reusing a native slot or changing guilds cancels old work. During membership, use **Minimize to General** to leave chat available as a tab. A previously closed room with a valid saved slot returns minimized. If the room is unavailable, enabled recall can still record readable Guild messages. Use `/sunder history` for the separate character log, including older lines that can’t be attributed to a particular guild.

This is recent local recall, not retrieval of guild messages sent while offline. WoW writes the in-memory database to SavedVariables on normal reload/logout; it is not a crash-proof disk journal.

Roster events are coalesced over 0.2 seconds, native refresh requests are throttled to ten seconds, and scans yield after 100 members. The scan cap is 10,000 members. Sorting/filtering use the completed cache; only the visible row pool is rendered (a hard cap of 256 controls, with only viewport rows shown; maximized/tall layouts can display more than forty rows). One room shell and roster pool are reused across native-slot replacement. Event-driven scans keep the member count current while the header is visible or the room is minimized to a tab. Closing the room stops routine roster scans. Pending alerts still check watched entries on roster updates and can share a batched search when members move. There is no roster polling ticker or idle roster OnUpdate. The dedicated continuous backdrop also parks the legacy gap-background frame driver; it is restored when the window returns to ordinary chat layout or its renderer is reused. New room rows receive full-surface coverage on creation. Existing Sunder rendering and movement animations retain their own bounded lifecycle.

## Message-area clicks

Plain left-clicking a real message row or blank message viewport selects its editor for the next Enter. Selection leaves drafts, focus and modified link actions intact. Hyperlinks and mouse-wheel scrolling use the existing renderer.

## Validation and live preview

`tools/sunder.py test` includes `test_guild_chat.py`: native slot/filter isolation, editor default and draft preservation, online counts/rank/note model, search/offline behavior, 1,000-member scanning/virtualization and tall maximized coverage, stale guild cancellation, narrow/short/32 px-font layouts, shared chrome, title-bar movement, unread count behavior, cancelable collapse/reversal, maximize/restore, compact selection/no-send behavior, shell reuse, history identity/timestamps/partial-close handling, full-slot feedback, combat deferral and production message-area handlers. Settings tests include registered Chat pages and Guild Chat deep links. Existing archive, renderer, input, protection, migration, workflow and release coverage remains enabled.

Live WoW Forever checks remain necessary:

1. Reload and open the room with `/sunder guild`. Compare online count, rank order, class colors and public notes with the native guild roster; confirm full names, search and tooltip truncation handling.
2. Click a member and confirm selection/card only; use explicit Whisper or double-click to open the recipient without sending. Verify shared favorite/pin states and absence of officer notes.
3. Check that the title and empty title bar drag without unlock mode. Minimize and restore repeatedly, then maximize and restore size. Click blank space and message text in General, Whispers and Guild Chat, then press Enter. Check the owning editor and channel before sending. Repeat with a General draft, borrowed `/reply` input, player/item links, Shift-click, search focus and scrolling.
4. Resize in Sunder layout mode and move/resize in Ellesmere with save/discard; check large fonts, narrow/short bounds, compact roster/Show restoration, header controls and reopening.
5. Exchange guild messages, minimize to General and return to Guild. Separately, reload twice and check recall, timestamps and duplicate messages. Observe guild changes and combat transitions when they occur naturally.

## Historical visual iteration notes

The following dated observations preserve past failures and subsequent fixes; the behavior above is the current contract.

The initial visible layout was rejected by the user. A read-only game capture confirmed its missing room chrome and sparse roster; no game input or personal screenshot file was stored. The replacement requires an actual post-reload visual check. Automated fixtures do not prove final appearance or native input behavior.

API shapes were checked against extracted client source: [native chat window creation](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua), [guild roster request API](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/GuildInfoDocumentation.lua), and the [legacy roster return-value call site](https://github.com/goldpaw/WoW_UI_Source_Cata/blob/master/FrameXML/StaticPopup.lua). Capability checks and WoW Forever verification still govern actual support.

Guild login notices (localized native MOTD template) are transient: they are excluded from saved recall and stripped from older checkpoints before replay. Repeated player messages are preserved. The shared header, left roster and continuous background were observed in game on 2026-11-11; interactive controls still require user live checks.

Both room types now share subtle neutral perimeter/header rules, a distinct sidebar backing and inset column divider. The configured body opacity still controls visibility; shared horizontal chat fades remain above the bounded room backing. Expanded Guild roster is 170–210 px; Whispers sidebar caps at 220 px. Font-aware rows, visible search prompt, guild transcript caption and shared draggable scrollbars improve navigation without adding idle work. Transcript progress uses measured row heights when available.

Drag the subtle lower-right corner of either room to resize without entering unlock mode. Guild expanded view caps at 1100 × 720 UI units for readable ultrawide layouts; normal saved bounds restore afterward. Scroll tracks remain subtle and thumbs only appear with overflow. Existing global unlock/Ellesmere workflows remain available.

Drag the title or empty title bar to move. The per-room lock prevents movement, resizing and maximize. The continuous room backing is painted beneath the shared horizontal edge fade.


Drag the title or an empty part of the header when unlocked. Shared edge fades paint above continuous body backing.


### Quiet minimized Guild activity

The chevron collapses Guild Chat toward the saved edge and points back to expand it. To choose a direction, open the window menu while expanded and select **Arrange window → Collapse upward** or **Collapse downward**.

The gold count tracks incoming guild messages when you can’t see the conversation, including when Guild info covers it. In **Normal** motion the name and count glow together while unread. **Reduced** and **Off** keep the glow steady. Click the tower or number on a collapsed header to restore chat. Your own messages are excluded when the client identifies you. The count resets on reload or guild change.

Common action rendering and position-lock policy now come from Components/WindowManager.lua. Native chat adapters preserve native tabs and combat filters; Guild extends the common controls with roster, collapse direction, expanded view and unread behavior.


### Shared visual surface

Guild no longer owns a separate body treatment. Main chat, detached native chat, Whispers and Guild use WindowManager:ApplySurface for backing/fade layering, perimeter and header separation. Guild supplies roster width and body geometry, while its existing functional controls extend the shared header primitives. Appearance changes in the common component apply to all window types.


The window audit removed the duplicate Guild surface application: roster width is supplied through its geometry adapter in the initial shared update. Stable surface updates reuse a scalar appearance/geometry cache; resized or changed-color surfaces repaint. Native legacy separator paints are retired so their rule cannot overlap the shared header rule.

Guild and Whispers share the WindowManager transition. Downward collapse moves the header as the room shrinks, then retains the bottom anchor. Both rooms use General’s title inset and underline.


Guild and Whispers now use the same semantic header command set and transition/maximize implementation. One chevron collapses and restores. Use the member icon for the roster and the menu for window actions. Return to General is reserved for native docking. Roster visibility has persistent selected feedback and a state-specific tooltip.


The message indicator uses the exact Whispers header icon/label geometry and idle/unread opacity policy. Roster selected feedback refreshes immediately after hide/show. Guild body backing shrinks through WindowManager with opaque, clipped content; it hides only at collapse completion.

Roster highlight reflects actual visibility, including automatic compact mode. While Guild Chat is collapsed the roster command restores the window and shows members through the shared transition.

Roster sizing (2026-11-13): width fits the longest displayed member name plus controls/insets, bounded by the saved maximum and available transcript space. Names determine width, not long public notes. Measurements are cached until roster/filter or font size changes. Width alone no longer auto-hides members. Show members at short heights expands the room sufficiently; header and compact-strip actions share ToggleRoster and refresh selected feedback.

Member scroll feedback: fitting rosters retain a subtle track; overflow shows a proportional draggable thumb above the member row layer. Mouse wheel and rail dragging update the same roster position. Compact/hidden rosters do not retain stray indicators.

Scrollbar placement follows Whispers: viewport reaches the member/transcript divider; the rail sits at its right edge. Row content retains internal clearance without a second outer gutter. Search and member headings keep their normal inset.

The roster button in the window header shows online/total regardless of roster filters. The count updates while the header is visible, including when collapsed.

Character-rename recovery (2026-11-13): Guild can reconnect a unique, open native Guild Chat slot when its per-character frameID is missing/stale. Recovery requires the expected title and GUILD-only native filters; it recognizes a visible Sunder renderer even when its native frame is hidden. Mixed-purpose, closed and ambiguous slots are excluded. Recovered rooms rebuild the normal member pane/header without allocating another native slot or rewriting another character’s saved data.

Player identity details: rows show name and a smaller muted class-colored level/class line; rank/public notes are in member cards and tooltips. Rank and note remain available in full in the tooltip. Row height and visible-row virtualization use the combined typography metrics; narrow rows truncate instead of wrapping into adjacent controls. Guild metadata comes from the existing bounded roster model; its name index also supplies matching Whispers contacts.

The message of the day appears above chat only when available. Guild Chat omits login announcements from the transcript and recent recall. Native history stays intact.

## Shared people-list behavior — 2026-11-13

Guild and Whispers now use the same compact row component and balanced vertical spacing. Favorite and pin actions remain visible on the right even when the row is not selected; active states use filled artwork. Guild pins persist per character/current guild, capped at 200; favorites persist in the shared per-character contact store. Ordering is pinned favorites, favorites, other pinned members, then the usual online/rank/name order; filters/search still apply and no extra groups are inserted. Clicking actions does not open a card or send anything. The member count on a collapsed header restores the room, reveals the list and closes a covering Info drawer.

2026-11-14 people-list polish: Guild and Whispers share uniform idle backing independent of transcript edge-fade width, with selection/unread treatment retained. Shared text uses a 2 px optical lift for balanced visible separator clearance; both lists use the same row stride. No font/row-height increase.

2026-11-14 shared favorites: Guild stars and Whispers stars now refer to the same saved person. Marking a guild member creates a saved Whispers favorite without opening chat, generating history or focusing input. Unstarring in either view refreshes both. Existing guild-only favorites migrate once before guild-change cleanup and remain personal favorites after leaving/changing guild. Pins remain independent of this change.

2026-11-14 architecture: Guild shell, roster/transcript geometry, native-slot recovery/state restore and bounded recall moved into Components/RosterRoom.lua, shared with Party Chat. Guild retains native filters, guild lifecycle, roster/public notes and Info adapter. Existing user geometry/history and behaviors are preserved; all Guild regressions remain required.


The shared TextProcessing label adapter removes the redundant native channel label only inside this registered room, retaining sender links and message text. General/other tabs keep their channel context. Saved history remains original native text.

Guild recall stores each available original receipt time. Native entries with a client-clock timestamp are converted to wall time using their age. Reopening, reflowing or saving a room again preserves that time. Older records with no recoverable receipt time show their text without an added timestamp.

`GuildVisits.lua` owns the saved Activity comparison. `GuildDashboard.lua` coordinates the dashboard and reuses visible rows. `GuildOverview.lua` groups the existing roster snapshot and supplies the same keys to Members. `GuildCharts.lua` measures the selectors, draws the bars and switches the right column. `GuildOverviewHeader.lua` keeps the totals outside the scroll area. `GuildOverviewFavorites.lua` reuses visible rows and rechecks the target before an action. None of these views requires an idle update loop. Directory filters do not alter the live roster search or saved preferences. Recycled rows verify current membership before opening a card. A click on a name never whispers or invites automatically. Officer notes are never read or displayed. Shared surfaces remain visible beneath the dashboard, including edge fades and zero-opacity settings.

Guild Info scroll content is nested inside an explicit clipped viewport, shared by the dashboard and member-card body. Partially visible pooled rows must remain clipped at both viewport edges. Overview places totals above or beside their labels as space allows.

Click **Guild** beside General to show Guild Chat in the main window, even when the name is dim. Guild Chat must be enabled and you must belong to a guild. The [live tab](WINDOW_MANAGEMENT.md#minimize-to-general) shows unread messages in gold. Hover for online and offline totals. Right-click the bubbles for the full room list.

Choose **Pop out room** to float Guild Chat. To put it back on the row, click the minus button, drag its unlocked title onto General’s header or choose **Arrange window → Minimize to General**.

Viewport bottom-right anchors use positive Y for inward body/footer padding. Negative bottom Y extends content below the drawer even when clipping is enabled. Keep dashboard and member-card scroll bounds inside the drawer on refresh and tab changes.

Members shows the number of results for your filters. The Overview level bands and the directory's **Near my level** filter work independently.

Live checks on WoW Forever are pending for tab navigation, roster updates, unread catch-up and the Trade shortcut.
