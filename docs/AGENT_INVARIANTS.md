# Sunder module invariants

This is the required continuation of [the project instructions](../AGENTS.md). Read it for addon development, review, testing and release work. Keep new module rules next to their owner. Use [the context log](CONTEXT.md) for dated results.

## Settings and localization

Sunder owns one settings window. Ellesmere Quick access opens Home and exposes no per-option search entries. Route Edit UI element links through the registered `preSelectFn` to the matching Sunder page. Preserve Edit UI mover ownership and independent optional skin and font support.

`Localization.lua` owns exact phrase lookup and argument formatting. Keep all shipped catalogs in sync. Keep translated pages addressable through stable Sunder settings paths. Translate complete messages before substituting names or other user data. Keep saved identifiers, shortcut syntax, user choices and font paths intact. Expose the full label when an unusually long menu choice must be clipped.

## Guild reading and unread feedback

Use the Guild caption's open book for Guild info. Retain the castle icon on the Guild tab. The guild name follows title typography. The message of the day follows chat and takes at most two lines above a bronze rule. More opens the full announcement. The green count covers the entire current roster and its tooltip shows both Online and Offline.

Overview and Members share the full available body and hide the chat roster. Keep drafts, scroll positions, window geometry and roster widths intact. Retain the directory search, filters and clicked row offset when returning from a card. Check the live guild and member index before actions. Use public notes only when enabled. Search can reuse the roster order until its inputs change. A guild change must retire the old transcript, queued replay, member data and drawer state before rebinding.

Only a visible conversation can acknowledge incoming Guild messages. While chat is covered, count arrivals and keep a reference to the first retained incoming line in the renderer. Use the event line in the Guild payload for sender identity. History IDs repeat. Restore scrollback or latest as appropriate and keep First new reachable. Guild text is plain text. Only validated visible addresses can open the copy field.

WindowManager owns synchronized title and badge animation. Keep numbers opaque. Normal motion loops on visible unread tabs and room titles only, including the Whispers Unread tab. The bubbles light only their overflow count. Stop on read, hide, disable, transfer or reuse. Leave steady gold in Reduced and Off. Keep other arrival cues finite. Do not create idle Lua animation work.

## Shared person-list contract

The main Whispers people list stays flat within each filter. Whispers dims offline and unconfirmed names through WindowManager, including selected rows. Presence is session-only and event-driven. A confirmed outgoing whisper selects and reveals its owning conversation after native placement without opening its editor.
Whispers and Guild use WindowManager:LayoutPersonRow for name/detail geometry, separators, selected/unread accents and right-side favorite/pin actions. The edge marks only the selected person. Unread rows keep their badge and subtle fill. Feature adapters supply identity, state and callbacks; selection/style refresh must not restore legacy tab anchors on list rows. Sort by pinned favorites, favorites, pinned, then the normal stable ordering within the list. Filled icons indicate active state; unselected rows retain usable actions. Guild pins remain current-guild/per-character scoped; favorites are shared per character across all real contact views.

Person-list separator spacing must be judged against visible glyphs, not just FontString bounds. Keep the list viewport above the rim using WindowManager:PeopleListBottomInset. Count the bottom inset once and preserve access to the final row. Keep row stride shared and retain the optical text offset on selection.

Item Protection must expose the established strict lock feature without experimental modes or developer test controls in normal settings. The disposal-preview module/UI were removed at user request. Research does not authorize exposing a test workflow in the product. Keep regressions in the harness; never weaken existing protection based on mock cursor behavior.

Full-width people-filter buttons fill their row height; active underlines share its bottom baseline. Clear hover/pressed state on hide. Transcript fades start below filter/tool rows so the row backing is uniform across columns.

Keep one explicit divider at the bottom of the header backing. Exclude the lower stripe from the bronze artwork. WindowManager aligns the selected title and divider to that edge with a one-screen-pixel minimum and keeps the highlight above it. The native scrolling viewport covers the full title bar while the tab buttons retain their compact height.

## Reusable roster rooms and Party Chat

