# Typography

Open **Chat → Appearance** or use `/sunder appearance`. The preview shows a title, a name and two messages side by side, along with spacing, colors and the frame. **Text options…** reveals role overrides including typing, menus and bubbles. **More colors and fades…** covers unread accents, edge fades and the input area. Check final rendering in the Forever client.

## Titles and member lists

Under **Typography**, **Match chat** follows the font or size your messages actually use, including the Ellesmere font when active. Each setting starts on **Match chat** and can change independently.

| Text | Font | Size |
| --- | --- | --- |
| Chat window titles and Combat Log filters | **Title bar font** | **Title size** (8–18) |
| Names in Whispers, custom groups, Guild and Party/Raid | **Member list font** | **Member size** (8–32) |

In Guild, Party, Raid and Whispers lists, an ellipsis means the name has been shortened to fit. Hover over the row to read the full name.

The active Combat Log filter has a thin accent when the selection indicator is enabled. The filter keeps the same typeface, size and position during hover, click and selection. A shortened caption reveals the full text on hover. If WoW moves the active filter to **Additional Filters**, look for its name beside the three dots.

A Guild member card uses the member font for the name. The heading adds up to two units at sizes below 18 and keeps larger choices intact.

Hover over a clipped settings choice to read its full value. This also works for long profile names and custom font names.

For larger names in the same typeface, leave **Member list font** on **Match chat** and increase **Member size**. Choosing a specific title or member font overrides Ellesmere for that text. Choose **Match chat** again to restore inheritance for just that setting. The size limits in the table also apply when matching chat. Level and class appear smaller than the name. The compact conversation picker limits names to 22 to fit each result. If a saved font is missing, the list shows it as unavailable and uses the message font until it returns.

## Whispers

**All**, **Unread**, **Favorites**, the filter count and the horizontal conversation tabs use **Title bar font** and **Title size** when matching chat. A narrow filter drops its icon before shortening the label. The full filter name and exact unread total are available on hover. The conversation list and picker use the member settings. Hover, selection and press change emphasis without changing type.

Whisper notifications use **Message text size**, message font, wrapped line spacing and body padding. The name and message share a row that can wrap once. The native speech bubbles above characters have their own settings.

## The cascade

With **Use the Ellesmere font** enabled (default), Sunder uses Ellesmere's global font first, except for the explicit title and member fonts above. This works with Ellesmere's core alone. The Blizzard Skin child addon and the Sunder skin can both be disabled. The font path does not have to be registered in LibSharedMedia.

Without an available Ellesmere font, or with inheritance switched off, the role's saved Sunder font wins. An empty role uses **Chat font**, followed by the native game font if the selected media is missing. Sunder falls back to a working font if a font file fails to load. Resolving fonts at display time preserves your saved choices. **Use shared font** clears a role's explicit face. Existing settings remain intact.

Ellesmere inheritance covers the typeface. Sunder retains role-specific sizes, outlines, spacing and shadows. Native alphabet members remain available for Korean, Chinese and Cyrillic. Font-family faces and their Roman members are both synchronized so copied labels and measurements agree.

## Surfaces

- Messages, archives, samples and native Combat Log use the existing shared message font objects.
- Headers, tabs, people lists, cards and notification text use the shared font cascade.
- Sunder context menus, nested menus and Sunder-origin native chat/link menus use the context-menu role. Blizzard retains menu actions, fitting and pooling.
- Supporting text covers Sunder settings, news, copy/search windows, movement help and Sunder tooltips. Tooltips restore the previous font when hidden. Settings rebuilds are scoped to Sunder; unrelated addons and global GameFont objects are not restyled.
- Accessible native overhead chat bubbles have their own font, size and outline controls, plus an opt-out. Bubble visibility/channel CVars are unchanged. This styles text only, not bubble art.

## Ellesmere custom bubbles

When Ellesmere's custom bubble renderer is enabled, it owns its bubbles. Sunder shows **Ellesmere bubble font**, **Ellesmere bubble size**, and **Ellesmere bubble outline** controls on the same Typography page. These are deliberate edits to that renderer's existing active-profile settings through its capability-checked API; there is no duplicate saved copy. Select **Inherit Ellesmere global font** to follow the global face. The label can vary with the installed Ellesmere version. Choose a specific font to override it for bubbles. Native Sunder bubble preferences remain saved and resume when that renderer is disabled or absent. Sunder hides native bubble controls while custom bubbles are active.

