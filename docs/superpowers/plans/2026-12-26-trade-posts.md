# Indented Trade posts

**Goal** — Expand a seller and see where their offers stop. Use the selected design A. No numbering or additional cards. Start at e7053e1 on the existing task branch. General’s native unread count and hidden room total are independent of this layout.

## Evidence and design

- At 564 and 352 units, a post on the original board starts eight units from the list edge, only three beyond the seller’s name. A full-height line on that edge is too close to the next seller’s arrival mark. Move the post button and its content in together. Preserve the right edge. Give the timestamp its own short branch so stacked times follow the same pattern.
- The [Forever list view](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/Shared/Scroll/ScrollBoxTreeView.lua#L133-L140) accounts for indentation when placing a child. [Region sizing](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua#L126-L180) allows offsets relative to another region. The local 1.60.1.70959 mirror at 3d8abb1 predates the 1.60.1.71619 reference. Both support this pattern. Keep the existing fixed pool and a single block of at most eight posts.
- EllesmereUIChat 10.2.3 in `EllesmereUIChat.lua` around lines 790–802 anchors a thin divider to both ends of a side panel. Use passive Sunder textures on each reusable post, with no code or assets borrowed and no new mouse targets. Verify the rule in both themes and with long posts.

## Work and acceptance

1. Reproduce the flush edge and clipped first line at large fonts. Extend `test_trade_view.py` and `15_trade_board.lua` before changing `TradeView.lua`. Compare fresh identical data with the chosen preview.
2. Inset each post by 20 units or 12 below 390 units of list width. Wrap the pitch and place controls within that width. Align the branch with the age. Leave the following result at the list edge. Preserve the exact post selected for a whisper.
3. Reserve the seller, actions and first line before allowing a stacked toolbar on a short board. Retain normal padding when there is room. Never resize the player’s window as part of disclosure.
4. Repeat the focused and full suites, run the isolated simulator and check both hosts. Inspect one, two, three and eight posts, hover, wrapping, return from Compare, compact displays and reflow. Require independent reviews before a verified local handoff. Real pointer and message delivery remain separate checks.
