# Sunder quality implementation plan

> **Completed December 20, 2026.** Independent tasks used Superpowers subagent-driven development and integration review. See [the interface review](../../INTERFACE_REVIEW.md), [test map](../../TESTING.md) and [validation record](../../CONTEXT.md).

**Goal** Make both settings hosts predictable and shorten validation while catching current failures.

**Architecture** Keep the existing registry and native host adapters. Let shared controllers own menu and layout policy. Run independent test processes with bounded concurrency.

**Tech stack** Lua 5.1, Ace3, EllesmereUI, Python, Lupa and the isolated Forever simulator.

**Spec** [Approved design](../specs/2026-12-20-sunder-quality-design.md)

## Global constraints

The work preserved existing edits and saved settings in the active workspace. Mixed changes stayed unstaged through review. The December 21 checkpoint covers all project changes together. No remote publication, gameplay or vendor edits were part of this plan. Paths below refer to `addon/Sunder/Sunder` and `tests/regression/work` unless qualified.

## Review focus

1. Home actions must never reset a profile.
2. Hidden or recycled rows must never redirect a delayed destructive action.
3. A reserved Combat Log slot must survive room creation.
4. A failure inside a nested script must fail the full gate.
5. Unknown translations and arbitrary profile names must remain intact.

## Tasks

### 1. Validation

- [x] Reproduce redundant script loads, dormant guards and workflow side effects. Test invalid selectors, failures, dry runs and isolation in tests/test_workflow.py and runner tests.
- [x] Update tools/sunder.py test with focus and timing, isolate tests/test_release.py and workflow outputs, use shared setup in test_guild_chat.py and test_chat_spacing097.py and run each unique scenario. Replace preview source rewriting with direct expectations.
- [x] Run full and focused CLI checks, compare to 49.1 s and record each script's purpose in docs/TESTING.md.

### 2. Settings hosts

- [x] Reproduce Home reset, invalid confirmations, profile round trips, locale corruption and Edit UI destinations with real registry options and test_edit_registration0910.py. Assert Home has no inferred reset and user names round-trip.
- [x] Fix Modules/EllesmereOptions.lua, EllesmereEditMode.lua, ConfigProfiles.lua, ProfileTransfer.lua and Localization.lua using explicit reset scopes and GetOptionsDestination(path). Cover valid saved ranges, missing values and fallback.
- [x] Run settings and registration fixtures with and without Ellesmere.

### 3. Feature surfaces

- [x] Test archived scrolling and row identity, preview isolation and picker selection in Whispers fixtures. Fix Modules/WhisperUnified.lua, WhisperPeople.lua, WhisperPreview.lua, WhisperHub.lua, WhisperTabs.lua and WhisperWorkspace.lua. Verify bounded rows with long histories.
- [x] Reproduce stale guidance after an auction purchase, a nameplate override removal, a movement lock and an ineffective item unlock in corresponding feature fixtures. Correct shared state and group related settings in Modules/AuctionView.lua, Nameplates.lua, StunMetersOptions.lua, ItemProtection.lua and Fishing.lua. Preserve lock ownership.
- [x] Exercise locked room menus and unsafe slot allocation in test_party_chat.py and tests/simulator/suite/02_dungeon.lua. Centralize room menu and slot policy in Components/WindowManager.lua and RosterRoom.lua for GuildChat and PartyChat.

### 4. Entry points and polish

- [x] Fail a binding label check with the original Bindings.xml and confirm every category and action resolves. Verify minimap fallback never changes layout.
- [x] Update Features.lua, Modules/Config.lua, ConfigSupportPages.lua, Minimap.lua, News.lua and NewsData.lua. Share commands with help and quick actions. Verify slash aliases, support destination and both hosts' Home pages.
- [x] Inspect isolated settings and feature screenshots and compare simulator logs to Blizzard baseline. Iterate on layout problems and independent review findings.

### 5. Delivery

- [x] Reconcile README, AGENTS, development and feature guides, Unreleased changelog and docs/CONTEXT.md. Record independent reviews and live limits.
- [x] Run .venv/Scripts/python.exe tools/sunder.py with test, deploy --dry-run, deploy and package. Require verified installed files and both archives. Retain the backup and report pending live observations.
