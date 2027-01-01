# C6 lab 2: a held-out test by season

## Goal

Score each season after the first one using only the seasons before it. A
random split would let the model see the future. Here the test season is
always later than everything the prediction uses.

## Data

`harness_soccer.match_clean` is the synthetic match table from `fixtures/match.csv`
(see `fixtures/NOTICE`). It has no date column. Use `season_idx` for time order:
0 is 2008/2009, and the data runs to 3.

## Steps

1. Copy the starter: `cp lab/c6/lab2/starter/heldout.sql heldout.sql`.
2. Write one SELECT over `harness_soccer.match_clean` that returns one row per test
   season, from season 1 on, ordered by season. Season 0 has no prior season, so
   it must not appear. The columns, in this order, are:
   `test_season, matches, predictor_accuracy, baseline_accuracy, measure`.
   Round each accuracy and the measure to 4 decimal places. The predictor says
   the home side wins when its wins in all earlier seasons combined are more than
   its losses in those seasons. A tie predicts no home win. The baseline says the home side always wins. The measure is the
   predictor accuracy minus the baseline accuracy.
3. Check it: `make c6-lab2-check LAB2=heldout.sql`. The check compares the header
   and every row with `tests/c6/lab2_expected.csv`.

The reference answer is `notebooks/c6_heldout.sql`. Read it only after you have
your own version.

## Expected output

Starter file (no statement yet):

```
c6 lab 2 FAIL: columns are [], expected [test_season,matches,predictor_accuracy,baseline_accuracy,measure]
```

A query that returns the wrong columns:

```
c6 lab 2 FAIL: columns are [season_idx], expected [test_season,matches,predictor_accuracy,baseline_accuracy,measure]
```

Correct file:

```
c6 lab 2 OK: output matches tests/c6/lab2_expected.csv (3 rows, fixtures/match.csv via duckdb)
```

The check runs your SQL in duckdb against the fixture. It is the same
statement you would run in Databricks, reduced to the parts duckdb shares with
Databricks SQL. It does not run on Databricks.
