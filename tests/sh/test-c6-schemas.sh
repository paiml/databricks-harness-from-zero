#!/bin/sh
# The demos may run in a workspace that already has data. This test reads the text of every .sql file under notebooks, src
# and lab, statement by statement. A statement ends at a semicolon or at the end of a cell. It must be a read, or one of:
#   CREATE SCHEMA IF NOT EXISTS, CREATE VOLUME IF NOT EXISTS, CREATE OR REPLACE TABLE ... AS SELECT, SHOW GRANTS ON TABLE,
#   and GRANT or REVOKE of SELECT ON TABLE for `account users`, each on harness_sales or harness_soccer.
# A read starts with SELECT or WITH and holds no word that writes. What could hide a statement from this test is refused:
# a MAGIC line, a block comment, and a -- after a quote on the same line, unless that
# quote is the only one before it and comes right after a -. It also refuses some ordinary reads: one with a word
# that writes in a text, such as 'insert', and one with the function replace().
# The old names are refused in every file a learner runs, reads or types for C6, in any letter case, with or without backticks:
#   soccer_lab anywhere as a word; sales before a dot or a slash, after workspace and a dot, and after SCHEMA or DATABASE, with
#   or without IF EXISTS or IF NOT EXISTS; and USE sales or IN sales when a semicolon follows.
# Not caught: a statement hidden by a text that starts right after a -, as in SELECT -'--', or by a text over two lines whose
# second line starts with --; what a function does; an old name
# on another line than the word before it, or after a tab; and the word sales in prose. The SQL is not run.
# Then faults are planted in a copy, and each must be refused. Run from the repo root.
set -u
fail=0
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
own='(harness_sales|harness_soccer)'

# One statement per line, in lower case, without comments and without extra spaces.
statements() {
  sed -e 's/^ *-- *COMMAND -*.*/;/' -e 's/--.*//' "$1" | tr 'A-Z\n\t\r' 'a-z   ' | tr ';' '\n' | sed -e 's/  */ /g' -e 's/^ //' -e 's/ $//' | grep .
}
writes='insert|overwrite|update|delete|merge|copy|create|replace|alter|drop|undrop|truncate|grant|revoke|call|execute|restore|optimize|vacuum|into'

# problems ROOT: one line per problem in the files under ROOT.
problems() {
  (cd "$1" && find notebooks src lab docs fixtures scripts contracts tests/c6 CLAUDE.md -type f) | while IFS= read -r f; do
    tr -d '`' < "$1/$f" | grep -inE '(^|[^a-z0-9_])(soccer_lab([^a-z0-9_]|$)|sales *[./]|workspace *[.] *sales([^a-z0-9_]|$)|(schema|database) +(if +(not +)?exists +)?sales([^a-z0-9_]|$)|(use|in) +sales *;)' \
      | sed "s|^|old schema name: $f:|"
  done
  find "$1/notebooks" "$1/src" "$1/lab" -name '*.sql' | while IFS= read -r f; do
    grep -niE "^ *-- *MAGIC|/[*]|^[^-]*(-[^-]+)*['\"\`].*--" "$f" | sed "s|^|$(basename "$f") has text that can hide a statement: |"
    statements "$f" | awk -v writes="(^|[^a-z0-9_])($writes)([^a-z0-9_]|\$)" '!(/^(select|with) / && $0 !~ writes)' \
      | grep -vE "^show grants on table ${own}[.][a-z_]+$" \
      | grep -vE "^(create schema if not exists $own|create volume if not exists workspace[.]${own}[.]raw)$" \
      | grep -vE "^create or replace table ${own}[.][a-z_]+ as select " \
      | grep -vE "^(grant select on table ${own}[.][a-z_]+ to|revoke select on table ${own}[.][a-z_]+ from) \`account users\`$" \
      | sed "s|^|$(basename "$f") writes outside the demo schemas, or in a way not listed here: |"
  done
}

problems . > "$tmp/found"
while read -r p; do bad "$p"; done < "$tmp/found"

