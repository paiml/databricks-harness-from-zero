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
   season (0 to 3), ordered by season. The columns, in this order, are:
   `season_idx, matches, mean_goals, goals_delta_vs_2008, draw_share, draw_delta_vs_2008`.
   `matches` is the match count. `mean_goals` is the mean of home plus away
   goals per match. `draw_share` is the share of matches that end level. Each
   delta is the season value minus the season 0 value. Round every decimal to
   4 places.
3. Check it: `make c6-lab3-check LAB3=season_drift.sql`. The check compares the
   header and every row with `tests/c6/lab3_expected.csv`.

The reference answer is `notebooks/c6_season_drift.sql`. Read it only after you
have your own version.

## Expected output

Starter file (not yet written):

Starter file (no statement yet):

```
c6 lab 3 FAIL: columns are [], expected [season_idx,matches,mean_goals,goals_delta_vs_2008,draw_share,draw_delta_vs_2008]
```

A query that returns only the season list:

```
c6 lab 3 FAIL: columns are [season_idx], expected [season_idx,matches,mean_goals,goals_delta_vs_2008,draw_share,draw_delta_vs_2008]
```

Correct file:

```
c6 lab 3 OK: output matches tests/c6/lab3_expected.csv (4 rows, fixtures/match.csv via duckdb)
```

The row for season 0 has both deltas at 0.0. The season 1 goals delta is 0.3778. The check runs your SQL in
duckdb against the fixture. It does not run on Databricks.
