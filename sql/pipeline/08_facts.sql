-- Facts of the reporting model. Users and sessions get numbers that mean nothing outside this build.
CREATE OR REPLACE TABLE `{target}.fct_session` AS
WITH user_first AS (  -- First-user acquisition can differ between sessions of a user. The earliest session decides.
  SELECT user_key, first_user_channel,
    ROW_NUMBER() OVER (ORDER BY FARM_FINGERPRINT(user_key), user_key) AS user_id
  FROM `{target}.int_session`
  WHERE TRUE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY user_key ORDER BY started_at, session_key) = 1
)
SELECT
  ROW_NUMBER() OVER (ORDER BY FARM_FINGERPRINT(s.session_key), s.session_key) AS session_id,
  u.user_id,
  CAST(FORMAT_DATE('%Y%m%d', s.session_date) AS INT64) AS date_key,
  c.channel_key,
  f.first_channel_key,
  g.country_key,
  INITCAP(s.device) AS device,
  IF(s.session_number = 1, 'New', 'Returning') AS visitor_type,
  s.events, s.page_views, s.product_views, s.product_page_views, s.cart_additions, s.checkout_starts, s.purchase_events,
  s.funnel_step,
  s.purchase_path,
  s.source_timing,
  s.revenue, s.valid_revenue, s.valid_transactions
FROM `{target}.int_session` AS s
JOIN user_first AS u ON u.user_key = s.user_key
JOIN `{target}.dim_channel` AS c ON c.channel = s.channel AND c.source = s.source AND c.medium = s.medium AND c.channel_evidence = s.channel_evidence
JOIN `{target}.dim_first_channel` AS f ON f.first_user_channel = u.first_user_channel
JOIN `{target}.dim_country` AS g ON g.country = IFNULL(NULLIF(s.country, ''), '(not set)') AND g.continent = IFNULL(NULLIF(s.continent, ''), '(not set)');

CREATE OR REPLACE TABLE `{target}.fct_product` AS
SELECT
  CAST(FORMAT_DATE('%Y%m%d', s.session_date) AS INT64) AS date_key,
  d.product_key,
  c.channel_key,
  INITCAP(s.device) AS device,
  IF(s.session_number = 1, 'New', 'Returning') AS visitor_type,
  COUNTIF(p.page_views > 0) AS sessions_viewed,
  COUNTIF(p.cart_additions > 0) AS sessions_added,
  COUNTIF(p.purchase_rows > 0) AS sessions_bought,
  COUNTIF(p.page_views > 0 AND p.purchase_rows > 0) AS sessions_viewed_and_bought,
  COUNTIF(p.cart_additions > 0 AND p.purchase_rows > 0) AS sessions_added_and_bought,
  SUM(p.units) AS units,
  SUM(p.revenue) AS revenue
FROM `{target}.int_session_product` AS p
JOIN `{target}.int_session` AS s ON s.session_key = p.session_key
JOIN `{target}.dim_product` AS d ON d.product_name_key = p.product_name_key
JOIN `{target}.dim_channel` AS c ON c.channel = s.channel AND c.source = s.source AND c.medium = s.medium AND c.channel_evidence = s.channel_evidence
GROUP BY 1, 2, 3, 4, 5;

CREATE OR REPLACE TABLE `{target}.fct_purchase_quality` AS
SELECT
  CAST(FORMAT_DATE('%Y%m%d', event_date) AS INT64) AS date_key,
  purchase_status,
  COUNT(*) AS purchase_events,
  COUNTIF(revenue IS NULL) AS without_revenue,
  COUNTIF(is_possible_repeat) AS possible_repeats,
  COUNTIF(session_key IS NULL) AS without_session,
  SUM(IFNULL(revenue, 0)) AS revenue_sent,
  SUM(IF(is_counted, IFNULL(revenue, 0), 0)) AS revenue_counted,
  SUM(IF(is_possible_repeat, revenue, 0)) AS possible_repeat_revenue,
  SUM(IF(is_counted, (SELECT IFNULL(SUM(item_revenue), 0) FROM UNNEST(items)), 0)) AS item_revenue_counted
