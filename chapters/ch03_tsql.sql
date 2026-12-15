\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 3 章（T-SQL / Babelfish 版）：進階視窗函式與時間序列（Q21–Q30）
\echo '### Q21'
-- @R 另：SUM() 回傳 numeric(38,8)，再 /7 會 Arithmetic overflow（SQL Server 會自動降 scale）-> 先 CAST 成 decimal(18,2)。RANGE BETWEEN INTERVAL '6 days' PRECEDING 在 T-SQL 不存在（SQL Server 也只允許 UNBOUNDED/CURRENT ROW）-> 相關子查詢按日期區間加總；ROWS 版不變
WITH daily AS (
  SELECT CAST(order_at AS date) AS d, SUM(total_amount) AS revenue
  FROM shop.orders
  WHERE status IN ('PAID','SHIPPED')
    AND order_at >= CAST('2026-06-01 00:00:00 +08:00' AS datetimeoffset) AND order_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset)
  GROUP BY CAST(order_at AS date)),
x AS (
  SELECT d, revenue,
         SUM(revenue) OVER (ORDER BY d ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS rows_7,
         (SELECT SUM(y.revenue) FROM daily y WHERE y.d >= DATEADD(DAY, -6, daily.d) AND y.d <= daily.d) AS range_7d,
         SUM(revenue) OVER (ORDER BY d) AS running_total
  FROM daily)
SELECT CONVERT(varchar(10), d, 23) AS sale_day, revenue, rows_7, range_7d, ROUND(CAST(range_7d AS decimal(18,2)) / 7, 2) AS avg_7d, running_total
FROM x ORDER BY d;

\echo '### Q22'
-- @R generate_series -> 遞迴 CTE（以 < 終點為深度保護）；date_trunc('month') -> DATEFROMPARTS；具名 WINDOW -> 每個 OVER 重寫
WITH months AS (
  SELECT CAST('2026-01-01' AS date) AS ym
  UNION ALL
  SELECT DATEADD(MONTH, 1, ym) FROM months WHERE ym < CAST('2026-12-01' AS date)),
s AS (
  SELECT DATEFROMPARTS(YEAR(order_at), MONTH(order_at), 1) AS ym, SUM(total_amount) AS rev
  FROM shop.orders WHERE status IN ('PAID','SHIPPED') GROUP BY DATEFROMPARTS(YEAR(order_at), MONTH(order_at), 1)),
m AS (SELECT months.ym, COALESCE(s.rev, 0) AS revenue FROM months LEFT JOIN s ON s.ym = months.ym)
SELECT CONVERT(varchar(7), ym, 23) AS ym, revenue,
       LAG(revenue) OVER (ORDER BY ym) AS prev_month,
       ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY ym)) / NULLIF(LAG(revenue) OVER (ORDER BY ym), 0), 2) AS mom_pct,
       ROUND(100.0 * (revenue - LAG(revenue, 12) OVER (ORDER BY ym)) / NULLIF(LAG(revenue, 12) OVER (ORDER BY ym), 0), 2) AS yoy_pct,
       ROUND(100.0 * revenue / SUM(revenue) OVER (), 2) AS share_pct
FROM m
ORDER BY ym;

\echo '### Q23'
-- @R CONVERT(varchar, datetimeoffset, 108) 在 Babelfish 會忽略 style（回傳整串日期時間），改先 CAST 成 time。readings[1] 陣列下標 -> JSON_VALUE(readings,'$[0]')（Babelfish 的 JSON null 會回字串 'null'，需 NULLIF）；LAST_VALUE ... IGNORE NULLS 改走 COUNT 分組的經典寫法（IGNORE NULLS 見 Q23-ignore-nulls）
WITH r AS (
  SELECT device_id, sampled_at,
         CAST(NULLIF(JSON_VALUE(readings, '$[0]'), 'null') AS decimal(6,1)) AS temp,
         CAST(NULLIF(JSON_VALUE(readings, '$[1]'), 'null') AS decimal(6,1)) AS hum,
         CAST(NULLIF(JSON_VALUE(readings, '$[2]'), 'null') AS decimal(6,1)) AS pm25
  FROM events.metric_samples),
