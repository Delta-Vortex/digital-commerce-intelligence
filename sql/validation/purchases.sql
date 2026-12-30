-- Raw input for the independent check. Reads the source directly and does not use the pipeline.
SELECT user_pseudo_id AS user_key, event_timestamp, ecommerce.transaction_id, ecommerce.purchase_revenue AS revenue,
  (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS session_id,
  ARRAY(SELECT CAST(IFNULL(quantity, 0) AS STRING) || '|' || CAST(IFNULL(item_revenue, 0) AS STRING) FROM UNNEST(items)) AS items
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131' AND event_name = 'purchase'
