# A clearer Trade search field

**Goal** — Make search recognizable in the existing toolbar and keep each seller’s offers easy to follow. Keep one Trade board and one real input. Preserve the handoff to Whispers.

## Evidence and ownership

Work from 62057ec on the combined task branch. At 642 units the original field puts the hint just six units inside a dark fill, without an icon or edge. The separate expanded-post comparison is awaiting a layout choice. Leave that geometry unchanged for this pass. Compare the same synthetic sellers in each theme. Use the 15-minute view and repeat with Compare, Back, Clear and the five-minute indicator visible together.

- [Forever’s search template](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.lua#L175-L202) changes the search icon on focus. [The EditBox API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua) exposes text insets and focus. Local reference 3d8abb1, build 1.60.1.70959, predates the 1.60.1.71619 mirror. Retain existing native callbacks and test against the Forever simulator.
- EllesmereUIOptions 10.2.3, `Nameplates_Options/AuraPositionEditor_Options.lua`, reserves edit space and varies the border on focus. Its load order and appearance are optional. Use Sunder’s own artwork and the active accent. Sunder’s `MessageSearchView.lua` leaves four units between the caret and hint. `RosterRoom.lua` uses the same magnifier. Reuse those cues without moving either control.
- `TradeView.lua` owns this toolbar and the result geometry. `TradeBoard.lua` owns the offers. Leave posting, Whisper routing, inventory, native channel subscriptions and the settings window alone. No new controls or settings in AceConfig, Blizzard or the Ellesmere shortcut.

## Implementation and checks

1. Reproduce the missing cue through the Trade view regression and existing simulator comparison case. Prove search still accepts a link, player names and a multi-word query. Check the independent native chat draft.
2. Reserve the glyph and hint before measuring text. Change only color on entry and focus. On exit, hide and reuse restore the appropriate appearance. Check an empty focused field, a pasted item, typing, clearing and an active comparison.
3. Use the focused command in [Testing](../../TESTING.md) and the full suite. Confirm both results twice on stable files. Run the named simulator cases and compare six scenarios with a fresh baseline. The coordinator and an independent reviewer inspect actual standalone and Ellesmere captures at 1×. Include 20-unit message type, narrow controls and a return from Compare.
4. Verify one reviewed revision, both ZIPs and a backed-up Forever install against local master. Live pointer targeting, paste and input restrictions remain separate observations.