# refuse FILE LINE: with LINE added to FILE in a copy, there must be a problem that was not there before.
planted=0
refuse() {
  planted=$((planted + 1))
  cp "$tmp/copy/$1" "$tmp/save"; printf '%s\n' "$2" >> "$tmp/copy/$1"
  [ "$(problems "$tmp/copy" | wc -l)" -gt "$(wc -l < "$tmp/found")" ] || bad "planted fault not refused in $1: $2"
  cp "$tmp/save" "$tmp/copy/$1"
}
mkdir -p "$tmp/copy/tests" && cp -R notebooks src lab docs fixtures scripts contracts CLAUDE.md "$tmp/copy" && cp -R tests/c6 "$tmp/copy/tests" || exit 1
setup=notebooks/c6_setup_orders.sql
refuse $setup 'CREATE OR REPLACE TABLE sales.orders AS SELECT 1;'
refuse $setup 'CREATE OR REPLACE TABLE default.orders AS SELECT 1;'
refuse $setup 'CREATE OR REPLACE TABLE my_harness_sales.orders AS SELECT 1;'
refuse $setup 'CREATE OR REPLACE TABLE harness_sales_old.orders AS SELECT 1;'
refuse $setup 'create  or replace
  table other.orders as select 1;'
refuse $setup 'CREATE SCHEMA IF NOT EXISTS sales;'
refuse $setup 'CREATE VOLUME IF NOT EXISTS workspace.soccer_lab.raw;'
refuse $setup 'DROP SCHEMA harness_sales CASCADE;'
refuse notebooks/c6_grants.sql 'GRANT SELECT ON SCHEMA harness_sales TO `account users`;'
refuse notebooks/c6_grants.sql 'GRANT SELECT ON TABLE harness_sales.orders TO `someone else`;'
refuse notebooks/c6_grants.sql 'SHOW GRANTS ON TABLE other.orders;'
refuse src/sql/daily_totals.sql 'DELETE FROM harness_sales.orders;'
refuse lab/c6/lab2/README.md 'Read `soccer_lab.match_clean`.'
refuse docs/c6/RUN-ON-DATABRICKS.md 'Upload to /Volumes/workspace/sales/raw/orders.csv.'
# A cell ends a statement too, WITH can come before a write, and a MAGIC line is run.
refuse $setup '-- COMMAND ----------
SELECT 1

-- COMMAND ----------

DROP SCHEMA main CASCADE'
refuse $setup 'WITH x AS (SELECT 1 AS a) INSERT OVERWRITE main.orders SELECT a FROM x;'
refuse $setup 'WITH x AS (SELECT 1 AS a) INSERT INTO default.orders SELECT a FROM x;'
refuse $setup '-- COMMAND ----------

-- MAGIC %sql
-- MAGIC DROP SCHEMA main CASCADE'
# Text that could hide a statement from this test.
refuse $setup "SELECT '--'; DROP SCHEMA main CASCADE;"
refuse $setup '/* -- */ DROP SCHEMA main CASCADE;'
# The old names in other spellings.
refuse lab/c6/lab2/README.md 'Read `sales`.`orders`.'
refuse lab/c6/lab2/README.md 'Read SALES.Orders.'
refuse lab/c6/lab2/README.md 'Read `Soccer_Lab`.`match_clean`.'
refuse lab/c6/lab2/README.md 'USE sales;'
refuse lab/c6/lab2/README.md 'DROP SCHEMA IF EXISTS sales'
refuse docs/c6/RUN-ON-DATABRICKS.md 'Run `DROP DATABASE IF EXISTS sales` first.'
refuse docs/c6/RUN-ON-DATABRICKS.md 'CREATE  DATABASE IF NOT EXISTS `sales`'
refuse docs/c6/RUN-ON-DATABRICKS.md 'describe database Sales'
refuse lab/c6/lab2/README.md 'SHOW TABLES IN sales;'
refuse lab/c6/lab2/README.md 'Look in `workspace`.`sales` for it.'

[ "$fail" -eq 0 ] || { echo "c6 schemas: $fail failure(s)"; exit 1; }
echo "c6 schemas OK: every statement reads, or writes to harness_sales or harness_soccer; $planted planted faults refused"
