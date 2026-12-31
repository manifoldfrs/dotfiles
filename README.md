# dotfiles

Personal development setup for macOS and Ubuntu (`agentbox`).
[GNU Stow](https://www.gnu.org/software/stow/) links files from this checkout into your home directory.
For example, editing `~/.config/nvim/init.lua` changes `stow/nvim/.config/nvim/init.lua` in Git.

[![Test Dotfiles](https://github.com/manifoldfrs/dotfiles/actions/workflows/test.yml/badge.svg)](https://github.com/manifoldfrs/dotfiles/actions/workflows/test.yml)

## Quick start

| I want to… | Start here |
| --- | --- |
| Set up a machine | [New Mac](#new-mac) or [Ubuntu server](#agentbox-ubuntu) |
| Update an existing setup | [Restow one machine](#day-to-day-updates) or [sync both profiles](#update-both-machines) |
| Work remotely | [Rex sessions](docs/rex.md#daily-use-on-the-mac) or [Codex chat handoff](#switch-between-the-mac-and-agentbox) |
| Open Opto Jr | Run `optojr` for the Hermes CLI on agentbox |
| Find shortcuts | [Rex](docs/rex.md#keybindings), [Neovim](#neovim), [Fish](#shell), [Codex](docs/agents.md#codex-terminal-shortcuts) |
| Edit or check the configuration | [Repository layout](#repository-layout), [validation](#validation), [troubleshooting](#troubleshooting) |

### New Mac

Install [Rex](https://www.superlogical.com/rex/docs/installation) from the DMG first so bootstrap can register its Codex hooks.
Use HTTPS to clone before you have GitHub SSH keys.

```bash
git clone https://github.com/manifoldfrs/dotfiles.git ~/code/personal/dotfiles
cd ~/code/personal/dotfiles
./scripts/bootstrap.sh
```

Bootstrap installs Homebrew packages and casks, global npm tools, the `anti-slop` runtime and Plannotator.
It backs up known conflicts, applies the Stow packages, installs Herdr annotations and restores Neovim plugins from `lazy-lock.json`.

1. Quit Rex and run `./scripts/rex_prefs.sh load` from another terminal.
   If you installed Rex after bootstrap, follow [Rex local setup](docs/rex.md#local-setup) to register the hooks.
2. [Set your API keys](#local-api-keys) and open a new Bash login pane.
3. Sign in to Codex and Antigravity.
   Review the Codex hooks with `/hooks`.
4. Follow the [macOS preferences checklist](docs/macos-preferences.md).

### `agentbox` (Ubuntu)

**Skip `bootstrap.sh` on Ubuntu.**
It installs macOS software.

As **root**, install the preflight tools.
For Linuxbrew, also complete the [build prerequisites and prefix setup](docs/plans/remote-agent-server.md#phase-2-base-server-setup).

```bash
apt update && apt install -y git stow jq ripgrep
```

Switch to **frshbb** before cloning.
Keep this path because the Rex server setup uses it.

```bash
git clone https://github.com/manifoldfrs/dotfiles.git ~/code/personal/dotfiles
cd ~/code/personal/dotfiles
./scripts/stow.sh dry-run
./scripts/stow.sh apply
```

The preview may flag Ubuntu’s default `~/.bashrc`.
Apply backs it up and links `~/.local/bin/bash` to `/bin/bash`.

1. [Set your API keys](#local-api-keys) and run `exec bash --login`.
2. Follow [phase 5](docs/plans/remote-agent-server.md#phase-5-toolchain-on-the-server) for Linuxbrew and run `brew install fish` as `frshbb`.
   [Check OpenCode in a fresh SSH session](docs/agents.md#check-opencode-on-agentbox) before signing in.
   Use [phase 8](docs/plans/remote-agent-server.md#phase-8-harnesses-and-auth) for Codex device login and sandbox setup only.
3. Follow the [Rex server guide](docs/rex.md#remote-server-on-agentbox) for root setup and `agentbox-auth`.

### Local API keys

On each machine, add these exports to `~/.config/bash/local.bash`.
Replace the placeholders locally and keep the file out of Git.
A new Bash login shell loads the keys before starting Fish.

```bash
export REF_API_KEY="..."
export EXA_API_KEY="..."
export TYPESAFE_API_KEY="..."
```

### Day-to-day updates

Use the Stow wrapper for a full refresh on one machine.
Install `stow` and `jq` first.
On macOS, install Homebrew Bash with `brew install bash` so the wrapper can link `~/.local/bin/bash` to Bash 4+.

```bash
cd ~/code/personal/dotfiles
git pull --ff-only
./scripts/stow.sh dry-run
```

Review [conflicts](#troubleshooting) before running `./scripts/stow.sh apply`.
The preview runs plain `stow -n` without backups.
Apply validates in a temporary home first, then backs up known conflicts with a `.backup.YYYYMMDDhhmmss` suffix.
If Stow fails, the wrapper restores those backups.

For a single package such as `nvim`, `git`, `ghostty` or `rex`, substitute its name in this command.

```bash
stow --no-folding -R -v -t "$HOME" -d stow nvim
```

Use `./scripts/stow.sh apply` for `codex` and `bash` so local Codex config setup, shared skills, and `~/.local/bin/bash` are handled.

- To remove managed links, run `./scripts/stow.sh delete`.
- To refresh packages and plugins on macOS, run `./scripts/bootstrap.sh`.
- To capture live settings, run `./scripts/backup.sh` and review `git diff` before committing.
  Backup skips agent accounts and runtime state.

### Update both machines

Use Python 3.11 or newer on both hosts.
If `dotfiles` is missing after pulling, run `./scripts/dotfiles.py plan` in the checkout and review it before running `./scripts/dotfiles.py apply`.

To update the managed links, shared skills, Pstack installation and missing Codex settings, review each plan first.
The SSH commands use the existing `agentbox` alias and its own checkout at `~/code/personal/dotfiles`.

```bash
cd ~/code/personal/dotfiles
git pull --ff-only
ssh agentbox 'git -C ~/code/personal/dotfiles pull --ff-only'
dotfiles plan
dotfiles plan agentbox
```

If both plans look right, apply them from the Mac.

```bash
dotfiles apply
dotfiles apply agentbox
```

Remote apply requires matching dotfiles commits and no tracked changes on agentbox under `profiles/`, `scripts/` or `stow/`.
It never pushes or pulls Git changes itself.
The [shared profile](profiles/shared.toml) combines with [macbook](profiles/macbook.toml) on macOS or [agentbox](profiles/agentbox.toml) on Linux.
Profile apply stops at conflicting files and leaves unrelated links alone.
Use the [Stow wrapper](#day-to-day-updates) for initial setup, backups of known conflicts or migration of an old linked Codex config.

### Switch between the Mac and agentbox

In the ChatGPT desktop app, switch to **Codex** and start a chat in **opto2 · agentbox** to work on the droplet.
To start on the Mac and move later, [fork the Opto2 handoff starter](docs/agents.md#hand-off-an-opto2-chat).
The tested Mac app can’t move chats with paginated history.

Before moving a chat, run these checks on the Mac with [both profiles up to date](#update-both-machines).

```bash
dotfiles doctor --project opto2
dotfiles doctor agentbox --project opto2
dotfiles diff agentbox --project opto2
```

## Documentation map

- [Rex](docs/rex.md) covers Mac preferences, remote sessions, iPhone access and troubleshooting.
- [Agent guide](docs/agents.md) covers harnesses, shared rules, [shell and generated-file guardrails](docs/agents.md#guardrails) and reviews.
- Browse [shared skills](docs/skills.md) and [Open Pstack skills](docs/pstack-skills.md).
- [MCP setup](mcp/README.md) covers servers, API keys and per-harness configuration.
- See the [glossary](GLOSSARY.md) for configuration terms and [AGENTS.md](AGENTS.md) for repository rules.

## Repository layout

```text
stow/                     Stow packages, each mirroring $HOME
  bash/                   Bash and Fish startup, Readline (.inputrc), Atuin, functions, aliases
  git/                    .gitconfig and global gitignore
  rex/                    Rex init.lua and required Lua modules
  ghostty/                Fallback terminal config
  nvim/                   Neovim config (see stow/nvim/AGENTS.md)
  bin/                    ~/.local/bin helpers (anti-slop, artifact-review, rex-annotate, agentbox-auth, spotify-visualizer)
  opencode/               Primary harness, global rules, shared skills, guardrails, Pstack roles and MCP servers
  codex/                  GPT backup config, theme, native hooks and links to OpenCode
  antigravity/            Antigravity global-rules plugin, PreToolUse guardrails, and Jev Stop hook; links rules and scripts to opencode/
  cursor/                 Cursor settings, keybindings, tasks (Library/Application Support/Cursor/User)
  grok/                   Grok Build settings and hooks
cursor/extensions.txt     Cursor extension IDs; install with the app's bundled CLI
profiles/                 Shared and host-specific configuration
scripts/
  dotfiles.py             Plan, apply, compare and check profiles
  bootstrap.sh            Full macOS setup
  stow.sh                 apply / dry-run / delete with isolated preflight
  validate-dotfiles.sh    Isolated validation without live changes
  backup.sh               Capture live config into tracked sources
  update_agent_skills.sh  Check or sync the shared skill catalog
  skill_catalog.sh        Generate docs/skills.md
  distribute_agent_skills.sh  Export shared skills and install them for Work or Cloud
  harness_sync.sh         Generate OpenCode and Codex MCP registrations
  rex_server_setup.sh     Root-only Rex login server setup for agentbox
  rex_prefs.sh            Save, load, or watch Rex app settings
rex/                      Tracked Rex app settings (not stowed)
server/rex/               Files installed under /etc on agentbox (not stowed)
mcp/                      MCP setup guide (see mcp/README.md)
test/                     Shell and TypeScript tests, Docker harness
docs/                     Deep-dive guides (rex.md, agents.md, skills.md), plans, and research notes
old/                      Archived Fish, Zsh, tmux, Karabiner, Zed, and older Cursor config
Brewfile                  Homebrew packages and casks
npm-global-packages.txt   Global npm packages (@openai/codex, vercel, tree-sitter-cli, agent-browser)
```

## Core tools

Rex is the default terminal, Fish is the interactive shell and Bash runs scripts.
Use [Neovim](#neovim) or [Cursor](#cursor) for editing.

Rex, Neovim, OpenCode, Codex, Antigravity CLI, Grok Build, and Ghostty use **Tokyo Night** colors.
Antigravity CLI inherits the Rex palette with its **Terminal** color scheme.
The terminal font is **MonoLisaCode 14 pt** where the app allows it.
Rex is the exception because its theme and font live in app settings rather than `init.lua` (see [docs/rex.md](docs/rex.md#app-settings-one-time-per-machine)).

### Rex and `agentbox`

Rex uses `Ctrl-a` as its prefix.
Press `Ctrl-a` twice to send a literal `Ctrl-a`.
Use `Ctrl-h/j/k/l` to move between Neovim splits and Rex panes.
After applying Stow, verify the config with `rex config reload && rex keymap`.

Run `rexbox` to list remote sessions or `rexbox opto2 code/optoai/opto2` to open or create one.
See [daily Rex commands](docs/rex.md#daily-use-on-the-mac) and [server setup](docs/rex.md#remote-server-on-agentbox).

### Neovim

Neovim (>= 0.11) uses one plugin spec per file under `stow/nvim/.config/nvim/lua/plugins/`, pinned in `lazy-lock.json`, with per-language indentation in `ftplugin/*.lua`.
Core plugins: `snacks.nvim` (picker, explorer, dashboard, lazygit), `fff` (`Cmd-P` file finder), `blink.cmp`, `mason` + `lspconfig`, `treesitter`, `flash.nvim`, `gitsigns`, `diffview`, and `nvim-spectre`.
See [stow/nvim/AGENTS.md](stow/nvim/AGENTS.md) for editing conventions.

Leader is `Space` (press `Space` and wait for `which-key`).
Common keymaps:

| Keys | Action |
| --- | --- |
| `<C-p>`, `<leader>sf` | Find files (includes hidden and gitignored files) |
| `<leader>sg` | Grep across project |
| `<C-n>`, `<leader>e` | File explorer |
| `<C-h/j/k/l>` | Move between splits, then Rex/Herdr panes at the edge |
| `gd`, `gr`, `gI`, `gy` | Definition, references, implementation, type definition |
| `K`, `<leader>rn`, `<leader>ca` | Hover, rename, code action |
| `gl`, `[d`, `]d` | Diagnostics float, previous, next |
| `<leader>gg`, `<leader>gD` | Lazygit, Diffview |
| `]h`, `[h` | Next, previous git hunk |
| `<leader>tt`, `<leader>tf`, `<leader>ts` | Test nearest, file, suite |
| `<leader>a` (visual) | Annotate selection (Rex/Herdr) |
| `<leader>uC` | Toggle secret masking for `.env`-style files (display only) |

In Rex, Neovim also supports Cursor-style `Cmd` keys: `Cmd-P` find files, `Cmd-Shift-F` search in files, `Cmd-B` explorer, `Cmd-Shift-O` symbols, `Cmd-S` save, `Cmd-/` comment.

- **LSPs:** Mason installs `lua_ls`, `ts_ls`, `gopls`, `clangd`, and `ty` (Python).
  Install Ruby LSP outside Mason so it uses the project Ruby: `gem install ruby-lsp --bindir "$HOME/.local/bin" --no-document`.
- **TypeScript extras:** `:TSC` populates quickfix, `ts-error-translator` clarifies diagnostics, and `:TwoslashQueriesEnable` shows inline types.
- **Markdown preview:** run `:MarkdownPreview` in a Markdown buffer to open a live preview in your browser.
  Run `:MarkdownPreviewStop` to close it.
- **Debugging:** no in-editor debugger; use tests and logs first, then `dlv` (Go) or `debugpy` (Python) in a terminal pane.
- **Plugin safety check:** run `bash test/nvim_plugin_safety.sh --base-ref HEAD` before changing plugins; it checks startup in an isolated profile without touching live config or `lazy-lock.json`.

### Cursor

The `cursor` Stow package links `settings.json`, `keybindings.json`, and `tasks.json` into `~/Library/Application Support/Cursor/User/`, so UI edits show up in `git diff`.
Extensions live outside the package in `cursor/extensions.txt` so Stow does not link that file into `$HOME`; install them with Cursor's bundled CLI:

```bash
CURSOR_BIN="/Applications/Cursor.app/Contents/Resources/app/bin/cursor"
while IFS= read -r ext; do "$CURSOR_BIN" --install-extension "$ext"; done < cursor/extensions.txt
./scripts/stow.sh apply
```

### Shell

An interactive Bash login loads the shared `PATH` and `~/.config/bash/local.bash`, then launches Fish for completions and suggestions without changing the system login shell.
Scripts and agent shell commands still use Bash; stay in Bash for a pane with `DOTFILES_KEEP_BASH=1 bash --login` (or run `bash` from Fish).

Opto2 checkouts select the Node major in their `.mise.toml` when Bash starts in the checkout or Fish enters it.
Install that major with `nvm install 24` on a Mac with nvm or `brew install node@24` on either machine.
The shell looks for Homebrew's versioned formula first, then nvm.
Leaving the checkout in Fish restores the previous Node search path.

- **Prompt:** Tokyo Night colors, short path, Git branch or detached commit, clock, and non-zero exit code only (no username or hostname).
- **Navigation & history:** `Ctrl-T` opens FZF file search, `Ctrl-R` and `Ctrl-F` search Atuin history in FZF (`Ctrl-D` filters to the current directory), Up Arrow uses native Fish history, and `z` uses zoxide.
- **Wrappers:** `agy` passes `--dangerously-skip-permissions` for interactive sessions (unless a subcommand, `--mode`, or `--sandbox` is given), and `rexbox` calls the shared Bash function.
- **Local overrides:** put environment variables in untracked `~/.config/bash/local.bash` and Fish-specific tweaks in `~/.config/fish/conf.d/`.
  On an existing Mac or `agentbox` without Fish, run `brew install fish`, restow, and open a new login pane.

### AI agents

Start [OpenCode](docs/agents.md#opencode-primary-harness) with `oc` or resume with `occ`.
Type `/` at the start of a prompt to search commands and skills together, or `/skills` to browse only skills.
In the terminal, type a skill name mid-sentence, as in `Explain this /bro please`, to highlight and attach it.
OpenCode hides the session tabs and sidebar by default.
Press `Ctrl+O` to [switch OpenCode sessions](docs/agents.md#switch-opencode-sessions) or `Alt+O` to browse sessions and projects together.
In that list, `Ctrl+F` pins or unpins a session and shows a confirmation.
OpenCode defaults to GPT-6.3 Astra Fast and dark Tokyo Night with purple accents.
It uses native OpenAI compaction for GPT-6.3 Astra and Astra Fast and reserves 10% of the usable input budget across providers.
The [OpenCode workflow](docs/agents.md#opencode-workflow) connects Pstack, [automatic project memory](docs/agents.md#automatic-opencode-memory), plan and HTML reviews, and Rex session names.
[Council](docs/agents.md#council) waits for all three reviews without a deadline.
Pstack uses OpenCode Go for Kimi exploration and MiniMax judgment, with [bounded Codex writers](docs/agents.md#pstack-workflows).
Interactive sessions auto-approve ordinary tool requests.
See [permission limits](docs/agents.md#opencode-primary-harness).
Use Codex as the GPT backup and Antigravity CLI as the Gemini backup.
The [Codex template](stow/codex/.codex/config.toml) enables hooks and leaves approval and sandbox policies unset.
Run `codex -a on-request -s workspace-write` for one session with on-request approvals and the workspace sandbox.

| Task | Guide |
| --- | --- |
| Resume work | [Session picker and resume commands](docs/agents.md#resuming-sessions) |
| Get a second opinion | [Council with Astra, Kimi and DeepSeek](docs/agents.md#council) and [Pstack workflows and PR watcher](docs/agents.md#pstack-workflows) |
| Choose a model or CLI | [Harness roles](docs/agents.md#harness-roles) and [Grok Build](docs/agents.md#grok-build) |
| Update or regenerate shared skills | [Skill catalog and maintenance commands](docs/agents.md#shared-skill-catalog) |
| Draw diagrams | [Excalidraw in Codex](mcp/README.md#excalidraw-in-codex) |

### Shared skills in ChatGPT Work and Codex Cloud

[Export the catalog from a pinned commit](docs/agents.md#distribute-shared-skills), then follow the installer for [ChatGPT desktop Work](docs/agents.md#chatgpt-desktop-work) or [Codex Cloud](docs/agents.md#codex-cloud).

### Extra tools in `bin/`

- **`artifact-review`:** opens an HTML plan, design comparison, walkthrough, or document for anchored comments that return to Codex. Codex cleans up the temporary workspace when the session ends after queued feedback is handled. See [HTML artifact reviews](docs/agents.md#html-artifact-reviews).
- **`anti-slop`:** runs a vendored Oxlint rule set (see `stow/bin/.local/share/anti-slop/UPSTREAM.md`) against any JS/TS project without per-project setup (`anti-slop .`, `anti-slop --effect .`, `anti-slop --fix .`).
  Validate with `bash test/global_anti_slop_test.sh`.
- **`rex-annotate`:** backs Rex's `Ctrl-a a/A/m` annotation keys using Herdr's `herdr-annotate`.
- **`spotify-visualizer`:** terminal dot-matrix visualizer for the current Spotify track.
  Requires a Spotify developer app with redirect URI `http://127.0.0.1:8974/callback` and `SPOTIFY_CLIENT_ID` exported (tokens cache in `~/.cache/dotfiles/spotify-visualizer/`).
  Keys: `Space` play/pause, `n`/`p` next/previous, `s` shuffle, `r` repeat, `q` quit.

### Ghostty fallback

- **Ghostty (`stow/ghostty/`):** fallback terminal (source of Rex's imported theme).
  `Shift-Cmd-click` opens links even when an app captures the mouse.

## Validation

Run checks from the repository root.
The [preflight](scripts/validate-dotfiles.sh) uses a temporary home and leaves live settings alone.

```bash
./scripts/validate-dotfiles.sh
bash test/run_tests.sh
```

To run the Ubuntu suite in Docker, build the image first.

```bash
docker build -t dotfiles-test -f test/Dockerfile .
docker run --rm dotfiles-test
```

For Neovim startup changes, use the [isolated startup check](.github/workflows/test.yml) in CI.
It checks the theme and fails the run on startup errors.
See [AGENTS.md](AGENTS.md) for validation requirements.

## Troubleshooting

### Stow reports conflicts

1. Run `./scripts/stow.sh dry-run` and inspect the paths.
   Apply backs up known Bash, Codex, Cursor and shared skill conflicts.
   The wrapper checks some paths, including `~/.local/bin/bash`, only during apply.
2. Check the exact file with a command like `readlink ~/.config/nvim/init.lua`.
   Stow uses `--no-folding`, so ordinary parent directories are expected.
3. For an unexpected conflict, rename only the path in the error with a `.backup.$(date +%Y%m%d%H%M%S)` suffix.
   If it’s a symlink, move the link itself and leave its target in place.
4. Retry `./scripts/stow.sh apply`.

### Edits are missing from Git

Run `readlink` on the edited file.
If a managed link no longer points into this checkout, rerun `./scripts/stow.sh apply`.
[Codex preferences](docs/agents.md#codex-gpt-backup) stay local by design.

### Neovim fails to load a language server or parser

Check for Neovim 0.11+ and `tree-sitter-cli` 0.26.1+.
Run `:Mason`, `:LspInfo` and `:checkhealth nvim-treesitter`.

If opening Markdown crashes Neovim with `CODESIGNING Invalid Page`, move stale parsers out of `~/.local/share/nvim/site/parser` and retry.
Even `markdown.so.disabled` can still load.

### The prompt looks plain after an update

On macOS, run `brew trust --formula anomalyco/tap/opencode-v2` before `brew bundle --file=Brewfile`.
On Ubuntu, update the [Linuxbrew tools](docs/plans/remote-agent-server.md#phase-5-toolchain-on-the-server).
Then run `./scripts/stow.sh apply` and `exec bash --login`.
