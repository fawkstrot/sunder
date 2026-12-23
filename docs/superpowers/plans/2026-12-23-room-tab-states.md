# Room tab states

**Goal** — Give every visible minimized room its own symbol. Make closed room shortcuts quieter and omit empty Whispers entries. Keep the room list under General’s bubbles as the way to open an empty group. The player chose to keep Party available when solo and show Guild by membership.

**Scope** — One title row in the local Forever build from `ba537f2`. Leave geometry settings, history, bindings, input routing, tabs for other native windows and the current theme under their existing owners.

## Six acceptance cases

1. Selected and background minimized rooms keep the appropriate icon across switches, Party and Raid conversions and title refreshes. Honor the title icon setting. The selection line belongs only to the active tab.
2. Fit each background tab with its icon and unread count as one unit. Keep the selected label reachable in very narrow layouts. Preserve overflow counts, native scrolling, motion ownership and the existing width optimization.
3. Closed rooms use quieter text without a room mark or selection line. Keep a visible hover response, clear state on reuse and open inside General on click.
4. Omit main Whispers when it has neither a conversation nor a retained history shown there. Exclude contacts without a conversation, previews and records displayed exclusively elsewhere.
5. Omit empty custom Whisper groups, including saved groups without shells. A populated group owns its own shortcut or minimized tab. Keep menu access without creating unrequested shells.
6. Refit on the first or final conversation, group moves, removal, re-use and changes in room state. Keep an explicitly selected pane reachable through Pop out. When leaving an empty pane, hide its background tab. Preserve Party and Guild availability rules.

## Execution and checks

- [x] Cover these cases in the Party and archive regression fixtures and native simulator tests. Record which behaviors the previous build missed.
- [x] Extend RoomAccess for icon fitting, closed-state styling and header eligibility. Let Whispers determine conversation ownership from its real lists. Keep menu and tab eligibility separate.
- [x] Compare both simulator styles at normal and constrained widths using synthetic conversations. Check live and closed labels, missing and populated groups, overflow and membership. Verify the full regression suite, both packages and the Forever dry run.
- [ ] Obtain independent review and record the kept build and backed-up local delivery. Separate simulated results from in-game observations.
