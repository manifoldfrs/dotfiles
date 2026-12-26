#!/bin/bash

# Apply or remove GNU Stow-managed dotfiles.
# Usage: ./scripts/stow.sh [apply|dry-run|delete]
# With no action, this script performs a dry run and does not change HOME.

set -e

DOTFILES_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
STOW_DIR="$DOTFILES_DIR/stow"
STOW_PACKAGES=(bash git ghostty rex nvim bin antigravity claude codex opencode cursor grok)
STOW_FLAGS=(--no-folding -v -t "$HOME" -d "$STOW_DIR")
OS_NAME="$(uname -s)"
BASH_LINK="$HOME/.local/bin/bash"
AGENT_SKILLS_DIR="$STOW_DIR/opencode/skills/shared"
OLD_CODEX_SKILLS_DIR="$STOW_DIR/codex/skills/shared"
LEGACY_AGENT_SKILLS_DIR="$STOW_DIR/pi/skills"
SKILL_TARGET_DIRS=("$HOME/.agents/skills" "$HOME/.claude/skills" "$HOME/.gemini/config/skills")
BACKED_UP_TARGETS=()
BACKUP_PATHS=()
CODEX_BACKUP_TARGETS=(
    "$HOME/.codex/AGENTS.md"
    "$HOME/.codex/hooks.json"
    "$HOME/.codex/hooks/block-dangerous-bash.sh"
    "$HOME/.codex/hooks/block-generated-edits.sh"
    "$HOME/.codex/themes/tokyonight-frsh.tmTheme"
    "$HOME/.codex/themes/heliotrope-haze.tmTheme"
)
ANTIGRAVITY_BACKUP_TARGETS=(
    "$HOME/.gemini/config/hooks.json"
    "$HOME/.gemini/config/hooks/agy-jev-stop.sh"
    "$HOME/.gemini/config/hooks/agy-pretool-guardrail.sh"
    "$HOME/.gemini/config/hooks/block-dangerous-bash.sh"
    "$HOME/.gemini/config/hooks/block-generated-edits.sh"
    "$HOME/.gemini/config/plugins/global-rules/plugin.json"
    "$HOME/.gemini/config/plugins/global-rules/rules/AGENTS.md"
)
CLAUDE_BACKUP_TARGETS=(
    "$HOME/.claude/AGENTS.md"
    "$HOME/.claude/keybindings.json"
    "$HOME/.claude/settings.json"
    "$HOME/.claude/settings.local.json"
    "$HOME/.claude/statusline.sh"
)
CURSOR_USER_DIR="$HOME/Library/Application Support/Cursor/User"
CURSOR_BACKUP_TARGETS=(
    "$CURSOR_USER_DIR/settings.json"
    "$CURSOR_USER_DIR/keybindings.json"
    "$CURSOR_USER_DIR/tasks.json"
)

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

usage() {
    local status=${1:-1}

    echo "Usage: $0 [apply|dry-run|delete] or $0 profile-plan|profile-apply PACKAGE..."
    echo ""
    echo "Commands:"
    echo "  apply    Validate in isolation, then restow managed dotfiles into home"
    echo "  dry-run  Preview Stow changes without modifying files"
    echo "  delete   Remove Stow-managed symlinks from home"
    echo "  profile-plan, profile-apply   Preview or add missing links for dotfiles profiles"
    exit "$status"
}

require_stow() {
    if ! command -v stow &> /dev/null; then
        error "GNU Stow is required. Install it with: brew install stow"
    fi

    if [ ! -d "$STOW_DIR" ]; then
        error "Stow directory not found: $STOW_DIR"
    fi
}

backup_stow_target() {
    local target=$1
    local backup

    if [ ! -e "$target" ] && [ ! -L "$target" ]; then
        return
    fi

    if is_stow_managed_tree "$target"; then
        return
    fi

    backup="$target.backup.$(date +%Y%m%d%H%M%S)"
    mv "$target" "$backup"
    BACKED_UP_TARGETS+=("$target")
    BACKUP_PATHS+=("$backup")
    warn "Backed up existing before Stow: $target"
}

record_moved_backup() {
    local index

    for index in "${!BACKUP_PATHS[@]}"; do
        if [ "${BACKUP_PATHS[$index]}" = "$1" ]; then
            BACKUP_PATHS[$index]=$2
        fi
    done
}

