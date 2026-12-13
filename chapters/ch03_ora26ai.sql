-- 《經典 SQL 一百題》第 3 章：進階視窗函式與時間序列（Q21–Q30）（Oracle AI Database 26ai Free）
-- 連線 classic_sql_100@FREEPDB1
SET DEFINE OFF
SET SQLBLANKLINES ON
SET LINESIZE 220
SET PAGESIZE 200
SET FEEDBACK ON
SET TAB OFF
SET TRIMSPOOL ON
WHENEVER SQLERROR CONTINUE
ALTER SESSION SET TIME_ZONE = 'Asia/Taipei';
COLUMN email FORMAT A26
COLUMN full_name FORMAT A10
COLUMN product_name FORMAT A12
COLUMN category FORMAT A8
COLUMN city FORMAT A8
COLUMN tier FORMAT A10
COLUMN status FORMAT A10
COLUMN order_at FORMAT A19
COLUMN coupon_code FORMAT A11
COLUMN customer_ids FORMAT A14
COLUMN names FORMAT A20
COLUMN max_product FORMAT A12
COLUMN min_product FORMAT A12
COLUMN bought FORMAT A20
COLUMN change_type FORMAT A10
COLUMN old_status FORMAT A10
COLUMN new_status FORMAT A10
COLUMN old_coupon FORMAT A10
COLUMN new_coupon FORMAT A10
COLUMN h FORMAT A32
COLUMN plan_table_output FORMAT A120
COLUMN dim FORMAT A6
COLUMN dim_value FORMAT A10
COLUMN city_label FORMAT A12
COLUMN cat_label FORMAT A10
COLUMN quarter FORMAT A7
COLUMN bucket_range FORMAT A16
COLUMN product_list FORMAT A60
COLUMN sale_day FORMAT A10
COLUMN outlier FORMAT A7

COLUMN ym FORMAT A7
COLUMN t FORMAT A5
COLUMN order_day FORMAT A10
COLUMN gap_bucket FORMAT A10
COLUMN pareto_class FORMAT A12
COLUMN cohort FORMAT A10
COLUMN start_month FORMAT A11
COLUMN end_month FORMAT A9
COLUMN above_jan_jun FORMAT A13
COLUMN started FORMAT A14
COLUMN ended FORMAT A14
COLUMN device_id FORMAT A9
COLUMN peak_at FORMAT A14
COLUMN purchase_at FORMAT A14

PROMPT ### Q21
-- DATE 欄位的 RANGE 位移可用 INTERVAL '6' DAY（或直接寫 6）
WITH daily AS (
  SELECT TRUNC(CAST(order_at AS DATE)) AS d, SUM(total_amount) AS revenue
  FROM orders
  WHERE status IN ('PAID','SHIPPED') AND order_at >= DATE '2026-06-01' AND order_at < DATE '2026-07-01'
  GROUP BY TRUNC(CAST(order_at AS DATE))
)
SELECT TO_CHAR(d, 'YYYY-MM-DD') AS sale_day, revenue,
       SUM(revenue) OVER (ORDER BY d ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS rows_7,
       SUM(revenue) OVER (ORDER BY d RANGE BETWEEN INTERVAL '6' DAY PRECEDING AND CURRENT ROW) AS range_7d,
       ROUND(SUM(revenue) OVER (ORDER BY d RANGE BETWEEN INTERVAL '6' DAY PRECEDING AND CURRENT ROW) / 7, 2) AS avg_7d,
       SUM(revenue) OVER (ORDER BY d) AS running_total
FROM daily
ORDER BY d;

PROMPT ### Q22
-- ADD_MONTHS + CONNECT BY 月曆骨架；佔比用 RATIO_TO_REPORT
WITH months AS (
  SELECT ADD_MONTHS(DATE '2026-01-01', LEVEL - 1) AS ym FROM dual CONNECT BY LEVEL <= 12
), s AS (
  SELECT TRUNC(CAST(order_at AS DATE), 'MM') AS ym, SUM(total_amount) AS rev
  FROM orders WHERE status IN ('PAID','SHIPPED') GROUP BY TRUNC(CAST(order_at AS DATE), 'MM')
), m AS (
  SELECT months.ym, NVL(s.rev, 0) AS revenue FROM months LEFT JOIN s ON s.ym = months.ym
)
SELECT TO_CHAR(ym, 'YYYY-MM') AS ym, revenue,
       LAG(revenue) OVER (ORDER BY ym) AS prev_month,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY ym)) / NULLIF(LAG(revenue) OVER (ORDER BY ym), 0), 2) AS mom_pct,
       ROUND(100 * (revenue - LAG(revenue, 12) OVER (ORDER BY ym)) / NULLIF(LAG(revenue, 12) OVER (ORDER BY ym), 0), 2) AS yoy_pct,
       ROUND(100 * RATIO_TO_REPORT(revenue) OVER (), 2) AS share_pct
