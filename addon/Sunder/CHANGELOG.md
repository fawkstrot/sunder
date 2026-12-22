# Unreleased

- Chat titles and member lists now follow chat text by default. Under **Chat → Appearance → Typography**, choose a separate font or size for either one. Select **Match chat** to reset just that choice.
- Chat headers use 12-pixel icons and a new speech bubble. The buttons keep their full click areas.
- Member lists stay clear of the bottom frame. Guild and Party/Raid hide slivers of rows as you scroll.
- Raid Chat shows subgroup messages with a **[Party]** label. Using `/party` still sends only to your party. General keeps messages the group window doesn't show.
- Outside combat, drag the divider beside the expanded people list in an unlocked Whispers, custom group, Guild or Party/Raid window. Two small arrows follow your pointer. Release to save the width for that window or double-click to restore automatic sizing.
- In **Whitelist**, enable **Auto-accept party invite suggestions** for a trusted character. When you lead a party, Sunder can approve players they suggest through WoW. Direct invitations and reset requests have separate permissions.
- `Sunder Reset` now addresses the requester in party chat. The first reply flags a needed leadership transfer and recommends a wait near the hourly limit, before anyone logs out. The result or cancellation waits for the requester to be back online.
- The shield on Home and Ellesmere Quick access now has a transparent background.

- Editing a pasted profile string now disables both import actions until you click **Accept** again. A pending confirmation can no longer apply an earlier string. After editing the name, press Enter before choosing **Import as new**.
- The colored edge in Whispers marks only the selected person. Unread conversations keep their badges. Guild and Party leave more room for messages below the caption.
- The minimap’s **Chat windows** menu groups General’s actions under its name. Visibility explains which windows dim, Messages names phrase filters in the menu, and Stun Meters identifies your current target and optional focus.

- Sunder now has one settings window. Open it with `/sunder` or choose **Sunder → Settings → Quick access → Open Sunder settings** in Ellesmere. Ellesmere search lists the shortcut. Use Sunder’s menu for individual options. Edit UI still opens the relevant Sunder page, and optional fonts, accents and window skins remain available.

- Changing chat text size updates wrapped messages immediately. Narrow Guild and Party captions shorten on screen and show the full text on hover. Guild information tabs, member details and conversation tabs stay legible after resizing.
- Window menus identify the current window. Whispers leaves out redundant moves. Copy messages and Diagnostics start at the top left.
- **Chat → Windows** puts the window name, width and height together. Open **Position and collapse** to center or place one window. **Layout tools and size limits** groups Edit layout, Show all windows, shared minimums and the optional Ellesmere Edit UI link.
- **Match size…** now shows the selected window, the source and the resulting dimensions together. **Copy once** is the default. Turn on sync to link width, height or both. The action and **Cancel** return to the selected window.

- The redesigned menus and window controls now use the game language in German, Spanish (Spain), French, Italian, Korean, Brazilian Portuguese, Russian, Simplified Chinese and Traditional Chinese.

- Settings now line up categories and indent their pages. Home shows the active profile and eight icon shortcuts, including window and appearance settings. Help & about groups commands by task and includes diagnostics. Profiles separates switching, transfer and maintenance.
- Item Protection distinguishes saved copies from active locks and has one bag padlock setting. Whitelist shows permissions and removal for the selected character.
- Fishing shows the active key action and reveals gear, macro and lure settings when needed. Auctions lists the watched items and accepts minimum profit in gold, silver and copper.
- Nameplates separates friendly display, plate overrides and world graphics. Stun Meters puts preview beside the tracking status and lets you search by spell name or rank ID. A pending filter reset can no longer clear a different profile.

- Window dimensions and Fishing controls catch up when you leave an unchanged field. Pending edits stay intact. Phrase filters appear below the button that reveals them. Watchlists wrap, and multiline editors show saved text from the top left.
- Windows and Visibility use the same names for each room. A single matched dimension leaves related actions together. Appearance shows the active frame below the Automatic choice. World and camera links directly to Plate overrides.
- Windows is the first page under Chat. Appearance previews font, color, padding and frame changes. Messages collects timestamps and keeps active phrase filters visible. More options open in place without changing saved values.
- Visibility combines combat and idle dimming, native fading and the Normal, Reduced and Off motion choices. Whispers now owns its conversation layout. Find Guild and Party & Raid next to it, and open Help & about → Practice for sample chat.

- New profiles show class-colored party and raid health bars on accessible friendly plates. Choose your raid subgroup, adjust width and height or compare with Blizzard bars in dungeons. Existing disabled profiles stay off.

- Open rooms, search and saved conversations from Home or the minimap menu. Home also opens favorite contacts. Settings step aside when a window opens. Key bindings, commands and shortcuts now use readable names. Updates between numbered builds show the new version notice.
- Item Protection, Fishing, Auctions and Stun Meters each have a reset that explains its scope. Profile transfers preserve the main Whispers title and optional preferences. A confirmation cannot silently switch to a different profile.
- Sort open conversations by displayed name, unread count or recent activity. Long Whispers lists keep their place. A recycled row cannot redirect a pending action. You can read and close an existing Battle.net conversation while presence is unavailable. Search and practice stay readable in compact windows. Samples stay separate from real contacts and groups.
- Room creation leaves reserved General and Combat Log slots intact. Party Chat respects manual-only mode after combat and handles unknown member levels. Opening Previous groups keeps live Party unread counts until you return to live chat.
- Item Protection reports a saved lock that needs attention. Auction recommendations update after purchases and market changes. Fishing, Nameplates and Stun Meters give clearer feedback about unavailable settings.