FROM `{target}.int_purchase`
GROUP BY 1, 2
;

-- Conversion by channel before and after the landing page rule.
CREATE OR REPLACE TABLE `{target}.rpt_attribution_check` AS
SELECT rule_order, attribution_rule, channel, COUNT(*) AS sessions, COUNTIF(purchase_events > 0) AS purchasing_sessions, SUM(revenue) AS revenue
FROM (
  SELECT 1 AS rule_order, 'Before: any time in the session' AS attribution_rule, channel_any_time AS channel, purchase_events, revenue FROM `{target}.int_session`
  UNION ALL
  SELECT 2, 'After: landing page only', channel, purchase_events, revenue FROM `{target}.int_session`
)
GROUP BY rule_order, attribution_rule, channel;

-- Tracking coverage per day: sessions that opened a page, and how many of them have the event that belongs to it.
CREATE OR REPLACE TABLE `{target}.rpt_stage_coverage` AS
WITH event AS (
  SELECT e.session_key, e.event_date, e.event_name, ARRAY_LENGTH(e.items) AS item_rows,
    CASE
      WHEN e.event_name != 'page_view' THEN NULL
      WHEN p.name_key IS NOT NULL THEN 'product'
      WHEN REGEXP_CONTAINS(e.page_path, r'basket\.html') THEN 'basket'
      WHEN REGEXP_CONTAINS(e.page_path, r'yourinfo\.html') THEN 'checkout'
      WHEN REGEXP_CONTAINS(e.page_path, r'ordercompleted\.html') THEN 'order'
      WHEN REGEXP_CONTAINS(e.page_path, r'^google\+redesign/') THEN 'category'
    END AS page
  FROM `{target}.stg_event`(@start_date, @end_date) AS e
  LEFT JOIN `{target}.ref_product_name` AS p ON p.name_key = LOWER(e.page_title)
  WHERE e.session_key IS NOT NULL
), session AS (
  SELECT session_key, MIN(event_date) AS session_date,
    COUNTIF(page = 'category') > 0 AS category_page, COUNTIF(event_name = 'view_item' AND item_rows > 0) > 0 AS list_view,
    COUNTIF(page = 'product') > 0 AS product_page, COUNTIF(event_name = 'view_item' AND item_rows = 0) > 0 AS product_view,
    COUNTIF(page = 'basket') > 0 AS basket_page, COUNTIF(event_name = 'add_to_cart') > 0 AS cart_addition,
    COUNTIF(page = 'checkout') > 0 AS checkout_page, COUNTIF(event_name = 'begin_checkout') > 0 AS checkout_start,
    COUNTIF(page = 'order') > 0 AS order_page, COUNTIF(event_name = 'purchase') > 0 AS purchase
  FROM event
  GROUP BY session_key
)
SELECT CAST(FORMAT_DATE('%Y%m%d', session_date) AS INT64) AS date_key, c.stage_order, c.stage,
  COUNTIF(c.opened) AS sessions_on_page, COUNTIF(c.opened AND c.has_event) AS sessions_with_event, COUNTIF(c.has_event) AS sessions_with_any_event
FROM session, UNNEST([
  STRUCT(1 AS stage_order, 'Category page and view_item' AS stage, category_page AS opened, list_view AS has_event),
  STRUCT(2, 'Product page and view_item', product_page, product_view),
  STRUCT(3, 'Basket page and add_to_cart', basket_page, cart_addition),
  STRUCT(4, 'Checkout page and begin_checkout', checkout_page, checkout_start),
  STRUCT(5, 'Order confirmation and purchase', order_page, purchase)
]) AS c
GROUP BY 1, 2, 3
