\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 2 章（T-SQL / Babelfish 版）：條件聚合、樞紐與多維報表（Q11–Q20）
-- 中文字串一律加 N 前綴；時間比較一律用 +08:00 的 datetimeoffset（PG 的 session 時區為 Asia/Taipei）
\echo '### Q11'
-- @R COUNT(*) FILTER (WHERE ...) -> SUM(CASE WHEN ... THEN 1 ELSE 0 END) / 聚合內 CASE
SELECT COUNT(*) AS all_orders,
       SUM(CASE WHEN status = 'PAID' THEN 1 ELSE 0 END)      AS paid,
       SUM(CASE WHEN status = 'SHIPPED' THEN 1 ELSE 0 END)   AS shipped,
       SUM(CASE WHEN status = 'PENDING' THEN 1 ELSE 0 END)   AS pending,
       SUM(CASE WHEN status = 'CANCELLED' THEN 1 ELSE 0 END) AS cancelled,
       SUM(CASE WHEN status = 'REFUNDED' THEN 1 ELSE 0 END)  AS refunded,
       SUM(CASE WHEN status IN ('PAID','SHIPPED') THEN total_amount END) AS valid_sales,
       ROUND(AVG(CASE WHEN status IN ('PAID','SHIPPED') THEN total_amount END), 2) AS valid_aov
FROM shop.orders;

\echo '### Q12'
-- @R FILTER -> SUM(CASE ...)；EXTRACT(MONTH FROM x) -> MONTH(x)
SELECT p.category,
       SUM(CASE WHEN MONTH(o.order_at) = 1 THEN i.qty * i.unit_price - i.discount_amt END) AS m01,
       SUM(CASE WHEN MONTH(o.order_at) = 2 THEN i.qty * i.unit_price - i.discount_amt END) AS m02,
       SUM(CASE WHEN MONTH(o.order_at) = 3 THEN i.qty * i.unit_price - i.discount_amt END) AS m03,
       SUM(CASE WHEN MONTH(o.order_at) = 4 THEN i.qty * i.unit_price - i.discount_amt END) AS m04,
       SUM(CASE WHEN MONTH(o.order_at) = 5 THEN i.qty * i.unit_price - i.discount_amt END) AS m05,
       SUM(CASE WHEN MONTH(o.order_at) = 6 THEN i.qty * i.unit_price - i.discount_amt END) AS m06,
       SUM(CASE WHEN MONTH(o.order_at) = 7 THEN i.qty * i.unit_price - i.discount_amt END) AS m07,
       SUM(CASE WHEN MONTH(o.order_at) = 8 THEN i.qty * i.unit_price - i.discount_amt END) AS m08,
       SUM(CASE WHEN MONTH(o.order_at) = 9 THEN i.qty * i.unit_price - i.discount_amt END) AS m09,
       SUM(CASE WHEN MONTH(o.order_at) = 10 THEN i.qty * i.unit_price - i.discount_amt END) AS m10,
       SUM(CASE WHEN MONTH(o.order_at) = 11 THEN i.qty * i.unit_price - i.discount_amt END) AS m11,
       SUM(CASE WHEN MONTH(o.order_at) = 12 THEN i.qty * i.unit_price - i.discount_amt END) AS m12
FROM shop.orders o JOIN shop.order_items i ON i.order_id = o.order_id JOIN shop.products p ON p.product_id = i.product_id
WHERE o.status IN ('PAID','SHIPPED')
  AND o.order_at >= CAST('2026-01-01 00:00:00 +08:00' AS datetimeoffset) AND o.order_at < CAST('2027-01-01 00:00:00 +08:00' AS datetimeoffset)
GROUP BY p.category
ORDER BY p.category;

\echo '### Q12-pivot'
-- @R 道地 T-SQL：原生 PIVOT（與 Q12 同結果）
-- @ALIAS Q12
SELECT category, [1] AS m01, [2] AS m02, [3] AS m03, [4] AS m04, [5] AS m05, [6] AS m06, [7] AS m07, [8] AS m08, [9] AS m09, [10] AS m10, [11] AS m11, [12] AS m12
FROM (SELECT p.category, MONTH(o.order_at) AS mon, i.qty * i.unit_price - i.discount_amt AS amt
      FROM shop.orders o JOIN shop.order_items i ON i.order_id = o.order_id JOIN shop.products p ON p.product_id = i.product_id
      WHERE o.status IN ('PAID','SHIPPED')
        AND o.order_at >= CAST('2026-01-01 00:00:00 +08:00' AS datetimeoffset) AND o.order_at < CAST('2027-01-01 00:00:00 +08:00' AS datetimeoffset)) src
