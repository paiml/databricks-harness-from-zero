# Project rules (Claude Code)

- Dev target only: `databricks bundle validate -t dev` and `databricks bundle deploy -t dev`. VERIFY
- Never run `databricks bundle deploy -t prod`. Prod is not a session target. VERIFY
- Sandbox table: `harness_sales.orders`, the table `src/sql/daily_totals.sql` reads. Do not write elsewhere. VERIFY
- Run the gate with `make gate` before you say a change is done.
- Auth lives in the Databricks CLI profile, and nowhere in these files. VERIFY
- Code is R (base only) and SQL. No Python.
- Contract-first: to change what a hook or script does, change its contract in `contracts/`, then the test, then the code.
