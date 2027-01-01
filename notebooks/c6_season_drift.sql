-- Databricks notebook source
-- W8: season-by-season drift on harness_soccer.match_clean against a fixed reference.
-- Reference: season_idx 0 (2008/2009), held fixed for every season.
-- Columns: matches, mean goals per match, draw share, and each delta against the reference.

-- COMMAND ----------

WITH per_season AS (
  SELECT season_idx,
         COUNT(*) AS matches,
         AVG(home_team_goal + away_team_goal) AS mean_goals,
         AVG(CASE WHEN home_team_goal = away_team_goal THEN 1.0 ELSE 0.0 END) AS draw_share
  FROM harness_soccer.match_clean
  GROUP BY season_idx
),
reference AS (
  SELECT mean_goals AS ref_goals, draw_share AS ref_draw
  FROM per_season
  WHERE season_idx = 0
)
SELECT p.season_idx,
       p.matches,
       ROUND(p.mean_goals, 4) AS mean_goals,
       ROUND(p.mean_goals - r.ref_goals, 4) AS goals_delta_vs_2008,
       ROUND(p.draw_share, 4) AS draw_share,
       ROUND(p.draw_share - r.ref_draw, 4) AS draw_delta_vs_2008
FROM per_season p
CROSS JOIN reference r
ORDER BY p.season_idx;
