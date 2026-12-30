-- One row per session, with its acquisition and its progress through the ordered funnel.
CREATE OR REPLACE TABLE `{target}.int_session` AS
WITH event AS (
  SELECT * EXCEPT (items),
    event_name = 'page_view' AND LOWER(page_title) IN (SELECT name_key FROM `{target}.ref_product_name`) AS is_product_page,
    (source IS NOT NULL OR medium IS NOT NULL) AND NOT REGEXP_CONTAINS(IFNULL(source, ''), r'googlemerchandisestore\.com$') AS is_external_source,
    REGEXP_CONTAINS(IFNULL(source, ''), r'googlemerchandisestore\.com$') AS is_self_referral
  FROM `{target}.stg_event`(@start_date, @end_date)
  WHERE session_key IS NOT NULL
), first_page AS (
  SELECT session_key, MIN(event_timestamp) AS first_page_at FROM event WHERE event_name = 'page_view' GROUP BY session_key
), second_page AS (
  SELECT e.session_key, MIN(e.event_timestamp) AS second_page_at
  FROM event AS e JOIN first_page AS f ON f.session_key = e.session_key
  WHERE e.event_name = 'page_view' AND e.event_timestamp > f.first_page_at
  GROUP BY e.session_key
), landing AS (  -- Acquisition: only what is recorded before the visitor opens a second page
  SELECT e.session_key,
    ARRAY_AGG(IF(is_external_source, STRUCT(source AS source, medium AS medium), NULL) IGNORE NULLS ORDER BY event_timestamp, source, medium LIMIT 1)[SAFE_OFFSET(0)] AS external,
    LOGICAL_OR(is_self_referral) AS has_self_referral,
    LOGICAL_OR(has_google_ads_click) AS has_google_ads_click,
    LOGICAL_OR(has_display_click) AS has_display_click
  FROM event AS e LEFT JOIN second_page AS p ON p.session_key = e.session_key
  WHERE p.second_page_at IS NULL OR e.event_timestamp < p.second_page_at
  GROUP BY e.session_key
), session AS (
  SELECT
    session_key,
    MIN(user_key) AS user_key,
    MIN(session_number) AS session_number,
    MIN(event_timestamp) AS started_at,
    MIN(event_date) AS session_date,
    MAX(event_date) > MIN(event_date) AS crosses_midnight,
    MIN(device) AS device,
    MIN(country) AS country,
    MIN(continent) AS continent,
    ARRAY_AGG(IF(is_external_source, STRUCT(source AS source, medium AS medium), NULL) IGNORE NULLS ORDER BY event_timestamp, source, medium LIMIT 1)[SAFE_OFFSET(0)] AS external,
    LOGICAL_OR(is_self_referral) AS has_self_referral,
    LOGICAL_OR(has_google_ads_click) AS has_google_ads_click,
    LOGICAL_OR(has_display_click) AS has_display_click,
    MIN(IF(source IS NOT NULL OR medium IS NOT NULL OR has_google_ads_click OR has_display_click, event_timestamp, NULL)) AS source_recorded_at,
    MIN(IF(event_name = 'begin_checkout', event_timestamp, NULL)) AS first_checkout_at,
    ARRAY_AGG(STRUCT(first_user_source AS source, first_user_medium AS medium) ORDER BY event_timestamp, first_user_source, first_user_medium LIMIT 1)[SAFE_OFFSET(0)] AS first_user,
    COUNT(*) AS events,
    COUNTIF(event_name = 'page_view') AS page_views,
    COUNTIF(event_name = 'view_item') AS product_views,
    COUNTIF(is_product_page) AS product_page_views,
    COUNTIF(event_name = 'add_to_cart') AS cart_additions,
    COUNTIF(event_name = 'begin_checkout') AS checkout_starts,
    COUNTIF(event_name = 'purchase') AS purchase_events,
    MIN(IF(event_name = 'view_item', event_timestamp, NULL)) AS viewed_at
  FROM event
  GROUP BY session_key
), step AS (
  SELECT session_key, event_name, event_timestamp
  FROM event
  WHERE event_name IN ('add_to_cart', 'begin_checkout', 'purchase')
), cart AS (  -- Each stage needs an event at or after the moment the stage before it was reached
  SELECT s.session_key, MIN(e.event_timestamp) AS added_at
  FROM session AS s JOIN step AS e ON e.session_key = s.session_key
  WHERE e.event_name = 'add_to_cart' AND e.event_timestamp >= s.viewed_at
  GROUP BY s.session_key
), checkout AS (
  SELECT c.session_key, MIN(e.event_timestamp) AS checkout_at
  FROM cart AS c JOIN step AS e ON e.session_key = c.session_key
  WHERE e.event_name = 'begin_checkout' AND e.event_timestamp >= c.added_at
  GROUP BY c.session_key
), bought AS (
  SELECT c.session_key, MIN(e.event_timestamp) AS purchased_at
  FROM checkout AS c JOIN step AS e ON e.session_key = c.session_key
  WHERE e.event_name = 'purchase' AND e.event_timestamp >= c.checkout_at
  GROUP BY c.session_key
), first_cart AS (
  SELECT user_key, MIN(event_timestamp) AS first_added_at FROM event WHERE event_name = 'add_to_cart' GROUP BY user_key
), money AS (
  SELECT session_key,
    SUM(IF(is_counted, revenue, NULL)) AS revenue,
    SUM(IF(purchase_status = 'Valid transaction', revenue, NULL)) AS valid_revenue,
    COUNTIF(purchase_status = 'Valid transaction') AS valid_transactions
  FROM `{target}.int_purchase`
  GROUP BY session_key
)
SELECT
  s.* EXCEPT (external, first_user, viewed_at, has_self_referral, has_google_ads_click, has_display_click, source_recorded_at, first_checkout_at),
  CASE
    WHEN l.has_google_ads_click THEN 'google'
    WHEN l.has_display_click THEN 'display network'
    WHEN l.external IS NOT NULL THEN IFNULL(l.external.source, '(not recorded)')
    WHEN l.has_self_referral THEN 'shop.googlemerchandisestore.com'
    ELSE '(not recorded)'
  END AS source,
  CASE
    WHEN l.has_google_ads_click THEN 'cpc'
    WHEN l.has_display_click THEN 'display'
    WHEN l.external IS NOT NULL THEN IFNULL(l.external.medium, '(not recorded)')
    WHEN l.has_self_referral THEN 'referral'
    ELSE '(not recorded)'
  END AS medium,
  CASE
    WHEN l.has_google_ads_click THEN 'Google Ads'
    WHEN l.has_display_click THEN 'Display'
    WHEN l.external IS NULL AND l.has_self_referral THEN 'Self-referral'
    WHEN l.external IS NULL THEN 'Unknown'
    WHEN l.external.medium = 'cpc' THEN 'Google Ads'
    WHEN l.external.medium = 'organic' THEN 'Organic Search'
    WHEN l.external.medium = '(none)' THEN 'Direct'
    WHEN l.external.medium = 'affiliate' THEN 'Affiliate'
    WHEN l.external.medium = 'email' THEN 'Email'
    WHEN l.external.medium = 'referral' AND REGEXP_CONTAINS(IFNULL(l.external.source, ''), r'doubleclick\.net|googlesyndication\.com|2mdn\.net') THEN 'Display'
    WHEN l.external.medium = 'referral' THEN 'Referral'
    ELSE 'Unknown'
  END AS channel,
  CASE
    WHEN l.has_google_ads_click OR l.has_display_click THEN 'Ad click ID'
    WHEN l.external.medium IN ('cpc', 'organic', '(none)', 'affiliate', 'email', 'referral') THEN 'Recorded source'
    WHEN l.external IS NOT NULL THEN 'Hidden by Google'
    WHEN l.has_self_referral THEN 'Shop as its own referrer'
    ELSE 'No source at the start'
  END AS channel_evidence,
  -- The channel if a source from any moment of the session were accepted. Only used to show the effect of the landing page rule.
  CASE
    WHEN s.has_google_ads_click THEN 'Google Ads'
    WHEN s.has_display_click THEN 'Display'
    WHEN s.external IS NULL AND s.has_self_referral THEN 'Self-referral'
    WHEN s.external IS NULL THEN 'Unknown'
    WHEN s.external.medium = 'cpc' THEN 'Google Ads'
    WHEN s.external.medium = 'organic' THEN 'Organic Search'
    WHEN s.external.medium = '(none)' THEN 'Direct'
    WHEN s.external.medium = 'affiliate' THEN 'Affiliate'
    WHEN s.external.medium = 'email' THEN 'Email'
    WHEN s.external.medium = 'referral' AND REGEXP_CONTAINS(IFNULL(s.external.source, ''), r'doubleclick\.net|googlesyndication\.com|2mdn\.net') THEN 'Display'
    WHEN s.external.medium = 'referral' THEN 'Referral'
    ELSE 'Unknown'
  END AS channel_any_time,
  CASE
    WHEN s.source_recorded_at IS NULL THEN 'No source in the session'
    WHEN p.second_page_at IS NULL OR s.source_recorded_at < p.second_page_at THEN 'On the landing page'
    WHEN s.first_checkout_at IS NULL OR s.source_recorded_at < s.first_checkout_at THEN 'Later, before checkout'
    ELSE 'During or after checkout'
  END AS source_timing,
  l.has_google_ads_click AND l.external.medium = 'organic' AS is_organic_with_ad_click,
  l.has_self_referral AS has_self_referral,
  IFNULL(first_user.source, '(not recorded)') AS first_user_source,
  IFNULL(first_user.medium, '(not recorded)') AS first_user_medium,
  CASE
    WHEN REGEXP_CONTAINS(IFNULL(first_user.source, ''), r'googlemerchandisestore\.com$') THEN 'Self-referral'
    WHEN first_user.medium = 'cpc' THEN 'Google Ads'
    WHEN first_user.medium = 'organic' THEN 'Organic Search'
    WHEN first_user.medium = '(none)' THEN 'Direct'
    WHEN first_user.medium = 'referral' THEN 'Referral'
    ELSE 'Unknown'
  END AS first_user_channel,
  CASE
    WHEN bought.purchased_at IS NOT NULL THEN 4
    WHEN checkout.checkout_at IS NOT NULL THEN 3
    WHEN cart.added_at IS NOT NULL THEN 2
    WHEN s.viewed_at IS NOT NULL THEN 1
    ELSE 0
  END AS funnel_step,
  CASE
    WHEN s.purchase_events = 0 THEN NULL
    WHEN bought.purchased_at IS NOT NULL THEN 'Every step in order'
    WHEN s.product_views = 0 THEN 'No product view recorded'
    WHEN s.cart_additions = 0 AND first_cart.first_added_at < s.started_at THEN 'Cart addition in an earlier session'
    WHEN s.cart_additions = 0 THEN 'No cart addition recorded'
    WHEN s.checkout_starts = 0 THEN 'No checkout start recorded'
    ELSE 'Steps recorded in another order'
  END AS purchase_path,
  IFNULL(money.revenue, 0) AS revenue,
  IFNULL(money.valid_revenue, 0) AS valid_revenue,
  IFNULL(money.valid_transactions, 0) AS valid_transactions
FROM session AS s
JOIN landing AS l ON l.session_key = s.session_key
LEFT JOIN second_page AS p ON p.session_key = s.session_key
LEFT JOIN cart ON cart.session_key = s.session_key
LEFT JOIN checkout ON checkout.session_key = s.session_key
LEFT JOIN bought ON bought.session_key = s.session_key
LEFT JOIN first_cart ON first_cart.user_key = s.user_key
LEFT JOIN money ON money.session_key = s.session_key
