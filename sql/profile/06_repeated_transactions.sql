-- Transaction IDs found on more than one purchase event: same or different user, session and amount.
WITH p AS (
  SELECT ecommerce.transaction_id AS tx, user_pseudo_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS session_id,
    ecommerce.purchase_revenue AS revenue, event_timestamp
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix AND event_name = 'purchase'
    AND ecommerce.transaction_id IS NOT NULL
    AND ecommerce.transaction_id NOT IN ('', '(not set)', '<Other>', '(data deleted)')
), g AS (
  SELECT tx, COUNT(*) AS n, COUNT(DISTINCT user_pseudo_id) AS users, COUNT(DISTINCT session_id) AS sessions,
    COUNT(DISTINCT revenue) AS amounts, (MAX(event_timestamp) - MIN(event_timestamp)) / 1e6 AS seconds_apart
  FROM p GROUP BY tx HAVING n > 1
)
SELECT users > 1 AS several_users, sessions > 1 AS several_sessions, amounts > 1 AS several_amounts,
  COUNT(*) AS transaction_ids, SUM(n) AS purchase_events, ROUND(MAX(seconds_apart)) AS longest_gap_seconds
FROM g
GROUP BY 1, 2, 3
ORDER BY transaction_ids DESC
