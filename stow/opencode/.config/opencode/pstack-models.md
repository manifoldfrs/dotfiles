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
