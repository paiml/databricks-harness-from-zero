#!/bin/sh
# Proves dev-worktree creates a worktree and branch, that work in it leaves the main tree alone, and that
# dev-worktree-clean removes both. One line per check.
set -u
export CLAUDE_BIN=/bin/true
name="probe$$"
wt="../databricks-claude-$name"
fail=0
trap 'make -s dev-worktree-clean NAME="$name" > /dev/null 2>&1 || true' EXIT
trap 'exit 1' INT TERM
# check TEXT COMMAND...: run COMMAND and print whether it held. What a failed make printed is shown too.
check() {
  text=$1; shift
  if out=$("$@" 2>&1); then echo "ok    $text"; else fail=$((fail + 1)); echo "FAIL: $text"; [ -z "$out" ] || echo "$out"; fi
}
listed() { git worktree list --porcelain | grep -q "^worktree .*/databricks-claude-$name\$"; }
branch() { [ -n "$(git branch --list "claude/$name")" ]; }
on_branch() { [ "$(git -C "$wt" branch --show-current)" = "claude/$name" ]; }
not() { ! "$@"; }
state() { git rev-parse HEAD; git status --porcelain; git diff HEAD | cksum; }
# Break one file and add one, inside the worktree.
try() { (cd "$wt" && echo broken > README.md && echo draft > draft.txt && ! git diff --quiet -- README.md); }
main_same() { [ "$(state)" = "$before" ]; }

before=$(state)
check "create: make dev-worktree exits 0" make -s dev-worktree NAME="$name"
check "create: git lists the new worktree, a folder next to this one" listed
check "create: the worktree is on a branch of its own" on_branch
check "try:    in the worktree, break README.md and add draft.txt" try
check "try:    the main tree has the same commit, status and diff as before" main_same
check "clean:  make dev-worktree-clean exits 0" make -s dev-worktree-clean NAME="$name"
check "clean:  git no longer lists the worktree" not listed
check "clean:  the folder is gone" not test -e "$wt"
check "clean:  the branch is deleted" not branch
[ "$fail" -eq 0 ] || exit 1
echo "worktree OK: create, list and clean"
