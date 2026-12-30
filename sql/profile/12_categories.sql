-- Product categories as recorded.
SELECT item.item_category, COUNT(*) AS item_rows, COUNTIF(event_name = 'view_item') AS views,
  COUNTIF(event_name = 'add_to_cart') AS cart_rows, COUNTIF(event_name = 'purchase') AS purchase_rows,
  ROUND(SUM(IF(event_name = 'purchase', item.item_revenue, 0)), 2) AS item_revenue
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`, UNNEST(items) AS item
WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
GROUP BY 1
ORDER BY item_rows DESC
LIMIT 80
