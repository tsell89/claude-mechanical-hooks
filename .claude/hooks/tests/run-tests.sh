#!/usr/bin/env bash
# Test harness for project-local hooks.
# Each test runs a hook with a stdin fixture and asserts an exit code.
# Note: builds JSON in variables (not nested $(...)) to dodge bash 3.2 quoting bugs.
set -u
export CLAUDE_HOOK_TESTING=1
HOOKS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

assert_exit() {
  local name="$1" expected="$2" actual="$3"
  if [ "$actual" = "$expected" ]; then
    PASS=$((PASS+1))
    printf 'ok    %s\n' "$name"
  else
    FAIL=$((FAIL+1))
    printf 'FAIL  %s (expected exit %s, got %s)\n' "$name" "$expected" "$actual"
  fi
}

run() {
  local script="$1" stdin="$2"
  printf '%s' "$stdin" | "$script" >/dev/null 2>&1
  echo $?
}

mkfake_transcript() {
  local out="$1" txt="$2"
  python3 -c '
import json, sys
print(json.dumps({"type":"assistant","message":{"content":[{"type":"text","text":sys.argv[1]}]}}))
' "$txt" > "$out"
}

# Build a bash-tool JSON payload for PreToolUse fixtures.
bash_in() {
  TEXT="$1" python3 -c '
import json, os
print(json.dumps({"tool_name":"Bash","tool_input":{"command":os.environ["TEXT"]}}))
'
}

stop_in() {
  # transcript_path, session_id -> JSON
  TR="$1" SID="${2:-default}" python3 -c '
import json, os
print(json.dumps({"transcript_path":os.environ["TR"],"session_id":os.environ["SID"]}))
'
}

# ---- block-destructive.sh ----
S="$HOOKS_DIR/block-destructive.sh"
I=$(bash_in "rm -rf /");                            R=$(run "$S" "$I"); assert_exit "block-destructive: rm -rf /"          2 "$R"
I=$(bash_in "rm -rf ~");                            R=$(run "$S" "$I"); assert_exit "block-destructive: rm -rf ~"          2 "$R"
I=$(bash_in "rm -rf /tmp/foo");                     R=$(run "$S" "$I"); assert_exit "block-destructive: allow scoped rm"   0 "$R"
I=$(bash_in "tccutil reset All");                   R=$(run "$S" "$I"); assert_exit "block-destructive: tccutil reset All" 2 "$R"
I=$(bash_in "tccutil reset Accessibility");         R=$(run "$S" "$I"); assert_exit "block-destructive: tccutil reset Accessibility (no bundle)" 2 "$R"
I=$(bash_in "tccutil reset Accessibility com.foo.bar"); R=$(run "$S" "$I"); assert_exit "block-destructive: allow tccutil with bundle" 0 "$R"
I=$(bash_in "git push --force origin main");        R=$(run "$S" "$I"); assert_exit "block-destructive: git push --force"  2 "$R"
I=$(bash_in "git push -f");                         R=$(run "$S" "$I"); assert_exit "block-destructive: git push -f"       2 "$R"
I=$(bash_in "git reset --hard HEAD~3");             R=$(run "$S" "$I"); assert_exit "block-destructive: git reset --hard"  2 "$R"
I=$(bash_in "git checkout .");                      R=$(run "$S" "$I"); assert_exit "block-destructive: git checkout ."    2 "$R"
I=$(bash_in "chmod -R 777 /usr/local");             R=$(run "$S" "$I"); assert_exit "block-destructive: chmod -R 777"      2 "$R"
I=$(bash_in "mkfs.ext4 /dev/sda1");                 R=$(run "$S" "$I"); assert_exit "block-destructive: mkfs.ext4"         2 "$R"
I=$(bash_in "dd if=/dev/zero of=/dev/sda");         R=$(run "$S" "$I"); assert_exit "block-destructive: dd if=/dev/zero"   2 "$R"
I=$(bash_in "ls -la");                              R=$(run "$S" "$I"); assert_exit "block-destructive: allow ls"          0 "$R"
I='{"tool_name":"Read","tool_input":{}}';           R=$(run "$S" "$I"); assert_exit "block-destructive: skip non-Bash"     0 "$R"

# ---- log-tool-use.sh ----
LTU="$HOOKS_DIR/log-tool-use.sh"
TEST_SID="test-session-$$"
TMPDIR="${TMPDIR:-/tmp}"
I=$(SID="$TEST_SID" python3 -c 'import json,os;print(json.dumps({"session_id":os.environ["SID"],"tool_name":"Read"}))')
printf '%s' "$I" | "$LTU" >/dev/null 2>&1
bc="${TMPDIR%/}/claude-hooks-breadcrumb-${TEST_SID}.log"
if grep -q $'\tRead$' "$bc" 2>/dev/null; then
  PASS=$((PASS+1)); echo "ok    log-tool-use: breadcrumb written"
else
  FAIL=$((FAIL+1)); echo "FAIL  log-tool-use: breadcrumb missing"
fi

# ---- check-claims.sh ----
CC="$HOOKS_DIR/check-claims.sh"
TR="${TMPDIR%/}/cc-test-$$.jsonl"

