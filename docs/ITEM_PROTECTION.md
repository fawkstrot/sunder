# Item protection

Open **Item Protection** or use `/sunder items`. The summary separates saved copies from active native locks. **Protect a bag item** identifies a copy by bag and slot. Check **Saved copies** for its status. Uncheck a copy to remove its protection.

If you see **Enable item protection (Unavailable)**, the checkmark shows your saved preference. This client lacks the native controls Sunder needs to lock items. **Protect a bag item** is disabled. You can still review saved copies and remove them from the list outside combat.

When protection is enabled and a saved copy lacks a confirmed active lock, choose **Needs attention** to see the reason for each affected copy. This view is read-only. Choose **All copies** to manage protection. The filter disappears when the last issue clears.

Saved copies with the same name get numbers such as **#1** and **#2** in both views. These numbers can change when you add or remove a copy. Check the bag and slot when available before unchecking an item. Protection follows the individual item even if its number changes.

**Lock not confirmed** means the saved protection request has no verified active Sunder lock on that copy. Removing the request does not release anyone else’s lock.

**Checking item location** means the bag scan could not verify the copy’s location. Only a complete scan can report that a copy is absent. The padlock tooltip updates if a bag slot changes under your pointer. If the item or action changes during a click, Sunder cancels that click.

**Bag padlocks** offers **Off**, **On hover** and **Always**. Saved copies keep their badges when padlocks are off. **Show protection in item tooltips** is independent. Changing either control leaves the saved items and native locks intact.

To use the shortcut, assign **Toggle protection for the item under the cursor** under **Key Bindings → Sunder**. The same action is available through `/sunder protect`. The previous binding still resolves. Internal chat editor actions stay out of the normal binding list.

Point at the bag item or its padlock. If you move from one copy to another, the shortcut applies to the copy under your pointer. Sunder checks the tooltip owner, bag, slot, item identity and saved state again before acting. Clear any item on your cursor first. If the item moved, the button disappeared or another tooltip took over, hover over the item again.

The established strict native lock remains the only shipping mode. Protection is saved per physical item GUID. Unprotect a copy before using, moving or equipping it. Foreign locks and replacement items in stale slots are never unlocked.

The separate disposal-only preview, developer pickup-check controls and their settings sections were removed at the user's request on 2026-11-14. Existing protected records and lock controls are preserved; obsolete experimental mode fields have no effect on strict lock acquisition. No saved-account files are edited by deployment.

The previous use/pickup unlock exception allowed destruction in a live test and remains removed. Selective protection research is recorded historically in CONTEXT.md; no experimental safety behavior is enabled. Ordinary strict pickup blocking was observed previously; universal vendor/trade/destruction coverage is not inferred from mocks.

Sunder must read an unlocked state before requesting a lock and verify acquisition. If the copy moves before release, Sunder looks up its current location and checks the result. An unsuccessful release keeps the saved record. When the copy is absent, Forever's GUID unlock has no return value and no bag location is available for independent readback. Native handling of that case still needs observation. Repeated bag events share one discovery pass and the badge update driver stops when no eligible bag buttons are visible.

Regression coverage retains exact-copy persistence, native lock readback, foreign ownership, stale slots, bank-sort compatibility, strict startup without use/pickup wrappers, preserved normal settings and absence of test/preview controls. Developer behavior checks stay in the harness.
