-- Daily totals, to see gaps and tracking changes.
SELECT event_date, COUNT(*) AS events, COUNT(DISTINCT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING))) AS sessions, COUNT(DISTINCT user_pseudo_id) AS users,
  COUNTIF(event_name = 'view_item') AS view_item, COUNTIF(event_name = 'view_item' AND ARRAY_LENGTH(items) = 0) AS view_item_without_items, COUNTIF(event_name = 'add_to_cart') AS add_to_cart,
  COUNTIF(event_name = 'begin_checkout') AS begin_checkout, COUNTIF(event_name = 'purchase') AS purchase,
  COUNTIF(event_name = 'purchase' AND COALESCE(ecommerce.transaction_id, '(not set)') = '(not set)') AS purchase_without_id,
  SUM(ecommerce.purchase_revenue) AS revenue
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix GROUP BY 1 ORDER BY 1
