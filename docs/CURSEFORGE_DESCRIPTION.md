# Sunder

> **Listing draft for 0.10.0-alpha.6.** Remove this note before updating the listing.

Sunder brings Whispers, Guild and Party/Raid chat together with searchable history and tools for WoW Forever 1.60.1.

Sunder includes the Ace3 libraries it uses. Install Sunder on its own. EllesmereUI integration is optional.

## Sunder Chat

Drag the title to move a window or the corner to resize it. Use **Match size** to copy another window’s dimensions or keep them in sync. Drag the divider beside a list of names to make more room for long names. Double-click the divider to reset it.

Unread counts glow gold and pulse twice as messages arrive. For a steady glow, open `/sunder opacity` and set **Motion** to **Reduced** or **Off**. While you scroll back, **Jump to latest** counts new arrivals.

Use `/sunder search` to find a saved message across conversations. The title-bar magnifier searches the selected chat. In General or Whispers with no selection it opens **All history**. Try `/sunder practice` to rehearse with local sample messages.

Open `/sunder history` for a dated, per-character conversation log, including General and Trade. Combat events are excluded. At about 4 MiB, Sunder offers a storage review and continues recording. Clearing the log requires confirmation.

## Whispers, together

Use **All**, **Unread** and **Favorites** in one Whispers window. Pin conversations, create named groups or detach a chat. Click the overlapping bubbles to find an open conversation. Click a notification to jump to the message if it’s still available. Closing a conversation saves its history. Deleting it requires confirmation.

## Guild and Party/Raid rooms

See class, level and online counts, mark favorites across rooms and check the Guild message of the day. Party Chat opens automatically by default and follows your group into raids. Raid Chat labels subgroup messages **[Party]**. Sending with `/party` still reaches only your subgroup. Choose **Show previous groups** in the room menu to browse saved conversations on this character.

## Item protection

Mark individual bag items with visible lock badges and quick bag controls. Sunder stores the selected physical item copy and applies a native item lock. This first implementation is strict: remove protection before moving or using that copy. Ordinary pickup blocking has been tested on the development client; protection against every sale/trade/destruction route is still under validation.

## Activities and permissions

- **Fishing** lets you choose a key, follow your equipped pole and manage lures. Open `/sunder fish options` to set it up.
- **Nameplates** has controls for friendly names, health bars and individual native settings. See the current value and what will be restored when you release an override.
- **Auctions** tracks a watchlist and budgets, ranks observed listings and records auction activity. Use `/sunder auctions` to review the current data.
- **Stun Meters** shows crowd control countdowns on your target, with optional focus and nameplate displays. Use `/sunder stuns preview` to see sample effects.
- **Whitelist** lets you automatically accept a character’s group invites, approve players they suggest while you lead a party, or let them request a reset of all eligible instances in party chat. Each permission starts off.

## Your interface

Titles and member names follow your chat font and size by default. Customize them separately under **Chat → Appearance**. Use `/sunder opacity` to adjust idle and combat dimming. Combat Log stays exempt. In Ellesmere, choose **Sunder → Settings → Quick access → Open Sunder settings**. You can still use Edit UI, fonts and skins.

Open settings with `/sunder` or click the minimap emblem. Right-click it for quick actions, Shift-click for Whispers or Ctrl-click for Guild Chat. `/sun` is available when no other addon owns it.

## Existing users

Use the first-upgrade bundle and data-only loader to migrate the previous addon's profiles, saved messages, favorites, protected-item records and layouts. Once Sunder has successfully saved its own data, normal updates use the clean Sunder package.

## Client status

This Alpha targets WoW Forever 1.60.1. Other clients still need in-game testing.

## Credits

Sunder builds on the Glassy/Glass chat foundation. Original contributor and bundled library notices are retained under MIT licensing.
