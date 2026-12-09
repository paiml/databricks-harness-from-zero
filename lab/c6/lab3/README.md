# C6 lab 3: season drift against a fixed reference

## Goal

Measure how far each season has moved from a fixed reference season. A drift
check compares every season to the same baseline, not to the season before it.
Comparing each season to the one before it hides slow change.

## Data

`soccer_lab.match_clean` is the synthetic match table from `fixtures/match.csv`
(see `fixtures/NOTICE`). The reference is `season_idx` 0 (2008/2009).

## Steps

1. Copy the starter: `cp lab/c6/lab3/starter/season_drift.sql season_drift.sql`.
2. Write one SELECT over `soccer_lab.match_clean` that returns one row per
   season (0 to 3) with a column named `season_idx`. Compute the mean goals per
   match and the draw share for each season. Show each as a delta against
   season 0.
3. Check it: `make c6-lab3-check LAB3=season_drift.sql`.

The reference answer is `notebooks/c6_season_drift.sql`. Read it only after you
have your own version.

## Expected output

Starter file (not yet written):

```
c6 lab 3 FAIL: 0 rows, expected 4
```

Correct file:

```
c6 lab 3 OK: 4 rows, first season 0 (fixtures/match.csv via duckdb)
```

The reference row for season 0 has both deltas at 0. The check runs your SQL in
duckdb against the fixture. It does not run on Databricks.
