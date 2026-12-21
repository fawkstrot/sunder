# Whispers

Use `/sunder messages` or Shift-left-click the minimap emblem to open Whispers. Use `/sunder whispers` for settings. The same controls are available under **Sunder Chat → Whispers** in standalone settings and in the **Whispers** section of Ellesmere.

## Choose where to read

Under **Conversations**, leave **Enable whisper manager** on and choose a **Conversation destination**.

| Destination | What to expect |
| --- | --- |
| Whispers window | The default. Pick a person on the left and read their conversation on the right. |
| Tabs in main chat | Each conversation has its own native tab in the main dock. |
| Native inline chat | New whispers use normal chat delivery and WoW's native ping. Sunder stops creating new conversation tabs automatically. |

Changing the destination also moves managed conversations. Individually detached windows stay in place. In the first two modes, **Suppress whispers in other chat windows** is on by default. Ordinary chat still receives GM messages and whispers without a dedicated pane.

To switch between the people list and horizontal tabs *inside* Whispers, use `/sunder appearance` → **Whisper windows → Conversation layout**. Choose **People list and transcript** for the filters and saved contacts described below. **Conversation tabs** keeps the separate window and uses a strip of names instead.

## Find a person and reply

- **All** includes open conversations and closed ones with saved messages. A starred contact with no messages appears only in **Favorites** until your first exchange.
- **Unread** shows people with unread messages. The gold number counts messages. The number in the title briefly pulses for new unread whispers.
- **Favorites** also opens with `/sunder favorites` in the people layout. Star a person here, in Guild Chat or in Party Chat to save a character contact on this character. Starring never sends a message, moves a conversation or marks it read.
- Click the title's unread count to find an open conversation in that window. Type part of a name or BattleTag, scroll and click a result or press Enter for the highlighted row. If the window is collapsed, the first click expands it.
- Bright names indicate confirmed online presence. A dim name can mean offline or unknown. The class and level may be the last ones Sunder saw.

Select a conversation, then press **Enter** to type, or right-click an open person and choose **Reply**. Selecting a saved contact opens the conversation without sending anything. Sending a whisper reveals its conversation. Incoming messages can reveal the window, but automatic selection is off by default. Even with it enabled, incoming messages leave active text fields alone.

A Battle.net conversation may show the friend's current WoW character. Hover the row to check the account. A **BN** label appears when the character is unknown. Replies go to the Battle.net account even when a character name is visible. A direct character whisper to the same friend has separate history, unread counts and favorites. Earlier messages keep the name observed at receipt when available.

## Organize conversations

Use the star and pin beside a name. Filled icons show active choices. Pinned favorites appear first, followed by favorites, pinned people and everyone else. Pins also prevent automatic hiding on the inactivity timer. Pinning and starring work on saved rows before reopening a conversation.

**Shift-click** an open person to toggle a pin. **Middle-click** closes that conversation. Right-click for more actions, including **Mark as read**, **Detach conversation** and **Move to main chat tabs**. Right-click a native whisper tab to bring it back to Whispers. Under **Conversations**, you can mark everything read or close all read, unpinned conversations after confirmation.

Drag an open name toward the insertion marker to reorder it. For a one-time sort, choose **Sort open conversations** in the window menu, then **Sort by name**, **Most unread first** or **Recent activity first**. Sorting uses the displayed names and keeps favorites and pins in their usual order. It applies to open conversations in the current filter, or to all open tabs in that window. Closed conversations and saved contacts keep their places. Sorting is available when two open conversations in the view have the same favorite and pin status.

Under **Groups**, create or open a named window. Each character can have up to eight additional groups. Names can be up to 32 characters long. The list and move menus use the same names and order. Move a conversation through its right-click menu or drag it onto another group's title. Each window keeps its own selection and position. To remove a group, open its window menu and confirm **Delete this group**. Its conversations return to Whispers with their drafts and history.

## Manage windows and alerts

Drag the title or empty header space to move a window. Drag the lower-right corner to resize. Double-click the title to maximize or restore. The lock protects both position and size. Use `/sunder lock` to start or finish editing the chat layout. If the main Whispers window is hard to find, use **Window settings → Reset position**. Unlock the window first.

The arrow collapses the body to the title. **Collapse toward** chooses the fixed edge for the next collapse under **Window behavior** for Whispers or **Groups** for each custom group. Open the window menu and choose **Arrange window → Minimize to General** to put a tab above General. Click it to restore the window. Whispers and named groups remember their open, closed and minimized states per character.

