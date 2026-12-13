-- 《經典 SQL 一百題》第 3 章：進階視窗函式與時間序列（Q21–Q30）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：整章包在顯式 BEGIN; ... COMMIT; 內（唯讀查詢）
\x off
\timing off
BEGIN;


\echo '### Q21'
-- 6 月每日有效營收（只有 8 天有營收，日期不連續）：ROWS 數「列」、RANGE 數「時間」
WITH daily AS (
  SELECT order_at::date AS d, SUM(total_amount) AS revenue
  FROM orders
  WHERE status IN ('PAID','SHIPPED') AND order_at >= DATE '2026-06-01' AND order_at < DATE '2026-07-01'
  GROUP BY 1
)
SELECT to_char(d, 'YYYY-MM-DD') AS sale_day, revenue,
       SUM(revenue) OVER (ORDER BY d ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS rows_7,
       SUM(revenue) OVER (ORDER BY d RANGE BETWEEN INTERVAL '6 days' PRECEDING AND CURRENT ROW) AS range_7d,
       ROUND(SUM(revenue) OVER (ORDER BY d RANGE BETWEEN INTERVAL '6 days' PRECEDING AND CURRENT ROW) / 7, 2) AS avg_7d,
       SUM(revenue) OVER (ORDER BY d) AS running_total
FROM daily
ORDER BY d;

\echo '### Q22'
-- 月曆骨架（generate_series）防缺月：LAG 才不會把 6 月拿去跟 4 月比
WITH months AS (
  SELECT generate_series(DATE '2026-01-01', DATE '2026-12-01', INTERVAL '1 month')::date AS ym
), s AS (
  SELECT date_trunc('month', order_at)::date AS ym, SUM(total_amount) AS rev
  FROM orders WHERE status IN ('PAID','SHIPPED') GROUP BY 1
), m AS (
  SELECT months.ym, COALESCE(s.rev, 0) AS revenue FROM months LEFT JOIN s USING (ym)
)
SELECT to_char(ym, 'YYYY-MM') AS ym, revenue,
       LAG(revenue) OVER w AS prev_month,
       ROUND(100.0 * (revenue - LAG(revenue) OVER w) / NULLIF(LAG(revenue) OVER w, 0), 2) AS mom_pct,
       ROUND(100.0 * (revenue - LAG(revenue, 12) OVER w) / NULLIF(LAG(revenue, 12) OVER w, 0), 2) AS yoy_pct,
       ROUND(100.0 * revenue / SUM(revenue) OVER (), 2) AS share_pct
FROM m
WINDOW w AS (ORDER BY ym)
ORDER BY ym;

\echo '### Q23'
-- PG 19 實測支援 IGNORE NULLS：LAST_VALUE(x) IGNORE NULLS 一行完成向前填補（LOCF）
SELECT device_id, to_char(sampled_at, 'HH24:MI') AS t,
       readings[1] AS temp, LAST_VALUE(readings[1]) IGNORE NULLS OVER w AS temp_filled,
       readings[2] AS hum,  LAST_VALUE(readings[2]) IGNORE NULLS OVER w AS hum_filled,
       readings[3] AS pm25, LAST_VALUE(readings[3]) IGNORE NULLS OVER w AS pm25_filled
FROM metric_samples
WINDOW w AS (PARTITION BY device_id ORDER BY sampled_at ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
ORDER BY device_id, sampled_at;

\echo '### Q23-classic-pg'
-- PG 18 以前的經典寫法：COUNT(x) 視窗分組（遇非 NULL 才 +1），再取組內第一個值
SELECT device_id, to_char(sampled_at, 'HH24:MI') AS t, temp,
       FIRST_VALUE(temp) OVER (PARTITION BY device_id, grp ORDER BY sampled_at) AS temp_filled
FROM (
  SELECT device_id, sampled_at, readings[1] AS temp,
         COUNT(readings[1]) OVER (PARTITION BY device_id ORDER BY sampled_at) AS grp
  FROM metric_samples
) s
ORDER BY device_id, sampled_at;

\echo '### Q24-detail'
-- 相鄰兩筆有效訂單的間隔天數（DATE - DATE = 整數天）
WITH v AS (SELECT customer_id, order_id, order_at::date AS d FROM orders WHERE status IN ('PAID','SHIPPED'))
SELECT customer_id, order_id, to_char(d, 'YYYY-MM-DD') AS order_day,
       d - LAG(d) OVER w AS gap_days
FROM v
WHERE customer_id IN (1, 2, 5)
WINDOW w AS (PARTITION BY customer_id ORDER BY d, order_id)
ORDER BY customer_id, d, order_id;

\echo '### Q24'
WITH v AS (SELECT customer_id, order_id, order_at::date AS d FROM orders WHERE status IN ('PAID','SHIPPED')),
g AS (SELECT customer_id, d - LAG(d) OVER (PARTITION BY customer_id ORDER BY d, order_id) AS gap_days FROM v)
SELECT CASE WHEN gap_days <= 7 THEN '00-07' WHEN gap_days <= 30 THEN '08-30'
            WHEN gap_days <= 90 THEN '31-90' ELSE '91+' END AS gap_bucket,
       COUNT(*) AS gaps, MIN(gap_days) AS min_days, MAX(gap_days) AS max_days,
       ROUND(AVG(gap_days), 1) AS avg_days
FROM g WHERE gap_days IS NOT NULL
GROUP BY 1 ORDER BY 1;

\echo '### Q25'
-- 帕累托：累計營收佔比 < 80% 之前的商品歸為 A 類
WITH p AS (
  SELECT p.product_id, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS revenue
  FROM orders o JOIN order_items i USING (order_id) JOIN products p USING (product_id)
  WHERE o.status IN ('PAID','SHIPPED') GROUP BY p.product_id, p.product_name
), c AS (
  SELECT *, 100.0 * revenue / SUM(revenue) OVER () AS sh,
         100.0 * SUM(revenue) OVER (ORDER BY revenue DESC, product_id ROWS UNBOUNDED PRECEDING) / SUM(revenue) OVER () AS cum
  FROM p
)
SELECT product_name, revenue, ROUND(sh, 2) AS share_pct, ROUND(cum, 2) AS cum_pct,
       CASE WHEN cum - sh < 80 THEN 'A' ELSE 'B' END AS pareto_class
FROM c ORDER BY revenue DESC, product_id;

\echo '### Q26'
-- 以首次登入日為 cohort：第 1/7 天精準留存 + 第 7、30 天後仍回訪（rolling）
WITH f AS (SELECT user_id, MIN(login_date) AS c FROM user_logins GROUP BY user_id)
SELECT to_char(f.c, 'YYYY-MM-DD') AS cohort,
       COUNT(DISTINCT f.user_id) AS users,
       COUNT(DISTINCT l.user_id) FILTER (WHERE l.login_date =  f.c + 1)  AS d1,
       COUNT(DISTINCT l.user_id) FILTER (WHERE l.login_date =  f.c + 7)  AS d7,
       COUNT(DISTINCT l.user_id) FILTER (WHERE l.login_date >= f.c + 7)  AS d7_plus,
       COUNT(DISTINCT l.user_id) FILTER (WHERE l.login_date >= f.c + 30) AS d30_plus,
       ROUND(100.0 * COUNT(DISTINCT l.user_id) FILTER (WHERE l.login_date >= f.c + 7) / COUNT(DISTINCT f.user_id), 2) AS d7_plus_pct
FROM f JOIN user_logins l USING (user_id)
GROUP BY f.c ORDER BY f.c;

\echo '### Q27'
-- 嚴格順序漏斗：首次瀏覽後 24 小時內，依序加購 → 結帳 → 付款
WITH v AS (SELECT user_id, MIN(occurred_at) AS t0 FROM app_events WHERE event_type = 'page_view' GROUP BY user_id)
SELECT COUNT(*) AS view_users, COUNT(c.t) AS cart_users, COUNT(k.t) AS checkout_users, COUNT(p.t) AS purchase_users,
       ROUND(100.0 * COUNT(p.t) / COUNT(*), 2) AS overall_cvr_pct
FROM v
LEFT JOIN LATERAL (SELECT MIN(e.occurred_at) AS t FROM app_events e
                   WHERE e.user_id = v.user_id AND e.event_type = 'add_to_cart'
                     AND e.occurred_at > v.t0 AND e.occurred_at <= v.t0 + INTERVAL '24 hours') c ON TRUE
LEFT JOIN LATERAL (SELECT MIN(e.occurred_at) AS t FROM app_events e
                   WHERE e.user_id = v.user_id AND e.event_type = 'checkout'
                     AND e.occurred_at > c.t AND e.occurred_at <= v.t0 + INTERVAL '24 hours') k ON TRUE
LEFT JOIN LATERAL (SELECT MIN(e.occurred_at) AS t FROM app_events e
                   WHERE e.user_id = v.user_id AND e.event_type = 'purchase'
                     AND e.occurred_at > k.t AND e.occurred_at <= v.t0 + INTERVAL '24 hours') p ON TRUE;

\echo '### Q28'
-- 截尾平均：每位客戶去掉最高、最低各 1 筆（至少 3 筆有效訂單才計算）
WITH r AS (
  SELECT customer_id, total_amount,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY total_amount, order_id) AS rn_asc,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY total_amount DESC, order_id DESC) AS rn_desc,
         COUNT(*) OVER (PARTITION BY customer_id) AS n
  FROM orders WHERE status IN ('PAID','SHIPPED')
)
SELECT customer_id, MAX(n) AS orders, MIN(total_amount) AS min_amt, MAX(total_amount) AS max_amt,
       ROUND(AVG(total_amount), 2) AS raw_avg,
       ROUND(AVG(total_amount) FILTER (WHERE rn_asc > 1 AND rn_desc > 1), 2) AS trimmed_avg