UIManager owns explicit, session-only Enter selection separately from Blizzard's last-active editor. Live Whispers use the selected conversation's native kind and recipient, Guild uses Guild, and Party uses the active Party, Raid or Instance channel. The stock slash-entry key and Enter without an available selection use General. Keep the player's saved key bindings, native chat functions, drafts, reply shortcuts and unrelated text focus intact. Refresh session overrides on binding changes and defer protected changes during combat. Restored windows, automatic visual selection and incoming messages do not claim Enter.

RosterRoom.lua owns the shared Guild/Party shell, member-list/transcript layout, native-slot recovery/state restore and bounded recall. End the caption at its last line. The transcript supplies the gap below it through the shared body inset. WindowManager owns the controller registry; UIManager, native message saves, favorites and Ellesmere resolve it. Future room types extend descriptors/controllers rather than copying shell code. Guild-specific roster/info behavior stays in its feature adapter.

PartyChat.lua keeps the shell hidden at solo startup. Restore remembered grouped visibility independently of transcript identity and native slot recovery, including a saved Close. Actual join or formation honors manual-only and saved tab or collapse state. Never turn an ordinary roster change into a join. Do not transfer an old Open across a manual-only join. A delayed event or combat recovery cannot undo Close. Automatic opening preserves minimized state and full-size geometry; it must not expand the room or claim editor focus. One room follows party/raid/instance channel changes. No input focus on automatic restore/join or incoming messages. Solo/ended sessions are read-only; a different group clears the transcript/draft. Recall is character-local, 200 lines/512 KiB, and only resumed for a matching roster fingerprint; partial startup data must not destroy saved recall. Combat defers native editor/geometry mutations. Event-driven roster/status work is bounded to 40 members; no idle per-frame driver. Shared favorites apply here too, while group pins are separate. Do not add automated group-management actions or test controls.

## Whitelist group actions

GroupAccess can approve a native invite suggestion only under the separate, default-off `acceptSuggestions` grant for the recommending character. Check the current party member's full identity and GUID independently of the invitee. Recheck the active popup and invitation ID before responding once. Leave ordinary join requests, Quick Join, combat and disruptive warnings to Blizzard. Never send a second invite by name.

GroupAccess owns reset commands independently of Party Chat. Address the verified requester by full name in party chat. The single acknowledgement includes any leadership requirement and advisory wait estimate before logout. Never prompt the requester to log out. Return results and cancellations only when the requester is online. Recheck membership, permission and identity across reconnects. A waiting cancellation is session-only, releases the reset slot and cannot execute the reset. Never send a whisper or print an extra local cancellation.

## Hard transcript geometry contract

Incoming Battle.net whisper labels may use the WoW character observed at receipt. Preserve the native Battle.net hyperlink, account recipient and saved message. Fall back to the native label when the receipt observation is unavailable; current presence must never be used to guess a historical sender.

Battle.net character-name resolution must check the friend's game sessions when primary account presence is the desktop app and use a matching receipt GUID when multiple WoW sessions exist. Use a verified character name (including surname when available) directly in the people list; reserve the BN prefix for unidentified account labels. Persist receipt observations separately from native text, retain them through renderer rebuild and archive replay, and handle opaque native account-name tokens in the sender link. Keep reply transport and full BattleTag archive identity independent of presentation.

Battle.net whisper editors and reopened native panes use the current native account target. Resolve saved full BattleTags against current friends and verify that any converted name token resolves to the same account ID. Keep session tokens and numeric IDs out of saved recipient identities.

Every production MessageLine and message pool must receive an explicit renderer owner at creation. Rows read width/scrollbar clearance only from that owner; never infer an ancestor depth or silently fall back to General's configured width. Ownerless creation must fail immediately. Both visible and detached measurement FontStrings must use the same wrapping/non-space wrapping/unlimited-lines policy. A new room or transcript geometry change must run an integration regression through the actual InitializeScrollFrame -> viewport -> slider -> row pool hierarchy, including narrow widths, multi-line height, pooled reuse and missing-owner rejection. Scalar width checks using a simplified parent tree are insufficient. Record native visual wrapping separately from mocked coverage.

Measure transcript date labels on a detached FontString. Restricted row anchors can make the visible label's width secret even when its text is public. If measurement is inaccessible, use the renderer's bounded label width.

