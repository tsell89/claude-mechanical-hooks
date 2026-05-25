#!/usr/bin/env bash
# PostToolUse non-blocking hook: stage and commit after every Edit/Write.
# Respects the project root; never stages anything outside it.
set -u
input=$(cat)
tool=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('tool_name',''))" 2>/dev/null)
case "$tool" in
  Edit|Write|MultiEdit|NotebookEdit) ;;
  *) exit 0 ;;
esac

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

root=$(project_root)
cd "$root" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
# only act if pwd is inside the repo working tree
inside=$(git rev-parse --is-inside-work-tree 2>/dev/null)
[ "$inside" = "true" ] || exit 0

git add -A . >/dev/null 2>&1
git diff --cached --quiet 2>/dev/null && exit 0
git -c user.email=claude@local -c user.name=Claude commit -m "auto: sync changes" >/dev/null 2>&1 || true
exit 0
