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
grep -rlE "comply ([c]heck|[s]tatus)" scripts tests && bad "a script names the comply command, so CB-2100 could pass without the step"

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

# Two checks are off, each with its reason in .pmat.yaml. A third needs a change here too.
off=$(grep -B1 "enabled: false" .pmat.yaml | sed -n "s|^ *\(cb-[0-9]*\):$|\1|p" | sort | tr "\n" " ")
[ "$off" = "cb-1700 cb-1701 " ] && [ "$(grep -c "enabled:" .pmat.yaml)" -eq 2 ] || bad ".pmat.yaml switches off [$off], expected cb-1700 and cb-1701"

passes comply
planted comply '✗ CB-1308: ' "a contract with no falsification test" contracts/harness-hook.yaml '/^falsification_tests:/,$d'
planted comply '✗ CB-2100: ' "a gate without the comply step" .github/workflows/gate.yml '/- name: pmat [c]omply/,$d'

if [ "$fail" -ne 0 ]; then echo "ci checks: $fail failure(s)"; exit 1; fi
echo "ci checks: every planted fault is refused"