PIVOT (SUM(amt) FOR mon IN ([1], [2], [3], [4], [5], [6], [7], [8], [9], [10], [11], [12])) pv
ORDER BY category;

\echo '### Q12-crosstab-pg'
-- @R tablefunc crosstab() -> 原生 PIVOT（不需擴充、欄位型別不必先宣告）
SELECT category, [1] AS m01, [2] AS m02, [3] AS m03, [4] AS m04, [5] AS m05, [6] AS m06, [7] AS m07, [8] AS m08, [9] AS m09, [10] AS m10, [11] AS m11, [12] AS m12
FROM (SELECT p.category, MONTH(o.order_at) AS mon, i.qty * i.unit_price - i.discount_amt AS amt
      FROM shop.orders o JOIN shop.order_items i ON i.order_id = o.order_id JOIN shop.products p ON p.product_id = i.product_id
      WHERE o.status IN ('PAID','SHIPPED')) src
PIVOT (SUM(amt) FOR mon IN ([1], [2], [3], [4], [5], [6], [7], [8], [9], [10], [11], [12])) pv
ORDER BY category;

\echo '### Q13'
-- @R CROSS JOIN LATERAL (VALUES ...) -> CROSS APPLY (VALUES ...)
SELECT t.category, v.quarter, v.target
FROM shop.sales_targets t
CROSS APPLY (VALUES ('Q1', t.q1_target), ('Q2', t.q2_target), ('Q3', t.q3_target), ('Q4', t.q4_target)) AS v(quarter, target)
WHERE v.target IS NOT NULL
ORDER BY t.category, v.quarter;

\echo '### Q13-nulls'
-- @R LATERAL -> APPLY
SELECT COUNT(*) AS rows_with_nulls, COUNT(v.target) AS non_null_rows
FROM shop.sales_targets t
CROSS APPLY (VALUES ('Q1', t.q1_target), ('Q2', t.q2_target), ('Q3', t.q3_target), ('Q4', t.q4_target)) AS v(quarter, target);

\echo '### Q14'
-- @R GROUPING(a, b) 多參數：Babelfish 連 GROUPING_ID() 也不支援 -> GROUPING(a)*2 + GROUPING(b)；NULLS LAST -> CASE 排序鍵；USING -> ON
SELECT CASE WHEN GROUPING(c.city) = 1 THEN N'【全部城市】' WHEN c.city IS NULL THEN N'(未填城市)' ELSE c.city END AS city_label,
       CASE WHEN GROUPING(p.category) = 1 THEN N'【小計】' ELSE p.category END AS cat_label,
       (GROUPING(c.city) * 2 + GROUPING(p.category)) AS grp_id,
       SUM(i.qty * i.unit_price - i.discount_amt) AS sales
FROM shop.orders o JOIN shop.customers c ON c.customer_id = o.customer_id JOIN shop.order_items i ON i.order_id = o.order_id JOIN shop.products p ON p.product_id = i.product_id
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY ROLLUP (c.city, p.category)
ORDER BY GROUPING(c.city), CASE WHEN c.city IS NULL THEN 1 ELSE 0 END, c.city, GROUPING(p.category), p.category;

\echo '### Q15'
-- @R FILTER -> CASE；GROUPING(city, tier) -> (GROUPING(city) * 2 + GROUPING(tier))
WITH cust_sales AS (
  SELECT c.customer_id, c.city, c.tier, COALESCE(SUM(CASE WHEN o.status IN ('PAID','SHIPPED') THEN o.total_amount END), 0) AS sales
  FROM shop.customers c LEFT JOIN shop.orders o ON o.customer_id = c.customer_id
  GROUP BY c.customer_id, c.city, c.tier)
SELECT CASE (GROUPING(city) * 2 + GROUPING(tier)) WHEN 1 THEN 'city' WHEN 2 THEN 'tier' ELSE 'total' END AS dim,
       CASE (GROUPING(city) * 2 + GROUPING(tier)) WHEN 1 THEN COALESCE(city, '(NULL)') WHEN 2 THEN COALESCE(tier, '(NULL)') ELSE '-' END AS dim_value,
       COUNT(*) AS customers, SUM(sales) AS sales
