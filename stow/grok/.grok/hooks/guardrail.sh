#!/bin/bash
set -euo pipefail

case "$1" in
    bash) hook=block-dangerous-bash.sh ;;
    edit) hook=block-generated-edits.sh ;;
    *) exit 2 ;;
esac

payload=$(jq -ce '
    select(.toolInputTruncated != true)
    | .tool_input = (.tool_input // .toolInput)
    | select(.tool_input | type == "object")
') || {
    echo "Grok guardrail could not read the complete tool input." >&2
    exit 2
}

exec "$HOME/.config/opencode/hooks/$hook" <<< "$payload"