FROM m
ORDER BY m.ym;

PROMPT ### Q23
-- JSON 陣列取值 JSON_VALUE(readings, '$[0]' RETURNING NUMBER)，JSON null → SQL NULL；LAST_VALUE(... IGNORE NULLS)
SELECT device_id, TO_CHAR(sampled_at, 'HH24:MI') AS t,
       temp, LAST_VALUE(temp IGNORE NULLS) OVER (PARTITION BY device_id ORDER BY sampled_at ROWS UNBOUNDED PRECEDING) AS temp_filled,
       hum,  LAST_VALUE(hum  IGNORE NULLS) OVER (PARTITION BY device_id ORDER BY sampled_at ROWS UNBOUNDED PRECEDING) AS hum_filled,
       pm25, LAST_VALUE(pm25 IGNORE NULLS) OVER (PARTITION BY device_id ORDER BY sampled_at ROWS UNBOUNDED PRECEDING) AS pm25_filled
FROM (
  SELECT device_id, sampled_at,
         JSON_VALUE(readings, '$[0]' RETURNING NUMBER) AS temp,
         JSON_VALUE(readings, '$[1]' RETURNING NUMBER) AS hum,
         JSON_VALUE(readings, '$[2]' RETURNING NUMBER) AS pm25
  FROM metric_samples
)
ORDER BY device_id, sampled_at;

PROMPT ### Q24-detail
WITH v AS (SELECT customer_id, order_id, TRUNC(CAST(order_at AS DATE)) AS d FROM orders WHERE status IN ('PAID','SHIPPED'))
SELECT customer_id, order_id, TO_CHAR(d, 'YYYY-MM-DD') AS order_day,
       d - LAG(d) OVER (PARTITION BY customer_id ORDER BY d, order_id) AS gap_days
FROM v
WHERE customer_id IN (1, 2, 5)
ORDER BY customer_id, d, order_id;

PROMPT ### Q24-interval-ora
-- 對照：TIMESTAMP WITH TIME ZONE 相減得 INTERVAL DAY TO SECOND，需 EXTRACT(DAY FROM ...)
SELECT order_id, order_at - LAG(order_at) OVER (ORDER BY order_at, order_id) AS gap_interval,
       EXTRACT(DAY FROM order_at - LAG(order_at) OVER (ORDER BY order_at, order_id)) AS gap_days
FROM orders WHERE customer_id = 5 AND status IN ('PAID','SHIPPED')
ORDER BY order_at;

PROMPT ### Q24
WITH v AS (SELECT customer_id, order_id, TRUNC(CAST(order_at AS DATE)) AS d FROM orders WHERE status IN ('PAID','SHIPPED')),
g AS (SELECT customer_id, d - LAG(d) OVER (PARTITION BY customer_id ORDER BY d, order_id) AS gap_days FROM v)
SELECT CASE WHEN gap_days <= 7 THEN '00-07' WHEN gap_days <= 30 THEN '08-30'
            WHEN gap_days <= 90 THEN '31-90' ELSE '91+' END AS gap_bucket,
       COUNT(*) AS gaps, MIN(gap_days) AS min_days, MAX(gap_days) AS max_days,
       ROUND(AVG(gap_days), 1) AS avg_days
FROM g WHERE gap_days IS NOT NULL
GROUP BY gap_bucket ORDER BY gap_bucket;

PROMPT ### Q25
WITH p AS (
  SELECT p.product_id, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS revenue
  FROM orders o JOIN order_items i ON i.order_id = o.order_id JOIN products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED') GROUP BY p.product_id, p.product_name
), c AS (
  SELECT p.*, 100 * RATIO_TO_REPORT(revenue) OVER () AS sh,
         100 * SUM(revenue) OVER (ORDER BY revenue DESC, product_id ROWS UNBOUNDED PRECEDING) / SUM(revenue) OVER () AS cum
  FROM p
)
SELECT product_name, revenue, ROUND(sh, 2) AS share_pct, ROUND(cum, 2) AS cum_pct,
       CASE WHEN cum - sh < 80 THEN 'A' ELSE 'B' END AS pareto_class
FROM c ORDER BY revenue DESC, product_id;

