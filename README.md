# databricks-harness-from-zero

Demo repo for the course **Claude Code Harness Engineering for Databricks**.

The app is a small orders summary over a CC0 fixture (`fixtures/orders.csv`). It is
written in base R and SQL, and it runs offline: no Databricks account is needed for the
graded path. The point of the repo is the harness around it.

## One commit per lesson

Each lesson is one commit, lightweight-tagged `L01` .. `L12`. A tag is only placed when
its gate is green. Each tag adds one harness layer on top of the last.

```
git checkout L01     # the bare bundle, no harness
git diff --stat L01 L06
```

## Gate

```
make gate     # fmt, lint, test, contract
```

- `fmt`: every R source parses (no R formatter is installed in the build environment).
- `lint`: no tabs or trailing whitespace in `src/`, `tests/`, `scripts/`.
- `test`: base-R expectations in `tests/test-*.R`.
- `contract`: every `contracts/*.yaml` validates with `pv validate` (from L08).

A pull request must also pass these in the CI job `gate`. CI runs the two scripts of `make test-ci-checks` directly, each as its own step, and
each of the other commands as one step:

- `make json-check`: every tracked JSON file is one strict JSON document (`node`).
- `make contract-shapes`: the contracts keep to their vocabulary and SHACL shapes (`pv`).
- `make test-ci-checks` runs two scripts. `tests/sh/test-ci-checks.sh`: each of these checks fails on a planted fault (`node`, `pv`, `pmat`).
  `tests/sh/test-gate-demo.sh`: the two runs of lesson 1.1.5 against their stored output. In CI the first run is the one of the `make gate` step.
- `make comply`: the repo checks of `pmat`. Two of them are off; `.pmat.yaml` says which and why.

## Data

`fixtures/orders.csv` is synthetic CC0 data. See `DATA-LICENSE.md`.

## Licence

Code: MIT. See `LICENSE`.
