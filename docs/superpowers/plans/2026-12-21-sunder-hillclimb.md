# Sunder request workflow implementation plan

> Use Superpowers executing-plans with independent parallel trials and review. The coordinator owns integration and commits.

**Goal** — Make the approved workflow the default for Sunder, including follow-ups.

**Architecture** — Project instructions and a static Codex hook point to one repository skill. Add a read-only Python 3.11 log checker and exercise it through the existing Sunder CLI.

**Spec** — [Approved approach](../specs/2026-12-21-sunder-hillclimb-design.md) and [fixed acceptance checks](../../../HILLCLIMB_LOG.md).

## Global constraints

Use an isolated local task branch, preserve every existing addon rule and leave shipped files and global configuration unchanged. Keep root guidance under 32 KiB. Only the coordinator changes shared files.

## Review focus

Check fresh and resumed sessions, untrusted hooks, private prompt text, a dirty checkout with concurrent edits and misleading improvements after review failure. Distinguish the ten-attempt stop from success.

### Task 1: Make the workflow available on every request

- [x] Run five independent pressure scenarios and the CLI baseline at `71f5d80`. Record gaps in `HILLCLIMB_LOG.md`.
- [x] Add `tests/test_hillclimb.py` to `tools/sunder.py`. Run `python tools/sunder.py test --focus hillclimb` and verify that missing project entry points fail.
- [x] Update `AGENTS.md`, preserve its continuation in `docs/AGENT_INVARIANTS.md` and add `.agents/skills/sunder-hillclimb/SKILL.md`, its implementation reference and `.codex/hooks.json`. Verify project loading, fixed output from nested directories, and exact preservation of original rules.
- [x] Repeat all five scenarios in fresh contexts and exercise ownership, rejection, and a scoped commit in a temporary Git repository. Review the implementation independently.
- [x] Update `README.md`, `docs/DEVELOPMENT.md`, `docs/TESTING.md`, `docs/CONTEXT.md` and the log. Run the full CLI and commit only after a strict gain with no regression.

### Task 2: Check iteration decisions across sessions

- [x] In `tests/test_hillclimb.py`, drive the checker against the real log and temporary tables for flat scores, regressions, failed review, changing targets, streaks, recovery and termination. Confirm the missing checker fails.
- [x] Add `.agents/skills/sunder-hillclimb/scripts/check_log.py`. Read the Markdown log, verify successive decisions and report the last accepted score and next action. Never write files or operate Git. Link usage from the implementation reference.
- [x] Rerun focused and full tests. Validate clean and upgrade packages and the deployment dry run. Recheck the skill, guides and whole change with independent reviewers.
- [x] Record the score and evidence, commit the verified improvement and fast-forward the clean local `master` as authorized. Recheck discovery, tests and status there. Leave the remote untouched.
