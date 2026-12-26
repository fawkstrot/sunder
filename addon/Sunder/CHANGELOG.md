# Unreleased

- Select Trade and press Enter to write to regular Trade below the offers. WoW shows the current channel number. If it changes while you type, reopen the field to review your draft.

- Unread tabs and floating room titles now brighten together every 2.4 seconds, even when messages arrive at different times. Unread numbers stay solid.

- General, Combat Log and room tabs now share even spacing. They tighten together to keep more whole tabs visible before you need **More**.
- Long names in detached chat windows shorten before the header buttons and return to full length when you widen the window. An unread Whisper keeps its cue on the visible name.
- Chat tabs respond as you press them, even with hover shading off. A smaller, softer glow keeps unread numbers distinct from the title.
- **Previous groups** keeps page arrows beside Back to live chat and shows your page on long conversations. An empty archive shows one clear message.
- Other windows no longer show through the toolbar in Chat practice.
- Small Trade windows show a shorter message when the full explanation would clip. Settings now explain how to whisper or expand a seller’s posts.
- The lure countdown and application prompt clear the default General header on short screens.
- Friendly health bars show their full length against dark terrain. Narrow enemy stun bars leave more room for the spell beside the timer.
- Reverse a collapse smoothly from either edge. Whispers keeps its filters inside the moving window and new previews stay readable during bursts.
- Keep the catch-up arrow and label together when scrolling. Hiding and reopening a chat window clears any unfinished slide.
- Whispers, Guild and group rosters show more of each name in the default sidebar. The star sits above the pin when space is tight.
- Chat practice marks unread senders in the list and reserves space beside centered lessons for the detached sample when both windows fit.
- A folded native tab stays folded when its group is restored during play. The people divider stays out of the title as a window opens.
- Read the complete Unread filter beside 99+ at 315 units with 18-unit titles. Hints move clear of stacked controls and open below buttons near the top edge.
- Whispers shows the recipient beside your draft when two visible names shorten to the same beginning. You can read the conversation picker over busy text. Moving a sample clears its unread count once you see it.
- Windows and Read are easier to distinguish on small tabs. The Return to General arrow is clearer on floating headers.
- Auctions gives short watchlist rows more room to click. The Trade log brings rejected entries into view and keeps your selections during background updates.
- Settings tabs use the same text size as form labels. Long font hints clear the menu, and the chat sample wraps at larger sizes.
- Search stays with the chat you pressed it on. A growing unread count keeps its place after a resize.
- Kept roster filters, search, messages and the reply field usable together in small Guild and group windows with large text. Narrow room titles shorten when needed. Bottom drafts leave room for the resize handle.
- Linked windows follow room changes when tabs join or separate. Chat practice leaves space for the detached sample in more layouts. Short whisper prompts show more of a surname when space allows.
- Stopped underlying text from showing through standalone settings. Invalid character names and profile imports now explain the problem beside the field when space allows. Corrected the translated Enter hint on Whitelist.
- Fixed a one-resize delay when a window follows a background tab whose active neighbor also follows another window.

# 0.10.0-alpha.10 (2026-12-26)

For WoW Forever 1.60.1.

## Type in the room you choose

- Select **Chat** in Guild and press Enter to type. Fixed a case where Guild or Party opened without a usable typing field.
- Type `/g`, `/party` or `/raid` followed by a space to bring the matching chat forward with the cursor ready. In a raid, `/party` still reaches only your subgroup. Look for the Party label before you send.
- `/w` opens Whispers once WoW confirms the recipient. `/say`, `/yell` and numbered channels such as `/2` open in General with the destination visible.
- Replies start at the left edge of the field when the room already identifies the audience. The name returns if the recipient scrolls out of view. Switching tabs preserves the address on an unsent whisper.
- Typing uses WoW’s own cursor without a second mark over the text. The top typing field stays clear of filters, announcements and pinned offers.
- Hover over a link in chat, a Guild announcement or a Trade post to see a subtle highlight behind the text when WoW supplies its position. Chat searches now share a lighter field background.

## Reply to Trade offers

- Outside combat, click an offer to open a private reply in Whispers. The seller’s terms stay pinned above your messages, visible only to you. Type your own reply or continue your draft. Nothing sends automatically.
- Use the shop icon to hide or restore the offer. Choose **Trade** to return to your place on the board. Click the arrow or post count beside a name to see that player’s other posts indented below it. Choose **Whisper** on an older post to pin those terms.
- **Selling** and **Buying** recognize more ads, including `[Selling]`, `WTBx5` and “Anyone selling cloth?” Each filter finds the player’s latest matching post. Click the magnifier to search or paste an item link.
- **New** and the gold edge stay for 30 seconds. The pulse settles within three seconds. Reposts keep the original deadline.
- With **Move Trade messages to the board** on, an open board also collects verified Trade (Services), Trade (Local) and regional posts. Unverified lines stay in General. A pending Trade tab can now finish opening after combat even if you selected another tab during login.

## Arrange chat windows

- Drag a tab to another floating header and release at the gold line. Guild and Whispers can share a window with Combat Log or another secondary chat tab. Drag a tab out to separate it. Each character remembers the layout for each profile.
- The rightmost minus returns the whole group to General in order. **Pop out room** brings back just the selected room. Use the arrows to collapse up or down. A single title has no selection line.
- The bubbles move with General and count unread messages in hidden rooms. General’s own count follows its name. Tab counts have a soft gold glow. Floating whisper alerts show a gold edge and a total above the stack when space allows.
- Idle opacity defaults to 85%. Your saved choices stay in effect. Chat fades between idle, active and combat opacity. A gold highlight spreads across the header as chat wakes. Reduced motion keeps alerts steady and shortens fades. Off makes changes immediate.

