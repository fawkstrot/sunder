# Party Chat

Click **Party** or **Raid** beside General, type `/sunder party` or `/sunder raid`, or use **Chat → Party & Raid → Open Party Chat**. These shortcuts also work solo for reading past messages. Right-click the bubbles beside General for the full room list.

- **Login and reload** keep the room hidden while solo. The dim Party shortcut shows the pair icon from the start when title icons are on. When already grouped, the last open, collapsed, tabbed or closed state takes precedence over roster changes and native slot recovery.
- **Joining or forming a group** opens Party Chat by default in its previous place. A tab comes back beside General with its bright title and icon. A separate window returns at its saved position and size, including a collapsed header if you left it collapsed. Enable **Only open the room manually** in **Chat → Party & Raid** to suppress automatic opening, including pending requests during combat. Explicit requests to open the room or its history remain available.
- **Close** returns normal delivery to General for this group. A message, roster change or reload won’t reopen it. A later join remembers whether you used a tab or a separate window. Automatic opening never takes editor focus. While grouped, the Party or Raid name stays bright even after Close or a manual-only join. The pair changes to crossed swords in a raid. Right-click the bubbles to check the room’s current state.
- **Leaving** makes an existing room read-only. A Party tab dims while solo and brightens on hover or selection. The shortcut still opens your previous group history.

Choose **Chat → Party & Raid → Browse previous groups** in settings or **Show previous groups** in the room menu. Opening the archive waits for the room to become available and leaves unread live messages and drafts alone. The settings buttons are disabled while the room is turned off. If the client offers a reserved General or Combat Log slot, Sunder leaves it intact and reports why opening failed.

## Move or collapse Party Chat

