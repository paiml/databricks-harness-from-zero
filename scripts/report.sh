#!/bin/sh
# L11 report: counts hook refusals per rule from the refusal log, and reverts from git history.
# Prints counts only. It never prints a command, so no secret from a refused call leaves the log.
set -eu
log=${REFUSAL_LOG:-.claude/refusals.log}
total=0
if [ -f "$log" ]; then total=$(wc -l < "$log" | tr -d ' '); fi
echo "refusals: $total"
if [ -f "$log" ]; then
  cut -f2 "$log" | sort | uniq -c | awk '{ printf "rule %s: %s\n", $2, $1 }'
fi
reverts=$(git log --oneline 2>/dev/null | grep -ci 'revert' || true)
echo "reverts: $reverts"
