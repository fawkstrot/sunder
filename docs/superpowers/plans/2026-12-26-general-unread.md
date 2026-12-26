# General unread placement

**Goal** — The player chose A at `25be30d`. Read the header left to right as the bubbles, 42 hidden updates, General and 99+ unread lines in General. Show each number only for its own source. Keep the width, click actions, saved order and shared gold styling.

## Layout decision

- The [Forever mirror](https://github.com/Gethe/wow-ui-source/blob/forever/version.txt) reports 1.60.1.71619. The local source at 3d8abb1 is 1.60.1.70959. Both define [region anchors](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua#L22-L26). [FloatingChatFrame](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L72-L77) can constrain native text separately from the tab width. Keep native text and selection intact. Avoid reading new restricted values.
- EllesmereUIChat 10.2.3 in `EllesmereUIChat_Tabs.lua` around lines 619–634 and 839–840 uses inset anchors relative to the tab art. Sunder already has a width owner. Use the existing right padding on the actual tab so a fitted title can replace the native one. No new art, code dependency or copied implementation.
- `RoomAccess:HasRoomShortcut` identifies the docked General tab even after reordering. The room shortcut keeps the aggregate and separate clicks. `ChatTab:UpdateTextLayout` owns the native count and label anchors. Retain shared measurement, room admission, font sizing, pulse and count reset policy. Leave other native tabs as they are.

## Checks and delivery

1. Reproduce adjacent numbers in both simulator themes, then make regression and named simulator checks fail on the original order.
2. Change the native anchors only. Test one-digit, capped and absent counts, return to General, overflow, saved order, narrow and large type. Compare actual renders with matched baselines, including hover.
3. Require repeated focused and complete tests, named cases, smoke checks and independent code and image reviews. Fast-forward clean local master, package, back up and verify the Forever install. Leave game input and publication untouched.
