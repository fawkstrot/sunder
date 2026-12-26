# Shared window management

## Tab spacing

Window titles keep their reading size as you narrow the dock. Sunder first tightens the margins between tabs, then moves whole tabs into **More**. The number beside the dots tells you how many tabs are hidden. The bubbles on General have their own click area and can show the unread total for hidden rooms. General’s own unread count follows its name. Growing from one digit to two after resizing makes room before the next tab. If you switch conversations while holding Search, release and click again to search the new conversation.

Detached windows reserve space for actions before fitting a long title. Hover over a shortened name to see the original when tab tooltips are enabled. Widen the window to show the full name again. An unread Whisper keeps its gold cue on the visible name at either width.

## Room reply fields

Select a conversation, Guild’s **Chat** tab or the live group transcript. Press Enter to start typing with WoW’s cursor. Whispers, Guild, Party, Raid and instance chat leave out the destination when the room makes it clear. A whisper name returns if you filter it out, scroll past it or see another name with an indistinguishable abbreviation. A narrow field can keep the start and end of a character name. Widen the window to check the full address. The top input position sits below the room controls and above the transcript or pinned offer.

Press **/** to start a command in General. If General already holds a draft, Sunder resumes it first. You can also type a channel command in an open field. Outside combat, add a space after the command to switch to the matching room.

| Command | Where you type |
| --- | --- |
| `/g` or `/guild` | **Chat** in the enabled Guild room, including from Overview or Members. |
| `/party` or `/p` | Your group's live room. In Raid the Party label means only your subgroup will receive the message. |
| `/raid` | Raid Chat for the whole raid. |
| `/w` and a full character name | Whispers once WoW resolves the recipient. A partial name stays in the field. |
| `/say`, `/yell` or a joined channel such as `/2` | General with the destination visible. |

A window switch can stop if the room is unavailable, another field takes focus or an existing draft would be overwritten. Combat blocks automatic switching. Check the active destination before sending. WoW handles sending. Sunder never resends a message.

Select **Trade** and press Enter to [post to regular Trade](TRADE.md#post-to-trade). The field sits below the offers and shows WoW’s channel name and number. The magnifier opens search. Click an offer outside combat to [reply privately in Whispers](TRADE.md#reply-to-an-offer). The pin stays separate from the text you send.

## Selection and hover

A short vertical accent identifies the selected person. Unread rows keep their count and lighter tint. Hover and press change the emphasis without resizing the target. Moving off a control or hiding the window clears its pressed state and dismisses its tooltip.

In chat, Guild announcements and Trade details, a soft highlight sits behind the link when WoW provides its position. It works with hover tooltips off. Web links select the address for copying. WoW links keep their native actions.

## Resize a people list

In Whispers, a custom Whispers group, Guild or Party/Raid, expand the people list and unlock the window. Outside combat, hover over the thin line between names and messages. The line lights up and two small arrows follow your pointer. Drag left or right and release to save the width.

Each room has separate widths for the main window and its floating window. The main window uses the floating width until you drag the divider there. Double-click the divider in the main window to follow the floating width again. Double-click it in the floating room to restore automatic sizing.

At the usual sidebar width the star sits above the pin. On wider rows the two actions sit side by side. The narrowest rows put them below the name. These positions depend on the available space and type size, so a new unread number does not move either button.

Automatic width starts at 130 UI units and includes an adjustment for larger text. In narrow windows, Sunder reserves 220 units for messages and temporarily narrows the list. Floating Guild, Party and Raid rooms with expanded rosters reserve more when the chat text minimum including body insets exceeds 220. These rosters also keep the usual minimum interior width when padding exceeds 8. The same minimum applies to the divider and to size settings. A room accounts for a one-line draft and up to 10 units of extra space in the direction of attachment. A typed offset outside the slider range remains the player's choice without becoming a permanent room-size requirement. Extra space for roster content is bounded by the maximized reading area. Your explicit size limits and the general text minimum still apply, so extreme custom values can need more space than the screen allows. Widen the window to recover your preferred width. The main Whispers widths travel with the profile. Custom group, Guild and Party/Raid widths stay with the character. Compact and hidden lists, conversation tabs and the **Previous groups** archive keep their own layouts.

## Settings, rooms and utility windows

- Windows, Visibility and Ellesmere Edit UI use the same slot order for detached native tabs. If you have two tabs called Ore, **Detached: Ore (2)** refers to the same tab in each list. If an existing name already includes that suffix, the next duplicate skips it. These numbers are display hints. Settings stay attached to the original windows.
- Hold the pointer over the title or its count to see what you can do. A locked title no longer advertises dragging. The tooltip changes when Party becomes Raid or when a room is minimized. A compact **99+** still shows the full unread count on hover. Refreshing the tooltip leaves the pulse and read state alone.
- WindowManager reserves existing names before offering a list of destinations. For example, a **Trade** board can appear alongside **Whispers: Trade**, **Whisper group: Trade** and **Detached: Trade**. A second group with the same name gets **(2)** unless that suffix already belongs to a typed name. A group named Trade (2) is labeled **Whisper group: Trade (2)**. An unrelated group can keep its short name when you detach a matching native tab. The new tab gets the **Detached** prefix. The stored name, destination ID, order of saved groups and sizing rules stay intact.
- `Features.lua` defines the Sunder settings tree. Ellesmere Edit UI element links use the registered `preSelectFn` to open the relevant page through `Config:OpenSettings`. The minimap's **Chat windows** submenu offers bulk visibility, size and layout editing. The command reads **Finish editing layout** while editing.
- `RosterRoom:RoomOpenOption` and `CollapseOption` expose room actions and saved collapse direction without constructing a window on page load. `OpenNativeRoom` checks the next slot before the native allocator clears filters. A proposed General or Combat Log slot is left alone.
- `WindowManager:AddRoomMenuActions` uses the owning room's position lock and current size state. Person rows reserve the unread count on the name line. The second line can use the full width up to the pin and star. A pressed control must still belong to the same person when released.
- `WindowManager:PresentDialogBacking` keeps the native border and controls while improving text contrast over chat. Reusable AceConfig frames hide the fill when returned to the pool. With an active Ellesmere skin, Sunder retains the settings window so its styling stays out of the shared pool.

WindowManager owns surfaces, action feedback, semantic window commands, native and room header action placement, movement drivers, normal resize affordances, collapse/restore and room maximize/restore. Adapters retain native chat frames, editor ownership and persistence hooks.

| Capability | Main native chat | Detached native chat | Whispers/groups | Guild / Party room |
| --- | --- | --- | --- | --- |
| Drag the title bar and lock position | Yes | Yes | Yes | Yes |
| Normal corner resize | Yes | Yes | Yes | Yes |
| Shared backing, fade and outline | Yes | Yes | Yes | Yes |
| Automatic window opacity | General dock | Except Combat Log | Per window | Per room |
| Window settings | General | This detached window | This workspace | This room |
| Return to main | Already docked | Yes | Conversation destination menu | Own room |
| Collapse up/down | Both directions to native tabs | Yes | Yes | Yes |
| Maximize/restore size | Yes | Native size controls | Yes | Yes |
| Window menu | Yes, plus native tab menus | Yes, plus native tab menus | Yes | Yes |

## Commands and visual meanings

**Window menu** is the three-line control on every chat window. Choose **Window settings**, **Match size…**, **Copy size to…** or **Lock position and size**. A filled lock appears at the edge of a locked window. Click it to unlock. The menu keeps the same lock state, and offers room-specific actions when available. A Whisper group that shares a window name appears with a **Whisper group** prefix in the window choices. Your saved names and sizes stay the same.

- **General** shows search, the menu and two arrows. Collapse up keeps the top edge in place. Collapse down keeps the bottom edge in place. The remaining arrow points back to restore. Choose **Arrange window** to maximize, restore size or collapse toward either edge. Double-click the active General tab to toggle maximize.
- **Detached tabs** have the same two arrows and add **Return to General** when alone. In a shared window the minus returns all tabs together. Close stays in the window menu and follows the native tab rules. Combat Log and other built-in tabs cannot be closed here. Native filters and tab menus remain available.
- **Floating chat rooms** put the minus button at the far right. It returns the room, along with any tabs sharing its header, to the [main row](#minimize-to-general). The two chevrons to its left collapse up or down. Both directions stay available in **Arrange window** when space is tight. Close is available only in the window menu where permitted. Use the member icon and its online count to show or hide a roster. Depending on the room, the menu offers Previous groups, Trade filters or actions for the selected conversation.
- **Sample windows** keep arrangement commands. The sample Whispers menu can open Whispers settings, while practice keeps its own isolated controls. Neither admits size matching. Closing a preview discards its temporary geometry. Stale menu actions cannot change a different session.
- **Unread messages** on a single room appear between the icon and name. In a tab row, a soft gold glow separates the count from the title. Reading the messages removes both the digits and glow. In **Normal** motion, unread titles and the light behind each count rise and fall together every 2.4 seconds. A newly unread tab or floating room joins the same rhythm. The numbers stay solid. The Whispers **Unread** tab follows the same rule. People rows pulse twice on arrival. **Reduced** and **Off** keep the glow steady. Once you catch up, the title gives the count space back to the name.
- **Jump to latest** stays available while reading older messages. Its gold count shows how many new messages arrived since you left the bottom. Choose **First new** beside it to read from the divider marking the first new message still available. This works even after 100 arrivals. The count clears when you use either action. Day labels have their own space while you scroll.

`CreateWindowAction` binds a semantic command to an original icon and tooltip. `LayoutHeaderActions` keeps the menu and engaged lock visible, moving less frequent actions into the menu when space is short. `StyleHeaderAction` sizes the artwork at 12 units. General keeps the double bubbles. Combat Log uses a page. Whispers uses a bubble with two dots, Guild a tower, Party two people and Raid crossed swords. Floating titles and Home shortcuts use the same room symbols. Home switches between Open Party Chat and Open Raid Chat as the room changes, even with settings open. Selected room tabs show the icon when space allows for the name, unread count and controls. Native conversation art and saved title overrides still take precedence. Chat buttons retain 24-unit targets, measured roster labels and one unit between adjacent buttons. A small shadow follows the shape of each header glyph so the bright and dark areas of a scene can show through without obscuring it. Row controls keep their own treatment. Buttons and menu items share the same command callbacks and recheck the active owner and capability.

The legacy `minimizeButton` field aliases the upward capability; no extra hidden button is created. General and its docked Combat Log share both directions. The main mover holds the chosen edge fixed during collapse and restore, including when the editor sits above chat. Font/appearance overrides remain adapter inputs.

The people list ends one content inset above the bottom edge, with at least five units for the rim. This moves the viewport and scrollbar together. Whispers applies this space once. Guild and Party/Raid keep partially visible rows ready for reuse and hide fragments smaller than half a row.

## Matching window sizes

Open **Window settings** from a room menu or by right-clicking a native tab. You can also go to **Chat → Windows**. Choose a window in the first row. **Width** and **Height** update when you finish resizing. Hover over either field to see the normal size and minimum. A link, lock or other restriction adds a note below the fields.

**Lock position and size** and **Dim when idle** apply to the selected window. Open **Position and collapse** for the anchor, offsets and **Reset position**, which centers the window. The offsets update after a drag. Where available, **Collapse toward** sets the next collapse direction. A collapsed window restores from its original edge and keeps unread messages until you view it.

To make Whispers follow General’s width, choose **Match size…** on Whispers. The heading names the window that will change. The other Windows controls step aside until you finish or cancel.

1. Under **Match from**, choose **General**. Its entry shows its current size.
2. Choose **Width only** under **Dimensions**. With General at 734 × 312 and Whispers at 540 × 340, the preview shows Whispers changing to 734 × 340.
3. Choose **Copy once** for a single resize. To follow future changes, turn on **Keep width in sync with General** and choose **Link width**. **Height only** offers **Link height** and **Width and height** offers **Link size**.

Applying returns to Whispers settings. **Cancel** returns without resizing. If the selected window closes, choose **Cancel** to pick another window. A dimension you leave unlinked stays editable. **Unlink width** or **Unlink height** keeps the current value. Each destination applies its own minimum, including the title and any expanded roster. A change to the roster, text size or content padding rechecks the limits, even if the room has never opened.

If General follows Party and Guild follows Whispers, grouping Guild with Party lets General follow the shared window. When Guild is selected, resizing Whispers updates both widths together. Each tab keeps its own link for when it is selected or separated.

Locking a window pauses its incoming matches. Unlock to catch up. If Ellesmere owns a dimension, change that link in Edit UI. Sunder rejects cycles. Matches between Sunder rooms are saved per character and profile. A link involving a detached native slot lasts for this session and ends when the slot is docked or released. Removing a whisper group also removes its links. Replacing, resetting or deleting a profile clears that layout's links.

Disabling a room or displaying a sample conversation temporarily removes it from the list. A feature's saved collapse preference remains editable while disabled. Re-enable the room or clear the preview to catch up without opening any windows. During preview, the real room's grips cannot change saved dimensions.

Returning a detached whisper to a group ends matches with that detached slot. If you detach that conversation again, it starts at its previous detached size.

## Commands for multiple windows

In **Chat → Windows**, expand **Layout tools and size limits** under **Shared settings** to edit the layout, show all windows or change the shared minimum width and height. **Open Ellesmere Edit UI** appears here when available. Right-click the minimap button and open **Chat windows**. Show all and Edit chat layout apply to the whole layout. The three commands below **General** start with that window.

- **Show all windows** expands General, restores minimized rooms and named Whispers groups, opens enabled Whispers and Party Chat, and opens enabled Guild Chat when you belong to a guild. It also reveals open native detached windows. Docked tabs stay in General, and unused native slots stay closed. The command opens windows without claiming Enter.
- **Copy size to…** starts at the source window. Choose width, height or both and select the destinations. Locked windows and dimensions already controlled by a match are excluded. The source stays as it is.
- Detached heights include their headers. Collapsed and closed rooms save their expanded size without opening. A maximized source supplies its normal size. An explicit change to a maximized destination restores its usual anchor. Entering or copying the existing size leaves its state alone. Later changes to a source update the destination's restore size while it remains maximized.

Size matches and copies wait until combat ends. The latest choice wins separately for each dimension. A one-time copy captures the size when you apply it. Sunder checks that the same windows still exist before making a change. The minimap menu also carries the layout toggle. The `/sunder lock` command toggles layout editing directly.

## Visibility and motion

**Motion** applies to Sunder chat. **Normal** uses your saved timings. **Reduced** skips movement and pulsing and limits fades to 0.1 seconds. **Off** makes transitions instant. Choosing either preserves the saved timings. Open **Choose which windows dim…** to set idle dimming for each window. If you disable idle dimming, check **Message fading** for native windows or **Whispers → Idle timer…** for conversation windows.

Click the arrow again while the window is moving to reverse it. The same edge stays in place. Both directions return as the window opens. Choose the other arrow to move smoothly toward the opposite edge. New Whispers previews make space for wrapped text and page controls as soon as they arrive.

Open **Chat → Visibility** or type `/sunder opacity`. By default, chat windows use **100%** opacity when active, **85%** when idle and **5%** in combat. The three sliders affect the entire window, including its title, text and controls. Background color and transparency still apply to the backing separately.

With **Normal** motion, a window takes 120 ms to wake, 180 ms to dim when idle and 140 ms to dim on entering combat. As a dimmed window wakes, a thin gold line expands from the center of the whole header divider and fades within 240 ms. The underline under the selected tab stays put. A message arriving while the window is already bright won’t replay the line. **Reduced** uses short fades without the line. **Off** changes opacity instantly.

- Hovering or typing restores normal opacity, including during combat. You can disable the hover option.
- A new incoming message outside combat restores its window until you click, scroll or type there. Passing the pointer over it keeps the message waiting for interaction. You can disable message wake.
- Customize idle dimming for General, Whispers, Guild, Party/Raid, named Whispers groups and eligible detached chats. Docked tabs share General's setting. Combat Log is exempt, including when selected in the General dock.
- Turning idle dimming off for a window leaves combat dimming available. Existing timed visibility and transcript fade preferences apply again where supported.

The sliders and built-in window choices follow the active profile. Named Whispers groups and individual detached conversations keep their choices with the current character.

## Shared frame style

Open **Chat → Appearance → Frames and colors** and choose a **Frame style**. **Automatic** uses Sunder neutral by default. It switches to Aged bronze when Ellesmere uses its Forever look, including mixed setups with Forever trim on the damage meter or minimap. The **Active frame** line identifies the result. Choose **Aged bronze** or **Sunder neutral** directly to keep that style with or without Ellesmere.

Aged bronze adds clipped corners, a dark rim and a shallow highlight across General, Combat Log, detached chat, Whispers and its groups, Guild, Party, and message search. One masked background runs behind the body and translucent title art so the lower shadow blends into the window. Warm title glyphs sit directly on the bronze band. Pressed, selected, and disabled feedback use the shared action policy. Body colors, opacity, transcript fades, content padding, window locks, and resize and collapse behavior are preserved.

When a window has more than one tab, a line along the title divider marks the selection. A soft highlight fades upward from the line and stays still. Whispers, Guild, Party/Raid and the Appearance preview share the same treatment. It follows your accent color. The All, Unread and Favorites filters have a separate divider.

Chat windows use one fixed 28-unit title bar with the title, glyphs and controls on the same vertical centerline. Bronze uses the center of the Blizzard quest header artwork when available. Every frame style, including saved custom colors, draws the same lower edge. Choose a [title font and size](TYPOGRAPHY.md#titles-and-member-lists) in **Chat → Appearance → Typography**. Titles stay within 8–18 UI units to fit the fixed row. The title bar has no separate geometry controls, color pickers, icon overrides or presets. Narrow room headers fold commands into the menu before raising the window minimum.

## Interaction and work bounds

Drag a lone title or unused title-bar space to move an unlocked window. In a [shared window](#share-a-floating-window) a tab moves independently while the blank strip moves the whole group. Drag General's title to move the main window. Other docked tabs retain their reorder and detach behavior. Click the room icon or the unread count to open the conversation picker in Whispers, acknowledge messages in a roster room or restore a collapsed room. With icons turned off and no unread messages, click the Whispers title to open the picker.

Clicking a chat tab, conversation or transcript chooses the next Enter destination without activating the field. Enter uses General when there is no available selection. The slash shortcut starts in General. A [resolved channel command](#room-reply-fields) can then select another destination. Restoring windows or receiving messages leaves Enter alone. Existing key assignments are honored for both actions.

Only the visible chat presentation handles transcript clicks. Sunder retires the stock full-window click target on native frames it replaces, so a parked chat window cannot block world mouse input.

Actions retain selected feedback across hover/style refresh, stay dim when disabled, and clear hover/pressed offsets when hidden. Resize grips use a 24 px hit area with 16 px artwork. Resize geometry updates immediately; history/text reflow is coalesced. Movement and transition drivers stop on completion/hide and do no idle per-frame work. Room maximize preserves original geometry; manual resize exits maximized state. Title double-click maximizes/restores, while Rename is a menu action.

Shared tests cover both room hosts, original dimensions after maximize, both collapse directions and interruptions, initial body continuity, disabled/recycled control feedback, native capabilities, resize geometry, surfaces, input ownership and persistence. Live observations and limitations are recorded by task in CONTEXT.md; mocked checks are not visual or protected-client verification.


## Surface/counter ownership correction - 2026-11-12

PresentRoomSurface and UpdateRoomSurfaceGeometry own background height, visibility, and opacity during every room transition. PresentWindowBody delegates there even for adapters without people lists. Toggle actions refresh their selected state and tooltip after invocation. `LayoutTitleLead` combines the same dock inset and text padding as General. The default icon starts 12 units from the left and the idle title starts at 30. `LayoutUnreadIndicator` keeps one row-height button around the mark and any visible digits up to `99+`. The selection line follows the visible title width and uses the same baseline and preference as the active native tab.

Collapse presentation is geometric, with alpha fixed at 1 until completion. WindowManager clips native content and preview bodies only during transitions; the active people ScrollFrame retains its changing viewport (including filter-row inset), and preview parents remain shown. Completion hides collapsed bodies, removes temporary clipping and stops OnUpdate. Do not fade backing out ahead of the moving border.

Shared ownership update (2026-11-13): PresentRoomBody owns backing and active body visibility/alpha; Whispers delegates and Guild inherits the same delegate. SidebarWidth bounds desired widths against transcript reserve for both people lists. PeopleDivider applies the saved width when it fits, with a common automatic width and a separate minimum for the conversation. Feature-specific rendering and roster scans remain adapters.

WindowManager:UpdateScrollRail draws one neutral track and proportional accent thumb with the Guild roster dimensions. It converts cursor position to a top-origin offset, preserves the grab point, supports clicking the track and forwards wheel input. Fitting content shows a noninteractive track. Release and hide stop the drag driver.

List-rail geometry correction (2026-11-13): LayoutListScrollRail supplies the same 10 px hit width, right-edge inset, vertical insets and raised layer to Whispers and Guild. Guild viewport reaches its sidebar boundary; row content reserves rail clearance internally. Passive indicators now share the same viewport boundary instead of inheriting an extra padded gutter.

Header count capability (2026-11-13): windowCount supplies optional inline metadata beside an action icon. LayoutHeaderActions reserves measured label width; icon press/release/hide retains its offset. Guild roster supplies online/total. Shared MessageLine uses slider owner GetLayoutWidth for row/background width and measures wrapped text within body insets and a clearance for the full scrollbar hit area.

Person detail component (2026-11-13): PersonDetailSize, ApplyPersonDetailFont and StylePersonDetail supply compact level/class formatting, inherited font face with explicitly smaller size, muted class tint and offline dimming. Whispers aligns detail width to the name label; Guild exposes rank/public notes in its member card and tooltip. Metadata clears on recycled rows and never pushes into action or scrollbar space.

Geometry lock update (2026-11-13): resize options supply their owning settings to the shared driver, which checks movementLocked at start and each resize tick; room lock clicks finish active drivers. Main/detached/room normal and edit handles share this gate. Ellesmere user size/position callbacks honor locks; restore/discard application remains available. Locked room maximize is disabled/guarded. Person name text now has explicit height and a top anchor above its detail line, avoiding inherited Button FontString bottom alignment.

The [Guild room](GUILD_CHAT.md) keeps **Chat**, **Overview**, **Members** and **Activity** above the body, both floating and beside General. Use **Overview** to see who’s online by class, level or rank. The right column opens on **Locations**. Switch it to **Favorites** for quick access to online guildmates. When both columns no longer fit, scroll down to reach Locations and Favorites. Choose **Members** to search the roster. **Activity** shows online favorites, roster changes and a link to current guild sellers when available. Its steady dot clears when Activity can display a complete roster comparison.

**Chat** counts messages received while the conversation is covered. The count beside **Jump to latest** tracks arrivals while you scroll back. WindowManager now owns shared StyleFilterButton, StyleInsetPanel and CreateTextAction primitives; Whispers and Guild filter tint/selection follow the same helper. Internal drawers inherit body color/opacity without duplicating full window chrome. Guild supplies drawer data and responsive geometry only.

## Shared person rows — 2026-11-13

LayoutPersonRow gives the people lists the same type, subtle separators, selection marks and icon feedback. Rows normally have room for the name and one line of details. Without details the name is centered. The Whispers list reserves space for unread digits. If space runs short, pins and stars move to the next line. At the smallest widths the count can take the place of secondary details. Rows in the same list keep the same height as counts change. Real tab presentation remains separate and clears person-only decorations. Pointer identity is captured on press and checked on click to reject recycled-row actions. PersonPriority orders pinned favorites, favorites, pinned, ordinary people; normal order is stable within each tier. Guild supplies scoped persistent preferences; Whispers supplies active, sample and saved-contact adapters. No extra idle update driver.

The roster header action remains enabled while minimized: it restores through the common collapse transition, ensures sufficient room height, reveals members and dismisses an overlapping information drawer. Selected feedback still reflects actual roster visibility.

2026-11-13 separator spacing correction: user reported the visible text was closer to the separator above the next row. Previous read-only review did not catch this optical imbalance. Shared person rows now raise the name/detail block by 2 px to compensate native line-box leading and give the lower text more clearance. Unknown single-line names receive the same optical offset. Whispers no longer adds an extra 1 px between rows; both lists use the shared height as their stride. Row height, text size and action geometry remain compact. Regression assertions cover the shared stride, optical offset, lower clearance and selection-cycle stability. Visual balance requires safe reload confirmation. Whispers background-color request was truncated; clarification is pending and no color change is inferred.

User clarified the Whispers idle background is the desired reference for Guild. Both already had identical sidebar tint, but a full-window gradient underneath varied the apparent list color with window/sidebar width. Shared surfaces now keep the fade in the transcript and compose a uniform dark sidebar backing at the existing full-strength fade opacity. Both lists inherit it, with zero-opacity appearance preserved and selected/unread accents unchanged. Regression covers identical sidebar alpha across resize, fade boundary and transparent setting. This replaces the pending background clarification above.

2026-11-14 inactive person actions: shared row favorite/pin icons now use 35% idle opacity (previously 70%) in Guild and Whispers. Hover and filled active states retain full emphasis; hit areas and behavior unchanged. Standard validation/deployment follows; this opacity revision has not been observed live.

## Filter-tab display correction and experimental-controls removal — 2026-11-14

User screenshots showed differing filter selection/background presentation. Found 26 px filter buttons in a 32 px row (active underline 6 px above baseline), plus the transcript gradient starting beside the sidebar and painting only part of the full-width filter row. Buttons now fill the row, use pixel-aligned thirds and explicit centered label heights; transcript fade starts below the row. Hidden/left/released tabs clear pressed/hover state and restyle through one path. Added geometry/selection/hide-cycle and surface-boundary regressions.

User explicitly requested removing testing features while retaining item locks. Removed ItemProtectionDisposal.lua/TOC entry, its mode handling and settings, and user-facing pickup-test controls. Existing strict per-copy locking, saved intent, quick lock controls and identity/history improvements remain. Retired preview-specific tests with the retired feature; added checks that standard settings remain, developer controls are absent and legacy preview mode markers cannot weaken native locks. Historical research is retained only in documentation. Final standard validation/deployment follows; screenshots supplied by user are pre-fix evidence, not live confirmation of this build.

2026-11-14 favorite action ownership: row/card stars in Guild and Whispers delegate to the shared per-character person favorite mutation in WhisperWorkspace. Features supply identity, not separate favorite databases. One mutation refreshes visible real views and archive/checkpoint state; pin scope remains unchanged. Legacy Guild favorites migrate once through the shared owner before any guild-state reset.

## Roster-room controller extraction — 2026-11-14

Guild and Party use InstallRosterRoom descriptors instead of parallel shell implementations. The shared controller owns EnsureRoom, chrome/header counter layout, member viewport/rows, body/input geometry, roster show/restore, state save/restore, dedicated native slot recovery and recent history. Room roots start hidden, so reading settings cannot open a manual room. Optional Info commands are descriptor capabilities; Party has no nonfunctional Guild Info control. Room descriptors carry stable edit keys/settings labels independent of dynamic Party/Raid titles.

WindowManager's room registry routes native layout, message persistence, close handling, cross-view favorites and actual-root edit registration. The existing movement/resize/collapse/surface methods remain the single implementation. CreateEmptyConversation now supplies both Whispers and Party empty-state artwork/copy layout. Guild's existing geometry and recovery regressions remain intact after extraction.

## Renderer ownership correction — 2026-11-14

The renderer was shared, but MessageLine incorrectly assumed row -> slider -> renderer. Actual native construction inserts a viewport: row -> slider -> viewport -> renderer. The lookup reached the viewport, found no layout method and silently borrowed General's width. The earlier regression mirrored the wrong simplified hierarchy, so it missed clipping despite apparently correct isolated widths. This affected every narrow owner using that shared code; component reuse alone could not enforce a broken ownership contract.

CreateMessageLinePool and CreateMessageLine now require the renderer explicitly, bound as sunderRenderer before row initialization. Ownerless creation asserts; row initialization, background, text width and scrollbar clearance all use the bound owner. Measurement and visible text enable word/non-space wrapping and unlimited lines. The regression calls actual native InitializeScrollFrame and actual pool construction/acquire/release through the viewport, rather than hand-wiring a two-level parent mock. It checks narrow/recycled rows, measured multi-line growth and ownerless rejection. Native glyph/link wrapping still requires a post-reload observation.

Roster search is a shared showSearch descriptor capability. Guild retains search; Party supplies raid state, hiding and reclaiming the field's height in parties and clearing any stale raid query.


WindowManager owns shared Inspect actions: resolve existing units, check eligibility/range/combat, recheck identity on click. Never target players or send background inspections. UIManager.ReleaseMessageInput retires closed/read-only selected rooms without moving or clearing drafts.


WindowManager.PeopleSidebarWidth applies the shared automatic or saved width and conversation reserve. Rows, actions and scroll indicators remain shared.

Selected person star/pin actions use filled accent artwork alone, without a selected plate or native hover background. WindowManager.RefreshAction owns this policy across all adapters; other action types retain their own feedback. Toaster favorite badges use the filled star and include favorite state in their bounded visible-row cache.


Transcript-label regressions must include decorated/flattened native channel headers, not just plain CHAT_*_GET strings. Compact labels may edit only the structured pre-sender header in the registered room; body/link payloads and General context stay intact.


When a renderer binds to a registered room after native history has already rendered, RosterRoom invalidates transcript presentation once via roomLabelOwner/RefreshLayout(true), preserving readback. Geometry-only layout is insufficient for ownership-dependent formatting. Never repeat whole-history formatting on ordinary resize; clear the marker on release.


Forever native retained lines can have no structured player link. Compact-prefix tests include colored/plain headers in addition to hyperlink forms. Native PushBack/backfill forwards type/access/line metadata from GetMessageInfo; direction styling depends on it. An actual adapter regression prevents RGB-only replay from silently dropping semantic metadata.

## Window ownership matrix — 2026-11-16

| Window | Creation and layout | Held resize and later refresh | Intentional behavior |
| --- | --- | --- | --- |
| Main chat | UIManager creates the main container, native dock and pooled SlidingMessageFrame. RefreshChatFrameLayout binds docked tabs to that container. | The main mover changes the saved dimensions. The renderer's config subscriber updates visible geometry immediately and queues width reflow. RegisterNativeSurface updates the backing. | Native tabs, filters and Enter ownership remain active when collapsed. |
| Native detached, including Combat Log and individually detached whispers | UIManager:CreateDetachedLayout anchors a container to the native frame and attaches DetachedChatDock. RefreshChatFrameLayout binds the renderer and editor. | The grip sizes the native frame. The container's size callback calls SetLayoutSize only while it owns that renderer. Combat Log also updates its filter bar. | Native docking, Combat Log filters and per-window settings remain available. |
| Whispers and custom workspaces | EnsureHub creates the room. LayoutHub allocates the sidebar, toolbar and editor extent. LayoutWindow binds each conversation to hubContent. | The room grip calls LayoutHub. Size changes reach the shared renderer, while selection and style refresh reuse the existing people, preview and surface layout. | Each real conversation retains its history, native links and reply editor. |
| Whispers previews, including detached samples | EnsurePreviewFrame creates a session-only native ScrollingMessageFrame. RenderPreview fills it with samples. | Workspace metrics position the sample body. PositionConversationBody and the list viewport use the same filter height as the surface fade. | Native sample scrolling and its 200-line cap. Samples have no real recipients or production message pool. |
| Guild | InstallRosterRoom registers the controller. EnsureRoom and CreatePanel build the shell. LayoutWindow reserves the GuildNavigation strip and assigns the caption, sidebar, optional drawer, editor and transcript column. | The room's size callback lays out chrome and the shared column. Roster refresh recycles visible rows. First ownership binding refreshes retained labels. | Dedicated GUILD receiver, rank/public notes and Guild Info. |
| Party and Raid | The Party descriptor installs the same RosterRoom implementation. PartyChat supplies the channel, current roster, send capability and caption. | Same shell and renderer path as Guild. Raid search and roster visibility affect the available column width. | One receiver across group channel changes. Solo or ended sessions are read-only. |
| Trade | TradeChat uses RosterRoom’s InstallRoomShell with a custom layout and search action. TradeChannel reads eligible lines delivered to General. | TradeView lays out the board in the shared room body. TradeArrival moves text inside fixed click targets. The magnifier focuses offer search. | TradeInput owns a native editor below the list without allocating a chat slot. TradeBoard keeps session offers separately from ConversationLog. |
| Previous groups | PartyHistory:EnsureHistory creates a panel inside the Party body and a separate ReadOnlyTranscript. LayoutHistory supplies the transcript's full column bounds. | Width changes schedule one archive row pass per frame. Height-only changes clamp the offset and refresh its indicator. Back to live chat restores the receiving column. | Archive wheel scrolling uses pixel offsets. Rows retain hyperlinks and cannot select an editor. |

### Where to change shared behavior

- **Wrapping and readback.** Change MessageLine's wrapping policy for both the visible and detached measurement FontStrings. Live rows get an explicit owner from InitializeScrollFrame's slider pool. ReadOnlyTranscript supplies its own viewport width to the same pool. MessageLine reserves the greater of right padding and scrollbar clearance. RefreshLayout preserves the native message index and pixel offset, including unread state while scrolled back. Archive reflow keeps the first visible message and clamps the offset within it.
- **Insets.** Appearance exposes the existing bodyPadding preference. WindowManager:BodyPadding resolves it for message rows, viewports, native editors and the Whispers theme delegate used by rooms, samples and toasters. The enclosing transcript column supplies its full width. Header and filter dimensions are independent.
- **Rails and surfaces.** Change thickness, accent, hit area and drag behavior in WindowManager:UpdateScrollRail. Ordinary ScrollFrames use UpdateListScrollIndicator. SlidingMessageFrameLayout translates measured message heights and reverse history order into scrollbar offsets, with a one-line estimate for restricted heights. Native previews use their scrolling API. BindWidgetScrollRail connects Sunder-owned copy, search, news and text dialogs to their existing scroll values. WindowManager:ApplySurface owns the continuous backing, fade and perimeter. PeopleFilterHeight reserves the unified filter row across the fade, list and preview.
- **Resize and collapse.** CreateWindowResizer and ResizeHandle own the grip and held-mouse lifecycle. SetLayoutSize and RefreshLayoutGeometry update the live viewport, slider and overlay. ScheduleLayoutRefresh coalesces row measurement. WindowManager owns geometric collapse and body presentation. RosterRoom lays out Guild and Party content inside that shell. Feature controllers only add their own content or capabilities.

### Names-pane visibility during expansion

The shared body frame gates the visibility of its backing, sidebar and divider. The sidebar and divider depend only on the presence of a sidebar. This lets the existing clipped height animation reveal those textures on its first visible frame, even after an appearance refresh while collapsed. The square maximize/restore-size control changes dimensions immediately. Restoring a collapsed room uses the animated path.

### General and Combat Log header controls

The shared native dock shows both collapse directions when expanded and a window menu with directional collapse and maximize or restore commands. Locking stops active movement and resizing, disables maximize, and consumes docked-tab drag events before native dragging or reordering begins. Tab clicks, native filters, overflow selection and context menus remain available. Unlock to move, resize or rearrange the tabs again.

UIManager owns the main window's native geometry adapter. Collapse clips the existing container to its header through WindowManager:AnimateHeight and keeps the dock available even with automatic fading enabled. Both tabs keep their receiver, history and selected state. A focused native chat entry can expand the dock. Maximize saves the profile's original dimensions and anchor, applies the shared room size target, and restores the saved values on the next click. Manually changing the size exits maximize. The minimize state and lock live with the per-character main-window controls. Both collapse directions and maximize disable in combat.

GeneralDockManager is a shared Blizzard frame. ChatDock keeps its AceHook registrations on a private owner so the native frame retains its two-argument HookScript method. Fit actions during dock tab layout. UIManager creates the renderer pool and binds native chat windows before installing main header controls. Its lock refresh updates both the normal and Edit UI corner grips.

WhisperWorkspace restores the saved open and collapsed state directly. A temporary hide keeps the open checkpoint. WhisperUnified can reveal that remembered shell beneath an incoming toaster without selecting the sender. An explicit close keeps the standalone notification stack available.

The isolated chat practice room uses the RosterRoom shell, roster rows, geometry controls and WindowManager surfaces. Its message source and input belong to the practice session. ReadOnlyTranscript shares MessageLine with archives; an append follows the bottom or preserves the observer’s scrolled-back position. The practice Group archive uses the ordinary Party archive browser with a session-local HistoryRecords provider. See DEVELOPMENT.md for controls and how to extend the timelines.

SlidingMessageFrameLayout:UpdateViewportHeight owns both the visible transcript clip and the mouse-wheel bounds. The renderer has extra height for incoming-line animation. Inset the bottom of its wheel target and clipped mouse-enabled viewport by that overflow on every height or readback change. Neighboring windows must receive input immediately beyond the visible transcript.

At the latest message, successive arrivals share the active slide's original deadline. If the displacement exceeds the animation space or includes a row with restricted height, the transcript settles at the latest message immediately. The renderer places hidden new rows before revealing them and leaves the slider anchored throughout the animation. When reading older messages, new arrivals hold the current row and offset until that message is evicted. Scrolling down to the latest message resumes live follow.

WindowManager registers the resize grip on its owning root and checks the full rail hit area against that grip in a common scale. Only a rail crossing the corner is shortened. A bottom reply field uses the same scaled rectangle to leave two units between the typing area and the visible handle. A top field or a missing, hidden or unmeasurable handle keeps the normal body inset. SlidingMessageFrameLayout bases live scrollbar travel and thumb size on the readback viewport at both ends of history. The text viewport can still reclaim the return-to-latest row when the newest message is visible.

ConversationLog receives chat events independently of native window visibility. Closing or minimizing a window, browsing a group archive, or displaying one channel in two tabs does not change recording. ChatCopy pages the chronological log, while PartyHistory pages large group transcripts through ReadOnlyTranscript. TextProcessing formats native receipt times for visible rows and older local dates. Native windows reopen a recent snapshot. The entire retained chronology is available from /sunder history.

ApplySurface adopts an existing corner grip when the surface is first created. Native detached docks create controls before registering the body. The grip follows the visible surface, and the shared rail reserves clearance at its lower edge. Native editors grow within those bounds. Neither closing the editor nor adding an animation buffer moves the grip.

TranscriptDates in MessageLine.lua owns calendar labels, one-hour gap detection, divider artwork and pinned date presentation. MessageLine includes divider height in both native anchor chains and measured row height. SlidingMessageFrame assigns boundaries in chronological order and derives the pinned date from the top visible measured message. ReadOnlyTranscript uses the same row component and updates its pinned date from the actual vertical scroll offset, including thumb dragging. Filters remain above the viewport. Pinned labels pass mouse input through. Rows with restricted, unmeasurable geometry suppress the pin rather than assigning an unverified top-visible date.

Date labels and pinned dates use 78% of the message font size (minimum 9 px) and a muted gray-blue color, shared through TranscriptDates.
TranscriptDates measures label width on a detached font string. If native measurement is restricted, the label uses its bounded layout width so the renderer can continue.

WindowManager owns the Archive action. RosterRoom selects it with `infoActionID` for **Show previous groups** in the group room menu. Guild keeps Chat, Overview, Members and Activity in a row below its title. PersonClass/PersonColor/FormatPersonName own known-name class lookup and formatting, honoring the current class palette and keeping unknown names neutral. TextProcessing applies that presentation to structured player links and sender headers without changing native hyperlink payloads or message bodies. RosterRoom/WhisperTabs preserve sender/class tokens alongside receipt metadata; Utils carries them through native backfill and subsequent saves. PartyHistory owns roster observations and the cached merged timeline; ReadOnlyTranscript owns hover details for those entries and clears callbacks on pooled reuse.

## Shared design geometry and alternate views

WindowManager supplies the fixed title geometry and the shared surface owns its lower seam. CombatLogBar keeps its native above- or below-header filter placement and explicit offset. The transcript and scroll rail begin at their existing content inset under the title or any separately visible toolbar.

Shared minimum width and height default to 360 × 220. WindowManager's MinimumWindowSize and ClampWindowSize combine them with typography, header action width and content requirements. WindowSizing reads normal geometry, WindowMatching handles per-axis ownership and combat replay, and WindowPosition handles anchored recovery. The resize grip, native restore, room restore, fields and Edit UI use the same policy. The inspector refreshes live dimensions after completed changes. Global changes defer in combat and collapse animations are exempt.

PEOPLE_SIDEBAR_WIDTH sets the automatic base width. PEOPLE_TRANSCRIPT_RESERVE protects space for messages. RosterExpandedHeight owns the minimum space needed to show expanded roster controls.

RosterRoom:RoomSurfaceLayout delegates alternate view geometry to feature adapters. PartyHistory supplies its archive sidebar and toolbar inset so style refresh, reopen and resize preserve the root fade. The archive adds no solid inset fill or duplicate sidebar rule. Guild info inherits the same root body; its optional member-card separator is retained only beside live chat. CreateTextAction bounds labels to their controls at larger fonts.

## Copy a web address

Click an HTTP, HTTPS or `www.` address or a Discord invite in Sunder chat. The popup selects the full address. Press **Ctrl+C** to copy it. Clicking alone leaves the clipboard and browser untouched. Native item and player links keep their usual actions.

## Share a floating window

To put Guild and Party together, drag **Party** onto Guild’s title bar. Release at the gold insertion line. You can start with a live tab beside General or a floating title. The destination keeps its position, and Party becomes the visible tab.

| To do this | Use this gesture |
| --- | --- |
| Switch conversations | Click a tab. If it doesn’t fit, choose its name from the three-dot menu. The number beside the dots counts hidden tabs. Each menu entry includes any unread count. |
| Move one tab | Drag its name to a new position, to another header or into empty space to float it alone. |
| Move the window | Drag the blank strip between the tabs and the controls. Release away from other headers to keep the tabs together. |
| Combine two sets of tabs | Drag the blank strip onto another floating header and release at the insertion line. |
| Collapse the window | Use either chevron. The remaining arrow opens the same window again. |
| Return the entire set to General | Click the far-right minus or drag the blank strip onto General’s header. This ends the grouping. **Pop out room** then floats just the selected room. |

You can mix Whispers, its custom groups, Guild, Party or Raid, Trade, Combat Log and eligible secondary WoW chat tabs. General stays in the main window. Its bubbles follow its name when you reorder the other tabs around it. Open a dim shortcut before dragging it. Finish combat and unlock the windows before rearranging them.

Each tab keeps its own content and input. For example, you can read Trade while your unsent Party message stays in Party. A background room keeps receiving messages. Trade still uses the channel setting described [here](TRADE.md). A shared window has one visible body and one set of controls. When only one tab remains, it keeps the shared position and loses the selection underline. If a native tab is also named Trade, the Sunder tab reads **Trade board**. The same distinction applies in the overflow menu.

Sunder remembers floating tab sets, order, selection and geometry for the character and profile. Dragging a collapsed header moves the full window. You can select another tab directly from that strip. Use the selected tab to adjust the shared size. A locked member prevents movement or resizing of the set. Your separate pop-out sizes and sidebar preferences still belong to the individual rooms. To work with one tab independently, drag it out first.

## Minimize to General

Click the minus button on Whispers, a custom Whispers group, Guild, Party/Raid or Trade to place it in the same row as General and Combat Log. You can also drag an unlocked title onto General’s header. Release when the insertion marker appears. Dragging it over messages still moves the window normally. The command remains under **Window menu → Arrange window** on small windows.

**Guild** while you are a member and the main **Whispers** window stay available when put away. Both use **Minimize to General**. The window menu and the main window omit Close for those rooms. You can still close individual conversations, custom Whispers groups, Party, Raid and Trade. A closed group or Trade board can be opened from the bubbles.

| What you see beside General | What clicking does |
| --- | --- |
| A dim Whispers, custom group or Trade name | Opens the closed room inside the main window. Disabled rooms have no shortcut. |
| The castle beside Guild | Opens Guild in the main window. Guild appears only during membership. |
| The dim pair beside Party | Opens Party while solo, including any available group history. The icon and name brighten on selection. |
| A bright pair beside Party or crossed swords beside Raid | Opens the current group in the main window. If you closed the room, messages continue in General until you reopen it. |
| A room with a gold count | Opens the live room with unread messages. |
| No entry for a floating room | Use its floating title. The arrow expands a room collapsed in place. |

Guild, Party, Raid and Trade show their icons before the first click. Solo Party and a closed Trade shortcut keep a dim but readable mark. A minimized room keeps its icon when you switch tabs. Turning off title icons hides these marks. Right-click the bubbles to check whether a room is closed, minimized, floating or in the main window.

Empty Whispers and custom groups stay off the row. Main Whispers includes saved conversations shown in **All**. A favorite alone won’t add a tab. Right-click the bubbles to open an empty room. If you leave it empty and switch away, the tab disappears.

The closed [Trade board](TRADE.md) gets a shortcut when it has recent offers. Right-click the bubbles to open Trade even when empty. A gold count on a background Trade tab tracks distinct new offers and changed terms until you view or close it. A separate small star marks fresh matches for watched items when space permits. Open **Watched** to review matches. The floating and docked room menus offer **Last 5 minutes** or **Last 15 minutes** and **Stop watching** for saved items, even after their offers expire. A collapsed or tabbed board still counts as open for **Move Trade messages to the board**, even while you read General. Close the room or turn that option off under **Chat → Trade** to keep future offers in General.

Click **General**, **Combat Log** or another room to switch views. With two or more tabs, including those in overflow, the selection indicator follows the selected tab. A lone title has no underline. The room keeps its drafts and history. Choose **Close room** in the window menu for Party, Raid, Trade or a custom Whispers group. Outside combat, click **Pop out room** at the right end of the main header to return the selected room to its saved floating position. Moving or resizing the main window leaves that position and size alone.

Click the **bubbles** beside General to visit the next room with unread messages. With no reachable unread messages, this opens the room list. Right-click for the list at any time. Each entry shows **In main chat**, **Floating**, **Minimized** or **Closed** and any unread count. When no rooms are available, it offers **Window settings**. Turning off decorative icons keeps the bubbles visible. They follow General and hide while you drag a native tab. If General is in overflow, select it from the three-dot menu to reach the bubbles.

When the row fills up, click the **three vertical dots** for the tabs that don’t fit, in their original order. The number beside the dots tells you how many are hidden, even when only one is missing. Each entry shows its own unread count when there’s something to read. Select a name to bring it into view. You can choose a minimized room, a shortcut or a native tab such as Combat Log. The number includes quiet tabs. If even the selected name is too long, hover over it for the full name. Scroll a tall list with the wheel or its scrollbar. The menu disappears when every tab fits.

The gold number beside the bubbles totals unread messages and new offers in hidden rooms. With **Show unread counts** enabled, General’s own unread count follows its name. For example, **42 General 99+** means 42 updates in hidden rooms and at least 100 unread lines in General. The number beside the dots counts hidden tabs. Click **General** to read its lines. Dragging, modified clicks and double-clicking the title work as before. No new keybindings are needed.

Rooms without a receiver are skipped when cycling unless Guild can show a retained unread message. Within Whispers, each visit advances to another unread conversation. Your scroll position and unread state stay intact while you read older messages.

WindowManager’s `RoomAccess.lua` places room buttons in the native scroll child after the real tabs. The selected room uses its existing body and editor inside the main container. The main window owns the header, surface and resize grip. Switching away returns the hidden room to its floating parent. `ChatDockTabs.lua` includes the bubbles in General’s measured width, along with separate space for the native drag gap and header actions. The bubbles follow General when reordered or sent to overflow. Room buttons stay outside Blizzard’s dock registry. Whispers notifications follow General’s upper or lower edge. Passive shortcuts read saved names without allocating shells or receivers.

Hover over a name in Whispers, a custom group or the Guild, Party or Raid roster to see the full name and available character details. Names stay on one line in the list.

The shared drag driver checks the pointer while held, restores the original floating anchor on a drop and clears the hint on exit, lock, hide or combat. `SetTabMinimized` defers protected changes during combat. Close and explicit Open cancel stale queued tab changes. Practice rooms stay outside the registry. Whispers simulation restores the prior state. See [testing](TESTING.md#room-access-and-party-startup).

Native detached minimum-size adapter (2026-11-17): NativeWindowMinimumSize converts the common visible-window minimum into native frame coordinates by subtracting DOCK_HEIGHT. ApplyNativeWindowMinimums updates the client engine bounds (SetResizeBounds or legacy SetMinResize) before layout/resizing; ClampNativeWindowSize handles restore/settings/Edit UI. Both detached grips measure visible height and convert back only when applying it. Never leave Blizzard engine bounds as a second, hidden minimum. Existing font/content safety requirements remain at the shared policy owner.

Detached editor containment (2026-11-17): native detached roots declare containsChatEditor. WindowManager:ContainedEditorSpace supplies editor reservation; the renderer subtracts it before reusing hidden below-editor space. EditBox anchors inside these roots and suppresses its redundant outside dynamic backing. Above-editor growth refreshes its transcript anchor synchronously. The root surface and grip no longer expand by the hidden editor height. Existing native filters remain external toolbar chrome; no AceGUI window replacement is introduced.

## Transcript keyboard navigation and search

WindowManager:RegisterTranscriptKeys owns one event-driven keyboard router shared by native renderers and read-only transcripts. Page Up/Down pages the visible transcript under the pointer (then remembers that target until hidden); input fields and combat retain their keys. Ctrl+F in that context opens Sunder's shared **All history** search. `/sunder search` opens the same view without a transcript target. Search results page separately from the live transcript. No idle OnUpdate driver is installed.

If you change which phrases Sunder hides, an untouched copy of chat or search results closes. Open a fresh copy to use the new filter. Any edits in the copy window stay intact, and the separate web address popup stays open.

SlidingMessageFrameLayout:RevealScrollHistory is the common reveal/fade-cancellation path for wheel and rail pointer navigation. A scrollbar offset change must not leave retained rows hidden by their fade timers. Passive tracks remain noninteractive when all content fits.

Native input bridge (2026-11-17): ConfigureNativeLayout and UIManager refresh disable click, motion and wheel input on the stock ScrollBar, Track, Thumb, stepper arrows and ScrollToBottomButton. Disabling/alpha-hiding the native parent alone does not retire independently interactive children. Combat Log native filters remain active. Native PageUp/PageDown methods post-hook into the same WindowManager:PageActiveTranscript route; pooled release removes both hooks. The keyboard receiver has explicit full-screen bounds/display strata and no mouse capture. Target priority is hovered transcript, visible remembered transcript, then native selected chat. This supplements native binding dispatch without replacing global input functions.

Main/native minimum-height correction (2026-11-17): RegisterNativeSurface now declares editor containment for every native shell, including General. Adapters must not opt in independently. Main mover UpdateLayoutBounds adds no editor extent or top offset to a contained root; its pre-editor startup height is the saved window height, with no legacy 35 px allowance. This aligns configured height, visible surface, ordinary grip and Edit UI bounds while preserving saved dimensions.


Rollback note (2026-11-17): the native-Slider/editor-activation revision was withdrawn after a live user report of widespread breakage. Current rails retain the prior Frame-based implementation; no claim is made that Combat Log pointer interaction is resolved. The last deployment was restored from its pre-change backup.

## Native Combat Log content adapter

Hover over a shortened Combat Log filter label to read its full name.

`NativeCombatLog.lua` hosts supported native ChatFrame2 content; UIManager chooses it before acquiring a SlidingMessageFrame pool. Combat Log has one native history and scroll offset, no Sunder MessageLine pool, paging post-hook or independent pixel offset. Ordinary conversations retain SlidingMessageFrame. Unsupported native implementations retain the established fallback; this is not a claim of additional client compatibility.

The native frame remains the docking/position owner. Its FontStringContainer lives in a clipped viewport inside the existing shared shell; native row layout uses that viewport's width and visible-line capacity. This avoids reparenting ChatFrame2 into a shell anchored to ChatFrame2. Native link events route to the original frame's current handlers. Native display/refilter callbacks refresh the shared rail without replacing Blizzard's scroll callback. The rail maps top-origin travel to the native newest-origin message offset; wheel and page operations call the native scrolling methods directly. Native scroll controls lose input; the shared rail sits above native content and uses WindowManager's grip clearance. The thumb range does not change merely because offset reaches zero.

Header, surface, minimum sizes, detached movement, resize and editor reservation remain at their existing shared owners. Viewport geometry updates synchronously; Blizzard coalesces text layout through its existing dirty-layout path. There is no new idle update loop. Saved window geometry, scrollback preference and native filter settings remain intact. Combat text formatting (including native filter timestamp options), wrapping, links and refilter lifecycle are native; conversation date separators/animation previews are not inserted into combat output. Combat events remain session-only. Native restricted filter functions are not invoked or wrapped by this adapter.

See [the matching-client API review](COMBAT_LOG_REVIEW.md) for evidence and the limits of mocked validation. The earlier native paging bridge description applies to replacement conversation renderers, not this adapter.

Follow-up after native screenshots: stock Combat Log scrollbar/button frames are parked under an adapter-owned hidden parent, not merely alpha-hidden. Native Show/fade updates must not resurrect a second visible/input surface. Shared geometry updates only the viewport immediately; native glyph anchors/widths are changed after native RefreshLayout clears/reacquires its text, never directly on live restricted strings during a resize.

WindowManager:RaiseWindowResizer owns normal-grip input ordering. Creation uses the common root layer; adapters hosting native content supply their content layers on geometry refresh so the grip stays above them in the root's strata. NativeCombatLog normalizes native frame/viewport/text-container layers before raising the shared grip. The DIALOG edit overlay retains its distinct layer; neither path changes native docking, geometry locks or saved dimensions.

Native Combat Log pointer ownership (Glassy comparison, 2026-11-18): ChatFrame2 is the geometry/event owner, not a whole-window mouse receiver. Disable its click/motion/wheel input on every native chrome refresh. The clipped viewport owns body input and forwards wheel movement to the native offset and hyperlinks to current native handlers; shared chrome owns the scrollbar/grip. Zero native clamp insets while retaining the shared hard screen-clamp policy. Do not re-enable the native parent merely because its renderer is retained.

User confirmed the correction worked in game on 2026-11-18. The earlier frame-layer changes alone did not fix the absent hover. Keep the distinction between a working resize callback and a reachable mouse target in future native adapter work.

MessageLine uses explicit measured row heights for readable text, with text inset inside the row. Only unmeasurable restricted text retains the native text-driven bounds chain. Clear both row and text anchors when recycling/switching modes. Width/wrapping changes use the same clear-and-restore restricted-text guard as anchor changes. Acquired live rows stay hidden until the complete batch is positioned. ReadOnlyTranscript anchors measured rows at their content offsets instead of bypassing their geometry through text anchors.

### Compact minimized room tabs

Room buttons use the native 22-unit row and the effective title font in every button state. Normally allow eight units on each side, at least 44 units per button and one unit between buttons. Measure the actual title and visible unread digits. Use the shared gold light and the same `99+` cap as other unread counts.

Keep the selected room visible, scrolling the row or trimming its padding and width if needed. Fit the selected icon against the scrolling viewport. Fit each background room with its icon, name and count together. Use the player’s saved native order and the current room labels. Skip unavailable tabs. Keep a consecutive run of native tabs around the selection and stop admitting background rooms at the first one that does not fit. Keep the selection visible even when it comes later. Recalculate after resizing, font changes, group changes and unread changes. Tighten side padding before dropping a whole room. Budget the dots, hidden count and unread digits before placing the final buttons. The menu shows the current unread count next to each affected tab, including when just one tab is hidden. In tight spaces secondary actions move to the window menu. When a count moves, the old title stops pulsing and the visible title follows the current unread state and motion setting. The room list shows long custom names.

### Resize synchronization and minimums follow-up

UIManager:RefreshDetachedLayoutSize is the guarded detached-content geometry entry point. Shell size events, native size-owner events and both shared grip apply callbacks feed it. The active renderer must match the native frame, detached shell and actual parent; docked/rebound renderers reject stale notifications. Native Combat Log keeps its engine history, filtering and scroll offset; only its viewport/rail geometry updates immediately, with native text layout still marked dirty for the native refresh path.

The shared minimum width/height settings remain the baseline for all visible windows. Native frame bounds subtract the shared header height so the complete outer size agrees. RoomHeaderMinimumWidth supplies the same title/action calculation for Guild, Party and Whispers. Whispers people-list mode no longer reserves an invisible inline-tab row; actual inline conversation tabs retain their navigation/text allowance. Expanded people lists use the same minimum-height rule; hidden/unavailable room rosters do not impose it. Larger visible controls/text may still require more than the configured baseline. Maximize preserves both content minimum dimensions. Collapse animations remain exempt from expanded-size clamping.

Minimized tabs with no unread messages center their labels within symmetric padding and hide the badge without reserving its width. Tabs with unread messages keep a separate measured badge and left-aligned label.