Outside combat, drag the unlocked title of a separate Party or Raid window onto another floating chat header to [share a floating window](WINDOW_MANAGEMENT.md#share-a-floating-window). Release at the insertion mark. Drag a tab to move it alone or drag empty header space to move the whole window. Party and Raid use the same tab when your group converts.

The up and down arrows collapse the window toward either edge. One reverse arrow expands it. If space is tight, choose a direction in **Window menu → Arrange window**.

General stays in the main window. Drop the Party tab on General’s header to move just that tab there. The rightmost minus returns **all** tabs in the floating window to General and forgets their shared layout. Select **Party** or **Raid** beside General and choose **Pop out room** to float only that room. History and duplicate suppression stay active while the room is tabbed.

## Party messages in Raid Chat

Raid Chat shows your subgroup’s messages, including the party leader’s, with **[Party]** before the sender. Outside combat, type `/party` or `/p` followed by a space in another chat to start a subgroup message in the same room. Look for the Party label before you send. Use `/raid` for the whole raid. In an ordinary party, the room identifies the audience and the extra label disappears.

## Group lifecycle

| State | Presentation and behavior |
| --- | --- |
| Solo, no messages | Neutral empty state, no members and no active party editor. |
| Solo, previous conversation | Last group transcript remains read-only. |
| In a party | Native party channel, compact member roster, leader/role summary and available instance/difficulty caption. |
| Converted to raid | Same room, geometry and session; title becomes Raid Chat and roster expands up to 40 members. |
| Instance group | Native instance-chat channel is selected where the client exposes that category. |
| A different group | Archive the former session before starting the new live transcript; unsent draft is cleared to prevent cross-party bleed. |
| Reload in same group | Recall resumes when the saved roster fingerprint matches. Ambiguous/changed membership starts a separate live session after archiving the previous conversation. Partial startup rosters do not erase the saved transcript. |
| Combat channel/layout changes | Native editor/geometry changes defer; unavailable party input is not selected and no draft is sent automatically. |

The number beside the green dot in **Members** counts everyone online in the party or raid. Hover over it for online and offline totals, even when a raid search narrows the list.

The count and member tooltips update when a player disconnects or returns. Right-click an offline member to copy their name. Double-click to whisper when they are online. If a roster update replaces the person between clicks, the double-click is canceled. A menu action also checks the current group before opening a whisper. Inspect checks the nearby unit against the selected character’s GUID when available.

Member rows use the shared compact person component: class-colored name, muted smaller level/class, balanced separators, right-side dim inactive favorite/pin actions, selection accent and common scrollbar rail. Favorite changes use the same per-character contact store as Guild and Whispers. Group pins persist per character, capped at 200. Normal order puts the leader first, then available assigned roles and name, after the shared favorite/pin tiers. Missing roles/levels are not guessed.

Connection and ready-check status are passive native observations. Role, leader and ready details appear in hover text. A ready-check summary appears in the caption while active. Search appears in raids only and includes names, class and role/status. Party rosters have no search field or reserved gap. Selection stays in the room. An explicit Whisper action or double-click opens a whisper without sending a message. The roster never sends invites or starts ready checks.

The separate [Whitelist](WHITELIST.md) feature can accept incoming invites, approve a trusted member's [invite suggestions](WHITELIST.md#accepting-invite-suggestions) and handle authorized `sunder reset` requests even when this window is closed. Each action has its own permission.

Send `sunder reset` by itself in normal party chat. Capitalization is optional. Sunder addresses the requester by full name in party chat. The first reply includes any needed leadership transfer and [estimated hourly wait](WHITELIST.md#hourly-warnings-on-forever). The request stays active for 60 seconds. On return, the requester sees the results and original reset time or a cancellation reason in party chat.

## Shared architecture

`Components/RosterRoom.lua` is the actual shared controller implementation used by Guild and Party for shell/chrome composition, roster viewport and virtualization, transcript/input layout, native-slot recovery, window-state restore and bounded recent recall. It delegates movement, collapse, maximize, position lock, normal/edit resizing, surfaces, action semantics and typography to WindowManager and the existing Whispers room primitives. Party supplies group lifecycle, roster data and native channel adapters.

WindowManager registers room controllers. UIManager, native renderer saves, favorite refresh and Ellesmere movers resolve that registry rather than hard-coding separate Guild/Party routes. Each real room root has one mover; its parked native frame is not a duplicate edit target. Settings links point to **Chat → Party & Raid**, including when the visible title is Raid Chat.

## Unread and history

In **Previous groups**, each date has a single line for names. A narrow column shows a shorter date and 24-hour time or just the time. Hover to see the full date and group. If the list changes under the pointer while you hold a click, release and select the intended group again.

Use the left arrow for **Older** and the right arrow for **Newer** beside **Back to live chat**. Hover for the full label if the window is narrow. The archive opens on its latest page. Page 1 contains the earliest entries. On short windows the roster summary can give way to the conversation. If no groups are saved, one message takes the place of the list and transcript.

The icon changes from two people to crossed swords when a party converts to a raid. Incoming messages count as unread while the room is collapsed, behind another tab or showing **Previous groups**. The gold count displays **99+** above 99. With **Normal** motion, the visible name and count pulse together until you view live chat. **Reduced** and **Off** keep them steady. Your own messages and unrelated channels do not count.

The recent native-recall store retains up to 200 lines / 512 KiB for the current session. PartyHistory accumulates older groups until the player confirms clearing group room histories in settings. An estimated 4 MiB triggers a review reminder. The group browser pages long transcripts and recycles visible group rows. /sunder history separately records delivered group conversation events even with the room closed. Choose **Show previous groups** in the window menu to browse the archive, with dates, member previews, hover member lists, message counts and a read-only transcript. **Back to live chat** returns to the untouched live conversation. The archive never replaces the native receiving frame; incoming messages continue and accumulate unread while browsing. Disabling recording keeps existing saved conversations. The archive migrates any nonempty legacy recent history on refresh; messages already absent from both saved files cannot be recovered.

## Validation

The CLI includes `test_party_chat.py` plus existing Guild/shared regressions. Coverage includes solo/manual state, settings not opening a room, optional automatic opening without editor ownership change, group/raid/instance routing, roster virtualization, favorites, own/incoming unread, minimized roster restore, leave/read-only state, different-group draft/transcript reset, combat deferral, ready-check events, same-group recall and byte/line bounds, partial startup data, orphan-slot recovery, closed/minimized restoration and actual-root mover registration. Existing Guild, Whispers, renderer, lock, history, migration and standalone settings suites remain required.

After a safe `/reload`, use `/sunder party` to check the solo or group layout and Enter routing. Test resizing and locking, collapse in both directions, then minimize to General. Toggle the roster and favorites. Compare class, level, role and count with the actual group. Observe an incoming message while minimized, check the prior transcript after leaving and verify that a different group starts with a clean transcript. Party-to-raid conversion, instance category and actual secure editor behavior require native-client verification. No group messages or group-management actions are automated during visual review.

The old implicit manual default migrates once to automatic opening on future joins. This migration preserves explicit choices and geometry. Startup restoration handles a current group separately.

2026-11-14 transcript correction: message rows now bind explicitly to their renderer, including the native clipping viewport hierarchy, so text wraps to the actual conversation column and respects scrollbar clearance. This shared fix applies to ordinary/Guild/Party/Whispers rendering, not a Party-only override.


An open Party/Raid room, including a minimized room, hides duplicate messages in General only for channels the room accepts. Closing or disabling it restores General's normal behavior. Other tabs and saved subscriptions are unchanged. A selected room releases Enter to General on close/leave while retaining drafts.

Select the live transcript and press Enter to type in the current Party, Raid or Instance channel. A draft keeps its original audience. Press **/** to start a command in General. The [channel command](WINDOW_MANAGEMENT.md#room-reply-fields) chooses the destination once WoW recognizes it. The `/sunder party` and `/sunder raid` shortcuts open the room for reading even when you’re solo.


Outside combat, unlock the Party/Raid window and drag the [divider beside the expanded roster](WINDOW_MANAGEMENT.md#resize-a-people-list). Party and Raid share one roster width in the main window and a separate width when floating. The minimum for a floating window with its roster open accounts for the caption, Raid search and room for a wrapped message and a draft. Narrow headers use Party or Raid when the longer label would clip. In a short group window, the empty message keeps its first line. With large text in a narrow archive, the group list can shorten the date to a time and show less of the name to make room for the message. The selected group keeps its full date above the transcript.


The shared TextProcessing label adapter removes the redundant native channel label only inside this registered room, retaining sender links and message text. General/other tabs keep their channel context. Saved history remains original native text.


Solo retains the normal member pane and conversation layout. The caption owns the single join instruction; no duplicate central message or enlarged icon is shown. A retained conversation stays visible under Previous group. Empty native slots during initialization cannot overwrite a nonempty saved transcript for the same session.


## Group archive and leader registration - 2026-11-15

Every dedicated slot explicitly subscribes to PARTY/PARTY_LEADER, RAID/RAID_LEADER/RAID_WARNING and INSTANCE_CHAT/INSTANCE_CHAT_LEADER, including repair of existing saved slots. No own-sender filter hides local messages; own messages are excluded only from unread counts. Presentation remains compact and uses the existing reply tint.

ReadOnlyTranscript is a shared component using the production MessageLine pool, explicit renderer width, native hyperlinks, TextProcessing timestamps/labels, body padding, wrapping and WindowManager scroll indicators. It removes editor-selection behavior only for read-only archive rows. Party supplies the archive browser and group lifecycle. Archive metadata copies member identity/class/level, and stores native message text separately from formatting; it never sends chat, targets members or alters group membership.

Regression coverage includes repaired leader subscriptions, archived leader/member lines, new-party retention, reload deduplication, retention beyond the former group limit, read-only input and unread policy, actual shared row reflow/link handlers, browser open/return and recording-disabled preservation. Live sender/category rendering still needs native observation after deployment; mocks do not establish native registration delivery.

Native follow-up confirmed archive selection/log rendering and all seven native subscription categories, including leader event registration. The archive replaces underlying roster/caption visibility while open, without altering native receiving history. Its layout skips live roster OnShow refresh scheduling, so it remains idle when nothing changes. Actual new leader-message delivery remains pending a grouped native observation.


Native review on 2026-11-15 confirmed archive persistence after reload, corrected separation from the hidden live roster/caption, and return to the retained live transcript. Leader subscription is registered; new grouped leader-message delivery still needs observation. Legacy logs can lack member snapshots and arrival timestamps; missing timestamps use archive save time, not a recovered original arrival time.

Previous groups uses the full transcript column and the same horizontal inset and wrap rules as live group chat. Changing width keeps the visible archive message in view where possible. Changing height updates the scroll track and clamps its offset without rebuilding the log. The archive list uses the configured body inset for its labels.

The Groups chapter of `/sunder practice` runs solo. It includes a previous group, a second group receiving a message while its archive is displayed, conversion to a 40-person raid, an offline member and instance chat. Practice uses a private archive provider and never opens a native group slot.

## Archive roster timeline

Choose **Show previous groups** in the window menu to open the archive. Archived names use their observed class colors in the group list, selected group summary, hover lists and roster-change entries, including offline players. Unknown legacy classes remain neutral; class tokens are captured going forward without changing old message text. Historical name versions remain visible.

PartyHistory saves a timestamped roster baseline and compact join/leave/name-change observations. Simultaneous changes become one muted transcript entry, such as “2 members joined · 1 member left”; hover for class-colored names and rename details. Leaving the group adds an end marker. Repeated refreshes, online/offline presence changes and incomplete roster updates do not create departures. GUIDs distinguish a rename from a replacement player. Earlier roster changes cannot be reconstructed; enabling recording again starts a new baseline. No officer/private profile information is collected.

The archive merges messages and roster entries chronologically, caches the merged view, and renders at most 100 entries per page through the existing read-only transcript. Live group reception continues behind the archive. The advisory 4 MiB warning includes recorded roster events; nothing is automatically deleted. The Groups practice chapter includes baseline, departure and end entries with hover details using isolated session data.

Archive member previews, selected-group summaries and preview tooltips omit the viewing character. Display counts include only other names seen. GUID matching also hides the player’s former names; legacy records fall back to realm-aware exact character names. Saved rosters, messages and chronological roster events remain complete. Self-only snapshots show “No other members recorded.”

Archive surfaces inherit the Party root’s body backing and edge fade. PartyHistory supplies archive sidebar and toolbar geometry through RoomSurfaceLayout, including later appearance refreshes. The archive toolbar remains above the transcript fade. The **Previous groups** member preview always uses automatic width. The fixed header and expanded-window minimums use the same WindowManager geometry as General, Combat Log, Guild and Whispers.
