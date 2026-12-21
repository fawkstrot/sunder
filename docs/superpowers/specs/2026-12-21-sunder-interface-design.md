# Sunder interface design

A player should be able to drag a window, see its real dimensions in settings and make another window match, without learning which addon or native frame owns either one. The same action should have the same name, appearance and result wherever it appears. This is the accepted direction for the [implementation sequence](../plans/2026-12-21-sunder-interface.md).

## Start with a window

The window menu opens Windows for the invoking window. Show name, normal width and height, lock, Edit layout, position recovery, visibility overrides and secondary precise placement. Use numeric fields with honest limits. Show where inherited values come from. Read exposed expanded geometry, fall back to stored normal geometry for a hidden window and ignore temporary partial or maximized geometry.

Match size starts with the destination. Choose another real window with its current size, both axes or either axis, and Copy once by default. The approved focused view temporarily hides manual controls and outbound copy. It names the destination, shows current and resulting sizes, and places Cancel next to the action. Enabling sync changes the action to Link width, Link height or Link size for future changes. Preview the effective size including the destination's limits before applying. A matched dimension is read-only with a named source and an unlink action. Unlinking keeps its latest size. Resolve dependencies independently per axis. Reject loops and respect Ellesmere ownership. A lock pauses updates and unlocking catches up. Keep matching separate from position, delivery, focus, unread state and opening a room. Retain multi-window copying as a secondary task.

## Make the content dominant

Use Sunder's charcoal surfaces, subtle dividers, ivory glyphs and warm accents. The shared 28-unit title strip uses unboxed silhouettes at rest, a local warm hover and a distinct press. Filled selected glyphs stay recognizable in and out of hover. Preserve outlined body frames and the shared row treatment. Aim for 24-unit hit areas. Leave drag space and put secondary actions in a labeled window menu. Retain a single reversible collapse direction. General starts with search, menu and collapse. Add the appropriate close, return or roster affordances only where useful. Preserve unread meaning and locked-state feedback.

## Organize by the player's task

Use one settings window. Open it directly from Sunder or through **Sunder → Settings → Quick access** in Ellesmere. The approved shortcut closes the Ellesmere panel. Retain optional styling, Edit UI controls and links back to the relevant Sunder page. The Blizzard category uses the same registry. Start at Home with direct actions, then Chat with Windows, Appearance, Messages, Visibility, Whispers, Guild and Party & Raid. Use shared typography, a working preview and optional exceptions. Simplify animation and spacing controls, keep settings with an observable effect and preserve existing values until changed. Keep active filters discoverable. Separate practice, troubleshooting and destructive maintenance from ordinary setup.

Let each feature lead with what a player needs to see or change during play. Show actual protection state, fishing key and mode, watchlist and results, friendly nameplates, meter preview and selected character permissions. Group exceptions by purpose and reveal them on demand. Current profile precedes transfer and maintenance. Localize complete strings with reorderable values when necessary.

## Evidence and constraints

- The [Forever UI source mirror](https://github.com/Gethe/wow-ui-source/tree/forever/Interface/AddOns) reported build 1.60.1.71542 during the audit. The local pinned reference 3d8abb1 is older (1.60.1.70959). These are community sources. Check generated SimpleScriptRegion GetSize restrictions before arithmetic and the native ChatFrameBase FloatingChatFrame save path for size and docking. Test hidden, protected, collapsed, detached, restored and recycled frames with synthetic data.
- The native [menu guide](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Menu/11_0_0_MenuImplementationGuide.lua) supports nested buttons. Capture the command at activation. Recheck identity on delayed execution. Keep the standalone AceConfig registration and container, as in [BigWigs options](https://github.com/BigWigsMods/BigWigs/blob/v431.2/Options/Options.lua#L1960-L1986).
- Installed EllesmereUI and EllesmereUIOptions 10.2.3 expose match targets and size padding in EUI_UnlockMode_Anchors.lua. The documented plugin API requires a page. Keep page builds passive and defer mover navigation until the host finishes selecting that page. Probe capabilities and exercise both with and without the integration. No vendor code is copied.
- The [target size guidance](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html) informs pointer spacing. Verify actual simulator layouts at different scales. Client pixels and web units are not equivalent.
- The original registry contained 182 Chat leaves before conditional evaluation. A synthetic drag updated the saved profile but left the standalone view stale. An intentionally divergent visible size also exposed the stale General command. Measure new and old defaults with the same visibility rules and verify the actual rendered results in both configurations.

Never use private conversations or account files. The simulator establishes layout evidence. In-game interaction, combat restrictions, protected data, focus and visual fidelity still need a separate Forever client check.
