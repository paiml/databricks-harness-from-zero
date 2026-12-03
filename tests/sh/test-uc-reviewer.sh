#!/bin/sh
# L10: the UC schema reviewer is read-only (no Bash, Write or Edit) and the sample diff holds one unsafe change.
set -u
agent=.claude/agents/uc-reviewer.md
diff=fixtures/uc-schema-diff.sql
fail=0
if [ ! -f "$agent" ]; then
  echo "FAIL: $agent is missing"; exit 1
fi
tools=$(sed -n 's/^tools: *//p' "$agent")
if [ -z "$tools" ]; then fail=$((fail + 1)); echo "FAIL: $agent has no tools line"; fi
for t in Bash Write Edit; do
  if printf '%s' "$tools" | grep -qw "$t"; then fail=$((fail + 1)); echo "FAIL: reviewer lists $t"; fi
done
for t in Read Grep; do
  printf '%s' "$tools" | grep -qw "$t" || { fail=$((fail + 1)); echo "FAIL: reviewer lacks $t"; }
done
[ -f "$diff" ] || { fail=$((fail + 1)); echo "FAIL: $diff missing"; }
unsafe=$(grep -ci 'DROP COLUMN\|DROP TABLE' "$diff" 2>/dev/null || echo 0)
if [ "$unsafe" -ne 1 ]; then fail=$((fail + 1)); echo "FAIL: sample diff has $unsafe unsafe lines, expected 1"; fi
[ "$fail" -eq 0 ] || exit 1
echo "uc-reviewer OK: read-only tools, sample diff has one unsafe change"
