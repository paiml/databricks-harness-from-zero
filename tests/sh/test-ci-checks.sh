#!/bin/sh
# The CI-only checks can fail: json-check, contract-shapes and comply each run on a copy of the repo, first as it is,
# then with a fault planted. The command is the one the workflow runs. Needs node, pv and pmat. Run from the repo root.
set -u
fail=0
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }
for t in node pv pmat; do command -v "$t" > /dev/null || { echo "FAIL: $t is not installed"; exit 1; }; done
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
trap 'exit 1' INT TERM
tree=$tmp/tree
# A clone with its own index, the files as they are here, and the two things the checks read from the git setup.
# The blank line added to a JSON file stands for an edit that is not committed: the copy is then not HEAD, and must still pass.
git clone -q . "$tree" && git ls-files -z | tar --null -T - -cf - | tar -xf - -C "$tree" \
  && git -C "$tree" update-ref refs/remotes/origin/main "$(git rev-parse origin/main)" \
  && git -C "$tree" remote set-url origin "$(git remote get-url origin)" \
  && echo >> "$tree/.claude/settings.json" \
  && git -C "$tree" add -A || { echo "FAIL: could not copy the repo"; exit 1; }
start=$(git -C "$tree" write-tree)
# No sign-in to GitHub here, so the name of the required check is given. The real comply step reads it from GitHub.
run() { (cd "$tree" && PMAT_REQUIRED_STATUS_CHECKS=gate make "$1") > "$tmp/out" 2>&1; }
# workflow DIR: one line per way in which a new check could be missing, skipped or ignored. No step here needs a condition.
workflow() {
  w=$1/.github/workflows/gate.yml
  for t in json-check contract-shapes comply; do
    grep -qxF "        run: make $t" "$w" || echo "gate.yml has no step that runs make $t"
  done
  # These two are started without make, so that no setting of make can turn this test itself off.
  for t in test-ci-checks test-gate-demo; do
    grep -qxF "        run: sh tests/sh/$t.sh" "$w" || echo "gate.yml has no step that runs $t.sh"
  done
  grep -q "MAKEFLAGS" "$w" && echo "gate.yml tells make how to run with MAKEFLAGS, so a target could do nothing"
  # The gate step keeps its output through a pipe: without pipefail a red gate would pass.
  sed -n '/^      - name: make gate$/,/^      - /p' "$w" | sed '1d;$d' | cmp -s - "$tmp/gate-step" || echo "the gate step is not the one that stops on a red gate"
  grep -qE "continue-on-error|\|\|" "$w" && echo "gate.yml lets a step fail without failing the job"
  grep -qE "(^|[^A-Za-z0-9_-])(if|shell|defaults)[\"']? *:" "$w" && echo "gate.yml has a condition or another shell, so a step could be skipped"
  # With "|| true" in the recipe comply could not fail the step, nor report that. The command is not spelled out here:
  # CB-2100 would take this script, which the gate runs too, for the step that runs comply.
  sed -n "/^comply:/,/^$/p" "$1/Makefile" | tail -n +2 | tr -d "\n" | grep -qxE "$(printf "\t")pmat comply [c]heck" || echo "the comply recipe is not the bare command"
  (cd "$1" && grep -rlE "comply ([c]heck|[s]tatus)" scripts tests) && echo "a script names the comply command, so CB-2100 could pass without the step"
}
# settings DIR: what .pmat.yaml says, comments left out, must be this and nothing else. A spelling that pmat reads and a
# search would miss is then refused too.
settings() {
  grep -vE "^ *(#|$)" "$1/.pmat.yaml" | cmp -s - "$tmp/settings" || echo ".pmat.yaml says more or less than: CB-1701 and CB-1700 off, CB-1308 at L3"
}
cat > "$tmp/gate-step" <<'YAML'
        run: |
          set -o pipefail
          make -s gate | tee "$RUNNER_TEMP/gate.txt"
          echo "exit code 0" >> "$RUNNER_TEMP/gate.txt"
YAML
cat > "$tmp/settings" <<'YAML'
comply:
  checks:
    cb-1701:
      enabled: false
    cb-1700:
      enabled: false
  thresholds:
    min_verification_level: "L3"