## Guild Overview and other controls

- Switch the chart between **Classes**, **Levels** and **Ranks**. Choose a location to compare online headcounts there. Select a bar and location in either order to see matching members.
- Switch **Locations** to **Favorites** to see who’s online beside the chart. Click a name for the member card or the speech bubble to whisper. Smaller windows stack the charts.
- Hover hints explain unavailable Home shortcuts and show the source of search results. Combat Log filters follow your title font and size.
- Auction results fit more items. **Back to results** returns to the same item. Nameplate settings show which defaults apply. Narrow Stun Meters previews keep timers legible. Fishing and Item Protection call out missing requirements, and Whitelist highlights the suggested name before you confirm it.

# 0.10.0-alpha.8 (2026-12-25)

For WoW Forever 1.60.1.

## Guild Chat and room controls

- Guild Chat restores recent messages after a loading screen or chat settings refresh. New messages stay in order even if you reload while the chat is filling back in. For older conversations, use `/sunder history`.
- The guild name uses a larger version of your title font and the guild tabard when there’s room. Hover over totals, class bars, locations and member actions to see what you can click.
- The dim Party and Trade icons show as soon as their tabs appear. Whispers, Trade and shared chat controls give clearer feedback without changing text size.
- Tabs tighten their side padding before moving to the three-dot menu. Its number counts hidden tabs, even when only one is hidden. Open the menu for each room’s unread count.
- Large histories now offer **Review history** in chat. Recording continues. Transcript keyboard shortcuts pause in combat.

## Trade

- Open `/sunder trade` to move accepted posts out of General. Sunder now checks the channel record when WoW reports a zero channel ID for regional Trade, such as **Trade - English 44**. Unverified posts stay in General. Close Trade to see new posts in General again.
- While you’re reading another room, the Trade tab and its unread count pulse gold for new offers and changed terms. A price change counts. Identical reposts, chatter and your own ads stay quiet. The star for watched items is separate.

# 0.10.0-alpha.7 (2026-12-24)

For WoW Forever 1.60.1.

## Keep your place in chat

- Minimize a room to put it beside General and Combat Log. Select its tab to read it there. **Pop out room** restores its floating window. Each room remembers a separate list width in each layout.
- Tabs keep their order as you resize. **More (3)** lists three hidden tabs by name, with unread counts. Select one to bring it into view. New messages no longer push a later room ahead of an earlier one.
- The gold number by General’s bubbles counts unread messages in hidden rooms. Click to jump to unread chat, or right-click for the full room list and each room’s status. Empty Whispers groups stay off the row.
- Guild and main Whispers minimize to General. Closing Party or Raid lasts for that group. With automatic opening enabled, the next group restores the previous placement. The Party icon is visible before the first click, dims while solo and becomes crossed swords in a raid.
- In **Normal** motion, unread names and counts pulse gold together until read. **Reduced** and **Off** keep a steady glow. Choose **First new** to resume at the first new message still available or **Jump to latest** to go to the bottom.
- In search, **Show context** includes up to two messages on either side of a match. **Back to results** keeps your place. Click a web or Discord link in chat to select the address for **Ctrl+C**.

## Browse Trade without the scroll

- Open `/sunder trade`. **All** puts offers above other conversation, with one row per person. New offers and changed terms rise to the top and briefly show **New**. Repeats update in place. A reply leaves a seller’s offer intact. Use **Other** for chatter or unrecognized posts.
- Select a row for that person’s recent posts. Hover for repeat counts. Right-click to whisper, invite when available, copy a name or hide someone from Trade. Known classes use their colors. A crest marks guildmates.
- Compare linked items across sellers. Star a single item on its row or pick one from the seller’s posts. **Watched** shows matching offers. Your character remembers the item IDs between sessions.
- The board keeps up to eight posts per player for 15 minutes from the last appearance. Use **Last 5 minutes** for a shorter view. Reloading clears the board. Separate conversation history can last longer.
- While the board is open, including behind another tab, it takes accepted Trade posts out of General by default. Close Trade to restore ordinary delivery or turn off **Move Trade messages to the board** in **Chat → Trade** to see them in both. Regional Trade channels and crafted links are supported when the game identifies them.

## Find your guildmates

- **Chat**, **Overview**, **Members** and **Activity** stay together. Guild restores its castle tab, roster and pop-out action after reload even when Forever returns a blank realm name.
- **Overview** shows totals, the announcement, class bars and locations. Pick a class or location to narrow the other chart. Choose both to see matching members.
- In **Members**, combine **My zone** with **Near my level** or **Max level** at the cap. Open a member card to see recent Guild messages and Trade offers. **Notify when online** gives a one-time alert this session.
- **Activity** brings together online favorites and guildmates’ offers. Your first visit with a complete roster establishes a starting point. Later visits show new members, promotions and level milestones. A steady dot marks changes.

## Other improvements

