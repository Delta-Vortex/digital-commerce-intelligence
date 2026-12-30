-- Small dimensions of the reporting model.
CREATE OR REPLACE TABLE `{target}.dim_date` AS
WITH tracked AS (  -- Cart tracking is complete from the first day after the last day without cart events
  SELECT MAX(day) AS last_day_without_cart
  FROM UNNEST(GENERATE_DATE_ARRAY(@start_date, @end_date)) AS day
  LEFT JOIN (SELECT session_date, SUM(cart_additions) AS cart_additions FROM `{target}.int_session` GROUP BY session_date) AS s ON s.session_date = day
  WHERE IFNULL(s.cart_additions, 0) = 0
)
SELECT
  CAST(FORMAT_DATE('%Y%m%d', day) AS INT64) AS date_key,
  day AS date,
  DATE_TRUNC(day, WEEK(MONDAY)) AS week_start,
  DATE_TRUNC(day, MONTH) AS month_start,
  day > DATE_ADD(IFNULL(last_day_without_cart, DATE_SUB(@start_date, INTERVAL 2 DAY)), INTERVAL 1 DAY) AS is_cart_tracked
FROM UNNEST(GENERATE_DATE_ARRAY(@start_date, @end_date)) AS day
CROSS JOIN tracked;

CREATE OR REPLACE TABLE `{target}.dim_channel` AS
SELECT ROW_NUMBER() OVER (ORDER BY channel, source, medium, channel_evidence) AS channel_key, channel, source, medium, channel_evidence
FROM (SELECT DISTINCT channel, source, medium, channel_evidence FROM `{target}.int_session`);

CREATE OR REPLACE TABLE `{target}.dim_country` AS
SELECT ROW_NUMBER() OVER (ORDER BY continent, country) AS country_key, country, continent
FROM (SELECT DISTINCT IFNULL(NULLIF(country, ''), '(not set)') AS country, IFNULL(NULLIF(continent, ''), '(not set)') AS continent FROM `{target}.int_session`);

CREATE OR REPLACE TABLE `{target}.dim_first_channel` AS
SELECT ROW_NUMBER() OVER (ORDER BY first_user_channel) AS first_channel_key, first_user_channel
FROM (SELECT DISTINCT first_user_channel FROM `{target}.int_session`);
