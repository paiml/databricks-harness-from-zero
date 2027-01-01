-- Databricks notebook source
-- W7: out-of-time accuracy by season on harness_soccer.match_clean.
-- Predictor: the home side wins when its prior-season wins are more than its prior-season losses.
-- Only seasons strictly before the test season feed the prediction. Season 0 has no prior season, so it is not scored.
-- Baseline: always home win. Measure: predictor accuracy minus baseline accuracy.

-- COMMAND ----------

WITH team_results AS (
  SELECT season_idx, home_team_api_id AS team,
         CASE WHEN home_team_goal > away_team_goal THEN 1 ELSE 0 END AS won,
         CASE WHEN home_team_goal < away_team_goal THEN 1 ELSE 0 END AS lost
  FROM harness_soccer.match_clean
  UNION ALL
  SELECT season_idx, away_team_api_id AS team,
         CASE WHEN away_team_goal > home_team_goal THEN 1 ELSE 0 END AS won,
         CASE WHEN away_team_goal < home_team_goal THEN 1 ELSE 0 END AS lost
  FROM harness_soccer.match_clean
),
prior AS (
  SELECT t.season_idx AS test_season, r.team,
         SUM(r.won) AS prior_wins, SUM(r.lost) AS prior_losses
  FROM (SELECT DISTINCT season_idx FROM harness_soccer.match_clean) t
  JOIN team_results r ON r.season_idx < t.season_idx
  GROUP BY t.season_idx, r.team
),
scored AS (
  SELECT m.season_idx,
         CASE WHEN COALESCE(p.prior_wins, 0) > COALESCE(p.prior_losses, 0) THEN 1 ELSE 0 END AS predicts_home_win,
         CASE WHEN m.home_team_goal > m.away_team_goal THEN 1 ELSE 0 END AS home_win
  FROM harness_soccer.match_clean m
  LEFT JOIN prior p ON p.test_season = m.season_idx AND p.team = m.home_team_api_id
  WHERE m.season_idx > 0
)
SELECT season_idx AS test_season,
       COUNT(*) AS matches,
       ROUND(AVG(CASE WHEN predicts_home_win = home_win THEN 1.0 ELSE 0.0 END), 4) AS predictor_accuracy,
       ROUND(AVG(CASE WHEN home_win = 1 THEN 1.0 ELSE 0.0 END), 4) AS baseline_accuracy,
       ROUND(AVG(CASE WHEN predicts_home_win = home_win THEN 1.0 ELSE 0.0 END)
             - AVG(CASE WHEN home_win = 1 THEN 1.0 ELSE 0.0 END), 4) AS measure
FROM scored
GROUP BY season_idx
ORDER BY season_idx;