Under **Window behavior**, the recent whisper navigator holds up to 50 waiting notifications, with five visible by default. Scroll for older entries. Click a notification to open its conversation and clear that person's waiting alerts. Dismissing a notification leaves the message unread. Turn off **Keep recent whispers until dismissed** to expire them after a delay, initially 20 seconds. An already displayed conversation gets no pop-up, even while you scroll back. New messages can still count as unread until you return to the bottom.

Use `/sunder opacity` to change whole-window dimming. Defaults are 100% active, 35% idle and 5% in combat. Outside combat a new message brightens its window until you interact there. To use timed hiding instead, turn off idle dimming for that window, clear its keep-open option where applicable and choose **Use inactivity timer** under **Window behavior**. The default delay is 90 seconds. Choose collapse or fade. Hovering, typing, pins and optionally unread conversations keep the window visible.

### Sounds

The default **Soft chime** replaces WoW's whisper ping, uses the Master channel, waits two seconds between alerts and respects Do Not Disturb. **Sounds** also offers **Bell**, installed SharedMedia sounds, output channel, combat muting and alerts only for conversations you aren't reading. Outgoing replies and restored history stay silent.

For a custom sound, select **Custom file path** and enter an installed OGG, MP3 or WAV file such as `Interface\AddOns\SharedMedia\sound\my-whisper.ogg`. Restart WoW after adding the file. **Preview sound** bypasses Sunder's notification mutes and cooldown.

## Find and manage saved messages

Use the magnifier in Whispers to search the selected conversation. Right-click a person and choose **Browse / search saved history** for older messages. Use `/sunder search` for **All history** or `/sunder history` to browse the character's log by date. Outside combat, **Ctrl+F** over a transcript opens **All history** when no text field has focus.

Search matches all typed words, ignores case and accepts quoted phrases. Leave the query empty for recent messages. Select a result or use **Copy page** for up to 30 results.

Under **History**, **Save and reopen conversations** is on by default. Character and Battle.net histories belong to this character. A saved Battle.net conversation needs a full BattleTag and reopens when Sunder can verify the current account. If presence drops, you can still browse the archive. You can also read or close an already open conversation if its account target remains unchanged and unambiguous. Replies require a verified account.

| What loads on reopen | Default | Range |
| --- | --- | --- |
| Recent lines per conversation | 100 | 20–200 |
| Conversations restored after login or reload | 20 | 5–50 |

Older saved messages stay searchable until you delete them. At an estimated 4 MiB, Sunder suggests reviewing storage and keeps recording. WoW writes saved data on normal reload or logout. A crash can lose recent changes.

- **Close conversation** keeps its saved messages.
- **Delete saved history…** in a person's menu asks for confirmation, closes that conversation and removes its saved transcript and matching private log entries. The next exchange starts fresh.
- **Forget saved conversation history** under **History** asks for confirmation, clears this character's saved whispers, layouts and tab order, and turns off saving for the current profile. Open messages remain visible until closed. Deletion cannot be undone.

### Text and timestamps

Open **Chat windows → Messages → Content & timestamps**. With **All chat windows (including Whispers)** on by default, **Show timestamps** controls every window. Turn off that scope to select individual chat windows and use **Conversation timestamps** under **Appearance → Whisper windows → Conversation text**. In Ellesmere, start from **Chat appearance**. Day dividers and breaks after an hour help locate earlier messages. Incoming lines show the sender and outgoing lines use a softer tint.

Use `/sunder appearance` for **Typography** and **Frames & colors**, including content padding and **Tint my messages**. Under **Whisper windows**, turn off **Match shared chat styling** to customize the conversation strip and window surfaces separately.

## Try it without sending messages

Use `/sunder practice`, choose **Whispers** and type in **Practice reply (local only)** for a short exchange. Choose **Exit practice** to finish.

Use `/sunder preview` or **Whispers → Samples** for a larger inbox. The default is ten sample people with 40 messages each, adjustable up to 30 people and 200 messages each. Try stars, pins, temporary groups and detached windows. Open the window menu to try locking, collapsing or maximizing. These changes last for the preview. Reply, search and size matching are unavailable while sampling.

**Generate incoming message batch** adds 50 messages by default and plays one sound if enabled. Set automatic notifications every 2–30 seconds or choose **Run five-minute message test** to try bursts and quiet periods with a temporary 12-second idle delay. The countdown includes a stop control. **Clear all sample data** also turns off automatic sample notifications. Real whisper activity ends the preview. Samples never reach live recipients or saved history.

## If a reply seems missing

Check the channel and recipient before retrying. A Battle.net failure warning cannot identify a specific line. Before reloading, open `/sunder debug` and compare **Last reply input**, **Last outgoing whisper event** and **Last Battle.net undeliverable report**. These entries omit names and message text. A local outgoing event alone cannot confirm delivery to the other player.
