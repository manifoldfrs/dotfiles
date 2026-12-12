#!/bin/bash
set -e
PATH=/usr/bin:/bin:/opt/homebrew/bin:/usr/local/bin

cd "$HOME"
if [[ -r "$HOME/.config/bash/local.bash" ]]; then
    source "$HOME/.config/bash/local.bash" >/dev/null
fi

[[ ${X_API_AUTHORIZATION:-} == "Bearer "?* ]] || exit 1
export X_API_AUTHORIZATION
exec jq -nc '{Authorization: env.X_API_AUTHORIZATION}'
