-- Session and user attributes with more than one value.
WITH e AS (
  SELECT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)) AS session_key, user_pseudo_id, device.category AS device, geo.country, traffic_source.medium AS first_medium, traffic_source.source AS first_source,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_number') AS session_number, event_name, event_timestamp
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
), s AS (
  SELECT session_key, COUNT(DISTINCT device) AS devices, COUNT(DISTINCT country) AS countries, COUNT(DISTINCT session_number) AS numbers,
    COUNT(DISTINCT CONCAT(IFNULL(first_source, ''), IFNULL(first_medium, ''))) AS first_sources, COUNTIF(event_name = 'session_start') AS starts,
    (MAX(event_timestamp) - MIN(event_timestamp)) / 6e7 AS minutes
  FROM e GROUP BY 1
), u AS (
  SELECT user_pseudo_id, COUNT(DISTINCT device) AS devices, COUNT(DISTINCT CONCAT(IFNULL(first_source, ''), IFNULL(first_medium, ''))) AS first_sources, COUNT(DISTINCT country) AS countries
  FROM e GROUP BY 1
)
SELECT 'session' AS grain, COUNT(*) AS n, COUNTIF(devices > 1) AS several_devices, COUNTIF(countries > 1) AS several_countries, COUNTIF(first_sources > 1) AS several_first_sources,
  COUNTIF(numbers > 1) AS several_session_numbers, COUNTIF(starts = 0) AS no_session_start, COUNTIF(starts > 1) AS several_session_starts, COUNTIF(minutes > 720) AS longer_than_12_hours, MAX(minutes) AS longest_minutes
FROM s
UNION ALL
SELECT 'user', COUNT(*), COUNTIF(devices > 1), COUNTIF(countries > 1), COUNTIF(first_sources > 1), NULL, NULL, NULL, NULL, NULL FROM u
