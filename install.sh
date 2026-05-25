#!/usr/bin/env bash
# Bootstrap claude-mechanical-hooks into the current project directory.
# Idempotent: re-running refreshes hooks and re-merges settings.
set -eu

REPO_USER="tsell89"
REPO_NAME="claude-mechanical-hooks"
BRANCH="main"
RAW="https://raw.githubusercontent.com/${REPO_USER}/${REPO_NAME}/${BRANCH}"

TARGET="$(pwd)"
echo "Installing into: $TARGET"

mkdir -p .claude/hooks/lib .claude/hooks/tests

fetch() {
  local rel="$1"
  echo "  fetch $rel"
  curl -fsSL "$RAW/$rel" -o "$rel"
}

# Top-level hook scripts come from MANIFEST.txt
fetch MANIFEST.txt
while IFS= read -r line; do
  [ -z "$line" ] && continue
  case "$line" in \#*) continue ;; esac
  mkdir -p "$(dirname "$line")"
  fetch "$line"
  chmod +x "$line"
done < MANIFEST.txt

fetch .claude/hooks/lib/common.sh
fetch .claude/hooks/tests/run-tests.sh
chmod +x .claude/hooks/tests/run-tests.sh

# Pull settings template to a temp file, then merge into local settings.
TMPL="$(mktemp -t claude-hooks-tmpl.XXXXXX)"
curl -fsSL "$RAW/.claude/settings.template.json" -o "$TMPL"

SETTINGS=".claude/settings.local.json"
EXISTING=""
[ -f "$SETTINGS" ] && EXISTING="$SETTINGS"

EXISTING_PATH="$EXISTING" TMPL_PATH="$TMPL" OUT_PATH="$SETTINGS" python3 <<'PY'
import json, os
tmpl = json.load(open(os.environ["TMPL_PATH"]))
existing = {}
ep = os.environ.get("EXISTING_PATH", "")
if ep:
    try:
        existing = json.load(open(ep))
    except Exception:
        existing = {}
merged = dict(existing)
merged["hooks"] = tmpl.get("hooks", {})
if "permissions" not in merged:
    merged["permissions"] = {"allow": []}
with open(os.environ["OUT_PATH"], "w") as f:
    json.dump(merged, f, indent=2)
    f.write("\n")
PY

rm -f "$TMPL"

# Ensure .gitignore excludes the merged local settings.
touch .gitignore
if ! grep -qxF ".claude/settings.local.json" .gitignore; then
  printf '\n.claude/settings.local.json\n' >> .gitignore
fi

echo
echo "Running test suite..."
bash .claude/hooks/tests/run-tests.sh