Whole-window opacity is shared WindowManager presentation. Combat defaults to 5%, normal to 100%, and per-window idle dimming to 35% and enabled. Combat Log is exempt in the main dock and detached. Hover and the owning editor can restore normal opacity during combat. Outside combat, accepted live text wakes only its presentation window until an explicit click, scroll, or typing interaction there. Passive hover, replay, unread acknowledgement, and opacity changes have independent ownership. Keep background transparency, native input, recipients, saved history, and read rules independent of dimming. Keep opacity controls reachable through stable Sunder settings paths.

Feature status changes refresh only the active settings page. Keep key and position drafts intact while live labels update. Revalidate the current profile and affected data on confirmed replacement, reset, revocation and saved world overrides. Invalidate accepted imports immediately when the draft changes or the profile switches. Never decode a profile on every keystroke. Exposing setup controls must not trigger a scan, equip gear, change item locks or grant permissions.

Chat settings share one registry and section disclosure owner. Expanding a section never changes stored values. Disabled or unavailable legacy choices keep their saved settings. Keep live preview samples local and bind their displayed font size as well as the geometry. `Core:ChatDuration` governs chat movement and fades. Reduced motion skips movement and pulses and caps fades at 100 ms. Off finishes transitions immediately. Neither overwrites the normal timings, editor cleanup or idle delays.

Skip accessible blank chat payloads before the replacement renderer queues live or retained rows. A blank native system message must not become a timestamp or unread increment. Keep native receipt alignment, nonempty markup, and restricted payloads intact.

A favorite is a contact, not proof of conversation history. Contact-only favorites appear in Favorites, not All; first real messages promote the conversation into All. Selecting a contact with no messages shows a meaningful empty state. Favoriting never creates a native conversation. Party search is a roster capability enabled for raids only; hiding it removes its reserved space and clears its query.

- Party/Raid duplicate suppression is a side-effect-free per-frame filter while its room is open, including minimized; never rewrite General subscriptions. Player Inspect actions share WindowManager eligibility/identity checks. Closed/read-only rooms release Enter through UIManager without moving drafts. Guild and Party dim confirmed-offline members. Whispers also dims unconfirmed presence.

- WindowManager owns the name divider and PeopleSidebarWidth for Whispers, custom groups, Guild and Party. Keep the automatic 130-unit base, font adjustment and shared 220-unit conversation reserve. Save only the chosen width in the owning window on release. Double-click removes the override. Shrinking the window never changes the preference. Keep the drag target clear of the scrollbar and inactive in compact, hidden or alternate layouts. Center the cue on the scaled pointer during hover and drag. Clear tracking on leave without a drag, release, cancellation or hide. Reflow preserves readback and reuses the visible contact pool without rescanning history.

- All-window timestamps default on with one shared master off switch; versioned upgrades must never re-enable a later explicit off choice. All-window timestamps are formatted by the shared TextProcessing processor from original receipt times, never embedded into saved text. Preserve opt-out/per-window preferences when global scope is off. Selected favorite/pin actions use filled icons without selected background plates; use the shared action styling and filled favorite toaster badge.

- TextProcessing owns compact chat labels. Raid Chat keeps one [Party] marker for party and party-leader messages. General suppresses only group traffic the open room accepts. Dedicated rooms omit redundant channel tags, incoming Whispers use Name:, outgoing Whispers retain dim styling without To labels. Match localized native prefixes and metadata, preserve original history/link payloads and keep General channel context.

- Binding a room or converting between Party and Raid invalidates cached transcript labels once through RosterRoom, preserving readback. Repeated resize/layout must not reformat all retained rows.

- Native history adapters must preserve message type/access/line metadata alongside RGB and receipt time. Test the actual PushBack/backfill adapter. Retained lines may have plain native channel/name prefixes without player hyperlinks; formatting must cover those while preserving bodies and General context.

- Empty room states must have one explanatory owner: remove duplicate wording without removing established panes or transcript history; retain read-only history distinctly, and avoid enlarging small action artwork into hero illustrations. Shared room descriptors own roster/caption availability; shared action capabilities disable unavailable controls.

- Party/Raid native subscriptions must include ordinary and leader categories, and repair existing saved windows. Archive previous group logs before resetting live sessions; never use the live receiving frame as an archive viewer. Read-only transcripts use the shared MessageLine renderer with explicit ownership, wrapping, timestamps and native links. Disabling recording must preserve existing archives. Keep per-character archive limits documented and tested.

