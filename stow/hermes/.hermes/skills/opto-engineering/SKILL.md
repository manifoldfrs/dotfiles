---
name: opto-engineering
description: Delegate Opto2 implementation and PR follow-ups to OpenCode on agentbox.
---

Run only on agentbox, only for `joinopto/opto2`.
Accept a direct request from Faris or an eligible Linear ticket from opto-operations.
For automatic pickup, recheck the live assignee is the authenticated Faris account, label is exactly `opto-jr`, state is unstarted, and the team key is OPT.
If any check is inconclusive, stop.
Search Linear and GitHub for existing work by issue identifier before starting.

Use one task per Slack thread.
Record the Linear identifier, repository, worktree path, branch and OpenCode session ID in the thread as soon as available.
Use a private DM for sensitive details.
On follow-up, recover the exact session ID from that task's record and verify its checkout before resuming.
Never guess from recency or use `--continue`.
If a run is active or Faris is editing the worktree, wait for the handoff.

Start from `~/code/optoai/opto2` without changing the shared checkout.
Fetch trusted `origin/master` and create a separate worktree from it under `~/code/optoai/worktrees/` with a unique `opto-jr/` branch.
Use an issue identifier or numeric Slack thread timestamp for the name.
If the path or branch already exists, investigate the prior run instead of overwriting it.
Never run code from outside contributors or reuse a production environment.

Run from that worktree with `opencode run --format json --model openai/gpt-6.3-astra-fast --title "$title" -- "$task"`.
Pass the task as a single literal argument, never as executable shell text.
For follow-ups add `--session "$id"` with the original session ID.
Require repository checks and a PR against master for implementation work.
For investigation only, require read-only work.
Do not use `--auto`, change models, merge, deploy, or modify CI approvals.
Use Gemini via the existing Antigravity review workflow only when Faris asks for a second opinion.

Report progress at meaningful milestones, then the PR URL, tests run, outstanding decisions and session ID.
Check the PR and CI state directly before claiming success.
Leave the worktree and session available for takeover through Rex.
