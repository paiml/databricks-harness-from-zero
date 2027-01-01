-- Databricks notebook source
-- W5: assert_true(expr, msg) returns NULL, no error, when expr is true, and raises msg as an error when it is false.
-- clean_gate must return NULL with no error on harness_soccer.match_clean. planted_gate must raise 'negative goals' on harness_soccer.match_planted.
-- Whether this was run on Databricks: see docs/c6/RUN-ON-DATABRICKS.md.

-- COMMAND ----------

SELECT assert_true(count(*) = 0, 'negative goals') AS clean_gate
FROM harness_soccer.match_clean
WHERE home_team_goal < 0 OR away_team_goal < 0;

-- COMMAND ----------

SELECT assert_true(count(*) = 0, 'negative goals') AS planted_gate
FROM harness_soccer.match_planted
WHERE home_team_goal < 0 OR away_team_goal < 0;
