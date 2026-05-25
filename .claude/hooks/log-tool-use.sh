#!/usr/bin/env bash
# PreToolUse infra hook: appends a breadcrumb of every tool call.
set -u
input=$(cat)
sid=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('session_id','default'))" 2>/dev/null)
tool=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('tool_name',''))" 2>/dev/null)
[ -z "$tool" ] && exit 0
dir="${TMPDIR:-/tmp}"
mkdir -p "$dir" 2>/dev/null || true
file="${dir%/}/claude-hooks-breadcrumb-${sid:-default}.log"
printf '%s\t%s\n' "$(date -u +%FT%TZ)" "$tool" >> "$file"
exit 0
