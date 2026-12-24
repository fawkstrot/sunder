# Sunder — agent working guide

## Every Sunder request

Load [sunder-hillclimb](.agents/skills/sunder-hillclimb/SKILL.md) at the start of every Sunder task. Apply it to **each user message**, including follow-ups and resumed work, even when the skill picker or prompt hook is absent. Read the file by path if necessary. Reload after compaction or changes. Follow the user's current scope, including requests to plan first or stay read-only.

Ask one consequential question at a time through an interactive prompt. Never send a questionnaire. For authorized changes, use the skill's measured loop with Superpowers, an isolated task branch, parallel agents for independent work, and independent review. The coordinator alone records attempts and commits verified gains. Protect existing work. Continue between attempts without routine approval requests.

These Sunder rules take precedence over conflicting generic skill steps, worker templates and helper scripts. Use the addon delivery steps below for authorized addon work. A question, a plan or a workflow edit grants no new installation, merge or publishing authority.

Read [the remaining module invariants](docs/AGENT_INVARIANTS.md) before planning, changing, testing, reviewing or releasing the addon. They are part of these instructions. Keep this entry point and workflow requirements here and put detailed module rules in that companion so this file fits the default instruction budget.

Read [docs/CONTEXT.md](docs/CONTEXT.md) at the start of a fresh session. This file holds durable product and architecture rules; the context file holds dated progress and outstanding work.

## Scope and source of truth
This repository owns Sunder, a modular World of Warcraft addon. Current features include Sunder Chat, unified Whispers, Guild and Party Chat, Trade, Item Protection, Fishing, Nameplates, Auctions, Stun Meters and Whitelist. Future quality-of-life modules register through the same platform. The primary development client is WoW Forever. Do not claim untested Retail/Classic compatibility from TOC numbers alone.

- `addon/Sunder/` is the installable addon and the only production source of truth.
- `addon/Sunder/Sunder/` contains first-party Lua, components, locales and feature modules.
- `addon/Sunder/libs/` contains vendored libraries; preserve licenses and avoid casual edits.
- `compat/ROTBOTForever/` is metadata-only. Its folder and SavedVariables names are deliberately legacy identifiers so WoW loads the previous account data. Never put executable chat code there.
- `assets/branding/` holds the original Sunder emblem and publishing PNG. Shipping TGA textures live in `addon/Sunder/Media/Brand/`.
- `tests/regression/` contains the ported Lua 5.1 harness and native UI fixtures. Historical test filenames are implementation history, not product branding. Run through the CLI so paths and globals are initialized correctly.
- `tools/sunder.py` checks, tests, packages, deploys and rolls back. `.local/` is private, ignored machine state; `dist/` contains generated ZIPs.

Never make normal changes in the installed WoW addon directory or the former Codex output copy. Edit here, validate, then deploy. Never commit WTF data, real conversations, account files, credentials, personal screenshots or deployment backups.

## Working workflow
1. Read this file and the relevant modules. Check Git status and preserve unrelated edits.
2. Make the smallest complete change in `addon/Sunder/`. Preserve the feature registry and shared settings schema.
3. Run `.venv/Scripts/python.exe tools/sunder.py test` (Windows), or `.venv/bin/python tools/sunder.py test` elsewhere. Use `test --list` and `test --focus` while iterating. See [the test map](docs/TESTING.md) for nested cases. `check` is a quick manifest/Lua/asset check.
4. Use `.venv/Scripts/python.exe tools/sunder.py deploy --dry-run` to inspect the target, then `deploy` to install. The dry run checks source and destination. Keep source files stable while tests run. Actual deployment reruns the entire suite, compares source snapshots before and after testing, backs up both affected addon folders, installs the initial snapshot, verifies hashes and never edits SavedVariables.
5. Later Lua changes use `/reload`; new addon folder discovery requires restarting the client. Do not interrupt active gameplay. Distinguish automated checks from actual in-game observation.
6. Every implementation task must update `docs/CONTEXT.md`, relevant product/development documentation, and workflow validation results. Compare the changed behavior against current docs, command references and the Unreleased changelog, and correct stale guidance during the same task. Record automated checks, installed deployment status, and pending in-game observations separately. Keep this durable requirement in AGENTS.md.
7. Run `package` to create the clean distribution ZIP and manual-upgrade ZIP. Read `docs/RELEASING.md` before publishing. No remote project IDs or URLs should be invented.

