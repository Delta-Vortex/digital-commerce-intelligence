-- Session acquisition candidates: first source and medium recorded in event parameters.
WITH e AS (
  SELECT user_pseudo_id, event_timestamp,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS session_id,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'source') AS source,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'medium') AS medium,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'gclid') IS NOT NULL AS has_gclid
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
), s AS (
  SELECT user_pseudo_id, session_id,
    ARRAY_AGG(IF(source IS NULL AND medium IS NULL, NULL, STRUCT(source, medium)) IGNORE NULLS ORDER BY event_timestamp LIMIT 1)[SAFE_OFFSET(0)] AS first_source,
    COUNT(DISTINCT CONCAT(COALESCE(source, ''), '/', COALESCE(medium, ''))) AS source_variants,
    LOGICAL_OR(has_gclid) AS has_gclid
  FROM e
  WHERE session_id IS NOT NULL
  GROUP BY 1, 2
)
SELECT first_source.medium, first_source.source, has_gclid, COUNT(*) AS sessions, COUNTIF(source_variants > 2) AS sessions_with_several_sources
FROM s
GROUP BY 1, 2, 3
ORDER BY sessions DESC
LIMIT 60
