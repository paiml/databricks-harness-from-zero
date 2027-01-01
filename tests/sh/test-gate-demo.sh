#!/bin/sh
# Lesson 1.1.5: runs the commands of its guide section in a copy of the repo and compares what they print with
# tests/c6/gate_expected.txt. It runs make gate, so it cannot be part of make gate: `make test-ci-checks` and a CI step run it.
# Needs the tag L01. A commit id is compared as <commit>, since git may shorten it to another length. The line in which git
# says that it prepares the worktree is left out: some versions print it with the errors.
# GATE_OUTPUT=FILE names what the first make gate of the lesson printed on this commit, with its exit code line. CI sets it,
# so that the gate runs once there. Without it the gate runs here.
#   sh tests/sh/test-gate-demo.sh --print   prints the output to store
set -u
guide=docs/c6/RUN-ON-DATABRICKS.md
expected=tests/c6/gate_expected.txt
unset MAKEFLAGS MAKELEVEL MFLAGS
git rev-parse -q --verify 'refs/tags/L01^{commit}' > /dev/null || { echo "FAIL: this clone has no tag L01: run git fetch --tags"; exit 1; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
trap 'exit 1' INT TERM
# The worktree of the demo lands next to the copy, inside $tmp.
git clone -q . "$tmp/repo" && git ls-files -z | tar --null -T - -cf - | tar -xf - -C "$tmp/repo" || { echo "FAIL: could not copy the repo"; exit 1; }
# The code block of the section, one command a line, each shown before it runs.
gate='make -s gate; echo "exit code $?"'
kept=${GATE_OUTPUT:-}
sed -n '/^### 1\.1\.5 /,/^### 1\.2/p' "$guide" | sed -n '/^```/,/^```/{/^```/!p}' > "$tmp/commands"
[ -s "$tmp/commands" ] || { echo "FAIL: section 1.1.5 of $guide has no commands"; exit 1; }
while IFS= read -r c; do
  run=$c
  if [ -n "$kept" ] && [ "$c" = "$gate" ]; then
    run='cat "$GATE_OUTPUT"'
    kept=
  fi
  printf "cat <<'SHOWN'\n\$ %s\nSHOWN\n%s\n" "$c" "$run"
done < "$tmp/commands" > "$tmp/run.sh"
{ echo "== 1.1.5"; (cd "$tmp/repo" && sh "$tmp/run.sh" < /dev/null 2> "$tmp/err"); } \
  | grep -v "^Preparing worktree" | sed -E 's/^(HEAD is now at )[0-9a-f]{7,40} /\1<commit> /' > "$tmp/printed"
if [ "${1:-}" = --print ]; then
  cat "$tmp/printed"
  exit 0
fi
if ! diff "$expected" "$tmp/printed"; then
  cat "$tmp/err"
  echo "FAIL: demo 1.1.5 differs from $expected"
  exit 1
fi
# A stored red run would be compared too, so both must be green, with five checks and four.
[ "$(grep -cxF 'exit code 0' "$expected")" -eq 2 ] || { echo "FAIL: $expected does not hold two green runs"; exit 1; }
[ "$(sed -n 's/^gate: *//p' "$expected" | awk '{ print NF }' | tr '\n' ' ')" = "5 4 " ] || { echo "FAIL: $expected does not show five checks, then four"; exit 1; }
echo "gate demo OK: make gate prints the stored output here (5 checks) and at tag L01 (4 checks)"
