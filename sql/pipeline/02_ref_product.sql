-- Product names that differ between product pages, item lists and orders. Evidence for each pair: docs/business_rules.md
CREATE OR REPLACE TABLE `{target}.ref_product_alias` AS
SELECT LOWER(recorded_name) AS recorded_name_key, product_name
FROM UNNEST([
  -- Name on orders, never displayed in the shop
  STRUCT('Google F/C Longsleeve Charcoal' AS recorded_name, 'Google F/C Long Sleeve Tee Charcoal' AS product_name),
  STRUCT('Google F/C Longsleeve Ash', 'Google F/C Long Sleeve Tee Ash'),
  STRUCT('Google Unisex Eco Tee Black', 'Google Eco Tee Black'),
  STRUCT('Womens Google Striped LS', "Google Women's Striped L/S"),
  STRUCT('Unisex Google Pocket Tee Grey', 'Google Pocket Tee Grey'),
  STRUCT('Youth Jumbo Print Tee White', 'Google Youth Jumbo Print Tee White'),
  STRUCT('Unisex Google Jumbo Print Tee White', 'Google Jumbo Print Tee White'),
  STRUCT('Android Iconic 4&quot; Decal', 'Android Iconic 4" Decal'),
  -- Name in the page title, not used in item lists or orders
  STRUCT('Android Iconic Hat V.2 Black', 'Android Iconic Hat Black'),
  STRUCT('Noogler Android Figure 2019', 'Noogler Android Figure'),
  STRUCT('Android Iconic Sock', 'Android Iconic Socks'),
  STRUCT('Google Incognito Zippack', 'Google Incognito Zip Pack'),
  STRUCT('Google F/C Long Sleeve Charcoal', 'Google F/C Long Sleeve Tee Charcoal'),
  STRUCT('Google Perk Thermal Cup', 'Google Perk Thermal Tumbler'),
  STRUCT('Android Iconic Crew', 'Android Iconic Crewneck Sweatshirt'),
  STRUCT('Stainless Bent Straw/ Cleaner', 'Stainless Bent Straw/Cleaner'),
  STRUCT('Stainless Straight Straw/ Cleaner', 'Stainless Straight Straw/Cleaner'),
  STRUCT('Google 24oz Ring Bottle Red', 'Google 24 oz Ring Bottle Red'),
  STRUCT('Android Iconic 4in Decal', 'Android Iconic 4" Decal'),
  STRUCT('The Google Merchandise Store/Maze Pen', 'Maze Pen'),
  STRUCT('The Google Merchandise Store/Malibu Sunglasses', 'Malibu Sunglasses'),
  STRUCT('The Google Merchandise Store/Gift Card - $25.00', 'Gift Card - $25.00'),
  STRUCT('The Google Merchandise Store/Gift Card - $50.00', 'Gift Card - $50.00'),
  STRUCT('Gift Card- $100.00', 'Gift Card - $100.00'),
  STRUCT('The Google Merchandise Store/Gift Card - $100.00', 'Gift Card - $100.00')
]);

-- Every name that identifies a product. Used to recognise product pages by their title.
CREATE OR REPLACE TABLE `{target}.ref_product_name` AS
SELECT recorded_name_key AS name_key FROM `{target}.ref_product_alias`
UNION DISTINCT
SELECT LOWER(REGEXP_REPLACE(TRIM(item.item_name), r'\s+', ' '))
FROM `{target}.stg_event`(@start_date, @end_date) AS e, UNNEST(e.items) AS item
WHERE e.event_name IN ('view_item', 'add_to_cart', 'purchase') AND item.item_name NOT IN ('', '(not set)')
UNION DISTINCT  -- Product pages send a view_item event without products
SELECT LOWER(page_title)
FROM `{target}.stg_event`(@start_date, @end_date)
WHERE event_name = 'view_item' AND ARRAY_LENGTH(items) = 0 AND page_title NOT IN ('', 'Lifestyle', 'Page Unavailable')
