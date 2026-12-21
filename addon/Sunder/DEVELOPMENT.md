# Extending Sunder

Work in the repository's `addon/Sunder/` folder. The addon identifier and display name are both `Sunder`. Load first-party Lua through `Sunder.toc` in dependency order. WoW loads `Bindings.xml` separately.

## Register a feature

`Sunder/init.lua` defines the namespace, Ace modules and defaults. Register lifecycle modules with `Core:NewModule` before looking them up with `Core:GetModule`. Add the feature's provider after `Sunder/Features.lua` in the manifest and declare defaults at file load, before AceDB initializes.

```lua
local Core = unpack(select(2, ...))
Core.defaults.profile.exampleEnabled = false
Core:RegisterFeature("example", {
  name = "Example", order = 80,
  buildOptions = function ()
    return {
      type = "group",
      args = {
        display = {
          name = "Display", type = "group", order = 1,
          args = {
            enabled = {
              name = "Enabled", type = "toggle", order = 1,
              get = function () return Core.db.profile.exampleEnabled end,
              set = function (_, value) Core.db.profile.exampleEnabled = value end,
            },
          },
        },
      },
    }
  end,
})
```

Choose a unique ID beginning with a lowercase letter. Use letters, digits and underscores. The platform owns `home`, `profile` and `about`. `Config:OnEnable` registers `chat`, builds and localizes the tree, then registers the AceConfig table. Keep preferences for the same job together and give groups and controls an explicit order. Direct child groups become tabs or pages. Use inline groups for related controls within a page.

## Share navigation and behavior

- Use `Core:GetModule("Config"):OpenSettings(section, subsection)`. For example, `OpenSettings("whispers", "display")` opens History. `Core:GetSettingsPath` maps section IDs into the shared tree. `Ellesmere:GetOptionsDestination` resolves that path for the optional plugin and Edit UI, including localized page names.
- Register commands once in `Modules/Config.lua`. The slash dispatcher, help, Home and minimap reuse those actions. Navigation shortcuts should report whether they opened a destination so the settings host can release focus at the right time. Keep layout editing a separate action.
- Use the public Ellesmere plugin interface when available. Standalone AceConfig must also work without Ellesmere. Both hosts need the same validation, hidden and disabled states, bounds, defaults and confirmations. Expose a reset by supplying `resetOptions` and `resetPrompt` on the feature. For a tabbed feature, set `resetPage` to the page key. The registry guards confirmation, current profile and combat in both hosts. Describe any preserved data. Do not hand those callbacks to Ellesmere’s generic reset and reload action or infer reset scope from action names.
- Use `Core.ConfirmCurrentProfile` and `Core.AcceptCurrentProfile` for profile-bound destructive actions. Verify both ends of a copy or replacement at confirmation time. Resolve recycled rows against the original recipient or record before executing delayed actions.
- Localize complete catalog entries. Preserve literal player text, group names and profile names. `nameLocalized` and `descLocalized` let `Core:LocalizeOptions` skip an already prepared field. It consumes the markers before AceConfig validation.
- Apply `Ellesmere:SkinWindow` only to retained utility windows. A permanent skin on a pooled widget can affect other addons. Use `WindowManager:PresentDialogBacking` for standalone backing and its pooled mode for a dialog that AceGUI can recycle. Keep the native minimap launcher independent. Its angle and visibility live in `Core.db.global.minimap`.

## Chat ownership

| Module | Responsibility |
| --- | --- |
| `Features.lua`, `Modules/Config*.lua` | Assemble Sunder Chat, independent features, profiles and help. Keep the layout toggle in Chat. |
| `Modules/WhispersOptions.lua`, `Modules/Appearance.lua` | Expose Conversations, Groups, Window behavior, Sounds, History and Samples. Appearance collects the shared typography, frames and colors, and Whisper windows controls. Keep each preference in one place. |
| `Components/WindowManager.lua`, `Components/RosterRoom.lua` | Share surfaces, room actions, position locks, scrolling, people rows, opacity, movement and resize behavior. Reuse the roster room controller for Guild and Party. Preserve General and Combat Log when allocating a native slot. |
| `Modules/UIManager.lua`, `Components/SlidingMessageFrame*.lua`, `Components/MessageLine.lua` | Own editor selection, native window integration and transcript layout. Give every row its renderer owner. Preserve drafts and modified link actions. Incoming messages and restored windows must leave the active editor alone. |
| `Modules/Whispers.lua`, `WhisperHub.lua`, `WhisperWorkspace.lua` | Route native temporary conversations, track unread and visibility policy, and manage grouped windows. The other Whisper adapters handle people lists, filters, previews, feedback and reply presentation. Favorites is a filter of the main people list. |
| `Modules/WhisperTabs.lua`, `ConversationLog.lua`, `MessageSearch*.lua` | Keep durable archives separate from bounded reopen checkpoints. Capture before native close, replay in small chunks and cancel stale work. Search spans the selected window or the character's history. Samples stay local and temporary. |

