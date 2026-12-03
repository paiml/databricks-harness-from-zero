#!/bin/sh
# Proves dev-worktree creates a worktree and branch, and dev-worktree-clean removes both.
set -eu
export CLAUDE_BIN=/bin/true
name="probe$$"
trap 'make -s dev-worktree-clean NAME="$name" > /dev/null 2>&1 || true' EXIT

make -s dev-worktree NAME="$name" > /dev/null
git worktree list | grep -q "databricks-claude-$name" || { echo "worktree: not listed after create"; exit 1; }
[ -n "$(git branch --list "claude/$name")" ] || { echo "worktree: branch missing after create"; exit 1; }

make -s dev-worktree-clean NAME="$name" > /dev/null
if git worktree list | grep -q "$name"; then echo "worktree: still listed after clean"; exit 1; fi
[ -z "$(git branch --list "claude/$name")" ] || { echo "worktree: branch left after clean"; exit 1; }
echo "worktree OK: create, list and clean"