mkfake_transcript "$TR" "I can't access that file directly."
I=$(stop_in "$TR" "$TEST_SID"); R=$(run "$CC" "$I"); assert_exit "check-claims: blocks 'I cant access'" 2 "$R"

mkfake_transcript "$TR" "Here is the answer."
I=$(stop_in "$TR" "$TEST_SID"); R=$(run "$CC" "$I"); assert_exit "check-claims: allows clean text" 0 "$R"

mkfake_transcript "$TR" "Off the top of my head, five."
I=$(stop_in "$TR" "$TEST_SID"); R=$(run "$CC" "$I"); assert_exit "check-claims: blocks 'off the top of my head'" 2 "$R"

# ---- verify-claims.sh ----
VC="$HOOKS_DIR/verify-claims.sh"
EMPTY_SID="empty-verify-$$"

mkfake_transcript "$TR" "The config is at /etc/foo/bar.conf"
I=$(stop_in "$TR" "$EMPTY_SID"); R=$(run "$VC" "$I"); assert_exit "verify-claims: blocks path claim with no breadcrumb" 2 "$R"

bc2="${TMPDIR%/}/claude-hooks-breadcrumb-${EMPTY_SID}.log"
printf '%s\t%s\n' "$(date -u +%FT%TZ)" "Read" > "$bc2"
I=$(stop_in "$TR" "$EMPTY_SID"); R=$(run "$VC" "$I"); assert_exit "verify-claims: allows path claim when Read was used" 0 "$R"

mkfake_transcript "$TR" "All done. Nothing specific to report."
NOCLAIM_SID="noclaim-$$"
I=$(stop_in "$TR" "$NOCLAIM_SID"); R=$(run "$VC" "$I"); assert_exit "verify-claims: allows when no claim" 0 "$R"

# ---- check-tool-search.sh ----
CTS="$HOOKS_DIR/check-tool-search.sh"
SID3="cts-$$"

mkfake_transcript "$TR" "I don't have a tool for that."
I=$(stop_in "$TR" "$SID3"); R=$(run "$CTS" "$I"); assert_exit "check-tool-search: blocks denial without ToolSearch" 2 "$R"

bc3="${TMPDIR%/}/claude-hooks-breadcrumb-${SID3}.log"
printf '%s\t%s\n' "$(date -u +%FT%TZ)" "ToolSearch" > "$bc3"
I=$(stop_in "$TR" "$SID3"); R=$(run "$CTS" "$I"); assert_exit "check-tool-search: allows denial after ToolSearch" 0 "$R"

# ---- check-prior-context.sh ----
CPC="$HOOKS_DIR/check-prior-context.sh"
SID4="cpc-$$"

mkfake_transcript "$TR" "As we discussed in the last session, the answer is yes."
I=$(stop_in "$TR" "$SID4"); R=$(run "$CPC" "$I"); assert_exit "check-prior-context: blocks prior-context without search" 2 "$R"

bc4="${TMPDIR%/}/claude-hooks-breadcrumb-${SID4}.log"
printf '%s\t%s\n' "$(date -u +%FT%TZ)" "Grep" > "$bc4"
I=$(stop_in "$TR" "$SID4"); R=$(run "$CPC" "$I"); assert_exit "check-prior-context: allows when Grep was used" 0 "$R"

# ---- no-homework.sh ----
NH="$HOOKS_DIR/no-homework.sh"

mkfake_transcript "$TR" "Please run npm install on your machine."
I=$(stop_in "$TR"); R=$(run "$NH" "$I"); assert_exit "no-homework: blocks 'please run'" 2 "$R"

# Real newlines and fences in the text, so the regex actually sees a fenced block.
FENCED_TEXT=$'Done. Here is the script:\n```\nplease run this\n```\n'
mkfake_transcript "$TR" "$FENCED_TEXT"
I=$(stop_in "$TR"); R=$(run "$NH" "$I"); assert_exit "no-homework: ignores text in fenced code block" 0 "$R"

# ---- uncommitted-check.sh (no git here) ----
UC="$HOOKS_DIR/uncommitted-check.sh"
R=$(run "$UC" '{}'); assert_exit "uncommitted-check: no-op outside git" 0 "$R"

# ---- auto-commit.sh ----
AC="$HOOKS_DIR/auto-commit.sh"
R=$(run "$AC" '{"tool_name":"Edit"}');  assert_exit "auto-commit: no-op outside git"     0 "$R"
R=$(run "$AC" '{"tool_name":"Read"}');  assert_exit "auto-commit: ignores non-edit tool" 0 "$R"

# ---- session-wrap.sh ----
SW="$HOOKS_DIR/session-wrap.sh"
R=$(run "$SW" '{}'); assert_exit "session-wrap: no-op outside git" 0 "$R"

# ---- session-end-push-check.sh ----
SE="$HOOKS_DIR/session-end-push-check.sh"
R=$(run "$SE" '{}'); assert_exit "session-end-push-check: no-op outside git" 0 "$R"

# ---- session-start.sh ----
SS="$HOOKS_DIR/session-start.sh"
R=$(run "$SS" '{}'); assert_exit "session-start: exits 0" 0 "$R"

echo
printf 'PASS: %d  FAIL: %d\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
