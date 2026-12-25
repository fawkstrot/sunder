# Whispers history

## Behavior

**Unread** filters the list. The conversation you were reading stays open. When you start a reply from that conversation, Sunder returns to **All** and shows the recipient in the editor. Other conversations keep their unread counts.

Whisper previews share a single frame, use message text and wrap once. A gold star in a Battle.net preview can reflect a favorite character verified at delivery. The account keeps its own favorite setting. Switching characters later cannot move the star to another sender. If the game cannot identify the character with confidence, the preview uses only the account favorite.

In **Chat → Whispers**, choose **Whispers window**, **Tabs in main chat** or **Regular WoW chat**. Under **History**, choose **Manage history…** to review reopening limits and deletion. **Chat → Messages** has the shared timestamp switch and separate Whispers settings. Use `/sunder history` to browse the character's conversation log and `/sunder search` to search current and recorded chat.

The people list keeps a bounded pool of saved rows. Scrolling to an older contact keeps that position through ordinary refreshes. A row press, drag, menu or confirmation must still identify the same recipient when the action finishes. Closing a conversation keeps its retained messages. Confirmed deletion targets that transcript only. Replacing a group or opening a new transcript under an old key invalidates any pending destructive action on the previous one.

Live Battle.net routing can use a native recipient that resolves to the same account ID already verified in the current connection, including one confirmed by an incoming event. A reconnect clears this confirmation. You can still read or close an existing pane with the same accessible target while presence is unavailable. Sunder blocks actions that need a verified recipient until identity is confirmed again. If a lookup identifies a different account, losing presence afterward keeps that pane blocked until Sunder can verify the original identity or the pane is replaced. Durable history still requires the full BattleTag.

Identified WoW characters appear by character name in Battle.net rows and notifications. The BN prefix is reserved for the fallback account label. Hover the row or open the conversation picker to check the full BattleTag. Character whispers from the same friend have their own recipient, history, favorites and unread state. If the account cannot be verified, reopen it from Friends.

Click a live conversation and press Enter to reply to that person. Sunder uses the conversation's native character or Battle.net recipient even after another command changed the editor's channel. Incoming messages and automatic window restore do not take over Enter.

When you detach a conversation, you can keep reading it alongside the one in Whispers. Each keeps its own draft. If you’ve scrolled back, detaching preserves the unread count.

Battle.net replies use the current native account name token. When reopening saved history, Sunder matches the full BattleTag against the current friends list and waits for a resolvable recipient. The saved identity stays tied to the full BattleTag across sessions.

New incoming Battle.net whispers in the dedicated transcript show the sender's online WoW character when Battle.net provides one at receipt. Sunder checks the sender's game session, including when the desktop app is the primary account presence, and uses the event's character GUID when available. The sender link still opens the Battle.net contact. The observed name is retained separately in saved history and across renderer rebuilds. Older lines without an observation and ambiguous or unavailable character presence use the original Battle.net label.

Each filter uses one people list. Confirmed-online contacts are bright and offline or unconfirmed contacts are dim. Presence comes from friend, Battle.net and available guild or group roster updates. Sending a whisper reveals and selects the conversation without opening the editor.

To delete a custom whisper group, open it from **Chat → Whispers → Whisper groups…**, then choose **Delete this group** in its window menu. Confirming moves its conversations back to Whispers and keeps their history, favorites, and drafts.

Use **Minimize to General** for the main Whispers window or for Guild while you’re a member. Closing an individual conversation still saves its history. **Close** remains available for Party and Trade.

History belongs to the current character. Closing a conversation hides its pane and keeps its transcript. Closed conversations with retained messages remain discoverable in All. Contact-only favorites remain in Favorites until real messages exist. Reopening does not send a message or focus an editor automatically. New incoming whispers can reopen their existing archived transcript.

Right-click a person for **Browse / search saved history** or **Delete saved history…**. Deletion asks for confirmation and closes an open conversation before removing its transcript. A later new conversation with that person starts new history. Favorites/contact membership is separate from deleting message history.

