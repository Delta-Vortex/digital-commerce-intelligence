-- Full item content of a few events of each type.
SELECT event_name, items_in_event, page, item_json FROM (
  SELECT event_name, ARRAY_LENGTH(items) AS items_in_event,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location') AS page,
    TO_JSON_STRING(ARRAY(SELECT AS STRUCT * FROM UNNEST(items) WITH OFFSET AS position WHERE position < 3 OR quantity IS NOT NULL ORDER BY position LIMIT 5)) AS item_json,
    ROW_NUMBER() OVER (PARTITION BY event_name, LEAST(ARRAY_LENGTH(items), 2) ORDER BY FARM_FINGERPRINT(CAST(event_timestamp AS STRING))) AS n
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20210110' AND '20210112' AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase', 'select_item') AND ARRAY_LENGTH(items) > 0
)
WHERE n <= 3
ORDER BY event_name, items_in_event
