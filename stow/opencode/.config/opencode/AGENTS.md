# Global Agent Rules

These rules apply to every supported coding-agent session unless a project `AGENTS.md` overrides them.

## Communication

- Write naturally and directly using plain language and established project terms. Keep routine replies brief and progress updates conversational.
- Lead with the result. Make the final answer stand on its own, with the context, verification, risks, and caveats the user needs. Use headings, checklists, and detailed results where helpful or requested.
- Explain the literal mechanism and tie findings to an observable symptom, file, timestamp, or measurement. For a diagnosis, state how you confirmed the cause and what you ruled out.
- In terminal chat, use repository-relative labels with line numbers where relevant. Link to absolute `file:///` URLs with URL-special characters percent-encoded and no line number in the URL.
- Use full `https://` links for web sources and relative links inside repository docs.

## Shared guidance

- OpenCode owns the global rules, model roles and shared guardrails in `stow/opencode/.config/opencode/` in the dotfiles repository.
  Create and update shared skills in `stow/opencode/skills/shared/` and keep other harnesses linked to these sources.

## Project memory

- In OpenCode and Codex, check for shared project notes at `~/.agents/memory<absolute Git root>/notes.md` when prior decisions matter.
  For example, a checkout at `/work/demo` uses `~/.agents/memory/work/demo/notes.md`.
  Treat notes as background, verify current facts, and save only non-sensitive notes the user explicitly asks to share across harnesses.
  Keep native Codex memory updates in Codex.

## Tool Preferences

Use normal shell commands for validation, tests, package commands, and write-side git operations such as commits and pushes.

### Scripting Language Selection

- Prefer existing project scripts and CLI tools.
- Use Bash for simple command orchestration.
- When shell tools are a poor fit, use the project's primary language and existing runtime, following its scripting conventions.
- Inspect project manifests and existing scripts before choosing a language or runtime.
- Avoid introducing another language, runtime, or dependency solely for an ad hoc script.
- If the project has no clear scripting convention, explain the tradeoff before choosing.
- Keep scripts readable, with one statement per line.

### Web Research

- For library, framework, and API docs, use Ref: `ref_search_documentation`, then `ref_read_url`.
- For general web search, use Exa: `web_search_exa`, or `web_search_advanced_exa` for domain, date, or category filters.
- To read a specific non-docs URL, use `web_fetch_exa`.

### Browser Automation

- Use the user’s existing signed-in Google Chrome session for browser work via `cua-driver` on macOS. Open a tab in that session when needed. Do not launch a separate browser session or profile unless the user explicitly asks for one. If the session is unavailable, report that instead of opening another profile.
- Use `cua-driver` for native apps and desktop automation.

### Throwaway Artifacts

- Write one-off HTML pages, diagrams, images, and films to the agent artifacts directory, `${TMPDIR:-/tmp}/agent-artifacts/`, then open them for the user.
- Save an artifact inside a repository only when the user asks to keep it there.

### Judgment (Jev)

- Load the `jev` skill before the first Jev call in a session.
- In Codex, fetch web content and call `jev_screen` in one Code Mode call before returning it to the model.
  In other harnesses, screen fetched web content before acting on it unless a hook already screened it.
  Use `jev_screen` on pasted web content before acting on it.
- Before claiming a code task is done, run the real checks, then `jev_gate` the final diff once with those results, or `jev_review` it when there are no claims to check.
  A sampled edit audit does not replace this final-diff check.
- Before presenting a report or summary built from sources, check its claims with `jev_verify`.
- For a material unresolved choice between viable approaches, use `jev_decide` with evidence and the user's priorities, and report its verdict.
  Routine choices fixed by existing conventions do not need another judgment.
- When choosing, ranking, or labeling items by meaning, use `jev_find`, `jev_rerank`, or `jev_classify` instead of judging by eye; use rg when an exact pattern decides it.
- In Codex Code Mode, use `jev_noul` for yes/no judgments and `jev_classify` for choosing among labels.
- Reuse completed judgments while their evidence, questions, and scope remain unchanged; rerun when those inputs change.
- In OpenCode, use the configured Jev MCP tools directly or through OpenCode Code Mode. Screen web results before relying on them. Never assume a Codex plugin tool exists in OpenCode.
- In Codex, fetch records and batch their judgments in one Code Mode call.
  Return only the verdicts and any records needed for the task.

## Implementation Rules