The message search window browses the newest saved messages when the query is empty and searches the full retained transcript as you type. Each page shows up to 30 read-only results with source and date. Click a result or use Copy page to select its text for copying. Choose **Show context** beside a result to read up to two messages before and after that exact occurrence in the same conversation. **Back to results** restores your query, page and scroll position. Reading context leaves conversations closed, unread counts unchanged and saved messages intact. When the conversation cannot be identified reliably, you may see only the matched line. This includes away and busy replies with no sender ID.

## Retention and performance

The open-tab checkpoint and durable archive have different limits:

| Store | Default | Configurable bounds |
| --- | --- | --- |
| Recent lines loaded into a reopened native pane | 100 per person | 20–200 |
| Conversations reopened after reload | 20 | 5–50 |

The durable Whisper archive keeps people and messages until confirmed deletion. At an estimated 4 MiB, **Review history** appears in chat once per store per session. The link opens Whispers settings, group settings or the character log. Recording continues. The two settings above control the cost of reopening native windows.

The renderer remains unchanged: only recently reopened panes create native/rendered messages. Closed transcripts are plain saved tables. Replay yields after at most 12 messages. Message-driven saves are coalesced over 0.2 seconds; the larger transcript is reread only for dirty/new native frames and unchanged transcript byte counts are cached, with an additional 10-second checkpoint and shutdown save. Archive merge preserves overlapping message sequences and genuine repeated messages. Original receive time and direction distinguish otherwise identical lines where the client supplies metadata.

WoW writes SavedVariables on normal reload/logout. Checkpoints update the in-memory database; they cannot force the client to flush account files to disk during gameplay. A client crash can still lose changes since its last successful write. This change cannot reconstruct messages already erased before installation.

## Architecture and migration

- `db.char.whisperTabs`: small open-window restore checkpoint, preserving placement, selection and scroll state.
- `db.char.whisperArchive`: durable transcripts indexed by kind plus lowercased character target or stable BattleTag. Imported by value from the existing checkpoint once; no account files are read by development tools.
- `UIManager` captures history before calling native `FCF_Close`; saving only after close would miss released/cleared native buffers.
- `WhisperTabs` guards the delayed startup restore from early native saves. Missing/offline Battle.net contacts retain their archive; browsing works without resolving a current account ID. Opening waits for an available native contact.
- Ordinary open/reopen lazily replays recent archived lines. Frame identity checks, cancellation on opt-out/forget, and per-frame replay guards prevent stale recipient reuse and double replay.
- Confirmed delete removes saved checkpoints and suppresses stale pending snapshots; the global Forget action clears both stores and disables future saving. Samples remain session-only and never enter either store.

## Identity audit — 2026-12-05

| Situation | Expected behavior |
| --- | --- |
| Character also belongs to a Battle.net friend | A character whisper uses the original character target, including any realm or surname. The account pane has separate history and favorites. |
| Friend switches characters or leaves WoW | Current labels may change. The native account recipient and full BattleTag stay authoritative. Historical sender labels use receipt observations. |
| Accounts share a short name | Compare full BattleTags and verified native account IDs. The picker and tooltip expose the full tag. |
| Account lookup fails or conflicts | A displayed selected pane warns on Enter. A conflicting event ID blocks account selection and archiving for that pane. Reopen from Friends. |
| Saved conversation resumes | Resolve the current account and check identity on every replay chunk. A missing friend leaves durable history available. |
| Native receiver missing | When WoW reports zero dedicated panes, allow the normal chat copy. |

The archive regression runs Blizzard's SendText excerpt against synthetic transport callbacks. It verifies destination and message count. Parsing and network delivery are outside that fixture. Native reply shortcuts still own their recipients. Sunder verifies selected recipients when opening the editor. Blizzard resolves the name again at submission. An outgoing echo is insufficient to confirm remote receipt.

## Validation

The CLI runs `tests/regression/work/test_archive.py` for startup-save ordering, timestamp restore, close/reopen, replay idempotence, separate archive/checkpoint limits, overlapping/repeated messages, confirmed deletion, retention beyond former count and byte limits and saved-history search. People-list coverage checks closed-person discovery, Favorites retention and identity-based reopening. Existing native input, routing, Battle.net, renderer and migration coverage remains enabled.

