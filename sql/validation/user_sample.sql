-- Raw input for the independent check. Reads the source directly and does not use the pipeline.
-- Every event of 1 in 20 users.
SELECT user_pseudo_id AS user_key, event_date, event_timestamp, event_name,
  ARRAY(SELECT CONCAT(key, '=', COALESCE(value.string_value, CAST(value.int_value AS STRING), '')) FROM UNNEST(event_params) WHERE key IN ('ga_session_id', 'source', 'medium', 'gclid', 'dclid')) AS params
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131' AND MOD(ABS(FARM_FINGERPRINT(user_pseudo_id)), 20) = 0
