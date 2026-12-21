# Sunder request workflow

Every Sunder request should start with the same decision about what the user has authorized. Clear questions should be inexpensive. An approved change should make measurable progress without repeatedly interrupting the user or endangering existing edits.

## Approaches

The user chose project scope and a fixed per-prompt reminder. A global skill would affect unrelated projects. Skill discovery alone depends on selection. Codex reads project instructions at startup and a trusted project hook can reinforce them on each submission. Route both to one local skill. The project instructions must remain usable when the hook is unavailable or awaiting trust.

## Decisions

- Keep the root guide within the default 32 KiB budget. Retain existing invariants in the guide and a required companion. Leave third-party Superpowers files and global configuration untouched.
- Use one interactive prompt for each consequential unknown. Preserve the user's approved plan and execution choices across follow-ups. A delegated worker must stay inside its assignment.
- For addon work, ground decisions in the Forever implementation, maintained addon examples and existing Sunder owners. Check reuse, consistency across hosts and validation before accepting a result.
- Isolate implementation, protect the user's index and files, measure the starting point, and keep an auditable record. Commit only strict gains with passing checks and independent review. Discard only the failed experiment. Reconsider the approach at three consecutive reversions and stop without claiming success at ten.
- A local checker can verify the arithmetic and decision history. A reviewer must still verify evidence against the actual request and code. Separate automated results, deployment, and live observations.
- After approval, fast-forward local `master` to the reviewed task commits so new local branches inherit the workflow. Keep remote publication separate.

This change affects the development workflow only. The [acceptance checks](../../../HILLCLIMB_LOG.md) include agent trials, real Git isolation and regression checks. No release, installation, hook trust change or external publication is part of this work.
