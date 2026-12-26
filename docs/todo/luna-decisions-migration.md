# Move Jev workflows to Luna Decisions

## Research update · December 15, 2026

Luna supports all three question types behind the twelve Jev tools in [this configuration](../../stow/opencode/skills/shared/jev/reference/tools.md).
The published MCP package still lacks an OpenAI provider.
Switching the model requires an adapter and a check that the same evidence leads to the intended action.
Direct CI and application clients need separate changes because they bypass MCP.

I checked dotfiles at `4924061`, the local Codex registration, npm releases and upstream CI.
The model results below come from upstream tests.
I have not run a live Luna comparison on these workflows.

| Where | What depends on Jev | What has to survive the switch |
| --- | --- | --- |
| Developer tools | Twelve MCP tools, tool-specific prompts, local validation and action thresholds | Callers see the same names and result shapes, including uncertainty and errors. |
| GitHub Actions | Direct TypeScript calls for code, tests and evidence behind a review agent’s claims | The advisory comment distinguishes an unsupported claim from an unavailable check. |
| Application | Direct provider calls for product decisions | Each data owner’s consent, the downstream action, and the record of what happened stay accurate. |

### What the two APIs actually return

| [TypeSafe System One](https://docs.typesafe.ai/api) | [OpenAI Decisions](https://developers.openai.com/api/reference/resources/decisions/methods/create) | Consequence |
| --- | --- | --- |
| Structured `state` and keyed questions | Shared `input`, including `input_json`, and up to 400 named questions | Preserve structured instructions and criteria separately from untrusted evidence. Match answers by name and reject duplicates. |
| `noul` with optional true and false criteria | `predicate` returns a probability, or a two-option `choice` can describe each side | With a choice, read the probability of true even when false wins. The winning option’s confidence would invert strong negatives. |
| Choice keyed by candidate ID | 2–255 choices with a distribution returned as an array | Rebuild the ID map, validate membership and preserve abstentions. The MCP classifier allows up to 250 classes. |
| Score with a legend | 2–10 ordered levels and a probability-weighted, zero-based score | Rebuild the legend from the request, retain the fractional score and keep rounding in the existing caller. |
| Callers expect validated answers | A single question can return a refusal alongside valid answers | Preserve the caller’s existing failure boundary. Never convert a refusal to false, zero, or a clean screen. |

[Decisions is generally available](https://developers.openai.com/api/docs/guides/decisions) with `gpt-6-luna`.
Its support for JSON and prompt caching makes it worth retesting the older adapter’s pretty-printed text encoding.
The 400-question ceiling does not increase the amount of a PR the current checker reads.
[Jev 1.14](https://docs.typesafe.ai/models) also has a bounding-box question with no direct Decisions equivalent.
None of the twelve MCP tool contracts requires it.

### How to test the twelve tools

| Tools | Compare the action each model triggers |
| --- | --- |
| `screen` | Record clean pages withheld and suspicious pages admitted. A failed check must withhold the text. |
| `verify`, `compare`, `audit` | Distinguish contradiction, missing evidence and a wrong extracted value. Include an omitted value that the source actually contains. |
| `noul`, `decide` | Test negative statements and choices where every option fails a requirement. Preserve the option to abstain. |
| `find`, `rerank`, `classify` | Check no-match cases, the full ordering and close calls that should go to review. |
| `extract` | Check that every returned value is a verbatim candidate and that truncated candidates prevent automatic acceptance. |
| `review`, `gate` | Use a correct patch with an unsupported test claim and an incomplete patch with passing tests. Neither should pass the completion gate automatically. |

### What has actually been tested

I reproduced `Unknown JEV_PROVIDER` by calling the installed `@jkudish/jev-mcp@0.15.0` provider resolver with `JEV_PROVIDER=openai` in an isolated process without credentials.
The compatible endpoint expects the Jev protocol, so pointing it directly at Decisions cannot translate the payload.
The [provider PR](https://github.com/jkudish/jev-mcp/pull/60) is still a draft with failing CI, the [transport PR](https://github.com/jkudish/jev-agent-tools/pull/8) is open with passing CI, and [Discern](https://github.com/jkudish/jev-mcp/pull/61) remains unpublished under `@jkudish/discern-mcp` on npm.

The transport author reports **30/30 for TypeSafe, 28/30 for Luna with true/false choices and 23/30 for Luna with predicates** on a hand-labeled set during beta.
The MCP author also reports **21/21 live tests on each** with the paired development builds.
Those results answer different questions.
The tools can complete their workflows even when some judgments change.
Neither test measures accuracy on this configuration’s web screening, PR reviews or application decisions.

### Credits and data handling

[OpenAI lists $500 per full Pro 500 billing cycle](https://developers.openai.com/api/docs/guides/chatgpt-api-credits) after activation, prorated initially, for one linked API organization.
CI can draw on the grant when its project key bills that organization.
A project key in a different organization draws on that organization’s balance.
Signed-in Codex usage is separate.
At renewal unused monthly credits expire, and after free credits run out purchased credits are used before requests [fail with HTTP 429](https://help.openai.com/en/articles/20001626-api-credits-benefit-for-eligible-chatgpt-subscriptions).

At published uncached input rates, 100 million tokens cost $4.20 on Jev and $10 on Decisions, both with free output.
That comparison assumes equal token counts and excludes the separate review agent.
The more consequential difference for private diffs and conversations is retention.
[TypeSafe](https://help.typesafe.ai/articles/5974925716-how-is-submitted-data-used-or-retained) gives no fixed standard period and offers free zero data retention by request.
[OpenAI](https://developers.openai.com/api/docs/guides/your-data) lists up to 30 days of default abuse monitoring for Decisions and requires approval for zero data retention.
Verify the settings on each receiving project before sending private inputs.

## Migration checklist

The target is OpenAI Decisions with `gpt-6-luna` for every active Jev workflow in the personal agent stack, CI and application code.
Preserve the tools, checks, and user-visible outcomes that callers depend on.
Keep the `jev` server name and `jev_*` tool names as compatibility names where existing callers depend on them.
Report Luna as the actual provider in diagnostics and user-facing review output.

## 1. Inventory callers and capture the Jev baseline

- [ ] Use `git grep -inE 'jev|typesafe|systemone'` in dotfiles and each dependent repository to find active callers, configuration, tests, and docs.
  Record each caller's entry point, credential owner, input data, expected action, and behavior when the provider cannot answer.
  Mark archived Pi and OpenCode setup, historical docs, and stored judgment records as historical.
- [ ] Check actual registrations on the Mac, `agentbox`, and any other host that runs the shared config.
  Inventory Codex in Rex, Codex desktop and Cloud, Claude Code, Antigravity CLI, Grok Build, ChatGPT Work, and Dots.
  Record which checks each can call and which hooks actually run.
- [ ] Capture a small labeled baseline for every callable tool.
  Include clean and suspicious external text, supported and unsupported claims, incomplete patches, borderline review results, and the existing unavailable-provider behavior.
  For PRs include ordinary, large, and test-only diffs, plus a new push to an existing PR.
  Store expected actions and sanitized evidence with the fixtures.

## 2. Set up API projects and prove the adapter

- [ ] Claim Pro 500 API credits if they are still unclaimed.
  Confirm that the grant is visible in the linked API organization.
  Give personal tooling, any hosted MCP server, CI, and production separate project credentials as applicable.
  Use the linked organization for eligible usage and the organization the project owner approves for its private code and customer data.
  Confirm that a synthetic Decisions call records usage in the intended project before adding any work data. [API credit terms](https://help.openai.com/en/articles/20001626-api-credits-benefit-for-eligible-chatgpt-subscriptions) · [API projects](https://help.openai.com/en/articles/9186755-managing-your-work-in-the-api-platform-with-projects)
- [ ] Recheck the published MCP package and upstream CI.
  Use a released, verified adapter when available.
  If the migration goes ahead sooner, pin a reviewed build or backport of the upstream transport and MCP changes.
  Record its source commit, dependency versions, and real test results. [MCP provider PR](https://github.com/jkudish/jev-mcp/pull/60) · [Transport PR](https://github.com/jkudish/jev-agent-tools/pull/8) · [Discern release PR](https://github.com/jkudish/jev-mcp/pull/61)
- [ ] Run the adapter against `POST /v1/decisions` with `gpt-6-luna`.
  Check the translation of `noul`, choice, score, shared evidence, and structured criteria.
  Validate answer names, types, allowed choices, probability distributions, and score ordering.
  Handle refusals, missing answers, malformed responses, timeouts, and rate limits explicitly.
  Preserve each tool's behavior on failure, including the external-text screen's refusal to pass unjudged text.
  Inventory any image or bounding-box use separately and prove the behavior if a live caller depends on it. [Decisions API](https://developers.openai.com/api/docs/guides/decisions)
- [ ] Replay the labeled fixtures through both providers.
  Cover all twelve tools: screen, verify, noul, find, rerank, classify, decide, compare, extract, audit, review, and gate.
  Record expected and observed actions, false passes, false blocks, refusals, latency, and token usage.
  Evaluate cutoffs against labeled outcomes because the same probability can produce different decisions across providers.
  Resolve unexplained action changes and failed cases before switching live defaults. [Current tool contracts](../../stow/opencode/skills/shared/jev/reference/tools.md)

## 3. Switch the personal agent stack

Codex pins 0.15.0 in both the template and live config, while the shared server registry uses an unversioned package.
The [Claude caller](../../stow/claude/.claude/mods/jev-checks/hooks/mcp.ts) calls server `jev` by name and parses JSON text.
Its shared code uses screen, verify, audit, classify and rerank, including edit-scope checks and batched records.
The Antigravity hook matches server and tool names in transcripts.
Changing names can trigger a repeat check even after a valid answer.
Test both registrations with the same pinned build and check the separately enabled TypeSafe skill for direct calls.

- [ ] Update the [Codex-owned registration](../../stow/codex/.codex/config.toml) and [shared MCP registry](../../mcp/shared/servers.json).
  Preserve Code Mode exposure, approval settings, and fetch-and-screen ordering.
  Update the [global rules](../../stow/opencode/.config/opencode/AGENTS.md), [Jev skill](../../stow/opencode/skills/shared/jev/SKILL.md), and [decision-models skill](../../stow/opencode/skills/shared/decision-models/SKILL.md) for the Luna-backed tool contract.
  Keep exact lookups, permissions, and action policy in code.
- [ ] Review the [Claude Code hook source](../../mcp/shared/jev.ts) and [Antigravity Stop hook](../../stow/antigravity/.gemini/config/hooks/agy-jev-stop.sh) against the new results.
  Regenerate managed copies through `scripts/harness_sync.sh` if their canonical sources change.
  Run `./scripts/harness_sync.sh --check`, `./scripts/validate-dotfiles.sh`, and `bash test/run_tests.sh`.
  Syntax-check each changed shell script with `bash -n`.
- [ ] Apply the smallest live changes after approval and restart clients where required.
  Verify a real Luna call in each fresh client session, including Grok's inherited MCP registration.
  In Claude Code, exercise the `jev-checks` mod.
  In Antigravity, observe the Stop hook request a missing check and accept a completed one.
  Repeat the checks on `agentbox` and other active remote hosts. [Harness guide](../agents.md#jev-judgments)
- [ ] Republish the shared skill bundle for ChatGPT Work and Codex Cloud.
  Configure a callable backend and its credentials in each target that needs it.
  Confirm an actual judgment from a fresh task, since skill discovery alone verifies the instructions. [Distribution guide](../agents.md#codex-cloud) · [Codex MCP](https://learn.chatgpt.com/docs/extend/mcp)
- [ ] Preserve existing guardrail behavior when changing its judgment provider.
  If automatic boundary flags are part of the rollout, use a supported Codex hook to display the warning or deny a covered action.
  Keep platform permissions and deterministic shell checks in force.
  Verify a safe action, a flagged action, and a provider outage inside Codex.
  Record how hook output appears in the UI. [Codex hooks](https://learn.chatgpt.com/docs/hooks)

## 4. Verify ChatGPT and Dots access

- [ ] Connect an authenticated remote MCP plugin for the judgment tools used in ChatGPT.
  Confirm the tools are allowed on the account and in the workspace.
  Pro supports custom MCP with read and fetch permissions.
  Verify that the proposed judgment tools appear and return a result before depending on this route. [ChatGPT custom MCP](https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt)
- [ ] Test one interactive Dot call and one scheduled Dot call with the Mac offline.
  Capture which tool ran, the returned provider and model, and whether a confirmation blocked unattended execution.
  If the plugin is unavailable, test delegation to a Codex environment that can call Luna.
  For PR summaries, also test reading the Luna-backed advisory comment through the GitHub plugin.
  Record those routes as delegated judgment or result consumption, and keep direct scheduled parity open until observed. [Dots](https://learn.chatgpt.com/docs/dots)

## 5. Compare advisory PR reviews

- [ ] Replay ordinary, test-only and large PRs with identical evidence.
  Freeze the revision, problem statement, code and test diffs, and any review agent’s claims and cited hunks.
  Record where evidence was omitted.
- [ ] Check problem clarity, confidence and claim support independently.
  For a checker with a 0.50 support cutoff, moving from 0.49 to 0.51 can admit a new claim and change the final score.
  Compare the final comments against human labels and report results by unique PR as well as by run.
- [ ] Distinguish job success, a posted comment, a skipped judgment and an uncertain verdict.
  Test provider outages and a second push to the same PR.
  Preserve the base-branch checker, secret restrictions and advisory status.

## 6. Validate application decisions separately

- [ ] Trace direct API clients independently of MCP.
  Replay the actual request builders with synthetic data for each user-visible decision.
  Check whether low confidence, refusals and missing evidence leave the result unresolved.
- [ ] Verify the provider is authorized for each data owner before transmitting inputs.
  Test revocation during a request, preserve historical records and record the provider and model for new decisions.
- [ ] Test the user-visible outcome and stored result in staging.
  Roll back only to a provider covered by current consent.

## 7. Close the migration

- [ ] Record a rollback point for each live client, the PR workflow, and production before its cutover.
  Roll back the affected path if it starts passing invalid judgments, loses authorized access, or breaks its documented workflow.
- [ ] Recheck the inventory for active TypeSafe calls after the last cutover.
  Remove obsolete credential forwarding and provider setup once the corresponding rollback window closes.
  Remove or migrate active TypeSafe-only evals and preserve fixtures needed to replay historical behavior.
- [ ] Mark full parity complete when each required client and workflow has a real Luna receipt, failure paths behave as intended, provider consent is honored, and no active path still bills TypeSafe.
  Record unverified ChatGPT or Dots paths as open with their observed blocker.
