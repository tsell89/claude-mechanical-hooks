#!/usr/bin/env bash
# SessionEnd non-blocking hook: auto-generate handoff from last 3-5 commits
# unless a handoff was already touched this session.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

root=$(project_root)
cd "$root" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

handoff="$root/HANDOFF.md"
# If handoff was touched in the last 2 hours, assume the session wrote one.
if [ -f "$handoff" ] && find "$handoff" -mmin -120 2>/dev/null | grep -q .; then
  exit 0
fi

{
  echo "# Handoff $(date -u +%FT%TZ)"
  echo
  echo "Auto-generated from recent commits."
  echo
  echo "## Recent commits"
  git log -5 --pretty='- %h %s (%ar)' 2>/dev/null || echo "- (no commits)"
  echo
  echo "## Working tree at session end"
  git status --short 2>/dev/null | head -20
} > "$handoff"
exit 0
