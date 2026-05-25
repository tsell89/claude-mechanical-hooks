#!/usr/bin/env bash
# Shared helpers for project-local hooks.

project_root() {
  if [ -n "${CLAUDE_PROJECT_DIR:-}" ]; then
    echo "$CLAUDE_PROJECT_DIR"
    return
  fi
  local r
  r=$(git rev-parse --show-toplevel 2>/dev/null)
  if [ -n "$r" ]; then echo "$r"; return; fi
  pwd
}

breadcrumb_file() {
  local sid="${1:-default}"
  local dir="${TMPDIR:-/tmp}"
  echo "${dir%/}/claude-hooks-breadcrumb-${sid}.log"
}

# Read the last assistant text message from a Claude Code transcript JSONL.
read_last_assistant_text() {
  local transcript="$1"
  [ -f "$transcript" ] || { echo ""; return; }
  python3 - "$transcript" <<'PY'
import json, sys
path = sys.argv[1]
last = ""
try:
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                rec = json.loads(line)
            except Exception:
                continue
            if rec.get("type") != "assistant":
                continue
            msg = rec.get("message", {})
            content = msg.get("content", [])
            texts = []
            if isinstance(content, list):
                for c in content:
                    if isinstance(c, dict) and c.get("type") == "text":
                        texts.append(c.get("text", ""))
            elif isinstance(content, str):
                texts.append(content)
            if texts:
                last = "\n".join(texts)
    print(last)
except Exception:
    print("")
PY
}

json_get() {
  # json_get <key-path-dot-notation>  reads JSON from stdin
  python3 - "$1" <<'PY'
import json, sys
key = sys.argv[1]
try:
    d = json.load(sys.stdin)
except Exception:
    print("")
    sys.exit(0)
cur = d
for k in key.split("."):
    if isinstance(cur, dict) and k in cur:
        cur = cur[k]
    else:
        cur = ""
        break
if cur is None:
    cur = ""
print(cur if isinstance(cur, str) else json.dumps(cur))
PY
}