FROM cust_sales
GROUP BY GROUPING SETS ((city), (tier), ())
ORDER BY (GROUPING(city) * 2 + GROUPING(tier)), 2;

\echo '### Q16'
-- @R width_bucket 在 T-SQL 不存在 -> CROSS APPLY + CASE 自算桶號（<0 為 0，>=10000 為溢位桶 6）
SELECT b.bucket,
       CASE WHEN b.bucket = 6 THEN '>= 10000'
            ELSE CAST((b.bucket - 1) * 2000 AS varchar(10)) + '-' + CAST(b.bucket * 2000 - 1 AS varchar(10)) END AS bucket_range,
       COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM shop.orders o
CROSS APPLY (SELECT CASE WHEN o.total_amount < 0 THEN 0 WHEN o.total_amount >= 10000 THEN 6 ELSE CAST(FLOOR(o.total_amount / 2000) AS int) + 1 END AS bucket) b
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY b.bucket
ORDER BY b.bucket;

\echo '### Q17'
-- @R PERCENTILE_CONT/DISC ... WITHIN GROUP 當聚合在 T-SQL 只能當視窗函式（Babelfish 連視窗版都不支援，見 Q17-native）-> 以 ROW_NUMBER + 線性內插手算
WITH s AS (SELECT total_amount AS v, ROW_NUMBER() OVER (ORDER BY total_amount) AS rn, COUNT(*) OVER () AS n
           FROM shop.orders WHERE status IN ('PAID','SHIPPED')),
k AS (SELECT CAST(p AS decimal(5,2)) AS p FROM (VALUES (0.5), (0.9), (0.95), (0.25), (0.75)) AS t(p)),
pos AS (SELECT k.p, 1 + (MAX(s.n) - 1) * k.p AS pos, MAX(s.n) AS n FROM s CROSS JOIN k GROUP BY k.p),
pv AS (SELECT pos.p,
              MAX(CASE WHEN s.rn = CAST(FLOOR(pos.pos) AS int) THEN s.v END) AS lo,
              MAX(CASE WHEN s.rn = CAST(CEILING(pos.pos) AS int) THEN s.v END) AS hi,
              pos.pos - FLOOR(pos.pos) AS frac,
              MAX(CASE WHEN s.rn = CAST(CEILING(pos.n * pos.p) AS int) THEN s.v END) AS disc
       FROM pos CROSS JOIN s GROUP BY pos.p, pos.pos),
pc AS (SELECT p, lo + frac * (hi - lo) AS cont, disc FROM pv)
SELECT (SELECT MAX(n) FROM s) AS n,
       MAX(CASE WHEN p = 0.5 THEN cont END) AS median_cont,
       MAX(CASE WHEN p = 0.5 THEN disc END) AS median_disc,
       ROUND(MAX(CASE WHEN p = 0.9 THEN cont END), 2) AS p90,
       ROUND(MAX(CASE WHEN p = 0.95 THEN cont END), 2) AS p95,
       ROUND(MAX(CASE WHEN p = 0.75 THEN cont END) - MAX(CASE WHEN p = 0.25 THEN cont END), 2) AS iqr
FROM pc;

\echo '### Q17-native'
-- @U 道地 T-SQL（SQL Server 2012+）：PERCENTILE_CONT(...) WITHIN GROUP (ORDER BY ...) OVER () —— Babelfish 回 "OVER is not supported for ordered-set aggregate"
-- @ALIAS Q17
SELECT DISTINCT COUNT(*) OVER () AS n,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_amount) OVER () AS median_cont,
       PERCENTILE_DISC(0.5) WITHIN GROUP (ORDER BY total_amount) OVER () AS median_disc
FROM shop.orders WHERE status IN ('PAID','SHIPPED');