g AS (
  SELECT *, COUNT(temp) OVER (PARTITION BY device_id ORDER BY sampled_at) AS g1,
            COUNT(hum)  OVER (PARTITION BY device_id ORDER BY sampled_at) AS g2,
            COUNT(pm25) OVER (PARTITION BY device_id ORDER BY sampled_at) AS g3
  FROM r)
SELECT device_id, CONVERT(varchar(5), CAST(sampled_at AS time), 108) AS t,
       temp, MAX(temp) OVER (PARTITION BY device_id, g1) AS temp_filled,
       hum,  MAX(hum)  OVER (PARTITION BY device_id, g2) AS hum_filled,
       pm25, MAX(pm25) OVER (PARTITION BY device_id, g3) AS pm25_filled
FROM g
ORDER BY device_id, sampled_at;

\echo '### Q23-ignore-nulls'
-- @U SQL Server 2022 的 LAST_VALUE(x) IGNORE NULLS OVER (...)
-- @ALIAS Q23
SELECT device_id, CONVERT(varchar(5), CAST(sampled_at AS time), 108) AS t,
       LAST_VALUE(CAST(NULLIF(JSON_VALUE(readings, '$[0]'), 'null') AS decimal(6,1))) IGNORE NULLS OVER (PARTITION BY device_id ORDER BY sampled_at ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS temp_filled
FROM events.metric_samples ORDER BY device_id, sampled_at;

\echo '### Q23-classic-pg'
-- @R 經典寫法在 T-SQL 原樣可用（JSON_VALUE 取代陣列下標）
SELECT device_id, CONVERT(varchar(5), CAST(sampled_at AS time), 108) AS t, temp,
       FIRST_VALUE(temp) OVER (PARTITION BY device_id, grp ORDER BY sampled_at) AS temp_filled
FROM (
  SELECT device_id, sampled_at, CAST(NULLIF(JSON_VALUE(readings, '$[0]'), 'null') AS decimal(6,1)) AS temp,
         COUNT(CAST(NULLIF(JSON_VALUE(readings, '$[0]'), 'null') AS decimal(6,1))) OVER (PARTITION BY device_id ORDER BY sampled_at) AS grp
  FROM events.metric_samples) s
ORDER BY device_id, sampled_at;

\echo '### Q24-detail'
-- @R DATE - DATE -> DATEDIFF(DAY, 前, 後)；具名 WINDOW -> 內嵌
WITH v AS (SELECT customer_id, order_id, CAST(order_at AS date) AS d FROM shop.orders WHERE status IN ('PAID','SHIPPED'))
SELECT customer_id, order_id, CONVERT(varchar(10), d, 23) AS order_day,
       DATEDIFF(DAY, LAG(d) OVER (PARTITION BY customer_id ORDER BY d, order_id), d) AS gap_days
FROM v
WHERE customer_id IN (1, 2, 5)
ORDER BY customer_id, d, order_id;

\echo '### Q24'
-- @R 日期相減 -> DATEDIFF；GROUP BY 1 -> 包一層取別名；AVG(int) 在 T-SQL 是整數平均（PG 為 numeric）-> 先 CAST 成 decimal
WITH v AS (SELECT customer_id, order_id, CAST(order_at AS date) AS d FROM shop.orders WHERE status IN ('PAID','SHIPPED')),
g AS (SELECT customer_id, DATEDIFF(DAY, LAG(d) OVER (PARTITION BY customer_id ORDER BY d, order_id), d) AS gap_days FROM v),
b AS (SELECT CASE WHEN gap_days <= 7 THEN '00-07' WHEN gap_days <= 30 THEN '08-30' WHEN gap_days <= 90 THEN '31-90' ELSE '91+' END AS gap_bucket, gap_days
      FROM g WHERE gap_days IS NOT NULL)
SELECT gap_bucket, COUNT(*) AS gaps, MIN(gap_days) AS min_days, MAX(gap_days) AS max_days,
       ROUND(AVG(CAST(gap_days AS decimal(10,2))), 1) AS avg_days
FROM b GROUP BY gap_bucket ORDER BY gap_bucket;

\echo '### Q24-int-avg'
-- @D 陷阱示範：直接 AVG(int) 在 T-SQL 回傳整數（截斷），PG 回 numeric
SELECT AVG(x) AS avg_int FROM (VALUES (1), (2)) AS t(x);

\echo '### Q25'
-- @R USING -> ON；SELECT * 在 CTE 內照用
WITH p AS (
  SELECT p.product_id, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS revenue
  FROM shop.orders o JOIN shop.order_items i ON i.order_id = o.order_id JOIN shop.products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED') GROUP BY p.product_id, p.product_name),
c AS (
  SELECT *, 100.0 * revenue / SUM(revenue) OVER () AS sh,
         100.0 * SUM(revenue) OVER (ORDER BY revenue DESC, product_id ROWS UNBOUNDED PRECEDING) / SUM(revenue) OVER () AS cum
  FROM p)
SELECT product_name, revenue, ROUND(sh, 2) AS share_pct, ROUND(cum, 2) AS cum_pct,
       CASE WHEN cum - sh < 80 THEN 'A' ELSE 'B' END AS pareto_class
FROM c ORDER BY revenue DESC, product_id;

\echo '### Q26'
-- @R COUNT(DISTINCT x) FILTER (WHERE ...) -> COUNT(DISTINCT CASE WHEN ... THEN x END)；DATE + int -> DATEADD
WITH f AS (SELECT user_id, MIN(login_date) AS c FROM booking.user_logins GROUP BY user_id)
SELECT CONVERT(varchar(10), f.c, 23) AS cohort,
       COUNT(DISTINCT f.user_id) AS users,
       COUNT(DISTINCT CASE WHEN l.login_date =  DATEADD(DAY, 1, f.c)  THEN l.user_id END) AS d1,
       COUNT(DISTINCT CASE WHEN l.login_date =  DATEADD(DAY, 7, f.c)  THEN l.user_id END) AS d7,
       COUNT(DISTINCT CASE WHEN l.login_date >= DATEADD(DAY, 7, f.c)  THEN l.user_id END) AS d7_plus,
       COUNT(DISTINCT CASE WHEN l.login_date >= DATEADD(DAY, 30, f.c) THEN l.user_id END) AS d30_plus,
       ROUND(100.0 * COUNT(DISTINCT CASE WHEN l.login_date >= DATEADD(DAY, 7, f.c) THEN l.user_id END) / COUNT(DISTINCT f.user_id), 2) AS d7_plus_pct
FROM f JOIN booking.user_logins l ON l.user_id = f.user_id
GROUP BY f.c ORDER BY f.c;

\echo '### Q27'
-- @R LEFT JOIN LATERAL ... ON TRUE -> OUTER APPLY；+ INTERVAL '24 hours' -> DATEADD(HOUR, 24, ...)
WITH v AS (SELECT user_id, MIN(occurred_at) AS t0 FROM events.app_events WHERE event_type = 'page_view' GROUP BY user_id)
SELECT COUNT(*) AS view_users, COUNT(c.t) AS cart_users, COUNT(k.t) AS checkout_users, COUNT(p.t) AS purchase_users,
       ROUND(100.0 * COUNT(p.t) / COUNT(*), 2) AS overall_cvr_pct
FROM v
OUTER APPLY (SELECT MIN(e.occurred_at) AS t FROM events.app_events e
             WHERE e.user_id = v.user_id AND e.event_type = 'add_to_cart'
               AND e.occurred_at > v.t0 AND e.occurred_at <= DATEADD(HOUR, 24, v.t0)) c
OUTER APPLY (SELECT MIN(e.occurred_at) AS t FROM events.app_events e
             WHERE e.user_id = v.user_id AND e.event_type = 'checkout'
               AND e.occurred_at > c.t AND e.occurred_at <= DATEADD(HOUR, 24, v.t0)) k
OUTER APPLY (SELECT MIN(e.occurred_at) AS t FROM events.app_events e
             WHERE e.user_id = v.user_id AND e.event_type = 'purchase'
               AND e.occurred_at > k.t AND e.occurred_at <= DATEADD(HOUR, 24, v.t0)) p;

\echo '### Q28'
-- @R AVG(...) FILTER (WHERE ...) -> AVG(CASE WHEN ... THEN ... END)
WITH r AS (
  SELECT customer_id, total_amount,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY total_amount, order_id) AS rn_asc,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY total_amount DESC, order_id DESC) AS rn_desc,
         COUNT(*) OVER (PARTITION BY customer_id) AS n
  FROM shop.orders WHERE status IN ('PAID','SHIPPED'))
