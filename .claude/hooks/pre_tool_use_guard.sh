#!/bin/sh
# PreToolUse guard. Claude Code runs this before each tool call and passes the call as JSON on stdin.
# Exit 2 refuses the call; the reason goes to stderr. It fails closed: a missing tool, too much text or input it cannot read is refused.
# L11: every refusal is appended to $REFUSAL_LOG (default .claude/refusals.log) as
# time, rule id, first 80 bytes of the command. Logging never changes the exit code.
for tool in cat jq grep tr sed; do
  command -v "$tool" > /dev/null || { echo "refused: $tool is not installed, so the guard cannot read the call" >&2; exit 2; }
done
input=$(cat)
subject=$input
log_refusal() {
  printf '%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" \
    "$(printf '%s' "$subject" | head -c 80 | tr '\n\t' '  ')" >> "${REFUSAL_LOG:-.claude/refusals.log}" 2>/dev/null || true
  echo "refused: $2" >&2
  exit 2
}
if ! printf '%s' "$input" | jq -es 'length == 1 and (.[0] | type == "object")' > /dev/null 2>&1; then
  log_refusal RULE-JSON "hook input is not one JSON object (fail closed)"
fi
subject=$(printf '%s' "$input" | jq -r 'if .tool_name == "Bash" then (.tool_input.command // "" | tostring) else ((.tool_input.query // .tool_input.sql // "") | tostring) end')
refuse() { log_refusal "$1" "$2"; }
# Command checks read the Bash command only. SQL checks read the Bash command, or every string in any other tool input.
# File content (Write, Edit, MultiEdit, NotebookEdit) is never scanned, so a doc that mentions DROP is not refused.
cmd=$(printf '%s' "$input" | jq -r 'if .tool_name == "Bash" then (.tool_input.command // "" | tostring) else "" end | ascii_upcase')
sql=$(printf '%s' "$input" | jq -r 'if .tool_name == "Bash" then (.tool_input.command // "" | tostring) elif ((.tool_name // "") | test("^(Write|Edit|MultiEdit|NotebookEdit)$")) then "" else ([.tool_input | .. | strings] | join(" ")) end | ascii_upcase') || refuse RULE-JSON "guard could not read the call"
[ "${#sql}" -le 200000 ] || refuse RULE-SIZE "over 200000 bytes of text to check"

# 1. The text as typed.
printf '%s' "$sql" | grep -Eq '(^|[^A-Z_])DROP[[:space:]]' && refuse RULE-SQL-DROP "DROP statement"
printf '%s' "$sql" | grep -Eq '(^|[^A-Z_])(INSERT|UPDATE|MERGE|TRUNCATE|ALTER|GRANT|REVOKE)[[:space:]]' && refuse RULE-SQL-WRITE "write or grant statement"
printf '%s' "$sql" | grep -Eq 'CREATE[[:space:]]+(TABLE|FUNCTION|SCHEMA|VIEW)' && refuse RULE-SQL-CREATE "CREATE statement"
printf '%s' "$cmd" | grep -Eq 'DATABRICKS.*(DELETE|DESTROY)' && refuse RULE-CLI-DELETE "databricks delete or destroy"
printf '%s' "$cmd" | grep -Eq "BUNDLE[[:space:]]+DEPLOY.*(-T|--TARGET)([[:space:]]+|=)?[\"']?PROD([^A-Z_]|\$)" && refuse RULE-PROD-DEPLOY "deploy to prod"

# 2. SQL over several lines. Each line break becomes a form feed ($nl), so grep sees one line.
# gap is what may stand between two SQL words: spaces, line breaks, backslashes, a typed \n, and comments.
nl=$(printf '\f')
gap="([[:space:]\\]|\\\\[NRT]|--[^$nl]*($nl|\\\\N)|/\\*.*\\*/)+"
things='TABLE|VIEW|MATERIALIZED|SCHEMA|DATABASE|CATALOG|VOLUME|FUNCTION|PROCEDURE|TEMPORARY|COLUMN|PARTITION|CONSTRAINT'
printf '%s' "$sql" | tr '\n' '\f' | grep -Eq "(^|[^A-Z_])DROP$gap($things)" && refuse RULE-SQL-DROP "DROP statement"
printf '%s' "$sql" | tr '\n' '\f' | grep -Eq "DELETE${gap}FROM" && refuse RULE-SQL-DELETE "DELETE FROM statement"

# 3. Commands, tidied to one per line. First join a line that ends in a backslash, or whose next line starts with a flag.
# Then unquote single words, blank other quoted text so that a mention passes, and drop quotes and redirections (2>&1).
# The guard cannot judge a line whose quotes do not pair up, or whose quoted text may run (sh -c, eval, $( or a backtick).
# It keeps all of such a line as one command, and adds BUNDLE DEPLOY at the end if DEPLOY follows the first BUNDLE (marked b).
tidy=$(printf '%s' "$cmd" | tr '\n' '\f' | sed -E "s/\\\\$nl//g; s/${nl}[[:space:]]*-([^ ])/ -\\1/g" | tr '\f' '\n' | sed -E \
  -e "s/\\\\[\"']?//g" -e "s/[\$]([\"'])/\\1/g" \
  -e "s/\"([^\"' ;&|]*)\"/\\1/g" -e "s/'([^\"' ;&|]*)'/\\1/g" \
  -e '/SH +-[A-Z]*C |EVAL |[$][(]|`/b unsure' \
  -e "/^([^\"']|\"[^\"]*\"|'[^']*')*\$/!b unsure" -e "s/\"[^\"]*\"|'[^']*'/TEXT/g" -e 'b done' \
  -e ':unsure' -e 's/[0-9&]*>+&?[0-9-]*/ /g' -e 's/[;&|]/ /g' -e 's/BUNDLE[[:space:]]/b&/' -e '/b.*[^A-Z_]DEPLOY(MENT[[:space:]]|[^A-Z_]|$)/s/$/ BUNDLE DEPLOY/' -e 's/b//' \
  -e ':done' -e "s/[\"']//g" -e 's/[0-9&]*>+&?[0-9-]*/ /g' | tr ';&|\t\r' '\n\n\n  ' | tr -s ' ')
printf '%s' "$tidy" | grep -Eq 'DATABRICKS.*(DELETE|DESTROY)' && refuse RULE-CLI-DELETE "databricks delete or destroy"
# Prod deploy: a target flag anywhere in the deploy command, or a target variable set anywhere in the call.
deploys=$(printf '%s' "$tidy" | grep -E 'BUNDLE( -[^ ]+( [^ -][^ ]*)?)* DEPLOY')
printf '%s' "$deploys" | grep -Eq ' (-T|--TARGET|-E|--ENVIRONMENT)[ =]*PROD([^A-Z_]|$)' && refuse RULE-PROD-DEPLOY "deploy to prod"
[ -n "$deploys" ] && printf '%s' "$tidy" | grep -Eq 'DATABRICKS_BUNDLE_(TARGET|ENV)=PROD([^A-Z_]|$)' && refuse RULE-PROD-DEPLOY "deploy to prod"
exit 0
