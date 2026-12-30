#!/bin/bash
set -euo pipefail

repo_dir=${1:?Pass the dotfiles repository directory}
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
failures=0

fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

copy() {
    mkdir -p "$test_dir/$(dirname "$1")"
    cp "$repo_dir/$1" "$test_dir/$1"
}

config="$repo_dir/stow/opencode/.config/opencode"
sed -n '/^<!-- pstack:models:begin -->$/,/^<!-- pstack:models:end -->$/p' "$config/AGENTS.md" \
    | sed '1d;$d' > "$test_dir/models.md"
cmp "$config/pstack-models.md" "$test_dir/models.md" || fail "Pstack model sheet and global rules differ"
if grep -Eq 'agy:|claude:' "$test_dir/models.md"; then
    fail "Pstack roles still require Gemini or Claude"
fi

for file in scripts/harness_sync.sh mcp/shared/servers.json stow/opencode/.config/opencode/opencode.json stow/codex/.codex/config.toml; do
    copy "$file"
done
sync="$test_dir/scripts/harness_sync.sh"
shared_mcp="$test_dir/mcp/shared/servers.json"
codex="$test_dir/stow/codex/.codex/config.toml"

bash "$sync" --check >/dev/null || fail "the tracked generated files are stale"
jev_args=$(awk '/^\[/{section=$0} section=="[mcp_servers.jev]" && /^args = / {print}' "$codex")
[[ "$jev_args" =~ @jkudish/jev-mcp@[0-9]+\.[0-9]+\.[0-9]+ ]] || fail "Codex Jev is missing its version pin"

cat >> "$codex" <<'TOML'

[mcp_servers.jev.tools.fixture]
approval_mode = "approve"

[mcp_servers.superlogical.tools.fixture]
approval_mode = "approve"

[mcp_servers.node_repl]
command = "node"

[mcp_servers.computer-use]
enabled = false

[hooks.state]
TOML

# Removing a shared server removes its generated copies.
jq 'del(.mcpServers.superlogical) | .mcpServers.jev.args = ["-y", "@jkudish/jev-mcp@fixture"] | .mcpServers.docs = {url: "https://docs.test/mcp", headers: {"x-team": "dotfiles"}, exposure: "direct"}' "$shared_mcp" > "$shared_mcp.new"
mv "$shared_mcp.new" "$shared_mcp"
bash "$sync" >/dev/null
jq -e '.mcp.servers | (has("superlogical") | not) and .docs.headers["x-team"] == "dotfiles" and .excalidraw.type == "local" and .Ref.headers["x-ref-api-key"] == "{env:REF_API_KEY}"' "$test_dir/stow/opencode/.config/opencode/opencode.json" >/dev/null || fail "OpenCode shared server sync failed"
grep -Eq '^\[mcp_servers\.superlogical(\.|\])' "$codex" && fail "Codex kept a removed shared server"
jq -e --argjson args "${jev_args#args = }" '.mcp.servers.jev.command == (["npx"] + $args)' "$test_dir/stow/opencode/.config/opencode/opencode.json" >/dev/null || fail "OpenCode lost the Codex Jev pin"
grep -A1 -F '[mcp_servers.jev.tools.fixture]' "$codex" | grep -qx 'approval_mode = "approve"' || fail "Codex lost a tool approval"
grep -q '^\[mcp_servers.docs.http_headers\]' "$codex" || fail "Codex is missing a literal header table"
awk '/^\[/{section=$0} section=="[mcp_servers.docs]" && $0=="omit_tools_from = [\"deferred\"]" {found=1} END {exit !found}' "$codex" \
    || fail "Codex did not keep the docs server direct and callable from Code Mode"
awk '/^\[/{section=$0} section=="[mcp_servers.jev]" && $0=="omit_tools_from = [\"direct\",\"deferred\"]" {found=1} END {exit !found}' "$codex" \
    || fail "Codex did not make Jev available only through Code Mode"
