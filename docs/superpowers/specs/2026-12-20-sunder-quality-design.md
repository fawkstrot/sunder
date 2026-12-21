# Sunder settings, feature usability and regression quality

## Outcome

Players should find the same controls, with reliable labels and predictable consequences, whether they use standalone Sunder or Ellesmere. Developers should see what ran, how long it took and which current behavior each test protects. Before implementation, the full CLI run took 49.1 seconds here and the test, dry run and install sequence paid that cost three times. See the [completed plan](../plans/2026-12-20-sunder-quality.md) and [measured results](../../TESTING.md).

## Approaches

The chosen approach keeps AceConfig and Ellesmere native controls and shares the option tree, paths, commands and window actions. A custom settings shell would add a third integration and require replacing mature controls. Copy edits alone would leave divergent behavior and unsafe resets. Keep existing user preferences and stable external entry points.

## Player experience

- Home groups quick actions and launcher preferences. Chat keeps overview, windows, Whispers, Guild, Party, opacity and appearance together. Keep independent features discoverable under their own names, then profiles and help. Both hosts use deterministic group order and meaningful destinations. Hide unavailable integrations, support missing capabilities gracefully and only offer resets with explicit scope.
- Review visible labels, descriptions, commands, bindings, menus, tooltips, states and defaults across all registered features. Keep historical attribution and saved binding actions. Check Forever's actual binding lookup and give internal actions readable fallbacks. Correct stale help, changelog artifacts and misleading links.
- Keep compact native and amber styling. Use shared layout and menu primitives for common controls. Give the minimap direct paths to frequent tasks and distinct layout editing. Keep locked actions consistent across rooms. Bind delayed actions to the chosen person, prevent samples from changing real data and keep lists responsive with long history. Review narrow and large-text states and feedback when actions are unavailable.

## Developer experience

Trace every regression file including nested scripts, tooling and simulator cases to production behavior. Record current contracts, fixture-only roles, gaps, changes and limitations. Repair obsolete expectations and brittle test composition. Remove repeated work only with evidence that unique checks and state variants still run. Isolate workflow fixtures from real outputs. Keep a full failure-propagating default and real deployment gate, add focused local runs and timings, and make dry runs validate source and destination without another full suite. Measure before and after on this machine. Never silently skip a failure or reuse an unverified pass.

## Boundaries and acceptance

Preserve identities, grants, history, strict item protection, native input and secure behavior. No data migrations for cosmetic changes, live gameplay, publishing, or unrelated cleanup. Leave implementation details such as worker count, test grouping and exact spacing to measurement and review. Use Forever UI source, popular addon patterns and the existing simulator as references. Exercise actual production Lua with both host fixtures, inspect isolated simulator screenshots and compare errors to baseline. Record simulator limits and pending live checks separately. Iterate on agent review findings until no unresolved blocking defects remain. Run full validation, dry run, backed-up Forever installation and both local packages. Update workflow and player documentation with measured results.
