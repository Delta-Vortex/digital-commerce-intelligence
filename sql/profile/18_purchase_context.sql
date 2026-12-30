-- Purchases by identifier status: are unusable ones copies of a valid purchase in the same session?
WITH p AS (
  SELECT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)) AS session_key, event_timestamp, ecommerce.purchase_revenue AS revenue, ecommerce.transaction_id AS tx,
    COALESCE(ecommerce.transaction_id, '') NOT IN ('', '(not set)') AS usable
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix AND event_name = 'purchase'
), w AS (
  SELECT *, COUNTIF(usable) OVER (PARTITION BY session_key) > 0 AS valid_in_session,
    COUNT(*) OVER (PARTITION BY session_key, CAST(revenue AS STRING)) AS same_amount_in_session,
    COUNT(*) OVER (PARTITION BY session_key) AS in_session
  FROM p
)
SELECT usable, revenue IS NULL AS revenue_missing, valid_in_session, same_amount_in_session > 1 AS same_amount_repeated, in_session > 1 AS several_in_session,
  COUNT(*) AS purchase_events, COUNT(DISTINCT session_key) AS sessions, SUM(revenue) AS revenue, MIN(revenue) AS smallest, MAX(revenue) AS largest
FROM w GROUP BY 1, 2, 3, 4, 5 ORDER BY purchase_events DESC
