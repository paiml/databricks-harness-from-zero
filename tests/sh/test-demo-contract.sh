#!/bin/sh
# contracts/lesson-demos.yaml names each of the 16 lesson demos once, and everything it names exists.
# The same checks then run on planted bad copies, and each copy must be refused. Run from the repo root.
set -u
fail=0
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }
contract=contracts/lesson-demos.yaml
guide=docs/c6/RUN-ON-DATABRICKS.md
printed=tests/c6/terminal_expected.txt
lessons="1.1.3 1.1.5 1.2.3 1.2.4 1.2.5 1.3.3 1.3.4 1.3.5 2.1.3 2.1.5 2.2.3 2.2.4 3.1.4 3.1.5 3.2.3 3.2.5"
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT

# One line per demo: lesson|guide|file|test|evidence|not_checked
demos() {
  awk '
    function out() { if (v["lesson"] != "") print v["lesson"] "|" v["guide"] "|" v["file"] "|" v["test"] "|" v["evidence"] "|" v["not_checked"]; split("", v) }
    /^demos:/ { on = 1; next }
    /^[^ #-]/ { if (on) out(); on = 0 }
    on && /^ *- / { out() }
    on { line = $0; sub(/^ *(- )?/, "", line); key = line; sub(/:.*/, "", key); sub(/^[^:]*: */, "", line); gsub(/^\047|\047$/, "", line); v[key] = line }
    END { if (on) out() }' "$1"
}

# Prints one line per problem in contract $1 read with guide $2. No output means no problem.
problems() {
  demos "$1" > "$tmp/demos"
# FALSIFY-DEMO-001
  for l in $lessons; do
    n=$(cut -d'|' -f1 "$tmp/demos" | grep -cxF "$l")
    [ "$n" -eq 1 ] || echo "demo $l is listed $n times, expected once"
  done
  n=$(grep -c . "$tmp/demos")
  [ "$n" -eq 16 ] || echo "$n demos listed, expected 16"
  while IFS='|' read -r l section file test evidence unchecked; do
# FALSIFY-DEMO-002
    case $section in "$l "*) ;; *) echo "$l: guide section [$section] is for another demo" ;; esac
    grep -qxF "### $section" "$2" || echo "$l: no guide section [$section]"
    [ -f "$file" ] || echo "$l: no file [$file]"
    [ -f "$test" ] || echo "$l: no test [$test]"
# FALSIFY-DEMO-003
    in_printed=no; grep -qxF "== $l" "$printed" && in_printed=yes
    case $evidence in
      terminal-output-compared)
        [ "$in_printed" = yes ] || echo "$l: $printed does not hold its output"
        grep -q "^$l|" "$test" || echo "$l: $test does not run its command" ;;
      sql-checked-in-duckdb)
        grep -qF "$file" "$test" || echo "$l: $test does not run $file" ;;
      page-steps-not-run|terminal-output-not-compared) ;;
      *) echo "$l: unknown evidence [$evidence]" ;;
    esac
    if [ "$evidence" != terminal-output-compared ]; then
      [ "$in_printed" = no ] || echo "$l: $printed holds its output, but the evidence says otherwise"
      [ -n "$unchecked" ] || echo "$l: not_checked is empty"
    fi
  done < "$tmp/demos"
# FALSIFY-DEMO-004
  grep -qx 'run_on_databricks: false' "$1" || echo "the contract does not say run_on_databricks: false"
  grep -qF '**Not run on Databricks yet.**' "$2" || echo "the guide does not say it was not run on Databricks"
}

[ -f "$contract" ] || { echo "FAIL: $contract is missing"; exit 1; }
problems "$contract" "$guide" > "$tmp/found"
while read -r p; do bad "$p"; done < "$tmp/found"

# Demo 1.1.5 shows five checks. Its second half, tag L01 with four, needs the tag, which a CI checkout does not have.
n=$(sed -n 's/^gate: *//p' Makefile | wc -w)
[ "$n" -eq 5 ] || bad "1.1.5: make gate has $n checks, the guide says five"

# plant WHAT FILE SED-SCRIPT: the edit must change FILE, and the checks must then print WHAT.
plant() {
  cp "$contract" "$tmp/contract"; cp "$guide" "$tmp/guide"
  sed "$3" "$tmp/$2" > "$tmp/edited"
  cmp -s "$tmp/$2" "$tmp/edited" && bad "planting [$1] changed nothing"
  cp "$tmp/edited" "$tmp/$2"
  problems "$tmp/contract" "$tmp/guide" | grep -qF "$1" || bad "planted fault not refused: $1"
}
plant 'demo 2.1.3 is listed 0 times' contract "/^  - lesson: '2.1.3'/,/^    not_checked:/d"
plant 'demo 1.1.3 is listed 2 times' contract "s/^  - lesson: '1.1.5'/  - lesson: '1.1.3'/"
plant '17 demos listed' contract "s/^demos:/&\\n  - lesson: '9.9.9'/"
plant 'no file [notebooks/gone.sql]' contract 's|^    file: notebooks/c6_grants.sql|    file: notebooks/gone.sql|'
plant 'no test [tests/sh/gone.sh]' contract '1,/^    test: /s|^    test: .*|    test: tests/sh/gone.sh|'
plant 'no guide section [1.2.5 Read before you write]' guide 's/^### 1.2.5 .*/### 1.2.5 Renamed/'
plant 'is for another demo' contract 's/^    guide: 1.2.4 .*/    guide: 1.3.4 One stage, one test/'
plant '1.1.3: tests/c6/terminal_expected.txt does not hold its output' contract '1,/^    evidence: /s/^    evidence: .*/    evidence: terminal-output-compared/'
plant 'the evidence says otherwise' contract 's/^    evidence: terminal-output-compared/    evidence: page-steps-not-run/'
plant 'unknown evidence [passed]' contract 's/^    evidence: page-steps-not-run/    evidence: passed/'
plant 'not_checked is empty' contract 's/^    not_checked: .*/  not_checked:/'
plant 'the contract does not say' contract 's/^run_on_databricks: false/run_on_databricks: true/'
plant 'the guide does not say' guide 's/Not run on Databricks yet/Run on Databricks/'

[ "$fail" -eq 0 ] || { echo "demo contract: $fail failure(s)"; exit 1; }
echo "demo contract OK: 16 demos, each once, with a file, a guide section, a test and its evidence; 13 planted faults refused"
