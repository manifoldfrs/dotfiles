#!/bin/bash
set -euo pipefail

DOTFILES_DIR=${1:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"}
shift || true
STOW_DIR="$DOTFILES_DIR/stow"
STOW_PACKAGES=("$@")

if [[ ${#STOW_PACKAGES[@]} -eq 0 ]]; then
    STOW_PACKAGES=(bash git ghostty rex nvim bin antigravity claude codex opencode cursor grok)
elif [[ " ${STOW_PACKAGES[*]} " != *" bash "* ]]; then
    # The isolated startup check sources .bash_profile even for a single-package preview.
    STOW_PACKAGES+=(bash)
fi

if ! command -v stow &>/dev/null; then
    printf 'ERROR: GNU Stow is required for preflight validation\n' >&2
    exit 1
fi

for script in \
    "$DOTFILES_DIR/scripts/bootstrap.sh" \
    "$DOTFILES_DIR/scripts/backup.sh" \
    "$DOTFILES_DIR/scripts/stow.sh" \
    "$DOTFILES_DIR/scripts/validate-dotfiles.sh" \
    "$DOTFILES_DIR/scripts/rex_server_setup.sh" \
    "$DOTFILES_DIR/scripts/skill_catalog.sh" \
    "$DOTFILES_DIR/scripts/distribute_agent_skills.sh" \
    "$DOTFILES_DIR/scripts/harness_sync.sh" \
    "$DOTFILES_DIR/stow/bash/.bash_profile" \
    "$DOTFILES_DIR/stow/bash/.bashrc" \
    "$DOTFILES_DIR/stow/bash/.config/bash/aliases.bash" \
    "$DOTFILES_DIR/stow/bash/.config/bash/environment.bash" \
    "$DOTFILES_DIR/stow/bash/.config/bash/project_node.bash" \
    "$DOTFILES_DIR/stow/bash/.config/bash/functions.bash" \
    "$DOTFILES_DIR/stow/antigravity/.gemini/config/hooks/agy-jev-stop.sh" \
    "$DOTFILES_DIR/stow/antigravity/.gemini/config/hooks/agy-pretool-guardrail.sh" \
    "$DOTFILES_DIR/stow/grok/.grok/hooks/guardrail.sh"; do
    bash -n "$script"
done

bash "$DOTFILES_DIR/test/bash_path_test.sh" "$DOTFILES_DIR"

claude_settings="$STOW_DIR/claude/.claude/settings.json"
# Artifacts were silently disabled twice by settings rewrites; keep them on explicitly.
if ! grep -Eq '"enableArtifact"[[:space:]]*:[[:space:]]*true' "$claude_settings"; then
    printf 'ERROR: %s must set "enableArtifact": true\n' "$claude_settings" >&2
    exit 1
fi

bash "$DOTFILES_DIR/scripts/skill_catalog.sh" --check
bash "$DOTFILES_DIR/scripts/harness_sync.sh" --check

rex_bin=$(command -v rex || true)
if [[ -z $rex_bin && -n ${REX_BIN_DIR:-} && -x "$REX_BIN_DIR/rex" ]]; then
    rex_bin="$REX_BIN_DIR/rex"
fi
if [[ -z $rex_bin ]]; then
    printf 'WARN: rex is not installed; skipped the Rex config check\n' >&2
elif ! "$rex_bin" config --help >/dev/null 2>&1; then
    # Ubuntu's unrelated Perl rex package can take over the rex name; rex_server_setup.sh pins it away.
    printf 'WARN: %s is not Superlogical Rex; skipped the Rex config check\n' "$rex_bin" >&2
else
    "$rex_bin" config check "$STOW_DIR/rex/.config/rex/init.lua" >/dev/null
fi

validation_home=$(mktemp -d)
validation_log=$(mktemp)
cleanup() {
    rm -rf "$validation_home"
    rm -f "$validation_log"
}
trap cleanup EXIT

stow_flags=(--no-folding -t "$validation_home" -d "$STOW_DIR")
if ! stow -R "${stow_flags[@]}" "${STOW_PACKAGES[@]}" >"$validation_log" 2>&1; then
    cat "$validation_log" >&2
    printf 'ERROR: isolated Stow preflight failed\n' >&2
    exit 1
fi

env -i \
    HOME="$validation_home" \
    PATH=/usr/bin:/bin:/usr/sbin:/sbin \
    /bin/bash --noprofile --norc -c '
        if ! source "$HOME/.bash_profile"; then
            printf "ERROR: isolated Bash startup failed\n" >&2
            exit 1
        fi
        for command_name in awk bash env git grep rm sed; do
            if ! command -v "$command_name" >/dev/null; then
                printf "ERROR: isolated Bash startup lost command %s\n" "$command_name" >&2
                exit 1
            fi
        done
    '

printf 'PASS: isolated dotfiles preflight completed without live changes\n'
