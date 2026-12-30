-- Which funnel events a session holds, and how often they are out of order or share a timestamp.
WITH e AS (
  SELECT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)) AS session_key,
    event_name, event_timestamp, event_date
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
), s AS (
  SELECT session_key,
    MIN(IF(event_name = 'view_item', event_timestamp, NULL)) AS v,
    MIN(IF(event_name = 'add_to_cart', event_timestamp, NULL)) AS a,
    MIN(IF(event_name = 'begin_checkout', event_timestamp, NULL)) AS c,
    MIN(IF(event_name = 'purchase', event_timestamp, NULL)) AS p,
    COUNT(DISTINCT event_date) AS dates
  FROM e
  WHERE session_key IS NOT NULL
  GROUP BY session_key
)
SELECT v IS NOT NULL AS viewed, a IS NOT NULL AS added, c IS NOT NULL AS checkout, p IS NOT NULL AS purchased,
  COUNT(*) AS sessions, COUNTIF(a < v) AS cart_before_view, COUNTIF(c < a) AS checkout_before_cart, COUNTIF(p < c) AS purchase_before_checkout,
  COUNTIF(a = v OR c = a OR p = c) AS equal_timestamps, COUNTIF(dates > 1) AS crosses_midnight
FROM s
GROUP BY 1, 2, 3, 4
ORDER BY sessions DESC