Live WoW Forever verification is still required: exchange messages, reload twice, close and reopen ordinary and favorite people, browse older saved messages, receive a new whisper from a closed person, and cancel/accept deletion. Repeat with detached/grouped and Battle.net conversations. Check that restored history neither generates toasters nor sends/focuses chat, timestamps and directions remain correct, and login/gameplay stays responsive. Automated mocks do not prove those native-client outcomes.

### Local validation result — 2026-11-11

The full standard suite passed, including seven behavior entry points, migration checks, temporary deploy/rollback/package checks and seven release tests. Native close-hook integration now verifies capture before release and preservation of the pane if capture fails. Replay coverage includes reuse of the same frame for the same peer while an older chunk is pending.

A synthetic Lua 5.1 archive of 100 people × 500 messages averaged **0.83 ms** for one transcript merge plus budget enforcement over ten passes on this development machine. The benchmark reused cached sizes for unchanged transcripts and merged a 100-line recent tail into one 500-line transcript. This measures that storage pass only, not full saving, client serialization, rendering, login time or in-game FPS. The original uncached pass measured about 6.67 ms and prompted the cache change. Both behavior checks and storage budgets passed afterward; native-client performance remains to be observed.

### User-reported live result — 2026-11-11

User reported “Worked great!” after the durable-history deployment and requested reload/close/reopen check. Record this as successful user-reported in-game validation on WoW Forever. The user did not enumerate individual scenarios; Battle.net, deletion, storage-limit and extended performance checks are not separately confirmed.

### Room presentation follow-up — 2026-11-11

Whispers now shares the Guild room's neutral one-pixel outline, darker compact people column, inset divider and shared draggable scrollbars. Rows have a font-aware 26 px minimum and selection follows the configured accent. A lower-right corner handle resizes the room directly; collapse and native scroll/editor easing remain cancelable. These presentation changes do not alter archive storage or retention policy.


Whispers title text and empty headers now drag like Guild Chat, with a persistent per-window position lock. All / Unread / Favorites occupy a separate full-width row above both columns. Horizontal edge fades paint above body backing. Archive behavior is unchanged.


### Reusable window theming

Whispers now uses the same WindowManager surface as Guild and native chat. Its former separate whisperSurface rendering path is retired; the internal alias points to the common body frame for transition compatibility. Common code owns blended backgrounds, outlines, header fill and sidebar divider. Explicit custom appearance overrides remain supported. History, favorites and archive behavior are unaffected.


Saved/archived people now have a real star button beside the name. Favorite actions update archive metadata and saved contacts together and refresh the active filter in place. Open-conversation stars also refresh after state changes and rebind their current frame callback on reuse; unfavoriting clears archived metadata so it cannot resurrect the favorite.


Whispers shows unread messages in the title, the Unread filter, the people list and the conversation picker. Hover the title count to see the number of open conversations. A soft gold glow behind the digits brightens on an arrival. Read rows hide the count. Only the Unread filter keeps a visible zero. Live and sample rows share their selection fill and highlight. Selected stars and pins stay filled after hover.


Use the chevron to collapse Whispers toward the saved edge or to expand it. While expanded, open the window menu and choose **Arrange window → Collapse upward** or **Collapse downward** to change direction. Double-click an unlocked title to maximize or restore its size. The General and Combat Log dock has its own collapse and maximize actions.

## People-list presentation — 2026-11-13

All, Unread and Favorites filter the same people list. Live and closed contacts share the Guild row component, with right-side filled favorite/pin controls and per-conversation unread badges. Ordering is pinned favorites, favorites, pinned, then the normal order. Closed contacts can be pinned or unfavorited before reopening. Pin state persists through reopen and restore, including for empty archives. Opening, pinning and favoriting remain separate actions. Organizing a row leaves unread state intact.

## Last-known player identity — 2026-11-14

Character-local whisperPersonDetails retains up to 200 learned contact class/level records across reloads. Fresh friend/guild/message data updates known fields; missing/offline level zero does not erase useful identity. Presence and guild public notes are not retained here. Closed and live rows share class-name tint and details. No fabricated levels, active inspect or /who. Details lost before this change cannot be reconstructed from plain transcript text; they return when the client supplies them again.

