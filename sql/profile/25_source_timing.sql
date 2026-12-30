-- When in the session is the first source recorded, and on which page? A source that appears during checkout says nothing about acquisition.
WITH e AS (
  SELECT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)) AS session_key, event_timestamp, event_name, REGEXP_EXTRACT((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location'), r'^https?://[^/]+/([^?#]*)') AS page,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'source') AS source,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'medium') AS medium
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
), s AS (
  SELECT session_key, MIN(event_timestamp) AS started, LOGICAL_OR(event_name = 'purchase') AS bought,
    ARRAY_AGG(IF(source IS NULL AND medium IS NULL, NULL, STRUCT(event_timestamp AS recorded_at, event_name, page, source, medium)) IGNORE NULLS ORDER BY event_timestamp LIMIT 1)[SAFE_OFFSET(0)] AS f,
    ARRAY_AGG(IF((source IS NULL AND medium IS NULL) OR IFNULL(source, '') LIKE '%googlemerchandisestore.com', NULL, STRUCT(event_timestamp AS recorded_at, event_name, page, source, medium)) IGNORE NULLS ORDER BY event_timestamp LIMIT 1)[SAFE_OFFSET(0)] AS x
  FROM e GROUP BY 1
)
SELECT 'any source' AS kind, IF(f.source LIKE '%googlemerchandisestore.com', 'self', f.medium) AS medium,
  CASE WHEN f.recorded_at = started THEN '0 first event' WHEN f.recorded_at - started <= 10e6 THEN '1 within 10 s' WHEN f.recorded_at - started <= 60e6 THEN '2 within 1 min' WHEN f.recorded_at - started <= 600e6 THEN '3 within 10 min' ELSE '4 later' END AS recorded,
  COUNT(*) AS sessions, COUNTIF(bought) AS purchasing, APPROX_TOP_COUNT(f.page, 3) AS pages, APPROX_TOP_COUNT(f.event_name, 2) AS events
FROM s WHERE f IS NOT NULL GROUP BY 1, 2, 3
UNION ALL
SELECT 'external source', x.medium,
  CASE WHEN x.recorded_at = started THEN '0 first event' WHEN x.recorded_at - started <= 10e6 THEN '1 within 10 s' WHEN x.recorded_at - started <= 60e6 THEN '2 within 1 min' WHEN x.recorded_at - started <= 600e6 THEN '3 within 10 min' ELSE '4 later' END,
  COUNT(*), COUNTIF(bought), APPROX_TOP_COUNT(x.page, 3), APPROX_TOP_COUNT(x.event_name, 2)
FROM s WHERE x IS NOT NULL GROUP BY 1, 2, 3
ORDER BY kind, medium, recorded
