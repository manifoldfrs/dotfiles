# pstack model configuration

These model roles apply when OpenCode or Codex is the parent.

feature, refactoring: codex:gpt-6.2-sol@medium
bug-fix: codex:gpt-6.2-sol@medium
perf-issue: codex:gpt-6.2-sol@medium
hillclimb: codex:gpt-6.2-sol@medium
judgment and prose: agy:gemini-4-neon-high@default
hardest tasks: claude:claude-opus-5-5@high
how explorer: agy:gemini-4-neon-high@default
how explainer: claude:claude-opus-5-5@high
why investigators, synthesizer: inherit-parent
reflect tooling, judgment, divergent, synthesizer: inherit-parent
arena runners: claude:claude-opus-5-5@high, codex:gpt-6.2-sol@medium
arena cross-judge pool: agy:gemini-4-neon-high@default, claude:claude-opus-5-5@high
swarm workers: codex:gpt-6.2-sol@medium
architect runners: claude:claude-opus-5-5@high, codex:gpt-6.2-sol@medium
interrogate reviewers: claude:claude-opus-5-5@high, codex:gpt-6.2-sol@medium
codex writer sandbox: bounded
