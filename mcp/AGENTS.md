# AGENTS.md - MCP Configurations

## Package Identity
MCP setup and configuration guidance for OpenCode, Claude Code and Codex.
Document server changes in `mcp/README.md` and keep machine-local config copies untracked.

## Touch Points / Key Files
- Setup docs: `mcp/README.md`
- Canonical server list: `mcp/shared/servers.json`
- Claude Code import: `mcp_setup.sh install-claude`
- Codex config template: `stow/codex/.codex/config.toml`

## Common Gotchas
- Apply desired MCP changes from the template to existing local Codex configs and restart Codex.
- `install-claude` imports shared definitions (`mcp/shared/servers.json`) into user-scoped Claude registrations, skips identical entries, and refuses conflicting entries.
- Restart Claude Code after importing MCP definitions.
- `mcp/shared/servers.json` owns shared server registrations. The Codex package owns its `jev` registration. For shared changes, run `./scripts/harness_sync.sh` to regenerate shared servers for OpenCode and Codex, and `./mcp_setup.sh install-claude` for Claude Code.

## Pre-PR Checks
```bash
./scripts/harness_sync.sh --check
bash test/claude_mcp_setup_test.sh
```
