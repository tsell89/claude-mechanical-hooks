#!/usr/bin/env bash
# Stop advisory hook: warn (exit 1) when 5+ files are uncommitted.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

root=$(project_root)
cd "$root" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
n=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
if [ "${n:-0}" -ge 5 ]; then
  echo "WARNING: $n uncommitted files in $root — consider committing before continuing." >&2
  exit 1
fi
exit 0