- Party reset confirmations now address the requester by name and show the server time of the reset when they return. On Forever, Sunder warns at four and five confirmed resets of the same dungeon for that player in a rolling hour. The estimate only includes resets this character handled.

- Type a few letters in Whitelist and press Tab to complete a name from whisper contacts, friends or rosters. On Forever, full names work with or without `-Forever`. Existing grants carry over. Party requests accept `sunder reset` in any capitalization and explain why a request could not start.

- Grant individual characters permission to auto-accept group invites or request an instance reset in party chat. Sunder acknowledges the request once, resets as soon as the requester is offline and you have leadership, then posts the results after the requester reconnects.
- The Whitelist character picker shows “No characters yet” when empty and “Select a character” when a saved character needs to be chosen.

- Show an identified Battle.net friend's WoW character name directly in Whispers. Resolve game sessions when Battle.net's primary presence is the desktop app, handle native account-name tokens in sender links, and retain receipt character names across transcript rebuilds and saved history.

- Fishing Mode can now use your fishing key to apply a missing lure. Enable it with `/sunder fish lure on`. Choose the best available bonus or a specific lure, see the remaining time and get a low-stock warning. If your chosen lure is unavailable, the key still casts.

- All history search now combines matching journal and room copies of Party messages and whispers even when their sender labels differ.

- Prefer the verified native Battle.net account target when replying from a short name. Show an on-screen and chat warning when Battle.net reports an undeliverable whisper and include its timing in `/sunder debug`.

- Keep dimmed Whispers selected for Enter and allow replies to a verified Battle.net recipient while profile details are unavailable. The debug report shows the last reply channel and outgoing whisper event.

- Distinguish Battle.net conversations from character whispers, verify account identity during reply and history replay, and reduce friend-list scans while saving.

- Fixed repeated Lua errors in chat when date dividers appear alongside messages with restricted layout data.
- Fixed Battle.net whisper recipients when selecting a live conversation or reopening saved history on WoW Forever.
- Chat windows dim to 5% in combat by default, with the Combat Log exempt. Customize combat, idle and normal opacity, switch idle dimming on or off per window, and choose whether hovering or new messages restore visibility.
- Reorganized Sunder settings into named sections visible in both the standalone panel and Ellesmere. Whispers groups have direct controls, and legacy message fading lives on its own page. Open `/sunder opacity` to go directly to the new controls.

- Fixed General falling behind during rapid chat bursts. Incoming lines stay within the live scroll animation's range, and new rows appear only after layout.

- Added Stun Meters, an opt-in countdown stack for crowd control on your target and optional focus. Track effects across classes, distinguish your effects by color and label, choose growth and ordering, and filter known abilities by class. Open `/sunder stuns` to configure it or try the sample encounter.
- Fixed live Stun Meters startup on Forever. The aura stack now uses the Blizzard frame type and subscribes after its layout is visible. Tracking shows a status message if native startup fails.
- Stun Meters defaults to a framed cast-bar style with textured source colors, a drain spark and a fixed countdown readout with tenths below five seconds. The original Compact style remains available.
- Stun Meters can show compact crowd-control bars under visible enemy nameplates, with optional target and focus deduplication. Preview the layout without a target from the Enemy nameplates settings.
- Added Auctions for WoW Forever faction houses, enabled by default. The scan results rank relist candidates and below-vendor deals, show current price tiers and baseline progress, and refresh while open. The trade log matches player-confirmed buys, postings, and collected auction mail to trial lots.
- Open **Window settings** to see and edit the current dimensions. Choose **Match size…** to copy another window once or keep following its width, height or both. **Copy size to…** lets you select several destinations. Locking a window pauses its matches.
- Chat windows use a fixed 28-unit title bar and a shaded lower seam. Bronze mode uses Blizzard's native header art when available. Removed the header gap and title-bar presets.
- Simplified chat headers with unboxed icons and one reversible collapse arrow. Open the window menu to lock, arrange or configure a window. Less frequent actions move into the menu at narrow widths.
- Drag the title bar to move a chat window. Header unread counts fit between the title icon and name, with a dim zero and a slow gold pulse on new unread messages.
- Added a shared Aged bronze chat window frame that follows Ellesmere's Forever look by default. Choose the bronze or neutral frame directly in Appearance.
- The bronze frame also follows mixed Ellesmere setups when the damage meter or minimap uses Forever.
- Clipped bronze window backing to the same angled corners as the rim, including collapsed title bars.
- Delete custom Whispers groups from their title-bar menu. Their conversations, drafts and history return to Whispers.
- Sending a whisper selects and reveals its conversation. Confirmed-online names stand out in one flat people list. Incoming Battle.net whispers prefer the sender's online WoW character when available, with replies routed to the same Battle.net account.
- Search live and saved chat through a title-bar magnifier, Ctrl+F over chat, or `/sunder search`. Browse newest-first results, switch scopes and copy a result or page.
- Enter follows the explicitly selected chat and restores its recipient or channel. The slash shortcut opens General for commands.
- Fixed invisible native chat buttons blocking mouse input over the game world.
- Skip empty WoW Forever chat messages before adding timestamps, including when rebuilding scrollback.
- Guild Chat repairs missing native subscriptions and suppresses General duplicates only while its receiver is ready.
- Guild Chat remembers recent messages received while its room is closed and shows them when reopened.
- Nameplates adds optional native distance, visibility, opacity, scale, world graphics and camera controls with current and inherited setting feedback.
- Fixed a blank settings window and an error in the Friendly display size readout.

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
