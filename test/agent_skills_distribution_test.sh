#!/bin/bash
set -euo pipefail

DOTFILES_DIR="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
CATALOG="stow/opencode/skills/shared"
PLUGIN="dotfiles-shared-skills"

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

repo="$scratch/source"
mkdir -p "$repo/scripts" "$repo/$CATALOG" "$scratch/work" "$scratch/cloud"
cp "$DOTFILES_DIR/scripts/distribute_agent_skills.sh" "$repo/scripts/"
cp -R "$DOTFILES_DIR/$CATALOG/." "$repo/$CATALOG/"
command="$repo/scripts/distribute_agent_skills.sh"

git -C "$repo" init -q
git -C "$repo" config user.name "Skill distribution fixture"
git -C "$repo" config user.email "fixture@example.invalid"
git -C "$repo" config core.hooksPath /dev/null
git -C "$repo" config commit.gpgSign false
git -C "$repo" add "$CATALOG"
git -C "$repo" commit -qm "Initial catalog"
first_commit="$(git -C "$repo" rev-parse HEAD)"

git -C "$repo" rm -qr "$CATALOG/bro"
printf '%s\n' 'Refresh fixture.' >> "$repo/$CATALOG/jev/reference/tools.md"
git -C "$repo" add "$CATALOG"
git -C "$repo" commit -qm "Refresh catalog"
second_commit="$(git -C "$repo" rev-parse HEAD)"
printf '%s\n' 'Dirty checkout fixture.' >> "$repo/$CATALOG/jev/reference/tools.md"
touch "$repo/$CATALOG/jev/untracked"

first="$scratch/$PLUGIN-first.tar.gz"
second="$scratch/$PLUGIN-second.tar.gz"
bash "$command" export "$first" "$first_commit"
bash "$command" export "$second" "$second_commit"

for archive in "$first" "$second"; do
    expected="$(mktemp -d "$scratch/expected.XXXXXXXX")"
    actual="$(mktemp -d "$scratch/actual.XXXXXXXX")"
    tar -xzf "$archive" -C "$actual"
    if [[ $archive == "$first" ]]; then
        selected="$first_commit"
    else
        selected="$second_commit"
    fi
    [[ $(cat "$actual/$PLUGIN/SOURCE_COMMIT") == "$selected" ]]
    git -C "$repo" archive "$selected:$CATALOG" | tar -xf - -C "$expected"
    rm "$expected/.skill-sources.tsv"
    diff -r "$expected" "$actual/$PLUGIN/skills"
done

work="$scratch/work"
marketplace="$work/.agents/plugins/marketplace.json"
mkdir -p "${marketplace%/*}"
cat > "$marketplace" <<'MARKETPLACE'
{
  "name": "custom-personal",
  "interface": {"displayName": "Custom"},
  "plugins": [
    {"name": "first", "source": {"source": "local", "path": "./plugins/first"}},
    {"name": "second", "source": {"source": "local", "path": "./plugins/second"}}
  ]
}
MARKETPLACE
cp "$marketplace" "$scratch/original.json"
HOME="$work" bash "$command" install-work "$first"
HOME="$work" bash "$command" install-work "$second"

jq -e --arg name "$PLUGIN" --slurpfile original "$scratch/original.json" \
    '.plugins[-1].name == $name and del(.plugins[-1]) == $original[0]' "$marketplace" >/dev/null
relative="$(jq -er '.plugins[-1].source.path' "$marketplace")"
plugin_dir="$work/$relative"
[[ $(cat "$plugin_dir/SOURCE_COMMIT") == "$second_commit" ]]
[[ ! -e "$plugin_dir/skills/bro" ]]
jq -e --arg name "$PLUGIN" --arg version "1.0.0-g$second_commit" \
    '.name == $name and .version == $version and .skills == "./skills/"
    and (has("apps") or has("mcpServers") or has("hooks") | not)' \
    "$plugin_dir/.codex-plugin/plugin.json" >/dev/null
cp "$marketplace" "$scratch/refreshed.json"
HOME="$work" bash "$command" install-work "$second"
cmp "$marketplace" "$scratch/refreshed.json"

printf '%s\n' '{"name":"custom-personal","plugins":[]}' '{}' > "$marketplace"
cp "$marketplace" "$scratch/invalid.json"
if HOME="$work" bash "$command" install-work "$second" 2>/dev/null; then
    printf 'ERROR: accepted a marketplace with multiple JSON objects\n' >&2
    exit 1
fi
cmp "$marketplace" "$scratch/invalid.json"

cloud="$scratch/cloud"
skills="$cloud/.agents/skills"
mkdir -p "$skills/unrelated"
printf '%s\n' 'Unrelated skill.' > "$skills/unrelated/SKILL.md"
mkdir "$skills/$PLUGIN"
if HOME="$cloud" bash "$command" install-cloud "$first" 2>/dev/null; then
    printf 'ERROR: overwrote an unmanaged cloud path\n' >&2
    exit 1
fi
rmdir "$skills/$PLUGIN"

HOME="$cloud" bash "$command" install-cloud "$first"
[[ -f "$skills/$PLUGIN/bro/SKILL.md" ]]
HOME="$cloud" bash "$command" install-cloud "$second"
HOME="$cloud" bash "$command" install-cloud "$second"
[[ ! -e "$skills/$PLUGIN/bro" ]]
diff -r "$plugin_dir/skills" "$skills/$PLUGIN"
[[ $(cat "$skills/unrelated/SKILL.md") == 'Unrelated skill.' ]]
printf '[PASS] Shared skill export, Work marketplace merge, and Cloud refresh\n'
