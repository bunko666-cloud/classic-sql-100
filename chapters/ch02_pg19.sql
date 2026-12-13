-- 《經典 SQL 一百題》第 2 章：條件聚合、樞紐與多維報表（Q11–Q20）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：整章包在顯式 BEGIN; ... COMMIT; 內（唯讀查詢）
\x off
\timing off
BEGIN;

\echo '### Q11'
-- PG：聚合 FILTER (WHERE ...) 子句，一次掃描算出各狀態筆數與有效營收
SELECT COUNT(*) AS all_orders,
       COUNT(*) FILTER (WHERE status = 'PAID')      AS paid,
       COUNT(*) FILTER (WHERE status = 'SHIPPED')   AS shipped,
       COUNT(*) FILTER (WHERE status = 'PENDING')   AS pending,
       COUNT(*) FILTER (WHERE status = 'CANCELLED') AS cancelled,
       COUNT(*) FILTER (WHERE status = 'REFUNDED')  AS refunded,
       SUM(total_amount) FILTER (WHERE status IN ('PAID','SHIPPED')) AS valid_sales,
       ROUND(AVG(total_amount) FILTER (WHERE status IN ('PAID','SHIPPED')), 2) AS valid_aov
FROM orders;

\echo '### Q12'
-- PG：FILTER 手工攤平 12 個月欄位（台北時區月份）
SELECT p.category,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 1) AS m01,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 2) AS m02,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 3) AS m03,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 4) AS m04,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 5) AS m05,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 6) AS m06,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 7) AS m07,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 8) AS m08,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 9) AS m09,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 10) AS m10,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 11) AS m11,
       SUM(i.qty * i.unit_price - i.discount_amt) FILTER (WHERE EXTRACT(MONTH FROM o.order_at) = 12) AS m12
FROM orders o JOIN order_items i USING (order_id) JOIN products p USING (product_id)
WHERE o.status IN ('PAID','SHIPPED') AND o.order_at >= DATE '2026-01-01' AND o.order_at < DATE '2027-01-01'
GROUP BY p.category
ORDER BY p.category;

\echo '### Q12-crosstab-pg'
-- 對照：tablefunc 擴充的 crosstab()，來源 SQL 必須排序、輸出欄位要先宣告型別
SELECT * FROM crosstab(
  $$SELECT p.category, EXTRACT(MONTH FROM o.order_at)::int, SUM(i.qty * i.unit_price - i.discount_amt)
    FROM orders o JOIN order_items i USING (order_id) JOIN products p USING (product_id)
    WHERE o.status IN ('PAID','SHIPPED') GROUP BY 1, 2 ORDER BY 1, 2$$,
  $$SELECT generate_series(1, 12)$$
) AS ct(category text, m01 numeric, m02 numeric, m03 numeric, m04 numeric, m05 numeric, m06 numeric,
        m07 numeric, m08 numeric, m09 numeric, m10 numeric, m11 numeric, m12 numeric)
ORDER BY category;

\echo '### Q13'
-- PG：CROSS JOIN LATERAL (VALUES ...) 寬轉長；預設保留 NULL，要排除需自己加 WHERE
SELECT t.category, v.quarter, v.target
FROM sales_targets t
CROSS JOIN LATERAL (VALUES ('Q1', t.q1_target), ('Q2', t.q2_target), ('Q3', t.q3_target), ('Q4', t.q4_target)) AS v(quarter, target)
WHERE v.target IS NOT NULL
ORDER BY t.category, v.quarter;

\echo '### Q13-nulls'
SELECT COUNT(*) AS rows_with_nulls, COUNT(v.target) AS non_null_rows
FROM sales_targets t
CROSS JOIN LATERAL (VALUES ('Q1', t.q1_target), ('Q2', t.q2_target), ('Q3', t.q3_target), ('Q4', t.q4_target)) AS v(quarter, target);

\echo '### Q14'
-- 城市 × 類別 ROLLUP：GROUPING() 區分「真實 NULL 城市」與「小計列」
SELECT CASE WHEN GROUPING(c.city) = 1 THEN '【全部城市】' WHEN c.city IS NULL THEN '(未填城市)' ELSE c.city END AS city_label,
       CASE WHEN GROUPING(p.category) = 1 THEN '【小計】' ELSE p.category END AS cat_label,
       GROUPING(c.city, p.category) AS grp_id,
       SUM(i.qty * i.unit_price - i.discount_amt) AS sales
FROM orders o JOIN customers c USING (customer_id) JOIN order_items i USING (order_id) JOIN products p USING (product_id)
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY ROLLUP (c.city, p.category)
ORDER BY GROUPING(c.city), c.city NULLS LAST, GROUPING(p.category), p.category;

