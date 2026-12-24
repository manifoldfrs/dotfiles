# MCP Configurations

Run the commands in this guide from the repository root.

- For a new machine, [set your API keys](#api-keys), then follow the steps for [OpenCode](#opencode), [Codex](#codex), [Claude Code](#claude-code) or [Antigravity CLI](#antigravity-cli).
- To check which tools are available, see [configured servers](#configured-servers), [X search](#x-search-in-codex) and [Excalidraw](#excalidraw-in-codex).

## Source of truth and sync

Edit [`shared/servers.json`](shared/servers.json) for shared Model Context Protocol (MCP) servers.
For Codex’s own Jev and Excalidraw entries, edit the [Codex template](../stow/codex/.codex/config.toml) directly.

After changing shared servers, update each harness.

1. Run `./scripts/harness_sync.sh` to regenerate the shared blocks in OpenCode and the Codex template.
   The isolated preflight checks that these blocks match the shared definitions.
2. Copy the desired changes into any existing `~/.codex/config.toml` and restart Codex.
3. Run `./mcp_setup.sh install-claude` to import shared servers, then restart Claude Code.

| Harness | Config file | How it stays in sync |
| --- | --- | --- |
| **OpenCode** | `~/.config/opencode/opencode.json` | Stow links the tracked config. Sync preserves the local Excalidraw definition. |
| **Codex** | Machine-local `~/.codex/config.toml` | First setup copies the tracked template. Apply desired MCP changes to existing local files explicitly. |
| **Claude Code** | `~/.claude.json` | Machine-local registrations imported by `./mcp_setup.sh install-claude` |
| **Antigravity CLI** | `~/.gemini/config/mcp_config.json` | Machine-local registrations managed by `agy mcp` |

## OpenCode

Start OpenCode from a login shell with `REF_API_KEY`, `EXA_API_KEY`, `X_API_AUTHORIZATION` and `TYPESAFE_API_KEY` exported.
Keep their values in the machine-local shell configuration.
After changing the environment, run `opencode service restart` from that shell.
Run `opencode mcp auth superlogical` for Rex community access and `opencode mcp list` to check connections.
OpenCode reads environment placeholders from the linked file, so never put credentials in that file.

## Configured servers

The Exposure column describes Codex.

| Server | Purpose | Exposure | Auth / notes |
| --- | --- | --- | --- |
| **Ref** | Library and framework documentation search | Direct (and Code Mode) | `REF_API_KEY` |
| **Exa** | General web search and page fetching | Direct (and Code Mode) | `EXA_API_KEY` |
| **Jev** | Typed judgments from TypeSafe's Jev model | Code Mode | `TYPESAFE_API_KEY`; Codex pins the MCP package |
| **Chrome DevTools** | Isolated browser inspection, console, network, screenshots | Code Mode | Isolated Chrome with usage statistics disabled; never attaches to your personal browser profile |
| **Superlogical** | Rex Beta docs, changelog, and community feedback | Code Mode | OAuth via `/mcp` after registering |
| **X** | Search public posts through the official read-only X MCP | Direct (and Code Mode) | `X_API_AUTHORIZATION` and X API credits |
| **Excalidraw** (Codex) | Draw and edit diagrams on a shared local canvas | Direct (and Code Mode) | Node.js 20 or newer with `npx` on Codex’s PATH |

## API keys

Export API keys from machine-local `~/.config/bash/local.bash` (never tracked):

```bash
export REF_API_KEY="..."
export EXA_API_KEY="..."
export TYPESAFE_API_KEY="..."
export X_API_AUTHORIZATION="Bearer YOUR_X_APP_BEARER_TOKEN"
```

Leave `${ENV_VAR}` placeholders, `env_http_headers`, and `env_vars` references unchanged in tracked files.
Never embed API keys in URLs or literal `env` tables in tracked configs.

Get the app-only Bearer token from **Keys and tokens** in the [X Developer Console](https://developer.x.com).
Include the `Bearer ` prefix in `X_API_AUTHORIZATION` and export it in `~/.config/bash/local.bash`.
Claude Code needs the variable in its launch environment.
Searches use the app's X API credits.
See the [official X MCP guide](https://github.com/xdevplatform/docs/blob/main/tools/mcp.mdx) for app setup.

## Per-harness setup

### Codex

On macOS and Linux, Stow's apply script seeds a missing Codex config from `stow/codex/.codex/config.toml`.

```bash
cd ~/code/personal/dotfiles
./scripts/stow.sh apply
codex mcp list
```

For existing installations, copy the desired server changes from the template into the local file, then restart Codex.

- **Code Mode:** Codex enables native Code Mode (`features.code_mode`).
  Ref, Exa, and X are exposed both directly and in Code Mode.
  Jev, Chrome DevTools, and Superlogical are exposed only in Code Mode.
  Do not disable Codex Code Mode and expect Code-Mode-only MCP tools to remain callable.
- **Jev:** To update the pinned package, edit the Codex-owned server entry in the template and copy its `args` to the existing local entry.
  Fetch and screen external text in one Code Mode call before returning screened content to the model.
  `jev_screen` and `jev_verify` have explicit `approval_mode = "approve"` overrides.
  Other Jev tools, including `jev_gate` and `jev_review`, follow Codex's normal MCP approval behavior.
  Send only the evidence the judgment needs and follow the Jev skill's data handling rules.
- **ChatGPT app servers:** The app manages its `node_repl` and `computer-use` entries in the local config.

### X search in Codex

Run `codex` directly from Fish in Rex.
The shared Codex server runs [x_headers.sh](../stow/codex/.codex/bin/x_headers.sh) to read the current token from `~/.config/bash/local.bash`.
Restarting Rex alone leaves the shared server and its environment running.

For an existing Codex install, check that `~/.codex/bin/x_headers.sh` is executable and replace the old `[mcp_servers.x.env_http_headers]` section with `http_headers_helper = "~/.codex/bin/x_headers.sh"` inside `[mcp_servers.x]`.
Run `codex mcp get x` to confirm the helper is configured, then check for `search_posts_all` in a new session.

Skip `codex mcp login x` for this setup.
That command starts OAuth, while this registration uses the app-only Bearer token.
See the [X app-only Bearer setup](https://github.com/xdevplatform/docs/blob/main/tools/mcp.mdx#app-only-bearer-setup-read-only).

### Excalidraw in Codex

Ask Codex to draw a diagram in Excalidraw.
The first drawing command starts the [editable canvas](http://127.0.0.1:3278) on the same machine as Codex.
You can edit the diagram in a browser and ask Codex to read your changes.
Export a `.excalidraw` file to keep an editable copy.

For an existing Codex installation, add the server and start a new Codex session.

```bash
codex mcp add excalidraw \
  --env ENABLE_CANVAS_SYNC=true \
  --env EXPRESS_SERVER_URL=http://127.0.0.1:3278 \
  -- npx -y mcp-excalidraw-server@2.2.0
```

### Claude Code

After approving a live configuration change, import the servers from the tracked shared config:

```bash
./mcp_setup.sh install-claude
claude mcp list
```

The import strips the shared `exposure` and `timeout` fields, sets `type: "stdio"` for command servers, and preserves `${ENV_VAR}` placeholders.
Registrations are user-scoped and leave unrelated Claude account connectors untouched.
Re-running skips identical registrations; if an existing registration differs, the import stops without overwriting it.
Review any conflicting server before removing it with `claude mcp remove --scope user <name>` and re-running the import.
Restart Claude Code after registering servers.

### Antigravity CLI

Register the official read-only endpoint as `x`.

```bash
agy mcp add --type http x 'https://api.x.com/mcp?read_only=true'
```

In the machine-local `~/.gemini/config/mcp_config.json`, set `mcpServers.x.headers.Authorization` to `Bearer YOUR_X_APP_BEARER_TOKEN`, using your app's token in place of the placeholder.
Keep the file private because Antigravity's native HTTP configuration stores the header value there.
The `x` name lets the Jev hook recognize returned posts as external content.

### Migrate an existing X search setup

For Codex, remove any old `[mcp_servers.xai-search]` blocks from the machine-local config and copy the `[mcp_servers.x]` blocks from the tracked template.
For Claude Code, run `claude mcp remove --scope user xai-search` if you registered the old server, then run `./mcp_setup.sh install-claude`.
For Antigravity, run `agy mcp remove xai-search` if you registered the old server, then follow the Antigravity setup above.

Use Exa for general web search.

## Backup

To capture your current machine-local Codex config (including any literal API keys) into gitignored `mcp/codex_config.toml`:

```bash
./mcp_setup.sh backup
```

Stow-managed configs use environment interpolation and contain no secrets.
