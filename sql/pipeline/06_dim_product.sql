-- One row per product name. IDs cannot be used: one product has several, and they differ between the shop pages and the orders.
CREATE OR REPLACE TABLE `{target}.dim_product` AS
WITH category_row AS (
  SELECT LOWER(COALESCE(m.product_name, i.item_name)) AS product_name_key, i.item_category, i.item_rows
  FROM (
    SELECT REGEXP_REPLACE(TRIM(item.item_name), r'\s+', ' ') AS item_name, item.item_category, COUNT(*) AS item_rows
    FROM `{target}.stg_event`(@start_date, @end_date) AS e, UNNEST(e.items) AS item
    WHERE e.event_name IN ('view_item', 'add_to_cart', 'purchase')
    GROUP BY 1, 2
  ) AS i
  LEFT JOIN `{target}.ref_product_alias` AS m ON m.recorded_name_key = LOWER(i.item_name)
), typed AS (  -- Sale, New, Shop by Brand and Campus Collection say how a product is promoted, not what it is
  SELECT product_name_key, item_rows,
    CASE
      WHEN REGEXP_CONTAINS(item_category, r"Apparel|Men's|Women's|Kid|Hats|Socks|T-Shirts") THEN 'Apparel'
      WHEN REGEXP_CONTAINS(item_category, r'Drinkware|Mugs|Bottles') THEN 'Drinkware'
      WHEN REGEXP_CONTAINS(item_category, r'Bags|Backpacks|Totes') THEN 'Bags'
      WHEN REGEXP_CONTAINS(item_category, r'Stationery|Office|Notebooks|Writing|Stickers') THEN 'Stationery and office'
      WHEN REGEXP_CONTAINS(item_category, r'Gift Card') THEN 'Gift cards'
      WHEN REGEXP_CONTAINS(item_category, r'Accessories|Small Goods|Fun|Electronics') THEN 'Accessories'
    END AS category
  FROM category_row
), best AS (
  SELECT product_name_key, category
  FROM typed
  WHERE category IS NOT NULL
  GROUP BY product_name_key, category
  QUALIFY ROW_NUMBER() OVER (PARTITION BY product_name_key ORDER BY SUM(item_rows) DESC, category) = 1
), used AS (
  SELECT product_name_key, MIN(product_name) AS product_name
  FROM `{target}.int_session_product`
  GROUP BY product_name_key
)
SELECT
  ROW_NUMBER() OVER (ORDER BY u.product_name_key) AS product_key,
  u.product_name_key,
  u.product_name,
  CASE
    WHEN u.product_name_key = 'unknown product' THEN 'Unknown'
    WHEN b.category IS NOT NULL THEN b.category
    WHEN REGEXP_CONTAINS(u.product_name_key, r'\b(tee|t-shirt|hoodie|sweatshirt|crew|onesie|jacket|hat|cap|beanie|sock|socks|vest|polo|longsleeve|bib|pullover)\b') THEN 'Apparel'
    WHEN REGEXP_CONTAINS(u.product_name_key, r'\b(mug|bottle|tumbler|cup|glass)\b') THEN 'Drinkware'
    WHEN REGEXP_CONTAINS(u.product_name_key, r'\b(bag|tote|backpack|pack)\b') THEN 'Bags'
    WHEN REGEXP_CONTAINS(u.product_name_key, r'\b(pen|pencil|notebook|journal|sticker|stickers)\b') THEN 'Stationery and office'
    WHEN REGEXP_CONTAINS(u.product_name_key, r'\b(pin|magnet|keychain|lanyard)\b') THEN 'Accessories'
    ELSE 'Other'
  END AS category
FROM used AS u
LEFT JOIN best AS b ON b.product_name_key = u.product_name_key
