-- Page types behind product views with one item, many items or none.
SELECT CASE WHEN ARRAY_LENGTH(items) = 0 THEN 'none' WHEN ARRAY_LENGTH(items) = 1 THEN 'one' ELSE 'several' END AS items_in_event,
  (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_title') AS page_title,
  REGEXP_EXTRACT((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location'), r'(\.axd|\.html|asearch|basket|store|\.aspx|/[^/?]*)(?:[?#].*)?$') AS page_kind,
  COUNT(*) AS events
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix AND event_name = 'view_item'
GROUP BY 1, 2, 3 QUALIFY ROW_NUMBER() OVER (PARTITION BY items_in_event ORDER BY COUNT(*) DESC) <= 25
ORDER BY items_in_event, events DESC
