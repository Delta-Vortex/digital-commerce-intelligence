-- One row per session and product. Item lists are expanded here only, so events and transactions keep their own count.
CREATE OR REPLACE TABLE `{target}.int_session_product` AS
WITH source_event AS (
  SELECT session_key, event_name, page_title,
    ARRAY(
      SELECT AS STRUCT REGEXP_REPLACE(TRIM(item_name), r'\s+', ' ') AS item_name, quantity
      FROM UNNEST(items)
    ) AS items
  FROM `{target}.stg_event`(@start_date, @end_date)
  WHERE event_name IN ('page_view', 'add_to_cart') AND session_key IS NOT NULL
), activity AS (
  -- Product pages are recognised by their title. The view_item event is missing on many of them, so it is not used here.
  SELECT session_key, page_title AS product_name, 1 AS page_views, 0 AS cart_additions, 0 AS units, 0.0 AS revenue, 0 AS purchases
  FROM source_event
  WHERE event_name = 'page_view' AND LOWER(page_title) IN (SELECT name_key FROM `{target}.ref_product_name`)
  UNION ALL
  -- A cart event repeats the products listed on the page. Only the added product has a quantity.
  SELECT e.session_key, item.item_name, 0, 1, 0, 0.0, 0
  FROM source_event AS e, UNNEST(e.items) AS item
  WHERE e.event_name = 'add_to_cart' AND item.quantity IS NOT NULL
  UNION ALL
  SELECT p.session_key, item.item_name, 0, 0, IFNULL(item.quantity, 0), IFNULL(item.item_revenue, 0), 1
  FROM `{target}.int_purchase` AS p, UNNEST(p.items) AS item
  WHERE p.is_counted
), named AS (
  SELECT a.* EXCEPT (product_name),
    CASE
      WHEN a.product_name IS NULL OR a.product_name IN ('', '(not set)') THEN 'Unknown product'
      ELSE COALESCE(m.product_name, a.product_name)
    END AS product_name
  FROM activity AS a
  LEFT JOIN `{target}.ref_product_alias` AS m ON m.recorded_name_key = LOWER(a.product_name)
)
SELECT session_key, LOWER(product_name) AS product_name_key, MIN(product_name) AS product_name,
  SUM(page_views) AS page_views,
  SUM(cart_additions) AS cart_additions,
  SUM(purchases) AS purchase_rows,
  SUM(units) AS units,
  SUM(revenue) AS revenue
FROM named
GROUP BY session_key, product_name_key