restore_backed_up_targets() {
    local index

    for ((index = ${#BACKED_UP_TARGETS[@]} - 1; index >= 0; index--)); do
        mv "${BACKUP_PATHS[$index]}" "${BACKED_UP_TARGETS[$index]}"
        warn "Restored after failed Stow: ${BACKED_UP_TARGETS[$index]}"
    done
}

is_stow_managed_link() {
    local target=$1
    local link_dest

    if [ ! -L "$target" ]; then
        return 1
    fi

    link_dest="$(readlink "$target")"
    case "$link_dest" in
        *dotfiles/stow/*|*"$DOTFILES_DIR/stow"*)
            return 0
            ;;
    esac

    return 1
}

is_stow_managed_tree() {
    local target=$1
    local entry
    local saw_entry=0

    if is_stow_managed_link "$target"; then
        return 0
    fi

    if [ ! -d "$target" ]; then
        return 1
    fi

    for entry in "$target"/* "$target"/.[!.]* "$target"/..?*; do
        if [ ! -e "$entry" ] && [ ! -L "$entry" ]; then
            continue
        fi

        saw_entry=1
        if ! is_stow_managed_tree "$entry"; then
            return 1
        fi
    done

    [ "$saw_entry" -eq 1 ]
}

backup_antigravity_stow_targets() {
    local target

    if ! has_stow_package antigravity; then
        return
    fi

    mkdir -p "$HOME/.gemini/config/hooks" "$HOME/.gemini/config/plugins/global-rules/rules"

    for target in "${ANTIGRAVITY_BACKUP_TARGETS[@]}"; do
        backup_stow_target "$target"
    done
}

backup_claude_stow_targets() {
    local target

    if ! has_stow_package claude; then
        return
    fi

    mkdir -p "$HOME/.claude"

    for target in "${CLAUDE_BACKUP_TARGETS[@]}"; do
        backup_stow_target "$target"
    done
}

backup_bash_stow_targets() {
    local source
    local relative

    if ! has_stow_package bash; then
        return
    fi

    while IFS= read -r source; do
        relative="${source#"$STOW_DIR/bash/"}"
        backup_stow_target "$HOME/$relative"
    done < <(find "$STOW_DIR/bash" -type f | sort)
}

backup_cursor_stow_targets() {
    local target

    if ! has_stow_package cursor; then
        return
    fi

    mkdir -p "$CURSOR_USER_DIR"

    for target in "${CURSOR_BACKUP_TARGETS[@]}"; do
        backup_stow_target "$target"
    done
}

backup_codex_stow_targets() {
    local target

    mkdir -p "$HOME/.codex/themes"

    for target in "${CODEX_BACKUP_TARGETS[@]}"; do
        backup_stow_target "$target"
    done
}

ensure_local_agent_file() (
    local package=$1
    local relative=$2
    local target="$HOME/.$package/$relative"
    local source="$STOW_DIR/$package/.$package/$relative"
    local target_dir
    local temp_dir
    local temp
    local migrate=0

    if ! has_stow_package "$package"; then
        return
    fi

    if is_stow_managed_link "$target" && [ ! -d "$target" ]; then
        migrate=1
        if [ -f "$target" ]; then
            source="$target"
        fi
    elif [ -e "$target" ] || [ -L "$target" ]; then
        return
    fi

    umask 077
    target_dir="$(dirname "$target")"
    temp_dir="$(mktemp -d "$target_dir/.config-seed.XXXXXXXX")"
    temp="$temp_dir/$(basename "$target")"
    trap 'rm -f "$temp"; rmdir "$temp_dir"' EXIT
    cp "$source" "$temp"
    if [ "$migrate" -eq 1 ] && is_stow_managed_link "$target" && [ ! -d "$target" ]; then
        mv -f "$temp" "$target"
        info "Converted $package config to a local file: $target"
        return
    fi

    if ln "$temp" "$target_dir" 2>/dev/null; then
        info "Seeded local $package config: $target"
    elif [ ! -e "$target" ] && [ ! -L "$target" ]; then
        error "Could not seed local $package config: $target"
    fi
)

bash5_candidates() {
    if [ "$OS_NAME" = "Darwin" ]; then
        echo "${HOMEBREW_PREFIX:-/opt/homebrew}/bin/bash"
        echo "/usr/local/bin/bash"
    else
        echo "/bin/bash"
    fi
}

find_bash5() {
    local candidate
    local major

    while IFS= read -r candidate; do
        if [ ! -x "$candidate" ]; then
            continue
        fi

        major="$("$candidate" -c 'echo "${BASH_VERSINFO[0]}"' 2>/dev/null)" || continue
        if [ "$major" -ge 4 ] 2>/dev/null; then
            echo "$candidate"
            return 0
        fi
    done < <(bash5_candidates)

    return 1
}

require_bash_link_slot() {
    if [ -e "$BASH_LINK" ] && [ ! -L "$BASH_LINK" ]; then
        error "Refusing to replace non-link file at $BASH_LINK; move it aside and rerun."
    fi
}

# Pi's shellPath points at this link because Pi needs an existing path and does not search PATH.
ensure_bash_link() {
    local target

    if ! target="$(find_bash5)"; then
        warn "No Bash 4+ found for $BASH_LINK; Pi's shellPath will not resolve. Checked: $(bash5_candidates | tr '\n' ' ')"
        return
    fi

    if [ -L "$BASH_LINK" ] && [ "$(readlink "$BASH_LINK")" = "$target" ]; then
        return
    fi

    mkdir -p "$(dirname "$BASH_LINK")"
    ln -sfn "$target" "$BASH_LINK"
    info "Linked Bash for Pi: $BASH_LINK -> $target"
}

backup_shared_skill_targets() {
    local backup_dir
    local backup_name
    local skill_dir
    local target
    local target_dir

    if ! has_stow_package opencode; then
        return
    fi

    for target_dir in "${SKILL_TARGET_DIRS[@]}"; do
        backup_dir="${target_dir%/skills}/skill-backups"
        mkdir -p "$target_dir" "$backup_dir"

        for skill_dir in "$AGENT_SKILLS_DIR"/*; do
            if [ ! -f "$skill_dir/SKILL.md" ]; then
                continue
            fi
            backup_stow_target "$target_dir/$(basename "$skill_dir")"
        done

        for target in "$target_dir"/*.backup.*; do
            if [ ! -e "$target" ] && [ ! -L "$target" ]; then
                continue
            fi

            backup_name="$(basename "$target")"
            if [ -e "$backup_dir/$backup_name" ] || [ -L "$backup_dir/$backup_name" ]; then
                warn "Skipping existing skill backup destination: $backup_dir/$backup_name"
                continue
            fi

            mv "$target" "$backup_dir/$backup_name"
            record_moved_backup "$target" "$backup_dir/$backup_name"
            info "Moved skill backup outside agent discovery: $backup_name"
        done
    done
}

parse_args() {
    ACTION=dry-run

    if [[ ${1:-} == profile-plan || ${1:-} == profile-apply ]]; then
        ACTION=$1
        shift
        [[ $# -gt 0 ]] || usage
        for package in "$@"; do
            has_stow_package "$package" || error "Unknown package: $package"
        done
        STOW_PACKAGES=("$@")
        return
    fi

    while [ "$#" -gt 0 ]; do
        case "$1" in
            apply|dry-run|delete)
                ACTION=$1
                ;;
            help|--help|-h)
                usage 0
                ;;
            *)
                usage
                ;;
        esac
        shift
    done
}

has_stow_package() {
    local package=$1
    local selected

    for selected in "${STOW_PACKAGES[@]}"; do
        if [ "$selected" = "$package" ]; then
            return 0
        fi
    done

    return 1
}

ensure_shared_skill_folder_links() {
    local mode=${1:-apply}
    local skill_dir
    local src
    local dest
    local link_dest
    local target_dir

    if ! has_stow_package opencode; then
        return
    fi

    for target_dir in "${SKILL_TARGET_DIRS[@]}"; do
        if [[ $mode != plan ]]; then
            mkdir -p "$target_dir"
        fi

        for skill_dir in "$AGENT_SKILLS_DIR"/*; do
            if [ ! -f "$skill_dir/SKILL.md" ]; then
                continue
            fi

            src="$skill_dir"
            dest="$target_dir/$(basename "$skill_dir")"

            if [[ -L $dest && $(readlink "$dest") == "$OLD_CODEX_SKILLS_DIR/${skill_dir##*/}" ]]; then
                if [[ $mode == plan ]]; then
                    printf 'RELINK: %s => %s\n' "${dest#"$HOME"/}" "$src"
                else
                    ln -sfn "$src" "$dest"
                fi
                continue
            fi

            if [[ $mode == plan ]]; then
                if [[ -L $dest && $dest -ef $src ]]; then
                    continue
                fi
                if [[ -e $dest || -L $dest ]]; then
                    error "Conflicting skill: $dest"
                fi
                printf 'LINK: %s => %s\n' "${dest#"$HOME"/}" "$src"
                continue
            fi

            if [ -L "$dest" ]; then
                link_dest="$(readlink "$dest")"
                if [ "$link_dest" = "$src" ]; then
                    continue
                fi
                if [[ $mode == apply ]] && is_stow_managed_link "$dest"; then
                    ln -sfn "$src" "$dest"
                    info "Repointed agent skill folder: $dest -> $src"
                    continue
                fi
            fi

            if [ -e "$dest" ] || [ -L "$dest" ]; then
                warn "Skipping non-Stow agent skill target: $dest"
                continue
            fi

            ln -s "$src" "$dest"
            info "Linked agent skill folder: $dest -> $src"
        done

        [[ $mode == apply ]] || continue
        # A skill deleted from the repo leaves its link behind, so drop dangling links into the repo's skills.
        for dest in "$target_dir"/*; do
            if [ -L "$dest" ] && [ ! -e "$dest" ] && is_stow_managed_link "$dest"; then
                rm "$dest"
                info "Removed link to deleted agent skill: $dest"
            fi
        done
    done
}

remove_shared_skill_folder_links() {
    local skill_dir
    local src
    local dest
    local link_dest
    local target_dir

    if ! has_stow_package opencode; then
        return
    fi

    for target_dir in "${SKILL_TARGET_DIRS[@]}"; do
        for skill_dir in "$AGENT_SKILLS_DIR"/*; do
            if [ ! -f "$skill_dir/SKILL.md" ]; then
                continue
            fi

            src="$skill_dir"
            dest="$target_dir/$(basename "$skill_dir")"

            if [ ! -L "$dest" ]; then
                continue
            fi

            link_dest="$(readlink "$dest")"
            if [[ $link_dest != "$src" && $link_dest != "$OLD_CODEX_SKILLS_DIR/${skill_dir##*/}" && $link_dest != "$LEGACY_AGENT_SKILLS_DIR/${skill_dir##*/}" ]]; then
                continue
            fi

            rm "$dest"
            info "Removed agent skill folder link: $dest"
        done
    done
}

apply_dotfiles() {
    info "Running isolated preflight before changing $HOME"
    "$DOTFILES_DIR/scripts/validate-dotfiles.sh" "$DOTFILES_DIR" "${STOW_PACKAGES[@]}"
    require_bash_link_slot

    backup_bash_stow_targets
    backup_antigravity_stow_targets
    backup_claude_stow_targets
    backup_shared_skill_targets

    backup_cursor_stow_targets
    backup_codex_stow_targets

    info "Applying Stow packages into $HOME: ${STOW_PACKAGES[*]}"
    # Stow aborts before linking anything on conflict, so restoring the moved files returns HOME to its prior state.
    if ! stow -R "${STOW_FLAGS[@]}" "${STOW_PACKAGES[@]}"; then
        restore_backed_up_targets
        error "Stow failed; restored the files this run moved aside."
    fi
    ensure_local_agent_file codex config.toml
    ensure_local_agent_file grok config.toml
    ensure_local_agent_file grok hooks/guardrails.json
    ensure_shared_skill_folder_links
    ensure_bash_link
}

dry_run_dotfiles() {
    info "Previewing Stow changes for $HOME: ${STOW_PACKAGES[*]}"
    stow -n "${STOW_FLAGS[@]}" "${STOW_PACKAGES[@]}"
}

delete_dotfiles() {
    remove_shared_skill_folder_links
    warn "Removing Stow-managed symlinks from $HOME: ${STOW_PACKAGES[*]}"
    stow -D "${STOW_FLAGS[@]}" "${STOW_PACKAGES[@]}"
}

parse_args "$@"
require_stow

case "$ACTION" in
    profile-plan|profile-apply)
        if [[ $ACTION == profile-apply ]]; then
            "$DOTFILES_DIR/scripts/validate-dotfiles.sh" "$DOTFILES_DIR" "${STOW_PACKAGES[@]}"
        fi
        dry_run_dotfiles
        ensure_shared_skill_folder_links plan
        if [[ $ACTION == profile-apply ]]; then
            stow "${STOW_FLAGS[@]}" "${STOW_PACKAGES[@]}"
            ensure_shared_skill_folder_links add
        fi
        ;;
    apply)
        apply_dotfiles
        ;;
    dry-run)
        dry_run_dotfiles
        ;;
    delete)
        delete_dotfiles
        ;;
esac