FROM r WHERE n >= 3
GROUP BY customer_id ORDER BY customer_id;

\echo '### Q29'
-- 門市（城市）× 月份骨架；當月高於全公司平均 → bool_and 視窗檢查連續 3 期
WITH cities AS (SELECT DISTINCT city FROM customers WHERE city IS NOT NULL),
months AS (SELECT generate_series(DATE '2026-01-01', DATE '2026-06-01', INTERVAL '1 month')::date AS ym),
s AS (SELECT c.city, date_trunc('month', o.order_at)::date AS ym, SUM(o.total_amount) AS sales
      FROM orders o JOIN customers c USING (customer_id) WHERE o.status IN ('PAID','SHIPPED') GROUP BY 1, 2),
g AS (SELECT ci.city, m.ym, COALESCE(s.sales, 0) AS sales
      FROM cities ci CROSS JOIN months m LEFT JOIN s ON s.city = ci.city AND s.ym = m.ym),
a AS (SELECT *, sales > AVG(sales) OVER (PARTITION BY ym) AS above FROM g),
b AS (SELECT *, bool_and(above) OVER w3 AS all3, COUNT(*) OVER w3 AS n3
      FROM a WINDOW w3 AS (PARTITION BY city ORDER BY ym ROWS BETWEEN 2 PRECEDING AND CURRENT ROW))