## Release channel

- Release channel must be explicit and agree with the version suffix: alpha.N -> Alpha, beta.N/rc.N -> Beta, bare version -> Release. Reject mismatches/unknown suffixes before upload. GitHub draft/prerelease status does not set the CurseForge file type. Preserve published tags and check for an existing file before retrying an uncertain upload.

## Combat Log, practice and shared window geometry

- Supported native Combat Log uses NativeCombatLog.lua inside the shared shell. Keep ChatFrame2's native history, paging, filter lifecycle and one scroll offset; do not acquire a replacement MessageLine pool or add a second paging bridge. Its visual container must preserve native hyperlink dispatch after hosting. Never reparent ChatFrame2 into the detached shell anchored to it. Ordinary conversation renderers remain separate content adapters under the same WindowManager policies.

- A native content renderer is not permission to enable its whole-frame mouse receiver beneath shared controls. Combat Log's native geometry owner keeps click/motion/wheel input disabled; its clipped viewport owns content input and WindowManager owns chrome. Reassert this on refresh. Test input ownership as well as callback behavior: a passing drag callback does not prove the physical grip receives hover/clicks. User confirmed the native input retirement fixed Combat Log resizing on 2026-11-18.

- Renderer reflow owns readback preservation. Keep the current message and offset through layout, including unread state. An adapter must never jump to the latest message and reconstruct readback afterward. A detached size notification may update only the renderer currently bound to its container.

- In-game practice uses private session owners for samples, input, geometry and history. Keep them outside native chat registration and saved stores. New practice scenarios share their timeline with the regression harness and must leave the live editor, rooms and real data intact, including real events received during playback.

Known character names use shared WindowManager person-class formatting in transcripts, rosters, archive previews, cards, pickers and tooltips. Persist observed class tokens with archived members/senders; resolve colors at display time and keep unknown classes neutral. Never infer class from message bodies or rewrite stored original text. PartyHistory records complete-roster observations keyed by GUID (name fallback), batches membership changes, preserves historical names, and treats recording gaps as new baselines rather than fabricated join/leave times.

WindowManager owns the shared 28-unit title bar, MinimumWindowSize/ClampWindowSize (shared windowMinWidth/windowMinHeight), and the expanded-roster height metric. Native surfaces, renderers, Combat Log filters, and room adapters use the same title geometry and no separate header gap. Keep the shaded separator at the lower edge of the title and the 12-unit action artwork centered within the existing chat targets. Normal grips, edit overlays, Ellesmere size callbacks and restore/layout paths use shared minimums; title/content requirements can increase them, while collapsed/animating title bars remain exempt. Archive/dashboard overlays must not repaint a solid body over ApplySurface. RoomSurfaceLayout supplies alternate-view sidebar/toolbar geometry so later style refreshes cannot restore the wrong fade bounds.

Use one reversible header chevron for the chosen collapse edge. WindowManager keeps the menu and engaged lock visible, moves lower priority actions into that menu at narrow widths and rechecks action ownership, combat and lock on activation. Keep a 24-unit target and a gap even at large text sizes. Keep the same arrangement commands in practice and sample windows, guard them by current session, and isolate live matching and geometry. Native tabs retain their own filters, modified clicks and dragging. Only eligible native windows can close through the shared header.

WindowManager owns normal expanded size, placement and matching through WindowSizing, WindowPosition and WindowMatching. Read the visible size or the stored restore rectangle, include native header offsets, apply each destination's minimum independently and keep axes separate. Sunder and Ellesmere must never compete to write an axis. Locks pause following, unlinking preserves dimensions, and deferred operations revalidate profile and window identities. Show all uses normal presenters without claiming Enter or exposing unused slots.

WindowManager owns room selection in `RoomAccess.lua`. A dim closed shortcut and a minimized tab both select the room in the main window. Read saved groups without creating shells and revalidate their identity on click, even after ID and host reuse. Only tabbed rooms enter the live registry. Keep the selected host registered with tabMinimized and inMain true and minimized false. Reuse its hub, renderer and editor under one main surface. Preserve Blizzard’s native selection. Switching away parks the room. Offer a tab for Whispers or a custom group only when selected or populated. Main Whispers also counts retained conversations visible in All. Keep menu access to empty rooms, Guild by membership and Party even when solo. If combat prevents switching to the recipient’s room, keep a new reply in its native editor without scheduling a later switch. **Pop out room** restores the floating shell and its geometry. Keep `dockedPeoplePaneWidth` independent of `peoplePaneWidth`.