- Whisper previews use your chat font and wrap once. Verified Battle.net senders can show their character’s favorite star while keeping the account reply destination. Tab text stays the same size on hover. Hover over shortened names for full details.
- Room icons, tab highlights and action labels are clearer. Fixed blank detached Whispers, Combat Log overflow and room alignment after docking with Ellesmere. Hovering a favorite star and resizing chat do less work.
- **Needs attention** in Item Protection identifies saved copies without a confirmed lock. Padlocks and member actions recheck their targets when a list or bag changes during a click.
- Settings and search handle larger text. Whitelist cancels pending removal when you change permissions. Friendly nameplates show which rule applies in your area.
- Auctions asks you to review a changed quote. Fishing marks the last 30 seconds of a lure. Compact Stun Meters keep the unit and countdown readable.

# 0.10.0-alpha.6 (2026-12-22)

For WoW Forever 1.60.1.

## Catch up on chat

- Unread counts glow gold. New messages trigger two slow pulses behind the numbers. A burst shares one cycle. For a steady glow, open `/sunder opacity` and set **Motion** to **Reduced** or **Off**.
- While you read older messages, **Jump to latest** counts new arrivals. Scrolling and paging keep messages clear of the date at the top.
- Click a whisper notification to jump to that message, even if someone sent the same words twice. In **Normal** motion, a brief amber line marks the message. You can page through notifications when they won’t all fit.

## Windows and controls

- Whispers, Guild and Party/Raid now match General’s title spacing and underline. When you’re caught up, the zero disappears. Click the overlapping bubbles to restore a collapsed room or open the Whispers conversation picker. The picker also shows unread counts.
- Stars and pins light up on hover without a box. The Appearance preview shows your title icon and underline. Hover over an unavailable Home shortcut to see why it’s disabled.

**Upgrading** — Existing Sunder users can use the clean ZIP. If you’re moving from ROTBOT Forever, back up your account data and use the manual upgrade ZIP once. Leave the data loader enabled through a successful login and logout.

# 0.10.0-alpha.5 (2026-12-22)

For WoW Forever 1.60.1. Open `/sunder` for one settings window, with shortcuts to chat rooms, search and saved conversations. In Ellesmere, choose **Sunder → Settings → Quick access → Open Sunder settings**. Edit UI, fonts and skins still work.

## Chat and windows

- In **Chat → Windows**, choose **Match size…** to copy another window’s live width, height or both. Copy once or keep them in sync. Locking pauses matching.
- Outside combat, drag the divider in an unlocked Whispers, Guild or Party/Raid window to give long names more room. Each window remembers its width. Double-click the divider to reset it.
- Titles and member names follow chat text by default. Set a different font or size for either in **Chat → Appearance**. Smaller header icons keep their full click areas, and member names stay inside the frame.
- Chat defaults to 5% opacity in combat and 35% when idle. Adjust both with `/sunder opacity`. Combat Log stays visible.
- Raid Chat shows subgroup messages with a **[Party]** label. `/party` still reaches only your subgroup. Guild Chat repairs missing subscriptions and recalls recent messages received while closed.
- Use `/sunder search` to search live and saved chat, or press Ctrl+F over a transcript outside combat. Enter follows the chat you selected. The slash key opens General.
- Sort Whispers by name, unread count or activity. Battle.net messages show the sender’s WoW character when known and keep replies tied to the verified account.
- Fixed chat falling behind during message bursts, errors near date dividers and invisible chat controls blocking clicks. Editing a profile string now requires accepting it again before import.

## Group tools and activities

- In **Whitelist**, choose whose group invitations to accept automatically, whose suggested invites to approve while leading a party and who can request resets. All three permissions start off.
- An authorized player can type `Sunder Reset` in party chat to reset **all eligible instances**. The first reply flags any leadership change or estimated wait before logout. The reset requires the requester to be offline and you to be leader. Results go to party chat after they return.
- **Nameplates** adds adjustable group health bars where WoW allows them. New profiles start with party and raid bars. Existing disabled profiles stay off. Dungeons and raids can use a different display.
- **Auctions** is enabled by default. Use `/sunder auctions` at a faction auction house to compare listings, spot below-vendor prices and review confirmed trades. You confirm purchases and sales in WoW.
- **Stun Meters** is optional. Track crowd control on your target, focus or enemy nameplates. Try `/sunder stuns preview` with sample effects.
- With Fishing Mode active, `/sunder fish lure on` lets your fishing key apply a missing lure. Item Protection now flags saved locks that need attention.

**Upgrading** — Existing Sunder users can use the clean ZIP. For a first migration from ROTBOT Forever, back up your account data and use the manual upgrade ZIP once. Keep the data loader enabled through a successful login and logout.

**Alpha limits** — Live raid delivery, dungeon nameplates and native group actions still need in-game verification. Check protected items before selling, trading or destroying them.

# 0.10.0-alpha.4 (2026-11-19)

For WoW Forever 1.60.1.

- Fixed repeated addon errors during normal key presses. Chat shortcuts now use supported mouse checks and ignore unrelated gameplay keys.
- Fixed a room-history save error during reload shutdown.
- Improved Combat Log resizing, shared window minimums and compact minimized room tabs, including centered labels when there are no unread messages.
- Added optional Fishing Mode with a temporary cast/retrieve key, pole detection, fishing-only auto-loot and a Sunder Fish equipment-set macro with destination weapon artwork. Permanent keybindings stay unchanged; Better Fishing must be disabled before activating this mode.
- Added cascading font controls for chat, supporting text, menus and bubbles, with optional Ellesmere inheritance and standalone fallbacks.
- Added opt-in friendly nameplate preferences for names, health bars, colors and dungeon display, with restoration of owned native settings.