PROMPT ### Q26
WITH f AS (SELECT user_id, MIN(login_date) AS c FROM user_logins GROUP BY user_id)
SELECT TO_CHAR(f.c, 'YYYY-MM-DD') AS cohort,
       COUNT(DISTINCT f.user_id) AS users,
       COUNT(DISTINCT CASE WHEN l.login_date =  f.c + 1  THEN l.user_id END) AS d1,
       COUNT(DISTINCT CASE WHEN l.login_date =  f.c + 7  THEN l.user_id END) AS d7,
       COUNT(DISTINCT CASE WHEN l.login_date >= f.c + 7  THEN l.user_id END) AS d7_plus,
       COUNT(DISTINCT CASE WHEN l.login_date >= f.c + 30 THEN l.user_id END) AS d30_plus,
       ROUND(100 * COUNT(DISTINCT CASE WHEN l.login_date >= f.c + 7 THEN l.user_id END) / COUNT(DISTINCT f.user_id), 2) AS d7_plus_pct
FROM f JOIN user_logins l ON l.user_id = f.user_id
GROUP BY f.c ORDER BY f.c;

PROMPT ### Q27
WITH v AS (SELECT user_id, MIN(occurred_at) AS t0 FROM app_events WHERE event_type = 'page_view' GROUP BY user_id)
SELECT COUNT(*) AS view_users, COUNT(c.t) AS cart_users, COUNT(k.t) AS checkout_users, COUNT(p.t) AS purchase_users,
       ROUND(100 * COUNT(p.t) / COUNT(*), 2) AS overall_cvr_pct
FROM v
OUTER APPLY (SELECT MIN(e.occurred_at) AS t FROM app_events e
             WHERE e.user_id = v.user_id AND e.event_type = 'add_to_cart'
               AND e.occurred_at > v.t0 AND e.occurred_at <= v.t0 + INTERVAL '24' HOUR) c
OUTER APPLY (SELECT MIN(e.occurred_at) AS t FROM app_events e
             WHERE e.user_id = v.user_id AND e.event_type = 'checkout'
               AND e.occurred_at > c.t AND e.occurred_at <= v.t0 + INTERVAL '24' HOUR) k
OUTER APPLY (SELECT MIN(e.occurred_at) AS t FROM app_events e
             WHERE e.user_id = v.user_id AND e.event_type = 'purchase'
               AND e.occurred_at > k.t AND e.occurred_at <= v.t0 + INTERVAL '24' HOUR) p;

PROMPT ### Q27-mr-ora
-- MATCH_RECOGNIZE：把漏斗寫成「正規表示式」——瀏覽 … 加購 … 結帳 … 付款（24 小時內）
SELECT user_id, TO_CHAR(view_at, 'MM-DD HH24:MI:SS') AS peak_at, TO_CHAR(purchase_at, 'MM-DD HH24:MI:SS') AS purchase_at, steps
FROM app_events
MATCH_RECOGNIZE (
  PARTITION BY user_id ORDER BY occurred_at, event_id
  MEASURES FIRST(V.occurred_at) AS view_at, LAST(P.occurred_at) AS purchase_at, COUNT(*) AS steps
  ONE ROW PER MATCH
  PATTERN (V X*? C X*? K X*? P)
  DEFINE V AS event_type = 'page_view',
         C AS event_type = 'add_to_cart',
         K AS event_type = 'checkout',
         P AS event_type = 'purchase' AND occurred_at <= FIRST(V.occurred_at) + INTERVAL '24' HOUR
)
ORDER BY user_id;

PROMPT ### Q28
WITH r AS (
  SELECT customer_id, total_amount,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY total_amount, order_id) AS rn_asc,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY total_amount DESC, order_id DESC) AS rn_desc,
         COUNT(*) OVER (PARTITION BY customer_id) AS n
  FROM orders WHERE status IN ('PAID','SHIPPED')
)
SELECT customer_id, MAX(n) AS orders, MIN(total_amount) AS min_amt, MAX(total_amount) AS max_amt,
       ROUND(AVG(total_amount), 2) AS raw_avg,
       ROUND(AVG(CASE WHEN rn_asc > 1 AND rn_desc > 1 THEN total_amount END), 2) AS trimmed_avg
FROM r WHERE n >= 3
GROUP BY customer_id ORDER BY customer_id;

PROMPT ### Q29
-- Oracle：把「高於平均」轉成 0/1，SUM() OVER (ROWS 2 PRECEDING) = 3 即連續 3 期
WITH cities AS (SELECT DISTINCT city FROM customers WHERE city IS NOT NULL),
months AS (SELECT ADD_MONTHS(DATE '2026-01-01', LEVEL - 1) AS ym FROM dual CONNECT BY LEVEL <= 6),
s AS (SELECT c.city, TRUNC(CAST(o.order_at AS DATE), 'MM') AS ym, SUM(o.total_amount) AS sales
      FROM orders o JOIN customers c ON c.customer_id = o.customer_id WHERE o.status IN ('PAID','SHIPPED')
      GROUP BY c.city, TRUNC(CAST(o.order_at AS DATE), 'MM')),
