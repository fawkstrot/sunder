# Whitelist

Open `/sunder` and choose **Whitelist**. On Forever, type the character's full name including their surname. You can leave off `-Forever`. Sunder recognizes existing entries with that suffix and keeps their grants. On realm-based clients, a bare name means your realm. Use **Name-Realm** for another realm.

Type a few letters to see up to five matches from character whispers, saved contacts, friends and available rosters. Press **Tab** to fill the name and cycle forward, or **Shift+Tab** to cycle backward. You can also click a match or use the arrow keys and Enter. If a name is missing, type it in full.

If the name is invalid, a message appears beside the field label. Edit the name to clear the message. Your previous selection and permissions stay in place.

Click **Okay** to add or select the character. You can also press Enter after Tab or with the suggestions closed. Clicking away never adds a partial name. Sunder confirms the selection in chat. Adding the same name again preserves its permissions.

Check the selected character before granting access. The list belongs to the character you are playing and stays separate from favorites, guild membership and Battle.net friendships.

Start with **Add or select a character**. The **Character** menu appears with your first saved character selected. After a reload or removal, **Select a character** appears if any entries remain. Choose a name to see its permissions. **Remove and revoke access** asks you to confirm that character. Changing the selection or editing a permission cancels the pending removal, even if you change it back. The saved grants stay active without a selection.

All three permissions start off. You can grant them independently.

- **Auto-accept group invites** accepts a matching direct invite outside combat. Unrecognized invites keep their normal prompt.
- **Auto-accept party invite suggestions** approves a new party member suggested by this character while you lead the party.
- **Allow requests to reset all instances** lets that character trigger the game's Reset All Instances action. This affects **every eligible instance**. Only grant it to someone you trust with that decision.

## Accepting invite suggestions

In **Whitelist**, select the character who makes the suggestion. Enable **Auto-accept party invite suggestions**. If Roan Lake suggests inviting Tala Moss through WoW, Sunder accepts that suggestion. Only Roan needs the permission. Tala receives an invitation and gains no Whitelist permissions.

Sunder checks that the person making the suggestion is online and still in your normal party. Direct requests to join, Quick Join, raid conversions, role or queue warnings, combat and unverified suggestions stay with WoW. You can turn off this permission without changing direct invites or resets.

## Resetting between runs

1. Form a normal party. Make the Sunder player leader and keep them alive, outside instances and out of combat. The requester can also start as leader if leadership will transfer to the Sunder player.
2. While online, the authorized character sends `sunder reset` as the entire party message. Capitalization does not matter. The Party Chat window can be closed. Whispers, raids and instance groups do not trigger it.
3. Sunder replies once in party chat while the requester is online. The reply uses their full name and mentions any needed leadership transfer. It includes any [recommended wait](#hourly-warnings-on-forever) before the requester goes offline.
4. Sunder has 60 seconds to confirm that the requester is offline and the Sunder player is party leader. The party must stay together. Removing the character or revoking permission cancels pending work.
5. As soon as both conditions hold, Sunder records the server time and calls Reset All Instances once. It collects system notices for four seconds. The same requester has five minutes to return.
6. After collection ends and the requester has been online for three consecutive seconds, Sunder posts one party summary. A disconnect restarts the three-second wait. The summary gives the original reset time for each success and includes failures. If no result was recognized, Sunder says no reset was confirmed. Long summaries refer to the leader's chat for additional results.

If Roan asks at 14:05:40 and the reset runs at 14:06:18, the party sees these messages even if Roan returns several minutes later.

> Roan Lake: Reset request active for 60s.
>
> Roan Lake: Maraudon was reset at 14:06:18 server time.

If the minute runs out, Sunder cancels the request. A requester who stayed online sees the reason in party chat at the deadline. For an offline requester, Sunder waits up to five minutes for their return and requires three consecutive seconds online. The party, character identity and permission must still match.

If leadership never transferred while the requester was offline, the party sees this reply on return.

> Roan Lake: Reset canceled. I wasn't party leader when you went offline.

A late transfer cannot restart a canceled reset. Only one reset can run at a time. New requests have a 15-second cooldown. A pending cancellation reply leaves the reset slot free. A new accepted request from the same character replaces their old reply. Membership changes, leaving the world or reloading discard pending work. Avoid manual resets during the four-second collection window because system messages have no request ID.

If the Sunder player is in combat, inside an instance or dead, Sunder tells the verified online requester immediately in party chat. The same applies if neither player leads the party, Sunder cannot verify leadership or the client cannot reset instances. Only the Sunder player sees diagnostics for unverified senders, missing permission, a busy reset or a cooldown. Sunder never whispers reset feedback or prints a separate local cancellation.

## Hourly warnings on Forever

[Blizzard's November 20 hotfix](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-december-18-2026/2403040/14) sets a limit of five resets and entries per dungeon per hour. Sunder keeps a rolling estimate for each requester and dungeon. Each confirmed reset drops out individually after 60 minutes. Repeated notices for the same dungeon count once per reset. Failed and unconfirmed attempts never count.

Sunder checks the previous hour when the request arrives. The first party reply includes at most one recommendation. The report on return gives only the results and reset time.

> Roan Lake: 4/5 resets tracked for Maraudon this hour. I recommend waiting about 20m 02s. Reset request active for 60s.

| Prior confirmed resets for one dungeon | Advice in the first reply |
| --- | --- |
| 0–3 | None. |
| 4 | Wait until the oldest tracked reset expires. |
| 5 or more | Wait until fewer than five tracked resets remain. |

Sunder prioritizes dungeons at or above five over those at four. Within each group it chooses the longest estimated wait. The recommendation never blocks a reset or extends the 60-second window. If the window expires during the wait, send a new request when ready.

Only resets handled by the current Sunder character are visible to this tracker. It cannot see the requester's complete entry history, manual runs or resets performed by other players. Confirmed timestamps survive a reload. Pending commands and unsent messages do not.

## Live verification on Forever

Add, select and remove two different characters in Sunder settings with and without Ellesmere. Try an unauthorized invitation and an authorized invitation. Verify the prompt closes on joining. In a disposable run, verify a single acknowledgement, leadership transfer, offline status and the native reset notice. Compare the original reset time with the returning player's party report. After four and five confirmed resets, check the next request for advice while the requester is still online. Compare the estimates with actual entry behavior. Check that the return report omits the advice. Verify a missed leadership transfer produces one addressed party cancellation and no whisper or extra local notice. Repeat with the requester remaining online and with a revoked permission. Neither should reset anything.