Known alpha limits: only WoW Forever is targeted. Automated tests cover these changes; post-fix gameplay, native Fishing actions, typography/bubble appearance and dungeon nameplates still need in-game verification. Existing item-protection limits remain unchanged.

# 0.10.0-alpha.3 (2026-11-18)

For WoW Forever 1.60.1.

- Fixed Combat Log's unresponsive resize grip by separating native content from Sunder's mouse controls. Native filters and links remain available.
- Stabilized incoming message layout and pooled row reuse; improved shared minimum sizes, editor containment and scrollbar clearance.
- Added searchable conversation recording across saved chats, excluding combat events. At about 4 MiB, Sunder offers a storage review instead of automatically deleting history.
- Added subtle day and one-hour pause dividers, with a pinned date while browsing conversation history. Older messages without recorded dates remain explicitly undated.
- Added minimize-to-General tabs for Whispers, Guild and Party, with unread counts and Guild online counts. Whisper notifications follow the minimized tab's host window.
- Redesigned Guild information with Overview, Members and About views, class presence and location summaries, and improved clipping and layout.
- Improved group archives with class-colored member names and recorded join/leave/name changes; your own character is omitted from the member summaries.
- Added shared adjustable minimum window sizes and narrower people panes. Improved Battle.net character-name resolution and shared keyboard navigation.

Known alpha limits: only WoW Forever is validated. Combat Log retains native formatting and filter timestamp options; conversation date dividers apply to ordinary chat history. Legacy records may lack dates or character details.

- Scrollbars leave the resize corner clear and keep a steady thumb size when you reach the newest chat message.

- Chat transcripts, member lists, archives and chat tools now use the Guild-style scrollbar. Drag down to move toward the bottom, or click the track to jump.

- Guild and other saved chat histories keep their original receipt times through reopen and reload. Older undated lines no longer appear to have arrived just now.

- Fixed garbled punctuation in the Whispers contact tooltip, saved-history menu and update notification.

- Window headers start with Close, Settings and Lock from right to left. Locking hides Close until you unlock the window.
- Removed the previous and next buttons from Whispers. Scroll through people or click the unread counter to find a conversation.

# 0.10.0-alpha.2 (2026-11-16)

For WoW Forever 1.60.1.

- General and docked Combat Log can collapse upward or downward. Collapsed windows show one arrow pointing toward their expanded position. Common header actions now appear in the same order across windows.
- General's lock covers dragging and resizing. Fixed an adjacent Party transcript intercepting clicks on General's controls, and kept the people-list background visible through restore.
- Chat text wraps to its own window width as you resize. Shared padding and scrollbar clearance also apply to read-only group history.
- Whispers keeps its workspace state when a background conversation triggers a notification.
- Type `/sunder practice` to try sample whispers, groups and window behavior solo. Pause, step or replay the timed scenarios. Practice uses session-only conversations and leaves real recipients, drafts and history alone.

# 0.10.0-alpha.1 (2026-11-16)

This is an early-access alpha for WoW Forever 1.60.1. Back up your account data before updating. Other WoW clients have not been validated.

- Add dedicated Guild and Party/Raid Chat rooms with shared window controls, compact member lists, class/level details, online counts and unread indicators. Party Chat opens automatically on joining unless manual-only mode is enabled.
- Add Guild information and a message-of-the-day header, plus a Previous groups browser with locally saved group logs and member previews when available.
- Keep Whispers history separately from open conversations: closing archives a conversation; deleting history is a separate confirmed action. Preserve favorites across Guild, Party and Whispers without creating empty conversations in All.
- Unify title-bar dragging, position/size locking, resize handles, collapse animations, backgrounds, edge fades, scroll indicators and window action icons. Undocked native chat tabs can return to the main dock.
- Use shared compact people rows with right-side favorite/pin actions, filled selected icons, subtle separators, muted metadata and known-offline names. Lists share a 150 px target width.
- Tighten content padding to 8 px; improve message wrapping, scrollbar clearance, editor selection, unread counts and visible-conversation notification suppression.
- Add dim timestamps across chat with 12/24-hour formats and an off switch. Simplify redundant channel labels inside dedicated rooms and distinguish your own messages.
- Include explicit Party/Raid leader subscriptions, retained-history safeguards, rename recovery and native binding corrections.
- Keep the established strict per-copy item protection. Remove experimental protection controls; universal vendor/trade/destruction coverage remains unverified.

Known alpha limits: legacy group logs may lack member details or original arrival times. New outgoing leader-message delivery still needs a grouped live check. Native protected actions and untested clients are not certified by automated checks.

# 0.9.11 (2026-11-11)

- Rebrand the modular addon as Sunder, with a fractured-stone emblem for the minimap, addon list and settings.
- Preserve profiles, messages, favorites, item protection and window state through the data-only upgrade loader.
- Add /sunder, a conflict-aware /sun alias, and compatibility for previous commands, keybindings and profile imports.
- Establish checked local deployment, reproducible packaging and regression checks in the dedicated Git repository.
- Preserve unified Whispers, shared content padding, item protection, bank-sort compatibility and optional Ellesmere Edit UI integration.

# 0.9.10

- Filter Ellesmere detached-chat mover registration using actual configured/open slot metadata, rather than UIManager's initialized flag.
- Exclude unused built-in slots, retired temporary frames, docked tabs and conversations already inside Whispers groups.
- Remove mover registrations and settings links when a window closes. Preserve existing chat tabs and history.

