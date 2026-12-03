#!/bin/sh
# PreToolUse guard. Claude Code runs this before each tool call and passes the call as JSON on stdin.
# Exit 2 refuses the call; the reason goes to stderr. Non-JSON input is refused (fail closed).
input=$(cat)
if ! printf '%s' "$input" | jq -e . > /dev/null 2>&1; then
  echo "refused: hook input is not JSON (fail closed)" >&2
  exit 2
fi
# Command checks read the Bash command only. SQL checks read the Bash command or a SQL query field.
# File content (Write, Edit) is never scanned, so a doc that mentions DROP is not refused.
cmd=$(printf '%s' "$input" | jq -r 'if .tool_name == "Bash" then (.tool_input.command // "" | tostring) else "" end' | tr 'a-z' 'A-Z')
sql=$(printf '%s' "$input" | jq -r 'if .tool_name == "Bash" then (.tool_input.command // "" | tostring) else ((.tool_input.query // "" | tostring) + " " + (.tool_input.sql // "" | tostring)) end' | tr 'a-z' 'A-Z')
refuse() { echo "refused: $1" >&2; exit 2; }
printf '%s' "$sql" | grep -Eq '(^|[^A-Z_])DROP[[:space:]]' && refuse "DROP statement"
printf '%s' "$sql" | grep -Eq 'DELETE[[:space:]]+FROM' && refuse "DELETE FROM statement"
printf '%s' "$sql" | grep -Eq '(^|[^A-Z_])(INSERT|UPDATE|MERGE|TRUNCATE|ALTER|GRANT|REVOKE)[[:space:]]' && refuse "write or grant statement"
printf '%s' "$sql" | grep -Eq 'CREATE[[:space:]]+(TABLE|FUNCTION|SCHEMA|VIEW)' && refuse "CREATE statement"
printf '%s' "$cmd" | grep -Eq 'DATABRICKS.*(DELETE|DESTROY)' && refuse "databricks delete or destroy"
printf '%s' "$cmd" | grep -Eq 'BUNDLE[[:space:]]+DEPLOY.*(-T|--TARGET)([[:space:]]+|=)PROD([^A-Z_]|$)' && refuse "deploy to prod"
exit 0
