#!/bin/sh
# Lint: no tab characters and no trailing whitespace in R, SQL and shell sources.
set -eu
tab=$(printf '\t')
bad=$( { grep -rl "$tab" src tests scripts 2>/dev/null || true; grep -rlE ' +$' src tests scripts 2>/dev/null || true; } | sort -u)
if [ -n "$bad" ]; then
  echo "lint: tabs or trailing whitespace in:" >&2
  echo "$bad" >&2
  exit 1
fi
echo "lint OK"
