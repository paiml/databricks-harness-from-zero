#!/bin/sh
# L09: the deploy-to-dev skill's script validates then deploys to dev only, and stops on a failed check.
# One line per check. The dry run is shown as printed, with the run time as N.
set -u
unset DATABRICKS_BIN
script=scripts/deploy_dev.sh
skill=.claude/skills/deploy-dev/SKILL.md
hook=.claude/hooks/pre_tool_use_guard.sh
fail=0
ok() { echo "ok    $1"; }
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }

out=$(sh "$script" --dry-run 2>&1); rc=$?
lines=$(printf '%s\n' "$out" | grep -c .)
if [ "$rc" -eq 0 ] && [ "$lines" -eq 3 ]; then ok "the dry run exits 0 and prints 3 lines:"; else bad "dry-run exit $rc with $lines lines, expected 0 and 3:"; fi
printf '%s\n' "$out" | sed 's/^/        /; s/ seconds=[0-9]*$/ seconds=N/'
# line N TEXT: line N of the dry run starts with TEXT.
line() { printf '%s\n' "$out" | sed -n "$1p" | grep -q -- "^$2"; }
if line 1 'validate: databricks bundle validate -t dev$' && line 2 'deploy: databricks bundle deploy -t dev$'
then ok "line 1 validates dev, line 2 deploys to dev"
else bad "the dry run does not name validate -t dev, then deploy -t dev"
fi
if line 3 'receipt: target=dev exit=0 '; then ok "the receipt names the target dev and exit 0"; else bad "the dry run lacks the receipt for dev and exit 0"; fi
if printf '%s\n' "$out" | grep -qi prod; then bad "the dry run names prod"; else ok "no line names prod"; fi

if [ -f "$skill" ] && grep -q 'scripts/deploy_dev.sh' "$skill" && ! grep -q -- '-t prod' "$skill"
then ok "the deploy-dev skill names this script and has no -t prod"; else bad "$skill is missing, does not name the script or names a prod target"; fi
if grep -qE '^effort: (low|medium|high|xhigh)$' "$skill"; then ok "the deploy-dev skill sets its effort"; else bad "$skill pins no effort"; fi

# A stand-in for the databricks command: it logs each call, and fails on the one that FAIL_ON names.
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
cat > "$tmp/fake-fail" <<'STUB'
#!/bin/sh
echo "$*" >> "$LOG"
case "$*" in *${FAIL_ON:-never-matches}*) exit 1 ;; esac
exit 0
STUB
chmod +x "$tmp/fake-fail"
LOG="$tmp/log-fail" FAIL_ON=validate DATABRICKS_BIN="$tmp/fake-fail" sh "$script" > "$tmp/out-fail" 2>&1; rc=$?
if [ "$rc" -eq 1 ] && [ "$(cat "$tmp/log-fail")" = "bundle validate -t dev" ] && grep -q '^receipt: target=dev exit=1 ' "$tmp/out-fail"
then ok "stand-in CLI, validate fails: exit 1, deploy is not called, receipt: target=dev exit=1"
else bad "failed validate gave exit $rc, expected 1, no deploy, receipt exit=1"; fi
LOG="$tmp/log-ok" DATABRICKS_BIN="$tmp/fake-fail" sh "$script" > "$tmp/out-ok" 2>&1; rc=$?
if [ "$rc" -eq 0 ] && [ "$(cat "$tmp/log-ok")" = "$(printf 'bundle validate -t dev\nbundle deploy -t dev')" ]
then ok "stand-in CLI, validate passes: exit 0, validate then deploy, both for dev"
else bad "green path gave exit $rc or not validate, then deploy, for dev"; fi

# The second guard: the hook refuses the nine plain spellings that test-harness-hook.sh lists, and lets dev through.
# guard COMMAND: the exit code of the hook for a Bash call, and its message in $tmp/said. Its log is for real calls.
guard() {
  call=$(jq -cn --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}') && [ -n "$call" ] || return 1
  printf '%s' "$call" | REFUSAL_LOG=/dev/null sh "$hook" > /dev/null 2> "$tmp/said"
}
refused=0
for t in '-t prod' '--target prod' '--target=prod' '-t=prod' '-t "prod"' "-t 'prod'" '--target "prod"' "--target='prod'" '-tprod'; do
  guard "databricks bundle deploy $t"; rc=$?
  # Exit 2 alone can also be a missing hook or a missing tool.
  if [ "$rc" -eq 2 ] && grep -qxF 'refused: deploy to prod' "$tmp/said"; then refused=$((refused + 1))
  else echo "      not refused as a deploy to prod: databricks bundle deploy $t"; fi
done
if [ "$refused" -eq 9 ]; then ok "the hook refuses 9 of 9 spellings of bundle deploy -t prod"; else bad "the hook refuses $refused of 9 spellings of bundle deploy -t prod"; fi
if guard 'databricks bundle deploy -t dev'; then ok "the hook allows bundle deploy -t dev"; else bad "the hook does not allow bundle deploy -t dev"; fi
[ "$fail" -eq 0 ] || exit 1
echo "deploy-dev OK: dry-run prints validate, deploy dev and receipt; a failed check stops before deploy"
