#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$DOTFILES_DIR"

echo "=== Testing Dotfiles Scripts ==="

pass() { echo "[PASS] $1"; echo; }
fail() { echo "[FAIL] $1"; exit 1; }

# Test 1: syntax
echo "[TEST 1] Checking Bash syntax..."
for script in scripts/bootstrap.sh scripts/backup.sh scripts/stow.sh scripts/rex_server_setup.sh \
    stow/bash/.bash_profile stow/bash/.bashrc \
    stow/bash/.config/bash/aliases.bash \
    stow/bash/.config/bash/environment.bash \
    stow/bash/.config/bash/functions.bash \
    stow/bin/.local/bin/rex-annotate \
    stow/bin/.local/bin/agentbox-auth \
    stow/opencode/.config/opencode/hooks/block-dangerous-bash.sh \
    stow/opencode/.config/opencode/hooks/block-generated-edits.sh \
    stow/antigravity/.gemini/config/hooks/agy-jev-stop.sh \
    stow/antigravity/.gemini/config/hooks/agy-pretool-guardrail.sh \
    mcp_setup.sh scripts/harness_sync.sh; do
    bash -n "$script"
done
pass "Shell syntax is valid"

bash test/bash_path_test.sh "$DOTFILES_DIR"
bash test/project_node_test.sh "$DOTFILES_DIR"
python3 test/dotfiles_test.py
bash test/stow_preflight_test.sh "$DOTFILES_DIR"
if command -v node >/dev/null 2>&1; then
    bash test/backup_npm_test.sh "$DOTFILES_DIR"
    node --test test/opencode_guardrails_test.mjs test/opencode_workflow_test.mjs test/artifact_review_test.mjs
fi
bash test/agent_skills_sync_test.sh "$DOTFILES_DIR"
bash test/agent_skills_distribution_test.sh "$DOTFILES_DIR"
bash test/harness_sync_test.sh "$DOTFILES_DIR"
bash test/agent_guardrails_test.sh "$DOTFILES_DIR"
bash test/claude_mcp_setup_test.sh

# Test 2: portable Git config
echo "[TEST 2] Checking .gitconfig for forced SSH rewrites..."
! grep -E '^\s*insteadOf\s*=' stow/git/.gitconfig || fail ".gitconfig has an active insteadOf rewrite"
! grep -E '^\s*sshCommand\s*=' stow/git/.gitconfig || fail ".gitconfig has an active sshCommand"
pass "No active SSH rewrite in .gitconfig"

# Test 2b: Claude artifacts stay enabled
echo "[TEST 2b] Checking Claude settings keep artifacts enabled..."
grep -Eq '"enableArtifact"[[:space:]]*:[[:space:]]*true' stow/claude/.claude/settings.json \
    || fail "stow/claude/.claude/settings.json must set \"enableArtifact\": true"
pass "Claude artifacts are enabled"

