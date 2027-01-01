#!/bin/sh
# Checks .claude/settings.json against a decision table: 6 sample commands, expected allow/ask/deny.
# Order of evaluation: deny first, then ask, then allow. Anything unmatched is ask. One line per check.
set -eu
settings=.claude/settings.json
fail=0; ok=0
command -v node > /dev/null || { echo "FAIL: settings.json was not checked: node is not installed"; exit 1; }
sh scripts/json_check.sh "$settings" > /dev/null || { echo "FAIL: settings.json is not one valid JSON document"; exit 1; }
echo "ok    settings.json is one valid JSON document"

# rules LIST: the Bash rules of a list, one a line, each space written as ? so that the shell does not split a rule.
rules() { jq -r ".permissions.$1[]" "$settings" | sed 's/^Bash(//; s/)$//' | tr ' ' '?'; }

# decide COMMAND: sets got to the decision, and seen to what each list said until one matched.
decide() {
  seen=
  for list in deny ask allow; do
    for p in $(rules "$list"); do
      pat=$(echo "$p" | tr '?' ' ')
      case "$1" in $pat) got=$list; seen="$seen$list: yes"; return ;; esac
    done
    seen="$seen$list: no   "
  done
  got=ask
}

# Every make allow rule must name a real Makefile target. A glob such as "make test-*" matches nothing.
targets=$(sed -n 's/^\([A-Za-z0-9_.-]*\):.*/\1/p' Makefile)
for r in $(rules allow | grep '^make?' | sed 's/^make?//'); do
  t=$(echo "$r" | tr '?' ' ')
  echo "$targets" | grep -Fxq "$t" || { echo "FAIL: allow rule 'make $t' names no Makefile target"; exit 1; }
  echo "ok    allow rule 'make $t' names a Makefile target"
done

# check COMMAND DECISION
check() {
  decide "$1"
  if [ "$got" = "$2" ]; then mark=ok; ok=$((ok + 1)); else mark=FAIL; fail=$((fail + 1)); got="$got, expected $2"; fi
  printf '%-4s  %-34s  %-31s  -> %s\n' "$mark" "$1" "$seen" "$got"
}
check "databricks bundle validate -t dev" allow
check "make test" allow
check "databricks bundle deploy -t dev" ask
check "databricks bundle destroy -t dev" ask
check "databricks bundle deploy -t prod" deny
check "rm -rf build/" deny
rows=$ok
# Not a row of the table: a command that no rule matches.
check "git push" ask

echo "permissions: $rows of 6 rows match"
[ "$fail" -eq 0 ]
