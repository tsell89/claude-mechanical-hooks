# claude-mechanical-hooks

A portable, deterministic Claude Code hook system. Mechanical guardrails enforced
by `exit 2` instead of advisory prose — the prompt rules are only as reliable as
the hooks behind them.

## Install

From any project directory:

```bash
bash <(curl -sSL https://raw.githubusercontent.com/tsell89/claude-mechanical-hooks/main/install.sh)
```

This will:

- Create `.claude/hooks/` (with `lib/` and `tests/`)
- Fetch every hook listed in [`MANIFEST.txt`](MANIFEST.txt) plus `lib/common.sh`
  and the test harness, `chmod +x` everything
- Merge the `hooks` block from `.claude/settings.template.json` into your
  project's `.claude/settings.local.json`, preserving any existing `permissions`
- Append `.claude/settings.local.json` to `.gitignore` (if missing)
- Run the full test suite — exit non-zero on failure

Hooks auto-discover the project root through `$CLAUDE_PROJECT_DIR` and fall back
to `git rev-parse --show-toplevel`. No paths are hardcoded.

## Hooks

### `auto-commit.sh`
PostToolUse non-blocking hook: stage and commit after every Edit/Write.
Respects the project root; never stages anything outside it.

### `block-destructive.sh`
PreToolUse blocking hook: refuses untargeted destructive shell commands
(`rm -rf /`, `rm -rf ~`, `tccutil reset All`, `git push --force`,
`git reset --hard`, `git checkout .`, `chmod -R 777`, `mkfs`, `dd if=/dev/...`).
Scoped variants (`rm -rf /tmp/foo`, `tccutil reset Accessibility com.foo.bar`)
are allowed.

### `check-claims.sh`
Stop blocking hook: catches stereotyped failure phrases ("I can't access",
"off the top of my head", etc.) before they reach the user.

### `check-prior-context.sh`
Stop blocking hook: references to prior-session context ("as we discussed",
"last session") require a search tool to have fired first.

### `check-tool-search.sh`
Stop blocking hook: tool-capability denials ("I don't have a tool for that")
require a prior `ToolSearch` call.

### `log-tool-use.sh`
PreToolUse infrastructure hook: appends a breadcrumb of every tool call to
`$TMPDIR/claude-hooks-breadcrumb-<session>.log`. Other hooks read this to
verify that research happened before claims were made.

### `no-homework.sh`
Stop blocking hook: refuses responses that direct the user to do manual work
("please run X on your machine"). Fenced code blocks are stripped before
matching so legitimate copy-paste instructions pass.

### `session-end-push-check.sh`
SessionEnd non-blocking hook: pushes any unpushed commits.

### `session-start.sh`
SessionStart non-blocking hook: git sync, surface handoff notes, run tests
silently.

### `session-wrap.sh`
SessionEnd non-blocking hook: auto-generates a handoff from the last 3-5
commits unless a handoff was already touched this session.

### `uncommitted-check.sh`
Stop advisory hook (exit 1, not 2): warns when 5+ files are uncommitted.

### `verify-claims.sh`
Stop blocking hook: if a response makes a specific factual claim (paths,
ports, env vars, versions) and no research tool fired this session, block.

## macOS bash 3.2 quirks

macOS ships bash 3.2 system-wide. These hooks (and `install.sh`) target it
deliberately. Two traps to know:

1. **Literal backticks inside `$(...)` are still command substitution.**
   Even when surrounded by quotes that look protective, bash 3.2 parses
   backticks early in command-substitution contexts. Build JSON test
   fixtures in shell variables and pass them through `python3 -c`, the way
   `tests/run-tests.sh` does, rather than inlining JSON with embedded
   backticks or `$(...)`.

2. **Nested double-quoting splits differently in 3.2 than 4+.** Constructs
   like `"$(cmd "$arg")"` work in modern bash but can split on whitespace
   in 3.2. When in doubt, assign to a local and reference the variable.

3. **No `mapfile`, no `${var,,}`, no associative arrays, no `&>>`.**
   None of the hooks rely on bash 4+ features. New scripts shouldn't either.

4. **`sed -i` on macOS requires an empty extension argument: `sed -i ''`.**

## Layout

```
.claude/
  hooks/
    lib/common.sh              shared helpers (project_root, breadcrumb_file, ...)
    tests/run-tests.sh         the test harness
    *.sh                       individual hooks
  settings.template.json       hooks block, merged in at install time
install.sh                     bootstrap script
MANIFEST.txt                   top-level hook scripts to fetch
LICENSE                        MIT
```

## Running tests

```bash
bash .claude/hooks/tests/run-tests.sh
```

All hooks have stdin-fixture tests that assert their exit codes.
