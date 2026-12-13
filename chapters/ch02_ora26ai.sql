-- 《經典 SQL 一百題》第 2 章：條件聚合、樞紐與多維報表（Q11–Q20）（Oracle AI Database 26ai Free）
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

PROMPT ### Q11
-- Oracle 26ai 不支援聚合 FILTER 子句，改用 CASE 條件聚合（同樣單次掃描）
SELECT COUNT(*) AS all_orders,
       COUNT(CASE WHEN status = 'PAID'      THEN 1 END) AS paid,
       COUNT(CASE WHEN status = 'SHIPPED'   THEN 1 END) AS shipped,
       COUNT(CASE WHEN status = 'PENDING'   THEN 1 END) AS pending,
       COUNT(CASE WHEN status = 'CANCELLED' THEN 1 END) AS cancelled,
       COUNT(CASE WHEN status = 'REFUNDED'  THEN 1 END) AS refunded,
       SUM(CASE WHEN status IN ('PAID','SHIPPED') THEN total_amount END) AS valid_sales,
       ROUND(AVG(CASE WHEN status IN ('PAID','SHIPPED') THEN total_amount END), 2) AS valid_aov
FROM orders;

PROMPT ### Q12
-- Oracle 原生 PIVOT；月份用 CAST(order_at AS DATE) 取「本地時間」月份
SELECT *
FROM (
  SELECT p.category, EXTRACT(MONTH FROM CAST(o.order_at AS DATE)) AS mon, i.qty * i.unit_price - i.discount_amt AS amt
  FROM orders o JOIN order_items i ON i.order_id = o.order_id JOIN products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED') AND o.order_at >= DATE '2026-01-01' AND o.order_at < DATE '2027-01-01'
)
PIVOT (SUM(amt) FOR mon IN (1 AS m01, 2 AS m02, 3 AS m03, 4 AS m04, 5 AS m05, 6 AS m06, 7 AS m07, 8 AS m08, 9 AS m09, 10 AS m10, 11 AS m11, 12 AS m12))
ORDER BY category;

PROMPT ### Q12-utc-trap-ora
-- 陷阱：EXTRACT 作用在 TIMESTAMP WITH TIME ZONE 時回傳 UTC 值 → 5/1 00:20（台北）被算成 4 月
SELECT order_id, TO_CHAR(order_at, 'YYYY-MM-DD HH24:MI TZH:TZM') AS order_at,
       EXTRACT(MONTH FROM order_at) AS month_utc,
       EXTRACT(MONTH FROM CAST(order_at AS DATE)) AS month_local
FROM orders WHERE order_id = 1011;

PROMPT ### Q13
-- Oracle 原生 UNPIVOT：預設 EXCLUDE NULLS
SELECT category, quarter, target
FROM sales_targets
UNPIVOT (target FOR quarter IN (q1_target AS 'Q1', q2_target AS 'Q2', q3_target AS 'Q3', q4_target AS 'Q4'))
ORDER BY category, quarter;

PROMPT ### Q13-nulls
SELECT COUNT(*) AS rows_with_nulls, COUNT(target) AS non_null_rows
FROM sales_targets
UNPIVOT INCLUDE NULLS (target FOR quarter IN (q1_target AS 'Q1', q2_target AS 'Q2', q3_target AS 'Q3', q4_target AS 'Q4'));

PROMPT ### Q14
SELECT CASE WHEN GROUPING(c.city) = 1 THEN '【全部城市】' WHEN c.city IS NULL THEN '(未填城市)' ELSE c.city END AS city_label,
       CASE WHEN GROUPING(p.category) = 1 THEN '【小計】' ELSE p.category END AS cat_label,
       GROUPING_ID(c.city, p.category) AS grp_id,
       SUM(i.qty * i.unit_price - i.discount_amt) AS sales
FROM orders o JOIN customers c ON c.customer_id = o.customer_id JOIN order_items i ON i.order_id = o.order_id JOIN products p ON p.product_id = i.product_id
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY ROLLUP (c.city, p.category)
ORDER BY GROUPING(c.city), c.city NULLS LAST, GROUPING(p.category), p.category;

PROMPT ### Q15
WITH cust_sales AS (
  SELECT c.customer_id, c.city, c.tier, NVL(SUM(CASE WHEN o.status IN ('PAID','SHIPPED') THEN o.total_amount END), 0) AS sales
  FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id
  GROUP BY c.customer_id, c.city, c.tier
)
SELECT DECODE(GROUPING_ID(city, tier), 1, 'city', 2, 'tier', 'total') AS dim,
       DECODE(GROUPING_ID(city, tier), 1, NVL(city, '(NULL)'), 2, NVL(tier, '(NULL)'), '-') AS dim_value,
       COUNT(*) AS customers, SUM(sales) AS sales
