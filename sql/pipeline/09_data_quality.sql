-- Data quality indicators for the report. Each row is one check over the whole period.
CREATE OR REPLACE TABLE `{target}.rpt_data_quality` AS
WITH event AS (
  SELECT
    COUNT(*) AS events,
    COUNTIF(user_key IS NULL) AS no_user,
    COUNTIF(session_key IS NULL) AS no_session,
    COUNTIF(event_name = 'purchase' AND session_key IS NULL) AS purchase_no_session,
    COUNTIF(event_name = 'view_item') AS view_events,
    COUNTIF(event_name = 'view_item' AND ARRAY_LENGTH(items) > 0) AS list_view_events,
    COUNTIF(event_name = 'add_to_cart') AS cart_events,
    COUNTIF(event_name = 'add_to_cart' AND NOT EXISTS (SELECT 1 FROM UNNEST(items) WHERE quantity IS NOT NULL)) AS cart_unknown_product
  FROM `{target}.stg_event`(@start_date, @end_date)
), session AS (
  SELECT
    COUNT(*) AS sessions,
    COUNTIF(channel_evidence = 'No source at the start') AS no_source,
    COUNTIF(channel_evidence = 'Hidden by Google') AS hidden_source,
    COUNTIF(source_timing IN ('Later, before checkout', 'During or after checkout')) AS late_source,
    COUNTIF(has_self_referral) AS self_referral,
    COUNTIF(channel = 'Self-referral') AS only_self_referral,
    COUNTIF(is_organic_with_ad_click) AS organic_with_ad_click,
    COUNTIF(crosses_midnight) AS crosses_midnight,
    COUNTIF(purchase_events > 0) AS buying,
    COUNTIF(purchase_events > 0 AND funnel_step < 4) AS buying_incomplete,
    COUNTIF(purchase_events = 0 AND ((cart_additions > 0 AND funnel_step < 2) OR (checkout_starts > 0 AND funnel_step < 3))) AS not_buying_incomplete
  FROM `{target}.int_session`
), first_user AS (
  SELECT COUNT(*) AS users, COUNTIF(channels > 1) AS several_channels
  FROM (SELECT user_key, COUNT(DISTINCT CONCAT(first_user_source, first_user_medium)) AS channels FROM `{target}.int_session` GROUP BY user_key)
), purchase AS (
  SELECT
    COUNT(*) AS purchases,
    COUNTIF(purchase_status = 'No usable transaction ID') AS no_id,
    COUNTIF(purchase_status = 'Repeated transaction') AS repeated,
    COUNTIF(purchase_status = 'ID shared by several customers') AS shared,
    COUNTIF(revenue IS NULL) AS no_revenue,
    COUNTIF(is_possible_repeat) AS possible_repeat
  FROM `{target}.int_purchase`
)
SELECT check_order, area, check_name, affected, total, treatment
FROM event, session, first_user, purchase, UNNEST([
  STRUCT(1 AS check_order, 'Identifiers' AS area, 'Events without a user ID' AS check_name, no_user AS affected, events AS total, 'Would be left out of users and sessions' AS treatment),
  STRUCT(2, 'Identifiers', 'Events without a session ID', no_session, events, 'Would be left out of sessions'),
  STRUCT(3, 'Purchases', 'Purchase events without a valid session', purchase_no_session, purchases, 'Counted apart from the conversion rate'),
  STRUCT(4, 'Purchases', 'Purchase events without a usable transaction ID', no_id, purchases, 'Kept in recorded revenue, left out of average order value'),
  STRUCT(5, 'Purchases', 'Repeated events of the same transaction', repeated, purchases, 'Counted once'),
  STRUCT(6, 'Purchases', 'Purchase events with an ID shared by several customers', shared, purchases, 'Kept in recorded revenue, left out of average order value'),
  STRUCT(7, 'Purchases', 'Purchase events without an amount', no_revenue, purchases, 'Session counts as purchasing. No amount is estimated'),
  STRUCT(8, 'Purchases', 'Possible repeats that have no ID to prove it', possible_repeat, purchases, 'Kept and reported'),
  STRUCT(9, 'Funnel', 'Purchasing sessions that miss a step or have another order', buying_incomplete, buying, 'In the session conversion rate, not in the ordered funnel'),
  STRUCT(10, 'Funnel', 'Other sessions with a later step but not the one before', not_buying_incomplete, sessions - buying, 'Counted up to the last step reached in order'),
  STRUCT(11, 'Products', 'Product view events that show a list of products', list_view_events, view_events, 'In the funnel, not in product page views'),
  STRUCT(12, 'Products', 'Cart events that do not say which product was added', cart_unknown_product, cart_events, 'In the funnel, not in product figures'),
  STRUCT(13, 'Acquisition', 'Sessions without a source on the landing page', no_source, sessions, 'Shown as Unknown'),
  STRUCT(14, 'Acquisition', 'Sessions whose source was hidden by Google', hidden_source, sessions, 'Shown as Unknown'),
  STRUCT(15, 'Acquisition', 'Sessions that land with the shop as their own referrer', self_referral, sessions, 'The first other source is used if there is one'),
  STRUCT(16, 'Acquisition', 'Sessions with no source except the shop itself', only_self_referral, sessions, 'Shown as Self-referral'),
  STRUCT(17, 'Acquisition', 'Organic sessions with a Google Ads click ID', organic_with_ad_click, sessions, 'Counted as Google Ads'),
  STRUCT(18, 'Acquisition', 'Users with several first sources', several_channels, users, 'The earliest session decides'),
  STRUCT(19, 'Acquisition', 'Sessions with a source that first appears after the landing page', late_source, sessions, 'Not used for the channel'),
  STRUCT(20, 'Time', 'Sessions that continue after midnight', crosses_midnight, sessions, 'One session, on the date it started')
])
