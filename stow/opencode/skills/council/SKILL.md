---
name: council
description: Reviews a change, design, or plan with Astra and Gemini Neon in parallel and repeats after fixes. Use when the user asks for council or council with a score target.
disable-model-invocation: true
---

# Council

From OpenCode or Codex, coordinate independent reviews of the same change, design, or plan through each reviewer's CLI.
Only the parent decides what to change, and only within the user's authorization.

## Set the scope

Use the user's scope, or ask if the review target or intent is unclear.
If fixes are authorized, resolve known in-scope issues and failing checks before the first round.
For review only, disclose known issues in the brief instead.
Treat an argument such as `9.5` as a minimum score out of 10 for every member.

## Run a round

Run only these two reviewers in every round.

| Member | Route |
| --- | --- |
| Astra 6.3 | Codex `gpt-6.3-astra`, high reasoning |
| Gemini 4 Neon | Antigravity CLI `gemini-4-neon-high` |

Give both reviewers the same brief: question, intent, scope, working directory, snapshot or plan, known issues, and observed check results.
For code, specify the base SHA and put the diff inline so both reviewers can inspect the same snapshot.
Tell each member to answer from the supplied material without calling tools, editing files, or publishing anything.
Ask for an explicit approval verdict, plus evidence and the smallest suggested fix for each finding.
For code reviews or when the user supplies a target, also ask for a score out of 10.

Launch both commands in parallel as separate jobs, with a timeout for each.
Run them from the same disposable directory outside the repository and put the self-contained brief in `brief.txt` there.
Use the existing Codex and Antigravity sign-ins.
Check the exact Neon model with `agy models` before launching it.

```bash
codex exec --model gpt-6.3-astra -c 'model_reasoning_effort="high"' \
  --ignore-user-config --sandbox read-only --skip-git-repo-check --ephemeral \
  --output-last-message astra.txt - < brief.txt
```

```bash
agy --model gemini-4-neon-high --effort high --mode plan --sandbox \
  --output-format json --print-timeout 420s -p="$(cat brief.txt)" > neon.json
```

Require successful exits, a verdict from each reviewer, and any requested scores.
For Codex, use `astra.txt` and check that the run selected `gpt-6.3-astra` with high reasoning.
For Neon, require `.status == "SUCCESS"`, use `.response`, and record `.conversation_id`.
Keep the reviewed files unchanged until both completion notifications arrive.
Follow each route's failure handling and retry the same member once where appropriate.
An explicit approval with no findings is a valid reply.

## Resolve findings

Check the evidence yourself and merge duplicate findings.
Treat each review as advice, not a vote that overrides a real defect or an authorization to expand scope. Do not let the reviewers cause scope creep.

If fixes are authorized, make justified in-scope changes, validate them, and start a fresh round with both reviewers on the updated version.

Carry forward the previous findings and what changed or was declined, with reasons.

Stop with approval only when both reviewers approve the same version and meet the requested score threshold, if any.
If a member is unavailable, fixes are not authorized, or disagreement remains with no actionable next step, report the run as incomplete or unresolved rather than repeating an unchanged round.

## Report

Report the number of rounds, each member's verdict and any scores (use `no score` when none was given), what changed, and what remains unresolved or unverified.
Do not publish the report or edit a PR unless authorized.

Adapted from [Theo Browne's Council skill](https://github.com/t3dotgg/tstack/tree/main/skills/council) (MIT).
