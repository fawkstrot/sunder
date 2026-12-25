# Sunder

Sunder brings smooth chat, unified Whispers, Guild and Party/Raid rooms, a [Trade board](docs/TRADE.md), saved conversations and per-copy item protection to WoW Forever. Optional tools cover Fishing, Nameplates, Auctions, Stun Meters and character permissions. Open settings with `/sunder` or click the minimap emblem.

![Sunder emblem](assets/branding/Sunder-project-icon.png)

**[Download 0.10.0-alpha.8 on CurseForge](https://www.curseforge.com/wow/addons/sunder-forever/files/10594672)** · [Release notes](addon/Sunder/CHANGELOG.md#0100-alpha8-2026-12-25) · [Upload history](docs/RELEASING.md#upload-history)

Sunder targets WoW Forever 1.60.1. The CurseForge project is unlisted and its default Files view hides Alpha builds. Other clients still require testing.

The [Unreleased notes](addon/Sunder/CHANGELOG.md#unreleased) cover the new Guild Overview, Trade replies, window dimming, chat feedback, settings and auction navigation.

## [What’s new in Alpha 8](addon/Sunder/CHANGELOG.md#0100-alpha8-2026-12-25)

**Trade counts offers while you read another room.** A new offer and a price change count separately. Reposts, chatter and your own ads stay quiet. Open `/sunder trade` to move accepted posts out of General, including regional Trade when WoW confirms the channel. Close Trade to see new posts in General again.

**Tabs keep their order and fit more closely.** The number beside the three vertical dots counts hidden tabs, even if there’s only one. Open the menu for each tab’s unread count. Party and Trade show their icons on the first layout.

**Guild Chat restores recent messages after loading screens.** The guild name is easier to spot. Hover over a class bar, location or member action to see what you can click. For older conversations, open `/sunder history`.

## Chat essentials

Unread tab names and counts pulse gold together until you catch up. For a steady glow, set **Motion** to **Reduced** or **Off** under **Chat → Visibility**. Choose **First new** to resume at the first new message still available or **Jump to latest** to go straight to the bottom.

In search, choose **Show context** to read nearby messages without opening the conversation. Click a web address in chat and press **Ctrl+C** to copy it.

In [Guild Chat](docs/GUILD_CHAT.md), open **Overview** to see who's online by class, level or rank. Choose a location and a bar to meet those players. Switch **Locations** to **Favorites** to whisper a starred guildmate. **Members** filters by level, zone and favorites. **Activity** shows online favorites, offers from guildmates and changes since your last visit. **Chat** counts waiting messages. On an offline member’s card, **Notify when online** sets a one-time alert for this session.

Open [Trade](docs/TRADE.md) with `/sunder trade`. New offers appear at the top, repeats stay in place and chatter sits below offers. **Other** shows conversations and unrecognized posts. Click an offer to open the seller’s Whispers conversation with the terms pinned above it. Only you see the pin. Click the post count to read more listings in Trade or right-click the offer for player actions. Star a linked item to watch it on this character. The board keeps 15 minutes of activity. Choose **Last 5 minutes** from its menu for a shorter list.

## Get started

Extract the clean ZIP into `Interface/AddOns`. For an existing ROTBOT Forever installation, use the manual upgrade bundle once to replace the previous addon with a data-only loader. Leave that loader enabled through the first Sunder login and a successful logout or reload. Restart WoW to discover a new folder. Later Lua updates can use `/reload`. See [migration](docs/MIGRATION.md).

Type `/sunder` or click the minimap emblem to open Home. Right-click the emblem for quick actions, Shift-click for Whispers or Ctrl-click for Guild Chat. Drag to reposition it. The short alias `/sun` registers when available. Previous aliases and item protection bindings still work.

In Ellesmere, choose **Sunder → Settings → Quick access → Open Sunder settings**. This closes Ellesmere and opens the same Sunder window. Edit UI, fonts and optional skins remain available. Search within Ellesmere finds the shortcut. Use Sunder’s own menu to find individual settings.

Find **Windows**, **Appearance**, **Messages**, **Visibility**, **Whispers**, **Guild**, **Party & Raid** and **Trade** under **Chat**. The Home page shows the current profile and links directly to Window settings and Chat appearance. Use **Profiles** to switch, transfer or manage profiles. Open **Help & about → Practice** to try settings with sample conversations.

| What you want to do | Where to start |
| --- | --- |
| Read a conversation | `/sunder messages` opens [Whispers](addon/Sunder/WHISPERS.md). `/sunder favorites` selects Favorites in the people list. `/sunder whispers` opens settings. |
| Join a chat room | `/sunder guild` opens [Guild Chat](docs/GUILD_CHAT.md). `/sunder party` and `/sunder raid` open the same [group room](docs/PARTY_CHAT.md). |
| Compare recent offers | `/sunder trade` opens the [Trade board](docs/TRADE.md). Paste an item link or search by name. To keep accepted posts in General while the board is open, turn off **Move Trade messages to the board** under **Chat → Trade**. |
| Combine windows | Drag a [live tab or floating title](docs/WINDOW_MANAGEMENT.md#share-a-floating-window) onto a header. Drop at the gold line. Drag a tab out to separate it, or use the minus to return the entire set to General. |
| Switch rooms | Click a [room name beside General](docs/WINDOW_MANAGEMENT.md#minimize-to-general) or choose a hidden tab from the three-dot menu. Use **Minimize to General** to put Guild or Whispers beside General and **Pop out room** to float it. Party remembers its placement for the next group even after Close. Click the bubbles for the next unread room or right-click for the full list. |
| Find an old message | `/sunder search` searches across [history](docs/WHISPER_HISTORY.md). The magnifier starts in **All history** for General and for Whispers with no selection. In Trade it searches recent offers. Elsewhere it starts in the selected chat. `/sunder history` browses the character log. |
| Try chat without sending anything | `/sunder practice` opens a local rehearsal. Choose a chapter, pause or step through the events. Repeat the command to exit. |
| Arrange chat | Open the three-line window menu and choose [Match size…](docs/WINDOW_MANAGEMENT.md#matching-window-sizes). Pick another window, then copy once or keep its width, height or both matched. `/sunder lock` toggles layout editing. |
| Adjust readability | `/sunder appearance` opens [fonts and colors](docs/TYPOGRAPHY.md). `/sunder opacity` opens motion and dimming controls. Chat defaults to 100% opacity when active, 85% when idle and 5% in combat. Combat Log is exempt from dimming. |
| See what changed | `/sunder news` opens version history. See [the latest changes](addon/Sunder/LATEST.md) for a quick overview. |
| Protect a copy of an item | `/sunder items` opens [Item Protection](docs/ITEM_PROTECTION.md). Unprotect the copy before using or moving it. Verify before selling, trading or destroying it. |
| Choose who can suggest new party members or request a reset | Open [Whitelist](docs/WHITELIST.md), type a few letters and press Tab to complete the full character name. Direct invites, invite suggestions and resets have separate permissions. Each starts off. |
| Fish with a chosen key | `/sunder fish` toggles [Fishing Mode](docs/FISHING.md). Choose keys, pole detection, gear, lures and auto-loot with `/sunder fish options`. |
| Adjust nameplates | `/sunder nameplates` opens [friendly names, health bars and native overrides](docs/NAMEPLATES.md). |
| Check auction listings | `/sunder auctions` opens the [watchlist and ledger](docs/AUCTIONS.md). Use `/sunder auctions options` to configure it. |
| Track crowd control | `/sunder stuns` opens [Stun Meters](docs/STUN_METERS.md). Add `preview` to see sample effects or `move` to position the stack. |

## Local development

Use Python 3.11 or newer in the repository root. The [development guide](docs/DEVELOPMENT.md) covers setup. [Testing Sunder](docs/TESTING.md) maps all regression scripts to their current behavior. See the [interface review](docs/INTERFACE_REVIEW.md) for visual checks and remaining in-game observations.

```powershell
python -m venv .venv
.venv/Scripts/python.exe -m pip install -r requirements-dev.txt
.venv/Scripts/python.exe tools/sunder.py test --list
.venv/Scripts/python.exe tools/sunder.py test --focus entry_points settings094
.venv/Scripts/python.exe tools/sunder.py test
.venv/Scripts/python.exe tools/sunder.py deploy --dry-run
.venv/Scripts/python.exe tools/sunder.py deploy
.venv/Scripts/python.exe tools/sunder.py package
```

Use focused tests during development. The full suite runs up to four workers by default. A dry run checks the source and target. A real deploy repeats full validation, compares the installable files with the initial snapshot, backs up both addon folders under `.local/backups/` and verifies installed hashes. SavedVariables stay untouched. Use `rollback` to restore the last folder backup.

The default target is `C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns`. Override it with `--addons ".../Interface/AddOns"`. Edit only repository sources. Packaging creates the clean and manual upgrade ZIPs locally. See [releasing](docs/RELEASING.md) and [CurseForge setup](docs/CURSEFORGE.md).

| Path | Purpose |
| --- | --- |
| `addon/Sunder/` | Installable addon and production source |
| `compat/ROTBOTForever/` | Data-only upgrade loader |
| `assets/branding/` | Emblem master and project icon |
| `tools/`, `tests/` | Validation, release tooling and fixtures |
| `docs/` | Architecture, feature guides and validation records |
| `tests/simulator/`, `tools/simulator.py` | [Isolated Forever simulator](docs/SIMULATOR.md) scenarios and launcher |
| `.agents/skills/sunder-hillclimb/`, `.codex/hooks.json` | [Sunder request workflow](docs/DEVELOPMENT.md#codex-workflow) and its project reminder |
| `.agents/skills/superpowers/` | Project workflow skills and their [MIT license](.agents/skills/superpowers/LICENSE) |
| `experiments/WowSoundTrigger/` | [Standalone Windows experiment](experiments/WowSoundTrigger/README.md), excluded from addon packages |

For agent work, start with [AGENTS.md](AGENTS.md) and [session context](docs/CONTEXT.md).

## License and provenance

Sunder is licensed under [MIT](LICENSE). Chat began as Glassy/Glass. Keep the [original credits](addon/Sunder/UPSTREAM_README.md) and bundled library notices.
