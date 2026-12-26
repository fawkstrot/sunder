# Trade

Open the board with `/sunder trade`, right-click the minimap emblem and choose **Open Trade**, or use **Chat → Trade**. You can also right-click the bubbles beside General to find Trade even when the board is empty.

If you also named a custom group Trade, the bubbles menu calls it **Whisper group: Trade**. A second one gets **(2)**. Look for **Whispers: Trade** if you renamed the main Whispers room, or **Detached: Trade** in Windows if you have a separate native tab by that name. These labels help you choose the right window without renaming anything you saved.

## Keep Trade open

Outside combat, drag the unlocked title of a separate Trade window onto another floating chat header to [share a floating window](WINDOW_MANAGEMENT.md#share-a-floating-window). Release at the insertion mark. Drag a tab to move it alone or use blank header space to move the whole window. The up and down arrows collapse the window toward either edge. One reverse arrow restores it. Both directions are available in **Window menu → Arrange window** when space is tight.

General stays in the main window. Drop the Trade tab on General’s header to move just Trade there. The rightmost minus returns **all** tabs in the floating window to General and forgets their shared layout. Select **Trade** beside General and choose **Pop out room** to float only the board.

If you left Trade open, Sunder restores the window or tab on login or reload. If you’re in combat, it waits until combat ends. You can select another room while you wait. Trade still returns in the background without taking over your selection. The board starts empty and collects fresh posts. In small windows, a short message tells you whether you’re outside Trade, waiting for offers or looking at an empty set of results. Make the window wider or taller for more detail.

## Post to Trade

Outside combat, select the **Trade** tab or click the floating board’s title. Press **Enter** to open WoW’s chat field below the offers. Check the channel name and number beside your text. Regular Trade might be channel 7 on your character. The board can display Trade (Services) and Trade (Local) posts. New posts default to regular Trade. Press **Escape** to cancel.

If Sunder can’t verify the channel, it shows **Regular Trade unavailable. Check Channels.** A narrow board can shorten this to **Trade input unavailable.** Open WoW’s Channels list to confirm you’ve joined it. If the channel changes or disappears while you type, Sunder keeps your unsent Trade draft for this session. This also covers a switch to a different regional channel with the same number. Once regular Trade is available, select Trade and press Enter again to review the draft and destination. Your General draft stays separate. Sunder never redirects the post to Say.

The slash key still opens General. If you type a channel command such as `/7` in the Trade field, check the new prompt. An unfinished command draft stays separate. Plain Enter returns to regular Trade. Select the same manual channel again in the empty field to resume its draft. A command for a different party or guild cannot restore a previous group’s text. If the group is unknown or changes while you type, Sunder blocks the message and clears that field. Wait for the roster to load and select the intended group again. Reloading or resetting the profile discards these temporary drafts.

## New offers

While Trade is open behind another tab or collapsed, the name and gold count pulse for new offers and changed terms. With reduced motion or motion off the count stays steady. Two different prices from the same player can count as two, even when you see one row. Your own offers, identical repeats and **Other** stay quiet. The count drops when offers expire or you hide the seller. Reading or closing Trade clears it. The star for watched items has its own review state.

If the tab is hidden, select the three dots on the header. The number beside the dots counts hidden tabs. Look beside Trade in the list for unread offers.

## Find an offer

**All** shows one row per person. Recognized offers come first. Conversation and unclear posts appear below them, labeled **Other** when there’s room. If a seller replies “thanks” after listing a bag, the bag stays in place. Click the post count to read both messages, or choose **Other** to see the latest matching replies.

A new matching offer moves that person to the top automatically, even while you hover. **New** and a gold edge stay for 30 seconds from the first time Sunder sees the offer. On Normal the text slides in at the top and the edge pulses briefly before settling. Reduced and Off keep the cue steady. If you scroll down, new offers arrive above you without moving your place. Returning to a recent offer restores the remaining time without replaying the animation. Reposts keep the original deadline. Changed terms get a new one.

The offer comes first, followed by the player’s name in their class color when known. A crest marks a confirmed guildmate. Look beside a name for a down arrow. If there are several posts, the count includes all the seller’s distinct retained posts. A repeat updates the age and the repeat count in the tooltip without moving the row. A changed price, quantity, item variant or web address can create a separate post. Click the arrow or count to expand the player’s recent posts. The offer you chose comes first. A thin bronze line connects the indented posts to the seller, with a short mark beside each time. The next seller returns to the left edge. Click the heading to collapse the posts.

Ordinary spacing and capitalization changes count as repeats. Web addresses and Discord invites keep their exact capitalization. Inside a seller’s posts, hover over a linked item, spell, enchantment or address. Sunder lights up the background behind the target when the client supplies its bounds, even with hover tooltips off. Select a recognized address and press **Ctrl+C** to copy it.

- Click inside the **Search** field, including the magnifier, to type or paste an item link. The field brightens on hover and takes your theme color when focused. Press Escape to stop typing and keep the results. Search looks for every word you type, in any order, in the person’s name and visible post text. Try `ore 20`. An older offer can match even if the person has since advertised something else.
- **Selling** finds sellers. It recognizes WTS, `[Selling]`, `WTSx10`, a price with OBO and questions like “Anyone buying cloth?” **Buying** finds buyers, including `WTB`, `[Buying]`, `WTBx5` and “Anyone selling cloth?” If one player has ads on both sides, switching filters shows their latest matching post on each side. **Services** uses clues such as “your mats”. An ad can belong to several categories. For example, “WTS ore, also paying for cloth” appears in both lists. A seller adding “buy now” to an offer still appears only in Selling.
- **All** includes uncertain offers such as WTT, LF and `[Ore] 15g`. A bare `[Ore] 15g?` or a price check goes below offers. An explicit `WTB [Ore] 15g?` still counts as a request to buy. Unusual wording can fool the filters.
- Switching categories preserves the search, pasted item and time range. Select **Clear** to reset the category and search. Select **5m** to restore 15 minutes. In a narrow or short window, select the current category to open the list of filters.
- **Compare** shows offers across categories. The number counts different players with recognized offers for that item in the selected time range, excluding hidden players. A question quoting the item stays in search without adding a competing offer. Expand the posts to compare individual items when several are linked. You can also paste an item link into search to keep your current category. Both match the exact item ID. Different bonuses or gems can share that ID, so check each link, quantity and price yourself. **Back** restores your search, category and place in the earlier results, even when Compare changes the height of the toolbar.

## Watch an item

Click the star on a single-item row or expand the posts and click the star beside the item you want. A filled star means you’re watching that item. Sunder saves the item ID on this character. Click the star again to stop, or use **Stop watching** in the Trade window menu even after the posts expire.

A star on Trade signals a fresh linked offer. Repeats and messages classified as **Other** leave it quiet. After you star an item, select **Watched** in the filters to see matching offers. As you scroll, visible results clear their part of the signal. Check your search and time range if the star remains.

## Find guildmates

In [Guild → Activity](GUILD_CHAT.md#activity), **View offers** opens Trade outside combat with just your guildmates’ offers. The count includes each confirmed advertiser with an active offer once and excludes hidden players and chatter. This shortcut clears your search and restores the full 15 minutes. Choose **All** to see other players again.

## Reply to an offer

Outside combat, click an offer to open the seller’s character conversation in [Whispers](WHISPER_HISTORY.md). If you’ve talked before, you’ll see your existing chat. Sunder pins one private line above the messages with the terms you clicked. It sends nothing, adds no message to your history and leaves your draft alone.

The seller’s window expands if it was folded. Start typing right away or continue your draft for that character. If you dismiss the field, press Enter while that conversation is selected to resume.

When switching to Whispers hides Trade’s search field, focus can move directly to the reply. If you’re still typing in a visible search field or another conversation, Sunder leaves it alone. Finish there first, then select the seller and press Enter. Check the recipient of any unsent draft before sending.

For example, if you clicked a listing for 15g and the seller posts a new price of 20g, the pin still shows 15g. To switch offers, click the seller’s post count in Trade and choose **Whisper** on the listing you want. The pin disappears when the offer expires or you hide the seller.

- Hover over the shop icon to read the full offer and its age if the line is too short.
- Click **Trade** on the pinned line to return to the board. In a narrow window, look for the shop icon with the **Back to Trade** tooltip.
- Click the **×** at the right of the line to hide the offer without hiding the seller. The gold shop icon beside the seller’s name can hide or show the line. In a detached conversation, or when a filter hides the seller, look for the shop icon at the top of the conversation.

## Player actions

Right-click an offer for player actions. Selecting an offer or opening this menu sends nothing.

- Outside combat, **Whisper** opens the same conversation and pins the offer. Check the recipient and text before you send.
- **Invite** appears when you can invite that player. Choosing it sends a group invitation.
- **Copy player name** opens the name for **Ctrl+C**.
- **Hide from Trade** removes that player’s listings from ordinary results and from recent Trade offers on Guild member cards.

You can also use **Hide** or **Restore** on the first expanded post. To undo a hide, choose **Hidden**, right-click a current post and select **Restore**. A hide can outlast the person’s posts for this session. It leaves WoW’s ignore list unchanged.

## What happens to General

Trade starts enabled and collects eligible Trade lines that reach General, even while the board is closed. Sunder accepts Trade and Trade (Services) using their native zone channel IDs. If the message carries zero instead, Sunder checks the current official channel record for that slot and name. For a confirmed regional channel, one name can include a language and shard number that the other omits. A name like **Trade - English 44** or the number beside it is insufficient on its own. The localized channel tag can vary, and another channel in your local slot 2 stays separate. Sunder leaves your channel subscriptions alone. If the board is empty, check that you can receive Trade in General. Recent posts can remain after you leave the channel.

Sunder also accepts official **Trade (Local)** posts. When the message lacks a standard Trade zone ID, the channel name and slot must match a current official zone record with a positive zone ID. Any nonzero ID on the message must match that record. The English name can include a city, as in **Trade (Local) - Ironforge**. If both names include a city, the cities must match. If only one name includes a language and shard number, the client must confirm that the channel is regional. Other languages for this local channel remain unverified. Mentioning Trade in General, LocalDefense or a yell leaves the message where it was.

By default, **Move Trade messages to the board** hides accepted lines in General while Trade is open, including when collapsed or on another tab. This includes posts hidden by your board filters. Moving Trade to a tab beside General keeps the board open. Choose **Close window** from the floating window menu or **Close room** from the mounted room menu to resume normal display in General. Turn the option off under **Chat → Trade** to see future lines in both places. Other tabs keep their usual routing.

The board accepts plain text and supported formatting, including balanced colors and complete item, profession, spell and enchant links. It skips malformed or unsupported markup and lines it cannot verify. In those cases Trade leaves General’s normal handling in place. The board checks WoW ignore and line censorship status and Sunder’s message blacklist. Other chat filters may handle a line differently.

If a regional line stayed in General, `/sunder debug` shows the current session’s Trade filter totals. **Resolved** counts accepted lines identified from the channel record. **Moved** counts Sunder’s decisions to suppress a line in General. An earlier filter can prevent a line from reaching Sunder. **Closed** and **off** mean the board received a line but General kept it. **Unknown**, **unsafe**, **rejected** and **errors** leave General’s normal handling in place. **Selling** and **Buying** count accepted lines matching each direction before search and grouping. One line can count in both, and a repost can count again. These totals contain no messages or names and reset on reload.

## How long posts stay

Choose **Last 5 minutes** in the window menu to narrow the list and Compare results. Click **5m** or choose **Last 15 minutes** to restore the full range. The shorter view keeps older posts available when you expand a player’s posts.

The board keeps up to **250 people** and **eight distinct posts per person**. Each post expires **15 minutes after its last appearance** and may leave sooner at capacity. Reloading, logging out, disabling Trade or changing profiles clears the board and its hidden list. Your window can reopen with an empty board.

The separate [conversation log](WHISPER_HISTORY.md) can retain ordinary Trade messages after they leave the board. Hiding a person or clearing the board leaves that history intact. Use `/sunder history` to review saved messages.

Live checks on WoW Forever are pending for the posting field, channel changes during typing, channel delivery, filter interaction, link clicks and opening a whisper with a draft already in progress.