Use the shared Battle.net helpers for editor selection and history reopening. Bind each pane to its verified account and save the full BattleTag as the durable identity. Native reply matching shares the history target comparator. Check identity again for every deferred replay chunk. Keep the character name observed at receipt separate from the saved message and native link. Blizzard's editor owns sending.

## Saved settings and events

`Migration.lua` imports legacy databases by value before AceDB initializes `SunderDB`. Respect existing Sunder data and the explicit pending-migration marker. Keep the upgrade companion metadata-only. Never rewrite old databases or message text.

`ProfileTransfer.lua` validates exported profile settings against the defaults and optional fields. Preserve opt-outs and migration markers across a round trip. Keep character archives, grants and item identities out of profile transfers. Exports use `SUNDER1:` and imports retain legacy prefixes.

`Core:Dispatch` forwards every payload argument. Include the originating editor in visibility events so typing and fading stay scoped to that window.

## Other features

- **Item Protection** tracks desired protection per physical item GUID. Session-owned native locks stay separate. Verify the same copy and ownership before unlocking. Keep the bank-cleanup exception synchronous and limited to Sunder's own backpack locks.
- **Fishing** uses `Fishing.lua` for the temporary key and combat driver. `FishingLures.lua` checks the main-hand enchant, selects a bag lure and configures the existing secure button outside combat. Only the player's keypress executes an action. Keep the equipment macro in `FishingMacro.lua`. Use `/sunder fish options` for setup and `/sunder fish status` to inspect the current action.
- **Auctions** is enabled by default on Forever. `AuctionRefresh.lua` paces watchlist refreshes in the open faction house. `AuctionReader.lua` collects native quotes and handles player-initiated buy and sell requests. `AuctionTrades.lua` observes confirmed transactions. `AuctionReceipts.lua` verifies matched mail as the player collects it. `AuctionModel.lua` scores fresh books against earlier observations and confirmed outcomes. `AuctionLedger.lua` tracks held lots, paid receipts and listing outcomes. Store records per character and confirmed faction market.
- **Stun Meters** separates unit and session eligibility, known aura families and filter labels, and view placement and timing. Use the native custom aura container for protected display data. Interpret identity, source and time in Lua only when the API exposes readable values.
- **Nameplates** owns explicit display overrides. Respect other renderers and restore only settings Sunder still owns.
- **Whitelist** holds exact per-character grants. Keep party command authorization and reset reporting in `GroupAccess.lua` and `GroupResetReport.lua`, independent of the Party Chat window.

## Validation from the repository root

```powershell
.venv/Scripts/python.exe tools/sunder.py check
.venv/Scripts/python.exe tools/sunder.py test --list
.venv/Scripts/python.exe tools/sunder.py test --focus entry_points settings094 favorites095 archive
.venv/Scripts/python.exe tools/sunder.py test
.venv/Scripts/python.exe tools/sunder.py deploy --dry-run
```

Use `.venv/bin/python` on Unix. Choose focused roots from the list while editing. The full suite includes behavior and tooling checks. The dry run validates source and destination. A real local `deploy` runs the full suite, backs up affected addon folders and verifies installed hashes. `package` produces clean and manual-upgrade ZIPs. Keep account data and local backups private.

See `docs/TESTING.md` and `docs/SIMULATOR.md` in the repository for the nested test map and isolated Forever scenarios. Record automated checks, deployment status and in-game observations separately in `docs/CONTEXT.md`. Confirm native rendering, sound, protected actions and actual message delivery in Forever before claiming live verification.
