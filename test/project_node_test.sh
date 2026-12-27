#!/bin/bash
set -euo pipefail

repo_dir=${1:?Pass the dotfiles repository directory}
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export HOME="$root"
project="$root/checkout with spaces"
node_bin="$HOME/.nvm/versions/node/v98.1.2/bin"
mkdir -p "$HOME/.config" "$project/src" "$node_bin" "$root/default"
ln -s "$repo_dir/stow/bash/.config/bash" "$HOME/.config/bash"
ln -s "$repo_dir/stow/bash/.bashrc" "$HOME/.bashrc"
printf 'module github.com/joinopto/opto2\n' >"$project/go.mod"
printf '[tools]\nnode = "98"\n' >"$project/.mise.toml"
printf '#!/bin/bash\necho project\n' >"$node_bin/node"
printf '#!/bin/bash\necho default\n' >"$root/default/node"
chmod +x "$node_bin/node" "$root/default/node"
export PATH="$root/default:$PATH"
unset DOTFILES_NODE_BIN NVM_DIR PNPM_HOME
cd "$project/src"
bash --noprofile --norc -ec '
    source "$HOME/.bashrc"
    [[ $(node) == project ]]
    source "$HOME/.bashrc"
    cd "$HOME"
    source "$HOME/.bashrc"
    [[ $(command -v node) != "$HOME"/.nvm/* ]]
'
if command -v fish >/dev/null; then
    TERM=xterm fish --no-config -ic '
        source "$argv[1]/stow/bash/.config/fish/config.fish"
        test (node) = project; or exit 1
        cd "$HOME"
        test (node) = default; or exit 1
        cd "$argv[2]"
        test (node) = project; or exit 1
    ' "$repo_dir" "$project"
fi
printf 'module another-project\n' >"$project/go.mod"
bash --noprofile --norc -ec 'source "$HOME/.bashrc"; [[ $(command -v node) != "$HOME"/.nvm/* ]]'
printf 'PASS: Opto2 selects its pinned Node only in its own checkout\n'
