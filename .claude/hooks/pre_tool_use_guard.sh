#!/bin/sh
# PreToolUse guard. Claude Code runs this before each tool call and passes the call as JSON on stdin.
# Exit 2 refuses the call; the reason goes to stderr. Non-JSON input is refused (fail closed).
input=$(cat)
if ! printf '%s' "$input" | jq -e . > /dev/null 2>&1; then
  echo "refused: hook input is not JSON (fail closed)" >&2
  exit 2
fi
text=$(printf '%s' "$input" | jq -r '.tool_input | tostring' | tr 'a-z' 'A-Z')
refuse() { echo "refused: $1" >&2; exit 2; }
printf '%s' "$text" | grep -Eq '(^|[^A-Z_])DROP[[:space:]]' && refuse "DROP statement"
printf '%s' "$text" | grep -Eq 'DELETE[[:space:]]+FROM' && refuse "DELETE FROM statement"
printf '%s' "$text" | grep -Eq '(^|[^A-Z_])(INSERT|UPDATE|MERGE|TRUNCATE|ALTER|GRANT|REVOKE)[[:space:]]' && refuse "write or grant statement"
printf '%s' "$text" | grep -Eq 'CREATE[[:space:]]+(TABLE|FUNCTION|SCHEMA|VIEW)' && refuse "CREATE statement"
printf '%s' "$text" | grep -Eq 'DATABRICKS.*(DELETE|DESTROY)' && refuse "databricks delete or destroy"
printf '%s' "$text" | grep -Eq 'BUNDLE[[:space:]]+DEPLOY.*(-T|--TARGET)([[:space:]]+|=)PROD([^A-Z_]|$)' && refuse "deploy to prod"
exit 0
