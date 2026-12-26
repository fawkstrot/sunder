# Room input and the next Forever Alpha

## Outcome

Pressing Enter in selected Guild Chat must reveal an editor. An explicit Trade contact must activate that seller’s conversation once it is confirmed. A native channel command should take the player to the corresponding view with the cursor ready. Keep one native caret and an accurate recipient. Preserve other drafts, saved bindings, filters, room order and history.

## Evidence and constraints

- Baseline `cfb891b` on `codex/overnight` reproduced a missing editor on the first Guild slot. Reserving the same slot in a simulator fixture made the symptom disappear. The earlier multi-room fixture allocated Party first. Run both orders.
- Compared the local Forever mirror at `3d8abb1` (1.60.1.70959) with [Forever](https://github.com/Gethe/wow-ui-source/tree/forever/Interface/AddOns) 1.60.1.71619. These are community source snapshots. In [VoiceChatTranscriptionFrame.lua](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrame/Shared/VoiceChatTranscriptionFrame.lua) the third editor can have activation disabled. [ChatFrameUtil.lua](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua) honors that flag. The allocator in Blizzard_ChatFrameBase/Shared/FloatingChatFrame.lua only checks reservations and activity. Leave the receiver, subscriptions and voice flag alone. Test the shared layout owner with a usable native box, a parked draft and repeated Enter.
- [Blizzard’s editor](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua) resolves localized aliases and numbered channels in HandleChatType. Autocomplete can resolve a tell without going through that method. Observe confirmed destinations, never intercept secure commands or submit text. Distinguish a bare command from an outgoing line. Test partial, unavailable and ambiguous targets, a confirmed character, a subgroup inside Raid, changed focus and combat. The generated ChatInfo API describes native sends. Sunder adds no send call.
- Compared the installed EllesmereUIChat 10.2.3 EUI_Chat_EditBox.lua presentation hooks. It defers work out of native activation to avoid interfering with secure chat state. Reuse Sunder’s own UIManager and per-box observers, with identity checks after deferral. No third-party code or dependencies added. Also check the [WIM 3.19.7 release](https://github.com/Legacy-of-Sylvanaar/wow-instant-messenger/releases/tag/3.19.7) for the risk of hiding input during a send.
- The previous Trade action selected a contact without opening input. Confirm the current request and exact live recipient after native placement and preserve unrelated focus or text. The reported extra cursor mark comes from a decorative line. Verify no artwork crosses typed characters in the narrow editor as well as a full-width field.

The follow-up hover report extends the same visual check to native links. Forever’s [chat handler](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrame.lua) supplies the whole rectangle. [Native dialog links](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_StaticPopup_Game/Mainline/GameDialogDefs.lua) position a tooltip relative to its lower edge. EllesmereUIChat 10.2.3 in EUI_Chat_Links.lua uses the payload for tooltips. Keep click and tooltip ownership independent of decoration. Test a translucent background behind glyphs on the exact hit region, with no line, protected bounds, a wrapped link and cleanup on leave or reuse. Compare Chat, Guild announcements and Trade offers.

The five custom fields without a native input template are roster search, Guild directory search, Trade search, message search and practice reply. Match the roster’s resting tint through one WindowManager helper. Check idle and active Trade search, search history, the roster, the directory and a selected practice reply in both themes. Leave native templates and the user’s message editor colors alone.

The first-slot tests restrict fallback to a free permanent Combat Log editor. Never take General for this purpose. Keep a parked draft with its room. On a true slot teardown, prevent the old channel or its text from reaching the next occupant. When a different party forms, retire the previous group’s draft through the actual editor, including when combat defers cleanup. Test a first-use paste, duplicate recipients, slot reuse and a public command from native Reply.

## Delivery record

[Alpha 10](https://github.com/fawkstrot/sunder/tree/v0.10.0-alpha.10) passed the checks below and was installed on Forever. See the [local record](../../CONTEXT.md), [upload receipt](../../RELEASING.md#upload-history) and [CurseForge file](https://www.curseforge.com/wow/addons/sunder-forever/files/10615679). Native chat input and delivery remain live checks.

## Execution and checks

1. Drive Enter and Blizzard parsing in an isolated Forever suite with synthetic guild, group, whisper and seller identities. Require visible, focused typing in the intended view. Reproduce stale focus on the base before changing the owner.
2. Fix explicit room selection, including an already active Guild Chat subtab and the disabled-editor case. Keep passive restore and incoming messages passive. Route approved native destinations through existing room controllers. Test cancellation, occupied drafts and immediate typing after a space.
3. Activate confirmed Trade contacts with the offer still attached. Inspect compact and regular input, the native cursor, the Raid subgroup address and the seller pin after opening and on return. Compare standalone and Ellesmere images with independent review.
4. Reconcile player and development guides, context, both manifests, news and curated notes with every local change since Alpha 8. Freeze the combined candidate. Require two focused and full runs, clean named simulator cases, baseline-matched smokes and independent code and image review.
5. Fast-forward clean local master. Build both archives, dry-run, back up, install on Forever and compare every delivered file. Check the remote and release metadata before pushing the reviewed branch and annotated tag. Check CI, rehearse the draft, compare assets with the tag, then request one manual CurseForge Alpha upload. Record the result and public availability separately from in-game checks.

## Release validation after the Linux check

Preserve the pushed Alpha 9 tag and its failure record. Use the exact filename from Git in the composer fixture. Repeat both Windows and case-sensitive Linux suites on the combined source. Advance to the next unused Alpha with the same player changes, compare both packages with the prior candidate, and repeat step 5.
