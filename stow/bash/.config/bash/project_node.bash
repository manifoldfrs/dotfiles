#!/bin/bash
set -e

root=$PWD
while [[ $root != / && ! -f "$root/.mise.toml" ]]; do
    root=${root%/*}
    [[ -n $root ]] || exit 0
done
[[ -f "$root/go.mod" && -f "$root/.mise.toml" ]] || exit 0
grep -qx 'module github.com/joinopto/opto2' "$root/go.mod" || exit 0

major=$(sed -nE 's/^node[[:space:]]*=[[:space:]]*"([0-9]+)"[[:space:]]*$/\1/p' "$root/.mise.toml")
[[ $major =~ ^[0-9]+$ ]] || exit 0
if [[ -n ${HOMEBREW_PREFIX:-} && -x "$HOMEBREW_PREFIX/opt/node@$major/bin/node" ]]; then
    echo "$HOMEBREW_PREFIX/opt/node@$major/bin"
    exit 0
fi
for candidate in "${NVM_DIR:-$HOME/.nvm}"/versions/node/v"$major".*/bin; do
    if [[ -x "$candidate/node" ]]; then
        echo "$candidate"
    fi
done | sort -V | tail -1