g AS (SELECT ci.city, m.ym, NVL(s.sales, 0) AS sales
      FROM cities ci CROSS JOIN months m LEFT JOIN s ON s.city = ci.city AND s.ym = m.ym),
a AS (SELECT g.*, CASE WHEN sales > AVG(sales) OVER (PARTITION BY ym) THEN 1 ELSE 0 END AS above FROM g),
b AS (SELECT a.*, SUM(above) OVER (PARTITION BY city ORDER BY ym ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS s3 FROM a)
SELECT city, TO_CHAR(ADD_MONTHS(ym, -2), 'YYYY-MM') AS start_month, TO_CHAR(ym, 'YYYY-MM') AS end_month
FROM b WHERE s3 = 3
ORDER BY city, ym;

PROMPT ### Q29-two
WITH cities AS (SELECT DISTINCT city FROM customers WHERE city IS NOT NULL),
months AS (SELECT ADD_MONTHS(DATE '2026-01-01', LEVEL - 1) AS ym FROM dual CONNECT BY LEVEL <= 6),
s AS (SELECT c.city, TRUNC(CAST(o.order_at AS DATE), 'MM') AS ym, SUM(o.total_amount) AS sales
      FROM orders o JOIN customers c ON c.customer_id = o.customer_id WHERE o.status IN ('PAID','SHIPPED')
      GROUP BY c.city, TRUNC(CAST(o.order_at AS DATE), 'MM')),
g AS (SELECT ci.city, m.ym, NVL(s.sales, 0) AS sales
      FROM cities ci CROSS JOIN months m LEFT JOIN s ON s.city = ci.city AND s.ym = m.ym),
a AS (SELECT g.*, CASE WHEN sales > AVG(sales) OVER (PARTITION BY ym) THEN 1 ELSE 0 END AS above FROM g),
b AS (SELECT a.*, SUM(above) OVER (PARTITION BY city ORDER BY ym ROWS BETWEEN 1 PRECEDING AND CURRENT ROW) AS s2 FROM a)
SELECT city, TO_CHAR(ADD_MONTHS(ym, -1), 'YYYY-MM') AS start_month, TO_CHAR(ym, 'YYYY-MM') AS end_month
FROM b WHERE s2 = 2
ORDER BY city, ym;

PROMPT ### Q29-grid
WITH cities AS (SELECT DISTINCT city FROM customers WHERE city IS NOT NULL),
months AS (SELECT ADD_MONTHS(DATE '2026-01-01', LEVEL - 1) AS ym FROM dual CONNECT BY LEVEL <= 6),
s AS (SELECT c.city, TRUNC(CAST(o.order_at AS DATE), 'MM') AS ym, SUM(o.total_amount) AS sales
      FROM orders o JOIN customers c ON c.customer_id = o.customer_id WHERE o.status IN ('PAID','SHIPPED')
      GROUP BY c.city, TRUNC(CAST(o.order_at AS DATE), 'MM')),
g AS (SELECT ci.city, m.ym, NVL(s.sales, 0) AS sales
      FROM cities ci CROSS JOIN months m LEFT JOIN s ON s.city = ci.city AND s.ym = m.ym)
SELECT city, LISTAGG(CASE WHEN sales > avg_sales THEN 'Y' ELSE '.' END) WITHIN GROUP (ORDER BY ym) AS above_jan_jun
FROM (SELECT g.*, AVG(sales) OVER (PARTITION BY ym) AS avg_sales FROM g)
GROUP BY city ORDER BY city;

PROMPT ### Q30
-- Oracle 主解直接用 MATCH_RECOGNIZE：B* 代表「距上一筆 ≤ 30 分鐘」的事件，一個 match = 一個 Session
SELECT user_id, session_no, events, TO_CHAR(started_at, 'MM-DD HH24:MI:SS') AS started,
       TO_CHAR(ended_at, 'MM-DD HH24:MI:SS') AS ended,
       ROUND((CAST(ended_at AS DATE) - CAST(started_at AS DATE)) * 86400) AS duration_sec
FROM app_events
MATCH_RECOGNIZE (
  PARTITION BY user_id ORDER BY occurred_at, event_id
  MEASURES MATCH_NUMBER() AS session_no, COUNT(*) AS events,
           FIRST(occurred_at) AS started_at, LAST(occurred_at) AS ended_at
  ONE ROW PER MATCH
  PATTERN (A B*)
  DEFINE B AS occurred_at - PREV(occurred_at) <= INTERVAL '30' MINUTE
)
ORDER BY user_id, session_no;

EXIT