\echo '### Q18'
-- @R STRING_AGG(DISTINCT ... ORDER BY) -> 先 DISTINCT 的 CTE，再 STRING_AGG ... WITHIN GROUP (ORDER BY)
WITH cp AS (
  SELECT DISTINCT o.customer_id, i.product_id, p.product_name
  FROM shop.orders o JOIN shop.order_items i ON i.order_id = o.order_id JOIN shop.products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED'))
SELECT c.customer_id, c.full_name, COUNT(*) AS products,
       STRING_AGG(cp.product_name, ', ') WITHIN GROUP (ORDER BY cp.product_name) AS product_list
FROM cp JOIN shop.customers c ON c.customer_id = cp.customer_id
GROUP BY c.customer_id, c.full_name
ORDER BY c.customer_id;

\echo '### Q19'
-- @R generate_series(date, date, interval) -> 遞迴 CTE（WHERE d < 終點 作為深度保護）；to_char -> CONVERT(...,23)
WITH days AS (
  SELECT CAST('2026-06-01' AS datetime2) AS d
  UNION ALL
  SELECT DATEADD(DAY, 1, d) FROM days WHERE d < CAST('2026-06-14' AS datetime2))
SELECT CONVERT(varchar(10), days.d, 23) AS sale_day,
       COUNT(o.order_id) AS orders,
       COALESCE(SUM(o.total_amount), 0) AS revenue
FROM days
LEFT JOIN shop.orders o ON o.order_at >= TODATETIMEOFFSET(days.d, '+08:00') AND o.order_at < TODATETIMEOFFSET(DATEADD(DAY, 1, days.d), '+08:00') AND o.status IN ('PAID','SHIPPED')
GROUP BY days.d
ORDER BY days.d;

\echo '### Q19-generate-series'
-- @U SQL Server 2022 的 GENERATE_SERIES(0,13)：Babelfish 可呼叫，但 value 欄位名稱無法引用（見前次清單 F18/F19）
-- @ALIAS Q19
SELECT CONVERT(varchar(10), DATEADD(DAY, g.value, CAST('2026-06-01' AS date)), 23) AS sale_day FROM GENERATE_SERIES(0, 13) AS g;

\echo '### Q20-margin'
-- @R ROLLUP + mode() WITHIN GROUP -> T-SQL 無 mode()：先數各 qty 次數，取次數最大、平手取最小 qty；NULLS LAST -> CASE
WITH base AS (
  SELECT p.category, i.qty, i.qty * i.unit_price - i.discount_amt AS rev, i.qty * p.unit_cost AS cost
  FROM shop.orders o JOIN shop.order_items i ON i.order_id = o.order_id JOIN shop.products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED')),
fq AS (SELECT category, qty, COUNT(*) AS c FROM base GROUP BY category, qty
       UNION ALL SELECT CAST(NULL AS nvarchar(12)), qty, COUNT(*) FROM base GROUP BY qty),
modes AS (SELECT category, qty AS mode_qty FROM (SELECT category, qty, ROW_NUMBER() OVER (PARTITION BY category ORDER BY c DESC, qty) AS rn FROM fq) z WHERE rn = 1),
agg AS (
  SELECT category,
         SUM(rev) AS revenue, SUM(rev - cost) AS gross_profit,
         ROUND(100 * SUM(rev - cost) / NULLIF(SUM(rev), 0), 2) AS weighted_margin_pct,
         ROUND(100 * AVG((rev - cost) / NULLIF(rev, 0)), 2) AS naive_margin_pct
  FROM base GROUP BY ROLLUP (category))
SELECT a.category, a.revenue, a.gross_profit, a.weighted_margin_pct, a.naive_margin_pct, m.mode_qty
FROM agg a LEFT JOIN modes m ON (m.category = a.category OR (m.category IS NULL AND a.category IS NULL))
ORDER BY CASE WHEN a.category IS NULL THEN 1 ELSE 0 END, a.category;

\echo '### Q20'
-- @R STDDEV_POP -> STDEVP
SELECT order_id, total_amount, ROUND(z, 2) AS z_score, CASE WHEN z > 1.5 THEN 'HIGH' ELSE '' END AS outlier
FROM (
  SELECT o.order_id, o.total_amount,
         (o.total_amount - AVG(o.total_amount) OVER ()) / NULLIF(STDEVP(o.total_amount) OVER (), 0) AS z
  FROM shop.orders o WHERE o.status IN ('PAID','SHIPPED')) s
WHERE z > 1.0
ORDER BY z DESC;

\echo '### Q14-groupingid'
-- @U 道地 T-SQL：GROUPING_ID(c.city, p.category) —— Babelfish 回 "'' is not currently supported"
-- @ALIAS Q14
SELECT GROUPING_ID(c.city, p.category) AS grp_id, SUM(i.qty) AS q
FROM shop.orders o JOIN shop.customers c ON c.customer_id = o.customer_id JOIN shop.order_items i ON i.order_id = o.order_id JOIN shop.products p ON p.product_id = i.product_id
GROUP BY ROLLUP (c.city, p.category);