# 0.9.9

- Remove the main chat mover's 20 px magnetic edge snap; retain hard screen boundary clamping.
- Register chat, active detached chat windows and Whispers groups with the optional Ellesmere Edit UI API, including movement, width/height controls and element-options links.
- Use Ellesmere movers during its session without duplicate Sunder overlays, preserving minimized/hidden window state and restoring standalone layout mode afterward.
- Support save/discard, dynamic window registration and deferred combat cleanup. Keep the standalone editor when Ellesmere APIs are absent.

# 0.9.8

- Add a bank-sort compatibility path for native bank cleanup rejecting unrelated backpack protection locks.
- Suspend only Sunder-owned backpack locks during the synchronous bank-sort request and immediately restore them, including on errors. No timed unlock window, bag-sort override or foreign-lock release.
- Preserve native return values and safely remove only our wrappers when the feature is disabled.

# 0.9.7

- Remove the top black gradient and its controls entirely.
- Replace separate message insets with one shared Content padding setting, defaulting to 12 px.
- Apply shared body spacing to chat, native Whispers, sample conversations, people lists, editors and toaster text while preserving compact header metrics.
- Retire saved top-shade and per-chat padding settings on upgrade.

# 0.9.6

- Add independent left/right/bottom message padding, defaulting to 12 px, without shifting chat headers or editors.
- Add a mouse-transparent black top gradient that fades with message content. Height and strength are adjustable or can be set to zero.
- Add controls under Chat → Appearance → Surfaces & colors, shared by native chat and Whispers conversations.

# 0.9.5

- Retire the separate Favorites window, roster, routing toggle and launch actions. Favorites live in the main Whispers filters.
- Migrate legacy window state and order while preserving contacts, conversation history, custom groups and detached conversations.
- Keep `/sunder favorites` as a shortcut to the main window's Favorites filter.
- Update window settings and help to describe the unified behavior.

# 0.6.2

Sunder 0.6.2

Minimized title-bar conversation counts/icons now restore the window directly, including when the list is empty. The expanded-window count retains its conversation picker. Header navigation is parented to the permanent title bar rather than the sample/body panel, so collapsing the body cannot hide or disable restore controls. The minimized title can also be clicked to restore.

Minimizing now includes already-unread conversations in the waiting stack, not just messages arriving after collapse. The stack lives independently above the window and has explicit clickable rows. Each row expands the window, selects its person and reveals that person's selected row after the restore animation. New incoming messages update the same person's row. The stack grows upward with animated height, row position and opacity.

Keep waiting previews until read is enabled by default under Whispers > Window & Visibility. Disable it to use the configured preview duration. Preview enable/disable, row limit and dismiss controls remain available. Reading or dismissing removes the relevant preview; all sample rows are cleaned up with the test, including detached sample hosts. Nothing from sample conversations is saved.

Collapsed list viewports no longer receive inverted top/bottom bounds, and the sample body is explicitly hidden while minimized. Header visibility is restored on every transition. Legacy collapsed geometry is healed on restore, and a minimized height cannot overwrite the saved full window height.

Validation: in-game reproduction of the original thin-strip state, repeated populated/empty minimize and restore actions, three upward waiting rows, click-to-open Torin, and restoring via the unread-count button. Automated checks cover six repeated cycles, body-independent header/tray parents, waiting-row seeding and persistence, correct-person selection, empty-count restore, collapsed-geometry recovery, scrollbar/background/native editor/history regressions. No real whispers were sent.

# 0.6.1

Sunder 0.6.1

Overflow in the people list now reveals a slim, proportional scrollbar with a wider grab area. It supports dragging, wheel input and subtle above/below end indicators. It hides when all people fit, when minimized, or when using the tab layout. Header paging and search remain available.

The Whispers body now paints one full-width, full-height surface across the people and conversation columns. It uses the existing chat background color, opacity and edge-fade proportions without restarting gradients at the column boundary. Column gradient fragments are explicitly retired, and grouped native message rows/gap fillers defer to the common surface. Text and controls retain their opacity.

Minimized incoming previews are now an explicit feature rather than relying on exposed body content. A compact stack grows upward above the minimized bar, with the latest person nearest the bar. Each person gets one row; later whispers update that row. Clicking restores the window, selects and reveals the correct conversation, and uses the existing selection highlight. Each row also has a dismiss button.

Whispers > Window & Visibility includes Show incoming whispers above minimized windows, Maximum minimized whisper previews (1-5, default 3), and Whisper preview duration (5-60 seconds, default 20). Stacks animate height, row movement and opacity, and expire gracefully without marking messages read. Only session references and text are retained; preview content is never saved. Test cleanup includes preview stacks in retired/detached sample hosts. Protected native content uses a generic notification rather than attempting to expose it.

Validation: Lua 5.1 regression checks for proportional thumb geometry/dragging, overflow end cues, no-overflow hiding, continuous surface bounds and native background suppression, bounded upward stacks, duplicate updates, sample/native click-to-restore selection, option off, expiry/unread preservation, detached sample cleanup, redocking background reset, editor bounds, saved real-history limits and the existing conversation/simulation/layout checks. The existing screen was inspected; post-reload visual verification is still pending.

# 0.6.0

Sunder 0.6.0

