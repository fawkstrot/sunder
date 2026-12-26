# Stun Meters

Stun Meters shows active crowd control on your current target as a stack of castbar-style countdowns, including friendly targets. It tracks client-classified effects from every class. In the default source palette, your effects are amber and other sources are blue.

## Set it up

1. Open `/sunder stuns` and enable Stun Meters on **Tracking**. Your current target is tracked automatically. Turn on **Also track focus** to see a separate stack when your focus and target differ.
2. Choose **Preview abilities** beside the tracking status or use `/sunder stuns preview` to see a looping example with overlapping effects. The preview can run with live tracking disabled. On narrow stacks the title shortens to **Stun preview** to leave room for the close button.
3. Use `/sunder stuns move` and drag the title outside combat. Click the finish button or run the same command to return to the live display. Set **Lock position** to finish any active drag and disable Move and Reset position. You can still stop a preview while locked.

You can also open these commands from **Stun Meters** in the Sunder minimap menu.

The **Tracking** page shows whether live tracking is enabled and whether the client could start its aura display. Moving the stack and playing the preview are available independently of live tracking.

| Page | Controls |
| --- | --- |
| Tracking | Current target, optional focus, enemies only, your effects only, bar order, group capacity and preview |
| Display | Upward or downward growth, position and lock, width, height, spacing, text size and opacity, bar style, drain highlight, source colors or Sunder accent, title, icons, timers and labels |
| Filters | Enter a spell name or exact rank ID, or expand a class. Enable the matching effect type under **Effect types** to edit an ability. One switch covers all its known ranks. |
| Enemy nameplates | Placement policy, compact bar size, gap, bars per group, and preview |

Open **Filters → Effect types → Reset filters** to restore the effect types and spell selections in the current profile. Switching profiles before accepting cancels the reset.

In the source palette, your effects and other sources sort within separate groups at the same anchor. **Bars per group** applies to each of these groups. The shared accent palette uses a single ordered group per unit. Optional focus tracking gives a second unit its own stack.

## Enemy nameplates

Under **Enemy nameplates**, choose **Other enemies** to use the main stacks for your target and tracked focus and show compact bars under other visible enemies. **All visible enemies** also shows bars under your target and focus. Nameplate bars start off and require live Stun Meters and enemy nameplates visible through the game’s normal controls.

Set **Bar width** (100–210) and **Bar height** (16–26) on **Enemy nameplates** to size the bars below enemy plates independently of the target and focus stacks. These bars share your bar style, source colors, spell filters and countdown style. They grow down below the native nameplate, with an adjustable gap and room for both your effects and other sources. Each source group defaults to one bar per enemy. The view supports up to 24 enemy overlays and follows the visible nameplates as they appear and disappear. Available display depends on which nameplates the client exposes.

Select **Preview nameplate bars** or use `/sunder stuns preview` with a nameplate mode selected. A separate training enemy lets you see the under-plate layout while the usual sample target and optional focus run.

## Read the bars

On **Display**, choose **Growth direction** and **Bar style** above the sliders for the target and focus stacks. Each slider has its own row. Scroll down for colors, icons and labels.

When a narrow bar has two lines, Sunder fits the public unit caption and reserves the timer before sizing the spell and optional caster text. Increasing the text size can make the caption or spell reach its width limit sooner. On the narrowest enemy nameplates, the icon and timer use less padding so you can read more of the spell. Widen the bar to give long names more room.

The default **Framed cast bar** style has a beveled edge, textured amber and blue fills, and a separate readout on the right. When both labels are enabled, a narrow single line keeps **Target** or **Focus** and drops the source label to make room for the spell and timer. Set **Bar height** to at least 30 for a second line on framed bars or 23 on compact bars. A small spark tracks the lower rim of the framed bar beneath the labels. Turn off **Display → Highlight the draining edge** to hide it. The **Compact** style uses flat bars without a spark.

Countdowns show tenths below five seconds, whole seconds from five to just under 60 seconds, and minutes and seconds from one minute onward when the client supports the duration formatter.

