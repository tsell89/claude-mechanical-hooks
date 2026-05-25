#!/usr/bin/env bash
# PreToolUse blocking hook: refuses untargeted destructive shell commands.
set -u
input=$(cat)
tool=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('tool_name',''))" 2>/dev/null)
[ "$tool" = "Bash" ] || exit 0
cmd=$(printf '%s' "$input" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('tool_input',{}).get('command',''))" 2>/dev/null)
[ -z "$cmd" ] && exit 0

block() { echo "BLOCKED by block-destructive.sh: $1" >&2; exit 2; }

# rm -rf / or rm -rf ~ (with no further target)
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])rm[[:space:]]+(-[a-zA-Z]*r[a-zA-Z]*f|-[a-zA-Z]*f[a-zA-Z]*r|-rf|-fr)[[:space:]]+(/|~)([[:space:]]*$|[[:space:]]*[;&|])'; then
  block "untargeted 'rm -rf /' or 'rm -rf ~'"
fi

# tccutil reset All  (always block)
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])tccutil[[:space:]]+reset[[:space:]]+All\b'; then
  block "tccutil reset All wipes every privacy grant"
fi

# tccutil reset <SERVICE>  with no bundle id (one arg)
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])tccutil[[:space:]]+reset[[:space:]]+[A-Za-z][A-Za-z0-9_-]*([[:space:]]*$|[[:space:]]*[;&|])'; then
  block "tccutil reset without a bundle id resets every grant for that service"
fi

# git push --force / -f
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])git[[:space:]]+push([[:space:]]+[^;&|]*)?[[:space:]](--force\b|-f\b|--force-with-lease\b)'; then
  block "git push --force"
fi
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])git[[:space:]]+push[[:space:]]+-[a-zA-Z]*f[a-zA-Z]*\b'; then
  block "git push -f"
fi

# git reset --hard
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])git[[:space:]]+reset[[:space:]]+--hard\b'; then
  block "git reset --hard"
fi

# git checkout .
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])git[[:space:]]+checkout[[:space:]]+\.([[:space:]]*$|[[:space:]]*[;&|])'; then
  block "git checkout ."
fi

# chmod -R 777
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])chmod[[:space:]]+(-R|-r)[[:space:]]+0?777\b'; then
  block "chmod -R 777"
fi

# mkfs.*
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])mkfs(\.|[[:space:]])'; then
  block "mkfs"
fi

# dd if=
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:];&|])dd[[:space:]]+([a-zA-Z_]+=[^[:space:]]+[[:space:]]+)*if='; then
  block "dd if="
fi

exit 0
