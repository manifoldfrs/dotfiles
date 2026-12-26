#!/bin/bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CATALOG="stow/opencode/skills/shared"
PLUGIN="dotfiles-shared-skills"
DISPLAY_NAME="Dotfiles Shared Skills"

error() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

usage() {
    cat <<USAGE
Usage:
  $0 export dotfiles-shared-skills[-suffix].tar.gz [git-ref]
  $0 install-work BUNDLE
  $0 install-cloud BUNDLE
USAGE
}

cleanup() {
    rm -rf "$scratch"
}
scratch="$(mktemp -d)"
trap cleanup EXIT

validate_skills() {
    local skills="$1" skill
    local entries=("$skills"/*)
    for skill in "${entries[@]}"; do
        [[ -d "$skill" && -f "$skill/SKILL.md" ]] \
            || error "Missing skill directory or SKILL.md: $skill"
        [[ ${skill##*/} =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] \
            || error "Invalid skill directory name: $skill"
    done
    [[ -z "$(find "$skills" ! -type f ! -type d -print)" ]] \
        || error "The catalog must contain only regular files and directories"
}

export_bundle() (
    local output="$1" ref="$2" commit skill staged catalog="$CATALOG"
    case "${output##*/}" in
        "$PLUGIN".tar.gz|"$PLUGIN"-*.tar.gz) ;;
        *) error "Name the archive $PLUGIN.tar.gz or $PLUGIN-<suffix>.tar.gz" ;;
    esac
    commit="$(git -C "$DOTFILES_DIR" rev-parse --verify --end-of-options "$ref^{commit}")"
    mkdir "$scratch/source"
    if ! git -C "$DOTFILES_DIR" cat-file -e "$commit:$catalog" 2>/dev/null; then
        catalog="stow/codex/skills/shared"
    fi
    git -C "$DOTFILES_DIR" archive "$commit:$catalog" | tar -xf - -C "$scratch/source"

    local plugin_dir="$scratch/$PLUGIN"
    mkdir -p "$plugin_dir/.codex-plugin" "$plugin_dir/skills"
    for skill in "$scratch/source"/*; do
        mv "$skill" "$plugin_dir/skills/"
    done
    validate_skills "$plugin_dir/skills"

    printf '%s\n' "$commit" > "$plugin_dir/SOURCE_COMMIT"
    cat > "$plugin_dir/.codex-plugin/plugin.json" <<MANIFEST
{
  "name": "$PLUGIN",
  "version": "1.0.0-g$commit",
  "description": "Shared skills from the dotfiles repository.",
  "author": {"name": "manifoldfrs"},
  "skills": "./skills/",
  "interface": {
    "displayName": "$DISPLAY_NAME",
    "shortDescription": "Shared skills from the dotfiles repository",
    "longDescription": "The shared skill catalog packaged from one dotfiles commit.",
    "developerName": "manifoldfrs",
    "category": "Productivity",
    "capabilities": []
  }
}
MANIFEST

    [[ ! -d "$output" ]] || error "Archive path is a directory: $output"
    staged="$(mktemp "$output.XXXXXXXX")"
    trap 'rm -f "$staged"' EXIT
    COPYFILE_DISABLE=1 tar --no-xattrs --no-acls -czf "$staged" -C "$scratch" "$PLUGIN"
    mv -f "$staged" "$output"
    printf 'Exported %s from %s\n' "$output" "$commit"
)

unpack_bundle() {
    [[ -f "$1" ]] || error "Bundle not found: $1"
    tar -xzf "$1" -C "$scratch"
    [[ -z "$(find "$scratch" ! -type f ! -type d -print)" ]] \
        || error "The bundle must contain only regular files and directories"
    [[ -f "$scratch/$PLUGIN/SOURCE_COMMIT" ]] || error "Bundle is missing SOURCE_COMMIT"
    commit="$(cat "$scratch/$PLUGIN/SOURCE_COMMIT")"
    [[ $commit =~ ^([a-f0-9]{40}|[a-f0-9]{64})$ ]] || error "Invalid source commit"
    validate_skills "$scratch/$PLUGIN/skills"
}

# Stage on the destination filesystem so the final rename publishes a complete snapshot.
install_snapshot() (
    local src="$1" dest="$2" staging
    local parent="${dest%/*}" name="${dest##*/}"
    if [[ ! -e "$dest" && ! -L "$dest" ]]; then
        mkdir -p "$parent"
        staging="$(mktemp -d "$parent/.stage.XXXXXXXX")"
        trap 'rm -rf "$staging"' EXIT
        cp -R "$src" "$staging/$name"
        mv -n "$staging/$name" "$parent/"
    fi
    [[ -d "$dest" && ! -L "$dest" ]] && diff -qr "$src" "$dest" >/dev/null \
        || error "Snapshot already exists with different contents: $dest"
)

