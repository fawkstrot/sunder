# Sunder implementation loop

The coordinator owns the objective, integration, [run log](../../../../HILLCLIMB_LOG.md) and local commits. Follow explicit user limits, including no-write or no-commit instructions. No step grants extra system access, hook trust, publication or gameplay authority.

## Plan and coordinate

Use `using-superpowers` to select the relevant project skills. Investigate bugs with `systematic-debugging`. Use `brainstorming` for unresolved design and `writing-plans` for multi-step work. Carry forward agreed choices. Plan review, execution style, retry and branch handoff questions in generic skills are already settled for an approved autonomous run. Only a material new decision needs an interactive prompt.

Use `dispatching-parallel-agents` for independent investigations, focused tests and review. Fill available slots with useful, non-overlapping work. Use `subagent-driven-development` for independent tasks or `executing-plans` for coupled changes. Give each agent the exact checkout, base, objective, exclusions, exclusive write paths or read-only scope, checks and expected evidence. In the brief, replace generic worker commit steps with “Return your diff and evidence to the coordinator. No staging, commits, shared log edits, deployment, user prompts or further delegation.” Keep one writer per component and fixture. Serialize overlap. Reconcile diffs and freeze the candidate during verification. A concurrent edit invalidates affected tests and reviews.

The run log and verified commits are authoritative. Adapt Superpowers helpers accordingly. Include plans and supporting edits in the relevant verified gain. Skip standalone setup commits. Preserve rejected evidence per iteration before reusing or cleaning scratch files. A passing helper or a generic limit on review rounds cannot close a pending run.

## Research and shared ownership

For each addon decision, consult the relevant [feature guides](../../../../docs/DEVELOPMENT.md), [interface review](../../../../docs/INTERFACE_REVIEW.md) and actual call sites. Record the source, branch or build, API or pattern observed, decision and test it implies. Verify the chosen path again against the integrated implementation.

1. Check Forever's generated API documentation and native call sites. If present, read `.local/references/wow-ui-source-forever/SUNDER_REFERENCE.json` and `version.txt` for provenance. Compare current [Forever source](https://github.com/Gethe/wow-ui-source/tree/forever/Interface/AddOns) and relevant Blizzard guidance. Identify stale snapshots and distinguish a community mirror from a live client. Retail or Classic signatures alone are insufficient.
2. Inspect relevant, maintained addon source. Compare tradeoffs, licenses, version assumptions, protected operations, lifecycle and fallback behavior. Cite paths or primary links. If evidence is inaccessible, say which assumption remains unverified and isolate or defer the dependent behavior. Never guess client support.
3. Search for existing implementations, shared tokens, settings, state owners and tests. Extend the common owner and verify all affected consumers, including the Sunder dialog, its Blizzard category and the optional Ellesmere entry point. Avoid parallel implementations and speculative frameworks.

