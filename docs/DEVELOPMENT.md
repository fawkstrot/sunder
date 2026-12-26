# Development workflow

Start with [current status and validation](CONTEXT.md), [test coverage](TESTING.md) and the [interface review](INTERFACE_REVIEW.md). The dated implementation notes below record earlier configurations and test counts. Use the current feature guides and the CLI for new work.

For a release, follow [the tagged release steps](RELEASING.md#cut-a-release). Keep local installation, GitHub draft verification, CurseForge acceptance and signed-out download availability separate in the [release record](RELEASING.md#upload-history).

## Codex workflow

For visual work follow the [screenshot review procedure](../.agents/skills/sunder-hillclimb/references/iteration.md#visual-review). The coordinator opens the images for the full requested scope. Each visual reviewer independently opens the actual images they assess. Check the current build at intended size, record visible findings and reinspect the affected states after fixes. Keep the captures private.

Start a fresh Codex session in Sunder after changing [project instructions](../AGENTS.md). They route every request, including follow-ups, to [sunder-hillclimb](../.agents/skills/sunder-hillclimb/SKILL.md). The [module invariants](AGENT_INVARIANTS.md) continue the root guide. Keeping the root within [Codex's default 32 KiB budget](https://learn.chatgpt.com/docs/agent-configuration/agents-md) avoids cutting off later rules. No global configuration is needed.

The [project hook](../.codex/hooks.json) adds a fixed reminder on prompt submission. Codex supplies the prompt on standard input. The echo command ignores that input and performs no storage, network access or Git operations. In a trusted checkout, open `/hooks` in the Codex CLI to inspect and trust the Sunder `UserPromptSubmit` entry. Check its source path because [linked worktrees can use the main checkout's hook](https://learn.chatgpt.com/docs/hooks#where-codex-looks-for-hooks). Codex [requires review again when the definition changes](https://learn.chatgpt.com/docs/hooks#review-and-trust-hooks). The project instructions still apply while the hook awaits approval or where hooks are unavailable.

Questions, proposals and review requests stay read-only unless the user authorizes edits. Ask one interactive question when a choice matters. For approved changes, the [implementation loop](../.agents/skills/sunder-hillclimb/references/iteration.md) connects the bundled Superpowers skills to Sunder's research, ownership, testing and review requirements. Use the [run log](../HILLCLIMB_LOG.md) to resume from the last verified result. A failed trial never authorizes clearing the user's checkout.

Run `python .agents/skills/sunder-hillclimb/scripts/check_log.py` with the project interpreter to replay each run. The [record format](../.agents/skills/sunder-hillclimb/references/iteration.md#check-the-record) distinguishes pending review, replanning, a stalled run and target attainment. The command is read-only. A valid table still needs real measurements and independent review.

Use the installed addon workflow below for addon work. A change confined to repository tooling, agent instructions or development guides needs no game installation or player-facing release note. Compare current guidance and update the relevant skills, guides, tests and dated context together.

## Character permissions and group requests

Register character permissions through `Core.Whitelist:RegisterPermission(id, label, changed, description)` before settings are built. Use a unique stable string ID and check `Core.Whitelist:Allows(name, id)` at the action boundary. The optional change callback receives the normalized key and grant state. See [Whitelist](WHITELIST.md) and `tests/regression/work/test_group_access.py` for lifecycle and validation.

For a native invitation suggestion, GroupAccess observes Blizzard's `PopupOpened` for `GROUP_INVITE_CONFIRMATION`. Only `LE_INVITE_CONFIRMATION_SUGGEST` is eligible. The referral GUID and full name from `C_PartyInfo.GetInviteReferralInfo` must identify the same current member with `acceptSuggestions`. The invitee's permissions are irrelevant. Let the popup finish opening and recheck identity, leadership, connection, warning flags, active dialog and queue head on the next frame. Accept with `RespondToInviteConfirmation(id, true)` and dismiss only the matching ID. Never call a second invitation API. Keep this separate from direct invite acceptance and the party transcript.

GroupAccess acknowledges an accepted reset once in party chat. Roster, leadership and connection events can trigger the reset immediately. Keep the four-second notice collection window independent of the three-second stable reconnect check. A second disconnect clears only the online timestamp. Preserve the result and never repeat the reset.

When a reset cannot run, release the request slot. Keep at most one session-only cancellation per requester GUID and retire it before sending. An online requester can receive it at the deadline. For an offline requester, require a return within five minutes and three stable seconds online. Check the same party, GUID, permission and full name before sending. Use the same party channel for all replies, with the name in the message and no whisper target. A failed acknowledgement cannot arm the reset. Never add a local cancellation or fall back to a whisper. Restrict one-second timers to active requests and outstanding replies.

`GroupResetReport.lua` snapshots `GetGameTime()` and the seconds from `GetServerTime()` at the call to `ResetInstances`. An unavailable game clock falls back to labeled UTC. Keep the session timer on `GetTime()`. The report saves only a verified requester GUID, epoch and set of successful dungeons per action in `Core.db.char.groupResetHistory`. Each normalized key holds the original dungeon spelling or the legacy value `true`. A native success arriving during the call is committed only if the call succeeds. History is bounded to 240 actions with up to 12 notices each. Prune on enable, logout, insertion and before computing advice.

The [Forever hourly rule](WHITELIST.md#hourly-warnings-on-forever) is advisory. `ResetConfirmation` checks completed history at request time and puts any estimated wait in the single acknowledgement. Preserve separate counts by requester and dungeon. Keep the 60-second eligibility window unchanged. `Report:Summary` only describes observed results. Bound each message to 255 bytes and drop whole notices when needed.

Use `Core:RefreshFeatureOptions` for external events on the Fishing, Item Protection, Nameplates and Stun Meters pages. Update live descriptions in place during an edit. Check Ace's pending Accept button as well as keyboard focus. Reuse the lure countdown, bag event coalescing and one settings combat listener. Avoid a module-specific polling loop. Queue the refresh on the focused widget's current Ace userdata and retry after blur. Discard the request if the widget has been released or reassigned. A pending edit stays intact.

Ordinary settings actions use the pooled `SunderAction` button. Keep destructive confirmations on their existing path and disclosure rows on `SunderDisclosure`. Keep Home actions in two equal columns with room for the Ace Flow gap, and wrap long labels inside the buttons. Its images use the existing media and never replace labels. The SunderOptionLabel widget reuses Ace's label constructor in its own pool, restoring left alignment after a font change. Leave custom descriptions such as the chat preview alone.

The Whitelist picker resolves its display label through `values[get()]`. Keep placeholders out of the menu by returning only real character keys from `sorting`. The settings regression in `tests/regression/work/test_settings094.py` checks empty, saved, selected and removed entries through the validated settings schema.

For a character name input, set `dialogControl = Core.CharacterInput`. The widget shows a five-row popup above the options panel. It combines the client's whisper query with bounded per-focus snapshots of character contacts, archive identities and available rosters. It reads no message bodies. The widget uses a separate AceGUI pool. `test_group_access.py` covers Tab without Blizzard autocomplete widgets, saved Forever aliases, party sender GUIDs and case-insensitive requests.

## Set up a checkout

Use Python 3.11 or newer. From the repository root, create the virtual environment once and install the pinned dependencies.

```powershell
python -m venv .venv
.venv/Scripts/python.exe -m pip install -r requirements-dev.txt
.venv/Scripts/python.exe tools/sunder.py check
```

Use the virtual environment's interpreter for the `python` examples below. On macOS and Linux the path is `.venv/bin/python`. The installable package is `addon/Sunder/`, with `Sunder.toc` directly inside it. Keep the repository outside AddOns.

## Change → check → deploy → observe

1. Create a task branch from the intended base and inspect existing changes.
2. Edit production code under `addon/Sunder/`, with focused regressions under `tests/`.
   Compare the changed entry points, defaults, persistence and visible behavior with the relevant product guides, README commands, and the Unreleased changelog. Correct stale current guidance in the same change. Preserve dated results as historical evidence and update CONTEXT with test, deployment and live-observation status separately.
3. Use `python tools/sunder.py test --list` and `test --focus settings094 entry_points` for quick iteration. Run `python tools/sunder.py test` for the full suite. It checks all shipping Lua under Lua 5.1, manifest/XML resources, assets and the behavior suites. [Testing Sunder](TESTING.md) maps nested scenarios to the corresponding entry points. The runner supplies `SUNDER_ADDON_ROOT` and isolates historical fixture paths under `tests/regression/`.
4. After independent review and commit, follow the local delivery steps below.

## Local addon delivery

By default the coordinator keeps local `master` and WoW Forever together. Packaging an addon for handoff includes installation. Respect explicit limits such as branch-only or package-only work. This policy leaves CI, temporary test targets and standalone CLI commands unchanged.

1. Identify the exact combined commit ID that passed tests and review. Inspect both checkouts, the commits since local `master` and all files under the two shipping roots, including ignored files. Require clean checkouts and only reviewed work. Stop on divergence, unrelated changes or uncertain ownership. Preserve the work and report the blocker.
2. In the local `master` checkout, run `git merge --ff-only <reviewed-commit>` if needed. Verify `HEAD` equals that commit. Keep source stable and use this checkout for all remaining commands.
3. Run `python tools/sunder.py package`. Compare the clean ZIP's complete paths and SHA-256 file hashes with the packager’s `snapshot()` of `addon/Sunder/` under the `Sunder/` prefix. It excludes test directories and Python caches. Require the upgrade ZIP to contain exactly those files plus the matching `ROTBOTForever/ROTBOTForever.toc` from `compat/`.
4. Run `python tools/sunder.py deploy --dry-run` and confirm the Forever target. Run `python tools/sunder.py deploy` to rerun the suite, check snapshot stability, back up both folders and install the checked files with hash verification. SavedVariables stay untouched.
5. Confirm the new `.local/last-deploy.json` names the expected target and backup. Compare every installed path and SHA-256 in both folders against the upgrade ZIP, including checks for missing or extra files. Recheck clean `master` and its commit ID. Record that ID, both archive hashes, backup ID and comparison outcome. Stop at any failure and report the last verified step and any mismatch.
6. Only after verification ask the user to `/reload` and check in game. New folders require a restart and new textures may need one. Leave game input to the user and record actual observations separately.

## Shared settings and labels

Keep normal option labels, inputs, selections and slider values in the Sunder widget types in `OptionText.lua`. Keep explicit controls and the SharedMedia registry intact. `Config.lua` borrows navigation rows only from the current Sunder host. Restore their fonts, height, alignment and callbacks on release. Test pointer entry, exit, a changed tree and another addon's tree. Do not edit the vendor pool. `SunderAction` is responsible for appearance and press feedback. Keep the original AceConfig confirmation and domain checks. Use `arg = "destructive"` for an action that removes or overwrites a user's data.

Sunder’s standalone settings backing covers the page beneath it. Keep host palettes and remove the fill on pooled release. A rejected profile paste uses the space beside **Accept** or the existing footer if the translation cannot fit. Discard only the warning owned by that draft. A queued edit with the same value is still the rejected draft. An embedded host retains its own reporting. Whitelist uses its dedicated character widget and the existing identity check.

Each feature supplies one options table through `Features.lua`. Use `Core:GetSettingsPath` and `Config:OpenSettings` for navigation, and `Config:CommandAction` for the launcher and command list. Readable titles for unnamed chat windows come from `Utils.chatWindowLabel`. Keep native frame names as identifiers. See [the interface review](INTERFACE_REVIEW.md) for the navigation map.

`/sunder` opens Home directly. Commands and menu links can open specific pages in the same AceConfigDialog window. Keep the Blizzard Settings category registered. In Ellesmere, **Sunder → Settings → Quick access** contains one **Open Sunder settings** button. It closes Ellesmere and opens Sunder Home. Keep individual Sunder controls out of Ellesmere search. Edit UI element links use the registered `preSelectFn` to select their Sunder page. Mover sizing, save and discard stay with Edit UI. Skin, accent and font integration remain optional.

Build the eight Chat pages once. Trade belongs after Party & Raid. `Core:AddDisclosure` wraps existing visibility conditions without touching saved settings. Use the reusable AceGUI row in `OptionDisclosure.lua`. `ChatAppearancePreview.lua` renders two local lines, subscribes once and refreshes only visible samples. `Core:ChatDuration` and `Core.ChatEasing` apply the current motion setting, including a mid-animation change. Route changes through `Core:SetChatMotion`. Use the normal timing fields only when the mode permits those transitions.

Use `Core.Translate(text, ...)` for complete messages with values. The argument order may change in translation using numbered specifiers such as `%2$s`. Add the same English source phrase to every `Core:RegisterInterfaceTranslations` catalog. Preserve escaped percent signs, WoW markup, command syntax and line breaks. `Core:LocalizeOptions` translates static choice labels and complete captions, descriptions, validation and confirmation results. Dynamic choice providers localize their own display strings. Mark a name that already contains user data with `nameLocalized = true` before registration. Keep data keys, media paths and native labels intact. Check translated labels in Sunder settings and the Ellesmere shortcut.

A feature opts into a visible reset with `resetOptions`, `resetPrompt` and an optional `resetPage` for tabbed options. The confirmation is valid for one use on the same profile outside combat. A reset invalidates unsubmitted edits, including a pooled input that loses focus during teardown. Run new dynamic groups through `Core:PrepareOptions` once before localization. Check that a delayed callback still points to its original group. Ellesmere's generic Reset & Reload prompt cannot describe the partial scope or capture the chosen Sunder profile. Do not infer a reset from a section name or a list of option keys.

## Recovery

`python tools/sunder.py rollback` restores the most recent recorded addon-folder backup. `rollback --backup ".local/backups/<id>"` selects another. This does not roll back saved settings/messages. Keep backups private. A failed deployment automatically restores the affected addon folders.

`python tools/sunder.py package` creates deterministic ZIPs and SHA-256 file hashes under ignored `dist/`. CI tests and builds the same artifacts. Publishing is a separate deliberate step.

## Chat tab ownership

Start with [the player gestures](WINDOW_MANAGEMENT.md#share-a-floating-window) and [the window invariants](AGENT_INVARIANTS.md#floating-chat-tabs). `WindowGroups.lua` changes membership and records shared rectangles in UIParent units. Measure native content and its title in their own scales. The active member supplies the visible root. `GroupTabs.lua` presents the row, `GroupDrag.lua` validates the drop and `NativeGroups.lua` handles WoW docking. Use `MainTabOrder.lua` to insert a returned set into the main row without reordering unrelated tabs. RoomAccess keeps the room inventory and selection policy.

Check a draft in a parked native editor and a temporary IM editor. Test late native setup, failed undock and partial return, a different tab selection during restoration, and a locked member in Edit UI. Use the [focused checks](TESTING.md#floating-chat-tabs-and-whisper-alerts) and [visual comparison](INTERFACE_REVIEW.md#floating-chat-tabs-and-whisper-alerts) before recording the gain.

## Interface checks

Use `WindowManager:BindTextFeedback` for text actions and `BindFilterButton` for selectors. Keep action eligibility and the press target with the feature. After a color reset, call `RefreshTextFeedback` to preserve a stationary hover. Clear feedback before assigning a different record. Do not replace the feedback scripts with a new press handler.

`Hyperlinks` owns the current link, the highlight behind the label and its hint. Validate a feature’s visible content before forwarding the label and native bounds. Retire the cue on reuse and recheck it on font or width changes. Never derive a clickable target from an unreadable value. See [the visual test matrix](INTERFACE_REVIEW.md#interaction-and-legibility).

Use `/sunder debug` before a reload to distinguish a missing Guild checkpoint from a cleared native frame or a replay in flight. Record the first stack category and counts for the four Guild Control restrictions without storing a stack or message text. These identify where a restriction surfaced, not its first cause. Avoid automatic shared popup writes and leave deliberate confirmations intact. Register the transcript keyboard handler once and park it in combat.

For the regional Trade fallback, require slot, base name, channel kind and official ID to agree when the event ID is zero. Never infer Trade from translated text or the local number. Verify both outcomes in General. One accepted message can update the board while remaining in General when closed. Use the same board post IDs for expiry and pending unread entries. A watch match can outlive the unread count.

The [whole-interface test map](TESTING.md#whole-interface-checks) pairs user tasks with regression groups. Keep the pointer still during a change of count or selection. Compare text, help, active actions and a release after a refresh. When validating deferred messages, wait for a bounded number of rendered frames. Checking only the outer window missed blank detached conversations.

Use [Sunder’s visual review procedure](../.agents/skills/sunder-hillclimb/references/iteration.md#visual-review) for every design review, UI change and UX audit. The coordinator and independent visual reviewer both inspect actual images and record what they observed. Follow the user task from its entry point through the resulting view, including hidden and return states. Cover the entire requested scope. Rerender the affected views after fixes using identical inputs.

## Trade and Guild data

Keep Trade search inside the existing native edit box. A texture draws the magnifier. The whole field can receive focus. Reserve the icon in the text insets and leave four more units before the empty hint. Measure hint variants after allocating Back, Clear, the time range and filters. Hover and focus use event callbacks, with the current theme taking priority when focused. Hiding the board or releasing its controls clears the hover state.

Use [the Trade guide](TRADE.md) for the player-facing contract. `TradeChat` borrows the shared shell without allocating a Blizzard chat slot. `TradeChannel` owns the General filter, current channel status and privacy checks. `TradeBoard` owns parsing, classification, matching, bounded retention and expiry. Prefer the newest eligible offer per sender and fall back to their most recent matching conversation. Partition offers ahead of chatter with stable ordering inside each group. Keep search, Other and details available. Use the same offer decision for Compare, Watched, the Guild shortcut and member activity. Never base routing on that classification. `TradeView` binds pooled rows, preserves the first visible post and pixel offset, and batches receipts over 100 ms. Measure expanded posts at the indented width. Anchor their guide to the post and each branch to its age. Keep the next seller full width. `TradeArrival` times the short slide from first display. Pulse for up to three seconds and retain the quiet edge and label until 30 seconds from `post.first`. Keep one cancelable expiry per visible steady row and no idle update script. On transfer retain the animation start, and on filter changes bind the remaining steady interval only. Use `post.last` for retention and ordinary age. Normalize punctuation on the intent copy before folding case. Keep item labels, link payloads and addresses out of direction decisions. Session counters describe accepted lines before grouping and search. `TradeActions` guards seller actions against stale menu and row bindings. Keep suppression dependent on successful acceptance and the live room. Keep the independent conversation log separate.

For public posts, `UIManager` routes plain Enter to the explicitly selected, visible Trade board. `TradeInput` reserves space below the list for one native editor. Keep its channel header visible. Test floating and docked with a General draft, a custom channel at 2 and regular Trade at 7. Verify that `TradePostTarget` in `TradeChannel.lua` resolves the joined Zone channel with ID 2. `TradePostTarget` returns a snapshot of the joined slot, record and native header. Use `MatchesPostTarget` for both regular Trade and explicit channel commands. A parsed command can select a new audience. A native header update cannot. Simulate a change of local number, regional status, qualified name or slot reuse at ChatFrame.OnEditBoxPreSendText. Check that the draft stays in memory and requires an explicit reopen. With only Services or Local available, expect **Regular Trade unavailable. Check Channels.** Leave actual sending to WoW.

Selecting an offer uses `TradeChat:WhisperTradeSeller` in `TradeActions.lua` and the character route in `WhisperUnified`. Confirm the same recipient after native placement, before handing Enter to a new editor. `WhisperHub` parks the outgoing layout editor through `UIManager` so a reply using another conversation’s box keeps its draft. `CanClaimContactInput` checks focus, active replies and existing destinations before a Trade action claims input. A newer selection or suspended board cancels pending work. Keep the exact post until it goes stale. `WhisperTrade` draws the private reference on the pooled renderer and uses the existing people row for the shop mark. `SlidingMessageFrameLayout` reserves the inset above the transcript and rail. Verify return to the same filter and reading position, and never write this UI state to history.

`TradeTools` owns the session age filter, per-character item watches, match signal and sender colors. `TradeGuild` verifies membership for seller crests, the Activity count and the Guild filter. Test a colored linked regional sale, a different channel in local slot 2, a repeat and changed terms. Hold a row through replacement and expiry. Check exact-item Compare across distinct sellers, watch removal after expiry and a return from detail while scrolled. Inspect motion through completion, cancellation, Reduced and Off.

WindowManager controls the availability of Close on every header and menu. Keep the permanent main Whispers and Guild rooms on **Minimize to General**. Verify all three access paths and keep actual native slot teardown separate. For a formerly closed, mapped Guild room, wait for confirmed membership before restoring. A closed Party retains the tab placement in its saved state while its live registration is gone. Honor manual-only joins and never let delayed events undo a more recent Close.

`GuildNavigation` owns the four tabs inside the existing room. `RosterRoom` reserves the strip above the chat column or drawer. `GuildDashboard` lays out Overview, Members and Activity. `GuildVisits` compares complete local rosters without consuming changes until Activity is visible. Check a partial roster, a first baseline, a later change and a card return. Verify **Clear**, level filtering and the guildmate shortcut to Trade. Repeat floating and docked with an unread arrival, a draft and scrolled chat. Check the Activity dot independently of the Chat count.

In [Guild Overview](GUILD_CHAT.md#overview), keep `GuildOverview` as the shared source of grouping keys for charts and directory results. Check both selection orders for a location and a class, level band or rank. Compare each group’s online share across the guild with its headcount in one zone. Exercise a zero-online group and a location whose largest rank comes second. Switch to **Favorites**, scroll the list, open a card, remove its star and return. Confirm the chart stays put and Activity retains its dot. Resize across the column breakpoint while a card is open and check the clicked row after returning. Repeat with the last favorite going offline. Check a narrow window with large title text and an unavailable tabard.

`GuildActivity` draws member card excerpts from bounded Guild recall and current Trade records. The sender evidence associated with a retained line stays in memory, including when backfilling a native frame. See [Guild Chat](GUILD_CHAT.md).

Use the [interface review](INTERFACE_REVIEW.md) for shared ownership, reference links, navigation and compact layout checks. Keep navigation and command labels in the registry. A setting that opens another window must confirm that it opened before dismissing its own host. Ordinary slash commands and launcher actions remain independent.

## Historical fixtures

The regression suite was ported from the prior development workspace. Numeric suffixes identify feature milestones; tests run against this repository's current code, not historical installed files. Tests must not mutate production code. Native Blizzard UI source fixtures are included only for behavioral compatibility tests, not shipped in the addon ZIP.

## Local UI preview loop

Use the existing backed-up deployment command for each preview. It copies the current working tree, so a commit or release is not required. Run these from the repository root in PowerShell:

```powershell
.venv/Scripts/python.exe tools/sunder.py test
.venv/Scripts/python.exe tools/sunder.py deploy --dry-run
.venv/Scripts/python.exe tools/sunder.py deploy
```

The dry run checks the manifest, assets, source and destination without running the regression suite or writing to AddOns. The actual deployment runs the full suite and verifies that the installable snapshot stayed unchanged. It backs up and replaces only Sunder and the legacy metadata loader, removes stale installed files and verifies installed hashes. The default target is `C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns`. Edit repository sources and keep installed copies under the deploy command's control.

After deployment completes, run `/reload` in game when safe. Game interaction is performed only when authorized and safe; do not interrupt active gameplay. Existing folders with Lua/layout edits normally need only reload; newly discovered addon folders and cached texture changes may require restarting WoW. Use `rollback` followed by reload to restore the previous addon files; saved profile settings remain unchanged.

Room replies use UIManager's current editor, including a temporary loan to Whispers. RosterRoom supplies its channel and Whispers verifies the visible selection. The shared native edit box keeps header, suffix, body inset and focus accent in sync. A label refresh must leave message text and destination attributes alone. See [room replies](WINDOW_MANAGEMENT.md#room-reply-fields) and [input checks](TESTING.md#room-reply-fields).

Content padding is shared by native chat, editors, Whispers conversations, people lists, previews and notification text. Its default and missing-value fallbacks are now 8 px (previously 12); a one-time settings migration changes saved 12 px values to 8 at the user's request. Other saved values are preserved, and later explicit selections of 12 remain valid. Adjust it under **Appearance > Frames & colors > Content padding**. This inset begins below the fixed title and any visible toolbar.

For every implementation task, update the dated context and relevant documentation with actual validation and deployment results. In-game review should check chat wrapping, editor growth, people lists, conversations, samples and notifications at narrow widths and larger fonts. Record live observations only after the user or agent actually sees them.

For General scroll regressions, drive the actual native AddMessage hook and process the renderer and easing queues across timed, overlapping batches. Check live displacement, the settled newest row, wrapped row bounds and recycling at the render limit. Include a deliberate readback with new arrivals and a wheel-down return to latest. In the live client, capture `/sunder debug 3` while the failure is visible, before scrolling or reloading. The report includes General's queue, offsets and recent row geometry without message text.

Normal motion uses a shared finite update for the 120 ms wake, 180 ms idle and 140 ms combat fades. The 240 ms gold stroke expands along the existing divider on wake. Reduced motion shortens fades to at most 100 ms and omits the stroke. Off applies opacity immediately. Preserve explicit opacity settings when the default changes. Check for a stopped driver after interruptions and verify that no change moves the editor, header or pointer targets.

For whole-window opacity, test combat entry and exit, hover and editor focus in combat, message wake and explicit acknowledgement, and profile changes with a non-default alpha. Exercise selected and detached Combat Log independently. A background fill with its own alpha, a hidden or pooled root, a collapsed room, and a live whisper preview must keep their presentation and input semantics. Opening settings through a window menu or slash command should land on the same named controls with or without Ellesmere. The isolated `smoke --scenario chat_opacity --wsl` check drives synthetic combat and a native AddMessage hook; physical pointer targeting and protected behavior still need the real client.

For Auctions, the standard suite covers native quote pacing, refresh cancellation and backoff, ranked price results, exact costs and exposure, observed purchase and post evidence, and collected mail reconciliation. The isolated `smoke --scenario auctions --wsl` check opens the real settings and both feature tabs and supplies deterministic market samples to verify the visible result ranking. Live verification belongs at a WoW Forever faction auctioneer with the user's own inputs. See [Auctions](AUCTIONS.md) for the trial workflow.

Stun Meters uses the client crowd-control filter and native duration widgets when available. The Lua fixture covers target/focus transitions, filter and source policy, readable aura lifetimes, and sample isolation. Use the isolated `smoke --scenario stun_meters --wsl` and a fresh Blizzard-only baseline to check startup, settings and presentation. The simulator cannot establish which hostile effects, sources or future DR state the Forever server exposes. See [Stun Meters](STUN_METERS.md) for the native acceptance cases and API references.

Construct `CustomAuraContainerTemplate` with the live `AuraContainer` frame type. Set an initial size and anchor, add the aura groups, then bind the unit. Show the container and its parent before enabling event registration. The pinned simulator also accepts `ManagedAuraContainer`, so the view regression explicitly rejects that alias.

Stun Meters shares row styling between the preview, readable fallback and live aura widgets. Bind the drain spark to the status-bar texture at construction. Configure the native countdown with a duration text binding and a numeric rule formatter without querying secret values. Preserve the stock binding on clients that lack these formatter capabilities. The pinned simulator can verify timer text and anchors separately from native draining geometry.

Stun Meters nameplates use passive pooled holders under public nameplate bases. Observe creation, recycling and selection through normal unit events. Keep source filtering in the shared native aura groups and retire subscriptions before a plate can recycle. The focused fixture covers placement, selection, recycling and bounded work. The pinned simulator stubs public world-nameplate discovery, so the isolated visual scenario uses a synthetic plate and real row styling.

## Whispers selection and notification validation

Battle.net identity fixtures must cover a desktop-app primary presence with a secondary WoW session, multiple active WoW characters and exact receipt GUIDs, native tokenized sender links, full character names, and retention of observed names across native renderer rebuilds and saved history. Verify replies still use the original account recipient. `/sunder debug` reports the count of recent identified receipt observations without exposing names or messages. Repeat the exchange in the actual Forever client before treating the behavior as live-verified.

Real queued toasters are retired when their conversation is displayed, even while scrolled back. Ordinary people-list selection must clear that person's waiting rows and retain other people's rows; minimizing restores notification eligibility. Select the intended conversation before expanding a minimized workspace so the previous selection does not get acknowledged during transition.

Toasters show the sender once in the heading and the message body beneath it. Preview-only normalization uses the client's localized incoming-whisper prefix and removes native presentation markup; original history, links, message text and exact-message jump tokens remain intact. Synthetic sample text is left as supplied.

The newest notification click owns a single jump. Match the native receipt token by identity. A seeded notification without a token needs both the original position and accessible matching text. Allow one second for the renderer to drain its queue. Cancel on a hidden viewport, record change, workspace move or a different selection. The cue belongs to the renderer, follows only its matched row below the date and ends after 0.8 seconds or on release. A paged or replaced notification must reject a stale press, including on its close button.

An explicit conversation selection chooses its current layout editor (including a borrowed native reply editor) as the next native Enter destination, even when another chat editor owned focus. Non-chat fields keep their focus. Incoming messages never select or focus an editor by this change. No global native input functions are replaced.

Live regression checklist: receive whispers while minimized; click a person rather than a toaster; confirm only their rows clear; receive another while viewing their pane and while scrolled back; check a second visible workspace and detached conversation; switch from General to Whispers and press Enter on the first selection; repeat with a draft, /reply, a borrowed editor, and an unrelated search field. Confirm recipients and drafts before sending. Mocked checks do not prove native focus behavior in WoW Forever.

### First use and command routing

A native Guild or Party receiver can occupy the third slot even when voice transcription prevents its editor from activating. Leave that receiving slot, its subscriptions and the voice flag intact. Check the real layout via `UIManager:GetLayoutEditBox`. In this case only, `WhisperReply` lends an idle native Combat Log editor on activation. It retains the room draft on parking and restores the donor’s type and sticky type once empty and safe. Preserve General for slash commands. True native teardown and a new Party session must never pass a draft to a new audience.

`EditBoxNative` observes WoW’s resolved command and autocomplete target. `ChatInputRouting` checks the request on the next frame, then uses existing room, General and Whispers controllers. A submitted line remains entirely with Blizzard. A bare room command may reopen its field after the native clear. Verify the source window, focused field, recipient and available draft space before a move. Keep Party in Raid explicit and recheck the channel name behind a number. Cancel ambiguous or superseded requests. `WhisperUnified` confirms the actual seller before offering Trade the selected conversation and opening its native editor.

Use `WindowManager:StyleInputFill` for chat searches and the practice reply. It reuses the roster field background. Search-specific icons, keyboard handling and hints stay with their existing owners. Live messages retain their configured editor colors and the single native caret.

## Durable message history

See [Whispers history](WHISPER_HISTORY.md) for the archive model, limits, UI actions and live validation checklist. Conversation close now snapshots before native teardown; it is not a history deletion action. The standard test command includes the archive engine/search suite and archive people-list coverage. Keep account SavedVariables private; use synthetic fixtures for all automated history checks.

## Guild room and message-area preview

See [Guild Chat](GUILD_CHAT.md) for native slots, public notes, roster behavior and recall. After deployment and a safe reload, open the room with `/sunder guild` or Ctrl-click the minimap button. In General and Whispers, click a blank area and then press Enter. Repeat on a message row and check the editor, recipient and existing draft. The CLI exercises Guild room input and settings navigation using synthetic data. Keep actual conversations, notes and account files private.


Guild room styling correction: shared Whispers chrome is now the visual source of truth for both rooms. Validate the actual header/grip, collapse reversal, maximize/restore-size, compact member selection and scroll retention, plus one Ellesmere mover for the real Guild room root. Source geometry mocks alone did not catch the first version's unacceptable in-game presentation; record a post-reload visual check separately before calling the new appearance validated.

The Guild room visual review confirmed the shared shell in the live client and exposed duplicated startup notices that mocked geometry checks could not reveal. Regression now covers excluding native MOTD notices from recall while retaining repeated player messages; interaction checks must still be distinguished from read-only visual observation.

Room review must include Guild and Whispers together: sidebar/transcript separation, perimeter/header rules, scroll indicators, compact widths, large-font bounds, collapse cancellation and native editor routing. User-authorized game control can exercise reload and local UI controls, but never send test messages to real players. Record live observations separately from mocked coverage.

### Title movement and layered surfaces validation

Drag title text and empty header space in main chat, Guild, Party and Whispers. Toggle the position lock, check normal and edit-mode movement and resizing, reload to verify persistence, then unlock and retry. The full-width All, Unread and Favorites filters sit above both Whispers columns. Verify tint, divider and scrolling below the filter, including with large text. Check collapse, minimize to General and both restore paths separately.

### Shared window controls and Guild unread validation

Undock Combat Log and a normal tab. Check movement, locking, corner resize, available settings links, return to General and repeated undocking. Preserve native filters and context menus. On the main dock, check whole tabs, selection through the three-dot menu, edge scrolling during drag, maximize and restore, and collapse to the tab bar. Keep [General’s unread count](WINDOW_MANAGEMENT.md#minimize-to-general) after its name even when the bubbles show no count. Use the fitted tab edge for the count because a compact title can hide the full label. Check combat deferral. A collapsed or minimized Guild room should count incoming messages once. Own messages and messages visible in the expanded room should leave unread unchanged. A reload preserves geometry and locks, clearing session unread. Guild messages must never steal focus or produce toasters.

With edit mode off and the overlay hidden, hold the title or unused header area while dragging. The header, messages, body and editor should move together and stay put on release. Verify the drag driver stops. Repeat with main chat, Combat Log, Guild, Party and Whispers, then lock and retry. In General, verify the saved mover anchor changes only at completion. Secondary tabs must still reorder and detach. Check narrow widths and tab overflow.

### Common window surface contract

`Components/WindowManager.lua` owns shared surfaces, header actions, corner resize, position locks and the drag driver. Native windows register through `RegisterNativeSurface`. Whispers and the Guild and Party room adapters supply geometry to `ApplySurface`. Native tabs and headers inherit the visible root's display layer.

Compare General, detached native windows, Whispers, Guild and Party after reload. Check one-pixel outlines, header separation, one continuous horizontal fade, tab and action clearance, and the configured colors. Repeat at zero background opacity, at narrow widths and with large text. Check collapse, restore, resize, docking and renderer reuse. Record fixture results separately from native observations.


### Window lifecycle and repaint audit

Regression coverage now checks mid-drag hiding (driver and callbacks retired), repeated unchanged surface updates (no gradient repaint), mutable color changes, resize invalidation, irrelevant config events and retirement of legacy separators. Include those cases when extending a new window adapter. Guild supplies sidebar geometry in one shared appearance call; avoid repainting first without a sidebar and then again with one. Native controls refresh styling/lock state on relevant appearance changes. Actual live review of hiding during drag, large-font control layout, client protected behavior and screen-edge geometry remains required.


### Native bounds, resizers and docking

Main and detached native windows use the shared corner-resizer factory; verify resizing outside global edit mode. Native surfaces reserve space for their editors within the window. The transcript can reclaim unused space when the editor closes. Check empty and full panes with a growing editor, after closing it, while scrolling and during resize. Animation overflow and reclaimed editor space must leave the outline and corner grip in place. Verify **Return to General / main chat tabs** redocks and selects an undocked window without changing combat filters. Unmapped native settings buttons are omitted. Test actual saved-person and active-person favorite buttons, flat Favorites filtering and unfavorite/reload persistence.

2026-11-12 live validation: native return-to-main/dock persistence, General standard resize and restored geometry, body bounds without animation buffer, absent unmapped detached cog, and saved-person favorite/unfavorite section refresh were observed in WoW Forever. Final deployed build was reloaded; no test messages sent.


### Toggle and unread verification

Rebuild the action textures with `tools/build_action_states.py`. Windows and Read belong to `small_icon`. The dock arrow uses `header_icon`. Rebuild twice and compare all 36 outputs, including the unchanged actions. Check star/pin/lock outline versus fill before hover, during hover and after leave, including theme refresh and recycled rows. Use `WindowManager:PersonRowHeight(host)` for both the row height and stride. Its shared height is the interface text size plus the detail size and 9 px. Verify name text and unread pills do not overlap. Room headers show a count only while there are unread messages. Verify that the room icon remains clickable when the count clears and that the idle title lines up with General. Check the unread count on the minimized tab as well. Test zero unread with multiple open conversations, incoming hidden-person counts, selected reading clearing, scrolled-back retention, 99+ overflow, unread filter emptiness and sample/real badge parity. Samples are session-only and must be cleared afterward.

Guild downward-collapse validation: assert full height and stable top anchor before the first tick, intermediate height during animation, final bottom anchoring, interruption/restore and idle-driver cleanup. Compare the idle icon, active underline and gold unread counts against Whispers. At narrow widths, check the underline stops before the first visible action even when a long title changes during resize.


Main chat dimensions arrive through settings broadcasts. A native detached drag updates `SetLayoutSize` directly through `UIManager:RefreshDetachedLayoutSize`. Room layout calls `SetLayout`, which delegates to `SetLayoutSize`. Each path uses `RefreshLayoutGeometry`. Check repeated width/height changes before draining the render queue, scrollbar bounds, pending reflow retention and unchanged readback position. Geometry is immediate; history reflow remains coalesced.


<details>
<summary>Historical implementation and release checks from November 12–16, 2026</summary>

Earlier controls, experimental protection paths, sidebar widths and suite counts below describe those builds. Use [window management](WINDOW_MANAGEMENT.md), [item protection](ITEM_PROTECTION.md) and the [current test map](TESTING.md) for today's behavior.

## Semantic window control audit - 2026-11-12

WindowManager.windowActions owns command icons/default tooltips; CreateWindowAction supplies per-host callbacks, LayoutHeaderActions owns right-to-left order and spacing for native and room headers and RefreshRoomActions reflects current maximize/collapse/toggle state. Guild and Whispers share ToggleMaximized and CollapseToward. Native settings/docking opt into applicable capabilities; main chat exposes collapse and maximize controls. Each symbol has one meaning: menu, maximize, restore size, roster, dock-to-main, collapse up/down. Action feedback clears on hide and honors disabled state. Normal resize hover belongs to the manager.

Validation exercises both room hosts, original-size restoration, directional restore glyphs/tooltips, no pre-fade body blink, disabled hover and recycled pressed state. Existing input, renderer, favorites/history, native docking/edit-mode and resize coverage remains required. Rebuild semantic action artwork with tools/build_action_states.py.


## Surface and header parity validation - 2026-11-12

Standard test now includes the complete test_global_appearance.py entry point (previous settings fixture intentionally used only its schema prefix). Nine behavior entry points cover selected/idle/hover title glyphs, per-tab overrides and native identity, surface fade/clipping geometry, roster click refresh and counter anchors. Collapse regression samples actual bodyFrame height and opacity at 40 ms for both Guild and Whispers before completion. Root-height-only checks missed the Guild-specific stationary full-height surface. Verify native and room idle glyphs side by side and toggle roster off/on without leaving the button.

Opaque-collapse regression (2026-11-12): sample both hosts every 20 ms through top and bottom collapse/restore. Require shown, full-alpha body backing and clipped content, exact moving surface height, active people viewport below the 32 px filter row, and final visibility/driver cleanup. Live acceptance: backing and text remain within the shrinking area throughout; no border-only interval, list disappearance, header jump or idle driver. Automated samples are not a substitute for live smoothness observation.

Opaque-collapse regression (2026-11-12): sample both hosts every 20 ms through top and bottom collapse/restore. Require shown, full-alpha backing and clipped content, exact moving surface height, active people viewport below the 32 px filter row, and final visibility/driver cleanup. Live acceptance: backing and text remain within the shrinking area throughout; no border-only interval, list disappearance or header jump. Automated samples do not establish live smoothness.

Validation (2026-11-13): check Guild at 760, 500 and 340 px widths; roster stays bounded and hide/show works at narrow width. At large font and 120 px height, Show members restores enough height. Verify body presentation is delegated to WindowManager and retain both-host clipped animation regressions. Live acceptance after reload: name-fit roster, readable transcript and working header/strip toggle at small sizes.

2026-11-13 scroll/empty-state validation: regression asserts Guild overflow rail visibility/layer, drag-to-scroll mapping and passive track for fitting roster. Verify live at enough members to overflow, scroll top/bottom, resize until fitting, hide/show roster. Whispers empty body reads No conversation selected / Select a conversation to view its messages; confirm with no selection and after close/archive. Automated checks do not establish live visual appearance.

Empty-state copy correction (2026-11-13): exact copy assertion now requires “No conversation selected.” followed by “Select a conversation to view its messages.” Sentence case and punctuation match ordinary UI copy.

2026-11-13 geometry regression: assert Guild viewport bottom/right insets are zero and compare actual Guild rail anchors/dimensions with the shared layout helper used by Whispers. Live check: fitting and overflowing rosters have no extra strip before the column divider; row text/reply controls stay clear of the rail.

2026-11-13 validation: regression checks 5/13 roster header text, count-aware action width and icon placement after press/release; renderer-owned row widths at 220 and 140 px and scrollbar clearance at zero padding. Existing wrapping/renderer/resize suite retained. Live acceptance: long Guild and Whispers messages rewrap when shrinking, retain links and stay left of scrollbar; roster count remains visible with roster hidden/minimized and updates on guild presence changes.

2026-11-13 recovery validation: simulate empty character Guild state with an existing native Guild window. Assert reuse, shown shell/member pane and no extra native slot. Repeat with native frame hidden but replacement visible; reject mixed filters, ambiguous matches and closed slots. Packaging check now rejects Bindings.xml in TOC and repeated binding headers; package must still include the automatically loaded binding file. After safe reload verify actual roster/actions/count return and XML warnings disappear.

2026-11-13 person-detail checks: verify formatting such as 34 · Mage, smaller explicit font even under native font inheritance, muted alpha/class color, fixed available width, unknown-row recycling, passive friend API lookup and preserved Guild rank/public notes within row height. Standard renderer/history/input suites remain required. Live acceptance: compare both lists at normal/narrow width and large font, saved favorites/archived/live/sample rows, offline dimming, selection/unread controls and scrollbar clearance. No active inspect or /who is requested. Unknown levels remain absent.

2026-11-13 validation: verify larger Guild name and caption MOTD/empty state; live and backfilled MOTD excluded from Guild transcript while ordinary chat remains. Own-line tests cover native line IDs, structured sender links, incoming/quoted-other sender exclusion, protected values, opt-out/color and bounded 256-ID cache. Resize tests cover locked start and lock-during-drag cancellation; real Guild normal/edit handles and Ellesmere registered width callback reject locked changes. Whispers row regression now asserts top anchor and explicit text height, plus recycling to centered unknown state. Conversation-message vertical behavior is unchanged per user clarification. Live acceptance still needs safe reload.

Live read-only review after user reload (2026-11-13): confirmed Guild title/MOTD caption, clean Guild transcript footer and Whispers saved-row name/detail alignment. Member metadata and header count remained present. Own-message tint and locked resize cancellation were not exercised interactively during this review; refer to their regression checks, not this capture, for evidence.

2026-11-13 Guild Info validation: checks two-line row height/separators; Online/Zone/Favorites including offline favorites; overview class summary and selected feedback; member rank/public note; no automatic whisper; explicit whisper/invite routing and combat/offline guards; wide side-by-side drawer and narrow replacement; close restores chat/caption. Existing native renderer, history, input, resize/collapse, character recovery and migration suites remain mandatory. Live acceptance after safe reload: open Members, select/back/close a card, scroll long info, exercise filters, inspect compact separators at normal/narrow/large-font widths. Do not send invites/messages for visual QA.

Live overview review (2026-11-13): user-opened narrow Guild Info showed total/online, guild name/rank, MOTD and class breakdown without visible overlap. Roster was hidden, so row/filter/member-card appearance still requires expanded-roster live review. No player actions were submitted.

2026-11-13 shared person-row validation: standard suite passes selection/unselection geometry, fixed name height, smaller details, right-side inactive controls, filled state, badge clearance, recycled-pointer identity protection and priority ordering. Guild coverage includes scoped favorite/pin sorting and minimized roster-action restore/reveal. Whispers coverage includes mixed live/closed flat ordering, saved-contact actions without archived messages, preview identity/refresh, filter compatibility and selection stability. Existing history, renderer, collapse, input, migration and release checks retained. Live acceptance after safe reload: compare both lists, hover/toggle right actions without selecting first, select different rows, inspect unread clearance and restore Guild through its minimized member count. Automated fixtures do not establish live visual appearance.

Live read-only review after user reload (2026-11-13): both Guild roster and Whispers people list were visible. Confirmed compact two-line name/level-class rows, matching right-side outline pin/star controls on unselected rows, subtle separators and clear list-edge rail separation. Name/details remained together without bottom-alignment overflow. Guild showed five roster members and matching 5/12 header metadata; Whispers showed one contact and a zero unread count. No Lua error dialog visible. No row selection, favorite/pin toggle, unread arrival, overflow scroll or minimized restore was exercised; those remain regression evidence rather than live interaction verification. No game input, messages, invites or personal screenshots saved.

2026-11-13 separator spacing correction: user reported the visible text was closer to the separator above the next row. Previous read-only review did not catch this optical imbalance. Shared person rows now raise the name/detail block by 2 px to compensate native line-box leading and give the lower text more clearance. Unknown single-line names receive the same optical offset. Whispers no longer adds an extra 1 px between rows; both lists use the shared height as their stride. Row height, text size and action geometry remain compact. Regression assertions cover the shared stride, optical offset, lower clearance and selection-cycle stability. Visual balance requires safe reload confirmation. Whispers background-color request was truncated; clarification is pending and no color change is inferred.

User clarified the Whispers idle background is the desired reference for Guild. Both already had identical sidebar tint, but a full-window gradient underneath varied the apparent list color with window/sidebar width. Shared surfaces now keep the fade in the transcript and compose a uniform dark sidebar backing at the existing full-strength fade opacity. Both lists inherit it, with zero-opacity appearance preserved and selected/unread accents unchanged. Regression covers identical sidebar alpha across resize, fade boundary and transparent setting. This replaces the pending background clarification above.

2026-11-14 deployment: dry run and actual deployment passed the full suite; installed hashes verified. Backup .local/backups/20261114T080125126078Z; SavedVariables untouched. Whitespace check passed. Requested safe reload for live optical-spacing/background review. No game input, commit, version change or publication.

2026-11-14 read-only post-reload review: both lists visible with multiple people. Guild and Whispers name/detail blocks now have visually more balanced clearance around the separators; no bottom-aligned text or separator overlap visible. Both idle columns show the shared uniform dark backing, while the transcript retains its fade. Right-side controls remain clear of text/rail. Different world scenery still shows through the intentionally translucent backing, so pixel-identical screen colors are not expected. No Lua error dialog visible. No game input, messages, state toggles or personal capture saved; live resize/unread interactions were not exercised.

2026-11-14 inactive person actions: shared row favorite/pin icons now use 35% idle opacity (previously 70%) in Guild and Whispers. Hover and filled active states retain full emphasis; hit areas and behavior unchanged. Standard validation/deployment follows; this opacity revision has not been observed live.

2026-11-14 dim-icon validation/deployment: full standard suite, dry run and deploy passed; installed hashes verified. Backup .local/backups/20261114T083705590946Z. SavedVariables untouched. Live opacity appearance pending safe /reload. No game input or publication.

## Contact identity persistence and protected bag use/movement — 2026-11-14

Root cause of older Whispers losing level/class: only history persisted, while friend metadata/message class maps were session-only and friend refresh cleared its snapshot. Added bounded 200-contact per-character last-known identity, merging only valid class/level fields; zero/missing values preserve previous data. Fresh guild/friend/message observations teach it, active/closed row name tint now uses the same lookup. No presence/public notes saved; no inspect/who. Already lost unknown details need relearning from client data.

User requested usable/movable protected items. Added capability-checked same-call explicit bag use/pickup adapters: release only involved owned GUIDs, call original, immediately relock source/cursor/placement by physical identity even after an action error. Merchant/trade/mail/auction contexts retain native locks; close those panels before use/move. Missing GUID APIs keep strict mode. Existing bank-only sorting exception remains separate; bulk bag sort never unlocks. New native cursor/use behavior, secure/taint/combat and sale/trade/delete coverage are NOT live verified. Private native references/action-bar use may remain blocked. Tests cover history metadata retention/zero merge/cap, use/error/cursor/placement/foreign locks/context exclusions/returns and public adapter teardown. Initial full suite passed; final validation/deployment follows. No game item interactions or SavedVariables file edits.

2026-11-14 final validation/deployment: full suite passed, followed by passing dry run and deploy-time full suite. Installed hashes verified; backup .local/backups/20261114T180101309194Z. SavedVariables files untouched. Whitespace check passed. Requested safe reload and expendable-item use/move test; actual secure/cursor/disposal behavior remains unverified. No item operations, messages, game input or publication performed.

## Protection regression containment — 2026-11-14

User confirmed experimental movement worked but protected items could also be destroyed. Removed the entire bag use/pickup unlock adapter and its startup/teardown hooks; restored strict-lock tooltip/settings/probe wording. Previous mock success did not establish native cursor protection; this is a live failure, not successful disposal validation. Replaced adapter-specific tests with a regression that GUID API availability must never install use/pickup wrappers. Existing native lock/foreign-owner/stale-slot/bank-sort checks remain. Contact identity persistence is retained. Durable guide now prohibits the rejected cursor-unlock approach. Final full validation/deployment follows. Selective use/move plus disposal protection is unresolved; current priority is restoring strict safety.

2026-11-14 containment deployed: standard suite, dry run and deploy-time full suite passed; installed hashes verified. Backup .local/backups/20261114T180454491998Z. SavedVariables files untouched; whitespace check passed. The unsafe session requires /reload to remove its wrappers. Strict-lock behavior after this reload has not yet been observed live. No game item interactions or publication.

## Alternative disposal protection research and isolated preview — 2026-11-14

User requested investigation beyond native locks. Read GudaBags and JustItemLocker source, Forever Item/Cursor API definitions and native deletion-dialog code. GudaBags uses merchant/spell overlays and delete confirmation cancellation keyed by itemID; JustItemLocker uses blanket native GUID locks. Found C_Cursor.GetCursorItem returning exact ItemLocation and native GUID-based delete dialogs. Research files are ignored .local copies, never executed or shipped. Production implementation is original.

Added ItemProtectionDisposal.lua with explicit per-copy disposal-preview mode; all existing records remain strict without migration or global setting change. It never wraps pickup or unlocks around use. Guards cover exported GUID/cursor delete, native deletion event/popups, vendor/cursor trade/mail paths, targeted use, synchronous context native locks, conservative trade acceptance and missing-hook strict fallback. Required capabilities checked before opting in. Settings add selected-test-copy preview toggle and honest unverified wording. Native secure paths/private references/event order/cursor behavior remain unverified. This is an isolated experiment, not a claimed universal replacement.

Regression covers strict startup with no guard installation, explicit opt-in, native ordinary-use routing/returns, identical-type independent copies, delete APIs/cursor/popup/event, vendor enter/exit locks, targeted-use guard, conservative trade acceptance, lost-hook strict fallback and owned teardown. Full standard suite passed: nine behavior entry points, migration/workflow/seven release tests, Lua/124 resources and binding validation. Deployment follows; no game input, item operations or saved-account-file edits. Actual live testing remains required on an expendable copy.

Final disposal-preview cleanup: opting the last copy back into strict locking or unprotecting it removes owned guards immediately; no preview API wrappers remain installed unnecessarily. Regression asserts opt-out restores original use API and native lock.

2026-11-14 final disposal-preview deployment: full standard suite, final dry run and deploy-time full suite passed (nine behavior entry points, migration/workflow/seven release tests, Lua/124 resources and bindings). Installed hashes verified; backup .local/backups/20261114T182608037898Z. SavedVariables files untouched. Existing records remain strict; no item was opted into preview by the agent. Guard opt-out cleanup and staged-in-bag trade checks included. Live testing requested on one expendable copy; no item operations/game input, commit, version bump or publication performed.

## Filter-tab display correction and experimental-controls removal — 2026-11-14

User screenshots showed differing filter selection/background presentation. Found 26 px filter buttons in a 32 px row (active underline 6 px above baseline), plus the transcript gradient starting beside the sidebar and painting only part of the full-width filter row. Buttons now fill the row, use pixel-aligned thirds and explicit centered label heights; transcript fade starts below the row. Hidden/left/released tabs clear pressed/hover state and restyle through one path. Added geometry/selection/hide-cycle and surface-boundary regressions.

User explicitly requested removing testing features while retaining item locks. Removed ItemProtectionDisposal.lua/TOC entry, its mode handling and settings, and user-facing pickup-test controls. Existing strict per-copy locking, saved intent, quick lock controls and identity/history improvements remain. Retired preview-specific tests with the retired feature; added checks that standard settings remain, developer controls are absent and legacy preview mode markers cannot weaken native locks. Historical research is retained only in documentation. Final standard validation/deployment follows; screenshots supplied by user are pre-fix evidence, not live confirmation of this build.

2026-11-14 final filter/controls deployment: full standard suite, dry run and deploy-time suite passed (nine behavior entry points, migration/workflow/seven release tests, Lua/123 resources plus bindings). Installed hashes verified; backup .local/backups/20261114T210413736923Z. Removed experimental module is absent from install manifest; existing protected GUIDs stay strictly locked, including records with inert old preview markers. SavedVariables files untouched. Whitespace check passed. Live tab appearance requires safe /reload; no game input, test items, screenshots saved, version bump or publication.

## Shared Guild/Whispers favorites — 2026-11-14

User clarified stars represent the same person everywhere. Replaced guild-only favorite ownership with shared per-character whisperFavorites via SetPersonFavorite; live/saved Whispers stars and Guild rows/cards use the same mutation. It updates open records, archive flags and startup snapshots, then refreshes both views without opening a native conversation or changing unread/input. Guild stars teach known member class/level for the saved contact. One-time merge imports existing guild-only favorites before guild-change reset and removes the old preference source; personal favorites survive guild changes. Guild pins, Battle.net identity and session-only sample favorites retain their existing scope.

Regression checks both directions, saved contact display without opening conversation, live record/archive/checkpoint unstar consistency, legacy migration idempotence and guild-change retention. Full standard suite passed all nine behavior entry points plus migration/workflow/seven release tests, Lua/123 resources and binding checks. Final dry run/deployment follows; live star interaction has not been observed for this revision. No game messages/input or SavedVariables file edits.

Migration also unions pre-existing character favorites saved only in archive/open-tab checkpoints once (sharedPersonFavoritesMigrated), before any shared mutation. This prevents an old Whispers-only favorite from remaining invisible to Guild, without repeatedly resurrecting a later unstar. Battle.net checkpoint entries are excluded from character-name contact migration. Added archive-only migration/idempotence regression.

2026-11-14 shared-favorites final validation/deployment: standard suite, final dry run and deploy-time full suite passed (nine behavior entry points, workflow/migration/seven release tests, Lua/123 resources and bindings). Installed hashes verified; backup .local/backups/20261114T211324204554Z. SavedVariables files untouched. Whitespace check passed. Safe /reload activates shared state/migration; no live interaction verification for this revision, game input, messages, version bump or publication.

## Party/Raid room and reusable room controller — 2026-11-14

User requested a party room matching all shared window behavior; confirmed manual opening/remember state and one room following raids. Added PartyChat with manual default, /sunder party and /sunder raid, Chat settings page, compact role/leader/class/level/connectivity roster, passive ready-check/instance caption, shared person favorites/pins, no toasters and matching header unread. Solo/left group is read-only. Different groups get clean transcripts/drafts; bounded recent recall uses roster fingerprints for conservative same-group replay. Native editor/channel/geometry changes defer in combat; automatic opening never owns input.

Extracted actual Guild shell/roster/layout/native recovery/state restoration/recent recall into Components/RosterRoom.lua and registered both controllers through WindowManager. UIManager layout/input/close, renderer saves, cross-view favorites and Ellesmere room movers use registry routing; parked native slots do not get duplicate movers. Shared empty-state creation also serves Whispers. Existing Guild behavior suite passes after extraction. Native room roots now start hidden so settings do not open a manual room.

Added test_party_chat.py to the standard CLI (ten behavior entry points). Regressions cover solo and manual/default/optional auto opening, editor ownership, party/raid/instance routing, offline/role data, virtualized raid rows, shared favorites, unread/own messages, minimized roster restore, new-group isolation, combat deferral, ready checks, bounded replay, partial roster startup, orphan native recovery, closed/minimized restore and actual-root mover registration. Full suite passed through final manual-default/hidden-root refinement; final deployment follows. No game input/messages/group actions, SavedVariables file edits or personal screenshots. Native visual/secure party/raid/instance checks remain pending safe reload. No release/version change requested.

2026-11-14 final Party Chat validation/deployment: standard suite, dry run and deploy-time full suite passed (ten behavior entry points plus migration/workflow/seven release tests, Lua/125 manifest resources and auto-loaded bindings). Installed hashes verified; backup .local/backups/20261114T221419690681Z. SavedVariables files untouched; whitespace check passed. User preferences applied: manual default, remember window state, follow raids. Native Party/raid/instance visual and secure editor review remains pending safe /reload. No game input/messages/invites/group-management actions, personal captures, commit, version bump or publication.

## Automatic Party Chat default and state preservation — 2026-11-14

User clarified automatic joining behavior is desired, with manual-only optional and remembered state. Default autoOpen is now true; settings expose Open manually only. A versioned one-time correction enables automatic behavior for the earlier implicit false default/current party, while an explicit-configured marker preserves future manual-only choices. Automatic Open now captures/reapplies minimized state instead of always expanding, leaves body hidden when collapsed, keeps full-size geometry and avoids editor ownership changes. Explicit /sunder party still restores/opens intentionally. Ordinary roster refresh does not reopen a manually closed current-party room.

Added regressions for default and old-default migration, already-grouped opening, manual-only retention and joining suppression, minimized/body/geometry preservation and no input selection. Standard suite passed all ten behavior entry points plus migration/workflow/seven release tests, Lua/125 resources and bindings. Final dry run/deployment follows; actual in-game auto-open appearance remains pending safe reload. No game input/messages or SavedVariables file edits.

2026-11-14 automatic-default correction deployed: full standard suite, dry run and deploy-time suite passed (ten behavior entry points, migration/workflow/seven release tests, Lua/125 resources and bindings). Installed hashes verified; backup .local/backups/20261114T222205968683Z. SavedVariables files untouched; whitespace check passed. Pending safe /reload to activate the current-party migration and visually confirm automatic/minimized state. No game input, messages or publication.

2026-11-14 live read-only Party Chat review after user reload: expanded room visible with three actual members and matching 3/3 header/3 online roster. Observed compact class/level rows, leader/role caption, aligned shared header actions, sidebar divider/rail, background/fade and native party message lines without visible caption/control overlap. A filled favorite for the same person was visible in Party, Guild and Whispers concurrently. Expanded unread count was zero; no Lua error dialog visible. This observation does not verify automatic opening, minimized state persistence, raid/instance conversion, secure input/Enter, new-group isolation or unread transitions. No game input/messages/group actions, personal saved screenshots or source changes. Recorded in context/development validation only.

## Shared wrapping contract, raid-only search and contact-only favorites — 2026-11-14

User supplied clipped Party quest lines and empty/new favorite screenshots. Root cause: MessageLine used a parent-depth assumption that skipped the native viewport, then fell back to General width. Previous isolated width tests reproduced the wrong two-level tree. Replaced inference/fallback with explicit renderer ownership required at pool/row construction and used for all row geometry/background/clearance. Measurement and visible FontStrings share wrapping/non-space/unlimited line policy. Actual native InitializeScrollFrame plus real row pool integration now covers viewport hierarchy, narrow width/height growth, reuse and rejection of missing owners. Native visual confirmation remains required; the prior live capture did not verify long-message wrapping.

Shared roster descriptor now shows search for raids only in Party, retaining Guild search, reclaiming hidden space and clearing raid query. User clarified contact-only favorites belong only in Favorites until chatting. All excludes empty contacts/archives; first real message promotes them. Empty selected contacts get a meaningful conversation state rather than a blank pane. Known name casing is retained in passive metadata. Established locks and unrelated data remain unchanged. Documentation and durable contract updated; final suite/deployment follows. No actual conversations/account files read by tests, game input/messages or personal captures saved.

Validation note: native row-factory integration required extending the lightweight harness with native draw-layer/font-string methods; production renderer/pool initialization and geometry are exercised, while glyph measurement remains simulated. Full suite passed after these fixture corrections. Live wrapping/clickable-link checks remain separate.

2026-11-14 final wrapping/contact/search deployment: standard suite, dry run and deploy-time full suite passed (ten behavior entry points, migration/workflow/seven release tests, Lua/125 resources and bindings). Installed hashes verified; backup .local/backups/20261114T230746638711Z. SavedVariables files untouched; whitespace check passed. Hard owner contract and actual viewport/pool regression included. User-confirmed contact-only Favorites policy applied. Requested safe reload with narrow Party/long linked messages and Favorites visible for native review; no live verification of this revision yet, game input/messages, personal screenshots saved or publication.

2026-11-14 live read-only wrapping/search/contact review after user reload: narrow Party room visibly wraps both long linked quest messages onto continuation lines within the transcript boundary, with right-edge clearance. Party search is absent and roster rows occupy the reclaimed space; Guild search remains visible. Whispers was on All, where the starred contact without conversation history was absent, and its no-selection state was visible. No Lua error dialog visible. Favorites tab/contact selection and the selected-empty state were not displayed, so those remain automated coverage rather than live verification. No game input was sent during active gameplay; no screenshots saved, messages sent or source changes made. Existing full-suite/deployment results above remain applicable; this update records observation only.


## Party duplication, player actions and input lifecycle - 2026-11-14

General suppresses group-chat copies while the enabled Party/Raid room is actually open, including minimized. This side-effect-free per-frame filter leaves saved subscriptions, dedicated-room delivery, unrelated tabs and unread handling intact; closing/disabling restores General delivery. UIManager input release returns Enter to General when the selected room closes or becomes read-only, clearing only that room's focus and preserving its draft.

WindowManager owns Inspect resolution/availability across Guild/Party roster, active/saved Whispers and Sunder player-link menus. Existing native Inspect entries are retained without duplication. Existing player/target/focus/mouseover/party/raid units are resolved by exact case-insensitive name; range, connectivity, combat and identity are rechecked on click. No targeting or background inspection. Shared name styling dims offline and unconfirmed Whispers to roster .45 alpha. Current group presence refreshes visible Whispers through the coalesced metadata path.

Added regressions for expanded/minimized/closed/disabled suppression, unaffected other tabs/dedicated delivery, draft preservation/input fallback, Inspect availability/stale identity and offline/recycled row opacity. Full validation/deployment follows. Native menu interaction, actual event suppression and offline transitions still require safe in-game validation.


2026-11-14 final group-routing/player-action validation and deployment: standard suite, deploy dry run and deploy-time full suite passed (ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings). Installed files hash-verified; backup .local/backups/20261115T001152459674Z. SavedVariables untouched. Whitespace check passed. General's enabled message subscriptions are unchanged. Live delivery suppression, Inspect menu interaction/range and offline transitions remain pending safe reload; no game input/messages, personal screenshots, commit, version bump or publication.


2026-11-14 post-reload read-only review of group routing/player actions: Party room is expanded with four roster members and matching 4/4 header; linked message wrapping remains within transcript bounds and Party search remains absent. A Whispers identity row visibly uses subdued name/class detail treatment while another retains normal emphasis. No Lua error dialog visible. No player menu or confirmed live offline transition was displayed. Visible Party transcript includes retained history, so absence of matching lines in General does not establish fresh-event suppression. Expanded/minimized/closed routing, Inspect invocation/range and input fallback remain automated-only pending actual interaction/event checks. No game input or messages sent; no screenshots saved. Documentation-only update; existing passing suite/deployment remains applicable.


## Shared people sidebar minimum - 2026-11-14

User requested Guild-sized minimum across Whispers/Party/Guild. Existing SidebarWidth math was shared but callers supplied inconsistent floors (Whispers 140, roster rooms 124), reserves and caps. Added WindowManager.PeopleSidebarWidth as the single expanded-list policy: 190 px minimum matching Guild default, shared 220 px transcript reserve, 220 px default cap. Truly narrow windows may shrink below the floor to preserve message space; explicit hidden/compact rosters remain compact. Existing room maximum preference is honored above the common floor; legacy smaller maxima cannot defeat it. Whispers keeps proportional growth above the floor; rooms retain measured-name growth within their configured maximum. Guild width control now reflects 190-220 valid range without rewriting saved values.

Audit confirmed shared LayoutPersonRow, favorite/pin state controls, offline name/detail styling and list indicator helpers remain in use. Added regressions for minimum, maximum, narrow-window reserve, legacy caps and actual Guild/Party/Whispers adapters. Updated earlier Whispers exact-width expectation for the requested new floor; existing narrow Guild behavior remains covered. Full suite/deployment follows; visual review of this revision pending safe reload.


2026-11-14 shared-sidebar final validation/deployment: full standard suite, deploy dry run and deploy-time suite passed (ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings). Installed files verified; backup .local/backups/20261115T045434479847Z. SavedVariables untouched; whitespace check passed. Actual feature-adapter checks cover the common floor and narrow reserve. Safe reload required for visual confirmation; no game input/messages, personal captures, version bump or publication.


2026-11-14 post-reload shared-sidebar visual review: expanded Party, Whispers and Guild roots are stacked at comparable widths. All three visible people-list/transcript dividers align horizontally, confirming the common sidebar width in this layout. Names/class details remain inside their rows; right-side pin/favorite controls and subtle list rails are visible. Party/Guild message wrapping remains contained. Guild lower content is partially outside the capture/taskbar; no full-height scrolling or narrow-window interaction was tested. No Lua error dialog visible. Read-only observation only: no game input/messages or screenshots saved. Existing automated/deployment evidence remains applicable; recorded context/workflow validation without source changes.


## Shared people width reduced to 150 px - 2026-11-14

User found 190 too wide. WindowManager.PEOPLE_SIDEBAR_WIDTH=150 is now the sole expanded width for Whispers/Guild/Party, applied by PeopleSidebarWidth. This supersedes the previous minimum/preferred/max policy: proportional or measured-name growth no longer widens individual lists. Narrow roots retain the common 220 px message reserve and explicit compact/hidden roster behavior. Removed misleading per-feature percentage/maximum controls and unused roster-name measurement; old saved values are retained but inert. Updated exact-width and adapter regressions for 150 while retaining narrow-window coverage. Validation/deployment follows; live visual confirmation pending reload.


2026-11-14 shared 150 px width deployed: full standard suite, dry-run suite and deploy-time suite passed (ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings). Installed hashes verified; backup .local/backups/20261115T062655335287Z. SavedVariables untouched; whitespace check passed. Sole width constant applies across all three lists; removed per-feature defaults/controls no longer compete. Native visual confirmation pending safe reload. No game input/messages, personal screenshots, version bump or publication.


## All-window timestamp option and icon-only person selection - 2026-11-14

Existing timestamps supported 12/24-hour formats but separate Whispers preferences and a native frame allowlist prevented one setting from covering every room/new slot. Added All chat windows (including Whispers) beside Show timestamps in Chat > Chat windows > Messages > Content & timestamps. Enabling it enables the master timestamp option and disables native timestamps to prevent duplicates; the shared processor uses global format/gray default for General, Guild, Party/Raid, Whispers and future slots. Existing per-window/Whispers preferences are retained when this opt-in is off. Global formats explicitly label 12/24-hour choices, with optional seconds. Color overrides remain user-owned; all-window mode still uses subdued gray when color override is off. Original receipt times/history text are preserved. Recognized native prefixes are removed locally before formatting. Sample conversations follow the same global scope/format and refresh on timestampDisplay.

Whisper toaster favorite badge now uses favorite-filled. Bounded visible toaster cache includes favorite state so existing queued rows update after starring. Shared WindowManager star/pin selection uses filled accent icons with no selected plate/native hover background; other actions (including lock) retain their existing treatment. Unselected hover feedback remains. Added real processor regressions for global scope, new Guild/Party slots, Whispers override, dim color, 12/24 format and master-off; toaster filled-state refresh and selected icon/no-plate hover regressions included. Full validation/deployment follows; actual settings/visual checks pending reload.


2026-11-14 timestamps/icon feedback deployed: standard suite, dry run and deploy-time full suite passed (ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings). Installed hashes verified; backup .local/backups/20261115T063251383020Z. SavedVariables untouched; whitespace check passed. All-window scope is opt-in and existing defaults/preferences remain preserved. Whispers-specific timestamp controls are disabled while the shared all-window policy applies. Native settings/clock appearance/toaster hover verification remains pending safe reload; no game input/messages, screenshots saved, version bump or publication.


## All-chat timestamps active by default - 2026-11-14

User clarified timestamps should be active across all chat, not left as an opt-in. Defaults now enable master timestamps and all-window scope. A versioned one-time normalization applies this requested behavior to existing profiles; later off choices survive reload/profile normalization. The Show timestamps master switch suppresses shared timestamps in Whispers too, even when its older independent toggle is on. Sample view obeys the same master-off policy. Separate Whispers controls remain disabled while all-window scope owns the setting. Global 12/24-hour format and dim default stay unchanged. Added migration/idempotent-off regression and explicit master-off-vs-Whispers-legacy regression. Tests/deployment follow; no game input or SavedVariables file edits.


2026-11-14 all-chat timestamp default correction deployed: standard suite, dry run (including versioned default/off-retention regression) and deploy-time full suite passed: ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings. Installed hashes verified; backup .local/backups/20261115T064912574440Z. SavedVariables files untouched; whitespace check passed. Safe reload applies the one-time all-window enabled policy; subsequent Show timestamps off persists. Actual native clock appearance remains pending reload observation. No game input/messages, personal captures, version bump or publication.


## Compact room and whisper message labels - 2026-11-14

User requested redundant channel/direction labels removed. TextProcessing.CompactMessageLabels is the single presentation adapter before timestamp/emoji formatting: dedicated Guild/Party/Raid/instance rooms drop their channel prefix, while General and unrelated frames retain context. Incoming character/Battle.net Whispers use clickable Name: message (display brackets removed); outgoing Whispers drop To [Name]: and retain existing native-direction dim reply styling/optional reply marker. Sample outgoing lines no longer prepend You. Native/history strings, sender metadata, receipt timestamps and link payloads remain untouched.

Matching uses anchored localized native CHAT_*_GET templates and native message type/direction plus registered room identity; it does not replace matching words in message bodies or system notices. Unsupported/unrecognized formats fall back unchanged. Regression covers character sender links/class colors, item links/body words, outgoing direction, localized sender wording, Guild/Party adapters, unchanged General channel context and notices. Full standard suite passed; final dry run/deployment follows. Native visual verification pending reload; no messages sent, game input or saved-data edits.


2026-11-14 compact-label deployment complete: full standard suite, dry run and deploy-time full suite passed (ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings). Installed hashes verified; backup .local/backups/20261115T065542082590Z. SavedVariables files untouched; whitespace check passed. Native localized format/retained-line appearance remains pending safe reload observation; no game input/messages, screenshots saved, commit, version bump or publication.


## Native decorated-label follow-up - 2026-11-15

After user reload, read-only capture still showed channel tags in Party and Guild despite passing plain-template tests. Whispers had no selected conversation, so no whisper-label assertion was possible. Dim timestamps and contained wrapping were visible. The literal CHAT_*_GET matcher was insufficient for decorated/flattened channel headers. Added structured sender-header handling before native-template fallback: channel hyperlinks and recognized localized/plain channel labels are removed only before the first player link in a registered room with matching message type. Color codes, sender payload/display, message links/body and original history remain intact. Added colored hyperlink and flattened-color prefix fixtures; existing General/body/localization checks retained. Full validation/deployment follows; not claiming the revised native result until another reload. No game input/messages or screenshots saved.


2026-11-15 decorated-label revision deployed: standard suite, final dry run and deploy-time full suite passed (ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings). Installed hashes verified; backup .local/backups/20261115T080229416773Z. SavedVariables untouched; whitespace check passed. Earlier native observation is recorded as a failed visual check, not success. Revised native labels and selected Whispers appearance remain pending another safe reload. No game input/messages, personal captures, version bump or publication.


## Late room binding invalidates cached transcript presentation - 2026-11-15

Second read-only post-reload check still showed Party/Guild tags; do not count decorated-prefix coverage as live success. Whispers again had no selected conversation. Source tracing found shared RosterRoom.SetLayout changed parent/geometry without requesting text reprocessing when an already-rendered native slot became a registered room. Retained rows could therefore keep the pre-registration General-style presentation despite the new formatter.

RosterRoom now records roomLabelOwner and calls RefreshLayout(true) once when binding a renderer to a room, then restores captured readback index/offset. ClearRoomLayout retires that marker. Ordinary repeated layouts/resizes do not reprocess all rows. Added actual Guild/Party adapter regression for late binding, one-time reprocessing, repeat-layout boundedness and scroll restoration; lightweight renderer fixture now supplies the existing native SetScrollPosition capability for non-bottom readback. Full validation/deployment follows. Native rendering remains pending another safe reload; no game input/messages or screenshots saved.


2026-11-15 late-room-binding correction deployed: standard suite, dry run and deploy-time full suite passed (ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings). Installed files hash-verified; backup .local/backups/20261115T080702182028Z. SavedVariables untouched; whitespace check passed. Verified source SetLayout explicitly calls RefreshLayout(false), confirming geometry alone did not request reformatting. Shared binding now adds the one-time true refresh and restores readback. Native visual confirmation remains pending safe reload; earlier failed captures are not counted as passes. No game input/messages, personal captures, version bump or publication.


## Native plain prefixes and backfill metadata - 2026-11-15

User confirmed incoming Whispers simplified but outgoing and Party still wrong. Live local read-only /run diagnostic (user personally allowed the game's custom-script prompt) confirmed the retained Party type ID matched ChatTypeInfo.PARTY.id and no structured player hyperlink existed. No permission changed by the agent, messages sent to players, or personal text/screenshots saved. Earlier decorated-link fixtures and binding invalidation did not cover this native representation.

Added anchored plain/colored channel-prefix handling without requiring a sender hyperlink, restricted to matching message types in registered rooms. Source audit also found native historyBuffer.PushBack backfill dropped all metadata after RGB, including outgoing whisper type IDs. It now forwards type/access/line metadata from the native oldest-entry GetMessageInfo, with structured-entry fallback. The actual native adapter extraction regression verifies all three reach BackFillMessageAt. Existing formatter/general/body/link tests remain; new plain-native Party/Guild tests pass. Full standard suite passed. Deployment and native rendering recheck follow; do not mark prior failed previews as successes.


2026-11-15 native plain-prefix/metadata correction deployed: standard suite, dry run and deploy-time suite passed (ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings). Installed files verified; backup .local/backups/20261115T084741203983Z. SavedVariables untouched; whitespace check passed. Live diagnostic established matching native Party ID and absence of a player link; actual post-fix rendered labels/outgoing dimming still require reload verification. Local diagnostic commands printed only local metadata; no player messages, permission changes by the agent, screenshots saved, version bump or publication.


## Restrained solo Party presentation - 2026-11-15

User screenshot showed redundant solo caption/subtitle plus a second empty-state instruction, empty member column and oversized inbox artwork. Party now supplies hasRoster/showCaption capabilities to shared RosterRoom. Solo without history hides the roster/divider/caption and uses the full body for one centered text-only state: Your next group starts here. / Join a party or raid to chat. A prior transcript instead remains visible under Previous group and one read-only explanation. Joining restores roster/caption without rewriting rosterShown or window geometry. Roster header control is disabled/unselected when no roster exists, through a shared per-action enabled callback. Shared surfaces consume zero hidden-sidebar width.

Shared CreateEmptyConversation now supports icon=false and uses a restrained 24 px default icon for other callers instead of 48 px magnification. Party uses text-only states for both solo and grouped-empty view. Tests cover solo suppression of redundant elements/icon, disabled/unselected roster action and normal group restoration; retained-history behavior stays covered. A prior late-binding fixture now restores its injected scroll state so subsequent lifecycle checks remain isolated. Full suite/dry run/deployment follow. Current live capture has Auction House/bags active and obscures Party, so no movement/reload was injected during that interaction; revised visuals not yet observed.


2026-11-15 solo-room polish deployed: standard suite, dry run and deploy-time suite passed (ten behavior entry points, migration/workflow/seven release checks, Lua/125 resources and bindings). Installed hashes verified; backup .local/backups/20261115T100318551798Z. SavedVariables untouched; whitespace check passed. Added full-width solo transcript assertion in final deploy-time suite. Visual review remains pending safe reload with Auction House/bags clear; no character movement or reload interrupted the observed interaction. No game messages, personal screenshots saved, version bump or publication.


## Solo layout correction - 2026-11-15

User rejected hiding the solo member/caption panes. Restored the established two-column layout; only duplicate central wording/artwork is suppressed. Prior session history must remain visible. Added a shared history-save guard and regression: an empty native slot cannot overwrite a nonempty same-session saved transcript. Intentional new-session resets still retire the store explicitly. Agent ran the authorized /reload and observed the rejected full-width state; this is not accepted visual validation. Corrected build validation/deployment and native review follow.

Corrected layout and empty-slot history guard passed the full standard suite, dry run and deploy-time suite. Installed hashes verified; backup .local/backups/20261115T101128794903Z. SavedVariables untouched. Agent issued the authorized local /reload; corrected visual inspection follows. Existing missing historical messages have not been proven recovered.

Native review after agent reload confirmed the normal member column/divider and conversation caption restored, with no duplicate central prompt or enlarged Party icon. The transcript is still empty. Read-only isolated Lua inspection of current SavedVariables and its existing .bak printed counts only: both contain zero Party lines for the current/last saved session. No account files were changed or copied into the repository, and no private message text was printed. Missing earlier messages cannot be claimed recovered; the empty-slot overwrite safeguard is validated by regression, not recovery of those messages.


## Party leader visibility and previous-group archive - 2026-11-15

User reports only other party members visible; current native capture showed local player as leader. Source registered ordinary native groups only. ConfigureFrame now explicitly registers all ordinary/leader party, raid and instance categories and repairs existing slots on configuration. This is a concrete subscription gap; actual native delivery remains to be verified. No sender is filtered from the dedicated transcript; own messages remain excluded only from unread counts.

Added PartyHistory per-character bounded archive: 30 groups, 200 lines/512 KiB per group, 4 MiB total message text. Nonempty legacy recall migrates before any new-session reset. Previous groups header action opens dated member-preview selection and read-only logs; Back to live chat returns to the untouched native receiver. Live incoming messages continue while browsing, with unread accumulation. Disabling recording now preserves saved history. Shared ReadOnlyTranscript uses actual MessageLine pools, links, text formatting, explicit width/reflow and scroll indicators; no second renderer implementation or native slot. New component/module added to manifest.

Full standard tests passed with leader-slot repair, leader/member archive retention, new-group/reload lifecycle, count bound, archive input/unread behavior, browser/return and recording preservation, plus actual shared message-row wrapping/link integration. Existing ten behavior entry points, migration/workflow/seven release checks and Lua/127 resources remain passing. Deployment/actual in-game review follow separately. No external messages, version bump or publication. User stopped Computer Use in the prior turn; no game input has been sent this turn. The latest optional safe-reload preference is pending.

Group archive deployment completed: final dry run and deploy-time full suite passed, including ten behavior entry points, migration/workflow/seven release checks and Lua/127 manifest resources. Installed hashes verified; backup .local/backups/20261115T232849839090Z. SavedVariables untouched. Whitespace check passed. No post-deployment reload or native archive/leader-message delivery observation yet; safe-reload preference remains pending. No chat messages were sent, and no screenshots/account data were stored in the repository.


2026-11-15 native follow-up: user reloaded and paused movement for review. Previous transcript persisted and the archive opened with its saved log. Local metadata-only diagnostic confirmed all seven native categories and CHAT_MSG_PARTY_LEADER registration true. No party messages sent; user currently solo, so actual new leader-message delivery cannot be observed. Visual inspection caught live roster/caption labels bleeding through the translucent archive. Corrected overlay now hides those underlying views while browsing and normal shared layout restores them on exit; regression added. Archive rows without native arrival time fall back to archive save time; exact legacy arrival times are unavailable, and timestamp stability across later saves/reloads is not verified. Validation/deployment follows. No personal screenshots stored.

Archive follow-up also bypasses live layout while its read-only replacement is active. This prevents the hidden roster OnShow callback from scheduling a refresh loop. Regression rejects a live-roster flash during archive layout. Final dry-run full suite passed including this guard; deploy-time suite and corrected native observation follow.

Archive visual correction passed final dry-run and deploy-time full suites, installed hashes verified; backup .local/backups/20261115T233720243335Z. SavedVariables untouched. Agent ran authorized /reload while user paused safely. Final visual result follows.


2026-11-15 final native archive review: after the authorized reload, the saved group record and message remained available. The corrected archive no longer showed live roster/caption labels through its surface. Back to live chat restored the member column, Previous group caption and retained native transcript. No error dialog appeared. All seven native message categories and the leader event registration were confirmed locally; actual new outgoing leader delivery remains pending a grouped observation because the player is solo. Legacy record lacks member snapshots; unavailable metadata is shown honestly. No external messages or screenshots saved. Documentation-only completion follows the passing deployed suite; no additional runtime edits.


## Alpha release preparation — 2026-11-16

User authorized committing all accumulated project work, pushing 0.10.0-alpha.1 to CurseForge as Alpha, and keeping GitHub as a draft. Reviewed tracked/untracked project changes; private machine state, account data, screenshots, backups and generated ZIPs remain excluded. Updated README, current context, branding, Guild/Party/window/history/protection references, CurseForge description/setup and release instructions; dated implementation history is retained as history rather than overwritten.

Both TOCs and in-game news now match 0.10.0-alpha.1, with curated changelog covering the shared window architecture, rooms/history, contact rows/favorites, timestamps/labels/input and strict item protection. Release tooling rejects unknown suffixes or an explicit type mismatch; workflow defaults to Alpha, checks the type before preparation/upload, and marks nonstable GitHub drafts as prereleases. A bare 0.9.11 correctly mapped to Release under the old inferred policy; no prior tag/file is changed.

Local standard suite passed: ten behavior entry points, migration, temporary-target deployment/rollback with untouched saved-data fixture, deterministic clean/upgrade packages, eight release checks, Lua 5.1 and 127 manifest resources/bindings. These temporary-target deployment messages are not a new live-game installation. No new in-game validation is claimed; existing native observations and alpha limits remain recorded. Release package inspection, source commit/tag/push and remote upload results follow separately.

Final pre-release validation passed after whitespace cleanup: standard suite (including eight release checks), explicit Alpha preparation, staged whitespace check and private-path/credential-signature review across 98 project files. Clean ZIP has 227 entries under Sunder only; SHA-256 f67ba4e5756657dcb4514a97ea92fa97b49b10fe3ae55c1c8719c3a386431851. Upgrade ZIP SHA-256 ebb06df87efbe6b1f2767f027277896890a3b0cf7115a4afb53ea4d0cd0b3ab0. GitHub credential access and push permission verified without printing secrets. Source/tag push and one Alpha upload are authorized; results will be recorded in a follow-up documentation commit without moving the release tag.


## Alpha upload completed — 2026-11-16

All accumulated work was committed as `f3332a986a40dbfa08a2efefa5a1a3b471f3516e` and pushed to origin/master with immutable annotated tag `v0.10.0-alpha.1`. Both push-triggered check/package runs passed. Release Sunder run **43922901392** completed successfully: https://github.com/fawkstrot/sunder/actions/runs/43922901392 . Tagged-source validation, preparation, assets, draft creation and CurseForge upload all passed.

CurseForge accepted **file 9652042**, version **0.10.0-alpha.1**, type **Alpha**, resolved game version **1.60.1**. Upload was dispatched exactly once; do not retry it. Approval/public download visibility has not been independently confirmed. GitHub release **447389399** was inspected through the API: **draft=true**, **prerelease=true**, with both ZIPs and release-manifest.json attached; it remains unpublished as requested.

Downloaded draft assets were checked in memory: manifest releaseType is alpha, archive SHA-256 is **30d037767f41aa4556ed6831f643147f189733cc7cb430ce9a8d4b1a63ee1d92**, and its 227 entries match tagged addon contents (LICENSE differs only in platform line endings). CI ZIP checksum supersedes the local Windows package checksum for the uploaded artifact; checkout line endings/ZIP platform metadata can differ. Documentation relative links and staged whitespace checks passed. No account files, credentials, screenshots, deployment backups or generated ZIPs were committed. No new live-game deployment or native behavior validation was performed for this release operation; installed preview and remaining alpha limits are unchanged. This follow-up documentation commit records remote results without moving the release tag.

</details>

## Shared window validation

Use the window ownership matrix in [WINDOW_MANAGEMENT.md](WINDOW_MANAGEMENT.md) when changing an adapter. The spacing fixture runs the production native viewport/slider/pool initializer and the read-only transcript widget. It checks wrap flags, retained readback, recycled rows, both zero and custom insets, a detached container resizing after its renderer moved, archive height-only refresh and the end of queued resize work. The Guild, Party and Whispers fixtures cover their controller refresh paths. Inspect native glyphs, mouse tracking, clipping and protected editor behavior in the client separately.

The room transition fixture checks effective visibility of the actual backing, sidebar and divider after a collapsed appearance refresh and during eleven intermediate steps in each direction. Checking only the parent frame can miss a hidden child texture.

The main-window header fixture wires the production UIManager, container, WindowManager and action callbacks to native dock/mover fixtures. It checks action hit layers and overflow clearance, immediate resize cancellation on lock, an intermediate clipped height, restoring from minimized into maximized, original anchor recovery, native selection retention, editor activation, manual resize and combat gating. The tab-handler fixture checks both blocked drag start/stop and unlocked native fallback.

For main dock startup changes, exercise header installation with the bundled AceHook library and its actual calling convention. A plain mock frame masked a startup error when the native dock also owned addon hooks. Keep window initialization ahead of optional header actions. The regression also checks locking the normal and Edit UI grips and resizing again after unlock.

## Chat practice

Use `/sunder practice` to enter or leave the isolated practice room. **Help & about → Practice → Open chat practice** reveals the active rehearsal without discarding a paused draft. **Sample conversations** on that page controls the separate message preview. Choose **All**, **Whispers**, **Groups** or **Windows**. **Pause** keeps the remaining delay. **Next event** advances once and stays paused. **Replay** restarts the chapter. **Check live UI** toggles a read-only snapshot of dock readiness, grip visibility and live room visibility in place of the next step.

The room sits beside Whispers where space permits. Its opaque surface keeps the sample readable without changing live backgrounds. Compact controls read **Next**, **Exit** and **Live UI**. Escape releases draft focus first. **Exit practice** closes the room and its detached pane and cancels queued playback.

An unread sample shows its own count in the list and the room title. When there is room Sunder reserves space for Mira’s sample next to the lesson and keeps the lesson above General. On smaller screens the sample may cover part of the live conversation. Use Return to put the sample back. Manual dragging or resizing takes precedence on replay. Lessons without members omit the roster action.

Try pausing after the first exchange, typing a draft in **Practice reply (local only)**, then stepping to the second sender. Click their toaster and return to the original person. In Groups, step from the previous group's log through a background arrival and back to the current group. In Windows, try the grip, collapse, scrolling and long-word wraps. Native docking, Combat Log filters, protected input and actual server delivery still require the game’s native windows. General and Combat Log practice steps display sample traffic through the shared renderer.

The timeline lives in `Modules/ChatPractice.lua`. Add a delayed event to an existing chapter or register another chapter in the same table. Use private input data and shared production presentation methods. Exercise the same entry in the Party regression with pause, step or the scheduled callback, and assert both the expected observation and isolation. The practice owner stays outside the native controller registry. Its timer runs only when the next event is scheduled. Practice drafts, transcripts, archives, favorites and pins belong to its session. Ordinary WoW chat input continues to work independently.

For a dead header, compare WoW mouse focus at the visible icon and grip. Frame Stack includes decorative regions. GetMouseFoci identifies the receiving frame. The native viewport fixture checks click and wheel bounds at latest, in readback, and after returning to latest. Checking button callbacks alone cannot catch a neighboring transcript covering the dock.

For header changes, exercise both collapse edges, the single opposite-facing restore control, tab clearance after repacking, and the expanded anchor after restore. WindowManager creates and formats the unread indicator. Each room supplies its unread total and click action.

For locked-header regressions, choose **Lock position and size** in the window menu. Verify the filled lock, hidden Close action and available settings in the menu. Refresh the header and click the lock to unlock. For Whispers overflow, exercise wheel scrolling, unread counts, searchable selection and reveal with more people than fit.

The standard check also reads packaged Lua, XML, TOC, Markdown and text files as UTF-8. It reports the file and line for damaged punctuation signatures, replacement characters or unexpected C1 control characters. Translated accents and valid Unicode punctuation are supported.

Vertical scroll regression coverage uses the production pointer handlers to grab the thumb, move the cursor in both directions, click the track and release outside. It checks fit/overflow, resize, a wrapped transcript with different row heights, the return-to-latest reserve, wheel input, and a utility widget with a different native range. Live acceptance: compare Guild members, General/Combat Log and a group archive, and confirm links, roster actions and editor focus still work beside the rail.

## Conversation recording

ConversationLog.lua subscribes once to player conversation events. Combat events, practice output and inaccessible text never enter this stream. Public and custom channels, local speech, character and Battle.net Whispers, Guild and group channels use the same arrival clock. Private logging follows each feature's recording preference. WoW writes SunderConversationLog as a per-character SavedVariable on normal logout or UI reload. An initial import copies available room and Whisper history and retains unknown dates. A crash before the next client save can lose the unsaved session.

Open **/sunder history** or **Home → Browse chat log**. The viewer pages through 50 messages at a time and shows local dates and times. Its confirmed Clear log action clears this character's chronological copy. Whisper and group archive controls manage their respective room copies. Forgetting a Whisper also removes the corresponding private lines in the chronological log. The storage reminder estimates text plus per-line overhead. It does not measure the serialized file. Live and archived transcript presentation uses TextProcessing with a date prefix for earlier local days. Native save adapters use the receipt captured after insertion or an original native timestamp. Replaying an undated line must never assign the replay time.

The date regression exercises the production InitializeScrollFrame hierarchy, shared row pool and anchor layout. It checks calendar boundaries, an exact one-hour pause, pooled reuse, narrow width, divider height and the pinned date's return-to-latest behavior. Date markers are computed during layout or scrolling. The implementation adds no idle per-frame work. TextProcessing accepts a grouped presentation flag so a transcript with dividers retains ordinary per-message time formatting; plain copy/search retains explicit dates.

Archive roster regression coverage exercises complete and incomplete observations, stable-GUID renames, simultaneous departures/joins, offline presence, repeated refreshes, reload baselines, recording gaps, shared Archive action, and class-colored list/summary display. The real ReadOnlyTranscript pool test checks event hover installation and removal on ordinary-row reuse. Sender-color tests preserve native player/item link payloads and message bodies, cover explicit/unknown/custom class colors, and round-trip metadata through native restore and a fresh save. Groups practice includes roster timeline hover details while asserting real saved-data equality on exit. No new idle update driver was introduced.

<details>
<summary>Historical implementation and validation notes from November 17–23, 2026</summary>

In-game follow-up: after a safe reload, open Previous groups; compare name colors in list, summary and tooltips. Use /sunder practice → Groups, pause at its archive, and hover the muted roster entries. Resize at large fonts, scroll to date boundaries, return to live, and exit practice. Observe an actual join/leave and a reload to verify native event timing and fonts beyond fixture coverage.

2026-11-17 archive validation: standard tests, deployment dry run, deployment-time suite and both packages passed. WoW Forever installation hash-verified with backup 20261117T175634599074Z; SavedVariables untouched. In-game visual/event verification remains pending. Incomplete roster refreshes preserve the last complete group fingerprint for reload recovery.

Archive self-display coverage exercises actual SelectHistory/RenderHistoryList, repeated refresh/reselection and preview hover, renamed self by GUID, legacy qualified/unqualified names, same-name characters on other realms, self-only empty states and unchanged saved roster/message data.

2026-11-17 archive self-filter validation: full suite, dry run, backed-up/hash-verified preview deployment (20261117T180031541417Z) and both packages passed. SavedVariables preserved. Actual in-game observation remains pending.

Shared design regressions cover zero/nondefault native/room header gaps, actual CombatLogBar below/above anchors, archive surface geometry after style refresh, shared 130 px sidebars, configurable limits during held mouse resize, collapse/restore and Ellesmere paths, and numeric AceConfig bounds. Guild dashboard fixtures exercise a 1,000-member roster, class/location/stat drill-down, presence/search/sort, stale member identity rejection, explicit-only actions, public guild information, preserved live roster query, bounded pooled controls and idle-driver absence. Earlier geometry assertions now use shared metrics instead of retired widths/gap assumptions.

Native follow-up: compare Party live/archive fades, General and Combat Log header gaps (including below-header filters), zero/nondefault padding and gap, and large fonts. Resize each window through its normal grip and edit controls; verify the new minimum settings, held-mouse chrome and collapse/restore. Open Guild, try each tab and filter, scroll/recycle member rows, open a card and return to chat. Validate glyph clipping, tooltip placement and native roster changes after a safe reload.

2026-11-17 shared design/dashboard validation: standard suite, dry run and deployment-time tests passed. Installed WoW Forever preview hash-verified (backup 20261117T215136803641Z), SavedVariables untouched. Both packages rebuilt as 0.10.0-alpha.2 without publishing. Native appearance, held-mouse tracking and protected combat transitions remain pending safe in-game verification.

Guild Info overflow regression checks the real drawer/viewport/scroll ancestry and bottom inset plus explicit wrapping and height for statistic cards. A dedicated viewport clips partially visible pooled controls; ScrollFrame behavior alone is not treated as visual proof. Native follow-up: scroll Overview, Members and Activity across both edges, resize, open a member card and return; check two-line counts and clipping after a safe reload.

Check the Guild caption and Overview MOTD preview, expanded text, changed announcements, newline normalization and clearing when empty or stale. Native truncation/readability remains a safe-reload check.

`RoomAccess.lua` selects a room from either its dim shortcut or its minimized tab. `WindowManager:SelectRoomTab` mounts the existing hub in the main window. `UIManager:RefreshRoomTabPresentation` handles the native transcript and Combat Log controls. The main window owns the header, opacity and resize grip while a room is selected. Selecting another tab releases the previous input and leaves the room minimized. The explicit **Pop out room** action returns the hub to its floating parent and saved layout.

`Whispers:RoomTabState` looks for a live conversation while totaling unread messages. Only the main list also checks saved conversations. `WhisperTabs:HasSavedConversations` counts nonempty transcripts once per archive and updates that total during the existing save pass or a confirmed deletion. Deduct each open identity once. A passive header refresh must never import a checkpoint or create a workspace. An empty group stays in the bubbles menu. Keep its tab only during an explicit selection. Measure each minimized icon with the title and count before fitting closed shortcuts.

`PeopleDivider.lua` reads the floating `peoplePaneWidth` until the first docked drag saves `dockedPeoplePaneWidth` for that room. Clamp the displayed width to the space available. Double-clicking the docked divider clears that override and resumes inheritance. Keep floating size and position writes separate from main window resizing, including during mount and unmount. See [room access checks](TESTING.md#room-access-and-party-startup).

2026-11-17 minimized tabs validation: full suite, deployment dry run and deployment-time checks passed. Installed preview verified with backup 20261117T221612016206Z, SavedVariables untouched; both packages rebuilt. Native event/visual checks remain pending safe reload.

2026-11-17 live Guild overflow diagnosis: root/panel bottom 531.3319, clip/scroll bottom 523.3318 confirmed outward bottom padding. Tests now resolve viewport height and containment at zero/default/nondefault padding, across Overview/Members/Activity and member-card footer; do not assert a copied anchor value as evidence of containment. Live inspection established the pre-fix cause only; repaired native rendering awaits safe reload.

Guild dashboard section styling regression verifies a taller heading row and a visible divider above the label, with named spacing owned by GuildDashboard. Ordinary pooled rows reset bottom-rule anchors and opacity. Native readability at small widths/large fonts remains a safe-reload visual check.

Dashboard redesign regressions cover separate summary value/caption bounds, title/subtitle hierarchy without heading rules, wide-column non-overlap, narrow stacking, class presence tracks, class-colored location previews, filtered result counts and existing scrolling/1000-member pooling/containment. Heading-rule assertions were replaced because that visual treatment was explicitly rejected.

Native minimum regression (2026-11-17): a simulated engine starts with a 400 px height floor and clamps SetSize. Exercise actual detached grip callbacks for both normal/edit controls at default and changed shared limits; assert native height plus header equals shared visible height during held resize. Cover both resize-bound APIs and combat mutation guard. Native drag validation remains pending safe reload.

Containment regression (2026-11-17): detached-container integration now uses the production message-height helper with the renderer/viewport/surface path, checking closed, visible and growing editors across multiple heights and padding 0/8/19, plus above-editor placement. Assert windowContentExtent and surface bottomExtent stay zero, rather than checking native height plus header alone. Native glyphs/held-mouse observations remain separate.

2026-11-17 navigation/search regressions: rail click/drag reveals faded rows and cancels fade deadlines; keyboard Page Up/Down routes to visible transcripts and propagates keys for input fields/hidden targets. All-saved search exercises asynchronous 452-record scanning, stale-query cancellation, second-page results, source/date context and saved-data nonmutation. Existing archive UI checks now identify the result control after the new action row. Native input-hit testing and shortcut behavior still require in-game validation.

Native input adapter regression (2026-11-17): independently interactive native scrollbar children must all lose click/motion/wheel input, including on refresh; filters remain enabled. Execute native PageUp/PageDown post-hooks through shared paging, verify focus preservation and stale pooled-owner rejection. Installed EllesmereUIChat source provided a comparison: it explicitly suppresses scrollbar child input and bridges native scrolling. No assumption is made that reference addons are enabled.

Main minimum regression (2026-11-17): execute the actual mover UpdateLayoutBounds with a 64 px editor above/below a contained 220 px root; assert mover height stays 220 and mainTopOffset stays zero. Existing real renderer/surface containment tests now acquire containment from RegisterNativeSurface, the same registration used by General and detached native windows.


2026-11-17 rollback: native Slider/late editor reanchor tests passed mocked execution but did not establish native integration correctness. User reported widespread breakage without a displayed Lua error. That production revision and its dependent fixture changes were reverted; preserve this distinction before attempting another shared-control replacement.

Native Combat Log adapter regression (2026-11-17): exercise UIManager creation → detached shell → native viewport/lines → shared rail. Assert no replacement row pool, native offset synchronization through wheel/page/real rail press/held-drag/release callbacks, stable thumb size at newest, independently disabled stock input, native link receiver, padding 0/8/19, large line spacing, editor growth, held resize geometry, refilter range changes, hide/show and dock/detach refresh. Preserve native OnShow invocation count and scroll notifications; assert no idle adapter/rail driver. These are fixture observations, not physical mouse dispatch or secure-client validation. In game, check track/thumb, Page Up/Down, links, filter changes, dock/undock and editor/resize geometry after safe reload; do not infer a resolved native failure from mock success alone.

Screenshot follow-up: user observed General rows piling up at the bottom and native Combat Log chrome still visible. Regressions now exercise 180 incoming rows through real row creation, pooling and LayoutMessages, with changing widths, positive measured heights, correct neighbor links and hidden unpositioned rows. Native tests execute later Show/SetAlpha calls on stock controls and reject geometry changes on live restricted glyphs during held resize. Screenshot evidence establishes the visible failures, not an undisplayed Lua error or exact original interruption site.

Combat Log resize follow-up: native-host fixture starts with mismatched strata and a high-level glyph container, then asserts shared grip ordering after refresh. Execute the actual DetachedChatDock resize callbacks with CreateResizeHandle for normal/edit grips, including held cursor changes, native/root/viewport size updates, release cleanup and lock rejection. Physical hit-testing remains a separate in-game check.

Glassy comparison regression: assert the native Combat Log geometry frame has click/motion/wheel disabled, including after simulated re-enabling followed by layout refresh. The actual clipped viewport retains hyperlink/mouse/wheel input and advances native scrolling once per wheel callback; legacy clamp insets are cleared. Direct grip callbacks alone do not establish that the physical mouse can reach them. User's absent hover highlight is a reported input observation, not an observed Lua resize failure.

2026-11-18 native result: user confirmed the pointer-ownership repair worked. Record this as user-reported live resize validation, separately from fixture coverage for edit-mode resizing, filters, links and combat restrictions.

## Fishing integration — 2026-11-18

See [FISHING.md](FISHING.md) for module ownership, temporary binding/combat rules, saved defaults, equipment macros, fishing-only auto-loot, client limits and the live checklist. Run the standard CLI suite, which now includes `work/test_fishing.py`. Preview deployment does not authorize a release. The user requests that they perform game input/reload themselves; do not take control of WoW.

### Fishing lures

`FishingLures.lua` owns the fixed lure catalog, selection, stock warnings and countdown. Extend the catalog in bonus order and cover each ID in `tests/regression/work/fishing_lures.lua`. Never construct secure text from a saved preference. `Fishing.lua` retains key and channel ownership. Inventory updates can change the next button action without reinstalling bindings or rewriting interaction CVars. Use the [native checklist](FISHING.md#validation) for physical input, enchant timing, settings with and without Ellesmere and combat checks.

Fishing equipment sets supersede individual gear capture. FishingMacro.lua owns character-local set IDs, live dropdown values and native manager guidance; work/fishing_sets.lua extends the fishing CLI fixture with role validation, renamed/deleted sets, retired stale macros and exact-body legacy upgrade. Macro/set UI behavior remains a user-run in-game check.

Fishing macro icon/tooltip now resolve the next destination set’s main-hand item. Equipment-set fixtures cover both directions, item tooltip IDs, icon-only cache refresh and set-icon fallback alongside the existing combat/ownership checks.

User-directed macro policy change: Sunder Fish is managed by name, even after manual edits. Prefer character storage, reuse an account copy otherwise, and create a character copy when absent during configured refresh. Regression covers replacement in place, storage precedence, unrelated-name preservation and recreation. No body-ownership conflict prompt remains.

## Shared typography — 2026-11-18

[Typography](TYPOGRAPHY.md) documents the Ellesmere → saved Sunder role → Sunder base → native cascade, native/custom bubble ownership, scoped menus/settings/tooltips, live refresh and user verification checklist. `Fonts.lua` is the single face resolver; `test_fonts.py` exercises the production helpers through the standard CLI. Never solve font mismatches by overwriting every global game font or by changing stored fallback preferences. Native visual/instance behavior remains a separate in-game check.

Typography validation receipt: final standard/dry-run/deployment suites passed; native installation hash-verified under backup `20261118T223424113030Z`; both local packages rebuilt. No gameplay input or live visual verification occurred. See CONTEXT.md for the separate automated/deployed/pending-native record.

## Group health bars — 2026-12-21

Nameplates.lua resolves the display once per location, leases native names-only for filtered modes and uses at most 40 passive StatusBars. No native frame mutation or per-frame polling. The [Forever driver](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_NamePlates/Blizzard_NamePlates.lua) and pinned 1.60.1.70959 read nameplateShowFriendlyClassColor and global nameplateSize. Generated NamePlateDocumentation exposes a restricted base size and no group filter. UnitDocumentation supplies UnitInParty, UnitInRaid and UnitInSubgroup. [Ellesmere Nameplates](https://github.com/EllesmereGaming/EllesmereUI/blob/main/EllesmereUINameplates/EllesmereUINameplatesFriendly.lua) 10.2.3 uses a separate player renderer and its own party sweep. Sunder checks its optional friendlyPlates registry to avoid duplicate bars and never changes its profile. No external implementation or assets imported.

## Native friendly nameplates — 2026-11-18

The November 23 distance/display extension uses an allowlist of native CVars on the existing Nameplates feature. Assign slider ranges from Blizzard's UI, a defined value domain, or published observations of effective behavior. A CVar default supplies a preset and never establishes a numeric bound. Use `C_CVar.GetCVarInfo` for availability restrictions when exposed and use numeric comparison for readback across different string formatting. Sunder can lease overlapping native CVars while Ellesmere Nameplates is active and yields on a later competing write. See [NAMEPLATES.md](NAMEPLATES.md) for source provenance and native verification scope.

See [NAMEPLATES.md](NAMEPLATES.md) for CVar ownership, native presentation scope, source provenance and dungeon simulation options. Standard CLI includes test_nameplates.py; optional local-source integration executes the actual Blizzard UpdateShowOnlyName method. This is flag propagation with simulated receivers, not full native protected rendering. WoWless/wow-ui-sim were researched but not installed. User-run real dungeon checks remain required.

Validation completed: standard CLI suite and final-source dry-run/deployment suites passed (13 behavior entry points, 8 release tests, migration/workflow checks and Lua/resource checks). Focused nameplate test explicitly passed actual downloaded Blizzard UpdateShowOnlyName flag propagation with simulated dungeon receivers, plus reload-persistent external ownership yielding. Installed Forever files hash-verified; backup 20261118T223834236391Z; account SavedVariables untouched by deployment. Clean/manual-upgrade packages rebuilt at unchanged 0.10.0-alpha.3. No commit, publication or game interaction. User reload and /sunder nameplates enablement, real dungeon health/color/visibility and combat verification remain pending. Optional font overrides and custom markers are not implemented.

## Compact minimized tabs — 2026-11-18

The November layout measured labels and wrapped minimized tabs. The [current single row](WINDOW_MANAGEMENT.md#compact-minimized-room-tabs) retains measured labels and badges. The three-dot menu lists hidden tabs and their unread counts. General’s bubbles report unread messages in hidden rooms. See [current coverage](TESTING.md#room-access-and-party-startup) and the dated records in [context](CONTEXT.md).

Compact-tab validation receipt: final standard/dry-run/deployment suites passed; installed hashes verified, backup `20261118T224547410162Z`; clean/upgrade packages rebuilt. Native visual review remains pending after user reload.

## Resize, tab alignment and minimums — 2026-11-18

The native Combat Log resize regression now resolves anchored shell dimensions without sending a synthetic shell size event. Both real grip callback sets must update viewport width and rail geometry during held movement, retain native readback and reject docked/stale notifications. General/native versus room configured minima are compared in outer-window coordinates. Expanded-list sizing and common room-header calculations replace divergent reserves; people-list mode has no hidden inline-tab allowance. Minimized zero-unread labels must be centered with symmetric insets and no badge placeholder. See WINDOW_MANAGEMENT.md and CONTEXT.md for implementation and validation receipts.

Resize/alignment/minimums receipt: standard/dry-run/deployment suites passed, installed files hash-verified with backup `20261118T225621750851Z`, and both local packages rebuilt. Post-fix native observation is pending; the supplied screenshot records the pre-fix failure.

## Keyboard error regression - 2026-11-18

Transcript keyboard tests run without the retired MouseIsOver global and use frame IsMouseOver. Ordinary gameplay keys propagate without transcript lookup; preserve paging, hidden-view, native fallback and editor focus coverage. Shutdown history saves tolerate unavailable settings without clearing retained history. Local General.log supplied actual repeated keyboard and reload-time history stacks. See CONTEXT.md for automated/deployment receipts; native gameplay verification remains separate.

2026-11-19 alpha.4 release validation: full standard suite and Alpha package preparation passed, including keyboard/shutdown regressions. See CONTEXT.md and RELEASING.md for remote workflow receipts. Native observation remains separate from these automated checks.

Alpha.4 remote validation completed: rehearsal, branch/tag CI and CurseForge upload passed. Both release ZIPs matched tagged source; CurseForge accepted file 9703400. See RELEASING.md for run links and checksum. GitHub remains draft.

## Isolated UI simulator — 2026-11-19

The initial Windows and Linux runs passed three of four named tests. Party Chat tried to use the reserved Combat Log slot. The original failing diagnostics were retained under `.local/wow-ui-sim/runs/20261119T180907459429Z-smoke-dungeon`. Version 0.1.41 on Windows lacks live IPC and its texture preload used substantial CPU even without addons. WSL supported live inspection and screenshots.

The December 20 checks verified refusal of the reserved slot and successful Party construction on an ordinary slot. All eleven named tests passed. Six scenarios added no Lua errors to the Blizzard-only baseline. See [simulator setup](SIMULATOR.md) and [dated validation](CONTEXT.md) for the comparison and remaining client limitations.

## Active resize anchor ownership — 2026-11-19

Ellesmere's normal-mode size notification can reapply a saved CENTER anchor despite ownsPosition. ResizeHandle publishes target.sunderResizeState while held; EllesmereEditMode loadPosition returns that target's live point and applyPosition defers until release. Keep this in the shared path for Whispers, roster rooms, main and detached windows. Do not modify screen clamping to address this integration conflict. The edit-registration regression models the installed callback contract and validates fixed-corner geometry during multiple held ticks, scale changes between cases, reverse dragging, saved edge/center positions and ownership cleanup. This is automated coverage, not native visual verification.

## Chat entry bindings — 2026-11-21

UIManager uses session overrides for the keys assigned to the native Enter and slash actions. The selected destination is independent of the native last-active editor. It is resolved again at activation so a hidden, closed, or read-only conversation releases Enter to General. Explicit room activation uses the native editor and refreshes its channel and recipient after native activation. The slash action stages its prefix in General through the native editor text path.

`test_chat_input.py` drives the actual native activation and selection functions from the regression fixture through mock bindings. Guild/Whispers coverage drives real recipient adapters and checks repeated channel selection, drafts, and native editor isolation. Physical key delivery, headers, and combat behavior still require Forever client observation.

## Guild receiver repair — 2026-11-21

Forever reloads native chat subscriptions on `UPDATE_CHAT_WINDOWS`. Guild repairs an empty mapped slot in place on configuration and schedules a recheck after the native event handlers. The General filter checks the actual event registration and renderer ownership at delivery time so General keeps receiving if the room is unavailable. The Guild regression models persisted groups, event registrations and per-frame delivery separately.

## Message search — 2026-11-21

`MessageSearch.lua` indexes existing live and saved matches in work batches of 200. It assembles deterministic chronological pages from a heap and reuses the index while paging. `MessageSearchView.lua` owns one lazy Sunder surface and 30 reusable result rows. Asynchronous work and renderer state are canceled on close, query or scope changes. Search reads protected or recycled sources through identity and access checks. The copy action uses the existing text-selection window. `MessageContext` resolves the exact occurrence in the original source and limits the read-only view to two neighbors on each side in the same conversation. Preserve the current results and offset while viewing context.

`test_message_search.py` covers batching, matching, chronological ordering, mirrored history, protected values, recycled slots and query cancellation. Archive regressions drive real search view callbacks through scope switching, paging, highlighting and copy.

## Whispers presence — 2026-11-23

The incoming Battle.net rendering path caches the character observed at receipt against the native line and account IDs. The conversation header uses current presence independently. Character and Battle.net friend snapshots feed the flat people list. Presence changes update name brightness without rearranging rows. Shared renderer text, links, saved message contents and recipients keep their original identity. `test_chat_spacing097.py` covers presence changes, selected-name dimming, stable row geometry and explicit reveal. The reply fixture covers receipt-time labels and fallback.

## Bulk window commands — 2026-11-23

WindowManager owns the shared combat queue, open-detached eligibility and bulk sizing. Minimap and Chat → Windows settings call the same operations. The two commands exercise real room adapters in the Guild/Party regression fixtures, including tab restore, deferred Party opening, Enter ownership, active and saved geometry, native header conversion, position locks, minimums and exclusion of unused slots. Native anchor behavior and menu presentation still require a Forever reload and observation.

## Settings schema validation — 2026-11-23

The Sunder dialog validates the entire options tree on open. A malformed field on an unrelated page can prevent every page from rendering. The settings regression now registers the assembled tree, including Nameplates, with the bundled AceConfigRegistry and requests it through the dialog validation path. The Nameplates regression also evaluates the Friendly display size readout after tab assembly.

</details>

## Guild recall while closed

The Guild room receives native-formatted chat while its native frame is allocated. When no room frame is allocated, its existing CHAT_MSG_GUILD listener appends readable messages to the same bounded recall store. It leaves the native chat routing alone and skips inaccessible text. The full conversation journal is independent.

## Transcript mouse input

The native replacement disables input on Blizzard's full-frame click-anywhere button alongside stock scrolling controls. Native chat style and last-active editor changes may show the child again, so parent alpha or a one-time Hide cannot retire its input. The visible Sunder viewport continues to handle Enter selection. Native hit testing still requires an in-game check.

## Shared WindowManager frame style

WindowManager resolves the style and draws the original bronze line work on the existing common surface panel. Its passive decoration follows editor extents, resize, and clipped room transitions through the same anchors. The paint cache includes the resolved style. The optional adapter checks Ellesmere's `RenderedLook()` off the render path. For a mixed or unavailable aggregate, it reads the damage meter and minimap's rendered style through the options API when loaded, or their guarded session getters before then. Refreshes coalesce after world entry and relevant addon loading.

The bronze surface uses one original 16 × 16 alpha mask with six-pixel native texture slices. The mask follows the outer surface bounds and clips the header, body, separator, sidebar, and lazily created fade layers to the rim. Fixed slices keep the corners the same size during expansion, collapse, and resize. Returning to the neutral frame detaches the mask. Content geometry, header gap, opacity, and input ownership stay on their existing paths.

Forever has reusable Blizzard NineSlice layouts rather than a single frame that restyles every addon. Ellesmere resolves a global look and each module picks artwork and insets for its own surface. Its Forever damage meter has a slim textured trim, while its square minimap uses a deeper bronze rim. Sunder's preset uses the small-corner proportions of the former and a warm palette shared across its own chat shells. [Blizzard NineSlice layouts](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/Mainline/NineSliceLayouts.lua) [Ellesmere damage meter](https://github.com/EllesmereGaming/EllesmereUI/blob/main/EllesmereUIDamageMeters/EUI_DamageMeters_Style.lua)

## Shared 28-unit title and shaded seam

The reference Damage Done places a 22-unit control band and 6-unit rail inside the bronze rim. Sunder centers its controls within the fixed 28-unit outer title and seats the native quest header atlas three units below the rim. One masked body-colored backing meets the content at the lower title boundary and shows through the translucent rail. Custom-colored, neutral, or atlas-unavailable titles use the shared separator and shadow. Body and title artwork retain their own opacity. Keep separate conversation tab and content spacing controls.

WindowManager paints original 12-unit title glyphs with 24-unit targets and one unit of separation. Keep both frame styles free of button boxes. Use an ivory or bronze tint at rest, local hover tint, a press offset and persistent selection. Generate the masks with `tools/build_action_states.py`. Layout and overflow share capability callbacks. Body actions and row toggles retain their own shared presentation. [Ellesmere damage meter style](https://github.com/EllesmereGaming/EllesmereUI/blob/main/EllesmereUIDamageMeters/EUI_DamageMeters_Style.lua)

## Chat updates

- `RoomAccess.lua` reuses prepared tabs only for an explicit `frameWidth` update with unchanged parent, title size, font revision, profile and character. Refit the row each time. Rebuild on arrivals, reads, room changes and unknown causes.
- Moving off a Whispers or practice favorite star refreshes just the action. Keep list updates for actual favorite, membership and message changes. Bind hover details to the current identity of a reused row.
- `FirstNewReceipt` tracks arrivals during readback independently of the displayed count. `JumpToFirstNew` checks the pressed message again before marking the divider. Never substitute a row at an old offset.
- `TextProcessing` formats plain web addresses for display and validates the link again on click. `ChatCopy:ShowWebAddress` selects text for manual copying. Keep saved messages, native links, formatting and editor drafts intact.

## Title movement and unread counts

Title text and the empty header are direct movement targets. In room headers the icon and visible count share one click target. A zero takes no title space. Keep the Unread filter total visible even at zero. General moves the visible native root from its title while secondary tabs keep native tab drag. The count sits between the existing icon and name, measures its displayed text up to `99+`, and uses the title row height for its click target. WindowManager keeps positive digits at full opacity. On a new unread arrival the light rises from 0.15 to 0.75 in 0.35 seconds, then returns in 0.55. It rises to 0.60 in 0.40 seconds and settles in 0.70. Bursts share one cycle. Hide, identity change, read or a motion change cancels it. See [arrival and reading feedback](INTERFACE_REVIEW.md#arrival-and-reading-feedback). Check narrow inline tabs as the count grows and shrinks, plus title movement and count clicks in the live client.

## Empty system messages

WoW Forever can send an empty system event. The replacement renderer skips empty, whitespace-only, and color-formatting-only payloads before creating live or backfilled rows, so the timestamp formatter sees no placeholder. This leaves native receipt indexing, saved logs, native Combat Log, accessible links and images, and restricted text on their existing paths. The ingress fixture checks both queues and preserves payloads with an explicit black RGB value.
