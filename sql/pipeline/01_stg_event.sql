-- Staging: one row per source event, with nested parameters turned into columns.
-- A table function instead of a table: it takes the date range as arguments and stores nothing.
CREATE OR REPLACE TABLE FUNCTION `{target}.stg_event`(start_date DATE, end_date DATE) AS
SELECT
  CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)) AS session_key,
  user_pseudo_id AS user_key,
  (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_number') AS session_number,
  event_name,
  event_timestamp,
  PARSE_DATE('%Y%m%d', event_date) AS event_date,
  device.category AS device,
  geo.country AS country,
  geo.continent AS continent,
  NULLIF(traffic_source.source, '') AS first_user_source,
  NULLIF(traffic_source.medium, '') AS first_user_medium,
  NULLIF((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'source'), '') AS source,
  NULLIF((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'medium'), '') AS medium,
  EXISTS (SELECT 1 FROM UNNEST(event_params) WHERE key = 'gclid') AS has_google_ads_click,
  EXISTS (SELECT 1 FROM UNNEST(event_params) WHERE key = 'dclid') AS has_display_click,
  REGEXP_REPLACE(TRIM((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_title')), r'\s+', ' ') AS page_title,
  LOWER(REGEXP_EXTRACT((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location'), r'^https?://[^/]+/([^?#]*)')) AS page_path,
  IF(TRIM(ecommerce.transaction_id) IN ('', '(not set)', '<Other>', '(data deleted)'), NULL, TRIM(ecommerce.transaction_id)) AS transaction_id,
  ecommerce.purchase_revenue AS revenue,
  items
FROM `{source}.events_*`
WHERE _TABLE_SUFFIX BETWEEN FORMAT_DATE('%Y%m%d', start_date) AND FORMAT_DATE('%Y%m%d', end_date)
