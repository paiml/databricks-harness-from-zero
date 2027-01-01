#!/bin/sh
# contracts/demos/lesson-demos.json lists each of the 16 lesson demos once, in the group its evidence earns.
# The evidence is watched, not read: in a copy of the repo each file, or its result, is broken, and the cited test
# must notice. Then faults are planted, and each must be refused. Run from the repo root.
set -u
# A cited test that runs the suite would start this test again, without end.
[ -z "${DEMO_CONTRACT_RUNNING:-}" ] || { echo "FAIL: the demo contract test was started from inside itself"; exit 1; }
export DEMO_CONTRACT_RUNNING=1
REAL_DUCKDB=$(command -v duckdb) || { echo "FAIL: duckdb is not installed"; exit 1; }
! grep -q DEMO_MARK "$REAL_DUCKDB" || { echo "FAIL: $REAL_DUCKDB is the stand-in of this test"; exit 1; }
fail=0
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }
list=contracts/demos/lesson-demos.json
guide=docs/c6/RUN-ON-DATABRICKS.md
printed=tests/c6/terminal_expected.txt
lessons="1.1.3 1.1.5 1.2.3 1.2.4 1.2.5 1.3.3 1.3.4 1.3.5 2.1.3 2.1.5 2.2.3 2.2.4 3.1.4 3.1.5 3.2.3 3.2.5"
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
trap 'exit 1' INT TERM
tree=$tmp/tree
repo=.  # where the commits of the runs are read
mkdir "$tmp/bin" "$tmp/seen" && cp -R . "$tree" || exit 1

# A duckdb that gives a wrong answer, and leaves a mark, when its input ends with the file $DEMO_SQL.
export REAL_DUCKDB
cat > "$tmp/bin/duckdb" <<'STUB'
#!/bin/sh
for a in "$@"; do [ "$a" = -c ] && exec "$REAL_DUCKDB" "$@"; done
in=$(mktemp) || exit 1
trap 'rm -f "$in"' EXIT
cat > "$in"
if tail -c "$(wc -c < "$DEMO_SQL")" "$in" | cmp -s - "$DEMO_SQL"; then echo ran > "$DEMO_MARK"; echo broken; exit 0; fi
"$REAL_DUCKDB" "$@" < "$in"
STUB
chmod +x "$tmp/bin/duckdb"

# Each look at the copy is done once and remembered. $edit names the planted change to the copy, if any.
edit=none
once() {
  key=$tmp/seen/$(printf '%s' "$edit $*" | tr -c 'A-Za-z0-9.-' _)
  [ -f "$key" ] || { if "$@"; then echo yes; else echo no; fi > "$key"; }
  [ "$(cat "$key")" = yes ]
}
# Run a command in the copy.
in_copy() { (cd "$tree" && "$@"); }
passes() { in_copy sh "$1" > "$tmp/out" 2>&1 < /dev/null; }
# with_broken FILE COMMAND...: run COMMAND while FILE holds nonsense, then put FILE back.
with_broken() {
  broken=$1; shift
  cp "$tree/$broken" "$tmp/save"; echo broken > "$tree/$broken"
  "$@"; rc=$?
  cp "$tmp/save" "$tree/$broken"
  return "$rc"
}
notices_file() { ! with_broken "$1" passes "$2"; }
# The test must fail, and for this demo: another demo may read the same file.
notices_demo() { ! with_broken "$2" passes "$3" && grep -q "^FAIL: $1: " "$tmp/out"; }
notices_result() {
  rm -f "$tmp/mark"
  if PATH="$tmp/bin:$PATH" DEMO_SQL="$tree/$1" DEMO_MARK="$tmp/mark" passes "$2"; then return 1; fi
  [ -f "$tmp/mark" ]
}
# With a line added to the stored output of every demo, the test must fail and name the line of this one.
notices_output() {
  seen=$tmp/seen/output-$edit-$(basename "$2")
  if [ ! -f "$seen" ]; then
    cp "$tree/$printed" "$tmp/save"
    awk '{ print } /^== / { print "added to " $0 }' "$tmp/save" > "$tree/$printed"
    if passes "$2"; then : > "$seen"; else cp "$tmp/out" "$seen"; fi
    cp "$tmp/save" "$tree/$printed"
  fi
  grep -qF "added to == $1" "$seen"
}
# The stored output of a demo, and what its commands print now.
stored() { awk -v l="== $1" '/^== / { on = ($0 == l); next } on' "$printed"; }
prints() {
  stored "$1" | sed -n 's/^\$ //p' > "$tmp/commands"
  while read -r c; do
    echo "\$ $c"; in_copy sh -c "$c" 2>&1 < /dev/null | grep -vE '^(make|Preparing worktree)'
  done < "$tmp/commands" > "$tmp/prints"
}
command_reads() { with_broken "$2" prints "$1"; stored "$1" | cmp -s - "$tmp/prints" && return 1; return 0; }