YAML

# passes TARGET, and planted TARGET TEXT NAME FILE SED: with FILE edited, TARGET must fail and print TEXT.
passes() { run "$1" || bad "$1 fails on the repo as it is: $(tail -n 3 "$tmp/out")"; }
planted() {
  cp "$tree/$4" "$tmp/save"
  sed -i "$5" "$tree/$4"
  cmp -s "$tree/$4" "$tmp/save" && bad "$3: the fault was not planted"
  if run "$1"; then bad "$1 passes with a fault: $3"
  elif ! grep -qF "$2" "$tmp/out"; then bad "$1 fails for another reason than: $3"
  else echo "$1 refuses: $3"; fi
  cp "$tmp/save" "$tree/$4"
}

# refused FUNCTION TEXT NAME FILE SED: with FILE edited, FUNCTION must print TEXT.
refused() {
  cp "$tree/$4" "$tmp/save"
  sed -i "$5" "$tree/$4"
  cmp -s "$tree/$4" "$tmp/save" && bad "$3: the fault was not planted"
  if "$1" "$tree" | grep -qF "$2"; then echo "$1 refuses: $3"; else bad "$1 misses: $3"; fi
  cp "$tmp/save" "$tree/$4"
}
for f in workflow settings; do out=$("$f" .); [ -z "$out" ] || bad "$out"; done
yml=.github/workflows/gate.yml
refused workflow "could be skipped" "if: false on a step" "$yml" "s/^\( *\)run: make json-check$/\1if: false\n&/"
refused workflow "could be skipped" "if: false on the job" "$yml" "s/^    runs-on:/    if: false\n&/"
refused workflow "could be skipped" "a quoted \"if\" : false on a step" "$yml" "s/^\( *\)run: make comply$/\1\"if\" : false\n&/"
refused workflow "without failing the job" "continue-on-error on a step" "$yml" "s/^\( *\)run: make comply$/\1continue-on-error: true\n&/"
refused workflow "stops on a red gate" "a gate step without pipefail" "$yml" "/set -o pipefail/d"
refused workflow "stops on a red gate" "a gate step that runs true" "$yml" "s/make -s gate/true/"
refused workflow "tells make" "MAKEFLAGS: -n, with which make runs nothing" "$yml" "s/^permissions:/env:\n  MAKEFLAGS: -n\n&/"
refused workflow "no step that runs test-ci-checks.sh" "this test started by make" "$yml" "s|run: sh tests/sh/test-ci-checks.sh|run: make test-ci-checks|"
refused workflow "no step that runs test-gate-demo.sh" "no step for lesson 1.1.5" "$yml" "/run: sh tests.sh.test-gate-demo.sh/d"
# Lesson 1.1.5 with a kept gate output: the stored one passes, and each wrong one fails.
sed -n '/^\$ make -s gate/,/^exit code/p' tests/c6/gate_expected.txt | sed '1d;/^exit code/q' > "$tmp/kept"
demo() { GATE_OUTPUT=$tmp/kept-now sh tests/sh/test-gate-demo.sh > "$tmp/out" 2>&1; }
# kept NAME SED: with the kept output edited, the lesson test must fail.
kept() {
  sed "$2" "$tmp/kept" > "$tmp/kept-now"
  cmp -s "$tmp/kept" "$tmp/kept-now" && bad "$1: the fault was not planted"
  if demo; then bad "the 1.1.5 test passes with $1"; elif grep -q '^FAIL: demo 1.1.5 differs' "$tmp/out"; then echo "the 1.1.5 test refuses: $1"; else bad "the 1.1.5 test fails for another reason than $1"; fi
}
cp "$tmp/kept" "$tmp/kept-now"; demo || bad "the 1.1.5 test fails with the stored gate output: $(tail -n 3 "$tmp/out")"
kept "a kept gate output with a line less" '/^lint OK$/d'
kept "a kept gate output with another exit code" 's/^exit code 0$/exit code 2/'
kept "a kept gate output with no exit code" '$d'
kept "an empty gate output" 'd'
refused settings "more or less" "a third check with \"enabled\": false" .pmat.yaml "s/^  thresholds:/    cb-400:\n      \"enabled\": false\n&/"
refused settings "more or less" "a third check with enabled : false" .pmat.yaml "s/^  thresholds:/    cb-400:\n      enabled : false\n&/"
refused settings "more or less" "a third check with {enabled: no}" .pmat.yaml "s/^  thresholds:/    cb-400: {enabled: no}\n&/"
refused settings "more or less" "CB-1308 at L1" .pmat.yaml "s/L3/L1/"

