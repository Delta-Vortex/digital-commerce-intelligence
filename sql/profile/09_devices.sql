-- Devices and session attributes that change within a session.
SELECT device.category, device.operating_system, platform, COUNT(*) AS events, COUNT(DISTINCT user_pseudo_id) AS users
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN @start_suffix AND @end_suffix
GROUP BY 1, 2, 3
ORDER BY events DESC
LIMIT 40
