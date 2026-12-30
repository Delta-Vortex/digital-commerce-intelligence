-- Raw input for the independent check. Reads the source directly and does not use the pipeline.
-- One row per user: every funnel event as session:event:time.
SELECT user_pseudo_id AS user_key,
  STRING_AGG(CONCAT(CAST(p.value.int_value AS STRING), ':', event_name, ':', CAST(event_timestamp AS STRING)), ',') AS events
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`, UNNEST(event_params) AS p
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131' AND p.key = 'ga_session_id'
  AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
GROUP BY user_pseudo_id
