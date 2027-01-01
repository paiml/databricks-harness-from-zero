#!/bin/sh
# The terminal demos print one line per check. In a copy of the repo each script runs with a fault planted: the check that
# meets it must print FAIL and the script must exit non-zero. The stored output must fit on a screen. Run from the repo root.
set -u
fail=0; planted=0
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
trap 'exit 1' INT TERM
tree=$tmp/tree
# A clone, so that the worktree test makes its branches there, with the files as they are here.
git clone -q . "$tree" && cp -R Makefile CLAUDE.md .claude contracts fixtures scripts src tests "$tree" || { echo "FAIL: could not copy the repo"; exit 1; }
# the copy is the state to return to after each fault
git -C "$tree" add -A && start=$(git -C "$tree" write-tree) || { echo "FAIL: could not record the copy"; exit 1; }

# refuses LINE FILE SED COMMAND: with FILE edited, COMMAND must exit non-zero and print a line that starts with LINE.
refuses() {
  planted=$((planted + 1))
  sed -i "$3" "$tree/$2"
  git -C "$tree" diff --quiet -- "$2" && bad "the fault for [$1] was not planted"
  if (cd "$tree" && sh -c "$4") > "$tmp/out" 2>&1; then bad "[$4] passes with a fault: $1"; fi
  awk -v l="$1" 'index($0, l) == 1 { hit = 1 } END { exit !hit }' "$tmp/out" || bad "[$4] does not show: $1"
  git -C "$tree" read-tree --reset -u "$start"
}
orders=src/orders.R
hook=.claude/hooks/pre_tool_use_guard.sh
refuses 'FAIL  databricks bundle deploy -t prod ' .claude/settings.json '/deploy -t prod/d' 'sh tests/sh/test-permissions.sh'
refuses "FAIL: allow rule 'make test-all' names no" .claude/settings.json 's/make test/make test-all/' 'sh tests/sh/test-permissions.sh'
refuses 'FAIL  git push ' .claude/settings.json 's/"Bash(make test)"/&, "Bash(git*)"/' 'sh tests/sh/test-permissions.sh'
refuses 'FAIL: total_amount sums' $orders 's/sum(orders$amount)/1 + &/' 'Rscript tests/run.R'
# The same fault again: every other expectation still runs.
refuses '9 expectation(s) passed, 1 failed' $orders 's/sum(orders$amount)/1 + &/' 'Rscript tests/run.R'
refuses 'FAIL: clean:  the branch is deleted' Makefile '/git branch -D/d' 'sh tests/sh/test-worktree.sh'
refuses 'FAIL: clean:  the folder git listed is gone' Makefile '/git worktree remove/d' 'sh tests/sh/test-worktree.sh'
refuses 'FAIL: try:    the main tree has' Makefile 's/^\tgit worktree add.*/&\n\techo changed >> README.md/' 'sh tests/sh/test-worktree.sh'
refuses 'FAIL: 0 of 9 plain spellings' .claude/hooks/pre_tool_use_guard.sh '2i exit 0' 'sh tests/sh/test-harness-hook.sh'
refuses 'FAIL: 0 of 24 calls that deploy nothing' .claude/hooks/pre_tool_use_guard.sh '2i exit 2' 'sh tests/sh/test-harness-hook.sh'
refuses 'FAIL: 4 of 5 tool names' .claude/settings.json 's/"Bash|Write|Edit"/"Bash|Edit"/' 'sh tests/sh/test-harness-hook.sh'
refuses 'uncovered: src/orders.R:' $orders '$a unused <- function(x) {\n  x + 1\n}' 'Rscript scripts/coverage.R'
refuses 'FAIL: src/orders.R: the tests ran 7 of the 8 ' $orders '$a unused <- function(x) {\n  x + 1\n}' 'Rscript scripts/coverage.R'
refuses 'FAIL: total_amount sums' $orders 's/sum(orders$amount)/1 + &/' 'Rscript scripts/coverage.R'
refuses 'FAIL: src/extra.R has the test file' $orders '$a # a second file' 'cp src/orders.R src/extra.R; Rscript scripts/coverage.R; rc=$?; rm src/extra.R; exit $rc'
refuses 'FAIL: the dry run names prod' scripts/deploy_dev.sh 's/^target=dev/target=prod/' 'sh tests/sh/test-deploy-dev.sh'
refuses 'FAIL: failed validate gave exit 0' scripts/deploy_dev.sh 's/^if .* bundle validate .*/"$cli" bundle validate -t "$target"/' 'sh tests/sh/test-deploy-dev.sh'
refuses 'FAIL: the hook refuses 0 of 9' .claude/hooks/pre_tool_use_guard.sh '2i exit 0' 'sh tests/sh/test-deploy-dev.sh'
# Lines that once said ok when it was not so.
settings=.claude/settings.json
bullet='FAIL: CLAUDE.md marks every bullet on Databricks'
refuses 'FAIL: settings.json is not one valid JSON document' $settings '$a {}' 'sh tests/sh/test-permissions.sh'
refuses 'FAIL: settings.json is not one valid JSON document' $settings 's/"permissions"/"x": NaN, &/' 'sh tests/sh/test-permissions.sh'
refuses 'FAIL: daily_totals has 4 rows, one per day' $orders 's/^  rownames(agg).*/&\n  agg$order_date[2] <- agg$order_date[1]/' 'Rscript tests/run.R'
refuses "$bullet" CLAUDE.md '$a * A Databricks catalog holds schemas.' 'Rscript tests/run.R'
refuses "$bullet" CLAUDE.md '$a \  + A Databricks catalog holds schemas.' 'Rscript tests/run.R'
refuses 'FAIL: create: git lists the new worktree, a folder next to' Makefile 's|^WT ?= [.][.]/|&other/|' 'sh tests/sh/test-worktree.sh'
refuses 'FAIL: clean:  the folder git listed is gone' Makefile 's|^WT ?= [.][.]/|&other/|; /git worktree remove/d' 'sh tests/sh/test-worktree.sh'
refuses 'FAIL: 0 of 9 plain spellings' $hook 's/.*/(/' 'sh tests/sh/test-harness-hook.sh'
refuses 'FAIL: there is no hook' $hook '$a # moved away' "mv $hook away; sh tests/sh/test-harness-hook.sh; rc=\$?; mv away $hook; exit \$rc"
refuses 'FAIL: the hook refuses 0 of 9' $hook '$a # moved away' "mv $hook away; sh tests/sh/test-deploy-dev.sh; rc=\$?; mv away $hook; exit \$rc"
refuses 'FAIL: the hook refuses 0 of 9' $hook 's/.*/(/' 'sh tests/sh/test-deploy-dev.sh'
# jq fails, then jq is not there: the hook then refuses every call, but not for its target.
mkdir "$tmp/failing" "$tmp/without"; printf '#!/bin/sh\nexit 1\n' > "$tmp/failing/jq"; chmod +x "$tmp/failing/jq"
for t in sh cat grep tr sed date head mktemp chmod rm; do ln -s "$(command -v "$t")" "$tmp/without/$t"; done
refuses 'FAIL: the hook refuses 0 of 9' $hook '$a # jq fails' "PATH=$tmp/failing:\$PATH sh tests/sh/test-deploy-dev.sh"
refuses 'FAIL: the hook refuses 0 of 9' $hook '$a # no jq' "PATH=$tmp/without sh tests/sh/test-deploy-dev.sh"
large='large inputs: text over the size limit refused, the others allowed'
refuses "FAIL: 4 of 5 $large" $hook 's/^input=\$(cat)$/&\ncase $input in *"delete \/\* -- drop"*) echo "refused: planted" >\&2; exit 2 ;; esac/' 'sh tests/sh/test-harness-hook.sh'
# A matcher that jq cannot read says nothing about any tool.
refuses 'FAIL: 0 of 5 tool names: 0 go to the guard (none), 0 do not' $settings 's/"mcp__[.][*]sql[.][*]"/"mcp__("/' 'sh tests/sh/test-harness-hook.sh'
refuses 'FAIL: jq made no call of: DROP/' $hook '$a # jq fails' "PATH=$tmp/failing:\$PATH sh tests/sh/test-harness-hook.sh"
refuses 'FAIL: settings.json was not checked: node is not installed' $settings '$a \ ' "PATH=$tmp/without sh tests/sh/test-permissions.sh"
# A test file that stops with an error keeps the failures before it.
stop='s/, 113, /, 114, /; $a stop("planted")'
refuses 'FAIL: total_amount sums' tests/test-orders.R "$stop" 'Rscript scripts/coverage.R'
refuses 'FAIL: a test file stopped with an error: planted' tests/test-orders.R "$stop" 'Rscript scripts/coverage.R'
refuses 'FAIL: tests/sh/test-lab.sh passed but its last line is empty' tests/sh/test-lab.sh '2i exit 0' 'sh scripts/run_tests.sh tests/sh/test-lab.sh'
refuses 'FAIL: tests/sh/test-lab.sh passed but its last line is empty' tests/sh/test-lab.sh '2i echo; exit 0' 'sh scripts/run_tests.sh tests/sh/test-lab.sh'
# More cases: the numbers in the lines follow. An empty input can be a case, and is judged by the exit code of the hook.
sed -i 's/^reaches Bash 2$/&\nreaches Edit 2/; s/^big Write .*/&\nexpect_big 0 "the same file again"/; s/^show expect .DROP TABLE harness_sales.orders. 2$/&\nexpect "" 2/' "$tree/tests/sh/test-harness-hook.sh"
(cd "$tree" && sh tests/sh/test-harness-hook.sh) > "$tmp/out" 2>&1 || bad "the hook test fails with three more cases"
grep -q '^ok    6 of 6 tool names: 4 go to the guard (Bash, Edit, ' "$tmp/out" && grep -qx "ok    6 of 6 $large" "$tmp/out" && grep -q '^ok    5 of 5 inputs that' "$tmp/out" \
  || bad "the hook test does not count its cases"
