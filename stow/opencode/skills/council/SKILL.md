---
name: council
description: Reviews a change, design, or plan with Astra, Kimi and DeepSeek in parallel and repeats after fixes. Use when the user asks for council or council with a score target.
disable-model-invocation: true
---

# Council

From OpenCode or Codex, run all independent reviews through the OpenCode CLI.
Only the parent decides what to change, and only within the user's authorization.

## Set the scope

Use the user's scope, or ask if the review target or intent is unclear.
If fixes are authorized, resolve known in-scope issues and failing checks before the first round.
For review only, disclose known issues in the brief instead.
Treat an argument such as `9.5` as a minimum score out of 10 for every member.

## Run a round

Require all three reviewers in every round.

| Member | Route |
| --- | --- |
| Astra 6.3 | OpenCode `openai/gpt-6.3-astra#high` |
| Kimi K3.1 Pro | OpenCode Go `opencode-go/kimi-k3.1-pro#max` |
| DeepSeek V4.1 Flash | OpenCode Go `opencode-go/deepseek-v4.1-flash#high` |

Prepare one self-contained `brief.txt` in a private temporary directory with the question, intent, scope, working directory, snapshot or plan, known issues, and observed check results.
For code, include the base SHA and inline diff.
Remove secrets before sending the brief.
Run the bundled runner once from that directory and allow the full 15 minutes for the round.
If the shell enforces a timeout, set it longer than 15 minutes.
If OpenCode moves the command to the background, wait for its completion notification without starting another round.
Keep the reviewed files unchanged while waiting for it to finish.

```bash
node "$HOME/.config/opencode/skills/council/round.mjs" < brief.txt
```

In Codex use `$HOME/.codex/skills/council/round.mjs` for the same runner.
The runner requests a verdict, score and evidence from each member in parallel.

## Stop on any failure

If the runner fails, times out, is interrupted, or returns fewer than three usable reviews, immediately send the user a **COUNCIL STOPPED** message in the current chat and end the turn.
Name the failed reviewer and reason when known, highlight any usage limit, and state that the round is incomplete and work is paused.
Never expose credentials or raw provider logs.
Do not retry, substitute reviewers, use partial results, make fixes, commit, push, or continue the surrounding task.
Wait for the user's explicit instruction to resume with a fresh full round.

## Resolve findings

Check the evidence yourself and merge duplicate findings.
Treat each review as advice, not a vote that overrides a real defect or an authorization to expand scope. Do not let the reviewers cause scope creep.

If fixes are authorized, make justified in-scope changes, validate them, and start a fresh round with all three reviewers on the updated version.

Carry forward the previous findings and what changed or was declined, with reasons.

Stop with approval only when all three reviewers approve the same version and meet the requested score threshold, if any.
If fixes are not authorized or disagreement remains with no actionable next step, report unresolved findings without repeating an unchanged round.

## Report

Report the number of rounds, each member's verdict and any scores (use `no score` when none was given), what changed, and what remains unresolved or unverified.
Do not publish the report or edit a PR unless authorized.

Adapted from [Theo Browne's Council skill](https://github.com/t3dotgg/tstack/tree/main/skills/council) (MIT).