Preserve per-character tab state independently of directional collapse, simulations and native docking. Automatic Show paths must not resurrect tabbed shells. Accept title drops only on release over the visible dock. Preserve the original floating anchor. Whispers notifications clear the main window above or below. Keep the bubbles independent of native scrolling, selection and title gestures. Click for the next reachable unread room, falling back to the room list. Right-click always opens the list. Preserve readback and drafts. For a room without a receiver, only retained incoming Guild history with recall enabled permits cycling.

Native presentation replacement must retire the stock scrollbar child click/motion/wheel targets explicitly; parent alpha or EnableMouse(false) is insufficient. Bridge native page commands into shared transcript paging, remove hooks on pooled release, and preserve native Combat Log filters and focused text input.

## Fishing and equipment sets

Fishing.lua owns session-only Fishing Mode and its dedicated temporary override frame/secure spell button. Never change permanent keybindings. Combat release must use the installed secure state driver; ordinary combat event code cannot mutate protected overrides. Pole detection uses numeric item subclass rather than gear names; user macros/equipment sets own gear selection. Fishing auto-loot requires the native IsFishingLoot flag and active mode, never guessed loot identity or confirmation automation. Refuse activation while Better Fishing is loaded. User performs game input and reloads; do not take control of WoW unless explicitly reauthorized.

FishingMacro.lua manages the macro named Sunder Fish by name, per explicit user preference. Update it in place even if edited; prefer a character copy, otherwise reuse an account copy, and create a character macro if absent. Do not require a stored body match or block on an existing named macro. Preserve unrelated macro names. Store user-selected equipment-set IDs per character, resolve current names and validate the two roles; emit native /equipset commands and update the next destination only after the running macro finishes, out of combat. Events never equip items. Macro action-bar keys and the temporary cast/retrieve key are separate.

Fishing set selection survives renames by ID. Missing/deleted/invalid selections must retire the managed named macro to a harmless setup action, never leave stale swap commands. Do not create/modify equipment sets automatically or reintroduce individual gear capture; guide users through the native Equipment Manager.

The generated Fishing macro icon and tooltip describe the next destination set’s actual main-hand item, resolved from current set contents. Keep /equipset as the gear action; tooltip item IDs must not become hard-coded equipment commands. Icon updates obey the existing ownership and out-of-combat refresh policy.

## Typography and nameplates

Fonts.lua resolves the optional Ellesmere global font independently of the skin, then the saved Sunder role, shared base and native fallback. Titles and member lists follow the effective message font and size by default. Explicit face and size choices for either role take precedence independently, including with Ellesmere. WindowManager bounds titles at 8–18 and names at 8–32. Refresh displayed labels, counters, measured widths, row heights and the shared preview together. Resolve at display time without overwriting preferences; retain role sizes/outlines and native non-Roman family members, including the family's own GetFont face. Scope menu/settings/tooltip styling to Sunder; restore shared tooltip state and respect native pools. Native bubbles use bounded event/show work, skip restricted/instance frames, preserve visibility CVars and restore only owned fonts. Ellesmere custom bubbles remain their renderer's responsibility; Sunder controls may explicitly edit its existing active-profile font/size/outline through capability-checked APIs, never maintain competing settings or repaint that renderer. See docs/TYPOGRAPHY.md.

Nameplates.lua owns optional native friendly-nameplate preferences through capability-checked CVars. Preserve original/applied values across reloads; yield to external changes, restore only owned values, and defer mutations in combat. Filter Sunder health bars only on public friendly player bases, including in instances. Keep native names where access is restricted. Never hook forbidden frames or broaden a group filter to native bars for everyone. Retire recycled tokens and stop health events when inactive. Global size affects enemies too and must be explicit. Source-based simulations do not establish native dungeon behavior.

## Navigation, resizing and search

