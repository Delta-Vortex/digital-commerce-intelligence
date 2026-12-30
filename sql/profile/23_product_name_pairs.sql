-- Products sold under a name that is never displayed: which product was added to the cart in the same session?
WITH i AS (
  SELECT CONCAT(user_pseudo_id, '-', CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)) AS session_key, event_name, REGEXP_REPLACE(TRIM(item.item_name), r'\s+', ' ') AS name, item.quantity, item.price
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`, UNNEST(items) AS item
  WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix AND event_name IN ('view_item', 'add_to_cart', 'purchase')
), shown AS (
  SELECT DISTINCT name FROM i WHERE event_name = 'view_item'
), sold AS (
  SELECT DISTINCT session_key, name, price FROM i WHERE event_name = 'purchase' AND name NOT IN (SELECT name FROM shown WHERE name IS NOT NULL) AND name != '(not set)'
), added AS (
  SELECT DISTINCT session_key, name, price FROM i WHERE event_name = 'add_to_cart' AND quantity IS NOT NULL
)
SELECT sold.name AS sold_name, sold.price AS sold_price, added.name AS added_name, added.price AS added_price, COUNT(DISTINCT sold.session_key) AS sessions,
  (SELECT COUNT(DISTINCT s.session_key) FROM sold AS s WHERE s.name = sold.name) AS sessions_sold
FROM sold LEFT JOIN added USING (session_key)
GROUP BY 1, 2, 3, 4 QUALIFY ROW_NUMBER() OVER (PARTITION BY sold_name ORDER BY COUNT(DISTINCT sold.session_key) DESC) <= 6
ORDER BY sold_name, sessions DESC
