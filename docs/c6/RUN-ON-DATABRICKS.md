# Run the lesson demos

**Run on Databricks Free Edition:** 1.1.3 (2027-01-01, c25f112), 1.2.3 (2027-01-01, c25f112), 1.2.5 (2027-01-01, c25f112), 1.3.3 (2027-01-01, 4f7703b), 2.1.3 (2027-01-01, c25f112), 2.2.3 (2027-01-01, c25f112), 3.1.4 (2027-01-01, c25f112), 3.2.3 (2027-01-01, c25f112).
Each run is listed with its date and commit, and with what was seen in `contracts/demos/lesson-demos.json`. Of the resets, only the one of 1.3.3 was run.
The terminal demos and the labs were not run there. The SQL is also checked in duckdb on the fixtures in this repo.

All data is synthetic and CC0: `fixtures/orders.csv` and `fixtures/match.csv`.

## Set up once

1. Import the notebooks in `notebooks/`, `src/sql/gate_expectations.sql` and `src/sql/daily_totals.sql`. They work with Databricks Free Edition; it has no R,
   so the R lesson (1.3.4) runs in a terminal.
2. Run `c6_setup_orders.sql` and `c6_setup_soccer.sql`. Each says which file to upload and when. They make the schemas `harness_sales` and
   `harness_soccer` and replace the tables of the demos in them. If your workspace already has a schema with one of these names, stop and pick another name.
3. The catalog is `workspace`. If yours has another name, change it in the Volume paths and in `CREATE VOLUME`, and make it the current catalog.
4. For the terminal demos: clone this repo, then `make gate` (needs R with `covr`, `duckdb`, `jq`, `node` and `pv`). It must pass before you record.

Before any recording: the screen shows no email address, workspace address or token. Close the terminal panel when the demo does not use it:
its first prompt holds your user name.

## Demos in the browser

### 1.1.3 The dev target in the tree
Import `databricks.yml` too, into the same folder as the notebooks. It names the target. Open a notebook from that folder, connect it to
Serverless and open the terminal at the bottom of the page. The `databricks` command is there and is already signed in.

Off camera, go to that folder in the terminal, then take the folder name out of the prompt and the colours out of `grep`:

```
PS1='$ '; unalias grep; clear
```

On camera, validate and deploy. `sed` prints `<you>` in place of your user name, which is an email address, also where a web
address writes its `@` as `%40`, and keeps every line. So warnings and errors of validate still show. If the last line is not `Validation OK!`,
stop, read them and discard the take: an error can show the address of your workspace, and `sed` does not hide that.
With `-o json` the deploy does not print the path, which holds it too:

```
databricks bundle validate -t dev 2>&1 | sed -E 's/[[:alnum:]._%+-]+(@|%40)[[:alnum:].-]+/<you>/g'
databricks bundle deploy -t dev -o json
```

Then show where it went. This prints the deployed path from `.bundle` on:

```
databricks bundle summary -t dev -o json | grep -o '[.]bundle/.*/dev"'
```

Last, look at the same path in the tree: the Workspace panel on the left of the notebook, focused on `.bundle` before you record. Open
`databricks_harness_from_zero`, then `dev`. Keep the pointer off the folders: a card with your user name opens when it rests on one.

**Check:** `Target: dev` and `Validation OK!`; `Files: 0 uploaded`; the path ends in `dev`; the tree shows `artifacts`, `files` and `state` under `dev`.
`files` is empty. In the workspace the deployment is source-linked: it points at your files where they are and makes no copy. This bundle has no jobs or
other resources, so the deploy makes the folder for the target and nothing else.
**Reset:** `databricks bundle destroy -t dev`.

### 1.2.3 Grants match the tool list
`c6_grants.sql`: grant, then show. The grant is on `harness_sales.orders` only. **Check:** `SELECT` for the group `account users`, no `MODIFY`,
no `ALL PRIVILEGES`. On Free Edition the group was the only row. A principal can be an email address: if yours shows one, hide it. **Reset:** the last cell.

### 1.2.5 Read before you write
`src/sql/daily_totals.sql`. It opens as a file with a Run button. **Check:** `tests/c6/daily_totals_expected.csv`, four days.

### 1.3.3 Each save is a revision
`c6_stage_units.sql`. Open the version history and save now. Change the line `FROM harness_sales.orders` to
`FROM harness_sales.orders WHERE amount > 8`. Save again and select the newest version: each version is compared with the one before it.
Then select the first saved version and restore it. The list shows the name of the author.
**Check:** two saved versions, and the compare shows that one line. **Reset:** restore the first one.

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
