-- Sessions with an advertising click parameter, by recorded source. The parameter values are removed in this dataset.
WITH s AS (
  SELECT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)) AS session_key,
    LOGICAL_OR(EXISTS (SELECT 1 FROM UNNEST(event_params) WHERE key = 'gclid')) AS has_gclid,
    LOGICAL_OR(EXISTS (SELECT 1 FROM UNNEST(event_params) WHERE key = 'dclid')) AS has_dclid,
    LOGICAL_OR((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location') LIKE '%gclid=%') AS gclid_in_page,
    ARRAY_AGG((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'medium') IGNORE NULLS ORDER BY event_timestamp LIMIT 1)[SAFE_OFFSET(0)] AS medium,
    ARRAY_AGG((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'source') IGNORE NULLS ORDER BY event_timestamp LIMIT 1)[SAFE_OFFSET(0)] AS source
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix GROUP BY 1
)
SELECT has_gclid, has_dclid, gclid_in_page, medium, source, COUNT(*) AS sessions
FROM s GROUP BY 1, 2, 3, 4, 5 QUALIFY ROW_NUMBER() OVER (PARTITION BY has_gclid, has_dclid ORDER BY COUNT(*) DESC) <= 8
ORDER BY has_gclid, has_dclid, sessions DESC
