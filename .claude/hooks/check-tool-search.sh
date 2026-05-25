#!/usr/bin/env bash
# Stop blocking hook: tool-capability denials require a prior ToolSearch call.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

input=$(cat)
sid=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('session_id','default'))" 2>/dev/null)
transcript=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('transcript_path',''))" 2>/dev/null)
text=$(read_last_assistant_text "$transcript")
[ -z "$text" ] && exit 0

denial='no tool for|do not have a tool|don'\''t have a tool|tool isn'\''t available|tool is not available|I lack the tool|no such tool|that tool is not loaded'
if printf '%s' "$text" | grep -Eiq "$denial"; then
  bc=$(breadcrumb_file "$sid")
  if grep -q $'\tToolSearch$' "$bc" 2>/dev/null; then
    exit 0
  fi
  echo "BLOCKED by check-tool-search.sh: response denies a tool capability but ToolSearch was never called this session. Call ToolSearch to confirm before denying." >&2
  exit 2
fi
exit 0