SELECT customer_id, MAX(n) AS orders, MIN(total_amount) AS min_amt, MAX(total_amount) AS max_amt,
       ROUND(AVG(total_amount), 2) AS raw_avg,
       ROUND(AVG(CASE WHEN rn_asc > 1 AND rn_desc > 1 THEN total_amount END), 2) AS trimmed_avg
FROM r WHERE n >= 3
GROUP BY customer_id ORDER BY customer_id;

\echo '### Q29'
-- @R generate_series -> 遞迴 CTE；boolean 欄位 -> 0/1；bool_and -> MIN(0/1)；INTERVAL -> DATEADD；具名 WINDOW -> 內嵌
WITH cities AS (SELECT DISTINCT city FROM shop.customers WHERE city IS NOT NULL),
months AS (SELECT CAST('2026-01-01' AS date) AS ym UNION ALL SELECT DATEADD(MONTH, 1, ym) FROM months WHERE ym < CAST('2026-06-01' AS date)),
s AS (SELECT c.city, DATEFROMPARTS(YEAR(o.order_at), MONTH(o.order_at), 1) AS ym, SUM(o.total_amount) AS sales
      FROM shop.orders o JOIN shop.customers c ON c.customer_id = o.customer_id WHERE o.status IN ('PAID','SHIPPED')
      GROUP BY c.city, DATEFROMPARTS(YEAR(o.order_at), MONTH(o.order_at), 1)),
