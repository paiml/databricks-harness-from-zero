-- Databricks notebook source
-- Setup for schema soccer_lab: the Match table of the synthetic CC0 generator (fixtures/match.csv, see fixtures/NOTICE).
-- Run the schema cell and the volume cell. Then, by hand, upload fixtures/match.csv to /Volumes/workspace/soccer_lab/raw/match.csv in Catalog Explorer (catalog workspace, schema soccer_lab, volume raw). Then run the rest.
-- Not executed on Databricks by this repo.

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS soccer_lab;

-- COMMAND ----------

CREATE VOLUME IF NOT EXISTS workspace.soccer_lab.raw;

-- COMMAND ----------

CREATE OR REPLACE TABLE soccer_lab.match_clean AS
SELECT
  CAST(id AS INT) AS id,
  CAST(country_id AS INT) AS country_id,
  CAST(league_id AS INT) AS league_id,
  CAST(season_idx AS INT) AS season_idx,
  CAST(stage AS INT) AS stage,
  CAST(day_index AS INT) AS day_index,
  CAST(match_api_id AS INT) AS match_api_id,
  CAST(home_team_api_id AS INT) AS home_team_api_id,
  CAST(away_team_api_id AS INT) AS away_team_api_id,
  CAST(home_team_goal AS INT) AS home_team_goal,
  CAST(away_team_goal AS INT) AS away_team_goal
FROM read_files('/Volumes/workspace/soccer_lab/raw/match.csv', format => 'csv', header => true);

-- COMMAND ----------

-- The one planted row: home_team_goal is -1, which the generator cannot produce.
CREATE OR REPLACE TABLE soccer_lab.match_planted AS
SELECT * FROM soccer_lab.match_clean
UNION ALL
SELECT 100000, 11, 11, 0, 1, 0, 600000, 11001, 11002, -1, 0;
