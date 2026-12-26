# Sunder simulator workflow

Use the simulator for repeatable addon startup, Lua-error discovery, screenshots and interactive experiments without controlling WoW. Its UI is an approximation; protected behavior, nameplate visibility, pointer geometry and combat behavior still need the real Forever client.

## Unread phase

Version 0.1.41 reads the reverse argument of `AnimationGroup:Play` but ignores its elapsed offset in `animations/play.rs`. Use actual captures for the light placement, the selected underline and steady text. Use the [clock fixture](TESTING.md#unread-timing) for staggered starts and check actual phase in Forever. The line along the header divider is a separate opacity transition. Capture it by stepping the shared driver after a synthetic live wake, then repeat with Reduced motion.

## Trade editor

The first case in `15_trade_board.lua` opens Trade without a receiver slot. It supplies synthetic joined channels, runs the input binding and checks the inherited native editor, header and list bounds. Check a floating draft on 7, mount, park, return, reuse 7, move Trade to 4 and change the instance. Call `OnPreSendText` directly for the last opportunity to reject a stale target. It fires the native notification without sending anything. Change a regional suffix only in the channel list, channel record or native header while the number and instance stay fixed. Check a regional status change and manual channel reuse, including a changed shard. Force a Party to Instance header refresh and a raw channel attribute change under unsent text. Neither is a command from the player. Retest Escape, focused search and a parked General draft during slash entry. Simulate a stable party session, a new one and a leave before roster refresh. Repeat for Raid and Instance. Change the guild key without changing the command. A parked draft must return only for the original group, and leaving the group must block stale text before submission. Start another command with a pending roster or unknown guild, then resolve a new group. The native field must be empty before submission and stay empty after a fresh command. Verify a known, unchanged group keeps its text. The fixture restores the native channel APIs even on failure.

## General unread counts

The saved-order case in `12_room_access.lua` puts Combat Log before General, simulates 42 unread Trade offers and 105 lines in General and narrows the window until Trade moves into overflow. Check **42 General 99+**. Widening brings Trade back and clears the bubbles count. Selecting General clears its count. See [the visual checks](INTERFACE_REVIEW.md#general-unread-counts).

## Expanded Trade posts

The offer and chatter case in `15_trade_board.lua` checks both post edges, consecutive rows, Whisper, the pitch and the order of two offers through a wide to narrow resize. [Compare actual captures](INTERFACE_REVIEW.md#expanded-trade-posts) at both widths. Check the return from Compare and verify that the bronze line ends before the next seller. Keep the named checks separate from live clicks.

## Trade search field

The comparison case in `15_trade_board.lua` checks the real field, magnifier clearance, prompt alignment and search focus through resize. It compares exact links, returns to the prior view, clears the search and checks that General's unsent text survives. Use synthetic data. Inspect both themes with the field empty, hovered, focused, populated, cleared and next to Back, Clear and 5m. Direct field edits exercise search callbacks. They do not validate the system clipboard.

## Room reply fields

Run `14_guild_information.lua` in isolation as well as in the combined suite. The first available Guild slot may have a voice-only editor. Verify both the active native field and its visible owner, then insert text and move the caret mid-string. The tests drive Enter and WoW’s channel parser with synthetic recipients, flush the next-frame callbacks and never send the message. Check the native receiver and the voice flag separately. A warm slot alone can miss this failure.

The seller conversation case in `19_trade_whispers.lua` checks a matching name, a different recipient, a filter that hides the name, a borrowed box and the top editor above a pinned offer. Compare list and tab layouts, short and wide windows, a large editor font, an empty field, General, Guild, Party and a subgroup override in Raid. Capture both themes with the same synthetic messages. Include a 32-unit selected row with the name scrolled 16 units above the viewport, then bring the name back. Inspect the cursor itself and the line of text. A visible edit box alone does not prove the caret fits. Use native Forever checks for actual sending, IME behavior, protected input and blink timing.

## Current validation

Run `python tools/simulator.py tests --wsl --timeout 300` under the project environment. For [shared windows](WINDOW_MANAGEMENT.md#share-a-floating-window), `18_window_groups.lua` exercises room transfers, the native Combat Log, failure and retry, restored geometry and input. Repeat the scenarios with each member in front. Drag both folded edges and switch directly to a different tab. Check that the visible room can still provide its coordinates until the transition finishes. Check the surviving title, one grip, the rear member’s draft and the order beside General. `11_chat_feedback.lua` also checks a 315 × 201 empty Whispers window through expansion and return. The title covers part of the transcript area in list view.

Capture both styles with synthetic data. Compare General first and second, the same group expanded and collapsed, a tab held above a second header, a large-font overflow menu, the main row after a group minus and an independent pop-out. Send three synthetic arrivals from two senders through the whisper observer. Verify the total and tab count agree when there are no older messages. Compare top and bottom notification placement, a second page and dismissal. See [what to inspect](INTERFACE_REVIEW.md#floating-chat-tabs-and-whisper-alerts). A simulated pointer or a direct event call cannot establish live pointer targeting or protected behavior.

Run `14_guild_information.lua` for Guild Overview. Confirm that Levels and Ranks open the same Members as their chart labels and that choosing a location scales the bars to the largest online group. Change presence with Favorites open, then return from a card. Repeat with the 760 × 462 and 490 × 253 synthetic rooms, standalone and with Ellesmere. View the rendered captures at 1×. Check the guild name, totals, active selectors, two-column layout, hover and card return position. At 348 × 253 with 18-point type, check that the stacked favorites share one scrollbar with the rest of Overview. Use synthetic guilds only.

For [interaction and legibility](INTERFACE_REVIEW.md#interaction-and-legibility), run the named suite against the same snapshot used for inspection. `03_native_dock.lua` checks filter layout after button and menu selection, narrowing, temporary unit filters, Reset, Revert and showing the parent again. `13_chat_polish.lua`, `14_guild_information.lua` and `15_trade_board.lua` exercise the chat, Guild and seller link owners. Synthetic link bounds verify placement and cleanup. They cannot confirm the native pointer hit on a wrapped link. Use a real General line for the visual comparison, since a taller standalone test label can leave a misleading gap.

For the held-pointer checks, leave a floating Whispers badge hovered while another message arrives. The tooltip and badge should agree without a second mouse enter. Repeat on Guild and Party, then read the title hint after a party becomes a raid or a window is locked. The feedback exercise in `11_chat_feedback.lua` also compares the visible Whispers count with its hint.

For a view that creates detached native tabs or custom groups and immediately opens settings, let AceConfig finish its queued redraw before interacting. Opening a dropdown while the preceding page is being rebuilt can capture a closed menu. Keep that original result, trace the refresh and check the same choices, widths and targets after the actual page is visible. An empty screenshot or a menu that never opened cannot confirm the choices.

Give three saved groups the literal names Trade, Trade (2) and Whisper group: Trade. Open Windows with a separate native Trade tab. Compare the three numbered group choices with their Whispers cards and Visibility checkboxes. Scroll far enough to read the first and last cards. Verify each target by ID, including the detached tab. Check the displayed names again with only the last group open.

In a synthetic combat transition, hold a floating Party title and the General bubbles in turn. Read the same tooltip on entry and exit. Check the player-selected opacity separately. For Stun Meters include an aura without a known source, target and focus together, a tall narrow bar and a wide bar clear of the quest tracker. Keep real protected behavior and live HUD placement on the in-game checklist.

For a maximized General view, add enough messages to cross a player frame in the simulator. Compare Aged bronze and the plain frame with the same message list at default, zero and full background opacity. Disable both edge fades for the extremes. At zero the HUD is visible through the body. At full opacity the plain frame covers it. The simulated bronze frame can reveal the HUD well beyond its small corner cutouts. In wow-ui-sim 0.1.41, `src/iced_app/quad_builders_textures.rs` reads slice margins for regular textures, while `src/iced_app/masking.rs` maps a mask across its full rectangle. Sunder requests six-unit margins for the 16 × 16 mask. Keep the native corner treatment and live overlap on the Forever check list. Avoid changing saved opacity or moving Blizzard frames to compensate for a simulator image.

Open Home → Chat → Windows with a custom Whisper group named Trade. Read the picker at 1× in both styles. Expect **Whisper group: Trade** and **Trade** on separate lines and the original group name intact. Check the anchored space as well as `IsTruncated()`. In 0.1.41 a plain `GameFontHighlight` changed from Guild to Trade can keep a width of 30.168 for a 30.624-unit string. The simulator's `text.rs` ignores intrinsic width changes up to 0.5, but wrapping can still report two lines. Compare actual pixels with the same string after a wider value. A falsely reported wrap had the same visible label in ten renderings. Keep real truncation, unavailable controls and missing text as failures.

In `11_chat_feedback.lua` compare the visible conversation with the filter. Selecting Unread can hide the selected name in the list. Opening a reply from that transcript should restore All, show the original recipient on the editor and leave the other conversation unread. Include native-style sender links in the visual probe and avoid sending the draft.

In `05_home_navigation.lua` distinguish two long profile names on hover, check the selected value and verify cleanup before reusing a stock control. Hover Text options before and after it expands. Member size should stay visible. In `17_profile_filters.lua` change, copy, reset and import a profile during an open search. Verify the current request restarts only when the active rule changes. For visual comparison open Show context, leave the untouched message copy open, change to a profile hiding the matched phrase and let the new search finish. The copy should close and the original query should show an empty result. Keep the draft and address cases separate.

Open the actual font selector over Appearance in both styles. The active face should be legible at normal label size, the list should cover the settings below, and a stock SharedMedia control should still have its own font. Leave the pointer over Unread as eight new whispers arrive in `11_chat_feedback.lua`. All indicators and the open tooltip should agree without moving the pointer. Use a bounded OnUpdate check in `16_detached_reader.lua` because layout and queued messages render on separate frames.

The whole-interface pass pairs the [behavior checks](TESTING.md#whole-interface-checks) with direct inspection. In `03_native_dock.lua` exercise a real dock change and inspect the settled Combat Log against the active root. In `05_home_navigation.lua` read the actual nested text size and justification before and during highlight, then release the frame and check pool reuse. In `16_detached_reader.lua` look for two visible messages after leaving the hub. Verify the clipped viewport and hit rectangle, allowing the extra space reserved by the renderer for animation.

Inspect the **same build** in standalone and Ellesmere, including the embedded Blizzard category, shortcut, nested pages and overlays. Walk through the player tasks on ordinary and constrained windows. A dialog opening correctly does not establish that a field fits, a hover label stays put or a disabled button is readable. Keep native menu captures separate from clean scenario comparisons and record which interactions still need the client.

**Typed pipes.** In v0.1.41 a stock FontString without any addon returned the original escaped text from `GetText()` while the screenshot omitted a literal texture-like sequence after the pipe. The same difference was visible in the Guild member excerpt. Inspect both the pixels and the underlying string. Check this case in Forever before changing the escaping. Use the actual frame as the input to an open Guild card because native recall updates replace temporary injected history.

Run the full named suite. `15_trade_board.lua` passes synthetic deliveries through the actual Blizzard filter registry with explicit ignore and censorship decisions. It checks professions and enchantments in regional Trade, linked items in Trade (Services) - English 44, an official Trade (Local) record in Ironforge, a crafted sale in Trade - English 44 on local slots two and seven, 100 repeats, changed terms, the wrong zone on slot two, a second frame, unsupported links, a minimized tab, closing and routing preferences. Use a distinct seller GUID. Only new offers and changed terms increment the background count. General’s extra count clears when the room is selected or closed. The direction test sends 12 mixed messages through the registry. It selects Selling and Buying and checks all five original matches per side, narrows each search and verifies the two Other rows. The mixed list test follows a trade, a price without a verb, a linked question, a price check quoting gold and a reply from the seller. Check the selected seller and the exact results on returning from Compare. An asynchronous arrival test exercises the real batching timer, a watch star, the 30-second gold cue, a repeat at 29 seconds and a seller’s item control. Send a corrected Discord invite that changes only capitalization. Open the seller and click each rendered address. The focused field must contain exactly that destination. Its asynchronous comparison checks a delayed EditBox notification, a misleading plain-text label, return, hide and restore. `14_guild_information.lua` also compares two Activity visits, checks that Overview leaves them intact and opens a new member from the rendered list to arm and cancel a reminder. These checks never require a live recipient.

Follow [the visual review procedure](../.agents/skills/sunder-hillclimb/references/iteration.md#visual-review). Capture the same data and dimensions before and after each visible fix. Keep the exact build, inspected images and observations together in private evidence. Check a 560 × 245 view, a 680 × 430 view and large text at 348 units wide. Exercise Trade at 280 × 160 with 32 units of padding and at 352 × 160 with large messages and long names. Include both styles, keyboard focus and hover. Also inspect the actual controls reached through each settings page. Keep native button targeting, live channel delivery, guild API availability and combat restrictions separate.

`14_guild_information.lua` signals a synthetic guild roster, opens the four tabs and More, checks linked class and location bars, the level cap and the MOTD, follows a validated web link into the copy field, exercises the directory, verifies the return to chat and clicks First new after 30 messages. `11_chat_feedback.lua` samples the title, glow and count together past two seconds. It checks a layout refresh, motion changes, overflow and acknowledgement. Those tests exercise Sunder callbacks without sending a message or accessing the system clipboard.

The reload cases in `14_guild_information.lua` seed a selected native Guild-only window and call the restore path before opening a room. Check its castle, roster, four tabs, Pop out and receiver identity. Supply both a named realm and the literal empty realm observed on Forever. In the regional case, open Activity and verify that only the roster member's sale counts. Forever passes message groups and channel pairs as variable arguments. The v0.1.41 simulator can return a table for either list. Only the synthetic setup converts those lists, then restores both functions. Use the login timer and event permutations in [the Lua fixture](TESTING.md#room-access-and-party-startup) alongside the visual checks.

`13_chat_polish.lua` checks a real main-width settings change through the native tab callbacks, First new after 101 arrivals, the displayed hyperlink callback with an unsent draft, and Show context with a return to the same filtered results. Run the whole named suite to include actual Ace controls, header states and native transitions. Check the selected room mark and Pop out icon in both styles. Compare the search action with the row separator, the jump arrow with the resize grip and the two saved-copy views. Keep the copy box focused only after a click. A simulator callback does not verify hardware link hit testing, operating-system clipboard contents or native locks.

`12_room_access.lua` seeds a retained conversation, selects closed Whispers in the main window and switches repeatedly between Whispers, Combat Log and General. Each return to General must preserve the unsent text and cursor without taking focus. It checks a docked divider drag from 197 to 223 units, changes the floating preference to 181, then checks **Pop out room**, redocking and a double-click reset. Follow a synthetic whisper through its unread badge, narrow overflow and selection through the three-dot menu. Opening the list leaves it unread. Put Combat Log first, hide and restore it and compare the actual button rectangles and list order with the wide dock while Trade is selected. These cases also check the background Whispers icon and the single selection line. Verify both arrows sit just before the rightmost minus without a header X. Reorder Combat Log before General and check that the bubbles and their click target move with General. Remove all other tab choices and confirm that the divider remains without the General underline. Close stays absent for guilded Guild and primary Whispers. Exercise Close from both floating and mounted Trade menus. In Party, check the title and icon while solo and while grouped, then check the shortcut color after Close. Check [room access](TESTING.md#room-access-and-party-startup) in both standalone and Ellesmere sessions. Hardware input and protected behavior still need a live check.

The four cases in `11_chat_feedback.lua` check the Whispers filter and counter fonts through hover, press and selection, sample the two peaks behind a steady number on both a room header and the minimized Whispers tab beside General, and verify exact jumps among eight identical arrivals. The last case checks a title with 200 units of headroom, then 150, to exercise compact rows and a smaller page. Check the rail, dismiss target and title clearance. The motion tests cover reuse, read, hide, Reduced and Off. `04_native_input.lua` covers reading back and `05_home_navigation.lua` checks disabled shortcut help. Report simulator behavior separately from client timing and visual inspection.

See [Testing Sunder](TESTING.md) for test ownership and [the dated results](CONTEXT.md) for the latest baseline comparison. Use `tests --wsl` to exercise the native controls and separate `smoke` runs to compare structured diagnostics. A named run must report a positive count with every test passing. A Sunder callback error in the log fails the run even with a green summary. An explicit scenario execution error fails screenshots too. Keep the PNG and logs for diagnosis.

Run the named checks, then replay all six smoke scenarios against a fresh Blizzard-only baseline. The Auctions smoke test passes synthetic price levels through the live scan and ranking code. It checks the leading candidate, lot size, all eleven rows and prior sample count. Its simulated auction house closes before display. No transaction is sent.

## Preferred Linux/WSL workflow

The double-click launcher now uses **Ubuntu-26.04 / sunderdev in WSL2**, running the official Forever v0.1.41 Linux binary. The Windows binary remains available by omitting `--wsl`. This keeps the release constant for platform comparisons; it does not track unreleased master.

On the configured WSL machine, install the pinned simulator once and sync Blizzard UI sources before the first run. Re-sync when the client changes. The launcher expects the distribution and user named above.

```powershell
.venv/Scripts/python.exe tools/simulator.py setup --wsl
.venv/Scripts/python.exe tools/simulator.py sync --wsl --timeout 900
```

For [automated checks](#automated-checks), run the named suite and make a new baseline. Open the GUI separately for interactive work. With the GUI running, `inspect --wsl` sends a read-only diagnostic script through wow-cli. The latest isolated Linux session must be the only available server. The diagnostic reports initialization, simulated location, time, reported FPS and Party slot. Reported Lua FPS cannot establish interaction latency. Close the GUI when done. A fresh launch resets session data.

**What the scripts mean:** `startup.lua` is an initialization/settings-opening smoke check and GUI setup; `dungeon.lua` supplies fake party/instance/combat/health state and checks CVar behavior. They are neither simulated dungeon gameplay nor visual health-bar assertions. The original wrapper checked a completion marker and collected a separate Lua-error report. These supported startup hooks remain useful for reproduction and screenshots.

**Official named tests:** `tests` now calls `wow-sim ... run-tests Sunder`, loading the bundled TestFramework and discovering named `test`/`async_test` cases with upstream assertions. Source tests live in `tests/simulator/suite/`; each run stages a disposable production-source copy with a `Sunder/tests` directory. Tests never ship in the production addon. Linux staging lives in `/home/sunderdev/.cache/sunder-simulator/test-runs/` to avoid Windows-mounted-file metadata failures. Logs/results remain in the repository's ignored run directory. A summary must exist with at least one test and zero failures to pass. Upstream runner assertions do not replace the separate baseline/smoke error inventory.

Our existing `tools/sunder.py test` remains the fast Lua mock/regression, packaging and workflow layer. Simulator tests load actual Sunder plus Blizzard Lua against the simulator's API implementation. Actual Forever observation is a separate third layer. The named tests cover startup, AceConfigDialog navigation and pool cleanup, canceling and accepting a scoped reset, Home actions and search focus, binding labels, an actual update link and window reuse, dungeon preferences and synthetic health, and asynchronous Party Chat renderer selection. They also toggle Combat Log through the registered settings control, check draft retention and editor space in General, and exercise scrollback, unread feedback and a click to jump to the newest message. Two additional cases exercise a width link from General through lock, release and unlink, and compare pooled message heights and sender colors at sizes 24 and 13. The typography test in `04_native_input.lua` compares the displayed General and Whispers titles, unread count, member name and row size with the current options. It exercises independent sizes, resetting each one and the title cap, then checks that General fits on one line. Two Home tests check navigation indentation, the four heading rules and all ten visible shortcuts with hover feedback after layout. The Match size test clicks Cancel before choosing a source, then links width and checks that Windows returns to Whispers both times. The shortcut case uses a stand-in plugin host and real Sunder buttons to compare the Home route, direct navigation and reuse. The Fishing case checks invalid and valid keys, Enter, OK and preservation of an unfinished edit. The Profiles case pastes a different string during a pending confirmation, reopens the editor and checks that the previous import cannot be applied. The divider case in `10_people_divider.lua` checks the Whispers list, scrollbar, hit target and transcript bounds while dragging, followed by release and double-click reset. It measures the indicator against a synthetic pointer near both ends of the divider and while held, and compares the smaller action icons with the title centerline. Manual-clock tests are an upstream option for future timed scenarios; this suite uses the runner's async callback mechanism and does not claim manual-clock coverage.

**Installation on this machine:** WSL2 and WSLg were available, but no distribution was installed. Ubuntu 26.04 supplies glibc 2.43/ICU78 required by the release. The initial Ubuntu 24.04 attempt could not load the binary and was removed after replacement; it had no pre-existing user data. Runtime packages installed: libicu78, libasound2t64, libudev1, libvulkan1, mesa-vulkan-drivers, libxkbcommon0, libwayland-client0, libx11-6, libxcursor1, libxi6, libxrandr2 and libxinerama1. Linux binary location: `/home/sunderdev/.local/share/sunder-simulator/v0.1.41/`; archive SHA-256 `6958e8c0b6e24d56970637996a5dd4a0c97c39462542b13a673263eec81a8fff`. `setup --wsl` verifies/extracts the archive; `sync --wsl --timeout 900` synced 4,493 UI files into the Linux user's cache. The launcher assumes this named distro/user exists; it does not silently install a distribution.

**Historical baseline on November 19**. Three of four named tests passed on both Windows and Linux. The Party test exposed ChatFrame2 reuse. It remains enabled and now checks refusal of an unsafe allocation as well as opening an ordinary slot. Linux baseline retains the SocialToast errors; startup comparison adds none. Linux live IPC query and connected screenshot succeeded; rendered screenshot still shows clipping/layering. WSL graphics initialization logged EGL warnings. One five-second idle Linux sample used 159% of a CPU core and about 1.72 GiB RSS; different sampling/rendering conditions prevent a direct performance ranking against Windows. No lag fix claimed. Diagnostic GUI was closed after inspection.

References: [upstream test workflow](https://github.com/Osso/wow-ui-sim#writing-tests), [release](https://github.com/Osso/wow-ui-sim/releases/tag/v0.1.41), [debug tools](https://github.com/Osso/wow-ui-sim/blob/master/docs/debug-tools.md). Raw Linux run evidence is under `.local/wow-ui-sim/runs/20261119T221139390360Z-linux-tests-startup`, baseline `20261119T221122516349Z-linux-baseline-startup`, smoke `20261119T221217040895Z-linux-smoke-startup`, and `linux-live.png`.

## Open and interact

Double-click `tools/Open Sunder Simulator.cmd`, or run:

```powershell
.venv/Scripts/python.exe tools/simulator.py gui --wsl
```

The window is titled **WoW UI Simulator**. It opens Sunder's Nameplates settings. Interact with this window, not WoW. `Ctrl+Shift+F11` opens the simulator's controls (shown in its title bar). Close and relaunch for a fresh test session after code changes. A new run intentionally starts without the previous run's settings. To inspect the latest interactive logs:

```powershell
.venv/Scripts/python.exe tools/simulator.py status --wsl
.venv/Scripts/python.exe tools/simulator.py inspect --wsl
```

Repository logs and results use `.local/wow-ui-sim/runs/<timestamp>-<platform>-<action>-<scenario>/`. Each run has its own session storage and logs. Completed checks write `result.json`. The latest GUI metadata records a PID and log folder, which may outlive the process. Use `status --wsl` for a Linux GUI so the recorded Linux paths resolve. Omit `--wsl` for a Windows GUI. Keep personal data out of synthetic scenarios.

## Windows installation and UI source

```powershell
.venv/Scripts/python.exe tools/simulator.py setup
.venv/Scripts/python.exe tools/simulator.py sync --timeout 900
```

Pinned official release: [wow-ui-sim v0.1.41](https://github.com/Osso/wow-ui-sim/releases/tag/v0.1.41), Forever Windows portable ZIP. SHA-256 checked against release asset digest: `1a051a65eac00f6603e6918403f226100ed9a87d9d8e5f4e6393887722238c9c`. Binaries and original archive stay ignored under `.local/wow-ui-sim/`; no installer/global registration is required. Setup also records provenance. Do not run setup while a simulator process is using those binaries.

The installed client is read as a source of UI code and artwork. The launcher defaults to `C:/Program Files (x86)/World of Warcraft`; `--install` accepts another root containing `Data/data`. Runtime source is the simulator's profile cache under `%LOCALAPPDATA%/wow-ui-sim/blizzard-ui/wowforever/AddOns`. The earlier GitHub reference remains separately under `.local/references/wow-ui-source-forever`.

On 2026-11-19 the installed UI was **1.60.1.70959**, while the simulator expected **1.60.1.70707**. The wrapper explicitly allows the mismatch; 4,493 UI files were extracted from the installed client. This prevents the initial version-mismatch error dialog but does not establish compatibility. Re-sync and collect a fresh baseline after a game or simulator update. Do not silently compare against a stale baseline.

## Isolation contract

- Explicit exclusive addon root: repository `addon/`. Existing installed addons are not discovered.
- `--no-saved-vars` plus a fresh `--session-wtf-path` and `WOW_SIM_STORAGE_DIR` on every launch. Initial startup logs confirmed SavedVariables disabled and no WoW WTF directory found for EditMode import.
- Ambient `WOW_SIM_*`, `WOW_PRODUCT` and `WOW_DATA_PATH` overrides are cleared. The wrapper sets only its selected install, silent audio, solo startup and isolated storage controls.
- Source files are read from `addon/Sunder`; no simulation helper ships in the addon. Scenarios live in `tests/simulator` and assert the simulator-only `A_Admin` interface before proceeding.
- No real account/conversation files are copied. This is workflow isolation, not an OS security sandbox for arbitrary third-party Lua. Do not widen addon discovery or import real WTF files.
- Simulator setup/control does not authorize controlling WoW, reloading the client, publishing, or sending real messages.

## Automated checks

Run these commands from the repository root. For the Windows binary omit `--wsl` consistently, including on the baseline command.

```powershell
.venv/Scripts/python.exe tools/simulator.py tests --wsl
if ($LASTEXITCODE -ne 0) { throw 'Named tests failed' }
.venv/Scripts/python.exe tools/simulator.py baseline --wsl
```

Review the new baseline's exit status, raw logs and `.local/wow-ui-sim/latest-baseline.json`. Confirm the run timestamp, platform, version, UI source and no-addon command. Stop if the run was interrupted, lacks results or has unexplained errors. A baseline with recorded Lua errors exits with code 1, including the known Blizzard SocialToast reports on this setup.

When that fresh baseline contains only understood errors, explicitly pass its path to each smoke run. For a clean baseline set `$comparison = @()` instead. A clean baseline cannot be passed to `--baseline`. A bare `smoke` runs startup alone and never compares automatically.

```powershell
$comparison = @('--baseline', '.local/wow-ui-sim/latest-baseline.json')
foreach ($scenario in 'startup', 'dungeon', 'auctions', 'stun_meters', 'chat_opacity', 'whitelist') {
    .venv/Scripts/python.exe tools/simulator.py smoke --wsl --scenario $scenario @comparison
    if ($LASTEXITCODE -ne 0) { throw "Smoke scenario failed for $scenario" }
}
```

For a separate visual check use `.venv/Scripts/python.exe tools/simulator.py screenshot --wsl --scenario startup`.

Baseline uses Blizzard UI alone. Smoke loads real Sunder and executes the scenario. Startup verifies database/feature initialization and opens settings. Dungeon creates four synthetic party members, sets a dungeon, checks names-only mode, changes to health bars in combat, checks deferral and applies after combat, then changes synthetic health. The `SUNDER_SIM_PASS` marker establishes only those scenario assertions; additional Lua errors still fail the run.

The Whitelist scenario opens Sunder settings, checks a visible surname suggestion, presses Tab, accepts a saved `-Forever` alias and checks that its permissions survive. It uses the refreshed AceGUI field to add a contact known only from a synthetic whisper archive. It leaves suggestions open for `screenshot --scenario whitelist`.

The scenario opens Blizzard's group invitation dialog with synthetic referral and confirmation APIs. It leaves the default-off case, a direct join request and a different surname for manual handling. After enabling the selected member's suggestion grant, it verifies one acceptance and dismissal. All responses are intercepted. This cannot establish live server acceptance.

The scenario intercepts outgoing chat, local notices and Reset All Instances. Five synthetic resets exercise duplicate success notices and a brief reconnect. The clock differs at request, reset, notice and return. Each return report must give the original reset time without hourly advice. Only the fifth and sixth requests should include a recommended wait in the first party reply, while the requester is online.

On the sixth request, the requester keeps party lead. The first reply must mention leadership. The request expires while the requester is offline. The scenario checks for one cancellation addressed by full name in party chat after three consecutive seconds online. It rejects whispers, extra local notices and a sixth reset.

The Whitelist fixture supplies an uncensored result for each synthetic command when the simulator lacks Blizzard's `C_ChatInfo.IsChatLineCensored` query. It restores the API immediately afterward.

The dungeon smoke scenario logs the Party frame after checking nameplate preferences. The named Party test in `tests/simulator/suite/02_dungeon.lua` checks slot allocation. If the client proposes slot two, the test checks that Sunder leaves it intact, then marks Combat Log open. Party must open with its own transcript renderer on an ordinary slot.

Stun Meters opens its settings, exercises the native container and source-group transitions, then runs a deterministic preview with overlapping Rogue and Mage effects and a separate focus. The pinned simulator supports player debuff injection and treats the native crowd-control filter as a no-op. Native widget allocation and configuration can be checked separately from server classification, caster identity and PvP durations. Use `screenshot --scenario stun_meters --wsl` for the synthetic preview.

Chat opacity opens General and Whispers, toggles simulated combat, and sends a synthetic line through General's native AddMessage hook. It checks hover, message wake, per-window overrides, and the exemption for both docked and detached Combat Log. It then opens the Sunder Visibility page. The old opacity route remains an alias. Use the current no-addons baseline for the error comparison.

Logs and JSON errors are retained even when the simulator exits zero. Missing scenario completion or missing JSON fails a smoke check. A timeout terminates only that launched simulator process. Screenshots provide visual evidence, not a clean Lua-error result; inspect their logs too.

An explicit comparison reports new messages and increased occurrence counts. A result with **no additional errors** can still have known baseline errors. Raw failures remain in the report. Never reuse a baseline across simulator, platform or UI source changes.

`tests/test_simulator.py` runs through the standard Sunder CLI and verifies isolated command construction, GUI-only window sizing, ambient environment cleanup, diagnostic parsing and baseline comparison. Installing/running the simulator is an opt-in local integration layer, not a mandatory network dependency for CI.

## Interpreting the room regression

Forever selects a native slot before clearing its chat groups and filters. The v0.1.41 simulator can report zero reserved slots. Sunder now checks the proposed index before opening a new window. It leaves General and Combat Log alone and reports the conflict. The suite tests both that refusal and successful construction on an ordinary slot. See [the current validation record](CONTEXT.md) for later runs.

## Initial results and limitations — 2026-11-19

- Download checksum verified; source sync completed. Two launcher issues were corrected: explicit version mismatch permission and omitting GUI-only `--window-size` on headless checks. Unicode console output was fixed after screenshot capture.
- Startup and settings opening passed with no extra Lua errors relative to baseline.
- Baseline contains two unique reports/four occurrences attributed to Blizzard_SocialToast; the installed UI calls `GetEvictionTimeRemaining`, absent from this simulator. Do not patch Sunder or suppress native code to disguise this simulator gap.
- Dungeon preference assertions passed, but the overall dungeon run **failed** with two additional reports of `RosterRoom.lua:445`, missing `RefreshLayout`. The subsequent investigation traced this to a reserved slot. The scenario remains enabled. The named Party test covers refusal and recovery.
- Screenshot captured and inspected. Interactive simulator was observed displaying Sunder settings; layering/layout differ visibly from the native client. Not a visual approval of the in-game UI.
- No production Lua changes or deployment were made for simulator setup. No real-client input or account-data changes.

Use this layer to find reproducible failures and propose specific user interactions in **the simulator window**. Maintain separate evidence for our Lua harness, simulator scenarios/screenshots, and actual Forever observations.

## Lag and error investigation — 2026-11-19

The November Windows build was useful for limited startup checks, but was not a reliable interactive substitute for the client. Investigation used the official v0.1.41 source in ignored `.local/references/wow-ui-sim-v0.1.41` and isolated runs under `.local/wow-ui-sim/performance`.

- Sequential 1600×1000 idle runs, after startup, consumed 14.19 CPU seconds without addons and 14.41 with Sunder over 15 seconds each (94.6% and 96.0% of one core). The prior long-running GUI used approximately 3.6 GiB working memory. No repeated Lua-error flood appeared in its log.
- Separate verbose timing runs (`WOW_SIM_VERBOSE` and `WOW_SIM_LOG_TICK_STAGES`) measured the last 300 logged ticks: baseline mean total/preload 13.11/12.11 ms; Sunder 13.91/12.55 ms. The source labels texture warmup/request handling as preload. This identifies a substantial simulator-side cost, not a proven complete explanation of interactive lag. Final idle FPS samples were about 60 without addons and 54–60 with Sunder; these do not measure click latency or the previously resized window.
- Tracing PartyChat ConfigureFrame reproduced selection of **ChatFrame2**, already hosted by Sunder's native Combat Log adapter. That adapter intentionally has no ordinary transcript RefreshLayout method, explaining the dungeon error. Simulator chat defaults expose only window 1 as shown/docked. The later correction rejects the reserved slot before opening a new room. This simulator trace did not establish a native-client failure.
- `src/lua_server_windows.rs` explicitly implements no-op/error stubs: live wow-cli IPC is unavailable on Windows in this release. A connection attempt returned “No wow-sim server found.” Startup scripts/headless reports remain usable; live command injection/tree queries cannot be promised.
- Actual simulator inspection showed clipped text/layering artifacts. Those are not evidence of equivalent native rendering defects.

All investigation processes were closed afterward to release resources. No production Lua changes, deployment, real-client input or SavedVariables access. Prefer headless checks for now; interactive sessions should be short and their failures checked against a no-addon baseline. Existing tests were not rerun for this documentation-only investigation; raw measurement/trace logs are retained locally.