## Shared person favorites — 2026-11-14

whisperFavorites is the shared per-character contact store used by both Whispers and Guild member stars/cards. SetPersonFavorite synchronizes open records, archived favorite flags and startup snapshots before refreshing all real views. Guild-only legacy favorites merge once without replacing existing contacts; deleting the old preference table prevents later unstar resurrection. Guild changes do not erase personal favorites. A Guild star adds a saved Whispers contact without creating a native conversation, sending messages or marking anything read. Battle.net identities and session-only preview favorites remain separate from character-name contacts.

Migration also unions pre-existing character favorites saved only in archive/open-tab checkpoints once (sharedPersonFavoritesMigrated), before any shared mutation. This prevents an old Whispers-only favorite from remaining invisible to Guild, without repeatedly resurrecting a later unstar. Battle.net checkpoint entries are excluded from character-name contact migration. Added archive-only migration/idempotence regression.

2026-11-14 contact/conversation distinction: starring in Guild/Party adds a saved contact only to Favorites when no messages exist. All excludes empty favorite archives and active empty favorite contacts. First real incoming/outgoing text promotes it to All. Selecting an empty favorite keeps the Favorites filter and shows “No messages yet.” with Enter guidance; it does not send/focus automatically. Known display-name casing is retained with class/level metadata, avoiding lowercase legacy contact labels when native names are available.


Offline and unconfirmed Whispers names retain class color with shared .45 roster opacity. Presence is session-only and passive from current group, Guild or friends. Active and saved contact menus share eligibility-checked Inspect.


Open **Chat → Messages** in Sunder settings. **Use the same timestamps in every window** applies the chosen 12- or 24-hour format to live and saved messages across rooms. Turn it off for individual windows and a separate Whispers format. Receipt times and saved messages stay intact. Gray is the default display color.


All-chat timestamps are enabled by default, including existing profiles through a one-time policy upgrade. Show timestamps is the shared on/off switch, including Whispers; off remains off after reload. All-window scope retains the common 12/24-hour format.


Rendered Whispers use Name: message for incoming lines and message-only dim styling for outgoing lines. Shared TextProcessing owns this presentation; original native/history strings and identity/link payloads remain unchanged. Localized native templates and recorded directions determine labels, never body substring guesses.

WhisperWorkspace owns the open/minimized checkpoint for each workspace. Startup shows the remembered shell before applying collapse geometry and leaves the active native editor and conversation acknowledgement alone. Explicit Close records a closed window. A temporary hide of an open shell retains its checkpoint so a notification can show it in the same state when incoming visibility or keep-open is enabled. The shared tray still supports notifications above a closed workspace and acknowledges the sender when clicked.

Use `/sunder practice` and choose Whispers for a short, repeatable two-person exchange with quiet intervals, a background toaster, collapse and detachment. Use the labeled practice reply field for local drafts. For the separate five-minute preview, open **Help & about → Practice**.

Click the single speech bubble beside Whispers to find a conversation or expand a collapsed window. With unread messages, a gold count appears between the icon and the name. The count is clickable. A new unread whisper starts two swells of gold light over two seconds. A burst shares one cycle. If icons are hidden and the count is clear, click the title to find a conversation. Hover for the total number of conversations and any unread conversations outside the visible list. Sample conversations have a separate count. Drag the title or empty header space to move the window.

