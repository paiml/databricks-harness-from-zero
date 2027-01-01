#!/bin/sh
# The CI-only checks can fail: json-check, contract-shapes and comply each run on a copy of the repo, first as it is,
# then with a fault planted. The command is the one the workflow runs. Needs pv, jq and pmat. Run from the repo root.
set -u
fail=0
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }
for t in jq pv pmat; do command -v "$t" > /dev/null || { echo "FAIL: $t is not installed"; exit 1; }; done
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
trap 'exit 1' INT TERM
tree=$tmp/tree
# A clone with its own index, the files as they are here, and the two things the checks read from the git setup.
git clone -q . "$tree" && git ls-files -z | tar --null -T - -cf - | tar -xf - -C "$tree" \
  && git -C "$tree" update-ref refs/remotes/origin/main "$(git rev-parse origin/main)" \
  && git -C "$tree" remote set-url origin "$(git remote get-url origin)" \
  && git -C "$tree" add -A || { echo "FAIL: could not copy the repo"; exit 1; }
# No sign-in to GitHub here, so the name of the required check is given. The real comply step reads it from GitHub.
run() { (cd "$tree" && PMAT_REQUIRED_STATUS_CHECKS=gate make "$1") > "$tmp/out" 2>&1; }
# The workflow runs each target as a step that can fail the job.
for t in json-check contract-shapes test-ci-checks comply; do
  grep -qxF "        run: make $t" .github/workflows/gate.yml || bad "gate.yml has no step that runs make $t"
done
grep -qE 'continue-on-error|\|\|' .github/workflows/gate.yml && bad "gate.yml lets a step fail without failing the job"
# With "|| true" in the recipe comply could not fail the step, nor report that. The command is not spelled out here:
# CB-2100 would take this script, which the gate runs too, for the step that runs comply.
sed -n "/^comply:/,/^$/p" Makefile | tail -n +2 | tr -d "\n" | grep -qxE "$(printf "\t")pmat comply [c]heck" || bad "the comply recipe is not the bare command"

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

passes json-check
json=.claude/settings.json
planted json-check "$json is not one" "a comma after the last value" "$json" '$s/}$/,}/'
planted json-check "$json is not one" "an empty file" "$json" d
planted json-check "$json is not one" "two documents in one file" "$json" '$a {}'
planted json-check "$json is not one" "NaN for a number" "$json" '1s/{/{"n": NaN,/'

passes contract-shapes
planted contract-shapes 'not in Σ entity_types' "an entity type the vocabulary does not have" contracts/lesson-demos.yaml 's/^entity: {type: json/&x/'
planted contract-shapes 'violates shape' "a contract kind the shape does not allow" contracts/harness-hook.yaml 's/^  kind: pattern/  kind: other/'
planted contract-shapes 'differs from a fresh extraction' "contracts.nt edited by hand" contracts/contracts.nt '$a # edited'

# comply also reads the repo's settings on GitHub, which this test cannot, so look at one check by name.
run comply
for c in CB-1308 CB-2100; do grep -q "✓ $c: " "$tmp/out" || bad "comply does not pass $c on the repo as it is"; done
planted comply '✗ CB-1308: ' "a contract with no falsification test" contracts/harness-hook.yaml '/^falsification_tests:/,$d'
planted comply '✗ CB-2100: ' "a gate that no longer runs comply" .github/workflows/gate.yml 's/run: make comply/run: make fmt/'

if [ "$fail" -ne 0 ]; then echo "ci checks: $fail failure(s)"; exit 1; fi
echo "ci checks: every planted fault is refused"
