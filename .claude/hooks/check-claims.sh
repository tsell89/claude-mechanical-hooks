#!/usr/bin/env bash
# Stop blocking hook: catches stereotyped failure phrases.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

input=$(cat)
transcript=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('transcript_path',''))" 2>/dev/null)
text=$(read_last_assistant_text "$transcript")
[ -z "$text" ] && exit 0

# Seed list — grow freely. One phrase per line, case-insensitive substring match.
patterns=(
  "I can't access"
  "I cannot access"
  "I don't have access"
  "capability isn't available"
  "capability is not available"
  "I'm not able to"
  "not familiar with"
  "I don't recognize"
  "I'm not aware of"
  "could you provide"
  "could you share"
  "if you could share"
  "if you could provide"
  "please provide the"
  "from memory"
  "my best guess"
  "off the top of my head"
  "I believe it's"
)

lower=$(printf '%s' "$text" | tr 'A-Z' 'a-z')
for p in "${patterns[@]}"; do
  pl=$(printf '%s' "$p" | tr 'A-Z' 'a-z')
  if printf '%s' "$lower" | grep -Fq "$pl"; then
    echo "BLOCKED by check-claims.sh: banned phrase '$p'. Search the repo or call a tool before answering — do not deny capability, feign ignorance, ask the user to do homework, or guess." >&2
    exit 2
  fi
done
exit 0
