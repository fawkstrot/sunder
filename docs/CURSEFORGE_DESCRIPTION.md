# Sunder

> **Listing draft for 0.10.0-alpha.11.** Remove this note before updating the listing.

Sunder brings Whispers, Guild, Party/Raid and Trade together with searchable history and tools for WoW Forever 1.60.1.

Sunder includes the Ace3 libraries it uses. Install Sunder on its own. EllesmereUI integration is optional.

## Sunder Chat

Select a conversation or Guild’s **Chat** tab and press Enter to type. Outside combat, type `/g`, `/party` or `/raid` followed by a space to switch to that room. A confirmed `/w` recipient opens in Whispers. `/say`, `/yell` and numbered channels use General with the destination visible.

Drag the title to move a window or the corner to resize it. Use **Match size** to copy another window’s dimensions or keep them in sync. Drag the divider beside a list of names to make more room for long names. Double-click the divider to reset it.

Drag a tab onto a floating header to read rooms together. You can combine Guild with Party, keep Whispers beside Trade or include Combat Log. Drag a tab into open space to separate it. The minus returns all the tabs to General.

Choose **Minimize to General** to keep a room beside General. Use the three-dot menu to find tabs that don’t fit or **Pop out room** to float the selected room. The bubbles count unread messages in hidden rooms. General’s own count follows its name. Click the bubbles for the next unread room or right-click for the room list.

Unread tab titles brighten together every 2.4 seconds. The numbers stay solid. For a steady glow, open `/sunder opacity` and set **Motion** to **Reduced** or **Off**. While reading older messages, choose **First new** to resume where new messages start or **Jump to latest** to catch up immediately.

Use `/sunder search` to find a saved message across conversations. Choose **Show context** to read nearby messages. The title-bar magnifier searches recent posts in Trade and the selected chat elsewhere. In General or Whispers with no selection it opens **All history**. Try `/sunder practice` to rehearse with local sample messages.

Open `/sunder history` for a dated, per-character conversation log, including General and Trade. Combat events are excluded. At about 4 MiB, Sunder offers a storage review and continues recording. Clearing the log requires confirmation.

## Whispers, together

Use **All**, **Unread** and **Favorites** in one Whispers window. Pin conversations, create named groups or detach a chat. Click the overlapping bubbles to find an open conversation. Click a notification to jump to the message if it’s still available. Closing a conversation saves its history. Deleting it requires confirmation.

## Guild and Party/Raid rooms

In Guild **Overview**, switch between classes, levels and ranks. Choose a bar and a location to see who matches both. Switch **Locations** to **Favorites** to reach online guildmates you’ve starred. Filter **Members** by level, zone or favorites. Open **Activity** for roster changes since your last visit and offers from guildmates. Choose **Notify when online** on an offline member’s card for a one-time alert this session.

Party Chat opens automatically by default and follows your group into raids. Raid Chat labels subgroup messages **[Party]**. Sending with `/party` still reaches only your subgroup. Choose **Show previous groups** in the room menu to browse saved conversations on this character.

## Trade

Open `/sunder trade` to compare offers from the last 15 minutes. Search by name or paste an item link. **Selling** and **Buying** show each player’s latest matching post. **New** stays visible for 30 seconds. Reposts stay in place. Click the post count to expand that player’s listings, or star a linked item to watch it on this character.

Select Trade outside combat and press Enter to write below the offers. Check the number beside Trade. If it changes while you type, press Enter again to review your draft and destination. Click an offer outside combat to start a private reply in Whispers. Only you see the terms pinned above the messages. The shop icon hides or restores the pin. The Trade tab counts new offers and changed terms while you read another room. To keep posts in General while Trade is open, turn off **Move Trade messages to the board** under **Chat → Trade**.

## Item protection

Mark individual bag items with visible lock badges and quick bag controls. Sunder stores the selected physical item copy and applies a native item lock. Check **Needs attention** for saved copies that need review. Remove protection before moving or using a copy. Ordinary pickup blocking has been tested on the development client. Verify before selling, trading or destroying items. These actions still need in-game testing.

## Activities and permissions

- **Fishing** lets you choose a key, follow your equipped pole and manage lures. Open `/sunder fish options` to set it up.
- **Nameplates** has controls for friendly names, health bars and individual native settings. See the current value and what will be restored when you release an override.
- **Auctions** tracks a watchlist and budgets, ranks observed listings and records auction activity. Use `/sunder auctions` to review the current data.
- **Stun Meters** shows crowd control countdowns on your target, with optional focus and nameplate displays. Use `/sunder stuns preview` to see sample effects.
- **Whitelist** lets you automatically accept a character’s group invites, approve players they suggest while you lead a party, or let them request a reset of all eligible instances in party chat. Each permission starts off.

## Your interface

Titles and member names follow your chat font and size by default. Customize them separately under **Chat → Appearance**. Chat defaults to 85% opacity when idle and 5% in combat. Use `/sunder opacity` to adjust dimming. Combat Log stays exempt. In Ellesmere, choose **Sunder → Settings → Quick access → Open Sunder settings**. You can still use Edit UI, fonts and skins.

Open settings with `/sunder` or click the minimap emblem. Right-click it for quick actions, Shift-click for Whispers or Ctrl-click for Guild Chat. `/sun` is available when no other addon owns it.

## Existing users

Use the first-upgrade bundle and data-only loader to migrate the previous addon's profiles, saved messages, favorites, protected-item records and layouts. Once Sunder has successfully saved its own data, normal updates use the clean Sunder package.

## Client status

This Alpha targets WoW Forever 1.60.1. Other clients still need in-game testing.

## Credits

Sunder builds on the Glassy/Glass chat foundation. Original contributor and bundled library notices are retained under MIT licensing.
