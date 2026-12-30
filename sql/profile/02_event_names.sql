-- Events by name, with the number that carry items.
SELECT event_name, COUNT(*) AS events, COUNT(DISTINCT user_pseudo_id) AS users,
  COUNTIF(ARRAY_LENGTH(items) > 0) AS events_with_items, SUM(ARRAY_LENGTH(items)) AS item_rows
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
GROUP BY event_name
ORDER BY events DESC
