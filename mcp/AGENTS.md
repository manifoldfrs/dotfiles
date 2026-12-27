# AGENTS.md - MCP Configurations

## Package Identity
MCP setup and configuration guidance for OpenCode and Codex.
Document server changes in `mcp/README.md` and keep machine-local config copies untracked.

## Touch Points / Key Files
- Setup docs: `mcp/README.md`
- Canonical server list: `mcp/shared/servers.json`
- Codex config template: `stow/codex/.codex/config.toml`

## Common Gotchas
- Apply desired MCP changes from the template to existing local Codex configs and restart Codex.
- `mcp/shared/servers.json` owns shared server registrations. The Codex package owns its `jev` registration. For shared changes, run `./scripts/harness_sync.sh` to regenerate shared servers for OpenCode and Codex.

## Pre-PR Checks
```bash
./scripts/harness_sync.sh --check
bash test/harness_sync_test.sh "$PWD"
```
