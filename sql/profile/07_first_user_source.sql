-- First-user acquisition (traffic_source record).
SELECT traffic_source.medium, traffic_source.source, traffic_source.name AS campaign,
  COUNT(DISTINCT user_pseudo_id) AS users, COUNT(*) AS events
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
GROUP BY 1, 2, 3
ORDER BY users DESC
LIMIT 60
