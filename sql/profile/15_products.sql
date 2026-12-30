-- One row per product name: identifiers, categories and use by event.
SELECT TRIM(item.item_name) AS item_name, COUNT(DISTINCT item.item_id) AS ids,
  COUNTIF(event_name = 'view_item') AS view_rows,
  COUNTIF(event_name = 'view_item' AND ARRAY_LENGTH(items) = 1) AS single_view_rows,
  COUNTIF(event_name = 'add_to_cart') AS cart_rows,
  COUNTIF(event_name = 'add_to_cart' AND item.quantity IS NOT NULL) AS cart_rows_with_quantity,
  COUNTIF(event_name = 'purchase') AS purchase_rows,
  SUM(IF(event_name = 'purchase', item.quantity, 0)) AS units,
  SUM(IF(event_name = 'purchase', item.item_revenue, 0)) AS revenue,
  APPROX_TOP_COUNT(IF(event_name = 'purchase', item.item_category, NULL), 3) AS purchase_categories,
  APPROX_TOP_COUNT(IF(event_name IN ('view_item', 'add_to_cart'), item.item_category, NULL), 4) AS view_categories
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`, UNNEST(items) AS item
WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
GROUP BY 1
ORDER BY revenue DESC, view_rows DESC