# The group a demo belongs in, from the guide: a terminal demo is compared when its output is stored. A browser demo with
# a reset changes the workspace, so no run on fixtures can stand in for it.
group_of() {
  if sed -n '/^## Demos in the terminal/,$p' "$2" | grep -q "^### $1 "; then
    if grep -qxF "== $1" "$printed"; then echo terminal_output_compared; else echo terminal_output_not_compared; fi
  elif section "$1" "$2" | grep -qF '**Reset:**'; then echo page_steps_no_test
  else echo sql_checked_in_duckdb; fi
}
section() { awk -v l="### $1 " 'index($0, l) == 1 { on = 1; next } /^##/ { on = 0 } on' "$2"; }

# What the guide must say about runs on Databricks, from the runs in the list.
status_line() {
  jq -r '.databricks_runs | if length == 0 then "**Not run on Databricks yet.**"
    else "**Run on Databricks Free Edition:** " + (map("\(.lesson) (\(.date), \(.commit[0:7]))") | join(", ")) + "." end' "$1"
}

# problems LIST GUIDE [LESSON]: one line per problem. With LESSON, only that demo is looked at in depth.
problems() {
  [ "$(jq -s length "$1" 2>/dev/null)" = 1 ] || { echo "the list is not one JSON document"; return; }
  # A key given twice, or any other form than the one jq writes, could hide an entry.
  jq . "$1" 2>/dev/null | cmp -s - "$1" || echo "the list is not in the form jq writes"
  jq -e '(keys - ["databricks_runs"] | sort) == (["terminal_output_compared", "sql_checked_in_duckdb", "page_steps_no_test", "terminal_output_not_compared"] | sort)
    and ([del(.databricks_runs)[][] | (keys - ["not_checked"] == ["file", "guide", "lesson", "test"]) and all(.[]; type == "string" and test("^[^|\\n]*[^|\\s]$"))] | all)' "$1" > /dev/null 2>&1 \
    && jq -r 'del(.databricks_runs) | to_entries[] | .key as $group | .value[] | [.lesson, .guide, .file, .test, $group, .not_checked // ""] | join("|")' "$1" > "$tmp/demos" \
    || { echo "an entry or a group has a missing, unknown or empty field"; return; }
# FALSIFY-DEMO-004
  jq -e '.databricks_runs | type == "array" and all(.[]; (keys - ["not_run"]) == ["commit", "date", "file_sha256", "lesson", "saw"]
    and all(.[]; type == "string" and test("^[^|\\n]*[^|\\s]$")) and (.date | test("^20[0-9]{2}-[01][0-9]-[0-3][0-9]$")) and (.commit | test("^[0-9a-f]{40}$")))' "$1" > /dev/null 2>&1 \
    || { echo "a run has a missing, unknown or empty field"; return; }
  grep -qxF "$(status_line "$1")" "$2" || echo "the guide and the list do not name the same runs on Databricks"
  jq -r '.databricks_runs[] | [.lesson, .file_sha256, .commit, .date] | join(" ")' "$1" > "$tmp/runs"
  cut -d' ' -f1 "$tmp/runs" | sort | uniq -d | sed 's/$/: two runs are listed, keep the last/'
  while read -r l sum commit day <&4; do
    # jq turns 30 February into 2 March, so a day that does not exist comes back changed.
    jq -en --arg d "$day" '($d | strptime("%Y-%m-%d") | mktime | strftime("%Y-%m-%d")) == $d and $d <= (now | strftime("%Y-%m-%d"))' > /dev/null 2>&1 \
      || echo "$l: [$day] is not a day up to today (UTC)"
    file=$(awk -F'|' -v l="$l" '$1 == l { print $3; exit }' "$tmp/demos")
    if [ -z "$file" ]; then echo "$l: a run is listed, and no demo"
    elif ! git -C "$repo" cat-file -e "$commit^{commit}" 2>/dev/null; then echo "$l: commit $commit is not in this clone; fetch the full history (git fetch --unshallow)"
    elif ! git -C "$repo" show "$commit:$file" > "$tmp/at_commit" 2>/dev/null; then echo "$l: $file is not in commit $(printf %.7s "$commit")"
    else
      [ "$(sha256sum < "$tmp/at_commit" | cut -c1-64)" = "$sum" ] || echo "$l: $file at commit $(printf %.7s "$commit") is not the text that was run"
      made=$(TZ=UTC0 git -C "$repo" show -s --date=format-local:%Y-%m-%d --format=%cd "$commit")
      [ "$(printf '%s\n' "$made" "$day" | sort | head -n 1)" = "$made" ] || echo "$l: the run of $day is older than its commit $(printf %.7s "$commit"), made on $made UTC"
    fi
    sed -n '/^## Demos in the browser/,/^## Demos in the terminal/p' "$2" | grep -q "^### $l " || echo "$l: a run is listed, and this is not a browser demo"
  done 4< "$tmp/runs"
# FALSIFY-DEMO-001
  for l in $lessons; do
    n=$(cut -d'|' -f1 "$tmp/demos" | grep -cxF "$l")
    [ "$n" -eq 1 ] || echo "demo $l is listed $n times, expected once"
  done
  n=$(grep -c . "$tmp/demos")
  [ "$n" -eq 16 ] || echo "$n demos listed, expected 16"
  while IFS='|' read -r l title file test group unchecked <&3; do
    [ "${3:-$l}" = "$l" ] || continue
# FALSIFY-DEMO-002
    case $title in "$l "*) ;; *) echo "$l: guide section [$title] is for another demo" ;; esac
    grep -qxF "### $title" "$2" || echo "$l: no guide section [$title]"
    case $file in /*|*..*) echo "$l: [$file] is outside the repo"; continue ;; esac
    [ -f "$file" ] || { echo "$l: no file [$file]"; continue; }
    ran=$(awk -v l="$l" '$1 == l { print $2; exit }' "$tmp/runs")
    [ -z "$ran" ] || sha256sum "$tree/$file" | grep -q "^$ran " || echo "$l: $file is not the text that was run on Databricks"
    case $test in */test-demo-contract.sh|*/test-contract.sh|tests/sh/test-*/*) ok=no ;; tests/sh/test-*.sh) ok=yes ;; *) ok=no ;; esac
    [ "$ok" = yes ] || { echo "$l: $test cannot back a demo"; continue; }
    [ -f "$test" ] || { echo "$l: no test [$test]"; continue; }
# FALSIFY-DEMO-003
    want=$(group_of "$l" "$2")
    [ "$group" = "$want" ] || { echo "$l: listed as $group, the guide makes it $want"; continue; }
    once passes "$test" || echo "$l: $test fails before anything is broken"
    if [ "$group" = terminal_output_compared ]; then
      once notices_output "$l" "$test" || echo "$l: $test does not compare its output"
      once command_reads "$l" "$file" || echo "$l: its command does not depend on $file"
      once notices_demo "$l" "$file" "$test" || echo "$l: $test does not fail for this demo when $file is broken"
      case $l$unchecked in 3.2.5*stand-in*) ;; 3.2.5*) echo "$l: not_checked does not name the stand-in" ;; esac
    else
      [ -n "$unchecked" ] || echo "$l: not_checked is missing"
      section "$l" "$2" | grep -qwF "$(basename "$file")" || echo "$l: its guide section does not name $file"
      if [ "$group" = sql_checked_in_duckdb ]; then
        once notices_result "$file" "$test" || echo "$l: $test does not check the result of $file in duckdb"
      else
        once notices_file "$file" "$test" || echo "$l: $test does not notice when $file is broken"
      fi
    fi
  done 3< "$tmp/demos"
}

problems "$list" "$guide" > "$tmp/found"
while read -r p; do bad "$p"; done < "$tmp/found"

# refuse WHAT LESSON: the checks of the planted list and guide must print WHAT.
planted=0
refuse() {
  planted=$((planted + 1))
  cmp -s "$list" "$tmp/list" && cmp -s "$guide" "$tmp/guide" && [ "$edit" = none ] && bad "planting [$1] changed nothing"
  problems "$tmp/list" "$tmp/guide" "$2" | grep -qF "$1" || bad "planted fault not refused: $1"
  cp "$list" "$tmp/list"; cp "$guide" "$tmp/guide"
}
cp "$list" "$tmp/list"; cp "$guide" "$tmp/guide"
# in_list WHAT LESSON JQ: change the list. set_field and move are the two common changes.
groups='(.terminal_output_compared, .sql_checked_in_duckdb, .page_steps_no_test, .terminal_output_not_compared)'
in_list() { jq "$(printf '%s' "$3" | sed "s/[$]groups/$groups/g")" "$list" > "$tmp/list"; refuse "$1" "$2"; }
set_field() { in_list "$1" "$2" "(\$groups | .[] | select(.lesson == \"$2\")) |= (. + {$3})"; }
move() { in_list "$1" "$2" "(\$groups | .[] | select(.lesson == \"$2\")) as \$d | del(\$groups | .[] | select(.lesson == \"$2\")) | .$3 += [\$d + {not_checked: \"Nothing.\"}]"; }
in_guide() { sed "$3" "$guide" > "$tmp/guide"; refuse "$1" "$2"; }

{ echo '[]'; cat "$list"; } > "$tmp/list"; refuse 'not one JSON document' 1.2.3
in_list 'demo 2.1.3 is listed 0 times' 2.1.3 'del($groups | .[] | select(.lesson == "2.1.3"))'
in_list 'demo 1.1.3 is listed 2 times' 1.1.3 '.page_steps_no_test += [.page_steps_no_test[0]]'
in_list '17 demos listed' 9.9.9 '.page_steps_no_test += [.page_steps_no_test[0] + {lesson: "9.9.9"}]'
field='missing, unknown or empty field'
in_list "$field" 1.2.3 'del(.page_steps_no_test[1].lesson)'
in_list "$field" 1.2.3 '.page_steps_no_test[1] |= (.Lesson = .lesson | del(.lesson))'
in_list "$field" 1.2.3 '.page_steps_no_test[1].evidence = "passed"'
in_list "$field" 1.2.3 '.page_steps_no_test += ["1.2.3"]'
in_list "$field" 1.2.3 '.passed = [.page_steps_no_test[1]]'
set_field "$field" 1.2.3 'not_checked: ""'
set_field "$field" 1.2.3 'not_checked: " "'
set_field "$field" 1.2.3 'not_checked: null'
in_list '1.2.3: not_checked is missing' 1.2.3 'del(.page_steps_no_test[1].not_checked)'
sed 's/^\( *\)"lesson": "1.2.3",/\1"lesson": "1.2.4",\n&/' "$list" > "$tmp/list"; refuse 'not in the form jq writes' 1.2.3
# A run on Databricks that did not happen, is not described, or was of another text.
in_run() { in_list "$1" 1.2.3 "(.databricks_runs[] | select(.lesson == \"1.2.3\")) |= $2"; }
same='the guide and the list do not name the same runs on Databricks'
in_list "$same" 1.2.3 'del(.databricks_runs[0])'
in_list "$same" 1.2.3 '.databricks_runs = []'
in_guide "$same" 1.2.3 '/^[*][*]Run on Databricks/s/ 1.2.3 ([^)]*),//'
in_guide "$same" 1.2.3 '/^[*][*]Run on Databricks/s/[.]$/, 1.2.4 (2027-01-01, 0000000)./'
in_run "$same" '(.date = "2027-01-02")'
in_run 'is not the text that was run on Databricks' '(.file_sha256 |= sub("^...."; "0000"))'
in_list '1.2.4: a run is listed, and this is not a browser demo' 1.2.4 '.databricks_runs += [.databricks_runs[0] + {lesson: "1.2.4"}]'
in_list 'two runs are listed' 1.1.3 '.databricks_runs += [.databricks_runs[0]]'
field='a run has a missing, unknown or empty field'
in_run "$field" '(.saw = "")'
in_run "$field" 'del(.commit)'
in_run "$field" '(.commit = "main")'
in_run "$field" '(.passed = "yes")'
in_list "$field" 1.2.3 'del(.databricks_runs)'
# The commit must hold the text that was run, and the date must be a day that has come.
in_list '1.3.3: notebooks/c6_stage_units.sql at commit c25f112 is not the text that was run' 1.3.3 \
  '(.databricks_runs[] | select(.lesson == "1.3.3")).commit = (.databricks_runs[] | select(.lesson == "1.2.3")).commit'
none=0000000000000000000000000000000000000000
in_run "1.2.3: commit $none is not in this clone" "(.commit = \"$none\")"
in_run '1.2.3: [2027-02-30] is not a day up to today' '(.date = "2027-02-30")'
in_run '1.2.3: [2099-12-31] is not a day up to today' '(.date = "2099-12-31")'
sed 's/^### 1.2.5 /### 1.2.9 A demo that is not in the list\n\n&/' "$guide" > "$tmp/guide"
in_list '1.2.9: a run is listed, and no demo' 1.2.9 '.databricks_runs += [.databricks_runs[0] + {lesson: "1.2.9"}]'
# The file changed, and its new sha256 written beside the old commit.
grants=notebooks/c6_grants.sql
cp "$tree/$grants" "$tmp/kept"; echo '-- changed after the run' >> "$tree/$grants"; edit=grants
in_run "1.2.3: $grants at commit c25f112 is not the text that was run" "(.file_sha256 = \"$(sha256sum < "$tree/$grants" | cut -c1-64)\")"
cp "$tmp/kept" "$tree/$grants"; edit=none
# A commit from before the file, with the sha256 of nothing beside an empty file. Then a run from before its own commit.
first=$(git rev-list --max-parents=0 HEAD | tail -n 1)
cp "$tree/$grants" "$tmp/kept"; : > "$tree/$grants"; edit=empty
in_run "1.2.3: $grants is not in commit $(printf %.7s "$first")" "(.commit = \"$first\" | .file_sha256 = \"$(sha256sum < "$tree/$grants" | cut -c1-64)\")"
cp "$tmp/kept" "$tree/$grants"; edit=none
in_run '1.2.3: the run of 2026-01-01 is older than its commit c25f112' '(.date = "2026-01-01")'
# A clone without the history cannot check a run, so it must fail and say why.
git clone -q --depth 1 "file://$PWD" "$tmp/shallow" 2>/dev/null || bad "no shallow clone to test with"
repo=$tmp/shallow
in_run 'is not in this clone; fetch the full history' '(.saw = "The same.")'
repo=.
in_guide 'no guide section [1.2.5 Read before you write]' 1.2.5 's/^### 1.2.5 .*/### 1.2.5 Renamed/'
set_field 'is for another demo' 1.2.4 'guide: "1.3.4 One stage, one test"'
set_field 'no file [notebooks/gone.sql]' 1.2.3 'file: "notebooks/gone.sql"'
set_field 'is outside the repo' 1.2.3 'file: "../README.md"'
set_field 'no test [tests/sh/test-gone.sh]' 1.2.3 'test: "tests/sh/test-gone.sh"'
set_field 'cannot back a demo' 1.2.3 'test: "tests/sh/test-demo-contract.sh"'
set_field 'cannot back a demo' 1.1.3 'test: "./tests/sh/test-contract.sh"'
set_field 'cannot back a demo' 1.1.3 'test: ".claude/hooks/stop_suite.sh"'
set_field 'does not name the stand-in' 3.2.5 'not_checked: "Nothing."'
# An existing but wrong file or test.
set_field 'its command does not depend on LICENSE' 1.2.4 'file: "LICENSE"'
set_field 'its guide section does not name LICENSE' 1.2.3 'file: "LICENSE"'
set_field 'its guide section does not name lab/c6/lab2/starter/heldout.sql' 3.1.4 'file: "lab/c6/lab2/starter/heldout.sql"'
set_field 'test-permissions.sh does not compare its output' 1.2.4 'test: "tests/sh/test-permissions.sh"'
set_field 'test-c6-labs.sh does not notice when notebooks/c6_grants.sql is broken' 1.2.3 'test: "tests/sh/test-c6-labs.sh"'
set_field 'test-c6-lab1.sh does not check the result of src/sql/daily_totals.sql' 1.2.5 'test: "tests/sh/test-c6-lab1.sh"'
# A stronger group than the evidence, then a weaker one.
for l in 1.2.3 2.2.3 1.1.5; do move "$l: listed as sql_checked_in_duckdb" "$l" sql_checked_in_duckdb; done
# The same, with the guide changed to agree: the run itself is missing.
sed 's|[*][*]Reset:[*][*] the last cell.||' "$guide" > "$tmp/guide"
move '1.2.3: tests/sh/test-c6-demos.sh does not check the result of notebooks/c6_grants.sql' 1.2.3 sql_checked_in_duckdb
move '1.1.3: listed as terminal_output_compared' 1.1.3 terminal_output_compared
move '1.2.5: listed as page_steps_no_test' 1.2.5 page_steps_no_test
move '1.2.4: listed as terminal_output_not_compared' 1.2.4 terminal_output_not_compared

