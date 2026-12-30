-- Event parameters and the value type each one uses.
SELECT p.key, COUNT(*) AS rows_found, COUNT(DISTINCT event_name) AS event_names,
  COUNTIF(p.value.string_value IS NOT NULL) AS string_values,
  COUNTIF(p.value.int_value IS NOT NULL) AS int_values,
  COUNTIF(p.value.float_value IS NOT NULL OR p.value.double_value IS NOT NULL) AS decimal_values,
  APPROX_TOP_COUNT(p.value.string_value, 1)[SAFE_OFFSET(0)].value AS most_common_string
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`, UNNEST(event_params) AS p
WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
GROUP BY p.key
ORDER BY rows_found DESC
