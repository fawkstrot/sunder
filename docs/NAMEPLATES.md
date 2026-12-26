# Nameplates and visibility

Open `/sunder nameplates` for **Friendly display**. Use **Plate overrides** for distance, visibility, fade and scale. The **Enable advanced overrides** switch on that tab also controls **World and camera**.

With the switch off, look under **Matches Blizzard default** on **World and camera** to see which inherited values match the game defaults. Each line shows the setting and its current value. Other available values keep their source details. Saved overrides remain visible for review even while disabled. **Open plate overrides** takes you to the switch without changing a preference. Review saved world and camera settings before confirming that you want to apply them.

Turning the switch off keeps your preferences. With advanced overrides enabled, turn on an individual numeric override to reveal its bounded slider. While an individual override is off, its source line shows the inherited value. If a saved setting becomes unavailable, use its **Clear saved override** button to remove the preference. Visibility controls offer **Inherit**, **Force off**, and **Force on**. The line beneath each setting shows the live value and its source. While Sunder holds an override, it also shows the inherited value that will be restored on release. Preferences are stored in the Sunder profile. The game retains its own account or character scope for each setting.

| Section | Settings |
| --- | --- |
| Distance | General, player and object range, vertical cutoffs, and target-behind range |
| Visibility | Combat-only behavior, enemy and friendly unit categories, off-screen plates, target clamping, and enemy class colors |
| Fade and scale | Minimum, maximum and selected opacity and scale, distance thresholds, obstructed opacity, and horizontal/vertical overlap |
| World and camera | View distance, environment detail and ground clutter, including separate raid quality settings, plus maximum zoom-out factor |

## Where the ranges come from

