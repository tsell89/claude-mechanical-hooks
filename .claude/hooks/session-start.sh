#!/usr/bin/env bash
# SessionStart non-blocking hook: git sync, surface handoff, run tests silently.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$DIR/lib/common.sh"

root=$(project_root)
{
  echo "=== Session start: $root ==="

  if cd "$root" 2>/dev/null && git rev-parse --git-dir >/dev/null 2>&1; then
    gitdir=$(git rev-parse --git-dir 2>/dev/null)
    if [ -d "$gitdir/rebase-merge" ] || [ -d "$gitdir/rebase-apply" ]; then
      echo "git: mid-rebase — skipping sync"
    elif ! git symbolic-ref -q HEAD >/dev/null 2>&1; then
      echo "git: detached HEAD — skipping sync"
    elif ! git diff --quiet 2>/dev/null || ! git diff --cached --quiet 2>/dev/null; then
      echo "git: dirty tree — skipping sync"
    else
      if git pull --ff-only --quiet 2>/dev/null; then
        echo "git: synced ($(git rev-parse --abbrev-ref HEAD))"
      else
        echo "git: sync skipped"
      fi
    fi
  else
    echo "git: not a repository"
  fi

  handoff="$root/HANDOFF.md"
  if [ -f "$handoff" ]; then
    echo "--- HANDOFF ($handoff) ---"
    head -40 "$handoff"
  fi

  tm="$root/.claude/TOOLS.md"
  if [ -f "$tm" ]; then
    echo "--- TOOLS ---"
    head -20 "$tm"
  fi

  testrunner="$root/.claude/hooks/tests/run-tests.sh"
  if [ -x "$testrunner" ] && [ -z "${CLAUDE_HOOK_TESTING:-}" ]; then
    out=$("$testrunner" 2>&1)
    rc=$?
    if [ "$rc" -ne 0 ]; then
      echo "--- TESTS FAILED (exit $rc) ---"
      echo "$out"
    fi
  fi

  logs="$root/.claude/logs"
  if [ -d "$logs" ]; then
    echo "--- recent session logs ---"
    ls -t "$logs" 2>/dev/null | head -3
  fi
}
exit 0