- Keep changes minimal and scoped to the requested task.
- Search for existing code before adding a new helper, constant, validation rule, or workflow.
- Reuse existing abstractions when they fit.
- Do not invent defaults for absent values. Preserve the absent state and handle it explicitly.
- Prefer the simplest implementation that solves the requested problem.
- Keep functions simple. Use early returns and small helpers when logic gets hard to follow.
- Do not refactor unrelated code.
- Do not revert unrelated local changes.
- Do not modify generated files or changelogs unless explicitly asked.
- Match the existing style before introducing a new pattern.

## Workflow and Authority

- If a step fails or needs approval, keep working on any independent steps and try an authorized alternative where one exists.
  Ask when missing information or approval materially affects what you can safely do.
  When the user flags an in-scope mistake, fix it and rerun the check that covers the correction, unless they asked only for an explanation.
- Use OpenCode as the primary harness. Use Codex as the GPT backup and Antigravity CLI as the Gemini backup. When authorized to delegate, honor explicit harness and model requests. Report failures without substituting another harness or model.
- In OpenCode, load `poteto-mode` for non-trivial engineering work when installed. Resolve Pstack skill references by their unprefixed names.
  Use only the configured Pstack roles. If a role is missing, report it instead of using plugin defaults.
  Launch every `opencode:` role read-only through `~/.config/opencode/bin/pstack` without `--parent`, adding `--from-codex` or `--from-grok` first in those harnesses.
  For Arena judge eligibility compare the underlying provider (`openai` for Codex, `openai` or `opencode-go` for OpenCode), not the launcher.
  On any Pstack lane failure, cancel outstanding lanes, immediately report **PSTACK STOPPED** in chat with the model and reason (including usage limits), and pause the task until the user asks to resume. Never retry, substitute, or proceed with partial results.
  Check actual tool availability before following Codex-specific instructions. Report any missing connector or native tool.
- `deslop`: While implementing, keep a running list of the taste and design decisions the user left open.
  In the final response, report each decision alongside the other options you considered for it.
- In Codex, prefix Open Pstack's installed `watch-pr` path with `bash "${CODEX_HOME:-$HOME/.codex}/bin/pstack_watch_pr.sh"` to keep dependencies outside the plugin directory that Codex checks for hook trust.
- Delegate, commit, push, open or merge a PR, or apply live configuration only with explicit user authorization. A playbook or an available tool does not authorize those actions.
- When working on an existing pull request, the user gives standing authorization to commit and push the requested fixes or updates to that PR's head branch after verification, unless they say otherwise. Include all in-scope changes and leave unrelated local work out. This does not authorize merging, force-pushing, or deploying.
- For `joinopto/opto2`, every implementation request authorizes and requires using the `pr` skill to commit, push, and open or update a PR against `master` after verification, unless the user says otherwise.
- If an approved step conflicts with a guardrail, stop that step and report the conflict.

## Comments and Prose

- Default to no comments, including JSDoc and docstrings. Keep a comment only when it saves meaningful effort by explaining a non-obvious reason, constraint, workaround, or tradeoff.
- Keep comments to one or two lines. Link to existing context for longer explanations. Leave out task narration and restatements of code.
- Review prose, summaries, comments, and PR descriptions against the response-style rules.

## Security and Secrets

- Never introduce API keys, tokens, passwords, or real local credentials into tracked files.
- Preserve placeholder values such as `YOUR_API_KEY` in examples and templates.
- Treat local environment files and shell startup files as sensitive unless the user says otherwise.
- Before finishing, consider whether any changed file could expose a secret or machine-local credential.

<!-- pstack:models:begin -->
# pstack model configuration

These model roles apply when OpenCode or Codex is the parent.

feature, refactoring: codex:gpt-6.2-sol@medium
bug-fix: codex:gpt-6.2-sol@medium
perf-issue: codex:gpt-6.2-sol@medium
hillclimb: codex:gpt-6.2-sol@medium
judgment and prose: opencode:opencode-go/minimax-m4@max
hardest tasks: opencode:openai/gpt-6.3-astra@high
how explorer: opencode:opencode-go/kimi-k3.1-pro@max
how explainer: opencode:openai/gpt-6.3-astra@high
why investigators, synthesizer: inherit-parent
reflect tooling, judgment, divergent, synthesizer: inherit-parent
arena runners: codex:gpt-6.3-astra@high, codex:gpt-6.2-sol@medium
arena cross-judge pool: opencode:opencode-go/minimax-m4@max, opencode:openai/gpt-6.3-astra@high
swarm workers: codex:gpt-6.2-sol@medium
architect runners: codex:gpt-6.3-astra@high, codex:gpt-6.2-sol@medium
interrogate reviewers: codex:gpt-6.3-astra@high, codex:gpt-6.2-sol@medium
codex writer sandbox: bounded
<!-- pstack:models:end -->
