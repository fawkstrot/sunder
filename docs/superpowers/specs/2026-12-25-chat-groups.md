# Chat tabs and shared windows

The window is identified by the tabs that are in it. There is no named container to create, manage or delete. The player wants arbitrary combinations including Combat Log and other native tabs. General remains the home of Blizzard’s dock.

## Interaction

- A single title has no selection rule. More than one eligible tab, including overflow, gives the selected tab one rule. Keep unread counts and pulses, watches and all sub-navigation independent. Each icon travels with its title, including the separate room shortcut on General.
- While expanded, show collapse up and down. While collapsed show one reverse arrow. On floating rooms the minus remains last. Preserve the shared clip, header alignment, motion options, lock behavior and utility close controls.
- Drag a room title over another visible header to join. Drag a tab to reposition it, move it to another window, or separate it. Indicate the destination and insertion before release. Blank header space moves the window as a unit. Crossing a body alone cannot join rooms. Keep the destination geometry, tab order and current room identity clear. Use the shared compact overflow pattern.
- The player chose group-wide minus. Return all members to General and discard the group. Pop out brings back the selected tab alone. Leave one remaining member at the shared location without residual group UI. Persist independent floating arrangements per character and profile across reload.
- Reuse the actual content, filters, drafts, selection and input routes. Never duplicate chat receivers, claim input on load, read hidden posts or mix personal and sample state. Leave unavailable rooms available through their existing paths when eligible. Validate members, profile, lock and combat before committing and cancel stale gestures.
- Move an accepted Trade (Local) delivery only when the live board and setting permit it. Identical messages in other channels stay. A local number alone is insufficient.

## Unread treatment

The player selected a soft glow behind the number. Keep the digits snug beside the title and omit the proposed middot. A read tab returns to its usual label and width. Combine the glowing gold frame from the floating Whispers comparison with the count above the stack. Show the number of pending messages across pages. Preserve click, dismiss, favorite and queue lifetimes. Pulse the edge while alerts are waiting in Normal motion. Text stays still and Reduced and Off keep a steady accent. Prefer accessible messages and paging in a gap too small for the total.

These additions must pass alongside the original twelve behavior checks. Confirm the chosen look in the actual standalone and Ellesmere windows.

## Approach

A second native dock would compete with Blizzard’s saved dock and risk changing its subscriptions. Rebuilding conversations in synthetic panes would duplicate ownership of editors and unread state. Keep each actual window and switch which one presents the shared geometry. Stable member identities carry order across loads. General keeps native docking, and the native combat log always owns history, paging and filters.

## Evidence and verification

The local Forever mirror is 1.60.1.70959 at `3d8abb1`. The [current mirror](https://github.com/Gethe/wow-ui-source/blob/forever/version.txt) reports 1.60.1.71619. [FloatingChatFrame](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L1297-L1342) finalizes drags with scaled cursor coordinates and the primary dock. Its [insertion check](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L2311-L2346) uses the tab midpoint. The [generated frame API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua) identifies protected movement and potentially restricted values. Exercise scaled input, interrupted drags, unavailable coordinates, combat, slot reuse and release outside a header.

[Details!](https://github.com/Tercioo/Details-Damage-Meter/blob/master/classes/class_instance_snap.lua#L170-L254) resolves saved window references separately from live links. [AceGUI TabGroup](https://github.com/WoWUIDev/Ace3/blob/master/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua#L184-L188) separates selection by stable value. Use the patterns only. The former targets other client versions and is all rights reserved. Ace3 has its own redistribution terms. Neither establishes live Forever behavior.
