-- Rows that repeat the same user, session, event, timestamp and content.
WITH keyed AS (
  SELECT event_name, COUNT(*) AS copies
  FROM (
    SELECT event_name, FARM_FINGERPRINT(TO_JSON_STRING(t)) AS row_hash
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` AS t
    WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
  )
  GROUP BY event_name, row_hash
)
SELECT event_name, SUM(copies) AS events, SUM(copies - 1) AS exact_copies
FROM keyed
GROUP BY event_name
ORDER BY exact_copies DESC
