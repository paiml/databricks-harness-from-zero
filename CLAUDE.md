# Project rules (Claude Code)

- Dev target only: `databricks bundle validate -t dev` and `databricks bundle deploy -t dev`.
- Never run `databricks bundle deploy -t prod`. Prod is not a session target.
- Sandbox catalog and schema: `dev_sandbox.orders_demo`. Do not write elsewhere.
- Run the gate with `make gate` before you say a change is done.
- Auth lives in the Databricks CLI profile, and nowhere in these files.
- Code is R (base only) and SQL. No Python.