Use task branches when appropriate. Do not discard user edits or commit/publish unrelated changes. Ask when an actual product decision is missing; do not ask repeatedly for already-authorized local edits and testing.

For UI work and audits, follow the [visual review procedure](.agents/skills/sunder-hillclimb/references/iteration.md#visual-review). The coordinator and independent visual reviewer each inspect actual images and compare affected views again after fixes. Report observed results separately from automated and live checks.

## Product and design system
Sunder feels ancient, powerful and crafted for Azeroth, without being limited to combat. Use the split charcoal stone tablet and molten amber rune as the brand emblem. Keep its silhouette readable at 20–32 px; avoid text, tiny ornaments and excessive glow. Use `tools/build_icons.py` for deterministic TGA/PNG derivatives from the master, not a new icon on every task.

The runtime UI is sleek and restrained: compact headers, subtle header/body separation, neutral one-pixel room outlines and column dividers, shared horizontal edge fades, small monochrome action icons with readable tooltips, and thin selection/unread accents. Sidebars must remain visually distinct from transcripts with compact bounded widths and visible scroll affordances. Keep the existing amber/native theme defaults; inherit optional Ellesmere fonts/accent when available while preserving user overrides. Do not turn every window into a branded panel or add bulky icon-only toolbars.

`bodyPadding` is the universal body inset (default 8 px). It covers real chat, Whispers conversations, people lists, sample conversations, editors and notification text. Headers/toolbars have separate compact metrics. Do not reintroduce the removed black top gradient. Avoid double-insetting nested columns. Use original `Media/Icons/` artwork for actions; no text characters pretending to be icons. Keep text within controls at small widths and large font sizes. Full-width filter tabs are All / Unread / Favorites, with an accurate unread counter and a meaningful zero state.

Title and member typography belongs to shared Appearance. Keep title geometry and decoration out of settings. Keep the shared title geometry, body padding, and whole-window frame choice under their existing owners. Use the same Sunder settings window with or without Ellesmere. Center title labels and actions on the shared outer title centerline. Continue masked backing through the title seam. WindowManager owns unboxed title actions on both frame styles, with 12-unit glyphs, 24-unit chat targets, warm hover and persistent selection. Preserve shared row selection behavior.

AAA quality means coherent behavior, spacing, accessibility/readability, reliable state, bounded work and visible feedback—not extra decoration. Keep transitions smooth and cancelable; stop per-frame work when idle. Bound replay, rendered rows, sample data and notification queues. Durable conversation logs retain messages until explicit clearing. Offer review at an estimated 4 MiB. Reuse shells and controls. Never steal input focus on incoming messages.

## Architecture and invariants

- Whitelist.lua owns exact character/realm grants per local character. On Forever, the full regional name with surname and its -Forever form share one identity. Preserve explicit foreign realms. Never match by first name alone. CharacterInput suggestions fill the field only. Confirming a name selects it, and permissions are independent and default off. GroupAccess handles explicitly authorized, case-insensitive whole-message party commands outside the Party Chat UI. Acknowledge once without a countdown. Require unchanged membership, requester GUID, explicit offline status and local leadership before resetting. Keep pending work session-only. Report observed results once after the same requester has stably reconnected.
- GroupResetReport snapshots server time at ResetInstances. Keep bounded completed history per local character, requester GUID and dungeon. Count only confirmed successes once per dungeon per action. Hourly warnings are estimates and never block a reset. Never persist pending commands or reports.
- `Sunder/init.lua`: namespace, defaults, Ace modules and database initialization. `Migration.lua` imports legacy data before AceDB initializes `SunderDB`.
- `Features.lua`: modular settings registry and Chat hierarchy. Chat contains Windows, Appearance, Messages, Visibility, Whispers, Guild, Party & Raid and Trade. Practice belongs in Help & about. Old links resolve through the shared route map. Item Protection remains separate. Layout toggles belong only on Chat pages.
- `Modules/Appearance.lua`: shared body/font/header/surface controls. Preserve one owner for each setting and existing user values.
- `Components/SlidingMessageFrame*` and `MessageLine.lua`: native history-backed smooth renderer and clipping. Keep secure/restricted geometry out of unsafe Lua operations. Reflow correctly on resize and editor growth.
- `GuildChat.lua`: a dedicated native GUILD-only window, event-driven rank-sorted roster, public notes only, and bounded per-character/guild/realm recent recall. Preserve other chat windows and global roster preferences; never include officer notes in the model or saves. Virtualize visible member rows, yield roster scans, cancel stale guild/frame work, reuse native-slot shells, and stop work while hidden. Guild and future chat rooms must use the shared Whispers room chrome and movement/collapse primitives, not a bare detached chat tab as their visible shell. Guild has a separate real room root with always-available header drag, minimize/restore, maximize/restore-size, global edit-mode resize and one Ellesmere mover. Keep the roster compact, scrollable and selectable; selection must not open a whisper automatically. Shell adapters may share methods, never inherit Whispers session/preview state. Record actual visual checks separately from fixture geometry checks.
- `UIManager.lua`, `DetachedChatDock.lua`, `MoverFrame.lua`: editor ownership, dock/undock, movement and resizing. Plain message-row and blank-viewport clicks select the owning native editor for the next Enter without opening/focusing it or changing drafts. Preserve modified link actions, unrelated field focus and edit-mode movement; keep global native input functions intact. Hard screen clamping is intentional; the old 20 px magnetic edge snap is not.
- `Whispers.lua`: routing, unread/notification policy, state and persistence. Workspace/Hub/People/Unified/Feedback/Reply/Preview split presentation and interactions. Preserve native text rendering, links and input routing; do not globally replace Blizzard's secure chat-input selection functions.
- Favorites are a filter/section of the main Whispers window. The separate Favorites workspace and roster were retired. Legacy `favorites` window IDs resolve to the main window only for migration. Do not resurrect separate routing, launchers or extra Favorites geometry. Intentional custom groups and detached conversations remain supported.
- Conversations displayed in any foreground workspace suppress new toasters and retire their queued toasters, including while scrolled back. Select the intended person before expanding a minimized workspace; ordinary selection acknowledges only that person. Clicking a toaster opens the owning conversation and clears that person's queued toasters. Outgoing text is differentiated from incoming text. Character names include last names when available.
- `WhisperTabs.lua` owns per-character durable transcripts (`whisperArchive`) separately from open-tab checkpoints (`whisperTabs`), keyed by stable character/Battle.net identity. Closing archives before native teardown; only confirmed deletion forgets a transcript. Closed conversations with retained messages stay in All, and starred contacts stay in Favorites. Preserve early-startup checkpoints until restore consumes them; keep durable history and chunk native replay. Keep timestamps, directions, profiles, favorites and protected-item GUIDs through upgrades. Preview/test scenarios are session-only, never real recipients, and must be clearable without affecting real data.
- `Ellesmere.lua`, `EllesmereOptions.lua`, `EllesmereEditMode.lua`: optional capability-checked integration. Ellesmere offers one shortcut to Sunder’s own AceConfig dialog. Keep plugin builds and search passive. The dialog, native fonts and minimap controls work without Ellesmere. Native Edit UI uses registered elements, size/position callbacks and options links; save/discard, minimized state and combat deferral matter. Do not expose unused built-in ChatFrame slots: initialized is not open. Ellesmere's own snapping preferences remain its responsibility.
- `ItemProtection.lua`: desired protection is saved per physical item GUID; session-owned native locks are separate. Never unlock a foreign lock or a replacement item in a stale slot. Ordinary pickup was verified in-game; universal selling/trading/destruction protection remains unverified. Bank-sort compatibility suspends only our backpack locks synchronously around bank cleanup and immediately relocks, even on errors. Never release locks for use/pickup/cursor operations, timed unlock windows, vendor, trade or bulk bag-sort paths. A same-call bag-use/movement exception was live-tested and allowed destruction; it was removed. Native cursor GUID relocking is not a verified disposal barrier. Retain strict locking until a separately verified selective protection mechanism exists.

## Branding, compatibility and migration
Display name and namespace are Sunder; a module may be called Sunder Chat. Primary slash command is `/sunder`; `/sun` registers only when unused. `/rotbot`, `/rotbotforever`, `/rb`, `/gl` and the old protection binding remain intentional aliases.

Keep legacy identifiers only in the migration module, companion loader, compatibility aliases/bindings/import prefixes, migration tests and provenance. Preserve original copyright and third-party attribution. Migrate full database tables by value without rewriting message text. Never overwrite an existing `SunderDB` with old data on later starts. The old folder is a data-only loader after deployment; two real implementations must not run together.

## Validation and release discipline
Run relevant behavior checks after changes, then the standard test command. Do not silently remove coverage to make a test pass. The harness includes renderer/input, resizing, window state, previews, routing, history, favorites migration, item locks, bank sorting, Ellesmere edit registration, standalone fallback and Sunder migration/commands/assets.

Report exactly what was tested. Native protected behavior, new APIs and visual changes need in-game verification; do not imply mocked checks are live validation. Current live testing/deployment is on WoW Forever. CurseForge project ID is 1798860. GitHub origin is https://github.com/fawkstrot/sunder.git; the upload token is stored as a GitHub Actions secret, never locally in source. The user confirmed successful CI and upload; approval/publication status is tracked in docs/CONTEXT.md. See docs/RELEASING.md: curated versioned changelogs, explicit tagged releases, and manual upload only. Never commit tokens or invent supported game-version IDs.

Room title bars drag the owning window. A per-window title-bar lock prevents movement. Unified Whispers filters occupy their own full-width row; sidebar dividers and scroll content begin below it. Preserve horizontal edge fades above continuous body backing, including native chat windows.



WindowManager.lua owns shared window action construction, position-lock policy and native header adapters. Native undocked tabs (including Combat Log) drag from the header outside edit mode and retain native filters/docking. Main chat can collapse to its native tab bar and maximize/restore through the shared header. Its lock covers header movement, tab dragging, maximize and resizing. Keep native selection, filters, drafts and receiving active while collapsed. Guild unread is incoming-event/session-only, suppressed while its expanded conversation is visible, acknowledged on restore, bounded, and never produces toasters.


Normal header movement must use a visible drag driver under UIParent, independent of the edit overlay. Move the visible main chat root with the same native engine path as Guild/Whispers, then transfer its final position to the saved anchor. General's title and unused title-bar space move the window directly. Secondary native tabs retain reorder and detach. Keep action and counter click ownership and do not reintroduce a dotted move grip. Validate intermediate held-mouse movement, not only release position.


WindowManager:ApplySurface is the single owner of body backing plus horizontal fade, perimeter borders, header fill/separator and sidebar separation for main chat, native detached windows, Whispers and Guild. Adapters supply geometry and preserved appearance overrides, not extra paints. Native headers and tabs inherit the visible root display layer; never force them to LOW beneath the surface. Renderer rows suppress their own background when a shared surface owns the window. Validate opacity zero, collapse, pooling and reflow across all adapters.


Shared-surface cache keys must include scalar color channels, fade proportions, root dimensions/level, body visibility and adapter geometry; do not key only by mutable settings-table identity. Native surface subscriptions should filter relevant appearance keys. Shared drag drivers must stop on target hide and release; reused frames keep one hide hook with the current stop callback. Retire native separators alongside old header fills so only the common rule paints.


All visible window types use WindowManager:CreateWindowResizer; main chat must not require global edit mode for its normal corner grip. Report visible native content through `WindowManager:UpdateContentExtent` so the outline, body and grip share its actual bounds. Native editors are contained. Keep animation overflow and reclaimed editor space within the same visible window bounds. Native headers offer a window menu with a valid settings destination and an explicit return action when undocked. Favorite mutations must update current records and archive/contact metadata; recycled row actions read their current identity.


Toggle action selection belongs to WindowManager:SetActionSelected/RefreshAction: outline when inactive, filled silhouette plus persistent accent when active; hover must not erase state. Stars, pins and position locks share this rule. Header unread numbers must represent unread messages, not open conversation totals; people rows use the shared unread badge component, including samples. Keep selected opacity/readability and reserved label/badge widths at large fonts.

Room collapse/restore transitions belong to WindowManager; adapters must not pre-position or resize a room before the shared transition guard. Header unread indicators sit between the existing title icon and name, with shared tight spacing and width based on the displayed digits. WindowManager shares General's title inset, gap and selection line with room headers. Hide the zero and its space. The same button covers the title mark and visible gold digits. With Normal motion, visible unread tab labels and counts share a repeating gold cue until read. Stop it on hide, reuse and transfer. Reduced and Off stay steady. Non-tab badges keep two swells over two seconds on actual arrivals only.


Visible resize geometry (viewport, scrollbar and overlay) must update synchronously through the shared renderer geometry method. Coalesce history/text reflow separately; do not defer visible resize chrome behind the render queue.


Window header commands use WindowManager semantic capability descriptors and shared layout/state refresh. Menu, maximize/restore-size, roster, dock-to-main and directional collapse have distinct icons with stable meanings. Do not repurpose a glyph for another command or recreate per-window state/tooltip rules. Disabled controls stay visually disabled during hover; hidden controls clear pressed/hover state.


Collapse validation must assert intermediate shared-surface height and opacity, not only root geometry/end state. Body surface presentation belongs to WindowManager for every adapter, independent of list layout. Header counters use LayoutUnreadIndicator; idle title glyphs use StyleTitleIcon across native tabs and room headers. Semantic toggle callbacks refresh selected state/tooltips after mutation.

Room collapse is an opaque geometric clip, not a fade-out: keep body backing, native content and active people list visible during the full transition, hide only at completion, and restore editor overflow afterward. Validate actual surface/content/list bounds through both directions, not just root height or end states.

WindowManager owns room body visibility/opacity and sidebar width bounds as well as collapse transitions. Feature adapters supply content measurements and layout, not alternate body lifecycle policies. Responsive compaction must not silently override Show actions; a show command must reveal content or restore sufficient geometry.

WindowManager:UpdateScrollRail owns vertical scrollbar appearance and pointer mapping across Sunder windows. List and archive adapters use UpdateListScrollIndicator. Downward dragging advances toward the bottom and the drag driver stops on release or hide. Interactive scrollbar controls must sit above row content; preserve a subtle track when all rows fit. Empty conversation wording describes selection state without assuming routing, newcomers or detached tabs.

Use sentence case and normal punctuation for empty-state messages; do not introduce all-caps headings.

Anchor list rails to the viewport edge through WindowManager:UpdateScrollRail. Body padding belongs to row content, not an extra gutter between scrollbar and sidebar divider.

MessageLine geometry must use its owning renderer layout width, never the global General width for detached/room rows. Reserve scrollbar clearance within text bounds, including zero body padding. Header metadata counters use shared action layout and remain independent of roster filters/visibility.

Guild recovery must tolerate a missing per-character native slot mapping after a rename/reset: recover only one open, dedicated GUILD-only slot with the expected title, including a visible replacement renderer when the native frame is parked. Never resurrect closed slots or take over mixed/ambiguous windows. Bindings.xml is automatically loaded by WoW and must stay outside the TOC. Use the localized category key on every binding. A separate header creates an extra action in Forever. Keep the legacy binding and internal editor overrides hidden, with readable fallback names.

An explicitly mapped Guild slot with an empty message-group list must regain its native GUILD subscription on restore and after native chat settings refresh. A missing mapping still requires a unique open GUILD-only slot. General duplicate suppression belongs to a side-effect-free Guild event filter and requires an open room with verified native registration and a bound renderer. Keep General's saved subscriptions and other tabs intact.

Person metadata uses shared WindowManager detail formatting/font/color policy: smaller non-wrapping level/class text, muted class color, bounded row width. Preserve Guild rank/public notes separately. Show only available character data; no invented levels, automatic inspect or /who requests. Current friend presence remains session-only/event-driven; last-known class/level persists per character in a bounded 200-contact cache; reused rows must clear unknown details.

Window geometry locks apply to shared resize drivers and Edit UI size callbacks, not only drag. Cancel active resizing when locked; do not allow maximize to bypass the lock. Whispers person labels use explicit top anchors/heights with metadata, and a centered single line when unknown. Own-message tint uses one renderer policy based on native sender/line metadata or structured sender links, never body substring guesses. Guild MOTD belongs to the bounded caption, not duplicated in transcript/history.

Guild roster uses compact two-line identity rows with subtle separators; full rank/public notes live in selected member cards and hover tooltips. GuildInfo is a responsive body drawer, not a separate window or duplicated shell. Actions resolve current roster identity/guild at click time; opening cards never sends messages/invites. Favorites are shared per character across Guild and Whispers through Whispers:SetPersonFavorite. Guild-only legacy favorites migrate once into whisperFavorites; unstar updates live records, archive and startup snapshots. Favoriting never opens a conversation or sends a message. Guild pins remain guild/character scoped. Shared filter/action/inset styling belongs to WindowManager.
