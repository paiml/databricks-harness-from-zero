# Team rollout checklist

Roll the harness out to a team one repo at a time. Every item is a check you can run; none is a judgement.
Confirm each item in the repo before you hand it to a teammate.

- [ ] CLAUDE.md is under its size budget and names only workspace facts (`make gate`, L02). VERIFY
- [ ] Permissions table: `.claude/settings.json` allows validate, asks for deploy, denies prod (`make test`, L03). VERIFY
- [ ] PreToolUse hook: `sh tests/sh/test-harness-hook.sh` is green; prod deploy and DROP are refused (L05). VERIFY
- [ ] Stop hook: the suite must be green before Claude stops (`sh tests/sh/test-stop-hook.sh`, L06). VERIFY
- [ ] Coverage at 100 percent: `make gate-coverage` exits 0 (covr, L07). VERIFY
- [ ] Contract validates: `sh scripts/contract.sh` prints contract OK for every contract, and every FALSIFY id has a test (L08). VERIFY
- [ ] Dev-only deploy skill (`deploy-dev`): `sh scripts/deploy_dev.sh --dry-run` prints validate, deploy dev and a receipt (L09).
- [ ] Read-only UC reviewer: its tools line has no Bash, Write or Edit (L10). Live run receipt: UNKNOWN until run. VERIFY
- [ ] Refusal log reviewed weekly: `sh scripts/report.sh` (L11). VERIFY
- [ ] Lab check: `make lab-check` exits 0 on the harness hook, and non-zero on the starter.

The lab starts from `lab/starter`, a hook with the prod-deploy rule removed. Learners add the rule back
and show that `databricks bundle deploy -t prod` exits 2. See `lab/README.md`.