For example, [Forever's Settings functions](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L126-L158) separate creating a canvas from registering it. [BigWigs v431.2](https://github.com/BigWigsMods/BigWigs/blob/v431.2/Options/Options.lua#L1960-L1986) opens registered AceConfig options in a container. Sunder's `Config:RegisterBlizzardOptions` hosts the panel. `EllesmereOptions` links to the same Sunder dialog as `/sunder`. Register each option once and verify the saved value with and without Ellesmere.

## Visual review

For UI work, include this in the plan, agent briefs and independent review request. Map each requested surface to a real user task and its important states. A whole-system audit includes settings, actual feature windows and the transitions between them, including unchanged areas.

1. Use private synthetic simulator captures of the actual build. Include a normal-size view, relevant compact or large-type cases and both standalone and Ellesmere where applicable. Include the user's images when provided. Exercise states that can reveal defects, such as hover, selection, overflow, empty data and returning from a detail view.
2. The coordinator and independent visual reviewer each open the relevant images with an image viewer and inspect them at intended size. Start with the whole window, then use detail views to resolve small defects. Check what the eye lands on, whether the next action is obvious, text hierarchy and contrast, icon legibility, hit targets, alignment, clipping, density, shared styling and state changes. Pair this with behavioral checks.
3. Record **build, surface and state, image inspected, visible observation, action and result**. Keep paths and private data in local evidence. For example, a narrow list shows the last name crossing its footer. Fix the shared viewport, test the bound and inspect a fresh image at the same dimensions with the same data. Repeat on affected consumers. For read-only work, report the finding and proposed fix instead.
4. Require explicit visual findings from the independent reviewer alongside code review. Keep the user handoff compact. Distinguish inspected simulator views, automated checks and live observations.

| Stop visual sign-off when | Required response |
| --- | --- |
| The evidence is a file list, generated gallery, green geometry tests or someone else's verdict | Open the actual images yourself. Record only what you saw. |
| A relevant image predates an edit or is too small to judge | Recapture affected states and compare before and after at the same scale. Repeat affected review. |
| Rendering or access fails | Try an authorized alternative, identify the missing view and leave visual approval pending. |

## Iteration 0

1. Inspect `git --no-optional-locks status --short --branch`, staged and unstaged diffs, untracked paths, worktrees and HEAD. Use `using-git-worktrees` and a clean task branch at the intended base. Prefer existing isolation or an approved native worktree. For Git fallback, verify a new path under ignored `.local/` with `git check-ignore`. Record the base and protect original staged, unstaged, untracked and ignored work. Never stash, clean, reset or overwrite someone else's changes. Account for edits unique to another checkout before claiming coverage. Keep unknown or unsaved changes separate.
2. On resume, match the objective, branch, last kept commit and log. Reconcile interrupted writes, pending review, parallel changes and rejected approaches before proceeding. Preserve the streak. Reproduce stale evidence. Start a new run only for a new objective or explicitly changed criteria.
3. Define a fixed target and a higher-is-better score from observable requirements or a repeatable benchmark. Record dataset, units, noise threshold and hard regression checks. For qualitative work, use individually testable acceptance cases. A gain must preserve every passing case. New tests can expose missing coverage but cannot inflate the score.
4. Run the relevant checks before editing. Use [the test map](../../../../docs/TESTING.md), `python tools/sunder.py test --list`, focused checks and the standard suite through the repository virtual environment. Investigate and record pre-existing failures and skips separately. If the baseline already meets the goal, verify and review it without inventing edits.
5. Append a unique dated `##` heading in root `HILLCLIMB_LOG.md` with goal, base, conditions, score definition, checks and one contiguous table using the exact header below. Keep the heading and table visible, unindented and outside comments or code fences. Use `###` for notes and separate benchmark tables. Reuse the run throughout the task. Keep private details out. Only the coordinator edits the log. Keep it outside discarded changes.

| Iter | Score / target | Checks | Review | Decision | Evidence |
| --- | --- | --- | --- | --- | --- |
| 0 | 1 / 3 | PASS | - | BASELINE | One of three cases worked at the recorded base. |
| 1 | 2 / 3 | FAIL | - | REVERTED | Faster lookup lost repeated messages. Restored the trial changes. |
| 2 | 2 / 3 | PASS | PASS | KEPT | Shared index preserved duplicates. Focused and full checks passed. |

## Check the record

From the repository root run `python .agents/skills/sunder-hillclimb/scripts/check_log.py` through the project virtual environment on resume and after each decision. The [checker](../scripts/check_log.py) reads the log and reports the best score, streak and next action per run. An optional path audits a separate log. Fix discrepancies against raw evidence before proceeding. The checker verifies arithmetic and sequence only. The coordinator and reviewer verify the actual results.

- Use plain Markdown. Reserve the six-column header for decisions. Put sample logs and raw HTML in separate fixtures. Separate benchmark tables with blank lines and give each its own header and separator. Measurements can include status words and ratios. A row matching the full iteration, score, checks, review and decision format belongs only in the run table.
- Keep the outer pipes and six columns. Use consecutive numbers from 0, a numeric score and fixed positive target in decimal notation. Use `- / 3` for an unmeasurable failed trial with target 3. Include the hypothesis, evidence and next step in the last column or reference a note. Keep literal pipes out of cells.
- Checks are `PASS` or `FAIL`. Mark regressions and apparent gains inside noise as `FAIL`. Review is `-` while absent, `REJECT` for a confirmed blocker or `PASS` for independent approval. Use `PENDING` for a passing gain still awaiting review. Resolve that same row before another attempt. An already satisfactory baseline needs review in row 0. If review disproves a baseline result, correct its score and checks against the new evidence before proceeding.
- Only a reviewed, verified gain raises the best score. `REPLAN` marks each third consecutive reversion. `STOP` means ten without improvement. `TARGET` means the recorded score reached the goal. Verify the final evidence before claiming completion.

## One experiment at a time

1. Choose the highest-impact untried hypothesis within scope. State the prediction and disproof. Use `test-driven-development` for behavior changes or `writing-skills` for skill changes. A deliberate failing test is evidence within the experiment. A failed candidate after verification is a rejected attempt.
2. Implement the smallest coherent change. Update [dated context](../../../../docs/CONTEXT.md), relevant guides, test evidence, affected skills and durable instructions. Check commands and Unreleased notes against behavior. Leave unrelated player guidance untouched. Repeat measurements and the full Sunder suite on stable inputs before keeping. Never remove assertions, hide skipped or failing tests, narrow the workload or count a gain inside measurement noise.
3. For a potential gain use `requesting-code-review`. Give a fresh independent agent the requirements, exact checkout, score, checks and frozen diff from the last keep (initial base for whole-change review). Include staged, unstaged and new files. A commit-only package misses the uncommitted candidate. Require a verdict on requirements, quality, shared ownership, regression risk, evidence and documentation. Verify findings with `receiving-code-review`. A valid blocker defeats a gain. Missing review leaves the candidate pending. Seek another reviewer if possible and never certify your own pass.
4. **KEPT** requires a strict gain over the last kept score, passing gates and independent approval of this candidate. Stage only verified task paths, inspect the staged diff and `git diff --cached --check`. Include the log entry. Commit locally as `hillclimb(iter-N): <summary>`. Verify commit contents and status. Identify commits by run, base and subject or record the resulting ID in the next entry. Do not claim a failed commit succeeded. Reset the no-improvement count only on a keep.
5. **REVERTED** covers a flat, noisy, worse, broken or rejected candidate. Immediately undo only the experiment. In the isolated worktree, compare the final diff against the pre-trial snapshot and reverse only owned changes. Remove only files known to have been created by this trial and still unchanged by others. Never use a blanket hard reset or clean. If ownership is unclear, quarantine the trial and continue from the verified base in a fresh workspace. Preserve the log and failing evidence. Recheck status and the restored baseline. Record the score or failed measurement, reason and what to try differently. Never repeat a failed approach without new evidence.
6. After each three consecutive reversions, reread the log, reconsider the root cause and try a broader structural approach within scope. Do not pause for routine approval. Continue counting across replans. After ten consecutive attempts without improvement, stop at the best verified state and report unmet criteria and blockers. A plateau leaves the goal unmet. Retain rejected evidence even if there is no commit.

## Finish

Use `verification-before-completion` and independent whole-change review before accepting the final gain. Reproduce and address findings, then verify and obtain fresh review on the new candidate. Only a met target with passing checks and explicit final approval is complete.

Use `finishing-a-development-branch` with Sunder's standing [local addon delivery](../../../../docs/DEVELOPMENT.md#local-addon-delivery) decision. Unless scoped out, fast-forward local `master` to the reviewed combined commit and complete packaging and verified Forever installation. Keep the task branch. For repository-only changes retain the task branch without integration or installation. A status request or documentation follow-up grants no new authority.

Report branch, score progression, decisions, evidence, uncertainties and remaining work. Separate automated and simulator results, installation, publication and actual in-game observations. Push, release and game input require separate authorization.