Restricted instance bubbles cannot safely be styled by this feature. Sunder skips instance/forbidden frames; it does not read message contents, replace protected bubbles or change which channels display them. Other addons' independent replacement bubble renderers are not claimed as supported.

## Runtime ownership and refresh

`Fonts.lua` owns face resolution, font families, scoped menu/tooltip adapters, native bubble lifecycle and optional custom-bubble controls. `Ellesmere.lua` supplies the optional global font independently of skin activation. Appearance owns the settings schema and exposes one owner per setting.

An empty `windowTitleFont` or `memberListFont` follows the effective message face. A zero `windowTitleFontSize` or `memberListFontSize` follows the message size within the role's bounds. `Fonts.lua` supplies reusable role fonts. `WindowManager.lua` owns title and member metrics and uses them for [window layout](WINDOW_MANAGEMENT.md#resize-a-people-list).

`WindowManager:BindTitleButtonFont` binds normal, highlight and disabled states to `SunderWindowTitleFont` and removes the pressed text offset. Dim shortcuts, minimized rooms, selected rooms and gold counts share the native title size and centerline. Only the foreground tab carries the selection line and highlight, even while Blizzard retains its native selection. Keep the selected label in view as the row scrolls.

Measure after a font change. Set the label width after placing the button and reserving the unread count. A correct button rectangle can hide a stale text width after a title size change in overflow. Test hover, press and selection with a different legacy dock size.

Changes to Sunder settings, Ellesmere font-cache invalidation, late Ellesmere loads, entering the world and newly registered SharedMedia fonts refresh the cascade. Refresh notifications coalesce onto the next frame. Ellesmere bubble activation/profile refresh also reevaluates ownership. No font polling runs per frame.

Native bubbles use chat events, two coalesced creation passes and a single show hook per observed bubble. Each enumeration is capped at 64 bubbles and descendant inspection at three levels. Weak tables track pooled bubbles and original font state; disabling styling restores only labels still carrying Sunder's font. Forbidden access is guarded and no bubble text is read. There is no native event registration, editor focus, recipient creation, history mutation or input action as a side effect of choosing a font.

Role font objects are reused by role and half-pixel size (6–100 px). Menu descriptions receive scoped initializers; native pool reset owns release. Tooltip snapshots restore only while Sunder still owns the applied font. UI-tree traversal is restricted to explicitly owned Sunder trees and capped at eight levels. Vendored libraries are unchanged.

## Validation

The focused `work/test_fonts.py` regression runs the actual Fonts/Ellesmere implementation through the standard CLI. It covers an absent/late/erroring provider, unregistered external paths, saved role/base/native fallback, a rejected external font, untouched saved preferences, multilingual family members, family-level face consistency, role sizes, live refresh, nested menus/pool reuse, tooltip restoration and foreign-owner preservation, bubble reuse/disable/restricted access/external ownership, explicit delegated bubble settings, bounded scheduling and no idle frame driver. Geometry/settings fixtures use a typography adapter; their existing behavior assertions remain intact. The full suite also covers renderer readback, layout, archives, input, item protection and the existing Fishing work.

Pending live checks after the user reloads safely:

1. With titles and member lists on **Match chat**, change Ellesmere's global font with its Sunder skin off. Check messages, Combat Log, headers, people lists, menus, supporting windows and tooltips. Override just the title font and member size. Change message size and Ellesmere font again, then restore **Match chat**. Check long names, smaller detail lines and header actions in narrow windows.
2. Turn inheritance off and choose distinct Sunder message/menu/bubble fallback fonts. Change sizes/outlines; check narrow windows, wrapping and retained readback.
3. Disable Ellesmere for a reload and verify the saved Sunder choices remain effective. Re-enable and verify inheritance resumes without replacing those choices.
4. Check native bubbles outside instances, repeated pooled appearances and opt-out restoration. Verify restricted/instance bubbles remain native. No agent-generated messages are sent for this check.
5. With Ellesmere custom bubbles active, change their font/size/outline from Sunder; verify their existing settings and bubble layout update. Disable custom bubbles and check Sunder fallback resumes.
6. Reopen menus/submenus and then an unrelated native menu; check fitting, hover/disabled colors and normal native styling. Move from Sunder tooltips to unrelated tooltips. Check multilingual text where available.

Automated results, deployment receipt and actual user observations are tracked separately in CONTEXT.md. No mock test establishes protected-client behavior or visual quality in the running game.
