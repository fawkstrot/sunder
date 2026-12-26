# Sunder Auctions

Auctions is included in Sunder and enabled by default on WoW Forever. Use `/sunder auctions` to open it, or `/sunder auctions options` to change the watchlist, budgets, or enable setting.

## Read the scan results

1. Visit a faction city auctioneer. The pilot uses faction pricing and fees. Keep Blackwater and any other neutral market out of these trials.
2. Leave **Scan results** open. At recognized faction capitals it starts automatically and refreshes about a minute after each completed scan. At a faction auctioneer outside those capitals, use **Scan faction AH** once to confirm the market for that visit. **Pause refreshing** stops the loop. **Refresh now** checks the entire watchlist. Scans yield to the native Auction House throttle and pause around transactions.
3. The **Watchlist** ranks candidates first. The summary shows how many items were priced and when the **Last full scan** finished. Each priced row shows the asking price and quantity at the lowest tier and, when available, the next tier. If all items share a reason, look above the list for the explanation.
4. The selected item's details appear below the list. Even a single-line result has a 24-unit target. Click anywhere on a row marked with a chevron to bring that item's details above the list. If the row changes to a different item while you hold the mouse button, release and click the intended item again.
5. Choose **Back to results** to put the watchlist first again. The **Selected** label follows your item through changes in rank. Sunder restores its previous position on screen when the scroll range allows. Very dark accent colors appear lighter on the selected row and chevrons to keep them readable on the dark background.
6. Choose **Recheck item** to check just the selected item. If the selection changes while you hold the button, Sunder cancels the click. Review the selection and click again.
7. **Open in AH** requests a fresh native buy quote and fills the suggested quantity when the recommendation is still current. Check the actual price and quantity before confirming it in the native interface. A purchase changes the remaining recommendation. If a handoff waits for the Auction House, Sunder rechecks the market, available quantity and freshness first. If a refresh changes the item or replaces its quote while you hold down **Open in AH**, review the updated price and click again. Changing markets requires a fresh scan.

**Relist candidate** gives the planned quantity, total cost, resale target, deposit and downside estimate. **Vendor deal** shows what an NPC vendor pays for a lot priced below that payout. **Watch** explains what evidence is missing, and **Pass** gives the reason a trade failed a check.

**Open results and trade log** opens the main window. The settings page lists the effective watchlist even before a scan. The default watchlist includes cloth, ore, bars, leather, herbs, and Dense Blasting Powder. **Custom watchlist** accepts up to 16 commodity item IDs or item links separated by spaces or commas. Leaving it blank restores the starting list. A fresh market needs **three prior usable observations** at least 20 minutes apart for a relist estimate. The results show saved sample progress while refreshing. Each sample records the asking price needed to reach ten units. Under-supplied or incomplete searches may leave an item on Watch even after several scans. A below-vendor lot can qualify on the first complete scan if the item's vendor sale value is available and the trade meets the settings.

The model checks what the exact lot costs against a conservative recent reference and the cheapest stock that would remain after buying it. It estimates the 5% faction sale fee and uses the game's deposit quote. The default caps are 5% of available gold for one trade, 15% total recorded exposure and 10% cumulative recorded purchase cost per login. The default listing duration is eight hours and the minimum projected gain is 1s. Open **Show limits and listing settings** for these thresholds and lot size. **Minimum profit per lot** accepts amounts from `0c` to `1g`. Include the units, for example `2s 5c` for 205 copper. An unfamiliar item starts with a cap of five units. Current holdings, existing listings, or an open trade lot for the same item can reduce or block another purchase. Both profit scenarios assume every unit resells at the price shown. Use the Trade log to see what you actually earned.

The cumulative spend cap starts over on reload or logout. Recorded exposure and trade history carry across sessions.

## Record a real trial

The **Trade log** records the confirmed purchase after a Sunder buy handoff when the quantity and wallet debit match. It follows the lot through a verified listing and normal mailbox collection.

For a vendor deal, sell the lot to an NPC vendor and confirm the actual amount under **Record vendor sale**. This closes the lot without treating it as an Auction House relist.

1. **Prepare in Sell tab** fills the native unit price and all remaining units of the lot. Review the native price, duration and deposit and confirm posting. Sunder records the listing when the owned auction matches the lot. Each item can have one open trade lot.
2. Open the mailbox and collect auction mail normally. Sunder records identifiable paid sale receipts, including partial sales. Verified returns move the unsold stock back to Held once all outstanding sales are accounted for. Sunder never opens a mailbox or takes mail.
3. Use **Enter manually** only when an auction or receipt could not be matched, or to record a liquidation elsewhere. **Collected receipts to review** shows amounts that could be verified at collection but could not be assigned to a lot. For paid sales, enter running totals for the listing. Include the returned deposit in its own field and enter the sale proceeds after the fee and excluding the deposit. For an expired or cancelled listing, record every paid partial sale before closing the returned stock. Use `g`, `s` or `c` for money. A number without a unit means gold. For example, `97s 60c` and `0.976` are the same amount.

If a manual entry is rejected, the Trade log shows the reason in warm red and scrolls up if needed. Correct the same fields and try again. Incoming journal updates preserve the item, duration and amounts you are editing. Switching lots or hiding manual entry still closes that draft.

**Realized net** accounts for the purchase cost of sold or liquidated units and finalized deposit losses. **Cash difference** includes the full purchase and deposits paid, then adds back recorded proceeds and refunds. This can show cash still tied up when a partial sale made a profit on its own. The journal is local to your character and auction market. It retains up to 100 lots and retires the oldest closed entries as needed to preserve open lots.

## Learn from scans and sales

Candidates also create paper observations. With the watchlist left open, it checks again after 15 minutes and an hour to measure how many units are still offered at or below the original purchase ceiling. These observations measure available supply. Up to 80 candidate signals are retained per character and market.

The size recommendation uses finalized first listings from the previous 14 days and compares trades of the selected duration. After three comparable trials, it adjusts the next lot size using confirmed receipts with a payout timestamp within eight hours of posting. Automatic entries use the invoice timestamp derived from mail expiry, and manual entries use their recording time. Suggestions above five units require three profitable closed lots and a target price supported by those timely sales. If at least three settled trials add up to a loss or no gain, the next suggestion is capped at two units.