The [notification stack](../addon/Sunder/WHISPERS.md#manage-windows-and-alerts) shows whole rows. Scroll or use the arrows for more. Clicking a notification opens the matching conversation and jumps to the exact message if available, even when the text repeats. In **Normal** motion, an amber line briefly marks the message. **Reduced** and **Off** keep the unread glow steady and skip the marker.

Battle.net conversation labels resolve the current online WoW character through the account and game-session APIs and refresh on friend presence events. If several WoW sessions are active, the received character GUID can identify the sender. Offline, ambiguous and other-game accounts use the BattleTag label. Naming changes preserve the Battle.net recipient and stable archive key. Character and Battle.net conversations remain distinct routes.

## Calendar dates in conversations

Native conversations and read-only transcripts use centered muted date labels between short rules. A new day shows Today or Yesterday plus the month/day, or a weekday and calendar date. Older years include the year. A pause of at least one hour within a day inserts a time separator. Individual message times follow the existing display settings. The top visible message determines the pinned calendar date during history reading; returning to the newest messages hides it. Undated legacy messages form a Date unknown group. Dividers are presentation and never create saved messages, unread counts or native message IDs.

Known character names use the shared class-color policy in conversation labels, picker rows, cards, previews, tooltips and saved-history views. New checkpoints retain sender/class tokens per message and class metadata on archived contacts, separately from original text and receipt times. Native backfill carries these fields into the next save and renderer. Unknown legacy classes stay neutral. Class coloring does not change conversation identity, recipients, native link payloads or the plain-text copy action.

Whispers and each custom group remember separate people list widths for the main window and the floating room. Outside combat, unlock the window and drag the [divider beside the expanded list](WINDOW_MANAGEMENT.md#resize-a-people-list).

The body starts directly below WindowManager’s fixed title bar, with content padding inside the body. Shared minimum dimensions apply to normal and detached windows, restore and edit-mode sizing. Content may require additional room. Collapsed title bars keep their fixed height.

Click a Whispers or group name beside General to show that room in the main window. A gray name with no icon opens a closed room. The [live tab](WINDOW_MANAGEMENT.md#minimize-to-general) keeps its icon and shows unread messages in gold. Empty groups stay off the row. Main Whispers includes saved conversations in **All**, excluding conversations already open elsewhere. Right-click the bubbles for the full room list. Notifications sit above General when there’s space and below it near the top of the screen.

Choose **Pop out room** to float the room again. To put it back on the row, use the minus button, drag its unlocked title to General’s header or choose **Arrange window → Minimize to General**. Each character keeps this choice across reloads. Ending a simulation restores the previous tab state.

## Verifying whisper delivery on Forever

The regression harness sends ordinary synthetic replies through the native SendText fixture and inspects the transport, destination and body at dispatch. It changes the owner of a short alias between editor selection and submission, expires the native token while typing, and exercises character and Battle.net conversations that display the same character name. When available, the editor uses the account's verified native target even if the pane opened with a short name.

For an end-to-end release check, use two consenting accounts. On one account open both a character whisper and a Battle.net conversation with the other player. Send a distinct test phrase in each direction on each channel and compare the phrases and channels on the receiving client. Repeat the Battle.net reply after the friend switches characters and after reopening the conversation from saved history. Record the client build, channel, and pass/fail for each receiver. A missing phrase alongside a local outgoing event is still a failed live test. Capture the three session diagnostics before reload. Keep real names and messages out of test fixtures.

## Search across saved conversations

The title-bar magnifier searches a specific window or conversation. A selected Whisper includes both its live pane and saved archive. General and Whispers with no selection open **All history**.

`/sunder search` opens **All history**. Outside combat you can also press Ctrl+F over a transcript while no field has keyboard focus. This scope includes the character's conversation log, Whisper archives, Guild recall, current and previous groups, and the current session's Combat Log.

Search ignores case. Enter several words to match all of them, or use quotes around a phrase. Results highlight the matches and sort newest first across sources. Undated legacy messages follow dated results. Exact dated copies are combined when both sources refer to the same known conversation or group session. Distinct messages and repeated occurrences remain searchable.

All history also recognizes matching journal and archived room entries when one wraps the sender in brackets or uses the native whisper prefix. Matching uses the precise receipt time, message body and channel or whisper direction, with sender or peer identity. Each journal entry accounts for one archive occurrence. Genuine repeats remain searchable. This comparison runs when searching existing history and leaves saved transcripts intact.

Use the arrows to browse pages without restarting the search. Hover over a result to see its source and how to copy it. A held click cannot copy a different result after the list changes. The search window uses Sunder's shared surface, movement, resize grip and scrollbar. It cancels old searches when the query, scope or window changes.

If switching, copying, resetting or importing a profile changes which phrases you hide, Sunder runs the query again from page one. An untouched message copy closes so it no longer shows old results. Edited copies, selected names and web addresses stay open.
