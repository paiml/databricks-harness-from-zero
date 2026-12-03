#!/bin/sh
# Checks .claude/settings.json against a decision table: 6 sample commands, expected allow/ask/deny.
# Order of evaluation: deny first, then ask, then allow. Anything unmatched is ask.
set -eu
settings=.claude/settings.json
jq -e . "$settings" > /dev/null || { echo "permissions: settings.json is not valid JSON" >&2; exit 1; }

decide() {
  cmd=$1
  for p in $(jq -r '.permissions.deny[]' "$settings" | sed 's/^Bash(//; s/)$//' | tr ' ' '?'); do
    pat=$(echo "$p" | tr '?' ' ')
    case "$cmd" in $pat) echo deny; return ;; esac
  done
  for p in $(jq -r '.permissions.ask[]' "$settings" | sed 's/^Bash(//; s/)$//' | tr ' ' '?'); do
    pat=$(echo "$p" | tr '?' ' ')
    case "$cmd" in $pat) echo ask; return ;; esac
  done
  for p in $(jq -r '.permissions.allow[]' "$settings" | sed 's/^Bash(//; s/)$//' | tr ' ' '?'); do
    pat=$(echo "$p" | tr '?' ' ')
    case "$cmd" in $pat) echo allow; return ;; esac
  done
  echo ask
}

# Every make allow rule must name a real Makefile target. A glob such as "make test-*" matches nothing.
targets=$(sed -n 's/^\([A-Za-z0-9_.-]*\):.*/\1/p' Makefile)
for r in $(jq -r '.permissions.allow[]' "$settings" | grep '^Bash(make ' | sed 's/^Bash(make //; s/)$//' | tr ' ' '?'); do
  t=$(echo "$r" | tr '?' ' ')
  echo "$targets" | grep -Fxq "$t" || { echo "permissions: allow rule 'make $t' names no Makefile target" >&2; exit 1; }
done

fail=0; ok=0
check() {
  got=$(decide "$1")
  if [ "$got" = "$2" ]; then ok=$((ok + 1)); else fail=$((fail + 1)); echo "FAIL: '$1' expected $2 got $got"; fi
}
check "databricks bundle validate -t dev" allow
check "make test" allow
check "databricks bundle deploy -t dev" ask
check "databricks bundle deploy -t prod" deny
check "rm -rf build/" deny
check "databricks bundle destroy -t dev" ask

echo "permissions: $ok of 6 rows match"
[ "$fail" -eq 0 ]
