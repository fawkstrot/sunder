# Guild continuity and interaction feedback implementation plan

Use the Superpowers executing-plans skill. Keep the work together on the combined Alpha 7 base. The coordinator owns integration, measurements and acceptance.

**Goal**

Protect Guild conversations across world transitions, remove the automatic use of Blizzard's shared popup list, make actions and the idle Party and Trade icons readable on first display, and route regional Trade and its unread offers consistently through a compact header.

**Architecture**

RosterRoom owns bounded replay. GuildChat verifies identity and subscription before repair. WindowManager owns shared input, typography, button state and highlight rules. Feature adapters identify visible labels and eligible actions. Use an inline history review action, leaving the Blizzard dialog and Discord systems alone.

**Tech stack**

WoW Forever Lua 5.1, Sunder's CLI and regression fixtures, wow-ui-sim, standalone and Ellesmere.

**Spec**

Follow [module invariants](../../AGENT_INVARIANTS.md), [window behavior](../../WINDOW_MANAGEMENT.md) and the following acceptance cases. Keep the title face, bronze rule, class colors and the contrast between selected and hovered tabs. Preserve existing unread behavior outside Trade. Count new offers and changed terms when the board is open in the background. Protect drafts, live arrivals, existing bindings and separate character histories. Never guess the guild of a historical line.

## Evidence

The Forever mirror at [2b3f093](https://github.com/Gethe/wow-ui-source/tree/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns) matches the 1.60.1.70959 snapshot at the inspected sites. [Guild Control](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_GuildControlUI/Blizzard_GuildControlUI.lua#L22-L58) walks the [shared popup list](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_StaticPopup/StaticPopup.lua#L450-L462) before storing its update callback. Its Discord setup and status checks match the four reported restricted calls. A [Forever report](https://us.forums.blizzard.com/en/wow/t/settings-search-for-discord-gives-addonactionforbidden-isuseroauthed-blamed-on-an-addon/2430352) describes the same sequence. A diagnostic count does not identify the original insecure write. Keep the keybinding definitions and the protected warning intact. Avoid adding automatic shared dialogs, overriding Blizzard handlers or querying Discord.

[ScrollingMessageFrame](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_SharedXML/ScrollingMessageFrame.lua#L10-L35) appends older lines at the back. Test both its retained entries and actual visible text. Compare [AceGUI's tab handling](https://github.com/WoWUIDev/Ace3/blob/10daff5768c546e95b19fbfad8e966ce02fd96b2/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua) and Blizzard's SimpleButton and SimpleFontString APIs. Keep state on the visible labels without changing their font on hover. No third-party code is needed.

[Forever’s channel handler](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua#L324-L351) checks the channel ID or the uppercased base name. [TextToSpeechFrame](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrame/Shared/TextToSpeechFrame.lua#L917-L923) shows how to look up the channel. Use the generated ChatInfo channel fields. Verify arguments 7–9, 11 and 12 independently of a localized display label. Questie Forever 12.22.0 preserves the channel argument positions in `Modules/QuestLinks/ChatFilter.lua`. No code was copied. Preserve the [native dock’s selection buttons](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L2654-L2748) and use the current order and font metrics. Verify exact fits and hidden counts around each transition. This follow-up expands the hard gates without changing the original ten-point scale.

### Task 1 — Protected actions

- [x] Expose the automatic dialog and keyboard calls with archive and chat spacing tests.
- [x] Offer history review once without registering an automatic Blizzard popup. Keep recording and handling all three review destinations.
- [x] Park the transcript keyboard frame in combat, even after a consumed shortcut. Exercise first registration, focused input and recovery.

### Task 2 — Guild history

- [x] Reproduce notice-only saves, emptied native slots and logout before replay finishes in the Guild fixtures.
- [x] Preserve eligible recall, repair a verified receiver once and retain new arrivals without duplicating old lines. Test invalid ownership, opt-out and explicit clearing.
- [x] Follow up on independent review. Check ownership on arrival and distinguish an entire replacement chunk from an intact one, including a same-second repeat after a startup notice.
- [x] Leave historical entries without a verified guild in the separate character log. Do not import them without an explicit choice.

### Task 3 — Shared presentation

- [x] Measure idle Party and Trade icons before any interaction and after hover, activation, resizing and reuse. Distinguish solo Party from active Party and Raid.
- [x] Fit the My zone hint and show the available level interval in Near my level, bounded by the level cap. Recheck both at large title sizes.
- [x] Test Guild's actual visible stats, charts, directory, Activity and actions before changing hover. Keep passive labels passive. Reset recycled and disabled controls.
- [x] Emphasize the guild name using the configured title face, an accent and bounded sizing. Test long names, First new, narrow widths and large type.
- [x] Inspect and correct missing cues on shared rows, button actions, Whispers tabs and Trade seller details while preserving tooltip, input, selection and unread semantics.

### Task 4 — Regional Trade and tab overflow

- [x] Accept official Trade in General. When the event ID is zero, require the current slot, matching name, Zone type and official Trade ID. Keep uncertain messages in General and count decisions without saving their text.
- [x] Count distinct new offers and changed terms from others while Trade is open behind another room or collapsed. Retain the separate watched star and clear stale counts on read, close, removal and expiry.
- [x] Reserve a measured vertical three-dot menu and count, tighten horizontal padding before omitting a whole tab, and keep native order and selection. Test transitions through one hidden entry and verify live counts in the menu.

### Task 5 — Delivery

- [x] Run focused and complete CLI tests, simulator cases and smoke comparisons. Render actual scenes at normal and constrained sizes in both styles. Inspect base and final images directly, including restored chat and pointer state transitions.
- [x] Update guides, changelog, validation results and context. Freeze and independently review code and images. Run the log checker and keep only verified gains.
- [x] Check both local packages and the Forever dry run. Back up and verify the authorized install. Keep live play, publication and simulated evidence distinct.