Whispers now defaults to a two-column workspace below a distinct window title: people on the left (30%) and the selected conversation on the right (70%). Click a person to read their conversation. The native chat renderer, smooth scrolling and individual editor remain in the right pane. Shared chat typography, subtle header gap, borderless fading surfaces and window controls are retained.

The people list scrolls vertically with the mouse wheel or the header's up/down paging controls. The all-conversations button still provides search and jump-to-person. Pinning keeps people first. Name/unread/recent sorting, selected-person reveal, unread badges and inline star/pin controls work vertically. Drag names to reorder or move between regular group lists/headers, with a horizontal insertion marker and top/bottom edge scrolling. Favorites remain excluded from cross-group dragging; use the star to route someone there.

Favorites uses the same conversation list. Active conversations appear first, and saved people without an active conversation appear below without duplicate names. Selecting a saved person opens their native whisper conversation without sending a message.

Appearance > Whisper windows > Conversation layout switches between People list & conversation and the previous Conversation tabs. Selection and manual order are retained. People column width is adjustable from 25% to 45%, with a 30% default and minimum readable widths. Existing custom names and saved conversation data are preserved; old default Messages / Messages N labels display as Whispers / Whispers N. Visible window, menu, minimap and settings labels now use Whispers. Internal saved-variable names and existing shortcuts remain compatible.

Minimized bars retain unread/navigation controls and existing smooth collapse/restore behavior. The five-minute scenario supports the new list: staggered arrivals, two-way conversations, quiet fade periods, Favorites/detached routing, pin behavior, automatic cleanup and the independent countdown.

Validation: Lua 5.1 regression checks for native/sample pane bounds, 30-person vertical lists, paging and selection reveal, sorting/pinning, drag insertion and edge scrolling, real drag transfer between columns, Favorites roster deduplication and offline people, layout round trips, default-name migration, the complete five-minute scenario, editor focus/bounds, appearance schema and shared fades. In-game visual verification remains outstanding.

# 0.5.1

Sunder 0.5.1

The five-minute message test now stages new conversations instead of repeatedly appending random incoming lines to an already-populated inbox. People arrive in three waves, hold coherent two-way exchanges, and return for final replies. At the default 10 people this produces 120 lines: 60 incoming messages and 60 outgoing replies. Larger configured sample counts remain supported. Only incoming messages play notification sounds.

Quiet intervals exercise the temporary 12-second idle timeout and the selected fade duration. New incoming messages reveal faded windows; replies continue in the same person's Favorites/group/detached destination. Pinning, hovering and minimizing retain visibility as before. Explicitly closed windows are respected.

A compact status pill above Messages displays the remaining time, current phase and a thin progress line. It stays visible even when Messages fades and has a stop/clear icon. It does not add height to message-window headers. The tooltip explains the sequence and visibility rules.

All test content and scenario state remain session-only. Stop/clear, five-minute expiry and real incoming whispers clean up the scenario and timer. Previous window states are restored. Reload discards the simulation without resuming it.

Validation: full simulated 300-second timeline, staggered arrivals, all 120 messages, incoming/outgoing balance, three quiet fades/revivals, countdown visibility, Favorites and detached routing, minimized unread totals, pin/unpin behavior, stop control, incoming-only sounds, expiry, saved-state isolation and existing styling/history regression checks. In-game visual verification remains outstanding.

# 0.5.0

Sunder 0.5.0

Minimized Messages and Favorites retain their header controls, unread indicators and conversation navigation. Matching compact headers also retain their person tabs; selecting a conversation restores its window. Custom two-row styling retains a compact conversation counter on the minimized bar.

Collapse and restore animate height with smooth acceleration/deceleration and fade the body independently of the interactive header. Top/bottom collapse anchors and saved full heights are preserved. Animation handlers are removed when complete or interrupted; clipping is limited to the transition so conversation pickers remain usable outside the header.

Whispers > Samples & testing now includes Run five-minute message test and Stop test and clear all samples. The test sends messages among the sample people in 30-second bursts with quiet periods, using a temporary 12-second idle delay and the selected fade duration. Hover, pin, minimize, move, favorite and detach remain available. Test windows reappear on the next generated message unless explicitly closed. The temporary fade rules apply only to sample windows, allowing visibility testing without changing saved preferences.

The scenario clears all sample data after 300 seconds, on explicit clearing, or when a real whisper interrupts it. Sample messages, people, favorites, pins and scenario state remain in memory only. Previous open/minimized window states are restored when testing ends. Reload also discards samples; no test resumes automatically.

Validation: Lua 5.1 regression suite including Favorites minimized counters, header tabs/controls, intermediate animation alpha and height, interrupted transitions, burst/quiet/reveal behavior, expiry, cancellation, window-state restoration, real-whisper interruption, editor focus, saved real history limits, shared styling and surface fades. Live in-game visual verification remains outstanding.

# 0.4.2

Sunder 0.4.2 removes the extra Messages header padding below the centered tab labels. Matching Messages headers now use the chat tab-row height, retaining the shared header/body spacing setting for native conversations and samples. Custom window styling remains unchanged.

# 0.4.1

Sunder 0.4.1 makes pinned conversations move to the front and stay ahead of unpinned tabs through every sort and drag operation. Pinning still prevents inactivity hiding. Pin order and state persist for real character conversations.