\echo '### Q15'
-- GROUPING SETS：同一句產出城市小計、等級小計與總計
WITH cust_sales AS (
  SELECT c.customer_id, c.city, c.tier, COALESCE(SUM(o.total_amount) FILTER (WHERE o.status IN ('PAID','SHIPPED')), 0) AS sales
  FROM customers c LEFT JOIN orders o USING (customer_id)
  GROUP BY c.customer_id, c.city, c.tier
)
SELECT CASE GROUPING(city, tier) WHEN 1 THEN 'city' WHEN 2 THEN 'tier' ELSE 'total' END AS dim,
       CASE GROUPING(city, tier) WHEN 1 THEN COALESCE(city, '(NULL)') WHEN 2 THEN COALESCE(tier, '(NULL)') ELSE '-' END AS dim_value,
       COUNT(*) AS customers, SUM(sales) AS sales
FROM cust_sales
GROUP BY GROUPING SETS ((city), (tier), ())
ORDER BY GROUPING(city, tier), 2;

\echo '### Q16'
-- width_bucket：0～10000 切 5 格，第 6 格為超出上限的溢位桶
SELECT width_bucket(total_amount, 0, 10000, 5) AS bucket,
       CASE WHEN width_bucket(total_amount, 0, 10000, 5) = 6 THEN '>= 10000'
            ELSE ((width_bucket(total_amount, 0, 10000, 5) - 1) * 2000)::text || '-' || (width_bucket(total_amount, 0, 10000, 5) * 2000 - 1)::text END AS bucket_range,
       COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM orders o
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY 1
ORDER BY 1;

\echo '### Q17'
-- 有序集合聚合：中位數、P90、P95、四分位距（連續內插 vs 離散實值）
SELECT COUNT(*) AS n,
       PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY total_amount) AS median_cont,
       PERCENTILE_DISC(0.5)  WITHIN GROUP (ORDER BY total_amount) AS median_disc,
       ROUND(PERCENTILE_CONT(0.9)  WITHIN GROUP (ORDER BY total_amount)::numeric, 2) AS p90,
       ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY total_amount)::numeric, 2) AS p95,
       ROUND((PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY total_amount) - PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY total_amount))::numeric, 2) AS iqr
FROM orders o
WHERE o.status IN ('PAID','SHIPPED');

\echo '### Q18'
-- STRING_AGG(DISTINCT ... ORDER BY ...)：去重 + 排序一次完成
SELECT c.customer_id, c.full_name,
       COUNT(DISTINCT i.product_id) AS products,
       STRING_AGG(DISTINCT p.product_name, ', ' ORDER BY p.product_name) AS product_list
FROM customers c JOIN orders o USING (customer_id) JOIN order_items i USING (order_id) JOIN products p USING (product_id)
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY c.customer_id, c.full_name
ORDER BY c.customer_id;

\echo '### Q19'
-- generate_series 產生連續日期，再 LEFT JOIN 補齊 0 營收日
SELECT to_char(d, 'YYYY-MM-DD') AS sale_day,
       COUNT(o.order_id) AS orders,
       COALESCE(SUM(o.total_amount), 0) AS revenue
FROM generate_series(DATE '2026-06-01', DATE '2026-06-14', INTERVAL '1 day') AS d
LEFT JOIN orders o ON o.order_at >= d AND o.order_at < d + INTERVAL '1 day' AND o.status IN ('PAID','SHIPPED')
GROUP BY d
ORDER BY d;

\echo '### Q20-margin'
-- 加權平均毛利率 vs 單純平均（每列毛利率平均）——小額品項會把單純平均灌高
SELECT p.category,
       SUM(i.qty * i.unit_price - i.discount_amt) AS revenue,
       SUM(i.qty * i.unit_price - i.discount_amt - i.qty * p.unit_cost) AS gross_profit,
       ROUND(100 * SUM(i.qty * i.unit_price - i.discount_amt - i.qty * p.unit_cost) / NULLIF(SUM(i.qty * i.unit_price - i.discount_amt), 0), 2) AS weighted_margin_pct,
       ROUND(100 * AVG((i.qty * i.unit_price - i.discount_amt - i.qty * p.unit_cost) / NULLIF(i.qty * i.unit_price - i.discount_amt, 0)), 2) AS naive_margin_pct,
       mode() WITHIN GROUP (ORDER BY i.qty) AS mode_qty
FROM orders o JOIN order_items i USING (order_id) JOIN products p USING (product_id)
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY ROLLUP (p.category)
ORDER BY p.category NULLS LAST;

\echo '### Q20'
-- 以母體標準差 STDDEV_POP 計算 z 分數，> 1.5 標記為高離群訂單
SELECT order_id, total_amount, ROUND(z, 2) AS z_score, CASE WHEN z > 1.5 THEN 'HIGH' ELSE '' END AS outlier
FROM (
  SELECT o.order_id, o.total_amount,
         (o.total_amount - AVG(o.total_amount) OVER ()) / NULLIF(STDDEV_POP(o.total_amount) OVER (), 0) AS z
  FROM orders o WHERE o.status IN ('PAID','SHIPPED')
) s
WHERE z > 1.0
ORDER BY z DESC;

COMMIT;
