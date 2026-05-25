#!/usr/bin/env bash
# SessionEnd non-blocking hook: push any unpushed commits.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

root=$(project_root)
cd "$root" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
branch=$(git symbolic-ref -q --short HEAD 2>/dev/null) || exit 0
upstream=$(git rev-parse --abbrev-ref --symbolic-full-name "@{u}" 2>/dev/null) || exit 0
unpushed=$(git rev-list "@{u}..HEAD" --count 2>/dev/null || echo 0)
if [ "${unpushed:-0}" -gt 0 ]; then
  if git push --quiet 2>/dev/null; then
    echo "session-end: pushed $unpushed commit(s) on $branch -> $upstream" >&2
  else
    echo "session-end: $unpushed unpushed commit(s) on $branch (push failed)" >&2
  fi
fi
exit 0