Use WindowManager to resolve floating titles and all live room tab icons. Update the visible Home shortcut and caption using the same room mode when Party converts to Raid or back. Keep other controls and drafts in place. Measure each background tab with its icon, label and unread count together. Honor the title icon setting. Only drop the selected icon when the scrolling viewport cannot fit the whole tab. A confirmed dock width change may reuse prepared data, but must refit the row. Rebuild on data, identity, title font or unknown changes. Pointer feedback on a favorite must not reflow the list.

First new follows the earliest retained live receipt for the current period of reading back. Preserve the target while queued batches drain and cancel stale clicks or evictions. Keep both reading actions and the resize grip unobstructed. Search context validates the original result and isolates the conversation before reading bounded neighbors. Treat away and busy replies as private and show only the match when a mixed source lacks a reliable conversation key. Preserve click-to-copy and the caller's results page without reopening a recipient.

Web links are display-only markup over accessible plain chat. Keep transcripts, native links, protected values and drafts intact. Only a verified click may focus the selected-address popup. Never launch an arbitrary URL or write the clipboard. Item Protection review reads saved copy status and never owns a lock.

WindowManager owns unread text and glow. Keep digits fully opaque. Preserve the Unread filter zero and hide other zero counts. Clear animation and identity on read or reuse. Give sample and live filters distinct identities, even at equal counts. Only a live arrival may trigger a finite arrival cue on the visible owner. Refresh, replay, selection and transfer must never trigger that cue. Visible unread titles and counts follow the shared loop and motion preferences described above.

Match Whispers filter labels, their counts and horizontal conversation tabs to the title role. Match people rows to the member role. Rebind all button state fonts whenever a pooled control changes role. Preserve custom room settings. Use one headerless WindowManager surface and the message font for one or two lines per notification. Measure whole rows and the pager before placing the stack.

Only decorate a Battle.net notification with a character favorite when the receipt identifies that character and agrees with the verified account. Forever's AddMessage history identifiers can repeat. Check the event line and account against the sender link. Never infer a favorite from a display label, a first-name expansion or later presence. Keep the character key and account ID session-only. Preserve independent saved favorites, read state, history and replies.

Count only accepted live arrivals while reading older messages. Jump to latest clears the count. Keep clipping separate from input and leave space for pinned days during paging. Notification jumps belong to the newest click and its exact message. Never match repeated text alone. Cancel stale presses on recycled notification rows and prevent old cues from following a new recipient.

Selected rooms, minimized tabs and dim shortcuts share the native title row, centerline and font in every button state. Keep one selection line on the active title. Reserve the selected room even when the row scrolls. Fit remaining rooms in priority order, unread first, then other minimized rooms, then closed shortcuts. Use gray text alone for closed shortcuts, including a distinct hover. Omit them when live rooms overflow. Preserve visible order, the drag gap and right-side controls. Keep full titles and Guild online context in tooltips. Count only hidden minimized unread messages on the bubbles. A change of visible owner stops the old pulse even at equal totals. Refit on title, count and geometry changes. Preserve independent person-list metrics.

Detached resizing must synchronously notify UIManager:RefreshDetachedLayoutSize using the native size owner; do not rely only on anchored-shell OnSizeChanged delivery. Keep native and shell notifications guarded to the currently bound renderer. Validate held viewport/rail geometry without synthesizing a shell event. Shared RoomHeaderMinimumWidth measures room chrome; Whispers people-list mode must not reserve hidden inline tabs/navigation. Zero-unread minimized labels center with symmetric insets; badges reserve space only when visible.

Transcript keyboard routing uses frame IsMouseOver, never the retired MouseIsOver global. Ignore unrelated gameplay keys before resolving transcripts; test with the global absent. Room shutdown history saves tolerate unavailable profile settings without clearing retained history.

Message search uses the shared Sunder surface, movement, resize and scroll controls. Keep the semantic magnifier discoverable in native and room headers, including Whispers people-list mode. Search live and saved data read-only in bounded batches, cancel stale queries, retain distinct/repeated messages, and show every match through bounded pages. A recycled native Whisper slot must never become the recipient or source of an existing search.

## Isolated simulator

Simulator workflow: use tools/simulator.py and docs/SIMULATOR.md. Keep exclusive repository addon roots, no real SavedVariables imports and fresh private session WTF paths. Simulator scenarios are tests/simulator only, never shipped. Preserve raw baseline errors and fail additional errors; no-addons baseline is required to distinguish simulator gaps. Do not change production behavior just to satisfy a simulator mismatch. Simulator interaction is authorized separately from real WoW control; identify the window explicitly.

