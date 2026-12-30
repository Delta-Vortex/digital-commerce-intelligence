-- Product page titles that match no product name in the item records.
WITH names AS (
  SELECT DISTINCT LOWER(REGEXP_REPLACE(TRIM(item.item_name), r'\s+', ' ')) AS name FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`, UNNEST(items) AS item WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
), t AS (
  SELECT REGEXP_REPLACE(TRIM((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_title')), r'\s+', ' ') AS title
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix AND event_name = 'view_item' AND ARRAY_LENGTH(items) = 0
)
SELECT title, COUNT(*) AS product_page_views, SUM(COUNT(*)) OVER () AS all_unmatched, (SELECT COUNT(*) FROM t) AS all_product_page_views
FROM t WHERE title IS NULL OR LOWER(title) NOT IN (SELECT name FROM names WHERE name IS NOT NULL)
GROUP BY title ORDER BY product_page_views DESC LIMIT 100
