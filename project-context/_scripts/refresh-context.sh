#!/usr/bin/env bash
# Weekly project-context refresh.
# Usage: refresh-context.sh /abs/path/to/repo [/abs/path/to/another-repo ...]
# Context is written to ~/.claude/project-context/<project-name>/ (never inside the repo).
set -uo pipefail

export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
CTX_ROOT="$HOME/.claude/project-context"
LOG_DIR="$CTX_ROOT/_logs"
mkdir -p "$LOG_DIR"

PROMPT='Run the project-context-builder skill in Refresh mode (or Initial Build mode if no context exists yet) for this repository. Store all knowledge under ~/.claude/project-context/<project-name>/ only. Use newly fetched Git history since the last refreshed commit. Preserve explicit preferences and existing knowledge. This is an unattended run: do not ask questions, record them in open-questions.md. Do not modify application source code, do not change branches or the working tree, and do not commit or push.'

for REPO in "$@"; do
  NAME=$(basename "$REPO")
  LOG="$LOG_DIR/${NAME}-$(date +%Y-%m-%d).log"
  {
    echo "=== $(date '+%Y-%m-%d %H:%M:%S') refresh: $REPO ==="
    if ! cd "$REPO"; then echo "ERROR: cannot cd to $REPO"; continue; fi
    git fetch --all --prune || echo "WARN: git fetch failed (remote unreachable?) - continuing with local history"
    claude -p "$PROMPT" \
      --add-dir "$CTX_ROOT" \
      --permission-mode acceptEdits \
      --allowedTools "Read" "Grep" "Glob" "Edit" "Write" \
        "Bash(git log:*)" "Bash(git show:*)" "Bash(git diff:*)" "Bash(git blame:*)" \
        "Bash(git rev-parse:*)" "Bash(git remote:*)" "Bash(git branch:*)" "Bash(git fetch:*)" \
        "Bash(git cat-file:*)" "Bash(git shortlog:*)" "Bash(git ls-files:*)" "Bash(git tag:*)" \
        "Bash(gh issue:*)" "Bash(gh pr:*)" "Bash(gh api:*)" \
        "Bash(glab issue:*)" "Bash(glab mr:*)" "Bash(glab api:*)" \
        "Bash(ls:*)" "Bash(find:*)" "Bash(wc:*)" "Bash(date:*)"
    echo "=== exit: $? ==="
  } >> "$LOG" 2>&1
done