git -C "$tree" read-tree --reset -u "$start"
# The refusals of this test are not entries for the log that report.sh counts.
rm -f "$tree/.claude/refusals.log"
(cd "$tree" && sh tests/sh/test-deploy-dev.sh) > /dev/null 2>&1 || bad "the deploy test fails in the copy"
[ ! -e "$tree/.claude/refusals.log" ] || bad "the deploy test writes to the refusal log"
# In make test a passing test shows its last line alone, a failing one shows every line, and nothing runs after it.
refuses 'FAIL  git push ' .claude/settings.json 's/"Bash(make test)"/&, "Bash(git*)"/' 'sh scripts/run_tests.sh tests/sh/test-permissions.sh tests/sh/test-platform-names.sh'
grep -q '^platform names' "$tmp/out" && bad "run_tests.sh goes on after a failed test"
[ "$(sh scripts/run_tests.sh tests/sh/test-permissions.sh)" = "permissions: 6 of 6 rows match" ] || bad "run_tests.sh does not show the last line alone"
sh scripts/run_tests.sh > /dev/null 2>&1 && bad "run_tests.sh passes with no test"

# At most 100 columns, and about a screen for each demo. 1.1.5 is two runs, so it gets two screens. 2.1.5 is a check of a
# lab, with a longer line.
awk '/^== / { on = ($2 != "2.1.5"); rows = 0 }
  on && length($0) > 100 { print FILENAME ": over 100 columns: " $0 }
  { rows++; max = (FILENAME ~ /gate/) ? 64 : 33 } rows == max { print FILENAME ": too many lines at: " $0 }' \
  tests/c6/terminal_expected.txt tests/c6/gate_expected.txt > "$tmp/wide"
while read -r l; do bad "$l"; done < "$tmp/wide"
[ "$fail" -eq 0 ] || { echo "check lines: $fail failure(s)"; exit 1; }
echo "check lines OK: $planted planted faults each show a failed check; stored output fits the screen"
