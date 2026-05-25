#!/usr/bin/env bash
# Stop blocking hook: references to prior-session context require a search first.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

input=$(cat)
sid=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('session_id','default'))" 2>/dev/null)
transcript=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('transcript_path',''))" 2>/dev/null)
text=$(read_last_assistant_text "$transcript")
[ -z "$text" ] && exit 0

patterns='last session|previous session|as we discussed|what did we decide|previously we|earlier we agreed|we agreed that|last time we|when we last'
if printf '%s' "$text" | grep -Eiq "$patterns"; then
  bc=$(breadcrumb_file "$sid")
  if [ -f "$bc" ] && awk -F'\t' '$2 ~ /^(Grep|Glob|Read|Bash|WebSearch|WebFetch)$/ {f=1; exit} END{exit !f}' "$bc"; then
    exit 0
  fi
  echo "BLOCKED by check-prior-context.sh: response references prior-session context without searching commits, handoff files, or logs first." >&2
  exit 2
fi
exit 0