Cheap Shot, Kidney Shot, Gouge, Sap and Blind are distinct auras. When you apply Kidney Shot before Cheap Shot ends, their remaining time can be visible together. Hammer of Justice, Polymorph, Fear, and effects from other classes share the same display. Blizzard’s aura widget binds to the current unit in combat. When the client removes an aura early, such as when damage breaks Sap or Polymorph, the row clears on that aura update. When the client refreshes an aura, its updated duration drives the countdown.

The bar represents the duration and expiration of the *applied* aura. If diminishing returns shorten Kidney Shot, the shortened duration drives the bar. The available client interfaces do not give Sunder a reliable, current DR tier and reset timer for every target. Resists, immune attempts and school lockouts without a visible debuff may have no bar. Raw duration, caster identity, or unit names may be unavailable in some contexts. The native display uses Blizzard’s own rendering for protected aura values when supported.

The client’s crowd-control filter is the live source on WoW Forever. The catalog supplies known category and ability switches, including opt-in movement slows where the client classifies or exposes them. Blizzard may limit which precise spell filters apply to a friendly unit. The catalog is currently 65 families across all nine Forever classes and includes ranked auras, pet control, and talent effects. The readable fallback uses aura metadata and the catalog when native display capabilities are unavailable. Client support outside Forever needs its own verification.

## Design and API references

- Vector’s original StunWatch documented stacked bars for Kidney Shot, Cheap Shot, Blind, Gouge and Sap and credited GougeHelper. Nabism’s later StunWatch also documented target and focus tracking. Sunder uses an original layout and implementation. [Original StunWatch](https://www.curseforge.com/wow/addons/project-506) · [StunWatch by nabism](https://www.curseforge.com/wow/addons/stunwatch)
- The shipped Forever UI defines the aura filters, supported sorting and native custom aura widgets. Its diminishing-returns event serves the native PvP tray. [Aura filters](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_FrameXMLUtil/AuraUtil.lua) · [Aura container](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraContainer.lua) · [Aura timer and label bindings](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraButton.lua) · [Spell-diminish API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDiminishUIDocumentation.lua)
- The framed preset borrows Blizzard’s beveled cast-bar art and attaches the spark to the status-bar fill during row creation. Blizzard’s native duration binding formats protected countdowns. [Player casting bar](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/CastingBarFrame.xml) · [Timeline spark anchor](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_EncounterTimeline/EncounterTimelineTimerEvent.lua)
- The same managed aura view handles targeted and nameplate effects. Its native update routine processes aura refreshes and removals by instance ID. The nameplate adapter uses the public base-frame lookup and ordinary lifecycle events. [Managed aura updates](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_AuraContainer/Blizzard_ManagedAuraContainer.lua) · [Public nameplate API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/NamePlateDocumentation.lua)
- The catalog cross-checks classic and Forever aura IDs and variants against published spell data and historical DRList entries. Its categories serve the filter UI. [Blizzard’s Forever Rogue and Warlock deep dive](https://worldofwarcraft.blizzard.com/en-us/news/24310968) · [Forever Rogue spell data](https://www.wowhead.com/forever/changes/spellbook/rogue/cheap-shot) · [Forever Riposte data](https://www.wowhead.com/forever/spell=14251/riposte) · [DRList spell data](https://github.com/wardz/DRList-1.0/blob/master/DRList-1.0/Spells.lua)

## Live acceptance

After a safe reload on WoW Forever, test three situations.

- Apply Cheap Shot, then Kidney Shot on the same target. Compare both numeric countdowns to the native debuff display. Repeat with a shortened application or an early break.
- Have a second player apply a different control effect. Check independent source presentation, **Only show my effects**, an ability exclusion, a quick target swap, and tracking a separate focus.
- With **Other enemies** on, keep a controlled enemy visible without targeting it. Switch the target and focus back and forth while its effect is active. Compare the remaining time in both placements, break the effect early, and move out of range and back to confirm the old plate clears.
- Repeat in open-world PvE and PvP conditions. Check the framed fill and spark drain together, the timer switches to tenths below five seconds, and expired bars clear. Test readable text at the smallest size and both growth directions after moving the anchor and reloading.