SELECT city, to_char(ym - INTERVAL '2 months', 'YYYY-MM') AS start_month, to_char(ym, 'YYYY-MM') AS end_month
FROM b WHERE all3 AND n3 = 3
ORDER BY city, ym;

\echo '### Q29-two'
-- 同一支查詢把門檻改成「連續 2 期」：只要改視窗大小與 n
WITH cities AS (SELECT DISTINCT city FROM customers WHERE city IS NOT NULL),
months AS (SELECT generate_series(DATE '2026-01-01', DATE '2026-06-01', INTERVAL '1 month')::date AS ym),
s AS (SELECT c.city, date_trunc('month', o.order_at)::date AS ym, SUM(o.total_amount) AS sales
      FROM orders o JOIN customers c USING (customer_id) WHERE o.status IN ('PAID','SHIPPED') GROUP BY 1, 2),
g AS (SELECT ci.city, m.ym, COALESCE(s.sales, 0) AS sales
      FROM cities ci CROSS JOIN months m LEFT JOIN s ON s.city = ci.city AND s.ym = m.ym),
a AS (SELECT *, sales > AVG(sales) OVER (PARTITION BY ym) AS above FROM g),
b AS (SELECT *, bool_and(above) OVER w2 AS all2, COUNT(*) OVER w2 AS n2
      FROM a WINDOW w2 AS (PARTITION BY city ORDER BY ym ROWS BETWEEN 1 PRECEDING AND CURRENT ROW))
SELECT city, to_char(ym - INTERVAL '1 month', 'YYYY-MM') AS start_month, to_char(ym, 'YYYY-MM') AS end_month
FROM b WHERE all2 AND n2 = 2
ORDER BY city, ym;

\echo '### Q29-grid'
WITH cities AS (SELECT DISTINCT city FROM customers WHERE city IS NOT NULL),
months AS (SELECT generate_series(DATE '2026-01-01', DATE '2026-06-01', INTERVAL '1 month')::date AS ym),
s AS (SELECT c.city, date_trunc('month', o.order_at)::date AS ym, SUM(o.total_amount) AS sales
      FROM orders o JOIN customers c USING (customer_id) WHERE o.status IN ('PAID','SHIPPED') GROUP BY 1, 2),
g AS (SELECT ci.city, m.ym, COALESCE(s.sales, 0) AS sales
      FROM cities ci CROSS JOIN months m LEFT JOIN s ON s.city = ci.city AND s.ym = m.ym)
SELECT city, string_agg(CASE WHEN sales > avg_sales THEN 'Y' ELSE '.' END, '' ORDER BY ym) AS above_jan_jun
FROM (SELECT *, AVG(sales) OVER (PARTITION BY ym) AS avg_sales FROM g) x
GROUP BY city ORDER BY city;

\echo '### Q30'
-- Session 切分：與上一事件間隔 > 30 分鐘（1800 秒）即開新 Session，SUM(旗標) 累加成 session 編號
WITH e AS (
  SELECT user_id, event_id, occurred_at,
         CASE WHEN EXTRACT(EPOCH FROM occurred_at - LAG(occurred_at) OVER w) <= 1800 THEN 0 ELSE 1 END AS new_s
  FROM app_events
  WINDOW w AS (PARTITION BY user_id ORDER BY occurred_at, event_id)
), s AS (
  SELECT *, SUM(new_s) OVER (PARTITION BY user_id ORDER BY occurred_at, event_id) AS session_no FROM e
)
SELECT user_id, session_no, COUNT(*) AS events,
       to_char(MIN(occurred_at), 'MM-DD HH24:MI:SS') AS started,
       to_char(MAX(occurred_at), 'MM-DD HH24:MI:SS') AS ended,
       EXTRACT(EPOCH FROM MAX(occurred_at) - MIN(occurred_at))::int AS duration_sec
FROM s
GROUP BY user_id, session_no
ORDER BY user_id, session_no;

COMMIT;
