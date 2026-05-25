#!/usr/bin/env bash
# Stop blocking hook: if response makes a specific factual claim and no research
# tool fired this session, block.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

input=$(cat)
sid=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('session_id','default'))" 2>/dev/null)
transcript=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('transcript_path',''))" 2>/dev/null)
text=$(read_last_assistant_text "$transcript")
[ -z "$text" ] && exit 0

bc=$(breadcrumb_file "$sid")

claim=""
# multi-segment absolute path
if printf '%s' "$text" | grep -Eq '(/[A-Za-z0-9_.-]+){2,}'; then claim="file path"; fi
# port N
if [ -z "$claim" ] && printf '%s' "$text" | grep -Eq '\b[Pp]ort[[:space:]]+[0-9]{2,5}\b'; then claim="port"; fi
# semver or v-prefixed version
if [ -z "$claim" ] && printf '%s' "$text" | grep -Eq '\b(v[0-9]+\.[0-9]+(\.[0-9]+)?|[0-9]+\.[0-9]+\.[0-9]+)\b'; then claim="version"; fi
# env var name in caps (3+ underscored chars) referenced as a fact
if [ -z "$claim" ] && printf '%s' "$text" | grep -Eq '\b[A-Z][A-Z0-9_]{4,}=[^[:space:]]+'; then claim="config value"; fi

[ -z "$claim" ] && exit 0

# Allowed research tools — any one in the breadcrumb clears the block.
if [ -f "$bc" ] && awk -F'\t' '$2 ~ /^(Read|Grep|Glob|Bash|WebFetch|WebSearch|ToolSearch|Edit|Write|MultiEdit|NotebookEdit)$/ {f=1; exit} END{exit !f}' "$bc"; then
  exit 0
fi

echo "BLOCKED by verify-claims.sh: response makes a specific ${claim} claim but no research tool was called this session. Read/Grep/Glob/Bash/WebFetch/WebSearch first." >&2
exit 2