Messages, Favorites and custom groups now use a single compact header by default when matching chat styling: title, person tabs, paging, unread count and essential window controls share one row. Shared typography, backgrounds, fades and the subtle body gap remain intact. Right-click a person tab or window title for additional actions. Appearance > Message windows > Single-row Messages header restores the separate tab row if desired.

Validation: Lua 5.1 regression checks for pin ordering, saved order, drag boundaries, sample selection, content insets, compact navigation, fallback layout, editors, window persistence, shared styling and fades.

## 0.4.0 — Conversations you can arrange

- Unified message titles and tab labels with the rendered native chat header font, size, flags and shadow, clearing explicit font overrides left by optional skins.
- Added drag ordering within message groups, an insertion marker and edge scrolling. Cross-group drops insert at the chosen position. Favorites can be arranged internally while remaining excluded from cross-group drag transfers.
- Added one-time sorting by name, unread count, recent activity or pin state to title/tab/window menus and Windows & Favorites settings. Sorting preserves the active conversation and reveals its tab. Native character conversation order is remembered per group across reloads; sample order stays session-only.
- Moved pin controls beside individual names, next to favorite stars. Removed the duplicate pin/favorite controls from the visible header toolbar. Native pin changes are saved immediately.
- Replaced marked test names/messages with 30 distinct names and natural two-way exchanges, including replies from You, quieter outgoing text, shared sender accent, timestamps and an unread boundary when opening unread samples.
- Removed Preview from visible window titles, tab names, conversation text and the footer. Sample provenance remains available through settings and the title tooltip. Samples never create recipients or send whispers.
- Added right-click title actions and long-name tooltips; retained unified borderless styling, native editors, smooth chat scrolling, resizing, minimizing, Favorites and group transfer behavior.
- Validated exact font copy, native order save/restore, sorting, drag insertion/edge scrolling, pins, sample formatting/isolation, editors, history and persistence. Checked inline pin, within-window drag and alphabetical sorting in game.

## 0.3.9 — Chat-matched Messages by default

- Messages, Favorites, custom groups and previews now follow chat styling by default. Existing custom values remain saved and can be restored by disabling Match chat styling under Appearance > Message windows.
- Shared header fonts, icon sizing/opacity, label/accent colors, background/header colors and opacity, edge fades and header/body spacing replace the previous separate default theme.
- Compact headers and conversation tabs, borderless surfaces, unboxed toolbar/navigation buttons and fine selection accents preserve the original chat aesthetic. Grip, minimize, resize, groups, favorites, pins, detaching and tab navigation remain available.
- Removed double background tint behind native conversations: their own scrolling chat backgrounds render directly, while empty/preview/Favorites surfaces use matching shared backgrounds. Headers and conversation strips remain distinct from the message body with shared spacing.
- Added live inheritance for shared font, color, icon and spacing changes. Custom-only controls are clearly disabled while following chat.
- Kept long conversation names on one line and added full-name preview tooltips.
- Validated unified and custom modes, Favorites, background ownership, minimize geometry, preview interactions/navigation, persistence, editors and resize. Inspected compact minimized/expanded and populated preview windows in game.

## 0.3.8 — Unified appearance and quiet chat headers

- Added a global Appearance section with Design & preview, Typography, Chat headers, Surfaces & colors and Message windows pages. Moved shared text controls out of feature-specific pages without changing saved values.
- Added subdued chat title icons, automatic Guild/combat/conversation roles, per-tab icon overrides, adjustable icon spacing/opacity and a fine selected-tab accent. Optional hover wash and text-only/refined header presets preserve existing fonts, geometry and scrolling behavior.
- Decorations belong to the native chat tabs, inheriting their dock, clipping and fading. Native conversation identity icons are preserved. No added scroll animation, title bar or per-frame decoration timer.
- Unified Messages titles, marks, selected conversation tabs and borders with the chat selection accent and optional Ellesmere integration.
- Added opt-in Messages background/header edge fades using the shared chat fade distances, independent background opacity and fully opaque text/controls. Covers Favorites, custom groups and previews, with solid fallback.
- Added /sunder appearance; retained global move/resize controls across settings and shortcuts from Chat/Whispers. Removed the redundant Whispers Appearance page to reduce tab crowding.
- Verified real configuration ownership, saved-setting preservation, shared gradient bounds/opacity, icon states and overrides, editor/resize behavior, preview navigation and window persistence. Inspected the global settings and slim chat headers in game.

## 0.3.7 — Typography and global window layout

- Added Whispers > Appearance: inherited/custom interface fonts, title/tab sizes, outlines, toolbar icon size, header padding, button spacing and conversation tab width/height/padding.
- Exposed shared chat message font, size, outline, line spacing and message padding on the same page. Changes also update local previews.
- Header, minimized height, tab navigation, drag targets and content layout use shared metrics. Larger toolbar controls reserve a readable title area; resizing respects this minimum.
- Removed the conversation subtitle branding and renamed the mover dialog to Window layout.
- Added one shared move/resize toggle throughout settings, including Ellesmere pages and standalone fallback, replacing the old Chat-only action.
- Verified typography fallbacks, high-size layouts, previews, tab navigation, open/minimized restoration, editors, resize and settings schema.

# 0.3.6

- Remember open/closed and minimized state for Messages, Favorites and custom groups per character.
- Restore empty open groups after reload/login.
- Prevent restored conversation tabs from reopening explicitly closed groups.
- Preserve state through shutdown and temporary feature disabling.

# 0.3.5

