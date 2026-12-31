-- Databricks notebook source
-- W5: assert_true(expr, msg) returns NULL, no error, when expr is true, and raises msg as an error when it is false.
-- clean_gate must return NULL with no error on soccer_lab.match_clean. planted_gate must raise 'negative goals' on soccer_lab.match_planted.
-- Not executed on Databricks by this repo.

-- COMMAND ----------

SELECT assert_true(count(*) = 0, 'negative goals') AS clean_gate
FROM soccer_lab.match_clean
WHERE home_team_goal < 0 OR away_team_goal < 0;

-- COMMAND ----------

SELECT assert_true(count(*) = 0, 'negative goals') AS planted_gate
FROM soccer_lab.match_planted
WHERE home_team_goal < 0 OR away_team_goal < 0;