awk -v args="$jev_args" '
    /^\[/ {section=$0}
    section=="[mcp_servers.jev]" && /^\[/ {count++}
    section=="[mcp_servers.jev]" && $0==args {preserved=1}
    END {exit !(count == 1 && preserved)}
' "$codex" \
    || fail "The shared Jev server overrode or duplicated the Codex-owned registration"
grep -q '^\[mcp_servers.node_repl\]' "$codex" || fail "Codex lost a ChatGPT app server"
grep -q '^\[mcp_servers.computer-use\]' "$codex" || fail "Codex lost a ChatGPT app server"
awk '
    /^\[/ {section=$0}
    section=="[mcp_servers.x]" && $0=="url = \"https://api.x.com/mcp?read_only=true\"" {url=1}
    section=="[mcp_servers.x]" && $0=="omit_tools_from = [\"deferred\"]" {direct=1}
    section=="[mcp_servers.x]" && $0=="http_headers_helper = \"~/.codex/bin/x_headers.sh\"" {auth=1}
    section=="[mcp_servers.x.env_http_headers]" {legacy=1}
    END {exit !(url && direct && auth && !legacy)}
' "$codex" || fail "Codex is missing the read-only X server or its header helper"
helper="$repo_dir/stow/codex/.codex/bin/x_headers.sh"
mkdir -p "$test_dir/.config/bash" "$test_dir/empty"
printf '%s\n' 'export X_API_AUTHORIZATION="Bearer YOUR_X_APP_BEARER_TOKEN"' > "$test_dir/.config/bash/local.bash"
env -u X_API_AUTHORIZATION HOME="$test_dir" "$helper" | jq -e '. == {Authorization: "Bearer YOUR_X_APP_BEARER_TOKEN"}' >/dev/null \
    || fail "X helper could not load the token without a launch environment"
if env -u X_API_AUTHORIZATION HOME="$test_dir/empty" "$helper" >/dev/null 2>&1; then
    fail "X helper accepted a missing token"
fi
grep -q '^\[hooks.state\]' "$codex" || fail "Codex lost unrelated settings"
bash "$sync" --check >/dev/null || fail "a fresh sync is not up to date"
# tomllib needs Python 3.11; older Pythons skip only this parse check.
if python3 -c 'import tomllib' 2>/dev/null; then
    python3 -c 'import sys, tomllib; tomllib.load(open(sys.argv[1], "rb"))' "$codex" || fail "generated Codex config is not valid TOML"
fi

# Codex cannot express a secret inside a larger value, so the sync refuses rather than drop it.
jq '.mcpServers.docs.headers = {Authorization: "Bearer ${DOCS_TOKEN}"}' "$shared_mcp" > "$shared_mcp.new"
mv "$shared_mcp.new" "$shared_mcp"
bash "$sync" >/dev/null 2>&1 && fail "the sync accepted a header Codex cannot express"

home="$test_dir/home"
skills="$home/.codex/plugins/cache/open-pstack/pstack/1.0/skills"
mkdir -p "$skills/bro" "$skills/poteto-mode" "$home/.agents/skills/bro"
touch "$skills/bro/SKILL.md" "$skills/poteto-mode/SKILL.md" "$home/.agents/skills/bro/SKILL.md"
for run in 1 2; do
    HOME="$home" CODEX_HOME="$home/.codex" XDG_CONFIG_HOME="$home/.config" bash "$repo_dir/scripts/link_opencode_skills.sh"
done
links="$home/.config/opencode/skills/codex"
[[ ! -e "$links/bro" && "$links/poteto-mode" -ef "$skills/poteto-mode" ]] || fail "OpenCode plugin links shadow shared skills or miss Pstack"

if [ "$failures" -gt 0 ]; then
    exit 1
fi
echo "PASS: harness sync generates OpenCode and Codex files from shared sources and keeps Codex-owned servers"
