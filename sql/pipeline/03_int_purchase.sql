-- One row per purchase event. Decides which purchases count, before anything is added up.
CREATE OR REPLACE TABLE `{target}.int_purchase` AS
WITH purchase AS (
  SELECT session_key, user_key, event_timestamp, event_date, transaction_id, revenue,
    TO_JSON_STRING(items) AS item_content,
    ARRAY(
      SELECT AS STRUCT REGEXP_REPLACE(TRIM(item_name), r'\s+', ' ') AS item_name, quantity, item_revenue
      FROM UNNEST(items)
    ) AS items
  FROM `{target}.stg_event`(@start_date, @end_date)
  WHERE event_name = 'purchase'
), customers AS (
  SELECT transaction_id, COUNT(DISTINCT user_key) AS customers
  FROM purchase
  WHERE transaction_id IS NOT NULL
  GROUP BY transaction_id
), ranked AS (
  SELECT p.*, c.customers,
    ROW_NUMBER() OVER (PARTITION BY p.transaction_id, p.user_key ORDER BY p.event_timestamp, p.session_key, p.item_content) AS copy_number,
    ROW_NUMBER() OVER (PARTITION BY p.session_key, p.item_content, CAST(p.revenue AS STRING) ORDER BY p.event_timestamp) AS same_content_number
  FROM purchase AS p
  LEFT JOIN customers AS c ON c.transaction_id = p.transaction_id
), classified AS (
  SELECT *,
    CASE
      WHEN transaction_id IS NULL THEN 'No usable transaction ID'
      WHEN customers > 1 THEN 'ID shared by several customers'
      WHEN copy_number > 1 THEN 'Repeated transaction'
      ELSE 'Valid transaction'
    END AS purchase_status
  FROM ranked
)
SELECT session_key, user_key, event_timestamp, event_date, transaction_id, revenue, items, purchase_status,
  purchase_status != 'Repeated transaction' AS is_counted,
  -- Same session, products and amount, but no ID to prove that it is the same order. Reported, not removed.
  purchase_status = 'No usable transaction ID' AND revenue IS NOT NULL AND same_content_number > 1 AS is_possible_repeat
FROM classified
