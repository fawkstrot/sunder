# Sunder

> **Draft for the next tagged build.** This text includes Unreleased changes beyond 0.10.0-alpha.4. Check it against the tag and remove this note before publishing.

**Ancient craft. Modern utility.**

Sunder brings smooth chat, clear conversations and useful tools together in a modular interface built to feel at home in Azeroth.

Sunder includes the Ace3 libraries it uses. Install Sunder on its own. EllesmereUI integration is optional.

## Sunder Chat

Compact tabs, smooth scrolling, horizontal background fades, shared content padding and individual growing chat editors. Move and resize your windows with Sunder's standalone layout editor or optional Ellesmere Edit UI integration.

Use `/sunder search` to find a saved message across conversations. The title-bar magnifier searches the selected chat. In General or Whispers with no selection it opens **All history**. Try `/sunder practice` to rehearse with local sample messages.

Open `/sunder history` for a dated, per-character conversation log, including General and Trade. Combat events are excluded. At about 4 MiB, Sunder offers a storage review and continues recording. Clearing the log requires confirmation.

## Whispers, together

Keep conversations in one Whispers window with All, Unread and Favorites views. Use a people list or conversation tabs, pin important conversations, create optional named groups, or detach a conversation. Customize sounds and notifications, and return directly to the right person from a toaster. Closing a conversation archives its local history; deletion is a separate confirmed action. Use dim 12/24-hour timestamps across chat or turn them off, and distinguish your replies at a glance.

## Guild and Party/Raid rooms

Dedicated rooms share the same compact window controls, backgrounds and member rows as Whispers. See class/level details and online counts, mark favorites across views, and keep Guild information and the message of the day nearby. Party Chat follows your group into raids, opens automatically by default, and offers a local Previous groups log browser. Group conversations stay on the character until you clear them. Older logs may lack member details.

## Item protection

Mark individual bag items with visible lock badges and quick bag controls. Sunder stores the selected physical item copy and applies a native item lock. This first implementation is strict: remove protection before moving or using that copy. Ordinary pickup blocking has been tested on the development client; protection against every sale/trade/destruction route is still under validation.

## Activities and permissions

- **Fishing** lets you choose a key, follow your equipped pole and manage lures. Open `/sunder fish options` to set it up.
- **Nameplates** has controls for friendly names, health bars and individual native settings. See the current value and what will be restored when you release an override.
- **Auctions** tracks a watchlist and budgets, ranks observed listings and records auction activity. Use `/sunder auctions` to review the current data.
- **Stun Meters** shows crowd control countdowns on your target, with optional focus and nameplate displays. Use `/sunder stuns preview` to see sample effects.
- **Whitelist** lets you grant a specific character permission to have group invites accepted automatically or to request an instance reset in party chat. Both permissions start off.

## Your interface

Choose shared fonts, colors, backgrounds and spacing, with optional Whispers overrides. Use `/sunder opacity` to adjust idle and combat dimming. Combat Log stays exempt. Open Sunder settings directly with `/sunder` or use the shortcut under **Sunder → Settings** in Ellesmere. Native fonts and movement controls work without Ellesmere.

Open settings with `/sunder` or click the minimap emblem. Right-click it for quick actions, Shift-click for Whispers or Ctrl-click for Guild Chat. `/sun` is available when no other addon owns it.

## Existing users

Use the first-upgrade bundle and data-only loader to migrate the previous addon's profiles, saved messages, favorites, protected-item records and layouts. Once Sunder has successfully saved its own data, normal updates use the clean Sunder package.

## Client status

Initially developed on WoW Forever. Additional WoW client versions require direct validation; supported file tags should reflect tested clients only.

## Credits

Sunder builds on the Glassy/Glass chat foundation. Original contributor and bundled library notices are retained under MIT licensing.