| Setting | Evidence and Sunder behavior |
| --- | --- |
| General nameplate distance | Sunder offers 10–45 yards, the useful interval supported by published Forever observations. A November 8 live test saw 10 shorten the reach and 1000 leave apparent reach near the 45-yard default. Ellesmere's source agrees on the useful upper endpoint but reports that higher values can shorten the range. Neither result establishes the engine's numeric validation bounds, and 10 is a tested low setting rather than an engine minimum. [Live observation](https://raventome.com/en/guides/nameplates/) [Ellesmere implementation](https://github.com/EllesmereGaming/EllesmereUI/blob/main/EllesmereUINameplates/EUI_Nameplates_CastState.lua) |
| Player and object nameplate distance | The Forever CVar dump reports defaults of 40 and 30 yards, respectively. The API has no min/max fields. Each control can inherit or apply the current client's default. [Forever CVar dump](https://github.com/Ketho/BlizzardInterfaceResources/blob/forever/Resources/CVars.lua) [Blizzard CVar API schema](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/CVarDocumentation.lua) |
| Vertical and behind-camera distance | Blizzard's 1.60.1 beta API notes document zero disabling each vertical check, but the vertical variables are missing from the Forever CVar dump and a later live enumeration. Sunder offers Disable vertical check only when the client exposes a writable variable. The behind-camera control offers the client default. The separate target-distance switch uses the documented boolean CVar for the selected target. [Blizzard beta API notes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes/notes#2026-10-16) [Forever CVar dump](https://github.com/Ketho/BlizzardInterfaceResources/blob/forever/Resources/CVars.lua) |
| Opacity, fade, scale, and overlap | Opacity sliders use fractions from transparent to full opacity (0–1). The obstructed multiplier runs from transparent to unchanged (0–1). Fade and scale distances, scale multipliers, and overlap offer Inherit and Blizzard default because the references supply defaults and meanings but no validated intervals. [Forever CVar dump](https://github.com/Ketho/BlizzardInterfaceResources/blob/forever/Resources/CVars.lua) |
| World and raid graphics, camera zoom | Blizzard's own UI uses quality indices 0–9 in steps of 1, shown as levels 1–10, and camera zoom factors 1.0–2.0 in steps of 0.1. Raid graphics controls apply when the game's raid graphics profile is in use. [Blizzard graphics controls](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SettingsDefinitions_Shared/Graphics.lua) [Blizzard Forever camera controls](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SettingsDefinitions_Frame/Camelot/ControlsOverrides.lua) |

The addon exposes current values even when slider bounds are unavailable. An old numeric override that falls outside the revised choices is no longer applied. Its saved preference is preserved until changed and its former inherited value is restored if Sunder still holds the lease. A successful CVar write can retain a number beyond the effective visibility range. Measuring plate visibility requires observing rendered plates, with the selected-target exception, vertical separation, and other addon overrides accounted for.

The validation suite checks the entire Sunder settings schema and reads the Friendly display size label after settings have been grouped into tabs.

You can explicitly override overlapping native settings while Ellesmere Nameplates is loaded. Sunder identifies settings normally managed by that module, values matching Blizzard defaults, and other game values whose origin the client does not expose. If Ellesmere or another addon assigns a different value after Sunder applies an override, Sunder yields and shows that the value changed outside Sunder. Use **Apply preferences** under Friendly display to reapply all enabled settings. Sunder asks for confirmation when saved world or camera preferences would also apply. Ellesmere's own renderer effects, such as its custom out-of-range opacity, remain in Ellesmere. CVar readback alone cannot establish a visible distance.

## Friendly display

New profiles start with **Party and raid bars** enabled. Existing disabled profiles stay off. Open `/sunder nameplates` and select **Friendly display**. Enable **Set friendly nameplates** if needed. The default applies outdoors. Dungeons and raids share one setting. Choose a different display for both or inherit the default. The status shows which display applies here and whether it comes from the default or an override. WoW controls whether native bars appear. Open **Show current and inherited values** to inspect Blizzard settings.

| Display | What to look for |
| --- | --- |
| Party and raid bars | Sunder draws class-colored health bars on accessible group players. Other friendly names can remain visible. |
| My subgroup bars | The same party behavior, limited to your subgroup in a raid. |
| Blizzard bars for everyone | Ask WoW to draw native bars for all friendly players. No subgroup filter or Sunder sizing. |
| Names only / Hidden | Compare the native names-only view or hide friendly player plates. |

Enable **Set friendly nameplates** and choose **Party and raid bars** or **My subgroup bars** for either the default or dungeon and raid display to see **Sunder group bars**. The separate **Bar width** (50–220) and **Bar height** (4–20) sliders size only Sunder's friendly health bars. They start at 110 × 8 UI units. A dark gray track shows how much health is missing, even against dark terrain. **Health-bar color** uses class colors, friendly green or the native class-color preference. Missing class data falls back to green.

**Friendly and enemy size** requests a global Blizzard preset. Leave it on **Keep game setting** to avoid changing enemy plates. Native names-only mode also affects native cast bars and auras.

For a dungeon comparison, stand near a teammate out of combat, choose **Party and raid bars**, then click **Check bars**. The count is attached Sunder bars at the last refresh, not proof of visibility. Zero can mean missing public plates, no eligible teammates in range or another renderer. Test with Ellesmere’s friendly player display off. Change width, height and color, then switch to **Blizzard bars for everyone** and compare. Try **My subgroup bars** across two raid groups. Restricted plates stay native. Sunder never automatically broadens the filter to everyone.

Changes wait until combat ends and apply the latest location/preferences. Turning management off restores previously captured values only if Sunder still owns them. Original/applied values persist per character across reloads in `nameplateOverrides`; preferences live in the profile. Yielded ownership persists per character in `nameplateYielded` until explicitly reacquired. If the game or another addon changes an owned setting, Sunder yields that setting instead of repeatedly overwriting it. **Apply preferences** explicitly reacquires settings using the current values as their restoration baseline. Do not have multiple addons continuously manage these settings. Before disabling Sunder itself in the AddOns list, turn off nameplate management to restore settings while its code can still run.

`Modules/Nameplates.lua` owns capability checks, CVar leases, event-driven location/combat reconciliation and feature options. No polling, plate acquisition, hooks into forbidden frames, group-management actions, new native slots or chat modifications. Unsupported CVars and rejected writes produce status feedback. Readback verifies CVar writes; it does not prove visual behavior.

## Reference material

Private ignored reference directory: `.local/references/`.

- `wow-ui-source-forever/` contains the complete [Gethe mirror of Blizzard UI source](https://github.com/Gethe/wow-ui-source), Forever commit `3d8abb1da73acd38e412e24fb3f99454a6392346`; `SUNDER_REFERENCE.json` records provenance and archive hash. This is a reference revision, not proof it exactly matches the installed binary.
- `df-friendly-nameplates/v2.10/` contains the original ZIP, extracted reference and provenance for [CurseForge file 8622290](https://www.curseforge.com/wow/addons/df-friendly-nameplates/files/8622290). Retail reference only; Wago's advertised Forever v2.12 was not retrieved because direct access returned 403. All Rights Reserved; no code/assets copied into Sunder.
- Blizzard `NamePlateUnitFrameMixin:UpdateShowOnlyName` forwards the native setting to health/cast/aura components. `NamePlateDriverMixin:UpdateNamePlateOptions` reads friendly bar class colors. Native settings expose friendly name colors and global size. Sunder uses those controls rather than DF's internal table/helper mutation techniques.

## Testing dungeon workflows

UI source is Lua/XML, not the game engine, server or a playable dungeon. It cannot independently reproduce native rendering, secure/forbidden frame enforcement, secret values, combat lockdown or world visibility.

1. **Current Sunder harness:** `tools/sunder.py test` runs `work/test_nameplates.py`. Scripted world → dungeon → raid → world transitions, combat deferral/latest state, external changes, profile reset, reload baseline, unsupported CVars, failed writes and restoration are covered. When the local source is available, the same test extracts and executes Blizzard's actual `UpdateShowOnlyName` with simulated component receivers, proving flag propagation into health/cast components. CI without that private reference explicitly skips this extra source check; portable behavior checks still run.
2. **[Wowless](https://github.com/wowless/wowless):** headless Lua/FrameXML interpreter for addon testing. Useful for broader API/UI integration; exact Forever profile coverage needs validation before adoption. Not installed for this task.
3. **Isolated Forever simulator:** the startup and synthetic dungeon scenarios exercise addon setup and preference transitions. A separate named test checks that Party Chat rejects the reserved Combat Log slot and opens on a normal slot. See the [validation record](CONTEXT.md) for the latest baseline comparison. The simulator can exercise Lua events and settings UI. Rendered range, combat protections and in-dungeon plate visibility require the native client. [Simulator setup and results](SIMULATOR.md)
4. **Real Forever client:** user controls reload/gameplay. Check slider bounds and source feedback with and without Ellesmere. With Ellesmere Nameplates active, change an overlapping setting, verify the live value and inherited value, then release it. Test yielding by changing the same setting from Ellesmere. Compare actual plate cutoffs outdoors, test the friendly display choices in a real dungeon, and verify terrain, camera zoom, and raid-profile quality independently.

Custom fonts/outlines, textures/percentages, per-person styling and chevrons remain outside this initial native-settings feature. Shared font overrides can affect other plates and multilingual glyphs; forbidden-frame helper tricks in a reference addon do not establish stable Forever support.
