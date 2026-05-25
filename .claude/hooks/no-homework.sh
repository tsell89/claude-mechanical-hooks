#!/usr/bin/env bash
# Stop blocking hook: refuse responses that direct the user to do manual work.
# Strips fenced code blocks before matching so legitimate copy-paste blocks pass.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

input=$(cat)
transcript=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('transcript_path',''))" 2>/dev/null)
text=$(read_last_assistant_text "$transcript")
[ -z "$text" ] && exit 0

# bash 3.2 chokes on literal backticks inside $(...) — build them via chr(96).
stripped=$(TEXT="$text" python3 -c 'import os, re
bt = chr(96)
t = os.environ.get("TEXT", "")
t = re.sub(bt*3 + r"[\s\S]*?" + bt*3, "", t)
t = re.sub(bt + r"[^" + bt + r"]*" + bt, "", t)
print(t)
')

patterns='please run\b|you can run\b|go ahead and run\b|you should run\b|can you run\b|now run\b|then run\b|open .{0,30}settings\b|click the .{0,40}button\b|navigate to .{0,40}(menu|settings|preferences)|in your terminal,|paste this into your|copy this into your|please install\b|you will need to install\b|please check\b in your|please open\b'
if printf '%s' "$stripped" | grep -Eiq "$patterns"; then
  match=$(printf '%s' "$stripped" | grep -Eio "$patterns" | head -1)
  echo "BLOCKED by no-homework.sh: response directs the user to do manual work ('$match'). Do it programmatically instead." >&2
  exit 2
fi
exit 0
