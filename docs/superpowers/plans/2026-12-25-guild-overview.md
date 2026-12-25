# Guild Overview implementation plan · 25 December 2026

**Goal** Implement [the approved Overview](../specs/2026-12-25-guild-overview.md) on the local overnight branch after the whole-system audit. Preserve the passing class chart, Guild workflows and the audit. Use Sunder's measured loop and Superpowers subagent-driven development with one writer per file.

## Sequence

1. Capture the current 760 × 462 and 490 × 253 windows in both styles. Establish the focused and full baseline. Fail new model, interaction and geometry cases before implementation.
2. Separate the cached roster grouping from GuildDashboard in GuildOverview.lua and wire its TOC and native fixture. Check level edges, cap failure, rank zero, missing values, cross-filters, class behavior, maxima, cache and directory agreement.
3. In parallel, build the bounded identity and totals in GuildOverviewHeader.lua. Exercise direct directory shortcuts, summary refresh, stale identity, compact typography, hover, public name and rank fallback. Keep the shared Chat tabard and existing GuildInfo layout contract intact.
4. Integrate both in GuildDashboard, GuildInfo and their regression fixtures. Measure the chart controls, draw and recycle rows, preserve scroll and card navigation. Place Favorites beside Locations and use the existing drawer scroll area when the columns stack. Extend simulator case 14 with real interaction checks.
5. Inspect the actual candidate in standalone and Ellesmere. Compare the same wide and short windows, group and location selection, compact and large fonts, empty and populated data, hover, cards, announcements, return and favorites. Correct defects and inspect again. Record observations separately from geometry tests.
6. Update the player guide, context, workflow results, tests, simulator guidance and Unreleased notes. Run targeted cases, all roots, named simulator cases, six smoke comparisons, package parity and deployment dry run on stable sources. Freeze the full delta against fb49742 for independent code and image review. Only the coordinator records decisions and commits verified gains. Keep this local.

**Failure conditions** Lost or contradictory membership, extra roster reads, stale actions, changed drafts, clipped controls, new simulator errors, performance regressions, package drift, missing visual evidence or a blocked review defeat the gain. Keep independent review separate from live game observations.
