-- Does an event describe one product or a whole list? Items per event, and items with a quantity.
SELECT event_name,
  CASE WHEN ARRAY_LENGTH(items) = 0 THEN '0' WHEN ARRAY_LENGTH(items) = 1 THEN '1' WHEN ARRAY_LENGTH(items) < 12 THEN '2-11' WHEN ARRAY_LENGTH(items) = 12 THEN '12' ELSE '13+' END AS items_in_event,
  (SELECT CASE WHEN COUNTIF(quantity IS NOT NULL) > 1 THEN '2+' ELSE CAST(COUNTIF(quantity IS NOT NULL) AS STRING) END FROM UNNEST(items)) AS items_with_quantity,
  COUNT(*) AS events, COUNT(DISTINCT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING))) AS sessions,
  APPROX_TOP_COUNT(REGEXP_REPLACE((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location'), r'^https?://|[?#].*', ''), 3) AS common_pages
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase', 'select_item')
GROUP BY 1, 2, 3
ORDER BY event_name, events DESC
