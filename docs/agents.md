# AI Agent Harnesses

Start with [OpenCode](#opencode-primary-harness).
Use Codex as the GPT backup and Antigravity CLI as the Gemini backup.

| Task | Where to start |
| --- | --- |
| Work across hosts | [Move an Opto2 chat](#hand-off-an-opto2-chat) or [hand off a long task](#handing-off-a-long-task) |
| Use Codex in a terminal | [Shortcuts](#codex-terminal-shortcuts) and [session resume commands](#resuming-sessions) |
| Review work | [Council](#council), [Pstack](#pstack-workflows), [Plannotator](#planning-and-review-plannotator) or [HTML reviews](#html-artifact-reviews) |
| Manage skills | [Browse shared skills](skills.md), [update the catalog](#shared-skill-catalog) or [install in Work and Cloud](#distribute-shared-skills) |
| Configure integrations | [MCP servers](../mcp/README.md), [Jev](#jev-judgments) and [browser automation](#browser-and-desktop-automation) |
| Check permissions | [Global rules](#global-rules) and [guardrails](#guardrails) |

See the [glossary](../GLOSSARY.md) for terms used throughout this guide.

## Harness roles

| Harness | Role | Tracked package | Notes |
| --- | --- | --- | --- |
| **OpenCode** | Primary harness | `stow/opencode/` | Owns the global rules, skill catalog, guardrail scripts and Pstack roles. |
| **Codex** | GPT backup | `stow/codex/` | Links to OpenCode sources and keeps its native settings and plugin cache. |
| **Antigravity CLI** | Gemini backup | `stow/antigravity/` | Use `gemini-4-neon-high` for Neon. Interactive `agy` passes `--dangerously-skip-permissions`; `~/.gemini/antigravity-cli/settings.json` stays machine-local. |
| **Grok Build** | Native xAI route | `stow/grok/` | Reads the shared agent rules and Pstack model roles. Uses the shared guardrail scripts through Grok hooks. |

Pi and the previous OpenCode configuration are preserved under [`old/stow/`](../old/stow/).

## OpenCode (primary harness)

On macOS, the Brewfile installs OpenCode 2.x from its official tap.
Update the CLI with `brew upgrade anomalyco/tap/opencode-v2`.
The OpenCode Stow package installs the shared rules, skills and guardrails on its own.
Use `./scripts/stow.sh profile-plan opencode` to preview and `./scripts/stow.sh profile-apply opencode` to link them.
Run `opencode auth login openai` and select ChatGPT for subscription access.
Check [MCP setup](../mcp/README.md#opencode) separately.

Start with `oc` (`opencode`) or resume with `occ` (`opencode --continue`) in a new shell.
The default is GPT-6.3 Astra Fast.
The [OpenCode configuration](../stow/opencode/.config/opencode/opencode.json) selects native OpenAI compaction for GPT-6.3 Astra and Astra Fast.
Across providers, automatic compaction starts at 90% of the model's usable input budget.
The [CLI settings](../stow/opencode/.config/opencode/cli.json) select Tokyo Night in dark mode and show the usage footer in Mini.
The [Tokyo Night override](../stow/opencode/.config/opencode/themes/tokyonight.json) uses purple for orange accents, including bold text, warnings, and numbers in code.
It keeps the built-in name so open sessions can use stock Tokyo Night until they load the override.
Type `/` at the start of a prompt to search commands and skills together.
For example, select `/architect` and type your request after it.
The [workflow plugin](../scripts/opencode/skill-commands.js) attaches the skill to your prompt and keeps existing command names.
For a name collision such as `/review`, use `/skills` to select the skill.
In the terminal, type `Explain this /bro please` to attach `bro` while writing a prompt.
The first mention of each installed skill appears in bold red, even at the start of the prompt.
After you send the prompt, a badge below the message confirms each attachment.
Wrap a name in backticks to discuss it without attaching it.
The full interface uses a compact transcript and hides the session tabs and sidebar at all terminal widths.
Use `Ctrl-T` to cycle reasoning levels.
Interactive sessions start in `Build auto` and automatically approve ordinary permission requests, including file access and shell commands.
Explicit denials, required confirmations, shared guardrails and macOS privacy prompts still apply.
For noninteractive runs, pass `opencode run --auto` to enable auto-approval for that run.
For a single Persistent run, use `opencode run -m 'openai/gpt-6.3-astra#persistent' 'your task'`.
Run `opencode plugin list` to check for `dotfiles.guardrails` and `dotfiles.workflow`.

OpenCode discovers global and project `.agents/skills` along with its own `~/.config/opencode/skills/`.
The local `artifact-review` and `council` skills live in `stow/opencode/skills/` and link into both OpenCode and Codex.
Vendor-owned plugins remain in their installers’ caches.
Run `./scripts/link_opencode_skills.sh` after installing or updating trusted Codex plugins to link their local skill directories.
It skips ambiguous versions and leaves the plugin cache in place.
Use skill names such as `poteto-mode` without the Codex plugin prefix.
Skill files provide instructions only.
For ChatGPT connectors, Codex-specific hooks or native tools that OpenCode lacks, open Codex in the same directory and provide the task context.
Session histories and OAuth grants are separate.

### Check OpenCode on agentbox

From the Mac, run `ssh agentbox 'opencode --version'`.
If SSH can't find the command, check for the installer's binary with `ssh agentbox '~/.opencode/bin/opencode --version'`.
If that works, link the existing binary into `~/.local/bin` and verify it in a new SSH session.

```bash
ssh agentbox 'ln -s "$HOME/.opencode/bin/opencode" "$HOME/.local/bin/opencode"'
ssh agentbox 'opencode --version'
```

If OpenCode is missing, follow the [Linux installation instructions](https://opencode.ai/docs/).
Run `opencode auth login openai` on agentbox to connect ChatGPT.
Codex and OpenCode sign in separately.

### Switch OpenCode sessions

Press `Ctrl+O`, press `Ctrl+X` then `L`, or type `/sessions` to open the session list.

- Press `Ctrl+F` to pin or unpin the highlighted session.
  The workflow plugin shows **Session pinned** or **Session unpinned** for two seconds.
  Look for the **Pinned** heading above the session.
  Unpinning returns it to its date group.
- Press `Ctrl+A` to switch between the current directory and all projects.
  In Rex, press `Ctrl+A` twice because Rex uses the first press as its prefix.

Press `Alt+O` to browse recent sessions and projects together.
This picker doesn't show pins or support `Ctrl+F`.

### OpenCode workflow

Install the `bin` Stow package for HTML reviews, Bun for Pstack, and Plannotator for plan reviews.
Start a fresh OpenCode terminal after linking the [workflow plugin](../scripts/opencode/).
The terminal client uses the current Rex pane to name generic sessions from their OpenCode titles.
It leaves custom labels alone.

The server adds Pstack instructions to top-level sessions.
After explicit delegation approval, inherited roles use OpenCode subagents and external roles follow the [shared model assignments](../stow/opencode/.config/opencode/pstack-models.md).
The [launcher](../stow/opencode/.config/opencode/bin/pstack) registers OpenCode in the installed runner process without editing the Codex plugin cache.
Use `~/.config/opencode/bin/pstack --check` with the usual runner arguments except `--parent` to validate a route without starting a worker.
Recheck after Pstack upgrades because the launcher uses the internal runner API.

For OpenAI sessions, the server includes up to six topic titles and line numbers from the native Codex memory index for the exact Git root.
The agent can read the relevant sections on demand.
Both harnesses can use explicitly shared notes under `~/.agents/memory<absolute Git root>/notes.md`.
OpenCode maintains its own [automatic project memory](../scripts/opencode/memory.js) alongside these notes.
It never writes to the Codex memory store.
The index filter controls automatic context only and does not restrict filesystem access.

#### Automatic OpenCode memory

OpenCode batches up to six completed top-level OpenAI turns in a Git checkout.
After 90 seconds without another eligible completion, the running server asks the last turn's model for durable decisions, preferences and verified fixes.
This costs one extra model request per batch against the configured provider allowance.
Keep the background service running for the delay.
A one-shot `opencode run` can exit before the timer fires if the service is stopped.
Run `opencode service start` first for persistent memory across one-shot commands.
Exiting a standalone process or reloading the server before the timer fires drops pending turns.
Quota errors and malformed replies leave saved notes intact.

The summary request includes existing project notes, up to 1,500 characters of each user prompt and the last 2,500 characters of each final answer.
It excludes raw tool and reasoning parts, failed turns, Plan-mode turns and turns matching common credential patterns.
Filtering is best effort.
Include `no memory` in a prompt to skip saving that turn.
The plugin keeps 24 topics per checkout, replaces matching topic names and includes the notes as historical context in later top-level OpenAI requests.

From inside the repository, inspect the notes or disable automatic OpenCode recall and updates with these commands.
The separate read-only Codex index remains available.

```bash
memory_dir="$HOME/.agents/memory$(git rev-parse --show-toplevel)"
cat "$memory_dir/opencode.json"
mkdir -p "$memory_dir"
touch "$memory_dir/opencode.off"
```

Remove `opencode.off` to resume.
To forget a note, remove its object from the JSON array while updates are paused.

OpenCode child shells get the same non-secret Git editor and MCP defaults as the Mac Codex configuration.
`scripts/harness_sync.sh` takes the OpenCode Jev version from the Codex template.

## Codex (GPT backup)

The tracked template (`stow/codex/.codex/config.toml`) defaults to GPT-6.2 Sol at medium reasoning.
On macOS and Linux, `scripts/stow.sh apply` seeds a missing `~/.codex/config.toml` from the template, preserves existing local configs, and converts legacy Stow links to local copies.
Codex saves reasoning changes and other preferences to the machine-local file.
The template enables hooks and leaves approval and sandbox policies unset.
For on-request approvals and the workspace sandbox, start a session with these flags.

```bash
codex -a on-request -s workspace-write
```

The terminal footer shows the percentage of the context window used once token usage is available.
Run `/statusline` in Codex to customize the footer.

Codex can draw and read edits on a [local Excalidraw canvas](../mcp/README.md#excalidraw-in-codex).

### Hand off an Opto2 chat

In the ChatGPT desktop app, switch to **Codex**.
For work that can stay on the droplet, start a chat in **opto2 · agentbox**.
You can use that chat from the Mac while commands run on agentbox.

#### Connect the projects once

1. On the Mac, check `ssh agentbox 'codex --version && codex login status'`.
2. In the ChatGPT desktop app, open **Settings → Connections → SSH**, add `agentbox` and confirm it shows **Connected**.
3. Save the repository root as a project on each host.
   Use `~/code/optoai/opto2` on each machine and review the folder trust request.
4. Run the [checks on both hosts](../README.md#switch-between-the-mac-and-agentbox).

#### Start on the Mac and move later

ChatGPT for Mac 26.1209.22210 rejected a one-message chat with [“Paginated chats cannot be continued on another host yet”](https://github.com/openai/codex/issues/40879).
The error refers to how Codex stores the chat.
The **Opto2 handoff starter** on this Mac was created with `historyMode: "legacy"` in the Codex app server’s `thread/start` request.
Desktop forks kept that format in a round trip to agentbox.
The starter lives in Codex, outside the dotfiles checkout.

1. Under **opto2**, open **Opto2 handoff starter** and choose **Fork** from the title menu.
2. Rename the fork to a unique task name, such as `opto2-login`.
   Forks share the starter’s Mac worktree, which can retain edits after a handoff.
   Check `pwd`, `git status -sb` and `git log -1 --oneline` before editing.
   Keep one task active in that worktree at a time.
3. Send any draft you want to keep and wait for the response to finish.
   In a **different** desktop Codex chat, replace `opto2-login` with your task name.

   > Hand off “opto2-login” to SSH agentbox in its own Opto2 worktree.

4. Open the moved chat under **opto2 · agentbox**.
   Verify `pwd`, `uname -sm`, `git status -sb` and `node -v` in its worktree.
5. To bring it back, wait for the chat to finish and ask from the other chat.

   > Hand off “opto2-login” from SSH agentbox to This computer in its own Opto2 worktree.

If Codex reports `pending composer state` even with an empty message box, try sending a short message in the chat you want to move.
Retry after the reply.
If the footer shows a run location, you can also choose the destination there and select **Hand off**.
[OpenAI’s handoff guide](https://learn.chatgpt.com/docs/remote-connections#hand-off-a-chat-between-hosts) covers both methods.
Keep credentials, dependencies, services and local databases on each host.

#### Find the chat in Rex

Handoff creates a Codex chat on the destination host without opening a Rex session.
In a terminal on that host, run `codex resume --all` to include other worktrees in the picker.
If you know the destination chat ID, open its worktree and run `codex resume <id>`.
The ID can change with each move.

### What the profiles manage

`dotfiles doctor` checks the Stow plan, shared skill links, command versions, Codex login and startup configuration, hook executables, Pstack settings and cached skills, and Rex configuration.
It asks the local Codex app server for the trust status of enabled hooks in your home directory.
If it reports modified or untrusted hooks, open `/hooks` in Codex on that host and review each command.
Older versions without `hooks/list` produce a warning.
For MCP it checks configured entries, the referenced commands and required login-shell variables.
It does not call the servers or approve hooks.
The CLI reports `ADD` for pending changes, `LOCAL` for machine choices, `WARN` for optional tools or issues to review and `FAIL` for required checks.
Doctor exits nonzero for failures or pending changes.
`doctor` also warns about broken links into this checkout under the shared profile's `link_dirs`.
Check the target with `readlink` before moving an obsolete link aside.
Profile apply leaves these links alone.
`diff` prints differences, including expected platform differences, and exits successfully if both reports were collected.

The [Opto2 profile](../profiles/projects/opto2.toml) checks the saved clone's origin, commit and working tree, the Node and pnpm pins in `.mise.toml` and `package.json`, the minimum Go version in `go.mod`, PostgreSQL readiness and Redis PING on loopback.
It leaves the checkout untouched.
Verify dependencies, pgvector and migrations with the project's own setup and test commands in each new worktree.
On agentbox, install Go and the pinned Node major with `brew install go node@24` and keep pnpm at the version specified by the project.
Use PostgreSQL 18 with pgvector on port 55432 and Redis on port 56379.
For headless browser checks on Ubuntu, use Google Chrome stable with the distribution's Chrome sandbox policy.

`dotfiles plan` lists missing links and template keys and shows the plugin commands that `dotfiles apply` will run.
Apply checks the plan again, validates Stow in isolation, adds missing links and installs the Pstack plugin through Codex CLI if missing.
It leaves explicitly disabled plugins alone.
It fills missing terminal settings, hook and code-mode flags and entire missing MCP registrations from the Codex template.
Existing server definitions stay intact, including custom arguments and authorizations.
X and Excalidraw belong to the Mac profile.
An existing model, reasoning effort, memory preference, project trust decision or authentication file stays local.
Before it patches an existing TOML file, the CLI checks the parsed result and saves a private `~/.codex/config.toml.backup.YYYYMMDDhhmmss`.
Rerun the plan after interruptions and start a fresh Codex session to load changes.

### Codex terminal shortcuts

| Shortcut | Action |
| --- | --- |
| `Ctrl+T` | Raise reasoning effort one level. In Rex, wrap GPT-6.2 Sol from Max to Low. |
| `Ctrl+Shift+T` | Lower reasoning effort one level. |
| `Ctrl+Alt+T` | Open or close the transcript. |

The Rex wraparound reads the model and effort from the Codex footer, so keep `model-with-reasoning` in your status line.
Select Ultra separately through `/model` when available.
New setups get these bindings from the [tracked template](../stow/codex/.codex/config.toml).
For an existing setup, merge the three `[tui.keymap.*]` tables from the template into `~/.codex/config.toml` and reopen or resume Codex.

### Resuming sessions

| Command | Behavior |
| --- | --- |
| `codex resume --last` | Resume the most recent interactive session for the current directory. |
| `codex resume --last --all` | Resume the most recent interactive session across directories. |
| `codex resume` | Open the session picker for the current directory. |

### Handing off a long task

If you expect a context reset or want to hand off an unfinished task, ask for a short checkpoint in the existing task notes or the thread.

> Record the current goal, the latest correction and any earlier constraints that still apply, the last check that actually ran and its result, and the next check to run.

### Council

Run `/council <review scope>` in OpenCode or `$council <review scope>` in Codex for independent reviews of the same brief.
Council requires Node.js and runs all three reviewers through the OpenCode CLI.
Connect OpenAI for `gpt-6.3-astra#high` and OpenCode Go for `kimi-k3.1-pro#max` and `deepseek-v4.1-flash#high`.
DeepSeek requires [Global under Settings → Privacy → Regions](https://opencode.ai/docs/go/#enable-restricted-models) in the OpenCode workspace.
Council runs all three reviewers in parallel and sets no deadline.
If a reviewer hangs, cancel the round manually (`Ctrl+C` when running the script directly).
On cancellation, a reviewer failure or a usage limit, Council stops the remaining reviewers and discards partial results.
The agent reports **COUNCIL STOPPED** in chat and pauses work until you ask to resume.
Keep **Use balance** off in the Go subscription settings to prevent automatic paid overages from masking a limit.
Prefix the arguments with a minimum score (for example, `/council 9.5 review this diff` in OpenCode) to require that score from every reviewer.
Council repeats the review after authorized fixes.

### Pstack workflows

In OpenCode, type `/poteto-mode` or select another linked skill from the `/` menu.
See the [Open Pstack skill catalog](pstack-skills.md) for the installed skills and their descriptions.

[Open Pstack](https://github.com/ericlitman/open-pstack) provides Poteto Mode, Arena, and Interrogate as a native Codex plugin.
To install the Codex plugin on another machine:

```bash
codex plugin marketplace add https://github.com/ericlitman/open-pstack --ref main
codex plugin add pstack@open-pstack
```

In Codex, run the pstack PR watcher through `bash "${CODEX_HOME:-$HOME/.codex}/bin/pstack_watch_pr.sh" <installed-watch-pr-path> [options]`.
The launcher keeps Bun dependencies in a versioned `open-pstack/poteto-mode` user cache so the pstack startup hook retains its trust.

The [shared model sheet](../stow/opencode/.config/opencode/pstack-models.md) assigns GPT-6.2 Sol Medium and GPT-6.3 Astra High to Arena candidate work, Architect, and Interrogate.
Both models use the bounded Codex writer sandbox for write tasks.
Astra also handles the hardest tasks and explains code for `how`.
A worktree is a separate checkout and does not itself restrict filesystem access.

Read-only roles use the OpenCode v2 launcher: Kimi K3.1 Pro Max explores code, MiniMax M4 Max handles judgment and prose and is Arena's first cross-judge, and Astra High handles explanations, hard analysis and cross-judging for Go parents.
Connect OpenAI and OpenCode Go in OpenCode.
The launcher accepts `--provider opencode --model opencode-go/kimi-k3.1-pro --effort max --mode read-only` with the usual prompt, working directory, output and receipt paths.
From Codex or Grok, put `--from-codex` or `--from-grok` before the provider arguments.
On a failed lane, stop the task, notify the user in chat and wait for instructions.

The Go pins are outside the Open Pstack 1.23.0 setup wizard catalog.
Keep the sheet and its marked copy in Codex's global `AGENTS.md` in sync.
Start a fresh Codex task to pick up model sheet changes.

## Grok Build

`./scripts/stow.sh apply` links the shared rules, Pstack model sheet, and guardrail script into `~/.grok/`.
It installs the guardrail JSON as a regular file because the read-only sandbox rejects symlinked hook configuration.
It seeds a missing `config.toml` with Grok 4.7 at medium reasoning, the Tokyo Night theme, and Grok's built-in status line.
Grok saves preferences to that machine-local file and Stow preserves it on subsequent applies.
The Bash login environment also defaults `GROK_THEME` to `tokyonight` because Grok can fall back to Grok Day at startup.
Rex supplies the terminal font.
Grok's [built-in themes](https://docs.x.ai/build/features/theming) supply its interface and syntax colors.

Grok discovers shared skills from `~/.agents/skills`.
Use `grok inspect` to see which rules, skills, plugins, hooks, and MCP servers a session can load.
Use `grok mcp list-tools SERVER` to verify a connection.
Ref and Exa use `REF_API_KEY` and `EXA_API_KEY` in Grok's launch environment.
Jev uses `TYPESAFE_API_KEY` or credentials for another configured Jev provider.
Superlogical requires its own Grok sign-in via `grok mcp login superlogical`.

In interactive sessions, Grok runs user hooks after folder trust.
Use `/hooks-trust` for repositories you trust, then check the hooks with `/hooks`.
Codex's Code Mode, app connectors, and review lifecycle hooks are specific to that harness.

## Shared rules and skills

### Global rules

OpenCode owns the canonical global rules at `stow/opencode/.config/opencode/AGENTS.md`.
The Codex and Grok Build Stow packages link to that file.
The Antigravity CLI Stow package exposes the same file through the `global-rules` plugin at `stow/antigravity/.gemini/config/plugins/global-rules/`.
Reload or restart active sessions after editing them.

### Shared skill catalog

Shared skills live in `stow/opencode/skills/shared/`.
`scripts/stow.sh` links each skill folder into `~/.agents/skills/` (read by OpenCode and Codex) and `~/.gemini/config/skills/` (read by Antigravity CLI).
OpenCode profile apply repoints existing Codex catalog links.
Full Stow apply also repairs links to the retired Pi package.

Use `/bro` in OpenCode or `$bro` in Codex to simplify the previous reply in the current chat.

- Ownership and archive exclusions are recorded in `stow/opencode/skills/shared/.skill-sources.tsv`; see [GLOSSARY.md](../GLOSSARY.md) for the ownership terms.
- `local` skills are never overwritten by sync, and `excluded` skills are never restored.
- Plannotator's own skills are excluded because its installer owns them (run by bootstrap).
- A new machine gets the tracked snapshot from `./scripts/stow.sh apply` without fetching upstream catalogs.
- [docs/skills.md](skills.md) is generated from each `SKILL.md` by `./scripts/skill_catalog.sh`.

```bash
./scripts/update_agent_skills.sh --check   # report drift from upstream catalogs
./scripts/update_agent_skills.sh --review  # open a Plannotator review of the diff
./scripts/update_agent_skills.sh --sync    # update the tracked snapshot (uncommitted)
./scripts/skill_catalog.sh                 # regenerate docs/skills.md
```

`scripts/validate-dotfiles.sh` checks that `docs/skills.md` is up to date.

### Distribute shared skills

`stow/opencode/skills/shared/` is the source for both destinations.
The export reads a Git commit and packages each skill directory in full, including references and licenses.
The archive contains `dotfiles-shared-skills/SOURCE_COMMIT` and a skills-only plugin manifest with a version derived from that commit.
The export requires Bash, Git, and tar.
Archive names beginning with `dotfiles-shared-skills` as shown below are ignored by Git.
Use bundles you generated from a trusted dotfiles checkout.

Run these commands from the dotfiles checkout, using the full SHA you want to distribute.
In this example, the SHA comes from the current checkout's committed `HEAD`.

```bash
DOTFILES_COMMIT="$(git rev-parse HEAD)"
./scripts/distribute_agent_skills.sh export ./dotfiles-shared-skills.tar.gz "$DOTFILES_COMMIT"
```

Stow continues to manage the local harness links.
Plugin-owned skills such as Pstack and Plannotator use their existing installers.

#### ChatGPT desktop Work

1. Run the following on your Mac with `jq` installed.

   ```bash
   ./scripts/distribute_agent_skills.sh install-work ./dotfiles-shared-skills.tar.gz
   ```

2. In ChatGPT desktop, open **Work → Plugins → Personal**.
   Select **Dotfiles Shared Skills** and click **Install**.
   If the listing does not appear, reopen the app and return to **Personal**.
3. To refresh, export the new commit and rerun `install-work`.
   In **Plugins → Personal**, remove the installed **Dotfiles Shared Skills** plugin and install it again.
   Start a new Work task to use the refreshed skills.

The command adds or updates the `dotfiles-shared-skills` entry in `~/.agents/plugins/marketplace.json`.
It preserves the existing marketplace name, metadata, and other entries.
Plugin snapshots are stored by commit under `~/plugins/dotfiles-shared-skills/`.
The desktop app installs the registered snapshot when you select it.
[Plugin documentation](https://learn.chatgpt.com/docs/plugins?surface=app).

#### Codex Cloud

1. In a new task, choose **Work in → Cloud → Select environment → Create environment**, or open an existing environment for editing.
   Select the repositories you want the environment to use and start setup.
2. Make the bundle and `scripts/distribute_agent_skills.sh` available to the environment setup session.
   With an authorized dotfiles checkout available there, set `DOTFILES_COMMIT` to the full SHA and run the following in that checkout as the task user.
   The selected commit must already be available to Git.

   ```bash
   git checkout --detach "$DOTFILES_COMMIT"
   bash ./scripts/distribute_agent_skills.sh export "${TMPDIR:-/tmp}/dotfiles-shared-skills.tar.gz" "$DOTFILES_COMMIT"
   bash ./scripts/distribute_agent_skills.sh install-cloud "${TMPDIR:-/tmp}/dotfiles-shared-skills.tar.gz"
   ```

   You can also supply a previously exported bundle to the setup session and run only `install-cloud` with its path.
   The installer requires Bash, tar, and standard Linux utilities.
   It installs one managed catalog under `~/.agents/skills/dotfiles-shared-skills` and preserves neighboring skills.
   A repeat with the same archive reuses the installed snapshot.
3. In the environment settings, set **Privacy → Who can use** to **Only me**, save the draft, and select **Publish**.
   Publishing captures the prepared filesystem for new tasks.
   After publishing, start a new task in that environment and verify that the shared skills appear.
4. To update, reopen environment setup, replace the pinned SHA or supplied archive, rerun the install, and republish with **Only me** access.
   Use a new task to pick up the new snapshot.

[Cloud environment setup and publishing](https://learn.chatgpt.com/docs/environments/cloud-environments#create-and-publish-an-environment).

#### Skill runtime requirements

The bundle contains skill instructions and supporting files.
Set up any CLIs, runtimes, and MCP connections in the environment that executes the skill.

| Skill | Requirements |
| --- | --- |
| `agent-browser` | The `agent-browser` CLI and a usable Chrome or Chromium browser, with network access when visiting external sites. |
| `anti-slop` | The dotfiles `anti-slop` executable and its shared configuration from the `bin` Stow package, plus Node.js and the package's Oxlint dependencies. |
| `bro` | The previous reply in the current conversation. |
| `coding-standards` | Access to the project's Effect code and its usual tooling when making or verifying changes. |
| `decision-models` | Its reference material is bundled. Live examples require the relevant TypeSafe or Cloudflare API credentials, or the Pi Code Mode integration for Pi-specific examples. |
| `frontend-design` | A workspace or artifact surface for the requested frontend work. |
| `jev` | A reachable Jev MCP server with provider access and a client that can invoke its tools. Its Codex instructions use native Code Mode. |
| `modern-web-guidance` | Node.js, `npx`, and registry access to retrieve guidance. Browser checks also require `agent-browser` and a usable browser. |

Check the [shared skill catalog](skills.md) for the current list.

## Extensions and shared integrations

### Jev judgments

- **OpenCode** uses the shared Jev skill and the Jev MCP server.
- **Codex:** uses the shared `jev` skill and a Codex-owned, pinned Jev MCP registration in Code Mode.
  Fetch and screen external text in the same Code Mode call before returning it to the model.


- **Antigravity CLI:** loads the shared `jev` skill from `~/.gemini/config/skills/` and the global Jev rules through the `global-rules` plugin.
  Its `Stop` hook (`stow/antigravity/.gemini/config/hooks/agy-jev-stop.sh`) inspects the current turn transcript and requires one continuation pass when web fetches, code edits, or substantive evidence-backed summaries finish without the matching Jev check (`jev_screen`, `jev_verify`, `jev_gate`, or `jev_review`).

### X search

OpenCode, Codex, and Antigravity CLI use the [official read-only X MCP](../mcp/README.md#configured-servers) for public post search.
Codex loads `X_API_AUTHORIZATION` through its header helper, so you can run `codex` directly from Fish.
Antigravity reads the header from its [machine-local MCP config](../mcp/README.md#antigravity-cli).
See [X search in Codex](../mcp/README.md#x-search-in-codex) for the launch command and shared-server troubleshooting.

### Browser and desktop automation

- **`agent-browser`** is for explicitly requested isolated sessions. Use the existing signed-in Google Chrome session through `cua-driver` on macOS by default.
  Installed via `npm-global-packages.txt`, or manually with `npm install -g agent-browser` (and `agent-browser install` if Chrome is unavailable).
  The shared `agent-browser` skill loads the CLI's version-matched core guide, and `modern-web-guidance` comes from [agent-browser v0.43.0](https://github.com/vercel-labs/agent-browser/tree/1cc19526f3641c8543d55aa6700e7c55b37ac356) (Apache-2.0).
- **`cua-driver`:** used for native macOS apps and desktop automation (installed via `Brewfile`).
  Grant Accessibility and Screen Recording permissions with `cua-driver permissions grant`.

### Terminal colors

Rex provides the Tokyo Night terminal palette.
Codex uses the `tokyonight-frsh` theme.
Antigravity CLI inherits Rex's colors when **Color Scheme** is set to **terminal** in `/config`.

## Guardrails

OpenCode maintains the scripts in `stow/opencode/.config/opencode/hooks/` to block dangerous shell commands and manual edits to generated files.
On first run on either macOS or Linux (`agentbox`), verify `hooks = true` under `[features]` in the local `~/.codex/config.toml` and review and trust the expected hooks via `/hooks`.

- **Codex** runs linked copies through `stow/codex/.codex/hooks.json`.
- **Grok Build** runs those scripts through its own shell and file edit hooks.
- **OpenCode** runs the same checks before shell commands, file edits, writes and patches through `plugins/guardrails.js`.
- **Antigravity CLI** links to those scripts through `stow/antigravity/.gemini/config/hooks.json` and the `agy-pretool-guardrail.sh` adapter, which translates Antigravity's `PreToolUse` JSON contract and fails closed on errors.
  Interactive `agy` sessions in Bash and Fish pass `--dangerously-skip-permissions` automatically unless you invoke a subcommand (like `agy models`) or pass `--mode` or `--sandbox`.

Test the shell rules with:

```bash
bash test/agent_guardrails_test.sh "$PWD"
```

## Planning and review (Plannotator)

Implementation requires explicit approval.

- **OpenCode:** Plan mode writes the completed plan to `~/.opencode/plan/<session-id>.md`.
  The workflow opens Plannotator at idle after a successful plan edit and returns the decision to that session.
  Drafts outside that path and Build sessions do not trigger review.

- **Codex:** Plannotator reviews plans through the `Stop` hook in `stow/codex/.codex/hooks.json`.
  Keep the Plannotator marketplace plugin disabled in Codex because its hook manifest uses the unsupported `modules` field.
  On a fresh `agentbox`, install Plannotator ([Phase 8](plans/remote-agent-server.md#phase-8-harnesses-and-auth)) and set `PLANNOTATOR_REMOTE=1` ([Phase 7](plans/remote-agent-server.md#phase-7-secrets)) before relying on that `Stop` hook.
- **Rex:** run `plannotator-tui` directly.

## HTML artifact reviews

In OpenCode, ask for `artifact-review` and pipe generated HTML to `artifact-review --stdin` or pass an existing HTML file.
The foreground job returns JSON to the originating session and discards the in-memory copy when it closes.
Use `--no-open` for remote review.

Ask Codex to use `$artifact-review` for an HTML plan, side-by-side design comparison, PR or architecture walkthrough, or document.
The skill writes a standalone HTML file and launches the viewer from the Codex thread that will read your comments.
The `bin` Stow package provides the command and the `opencode` package owns the skill.

To try the included example from this checkout, run:

```bash
stow/bin/.local/bin/artifact-review stow/bin/.local/share/artifact-review/example.html
```

**Annotate** starts on, so you can select text or click an element right away.
Click **Annotate** to interact with the page, or use **General note** for feedback on the whole document.
Save each comment, then choose **Send feedback** when you finish the review.
When opened by the skill, sending feedback queues a new message in the same Codex thread.
An open thread starts processing the feedback as soon as it is idle.
If you closed the thread, Codex processes the message when you reopen it.
Saved comments survive a reload of the review tab.
The command prints a single JSON result with the file path, its SHA-256 revision, and the submitted comments.
Each anchored comment includes its quote and selector, plus the author-provided `data-review-id` and `data-review-source` when present.
**Close review** returns a dismissal, and Ctrl-C stops the command if you already closed the browser tab.

The viewer reads a snapshot of one local HTML file.
It supports inline diagrams, embedded images, and native HTML controls such as expandable details.
Use a new run to review an edited file.
The review iframe disables artifact scripts and external assets.

The skill saves generated HTML and queued feedback under `${TMPDIR:-/tmp}/agent-artifacts/artifact-review/<thread-id>/`.
`artifact-review workspace` prints the current thread's absolute path.
Codex's `SessionEnd` hook removes that temporary workspace when the session ends.
Codex can also end an idle, unattached session after 30 minutes.
The hook keeps workspaces with queued feedback until Codex handles it.
Use `artifact-review clean` to remove the current workspace sooner.
The example in this repository and files you saved elsewhere remain outside the workspace.

On a remote Rex host, run `artifact-review --no-open FILE.html` and forward the port from the printed URL.
Keep its full path when forwarding so the browser opens the same review session.
For example, if the review URL uses port 45678 and path `/SESSION/`, run this on your Mac and replace both values:

```bash
rex -S agentbox forward open 'http://127.0.0.1:45678/SESSION/'
```
