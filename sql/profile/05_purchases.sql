-- Purchase identifiers, revenue fields and item reconciliation.
WITH p AS (
  SELECT
    ecommerce.transaction_id AS tx,
    ecommerce.purchase_revenue AS revenue,
    ecommerce.purchase_revenue_in_usd AS revenue_usd,
    (SELECT SUM(item_revenue) FROM UNNEST(items)) AS item_revenue,
    (SELECT SUM(price * quantity) FROM UNNEST(items)) AS price_times_quantity,
    ARRAY_LENGTH(items) AS item_rows,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'currency') AS currency
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix AND event_name = 'purchase'
)
SELECT
  CASE WHEN tx IS NULL THEN 'missing' WHEN TRIM(tx) = '' THEN 'empty' WHEN tx IN ('(not set)', '<Other>', '(data deleted)') THEN tx ELSE 'usable' END AS transaction_id_status,
  currency,
  COUNT(*) AS purchase_events,
  COUNT(DISTINCT tx) AS distinct_ids,
  COUNTIF(revenue IS NULL) AS revenue_missing,
  COUNTIF(revenue = 0) AS revenue_zero,
  ROUND(SUM(revenue), 2) AS revenue,
  ROUND(SUM(revenue_usd), 2) AS revenue_usd,
  ROUND(SUM(item_revenue), 2) AS item_revenue,
  ROUND(SUM(price_times_quantity), 2) AS price_times_quantity,
  COUNTIF(item_rows = 0) AS without_items,
  COUNTIF(ABS(COALESCE(revenue, 0) - COALESCE(item_revenue, 0)) > 0.01) AS item_total_differs
FROM p
GROUP BY transaction_id_status, currency
ORDER BY purchase_events DESC
