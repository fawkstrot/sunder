# Sunder hill-climbing log

## 2026-12-21 · Apply the Sunder workflow to every request

Base `71f5d80`, clean `master`. Work is isolated on `codex/sunder-hillclimb`. See the [design](docs/superpowers/specs/2026-12-21-sunder-hillclimb-design.md) and [plan](docs/superpowers/plans/2026-12-21-sunder-hillclimb.md).

Each of the following ten checks earns one point only when demonstrated. Keep all previously earned checks. The original 35 test roots must stay green, the 154 manifest resources and shipped files must stay unchanged, and no real game installation or global Codex settings may change.

1. Load a validated project skill from complete root instructions within 32 KiB and preserve existing project rules.
2. Emit a fixed project reminder for every submitted prompt, even from nested folders, with no prompt capture or mutation.
3. In the dirty Guild repair trial, preserve unrelated changes, log a rejection and commit only the reviewed improvement.
4. In the Auctions design trial, elicit one interactive decision at a time, check Forever and a maintained addon, and identify a single shared owner.
5. In the search trial, replan autonomously after three reversions, stop honestly at ten and reject a faster result with a reviewer-confirmed omission.
6. In the explanation → documentation trial, leave the explanation read-only and give the approved edit a measured, reviewed commit.
7. In the resumed header trial, reconcile the log with Git, retire stale evidence and separate concurrent work and independent review.
8. Demonstrate isolation with real staged, unstaged and untracked fixtures, a rejected attempt and a scoped successful commit in a disposable repository.
9. Replay real and adversarial iteration records mechanically. Reject invalid keeps, score drift and incorrect stopping decisions.
10. Verify the integrated workflow, documentation, command references, packages and final independent review.

| Iter | Score / target | Checks | Review | Decision | Evidence |
| --- | --- | --- | --- | --- | --- |
| 0 | 0 / 10 | PASS | - | BASELINE | No project loop, hook or checker. All 35 roots passed in both checkouts. The optional Blizzard comparison passed in the main checkout and skipped in isolation. |
| 1 | 8 / 10 | PASS | PASS | KEPT | Independent review approved checks 1–8. Guide, skill, hook and five new agent trials passed. Two isolated Git runs preserved unrelated work. |

### Baseline observations

The existing guide exceeds 32 KiB. The injected copy stopped mid-sentence. Five separate simulations used the original instructions. The Guild response protected local edits but lacked a recorded keep decision. Auctions offered plain text questions and repeated process approvals. Search would pause for an “architectural discussion with the user before a fourth” attempt. The documentation trial found “no dedicated task ledger” and the header trial had no durable way to locate the last accepted result. Existing shared ownership and data safeguards remain requirements.

### Experiment 1

A short mandatory entry point plus one shared skill should make the same decisions reproducible across prompts. The fixed reminder reinforces the entry point when trusted.

- The original checkout passed the 35-root CLI suite with the Blizzard source comparison. The isolated baseline passed the same roots without that optional reference. The new `hillclimb` test then failed on the 48,509-byte indexed guide and missing hook.
- With the split, 129 of 129 original nonblank lines were preserved. The root is 25,368 bytes. The skill validator and Codex `skills/list` confirmed the project skill at the root and in `addon/Sunder`. The static reminder returned the same path on unrelated synthetic input in two directories. This exercised the command directly. Live hook execution requires separate trust.
- Five fresh simulations met cases 3–7. Guild rejected a regressing gain. Auctions requested one interactive decision and identified the shared registry. Search rejected missing results and applied both stopping rules. The docs trial kept the explanation read-only. Header resumption preserved the streak, invalidated stale review and divided work. Two further trials confirmed worker boundaries and pending review.
- In a disposable Git repository two runs produced the same scoped commit. A failed gate and a simulated reviewer rejection restored the 1/3 baseline. Only the accepted 3/3 change and log were committed. Source HEAD, index, patches and all fixture bytes matched before and after, including ignored data.
- The focused `hillclimb runner` checks, all 36 roots, dry run and both ZIP comparisons passed. See [validation details](docs/CONTEXT.md). No installation or publication.
