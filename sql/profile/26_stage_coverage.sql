-- Tracking coverage per day: sessions that opened a page, and how many of them also have the event that belongs to it.
WITH e AS (
  SELECT event_date, CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)) AS session_key, event_name, LOWER(REGEXP_EXTRACT((SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location'), r'^https?://[^/]+/([^?#]*)')) AS page FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
), s AS (
  SELECT MIN(event_date) AS day, session_key,
    LOGICAL_OR(event_name = 'page_view' AND page LIKE '%basket.html%') AS basket, LOGICAL_OR(event_name = 'add_to_cart') AS cart,
    LOGICAL_OR(event_name = 'page_view' AND page LIKE '%yourinfo.html%') AS info, LOGICAL_OR(event_name = 'page_view' AND page LIKE '%payment.html%') AS payment, LOGICAL_OR(event_name = 'begin_checkout') AS checkout,
    LOGICAL_OR(event_name = 'page_view' AND page LIKE '%ordercompleted.html%') AS completed, LOGICAL_OR(event_name = 'purchase') AS purchase,
    LOGICAL_OR(event_name = 'page_view' AND page LIKE 'google+redesign/%') AS shop_page, LOGICAL_OR(event_name = 'view_item') AS view_item
  FROM e GROUP BY session_key
)
SELECT day, COUNTIF(shop_page) AS shop_page, COUNTIF(shop_page AND view_item) AS shop_page_with_view_item, COUNTIF(view_item) AS view_item,
  COUNTIF(basket) AS basket, COUNTIF(basket AND cart) AS basket_with_add_to_cart, COUNTIF(cart) AS add_to_cart,
  COUNTIF(info) AS info, COUNTIF(info AND checkout) AS info_with_begin_checkout, COUNTIF(payment) AS payment, COUNTIF(checkout) AS begin_checkout,
  COUNTIF(completed) AS completed, COUNTIF(completed AND purchase) AS completed_with_purchase, COUNTIF(purchase) AS purchase
FROM s GROUP BY day ORDER BY day
