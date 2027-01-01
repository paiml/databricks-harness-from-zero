---
name: deploy-dev
description: Validate the Databricks bundle, then deploy it to the dev target only. Use when asked to deploy a change to the dev workspace.
effort: medium
---

# Deploy to dev

Runs `scripts/deploy_dev.sh`. It never deploys to any other target.

1. Run `sh scripts/deploy_dev.sh --dry-run` first and show its three lines (validate, deploy, receipt).
2. Run `sh scripts/deploy_dev.sh` for the real run. It runs `databricks bundle validate -t dev`, then
   `databricks bundle deploy -t dev`. The first failed step stops the run; deploy is not attempted if
   validate fails.
3. Report the final `receipt:` line (target, exit code, seconds) as the result.

Checks: validate must exit 0 before deploy starts; the target is always `dev`.
VERIFY: bundle target names and the dev-only convention (docs.databricks.com/en/dev-tools/bundles/index.html).
VERIFY: skills load on demand (code.claude.com/docs/en/skills).
