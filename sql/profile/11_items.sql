-- Item identifiers: missing values, and IDs with several names or categories.
WITH i AS (
  SELECT event_name, item.item_id, item.item_name, item.item_category, item.price, item.quantity
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`, UNNEST(items) AS item
  WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
), ids AS (
  SELECT item_id, COUNT(DISTINCT item_name) AS names, COUNT(DISTINCT item_category) AS categories FROM i GROUP BY item_id
), nm AS (
  SELECT item_name, COUNT(DISTINCT item_id) AS ids FROM i GROUP BY item_name
)
SELECT event_name, COUNT(*) AS item_rows, COUNT(DISTINCT item_id) AS item_ids, COUNT(DISTINCT item_name) AS item_names,
  COUNTIF(item_id IS NULL OR item_id IN ('', '(not set)')) AS id_missing,
  COUNTIF(item_name IS NULL OR item_name IN ('', '(not set)')) AS name_missing,
  COUNTIF(item_category IS NULL OR item_category IN ('', '(not set)')) AS category_missing,
  COUNTIF(price IS NULL) AS price_missing, COUNTIF(quantity IS NULL) AS quantity_missing,
  (SELECT COUNTIF(names > 1) FROM ids) AS ids_with_several_names,
  (SELECT COUNTIF(categories > 1) FROM ids) AS ids_with_several_categories,
  (SELECT COUNTIF(ids > 1) FROM nm) AS names_with_several_ids
FROM i
GROUP BY event_name
ORDER BY item_rows DESC
