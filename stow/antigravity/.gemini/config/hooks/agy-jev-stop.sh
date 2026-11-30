#!/bin/bash
# Antigravity Stop hook enforcing Jev screening and claim/diff verification.
# Reads Antigravity Stop hook JSON on stdin, inspects the current turn in
# transcriptPath, and asks the agent to continue once if required Jev checks
# were skipped. Always fails open on Stop so missing logs never trap a session.

set -uo pipefail

allow_stop() {
    printf '{}\n'
    exit 0
}

trap 'allow_stop' ERR

if ! command -v jq >/dev/null 2>&1; then
    allow_stop
fi

input=$(cat) || allow_stop
[ -n "$input" ] || allow_stop

continuation_active=$(printf '%s' "$input" | jq -r '.continuationActive // false | tostring' 2>/dev/null) || allow_stop
execution_num=$(printf '%s' "$input" | jq -r '.executionNum // 0 | tostring' 2>/dev/null) || allow_stop
fully_idle=$(printf '%s' "$input" | jq -r 'if has("fullyIdle") then (.fullyIdle | tostring) else "true" end' 2>/dev/null) || allow_stop
termination_reason=$(printf '%s' "$input" | jq -r '.terminationReason // ""' 2>/dev/null) || allow_stop
transcript_path=$(printf '%s' "$input" | jq -r '.transcriptPath // ""' 2>/dev/null) || allow_stop

if [ "$continuation_active" = "true" ] || [ "$execution_num" != "0" ] || [ "$fully_idle" = "false" ]; then
    allow_stop
fi

if [ -n "$termination_reason" ] && [ "$termination_reason" != "NO_TOOL_CALL" ]; then
    allow_stop
fi

if [ -z "$transcript_path" ] || [ ! -r "$transcript_path" ]; then
    allow_stop
fi

reason=$(jq -rs '
    def unquote:
        . as $orig
        | if type == "string" then (try fromjson catch $orig) else "" end
        | if type == "string" then . else "" end;

    (to_entries | map(select(.value.type == "USER_INPUT")) | last | .key) as $last_user
    | (if $last_user == null then . else .[$last_user + 1:] end) as $turn
    | if ([$turn[] | select(.type == "SYSTEM_MESSAGE" and ((.content // "") | contains("Jev verification check before finishing:")))] | length > 0) then
        ""
      else
        ($turn | map(select(.type == "PLANNER_RESPONSE"))) as $responses
        | ($responses | map(.tool_calls // []) | add // []) as $calls
        | ($calls | to_entries | map(
            .key as $idx
            | .value as $c
            | ($c.name // "") as $name
            | (if $name == "call_mcp_tool" then ($c.args.ServerName | unquote) else "" end) as $server
            | (if $name == "call_mcp_tool" then ($c.args.ToolName | unquote) else "" end) as $mcp_tool
            | {idx: $idx, name: $name, server: $server, mcp_tool: $mcp_tool}
          )) as $events
        | ([$events[] | select(.server == "jev" and .mcp_tool == "jev_screen") | .idx] | max // -1) as $last_screen
        | ([$events[] | select(.server == "jev" and .mcp_tool == "jev_verify") | .idx] | max // -1) as $last_verify
        | ([$events[] | select(.server == "jev" and .mcp_tool == "jev_gate") | .idx] | max // -1) as $last_gate
        | ([$events[] | select(.server == "jev" and .mcp_tool == "jev_review") | .idx] | max // -1) as $last_review
        | ([$events[] | select(.server == "jev" and .mcp_tool == "jev_audit") | .idx] | max // -1) as $last_audit
        | ([$events[] | select(
            .name == "search_web"
            or (.name == "call_mcp_tool" and (.server == "exa" or .server == "Ref" or .server == "xai-search"))
          ) | .idx] | max // -1) as $last_web
        | ([$events[] | select(
            .name == "write_file"
            or .name == "edit_file"
            or .name == "write_to_file"
            or .name == "replace_file_content"
            or .name == "multi_replace_file_content"
          ) | .idx] | max // -1) as $last_edit
        | ([$events[] | select(
            .name == "read_file"
            or .name == "run_command"
            or .name == "list_resources"
            or .name == "read_resource"
            or (.name == "call_mcp_tool" and .server != "jev")
          )] | length > 0) as $has_evidence_tool
        | (($responses | last | .content // "") | gsub("^\\s+|\\s+$"; "") | length) as $answer_len
        | [
            (if $last_web >= 0 and $last_screen < $last_web then
                "Screen fetched external content with jev_screen before relying on it."
            else empty end),
            (if $last_edit >= 0 and $last_gate < $last_edit and $last_review < $last_edit then
                "Run the real checks and jev_gate (or jev_review if there are no claims to check) on the final diff."
            else empty end),
            (if $last_web >= 0 and $last_verify < $last_web and $last_gate < $last_web and $last_audit < $last_web then
                "Verify factual claims built from fetched sources against the evidence with jev_verify."
            elif $last_web < 0 and $last_edit < 0 and $has_evidence_tool and $answer_len >= 400
                and $last_verify < 0 and $last_gate < 0 and $last_review < 0 and $last_audit < 0 then
                "Verify factual claims in this summary against the gathered tool evidence with jev_verify."
            else empty end)
          ]
        | if length > 0 then
            "Jev verification check before finishing: " + join(" ") + " Load the jev skill if needed, run the required Jev check(s), fix any contradicted or unsupported claims, then finalize your reply."
          else
            ""
          end
      end
' "$transcript_path" 2>/dev/null) || allow_stop

if [ -z "$reason" ]; then
    allow_stop
fi

jq -n --arg reason "$reason" '{decision: "continue", reason: $reason}'
