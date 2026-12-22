# Whitelist

Open `/sunder` and choose **Whitelist**. On Forever, type the character's full name including their surname. You can leave off `-Forever`. Sunder recognizes existing entries with that suffix and keeps their grants. On realm-based clients, a bare name means your realm. Use **Name-Realm** for another realm.

Type a few letters to see up to five matches from character whispers, saved contacts, friends and available rosters. Press **Tab** to fill the name and cycle forward, or **Shift+Tab** to cycle backward. You can also click a match or use the arrow keys and Enter. If a name is missing, type it in full.

Click **Okay** to add or select the character. You can also press Enter after Tab or with the suggestions closed. Clicking away never adds a partial name. Sunder confirms the selection in chat. Adding the same name again preserves its permissions.

Check the selected character before granting access. The list belongs to the character you are playing and stays separate from favorites, guild membership and Battle.net friendships.

The **Character** menu shows **No characters yet** and stays disabled until you add someone. Adding a character selects them. After a reload or removal, **Select a character** appears if any entries remain. Choose a name to see its permissions. **Remove and revoke access** asks you to confirm that character. Changing the selection or its permissions invalidates a pending removal. The saved grants stay active without a selection.

Each permission starts off. You can give someone either permission or both.

- **Auto-accept group invites** accepts a matching direct invite outside combat. Unrecognized invites keep their normal prompt.
- **Allow requests to reset all instances** lets that character trigger the game's Reset All Instances action. This affects **every eligible instance**. Only grant it to someone you trust with that decision.

## Resetting between runs

1. Form a normal party. Make the Sunder player leader and keep them alive, outside instances and out of combat. The requester can also start as leader if leadership will transfer to the Sunder player.
2. While online, the authorized character sends `sunder reset` as the entire party message. Capitalization does not matter. The Party Chat window can be closed. Whispers, raids and instance groups do not trigger it.
3. Sunder addresses the requester by name in party chat. The requester can log out immediately without leaving the party. Sunder waits up to a minute for confirmed offline status and leadership. Revoking the permission or removing the character cancels pending work.
4. As soon as both conditions hold, Sunder records the server clock and calls Reset All Instances once. It collects system notices for four seconds and keeps the results until the same requester returns within five minutes.
5. Once the requester has been back online for three consecutive seconds and the collection window has closed, Sunder posts one party summary. A brief disconnect restarts the three-second wait. The time beside each success is the time Sunder performed the reset. Failures are included. If no result was recognized, Sunder says no reset was confirmed. Long summaries prioritize hourly warnings and refer to the leader's chat for additional results.

For example, if Roan asks at 14:05 and the reset runs at 14:06:18, the party sees these messages even if Roan returns several minutes later.

> Roan Lake: All instances will be reset when you log off. Waiting to see you go offline...
>
> Roan Lake: Maraudon was reset at 14:06:18 server time.

If the minute runs out, Sunder explains the cancellation in party chat and locally. If the requester went offline while someone else had lead, Sunder remembers the missing leadership even if the requester has since returned. Make the Sunder player leader before trying again. If the Sunder player already had lead and the requester stayed online, the message explains that the wait for logout expired.

Only one request can run at a time. New requests have a 15-second cooldown. Membership changes, leaving the world or reloading discard pending work. Avoid manual resets during the four-second collection window because system messages have no request ID.

If there is no party reply, check the Sunder player's local chat. Sunder explains an unverified sender, missing permission, active request or cooldown there. For an authorized request that fails an instance, combat or leader check, it sends the reason in party chat when available.

## Hourly warnings on Forever

[Blizzard's November 20 hotfix](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-december-18-2026/2403040/14) sets a limit of five resets and entries per dungeon per hour. Sunder keeps a rolling estimate for each requester and dungeon. Each confirmed reset drops out individually after 60 minutes. Repeated notices for the same dungeon count once per reset. Failed and unconfirmed attempts never count.

| Confirmed resets still in the last hour when the requester returns | Party report |
| --- | --- |
| 1–3 | Named result and reset time. |
| 4 | A near-limit warning with the time until the oldest tracked reset expires. |
| 5 or more | A possible re-entry warning with the estimated wait until fewer than five tracked resets remain. |

Only resets handled by the current Sunder character are visible to this tracker. It cannot see the requester's complete entry history, manual runs or resets performed by other players. Warnings are estimates and never block a request. Confirmed timestamps survive a reload. Pending commands and unsent messages do not.

## Live verification on Forever

Add, select and remove two different characters in Sunder settings with and without Ellesmere. Try an unauthorized invitation and an authorized invitation. Verify the prompt closes on joining. In a disposable run, verify a single acknowledgement, leadership transfer, offline status and the native reset notice. Compare the original reset time with the returning player's party report. During normal runs compare the fourth and fifth warnings to the server's entry behavior. Repeat with the requester remaining online and with a revoked permission. Neither should reset anything.