FROM cust_sales
GROUP BY GROUPING SETS ((city), (tier), ())
ORDER BY GROUPING_ID(city, tier), 2;

PROMPT ### Q16
-- WIDTH_BUCKET + RATIO_TO_REPORT（分析函式直接算佔比）；26ai 可 GROUP BY 欄位別名
SELECT WIDTH_BUCKET(total_amount, 0, 10000, 5) AS bucket,
       CASE WHEN WIDTH_BUCKET(total_amount, 0, 10000, 5) = 6 THEN '>= 10000'
            ELSE ((WIDTH_BUCKET(total_amount, 0, 10000, 5) - 1) * 2000) || '-' || (WIDTH_BUCKET(total_amount, 0, 10000, 5) * 2000 - 1) END AS bucket_range,
       COUNT(*) AS orders,
       ROUND(100 * RATIO_TO_REPORT(COUNT(*)) OVER (), 2) AS pct
FROM orders o
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY bucket
ORDER BY bucket;

PROMPT ### Q17
-- Oracle 另有 MEDIAN() 原生函式
SELECT COUNT(*) AS n,
       MEDIAN(total_amount) AS median_cont,
       PERCENTILE_DISC(0.5)  WITHIN GROUP (ORDER BY total_amount) AS median_disc,
       ROUND(PERCENTILE_CONT(0.9)  WITHIN GROUP (ORDER BY total_amount), 2) AS p90,
       ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY total_amount), 2) AS p95,
       ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY total_amount) - PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY total_amount), 2) AS iqr
FROM orders o
WHERE o.status IN ('PAID','SHIPPED');

PROMPT ### Q18
-- LISTAGG(DISTINCT ...) + ON OVERFLOW TRUNCATE：超過 VARCHAR2 上限時截斷並附上省略筆數，而非 ORA-01489
SELECT c.customer_id, c.full_name,
       COUNT(DISTINCT i.product_id) AS products,
       LISTAGG(DISTINCT p.product_name, ', ' ON OVERFLOW TRUNCATE '…' WITH COUNT) WITHIN GROUP (ORDER BY p.product_name) AS product_list
FROM customers c JOIN orders o ON o.customer_id = c.customer_id JOIN order_items i ON i.order_id = o.order_id JOIN products p ON p.product_id = i.product_id
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY c.customer_id, c.full_name
ORDER BY c.customer_id;

PROMPT ### Q19
-- CONNECT BY LEVEL 產生 14 天日期表
WITH days AS (
  SELECT DATE '2026-06-01' + LEVEL - 1 AS d FROM dual CONNECT BY LEVEL <= DATE '2026-06-14' - DATE '2026-06-01' + 1
)
SELECT TO_CHAR(d.d, 'YYYY-MM-DD') AS sale_day,
       COUNT(o.order_id) AS orders,
       NVL(SUM(o.total_amount), 0) AS revenue
FROM days d
LEFT JOIN orders o ON CAST(o.order_at AS DATE) >= d.d AND CAST(o.order_at AS DATE) < d.d + 1 AND o.status IN ('PAID','SHIPPED')
GROUP BY d.d
ORDER BY d.d;

PROMPT ### Q20-margin
-- STATS_MODE：Oracle 原生眾數聚合
SELECT p.category,
       SUM(i.qty * i.unit_price - i.discount_amt) AS revenue,
       SUM(i.qty * i.unit_price - i.discount_amt - i.qty * p.unit_cost) AS gross_profit,
       ROUND(100 * SUM(i.qty * i.unit_price - i.discount_amt - i.qty * p.unit_cost) / NULLIF(SUM(i.qty * i.unit_price - i.discount_amt), 0), 2) AS weighted_margin_pct,
       ROUND(100 * AVG((i.qty * i.unit_price - i.discount_amt - i.qty * p.unit_cost) / NULLIF(i.qty * i.unit_price - i.discount_amt, 0)), 2) AS naive_margin_pct,
       STATS_MODE(i.qty) AS mode_qty
FROM orders o JOIN order_items i ON i.order_id = o.order_id JOIN products p ON p.product_id = i.product_id
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY ROLLUP (p.category)
ORDER BY p.category NULLS LAST;

PROMPT ### Q20
SELECT order_id, total_amount, ROUND(z, 2) AS z_score, CASE WHEN z > 1.5 THEN 'HIGH' END AS outlier
FROM (
  SELECT o.order_id, o.total_amount,
         (o.total_amount - AVG(o.total_amount) OVER ()) / NULLIF(STDDEV_POP(o.total_amount) OVER (), 0) AS z
  FROM orders o WHERE o.status IN ('PAID','SHIPPED')
)
WHERE z > 1.0
ORDER BY z DESC;

EXIT