g AS (SELECT ci.city, m.ym, COALESCE(s.sales, 0) AS sales FROM cities ci CROSS JOIN months m LEFT JOIN s ON s.city = ci.city AND s.ym = m.ym),
a AS (SELECT *, CASE WHEN sales > AVG(sales) OVER (PARTITION BY ym) THEN 1 ELSE 0 END AS above FROM g),
b AS (SELECT *, MIN(above) OVER (PARTITION BY city ORDER BY ym ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS all3,
                COUNT(*) OVER (PARTITION BY city ORDER BY ym ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS n3
      FROM a)
SELECT city, CONVERT(varchar(7), DATEADD(MONTH, -2, ym), 23) AS start_month, CONVERT(varchar(7), ym, 23) AS end_month
FROM b WHERE all3 = 1 AND n3 = 3
ORDER BY city, ym;

\echo '### Q29-two'
-- @R 同上，視窗改 1 PRECEDING
WITH cities AS (SELECT DISTINCT city FROM shop.customers WHERE city IS NOT NULL),
months AS (SELECT CAST('2026-01-01' AS date) AS ym UNION ALL SELECT DATEADD(MONTH, 1, ym) FROM months WHERE ym < CAST('2026-06-01' AS date)),
s AS (SELECT c.city, DATEFROMPARTS(YEAR(o.order_at), MONTH(o.order_at), 1) AS ym, SUM(o.total_amount) AS sales
      FROM shop.orders o JOIN shop.customers c ON c.customer_id = o.customer_id WHERE o.status IN ('PAID','SHIPPED')
      GROUP BY c.city, DATEFROMPARTS(YEAR(o.order_at), MONTH(o.order_at), 1)),
g AS (SELECT ci.city, m.ym, COALESCE(s.sales, 0) AS sales FROM cities ci CROSS JOIN months m LEFT JOIN s ON s.city = ci.city AND s.ym = m.ym),
a AS (SELECT *, CASE WHEN sales > AVG(sales) OVER (PARTITION BY ym) THEN 1 ELSE 0 END AS above FROM g),
b AS (SELECT *, MIN(above) OVER (PARTITION BY city ORDER BY ym ROWS BETWEEN 1 PRECEDING AND CURRENT ROW) AS all2,
                COUNT(*) OVER (PARTITION BY city ORDER BY ym ROWS BETWEEN 1 PRECEDING AND CURRENT ROW) AS n2
      FROM a)
SELECT city, CONVERT(varchar(7), DATEADD(MONTH, -1, ym), 23) AS start_month, CONVERT(varchar(7), ym, 23) AS end_month
FROM b WHERE all2 = 1 AND n2 = 2
ORDER BY city, ym;

\echo '### Q29-grid'
-- @R string_agg(... ORDER BY ym) -> STRING_AGG(...) WITHIN GROUP (ORDER BY ym)
WITH cities AS (SELECT DISTINCT city FROM shop.customers WHERE city IS NOT NULL),
months AS (SELECT CAST('2026-01-01' AS date) AS ym UNION ALL SELECT DATEADD(MONTH, 1, ym) FROM months WHERE ym < CAST('2026-06-01' AS date)),
s AS (SELECT c.city, DATEFROMPARTS(YEAR(o.order_at), MONTH(o.order_at), 1) AS ym, SUM(o.total_amount) AS sales
      FROM shop.orders o JOIN shop.customers c ON c.customer_id = o.customer_id WHERE o.status IN ('PAID','SHIPPED')
      GROUP BY c.city, DATEFROMPARTS(YEAR(o.order_at), MONTH(o.order_at), 1)),
g AS (SELECT ci.city, m.ym, COALESCE(s.sales, 0) AS sales FROM cities ci CROSS JOIN months m LEFT JOIN s ON s.city = ci.city AND s.ym = m.ym),
x AS (SELECT *, AVG(sales) OVER (PARTITION BY ym) AS avg_sales FROM g)
SELECT city, STRING_AGG(CASE WHEN sales > avg_sales THEN 'Y' ELSE '.' END, '') WITHIN GROUP (ORDER BY ym) AS above_jan_jun
FROM x GROUP BY city ORDER BY city;

\echo '### Q30'
-- @R EXTRACT(EPOCH FROM a - b) -> DATEDIFF(SECOND, b, a)；to_char -> CONVERT(...,120) 取子字串
WITH e AS (
  SELECT user_id, event_id, occurred_at,
         CASE WHEN DATEDIFF(SECOND, LAG(occurred_at) OVER (PARTITION BY user_id ORDER BY occurred_at, event_id), occurred_at) <= 1800 THEN 0 ELSE 1 END AS new_s
  FROM events.app_events),
s AS (SELECT *, SUM(new_s) OVER (PARTITION BY user_id ORDER BY occurred_at, event_id) AS session_no FROM e)
SELECT user_id, session_no, COUNT(*) AS events,
       SUBSTRING(CONVERT(varchar(19), MIN(occurred_at), 120), 6, 14) AS started,
       SUBSTRING(CONVERT(varchar(19), MAX(occurred_at), 120), 6, 14) AS ended,
       DATEDIFF(SECOND, MIN(occurred_at), MAX(occurred_at)) AS duration_sec
FROM s
GROUP BY user_id, session_no
ORDER BY user_id, session_no;
