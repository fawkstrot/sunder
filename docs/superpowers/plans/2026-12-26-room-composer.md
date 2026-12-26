# Room replies and the typing cursor

**Goal** — Remove the repeating audience prefix and its width in a conversation whose address the player can see. Preserve the native draft, recipient and send path. Use a short gold accent to locate the insertion point.

## Starting point

Work in the same task checkout after 034fe4b. The synthetic Mira Dawn conversation consumed 96 of 448 units for the native prefix. In a narrow Guild window a manual cross-realm whisper reserved 190 units for the address even though Blizzard clipped the label. A change of focus can also leave another conversation's unsent reply in the room's usual editor.

## Ownership and sequence

1. Cover recipients, focused and parked drafts, clipped labels, hidden selections, borrowed editors and cursor lifetime with Lua 5.1 tests. Keep the Trade gain and the existing native binding tests.
2. Keep the editor assignment in UIManager. Let RosterRoom supply its own configured audience. Ask Whispers about the current conversation, selected row, verified target and editor loan. Avoid claiming a private draft on behalf of another destination.
3. Keep header and suffix presentation in the shared edit box. Refresh at native header updates, focus, routing, parent and selection changes. Use a compact visible destination in General or on overrides, unknowns and hidden selections. Preserve active language hints.
4. Decorate only valid visible caret geometry. Let the native caret blink normally. Settle quickly, respect motion settings and retire work when focus or ownership changes.
5. Check actual simulator images in both styles for ordinary and narrow replies, Guild, Party, Raid, subgroup, General and explicit destinations. Run the 13 focused roots, full suite, named simulator suite and smoke scenarios. Obtain independent reviews of the combined changes. Fast-forward clean local master, package, back up, install and compare both folders. No remote release.

## References

- The local Forever source at 3d8abb1 (1.60.1.70959) predates the [Forever mirror](https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/version.txt) at 1.60.1.71619. [ChatFrameUtil](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua) focuses the input before [UpdateHeader](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua) resolves smart whispers, channel changes, clipped names and language. Retain the native methods and read the final presentation.
- The [SimpleEditBox API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua) and [native input templates](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.lua) inform the cursor and focus handling. EllesmereUIChat 10.2.3 uses focus callbacks and avoids reapplying fonts in the header update. Use existing Sunder hooks, keep native text and avoid a second input surface. Synthetic rendering cannot certify live blink timing or protected key handling.