- Evenly spaced conversation navigation: matching arrow buttons, consistent gaps and outer padding.
- Separate, vertically centered inbox icon and count with a wider hit target.

# 0.3.4

- Permanent conversation paging arrows and count button outside the clipped tab strip.
- Searchable conversation picker with unread/pinned/favorite prioritization.
- Offscreen-unread indicator, selection reveal and bounded scrolling on resize.
- Shared navigation for real and preview conversations.

# 0.3.3

- Clickable favorite stars on each conversation tab.
- Interactive preview pinning, favorites, detaching, group moves and tab dragging.
- Ten distinct sample people by default, with configurable history size.
- Clear all samples across groups and detached sample windows without changing real contacts or conversations.

# 0.3.2

- Balanced header padding with separate grip, icon and title spacing.
- Per-window collapse edge: top/downward expansion or bottom/upward expansion.
- Shared Messages/Favorites/group background color, background opacity, title opacity and border opacity controls.
- Background transparency preserves text and control visibility, with or without Ellesmere.

# 0.3.1

- Direct title renaming for regular message windows, including Messages.
- Drag conversation tabs between regular group headers; Favorites excluded.
- Permanent dotted move grip, independent of resize lock.
- Eased minimize/restore, preserved full size and accurate unread state.

# Sunder changelog

## 0.3.0 — 2026-11-09

- Replace text-character window controls with original antialiased icon artwork,
  tooltips, hover/press feedback and disabled states. Add a dedicated header,
  selected-tab styling, themed underline and illustrated empty states.
- Add independent named message groups with separate selection, editors,
  position, size and visibility, unified move/resize locks and a window switcher.
- Add Favorites with remembered character contacts, an independent window and
  optional automatic routing. Reopen a favorite's conversation without sending
  anything. Battle.net favorites remain session-only; pins remain independent.
- Move conversations between groups, the main chat dock and detached native
  windows while preserving scrollback. Remove groups by returning chats to Messages.
- Add Windows & Favorites settings and /sunder favorites.
- Pool removed window shells and contact rows; cache unchanged tab labels,
  badges, title and styling. Keep automatic sound tests out of chat output.
- Use Ellesmere's supported shell, font and tab styling with standalone fallback.
- Validate group transitions, editor ownership, favorites, geometry, locks,
  protected moves and frame reuse in tests; inspect icons, groups and menus in WoW.

## 0.2.2 — 2026-11-09

- Fix Messages preview's repeated font-rendering errors on the Forever client.
- Generate 12 sample conversations with 40 messages each by default; configure
  up to 30 conversations and 200 messages per conversation.
- Generate incoming batches of 5–200 messages (50 by default), with one sound per batch.
- Add Clear all sample data, clearing rendered text, sample conversations and
  automatic generation without modifying real whisper history.
- Report sound playback success or failure during sound tests.
- Verify rendering, incoming batches, tab switching, scrolling and sample cleanup
  in the running game; add a regression check using Blizzard's font mixin.

## 0.2.1 — 2026-11-09

- Keep Messages window open by default, including when empty, until explicitly closed.
- Start a fresh visibility interval on manual opening when timed fading is selected.
- Add Preview & testing: three seeded local conversations, unread badges, timestamps,
  repeatable reset, test notifications, optional sound and automatic notification intervals.
- Keep preview data outside native whispers and saved history; disable real Reply,
  Pin and Detach controls while previewing and stop on real conversation activity.
- Keep preview sounds separate from real notification cooldowns.


## 0.2.0 — 2026-11-09

- Add the Whispers feature with four settings pages: Conversations, Window &
  visibility, Sounds, and Display & history.
- Route native per-person conversations to main chat tabs or a separate Messages
  window. Support character and Battle.net conversations, individual editors,
  duplicate suppression and GM-message exceptions.
- Keep main/hub/detached transitions, pooled conversation identity, per-window
  sizing/position, unified locks and scroll position consistent.
- Add unread badges, pins, reply/detach/search/copy actions, overflow scrolling,
  mark-all-read and close-read-unpinned controls.
- Add inactivity fading, hover/typing/unread/pin protection, incoming reveal and
  optional automatic selection that doesn't interrupt active text input.
- Bundle two original chimes; add SharedMedia/custom paths, preview, output
  channel, throttling, DND/combat controls and optional native-ping replacement.
- Add independent conversation timestamps and bounded character history with
  original arrival times. Never persist Battle.net conversation identities/text.
- Add /sunder whispers, /sunder messages and a minimap Messages shortcut/unread count.
- Preserve standalone fallback and native Ellesmere configuration/skin integration.

## 0.1.1 — 2026-11-09

- Show editors only while typing, with the existing background and message-space animation.
- Keep native per-window input routing without permanent inactive IM editor boxes.

## 0.1.0 — 2026-11-09

- Fork the customized Glassy 1.9.7 chat foundation into an independent addon.
- Keep main/detached chat movers, resize handles, unified locks and individual editors.
- Correct editor-area overlay coverage and unused Combat Log toolbar padding.
- Add a minimap launcher with saved position, visibility toggle and tooltips.
- Add Home, Chat, addon-wide profiles and About; register future features through
  a shared configuration schema.
- Use native EllesmereUI configuration pages when available, with standalone fallback.
- Retain optional Ellesmere window skin, accent and default-font integration.
- Migrate Glassy settings once without sharing nested data or running both renderers.
- Forward all event payload arguments so editor ownership reaches subscribers.
