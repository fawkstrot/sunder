---
name: sunder-hillclimb
description: Use when handling any request in the Sunder repository, including questions, follow-ups, planning, implementation, debugging, documentation, review and resumed work.
---

# Sunder hill climbing

Start each request with the user's outcome and current authorization. Retain earlier decisions and unfinished work. Respect explicit pauses, cancellations and requests for a proposal before action. Use the root [project guide](../../../AGENTS.md), the latest [context](../../../docs/CONTEXT.md) and relevant Superpowers skills under `.agents/skills/superpowers/`. Sunder's project instructions govern conflicts with generic skill steps, prompts and scripts, including requests to save plans, commit, publish or ask again.

**Delegated agent?** Stay within the assigned checkout, files, base and task. Report evidence, conflicts and unknowns to the coordinator. Do not start another loop, delegate, ask the user, write the shared log, stage, commit or deploy.

## Choose the work for this message

| User intent | Action |
| --- | --- |
| Question, status, investigation or review only | Inspect relevant evidence, check the answer against the request and respond. Keep the checkout read-only. No log, commit or installation. |
| Plan or design only | Use Superpowers brainstorming and writing-plans as appropriate. Research the design below. Give the requested proposal and wait when approval is requested. Save files only if authorized. |
| Make a change, including docs, tests or skills | Read and follow the [implementation loop](references/iteration.md) before editing. Continue an existing run when the objective is unchanged. |
| Package or hand off an addon build | Follow [local addon delivery](../../../docs/DEVELOPMENT.md#local-addon-delivery) through verified installation unless the user limits scope. |
| Clarification during work | Apply it to the active objective. Recheck affected assumptions and evidence. A side question need not restart the run. |

**Questions are interactive.** Resolve what the repo and conversation already answer. For a real product choice, missing authority or blocker, use `request_user_input_async` or the host's interactive equivalent with exactly one question. Explain what changes, recommend a choice when useful and allow a custom answer. Wait for the answer before dependent work. Continue independent checks. If no prompt tool exists, ask only that one question in its own conversational turn. Never send a list, repeat a settled decision or request routine iteration approval.

## Inspect the rendered interface

For every UI change, design review or UX audit, the coordinator and each assigned visual reviewer must **personally open and inspect the actual screenshots or images** for the surfaces they assess. The coordinator covers the entire requested scope, even when work is split across agents. Use the [visual review procedure](references/iteration.md#visual-review) for evidence, fixes and fresh comparisons. Apply it to read-only reviews using available images without expanding permission. State which views could not be seen and leave them visually unverified.

## Ground addon plans and changes

Read [module invariants](../../../docs/AGENT_INVARIANTS.md). Trace the existing owner and all consumers before designing. Check the relevant Forever API and native UI implementation and compare a maintained popular addon addressing the same problem. Use the [research procedure](references/iteration.md#research-and-shared-ownership) in planning and recheck assumptions during execution. Prefer one tested owner, shared design primitives and thin adapters. Keep private data out of searches and logs.