# A duckdb run taken out of the cited test. The name of the file stays there, in a comment.
in_tree() { # WHAT LESSON TEST SED-SCRIPT
  cp "$tree/$3" "$tmp/test"; edit=$2
  { sed "$4" "$tmp/test"; } > "$tree/$3"
  cmp -s "$tmp/test" "$tree/$3" && bad "editing $3 for [$1] changed nothing"
  refuse "$1" "$2"
  cp "$tmp/test" "$tree/$3"; edit=none
}
labs=tests/sh/test-c6-labs.sh
in_tree 'does not check the result of src/sql/gate_expectations.sql' 2.1.3 $labs '/^# W5/,/^# Notebook headers/{/^#/!d}; 1a # src/sql/gate_expectations.sql'
in_tree 'does not check the result of notebooks/c6_heldout.sql' 3.1.4 $labs '/^out=.*c6_heldout.sql .*lab2_expected/,/^fi/s/^/# /'
in_tree 'does not check the result of notebooks/c6_season_drift.sql' 3.2.3 $labs '/^out=.*c6_season_drift.sql .*lab3_expected/,/^fi/s/^/# /'
in_tree 'does not check the result of src/sql/daily_totals.sql' 1.2.5 tests/sh/test-c6-demos.sh 's|^for f in src/sql/daily_totals.sql|# src/sql/daily_totals.sql\nfor f in|'
in_tree 'fails before anything is broken' 1.2.3 tests/sh/test-c6-demos.sh '2i exit 1'
in_tree 'fails before anything is broken' 1.1.3 databricks.yml 's/default: true/# &/'
# A test that prints the stored output and runs no command, then one that fakes a command whose file 2.1.5 reads too.
{ echo "cat > \"\$tmp/terminal.txt\" <<'STORED'"; cat "$printed"; echo STORED; } > "$tmp/fake"
in_tree 'does not fail for this demo when .claude/settings.json is broken' 1.2.4 tests/sh/test-c6-demos.sh "/^# Terminal demos/r $tmp/fake
  /^while IFS/,/^LIST\$/d"
in_tree 'does not fail for this demo when .claude/hooks/pre_tool_use_guard.sh is broken' 2.2.4 tests/sh/test-c6-demos.sh \
  's/^  out=.*sh -c .*/  if [ $lesson = 2.2.4 ]; then out="hook OK: 22 of 22 cases exit as expected"; rc=0; else out=$(sh -c "$cmd" 2>\&1); rc=$?; fi/'
# The first lines alone, so that a lost guard cannot start a loop here.
first_lines() { sed '/^tmp=/,$d' tests/sh/test-demo-contract.sh | "$@"; }
first_lines sh | grep -q 'started from inside itself' || bad "a nested run is not refused"
first_lines env -u DEMO_CONTRACT_RUNNING PATH="$tmp/bin:$PATH" sh | grep -q 'is the stand-in' || bad "the stand-in is taken for duckdb"

[ "$fail" -eq 0 ] || { echo "demo contract: $fail failure(s)"; exit 1; }
echo "demo contract OK: 16 demos, each once, each in the group its test earns, $(jq '.databricks_runs | length' "$list") run on Databricks; $planted planted faults refused"