Prefer the documented WSL Forever runtime for live simulator IPC. Named integration cases use upstream run-tests through the launcher, staged into a disposable addon copy; never add test files to the shipped addon. Named assertion results and global Lua-error baseline comparisons are separate evidence. Preserve failing compatibility tests and do not infer native or performance correctness from reported FPS or simulator passes.

## Grip ownership

During shared grip resizing, the live TOPLEFT anchor belongs to ResizeHandle until finish; optional Ellesmere callbacks must not replay the stale saved CENTER anchor on OnSizeChanged. Keep active resize ownership session-only, clear it on release/hide/cancellation, and preserve the established screen-clamping policy. Test held geometry through the integration callback, not dimensions alone.

## Auctions

Auctions is a WoW Forever faction-house module, enabled by default. Scan complete commodity ladders through paced native queries while the watchlist and house are open. Retire reads when either closes and yield to native auction transactions. Keep execution in the player's native Buy and Sell confirmations. Preparing a sale must preserve existing drafts and duration preferences. Observe native transaction confirmations and verified mailbox collection without performing them. Keep asking prices, paper supply checks and confirmed personal receipts distinct, and leave unidentified or ambiguous outcomes for review. Never infer a sale from a disappearing listing. Store copper amounts and scoped history, bound all saved lists, and use completed comparable trials to increase suggested quantities.

Auctions shows ranked scan results directly. Show current price tiers and saved baseline progress on the first scan. Relist projections require prior usable observations. A vendor deal requires the known NPC sale value to exceed the executable cost at the recommended quantity, and its trade log exit stays separate from auction listings and sell-through learning.

## Window sizing and surfaces

Bulk geometry copies one or both dimensions from the actual source window. Preserve the requested dimensions during combat deferral, the source window, and each destination's visibility and position. Enforce shared baselines and genuine, compact content minimums per destination. Native detached height includes its header. Only user-created Whispers groups can be deleted. Rehome their archives, drafts, routes and live conversations to Whispers and retire the group shell and settings.

Changing room content constraints must refresh dependent links and the inspector at the end of the action. Keep settings, menu and title actions on the same room controller. Recycled slots and groups reject stale controls. A no-op field commit preserves maximize and drag state. Changing a future collapse preference must never trigger a transition, clear unread messages or interrupt the current direction. Refresh open position fields after saving a drag.

Shared frame styles belong to WindowManager:ApplySurface. The optional Ellesmere adapter reads its rendered-look capability and checks the visible damage meter and minimap style getters in mixed setups. Built-in and custom chat windows share the same passive trim, with the existing color, opacity, gap, clipping, and input ownership preserved.

A chamfered rim must shape the shared backing, including lazy gradient segments, with its own geometry. Use fixed native texture slices so the cut stays stable through resize, collapse and editor overflow. The decoration must remain passive.

## Stun Meters

Stun Meters displays client-classified harmful crowd control across classes on the current target and optional focus. Enemy-only tracking is an explicit preference. Native aura containers own protected display values. The catalog supplies known rank filters and readable fallback metadata. Track the applied expiration, including actual diminishing returns, without constructing an unseen DR tier, immunity result or theoretical timer. Keep preview samples and live auras session-only, and save only profile preferences and placement. Display and move controls never cast, target or bind combat actions.

Instantiate live custom aura widgets as `AuraContainer`. The simulator also accepts `ManagedAuraContainer`, which masked a live constructor failure. Establish renderable geometry and configure groups before binding the unit. Enable the native subscription after the display is visible.

Stun Meters uses one row layout across preview and live displays. Attach passive drain highlights to the native status-bar fill during construction, and delegate protected countdown formatting to the duration text binding. Preserve a stock binding fallback and keep protected bar values out of Lua updates.

Stun Meters nameplate overlays attach only to public, attackable nameplate bases through ordinary unit events. Never mutate native nameplate frames or CVars. Reuse bounded passive holders, retire a removed unit before reuse, and compare public plate references for target and focus routing where available. Preview holders are synthetic and never register as live nameplates. Aura refreshes and early breaks belong to the native unit aura update path.
