#!/bin/bash
set -euo pipefail

DEST="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/skills/codex"
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
CACHE="$CODEX_DIR/plugins/cache"
mkdir -p "$DEST"
shopt -s nullglob

link_skill() {
    local source_dir=$1 name=${1##*/}
    local target="$DEST/$name"
    [[ -f "$source_dir/SKILL.md" ]] || return 0
    [[ ! -f "$HOME/.agents/skills/$name/SKILL.md" && ! -f "$CODEX_DIR/skills/$name/SKILL.md" ]] || return 0
    if [[ -L "$target" && $(readlink "$target") == "$CODEX_DIR"/*/"$name" ]]; then
        ln -sfn "$source_dir" "$target"
    elif [[ -e "$target" || -L "$target" ]]; then
        echo "Refusing to replace $target" >&2
        exit 1
    else
        ln -s "$source_dir" "$target"
    fi
}

for skill in "$CODEX_DIR"/skills/.system/{imagegen,openai-docs,skill-installer}; do
    link_skill "$skill"
done

for plugin in "$CACHE"/{open-pstack/pstack,openai-primary-runtime/*,openai-curated-remote/*,typesafe-ai/typesafe}; do
    case "${plugin##*/}" in
        openai-templates|write-like-me) continue ;;
    esac
    versions=("$plugin"/*/skills)
    if (( ${#versions[@]} > 1 )); then
        echo "Multiple cached versions of $plugin. Skipping." >&2
        continue
    fi
    (( ${#versions[@]} )) || continue
    for skill in "${versions[0]}"/*; do
        if [[ $plugin == */defense-factory && $skill != */codex-security-cloud ]]; then
            continue
        fi
        link_skill "$skill"
    done
done
