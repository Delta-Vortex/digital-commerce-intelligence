-- Rows, users, sessions and date coverage.
SELECT
  COUNT(*) AS events,
  COUNT(DISTINCT _TABLE_SUFFIX) AS daily_tables,
  MIN(_TABLE_SUFFIX) AS first_table,
  MAX(_TABLE_SUFFIX) AS last_table,
  COUNT(DISTINCT user_pseudo_id) AS users,
  COUNTIF(user_pseudo_id IS NULL) AS events_without_user,
  COUNTIF((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') IS NULL) AS events_without_session,
  COUNT(DISTINCT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING))) AS sessions,
  COUNTIF(event_date != FORMAT_DATE('%Y%m%d', DATE(TIMESTAMP_MICROS(event_timestamp)))) AS event_date_differs_from_utc,
  COUNTIF(event_date != FORMAT_DATE('%Y%m%d', DATE(TIMESTAMP_MICROS(event_timestamp), 'America/Los_Angeles'))) AS event_date_differs_from_pacific,
  COUNTIF(event_date != _TABLE_SUFFIX) AS event_date_differs_from_table
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