# Test 3: default Stow profile
echo "[TEST 3] Testing default Bash Stow profile..."
STOW_TEST_HOME="$(mktemp -d)"
STOW_TEST_BIN="$(mktemp -d)"
mkdir -p "$STOW_TEST_HOME/.agents/skills/bro" "$STOW_TEST_HOME/.claude/skills/bro" "$STOW_TEST_HOME/.local/bin"
touch "$STOW_TEST_HOME/.agents/skills/bro/SKILL.md"
ln -s "$DOTFILES_DIR/stow/agents/.agents/skills/anti-slop" "$STOW_TEST_HOME/.claude/skills/anti-slop"
ln -s "$DOTFILES_DIR/stow/pi/skills/deleted-skill" "$STOW_TEST_HOME/.agents/skills/deleted-skill"
printf '%s\n' '# existing Bash config' >"$STOW_TEST_HOME/.bashrc"
printf '%s\n' '{}' >"$STOW_TEST_HOME/.claude/settings.json"
mkdir -p "$STOW_TEST_HOME/.pi/agent"
printf '%s\n' '{}' >"$STOW_TEST_HOME/.pi/agent/mcp.json"
ln -s "$(command -v stow)" "$STOW_TEST_BIN/stow"
if HOME="$STOW_TEST_HOME" PATH="$STOW_TEST_BIN:/usr/bin:/bin:/usr/sbin:/sbin" ./scripts/stow.sh apply >/tmp/stow-default.log 2>&1 \
    && [ -f "$STOW_TEST_HOME/.grok/hooks/guardrails.json" ] \
    && [ ! -L "$STOW_TEST_HOME/.grok/hooks/guardrails.json" ] \
    && ln -sf "$DOTFILES_DIR/stow/grok/.grok/hooks/guardrails.json" "$STOW_TEST_HOME/.grok/hooks/guardrails.json" \
    && HOME="$STOW_TEST_HOME" PATH="$STOW_TEST_BIN:/usr/bin:/bin:/usr/sbin:/sbin" ./scripts/stow.sh apply >>/tmp/stow-default.log 2>&1 \
    && [ -L "$STOW_TEST_HOME/.bash_profile" ] \
    && [ -L "$STOW_TEST_HOME/.bashrc" ] \
    && [ -L "$STOW_TEST_HOME/.inputrc" ] \
    && find "$STOW_TEST_HOME" -maxdepth 1 -name '.bashrc.backup.*' | grep -q . \
    && [ -L "$STOW_TEST_HOME/.config/bash/environment.bash" ] \
    && [ -L "$STOW_TEST_HOME/.config/fish/config.fish" ] \
    && [ -L "$STOW_TEST_HOME/.gitconfig" ] \
    && [ -L "$STOW_TEST_HOME/.config/nvim/init.lua" ] \
    && [ ! -e "$STOW_TEST_HOME/.config/herdr" ] \
    && [ ! -e "$STOW_TEST_HOME/.config/plannotator-tui" ] \
    && [ -L "$STOW_TEST_HOME/.config/rex/init.lua" ] \
    && [ ! -L "$DOTFILES_DIR/stow/opencode/.config/opencode/AGENTS.md" ] \
    && [ -f "$DOTFILES_DIR/stow/opencode/.config/opencode/AGENTS.md" ] \
    && [ -L "$DOTFILES_DIR/stow/claude/.claude/AGENTS.md" ] \
    && cmp "$STOW_TEST_HOME/.codex/AGENTS.md" "$STOW_TEST_HOME/.claude/AGENTS.md" \
    && [ ! -L "$STOW_TEST_HOME/.grok/config.toml" ] \
    && cmp "$STOW_TEST_HOME/.grok/config.toml" "$DOTFILES_DIR/stow/grok/.grok/config.toml" \
    && cmp "$STOW_TEST_HOME/.grok/AGENTS.md" "$STOW_TEST_HOME/.codex/AGENTS.md" \
    && cmp "$STOW_TEST_HOME/.grok/rules/pstack-models.md" "$STOW_TEST_HOME/.codex/pstack-models.md" \
    && [ ! -L "$STOW_TEST_HOME/.grok/hooks/guardrails.json" ] \
    && cmp "$STOW_TEST_HOME/.grok/hooks/guardrails.json" "$DOTFILES_DIR/stow/grok/.grok/hooks/guardrails.json" \
    && [ ! -L "$STOW_TEST_HOME/.pi/agent/mcp.json" ] \
    && grep -Fxq '{}' "$STOW_TEST_HOME/.pi/agent/mcp.json" \
    && cmp "$STOW_TEST_HOME/.config/opencode/AGENTS.md" "$STOW_TEST_HOME/.codex/AGENTS.md" \
    && [ -L "$STOW_TEST_HOME/.config/opencode/plugins/workflow" ] \
    && [ "$STOW_TEST_HOME/.config/opencode/plugins/workflow/server.js" -ef "$DOTFILES_DIR/scripts/opencode/server.js" ] \
    && [ "$STOW_TEST_HOME/.config/opencode/plugins/workflow/tui.js" -ef "$DOTFILES_DIR/scripts/opencode/tui.js" ] \
    && [ ! -L "$DOTFILES_DIR/stow/opencode/.config/opencode/hooks/block-dangerous-bash.sh" ] \
    && [ -L "$DOTFILES_DIR/stow/claude/.claude/hooks/block-dangerous-bash.sh" ] \
    && [ "$STOW_TEST_HOME/.claude/hooks/block-dangerous-bash.sh" -ef "$STOW_TEST_HOME/.codex/hooks/block-dangerous-bash.sh" ] \
    && [ "$STOW_TEST_HOME/.claude/hooks/block-generated-edits.sh" -ef "$STOW_TEST_HOME/.codex/hooks/block-generated-edits.sh" ] \
    && [ -L "$STOW_TEST_HOME/.gemini/config/hooks.json" ] \
    && [ -L "$STOW_TEST_HOME/.gemini/config/hooks/agy-jev-stop.sh" ] \
    && [ -L "$STOW_TEST_HOME/.gemini/config/hooks/agy-pretool-guardrail.sh" ] \
    && [ -L "$DOTFILES_DIR/stow/antigravity/.gemini/config/hooks/block-dangerous-bash.sh" ] \
    && [ "$STOW_TEST_HOME/.gemini/config/hooks/block-dangerous-bash.sh" -ef "$STOW_TEST_HOME/.codex/hooks/block-dangerous-bash.sh" ] \
    && [ "$STOW_TEST_HOME/.gemini/config/hooks/block-generated-edits.sh" -ef "$STOW_TEST_HOME/.codex/hooks/block-generated-edits.sh" ] \
    && [ -L "$STOW_TEST_HOME/.gemini/config/plugins/global-rules/plugin.json" ] \
    && [ -L "$DOTFILES_DIR/stow/antigravity/.gemini/config/plugins/global-rules/rules/AGENTS.md" ] \
    && cmp "$STOW_TEST_HOME/.codex/AGENTS.md" "$STOW_TEST_HOME/.gemini/config/plugins/global-rules/rules/AGENTS.md" \
    && [ -L "$STOW_TEST_HOME/.gemini/config/skills/jev" ] \
    && [ "$(readlink "$STOW_TEST_HOME/.gemini/config/skills/jev")" = "$DOTFILES_DIR/stow/opencode/skills/shared/jev" ] \
    && [ ! -L "$STOW_TEST_HOME/.claude/skills/frontend-design/SKILL.md" ] \
    && [ -L "$STOW_TEST_HOME/.claude/keybindings.json" ] \
    && [ ! -e "$STOW_TEST_HOME/.claude/mcp.json" ] \
    && [ ! -e "$STOW_TEST_HOME/skills" ] \
    && [ ! -e "$STOW_TEST_HOME/mcp.json" ] \
    && find "$STOW_TEST_HOME/.claude" -maxdepth 1 -name 'settings.json.backup.*' | grep -q . \
    && [ -L "$STOW_TEST_HOME/.agents/skills/frontend-design" ] \
    && [ -L "$STOW_TEST_HOME/.claude/skills/frontend-design" ] \
    && [ "$(readlink "$STOW_TEST_HOME/.claude/skills/anti-slop")" = "$DOTFILES_DIR/stow/opencode/skills/shared/anti-slop" ] \
    && [ ! -L "$STOW_TEST_HOME/.agents/skills/deleted-skill" ] \
    && [ ! -e "$STOW_TEST_HOME/AGENTS.md" ]; then
    pass "Default Bash Stow profile is idempotent"