# json NAME FILE BYTES: with a tracked FILE of these printf BYTES, json-check must fail and name the file.
json() {
  printf "$3" > "$tree/$2"; git -C "$tree" add -A
  if run json-check; then bad "json-check passes with a fault: $1"
  elif ! grep -qF "json: $2: " "$tmp/out"; then bad "json-check fails for another reason than: $1"
  else echo "json-check refuses: $1"; fi
  rm -f "$tree/$2"; git -C "$tree" add -A
}
passes json-check
json "a comma after the last value" x.json '{"a": 1,}'
json "an empty file" x.json ''
json "two documents in one file" x.json '{} {}'
for n in NaN Infinity -Infinity inf +1 01 .5 1.; do json "$n for a number" x.json "{\"a\": $n}"; done
json "a byte that is not UTF-8" x.json '{"a": "\377"}'
json "a byte order mark" x.json '\357\273\277{}'
json "a fault in a file named -h.json" -h.json '{'
json "a fault in a file named -V.json" -V.json '{'
json "a fault in a file with a space in its name" 'a b.json' '{'
echo "{" > "$tree/broken.txt"
for to in nowhere broken.txt; do
  ln -s "$to" "$tree/link.json"; git -C "$tree" add -A
  if run json-check; then bad "json-check passes with a link to $to"; else echo "json-check refuses: a link to $to"; fi
  rm "$tree/link.json"
done
rm "$tree/broken.txt"
# Good files with hard names pass, and each is read.
printf '{}' > "$tree/-h.json"; printf '[1.5e3, "é"]' > "$tree/a b.json"; printf 0 > "$tree/$(printf 'a\nb').json"; git -C "$tree" add -A
passes json-check
[ "$(grep -c 'json OK: ' "$tmp/out")" -eq "$(($(git ls-files '*.json' | wc -l) + 3))" ] || bad "json-check does not read every file with a hard name"
# Nothing to check, or nothing to check it with, is not a pass.
git -C "$tree" rm -q --cached -- ':(icase)*.json'
if run json-check || ! grep -q 'no tracked JSON' "$tmp/out"; then bad "json-check passes with no tracked JSON file"; else echo "json-check refuses: no tracked JSON file"; fi
git -C "$tree" clean -fdq && git -C "$tree" read-tree --reset -u "$start"
git -C "$tree" diff --quiet HEAD -- .claude/settings.json && bad "putting the JSON files back lost an edit that is not committed"
mkdir "$tmp/bin"; for t in sh git mktemp rm; do ln -s "$(command -v "$t")" "$tmp/bin/$t"; done
if (cd "$tree" && PATH="$tmp/bin" sh scripts/json_check.sh) > "$tmp/out" 2>&1 || ! grep -q 'node is not installed' "$tmp/out"
then bad "json-check does not say that node is missing"; else echo "json-check refuses: a machine without node"; fi

passes contract-shapes
planted contract-shapes 'not in Σ entity_types' "an entity type the vocabulary does not have" contracts/lesson-demos.yaml 's/^entity: {type: json/&x/'
planted contract-shapes 'violates shape' "a contract kind the shape does not allow" contracts/harness-hook.yaml 's/^  kind: pattern/  kind: other/'
planted contract-shapes 'differs from a fresh extraction' "contracts.nt edited by hand" contracts/contracts.nt '$a # edited'

passes comply
planted comply '✗ CB-1308: ' "a contract with no falsification test" contracts/harness-hook.yaml '/^falsification_tests:/,$d'
planted comply '✗ CB-2100: ' "a gate without the comply step" .github/workflows/gate.yml '/- name: pmat [c]omply/,$d'

if [ "$fail" -ne 0 ]; then echo "ci checks: $fail failure(s)"; exit 1; fi
echo "ci checks: every planted fault is refused"
