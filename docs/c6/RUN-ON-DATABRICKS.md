# Run the lesson demos

**Not run on Databricks yet.** The SQL is checked in duckdb on the fixtures in this repo. The page demos, the grants and the
secret can only be checked in a workspace. This line changes only after someone has followed this page there.

All data is synthetic and CC0: `fixtures/orders.csv` and `fixtures/match.csv`.

## Set up once

1. Import the notebooks in `notebooks/`, `src/sql/gate_expectations.sql` and `src/sql/daily_totals.sql`. They work with Databricks Free Edition; it has no R,
   so the R lesson (1.3.4) runs in a terminal.
2. Run `c6_setup_orders.sql` and `c6_setup_soccer_lab.sql`. Each says which file to upload and when.
3. The catalog is `workspace`. If yours has another name, change it in the Volume paths and in `CREATE VOLUME`, and make it the current catalog.
4. For the terminal demos: clone this repo, then `make gate` (needs R with `covr`, `duckdb`, `jq`, `node` and `pv`). It must pass before you record.

Before any recording: the screen shows no email address, workspace address or token.

## Demos in the browser

### 1.1.3 The dev target in the tree
Terminal, then browser. `databricks.yml` names the target. `databricks bundle validate -t dev`, `databricks bundle deploy -t dev`, then open the workspace tree.
**Check:** the deployed path holds `dev`. The path also holds your user name, which can be an email address: hide it.
**Reset:** `databricks bundle destroy -t dev`.

### 1.2.3 Grants match the tool list
`c6_grants.sql`: grant, then show. **Check:** `SELECT` for the group, no `MODIFY`, no `ALL PRIVILEGES`. The principal column can
show an email address: hide it. **Reset:** the last cell.

### 1.2.5 Read before you write
`src/sql/daily_totals.sql`. **Check:** `tests/c6/daily_totals_expected.csv`, four days.

### 1.3.3 Each save is a revision
`c6_stage_units.sql`. Open the version history, save now, change the comment, save again, compare, restore.
**Check:** two saved versions. **Reset:** restore the first one.

### 2.1.3 Expectations that fail loudly
`gate_expectations.sql`. **Check:** `clean_gate` shows null and no error; `planted_gate` fails with `negative goals`.

### 2.2.3 Secrets stay in the scope
Off camera, in a terminal, with a dummy value and never a real one:

```
databricks secrets create-scope harness-demo
databricks secrets put-secret harness-demo demo-key --string-value not-a-real-secret
```

Then run `c6_secret_redaction.sql`. **Check:** the cell shows `[REDACTED]`. If it shows the dummy value, stop and report it.
**Reset:** `databricks secrets delete-scope harness-demo`.

### 3.1.4 Score on seasons never seen
`c6_heldout.sql`. **Check:** `tests/c6/lab2_expected.csv`, three seasons of 90 matches.

### 3.2.3 Drift, season by season
`c6_season_drift.sql`. **Check:** `tests/c6/lab3_expected.csv`, four seasons.

## Demos in the terminal

Expected output: `tests/c6/terminal_expected.txt`, and `tests/c6/gate_expected.txt` for 1.1.5. The test scripts below, except the lab check of 2.1.5, print one line per check, then the total.

### 1.1.5 make gate, with and without
The first `make gate` runs the five checks on the `gate` line of the `Makefile`, the second the four at tag `L01`. Start in the folder of this repo:

```
grep '^gate:' Makefile
make -s gate; echo "exit code $?"
git worktree add ../gate-L01 L01
cd ../gate-L01
grep '^gate:' Makefile
make -s gate; echo "exit code $?"
```

**Check:** `tests/c6/gate_expected.txt`, compared by `tests/sh/test-gate-demo.sh`. `git` and `make` can add lines of their own.
**Wait:** the first gate takes about three minutes, the second a second or two. Each line appears when its test ends, and the longest wait
is before the line `contract OK: pv validates`. A film can cut there: stay on `coverage OK`, go on at `contract OK`.
**Reset:** `cd -`, then `git worktree remove ../gate-L01`.

### 1.2.4 Allow, ask, deny
`sh tests/sh/test-permissions.sh`

### 1.3.4 One stage, one test
`Rscript tests/run.R`

### 1.3.5 A worktree holds one attempt
`sh tests/sh/test-worktree.sh`

### 2.1.5 Red on a planted bad case
`make -s lab-check`, then `make -s lab-check HOOK=lab/starter/.claude/hooks/pre_tool_use_guard.sh`. The second must fail.

### 2.2.4 The hook refuses destructive SQL
`sh tests/sh/test-harness-hook.sh`

### 3.1.5 Coverage is a gate number
`make -s gate-coverage`

### 3.2.5 Dev only, refused elsewhere
`sh tests/sh/test-deploy-dev.sh`
