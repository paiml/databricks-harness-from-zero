#!/bin/sh
# PreToolUse guard. Claude Code runs this before each tool call and passes the call as JSON on stdin.
# Exit 2 refuses the call; the reason goes to stderr. Non-JSON input is refused (fail closed).
# L11: every refusal is appended to $REFUSAL_LOG (default .claude/refusals.log) as
# time, rule id, first 80 bytes of the command. Logging never changes the exit code.
input=$(cat)
subject=$input
log_refusal() {
  printf '%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" \
    "$(printf '%s' "$subject" | head -c 80 | tr '\n\t' '  ')" >> "${REFUSAL_LOG:-.claude/refusals.log}" 2>/dev/null || true
  echo "refused: $2" >&2
  exit 2
}
if ! printf '%s' "$input" | jq -e . > /dev/null 2>&1; then
  log_refusal RULE-JSON "hook input is not JSON (fail closed)"
fi
subject=$(printf '%s' "$input" | jq -r 'if .tool_name == "Bash" then (.tool_input.command // "" | tostring) else ((.tool_input.query // .tool_input.sql // "") | tostring) end')
refuse() { log_refusal "$1" "$2"; }
# Command checks read the Bash command only. SQL checks read the Bash command, or every string in any other tool input.
# File content (Write, Edit, MultiEdit, NotebookEdit) is never scanned, so a doc that mentions DROP is not refused.
cmd=$(printf '%s' "$input" | jq -r 'if .tool_name == "Bash" then (.tool_input.command // "" | tostring) else "" end | ascii_upcase')
sql=$(printf '%s' "$input" | jq -r 'if .tool_name == "Bash" then (.tool_input.command // "" | tostring) elif ((.tool_name // "") | test("^(Write|Edit|MultiEdit|NotebookEdit)$")) then "" else ([.tool_input | .. | strings] | join(" ")) end | ascii_upcase') || refuse RULE-JSON "guard could not read the call"
# Plain copies, so a split word is still found. Command: no quotes or backslashes, one command per line. SQL: no comments or line breaks.
plain_cmd=$(printf '%s' "$cmd" | jq -Rrs 'gsub("\\\\\n|[\"\u0027\\\\]"; "") | gsub("\n\\s*-"; " -") | gsub("[;&|]"; "\n") | gsub("[ \t\r]+"; " ")') || refuse RULE-JSON "guard could not read the command"
plain_sql=$(printf '%s' "$sql" | jq -Rrs 'gsub("(?s)/\\*.*?\\*/"; " ") | gsub("(?<word>DROP|DELETE)(\\s*--[^\n]*\n)+"; .word + " ") | gsub("\\\\+[NRT]|\\s+"; " ")') || refuse RULE-JSON "guard could not read the SQL"
printf '%s\n' "$sql" "$plain_sql" | grep -Eq '(^|[^A-Z_])DROP[[:space:]]' && refuse RULE-SQL-DROP "DROP statement"
printf '%s\n' "$sql" "$plain_sql" | grep -Eq 'DELETE[[:space:]]+FROM' && refuse RULE-SQL-DELETE "DELETE FROM statement"
printf '%s' "$sql" | grep -Eq '(^|[^A-Z_])(INSERT|UPDATE|MERGE|TRUNCATE|ALTER|GRANT|REVOKE)[[:space:]]' && refuse RULE-SQL-WRITE "write or grant statement"
printf '%s' "$sql" | grep -Eq 'CREATE[[:space:]]+(TABLE|FUNCTION|SCHEMA|VIEW)' && refuse RULE-SQL-CREATE "CREATE statement"
printf '%s\n' "$cmd" "$plain_cmd" | grep -Eq 'DATABRICKS.*(DELETE|DESTROY)' && refuse RULE-CLI-DELETE "databricks delete or destroy"
# Prod deploy: as typed, then a target flag anywhere in the deploy command, then a target variable set anywhere in the call.
printf '%s' "$cmd" | grep -Eq "BUNDLE[[:space:]]+DEPLOY.*(-T|--TARGET)([[:space:]]+|=)?[\"']?PROD([^A-Z_]|\$)" && refuse RULE-PROD-DEPLOY "deploy to prod"
deploys=$(printf '%s' "$plain_cmd" | grep -E 'BUNDLE( -[^ ]+( [^ -][^ ]*)?)* DEPLOY')
printf '%s' "$deploys" | grep -Eq ' (-T|--TARGET|-E|--ENVIRONMENT)[ =]*PROD([^A-Z_]|$)' && refuse RULE-PROD-DEPLOY "deploy to prod"
[ -n "$deploys" ] && printf '%s' "$plain_cmd" | grep -Eq 'DATABRICKS_BUNDLE_(TARGET|ENV)=PROD([^A-Z_]|$)' && refuse RULE-PROD-DEPLOY "deploy to prod"
exit 0