else
    cat /tmp/stow-default.log
    fail "Default Bash Stow profile failed"
fi

# Test 4: selected theme and prompt invariants
echo "[TEST 4] Checking theme and prompt configuration..."
grep -q '^theme = TokyoNight Night$' stow/ghostty/.config/ghostty/config
grep -q '^command = /opt/homebrew/bin/bash --login$' stow/ghostty/.config/ghostty/config
grep -q '^shell-integration = none$' stow/ghostty/.config/ghostty/config
grep -q '^font-family = MonoLisaCode$' stow/ghostty/.config/ghostty/config
grep -q '^font-size = 14$' stow/ghostty/.config/ghostty/config
grep -Fq 'local prefix = "ctrl+a>"' stow/rex/.config/rex/keys.lua
grep -Fq 'endpoint = "http://100.82.139.102:7297"' stow/rex/.config/rex/init.lua
grep -Fq '"pankrashin/vim-rex-navigator"' stow/nvim/.config/nvim/lua/plugins/vim-rex-navigator.lua
grep -Fq '"frshbb": { "principals": ["tailscale:manifoldfrs@github"] }' server/rex/accounts.jsonc
grep -Eq '^ExecStart=/usr/bin/rex login-server .* --extra-listen tailnet://:7297$' server/rex/rex-login-server.service.d/override.conf
grep -Fqx 'Pin-Priority: 1001' server/rex/apt-preferences.d/rex
grep -q 'vim.cmd.colorscheme("tokyonight")' stow/nvim/.config/nvim/lua/plugins/colorscheme.lua
grep -q '^source_cached_init fzf-bash fzf --bash$' stow/bash/.bashrc
grep -Fq 'bind -m emacs-standard -x '\''"\C-f": __fzf_history__'\''' stow/bash/.bashrc
grep -q '^source_cached_init zoxide-init zoxide init bash$' stow/bash/.bashrc
if command -v fish >/dev/null 2>&1; then
    bash test/fish_startup_test.sh "$DOTFILES_DIR"
fi
pass "Tokyo Night, MonoLisa, and shell integration are configured"

# Test 5: Neovim plugin safety (best effort)
echo "[TEST 5] Running Neovim plugin safety checks..."
if command -v nvim >/dev/null 2>&1; then
    bash test/nvim_plugin_safety.sh --base-ref HEAD >/tmp/nvim-plugin-safety.log 2>&1 \
        || { cat /tmp/nvim-plugin-safety.log; fail "Neovim plugin safety checks failed"; }
    pass "Neovim plugin safety checks passed"
else
    pass "Neovim not installed; plugin safety skipped"
fi

echo "=== ALL TESTS PASSED ==="