install_work() (
    command -v jq >/dev/null || error "jq is required to edit the personal marketplace"
    local relative="plugins/$PLUGIN/$commit/$PLUGIN"
    local marketplace="$HOME/.agents/plugins/marketplace.json"
    local source="$marketplace" staged

    jq -e --arg name "$PLUGIN" --arg version "1.0.0-g$commit" \
        '.name == $name and .version == $version and .skills == "./skills/"' \
        "$scratch/$PLUGIN/.codex-plugin/plugin.json" >/dev/null
    mkdir -p "$(dirname "$marketplace")"
    if [[ ! -e "$marketplace" && ! -L "$marketplace" ]]; then
        source="$scratch/marketplace.json"
        printf '%s\n' '{"name":"personal","interface":{"displayName":"Personal"},"plugins":[]}' > "$source"
    fi
    staged="$(mktemp "$marketplace.XXXXXXXX")"
    trap 'rm -f "$staged"' EXIT

    jq -es --arg name "$PLUGIN" --arg path "./$relative" '
        if length != 1 then error("Expected one personal marketplace object") else .[0] end
        | if type != "object" or (.name | type) != "string" or (.plugins | type) != "array" then
            error("Invalid personal marketplace")
        else
            {
                name: $name,
                source: {source: "local", path: $path},
                policy: {installation: "AVAILABLE", authentication: "ON_INSTALL"},
                category: "Productivity"
            } as $entry
            | if any(.plugins[]; .name == $name) then
                .plugins |= map(if .name == $name then $entry else . end)
              else
                .plugins += [$entry]
              end
        end
    ' "$source" > "$staged"
    install_snapshot "$scratch/$PLUGIN" "$HOME/$relative"
    if ! cmp -s "$staged" "$marketplace"; then
        mv -f "$staged" "$marketplace"
    fi
    printf 'Registered %s at %s in %s\n' "$DISPLAY_NAME" "$commit" "$marketplace"
)

install_cloud() (
    local skills="$HOME/.agents/skills"
    local installed="$skills/$PLUGIN"
    local target="../$PLUGIN/$commit/skills"
    local current staging
    if [[ -L "$installed" ]]; then
        current="$(readlink "$installed")"
        [[ $current =~ ^\.\./dotfiles-shared-skills/([a-f0-9]{40}|[a-f0-9]{64})/skills$ ]] \
            || error "Unmanaged skill path already exists: $installed"
    elif [[ -e "$installed" ]]; then
        error "Unmanaged skill path already exists: $installed"
    fi

    install_snapshot "$scratch/$PLUGIN/skills" "$HOME/.agents/$PLUGIN/$commit/skills"
    mkdir -p "$skills"
    if [[ ${current:-} != "$target" ]]; then
        staging="$(mktemp -d "$skills/.stage.XXXXXXXX")"
        trap 'rm -rf "$staging"' EXIT
        ln -s "$target" "$staging/$PLUGIN"
        if [[ $OSTYPE == darwin* ]]; then
            mv -fh "$staging/$PLUGIN" "$installed"
        else
            mv -Tf "$staging/$PLUGIN" "$installed"
        fi
    fi
    printf 'Installed shared skills from %s in %s\n' "$commit" "$installed"
)

case "${1:-}" in
    export)
        [[ $# == 2 || $# == 3 ]] || { usage >&2; exit 2; }
        export_bundle "$2" "${3:-HEAD}"
        ;;
    install-work|install-cloud)
        [[ $# == 2 ]] || { usage >&2; exit 2; }
        unpack_bundle "$2"
        if [[ $1 == install-work ]]; then
            install_work
        else
            install_cloud
        fi
        ;;
    -h|--help)
        usage
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac
