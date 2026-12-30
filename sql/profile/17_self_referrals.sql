-- When a session starts with the shop as its own referrer, or without a source: is a real source recorded later or in the first-user field?
WITH e AS (
  SELECT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)) AS session_key, event_timestamp, traffic_source.medium AS first_user_medium,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_number') AS session_number,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'medium') AS medium,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'source') AS source
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
), s AS (
  SELECT session_key,
    ARRAY_AGG(source IGNORE NULLS ORDER BY event_timestamp LIMIT 1)[SAFE_OFFSET(0)] AS first_source,
    ARRAY_AGG(IF((source IS NULL AND medium IS NULL) OR IFNULL(source, '') LIKE '%googlemerchandisestore.com', NULL, CONCAT(COALESCE(source, '?'), ' / ', COALESCE(medium, '?'))) IGNORE NULLS ORDER BY event_timestamp LIMIT 1)[SAFE_OFFSET(0)] AS first_external,
    LOGICAL_AND(source IS NULL AND medium IS NULL) AS nothing_recorded,
    ANY_VALUE(first_user_medium HAVING MIN event_timestamp) AS first_user_medium,
    MIN(session_number) = 1 AS first_session
  FROM e GROUP BY 1
)
SELECT CASE WHEN nothing_recorded THEN 'nothing recorded' WHEN first_source LIKE '%googlemerchandisestore.com' THEN 'starts with self-referral' ELSE 'other' END AS session_type,
  first_external IS NOT NULL AS external_source_found, first_user_medium, first_session, COUNT(*) AS sessions
FROM s GROUP BY 1, 2, 3, 4 ORDER BY session_type, sessions DESC
