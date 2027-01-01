# Lab 1: Map the harness for one stage

## Goal

Pick one stage of the pipeline and write its harness map: what it may use, what it reads, what checks it lacks, and what it records.

The stage is `src/sql/daily_totals.sql`. It reads the repo's sandbox table `harness_sales.orders` (fixture `fixtures/orders.csv`, CC0) and writes one row per day.

## Steps

1. Read the stage: `cat src/sql/daily_totals.sql`.
2. Copy the starter map: `cp lab/c6/lab1/starter/harness-map.md harness-map.md`.
3. Fill in the four rows of the table. Each row needs one line of text in its second cell:
   - **Tools it may use**: the query engine and the table names the stage may touch.
   - **Context it reads**: the files and tables an agent loads before it runs.
   - **Checks it lacks**: a check that would catch a bad row and is not present.
   - **Record it writes**: the output and where it lands.
4. Run the check (below). Fix any row it names, and run it again until it passes.

## Check

```
make c6-lab1-check
```

This runs `sh scripts/c6_lab1_check.sh harness-map.md`. It checks that the file exists, names `src/sql/daily_totals.sql`, has a line naming `harness_sales.orders`, and has at least 12 characters in each of the four rows. A cell shorter than 12 characters, such as `x`, does not pass. The check measures length only; it does not judge the content.

## Expected output

Against the untouched starter (the script takes the map path as its argument):

```
sh scripts/c6_lab1_check.sh lab/c6/lab1/starter/harness-map.md
c6 lab 1 FAIL: 0 of 4 rows filled with at least 12 characters in lab/c6/lab1/starter/harness-map.md (short or empty: Tools it may use, Context it reads, Checks it lacks, Record it writes)
```

Against a map where the rows are filler (for example `x`):

```
c6 lab 1 FAIL: 0 of 4 rows filled with at least 12 characters in harness-map.md (short or empty: Tools it may use, Context it reads, Checks it lacks, Record it writes)
```

Against your filled `harness-map.md`:

```
c6 lab 1 OK: 4 of 4 rows filled, stage named (harness-map.md)
```

## Notes

- The check reads only the map text. It does not run SQL. Running the stage on Databricks Free Edition is a separate step; this lab's local gate does not execute it.
- The Databricks notebook version of this stage is `notebooks/c6_stage_units.sql`. It has the same query as `src/sql/daily_totals.sql`, and `sh tests/sh/test-c6-lab1.sh` checks that.
