\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 1 章（T-SQL / Babelfish 版）：去重、取最新一筆與 Top-N（Q01–Q10）
-- 標籤註記：@S = 僅加 schema 前綴、SQL 相同；@R = 需 T-SQL 改寫；@U = 預期 Babelfish 不支援；@D = 預期結果不同；@P = PG 專屬（不翻譯）
-- 注意：usql 以 ; 或 \g 送出批次；以 SELECT/WITH 開頭才會取回結果集，故其餘批次以 select 1 as _m where 1=0 起頭
\echo '### Q01-ansi'
-- @S 相關子查詢取 MAX(order_at)；同秒平手會冒出 2 列
SELECT o.customer_id, o.order_id, CONVERT(varchar(19), o.order_at, 120) AS order_at
FROM shop.orders o
WHERE o.order_at = (SELECT MAX(x.order_at) FROM shop.orders x WHERE x.customer_id = o.customer_id)
  AND o.customer_id IN (1, 8, 14)
ORDER BY o.customer_id, o.order_id;

\echo '### Q01'
-- @R DISTINCT ON -> ROW_NUMBER() = 1；to_char -> CONVERT(...,120)
SELECT customer_id, order_id, CONVERT(varchar(19), order_at, 120) AS order_at, status
FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_at DESC, order_id DESC) AS rn FROM shop.orders) t
WHERE rn = 1
ORDER BY customer_id;

\echo '### Q01-plan-pg'
-- @P EXPLAIN (COSTS OFF)：執行計畫輸出為 PG 專屬格式，不比對

\echo '### Q02'
-- @R array_agg(...)[1] -> ROW_NUMBER 標記最高/最低列再條件聚合
WITH r AS (
  SELECT category, product_name, unit_price,
         ROW_NUMBER() OVER (PARTITION BY category ORDER BY unit_price DESC, product_id) AS hi,
         ROW_NUMBER() OVER (PARTITION BY category ORDER BY unit_price ASC,  product_id) AS lo
  FROM shop.products)
SELECT category,
       MAX(unit_price) AS max_price, MAX(CASE WHEN hi = 1 THEN product_name END) AS max_product,
       MIN(unit_price) AS min_price, MAX(CASE WHEN lo = 1 THEN product_name END) AS min_product
FROM r GROUP BY category ORDER BY category;

\echo '### Q03'
-- @R LATERAL + FETCH FIRST 3 ROWS WITH TIES -> RANK() <= 3（並列第 3 名一併帶出）
WITH product_sales AS (
  SELECT p.category, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS sales
  FROM shop.order_items i JOIN shop.orders o ON o.order_id = i.order_id JOIN shop.products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED')
  GROUP BY p.category, p.product_name),
ranked AS (SELECT category, product_name, sales, RANK() OVER (PARTITION BY category ORDER BY sales DESC) AS rnk FROM product_sales)
SELECT category, product_name, sales FROM ranked WHERE rnk <= 3
ORDER BY category, sales DESC, product_name;

\echo '### Q03-apply-ties'
-- @U 道地 T-SQL 寫法：CROSS APPLY (SELECT TOP 3 WITH TIES ...) —— Babelfish 不支援 TOP WITH TIES
WITH product_sales AS (
  SELECT p.category, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS sales
  FROM shop.order_items i JOIN shop.orders o ON o.order_id = i.order_id JOIN shop.products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED')
  GROUP BY p.category, p.product_name)
SELECT c.category, t.product_name, t.sales
FROM (SELECT DISTINCT category FROM shop.products) c
CROSS APPLY (SELECT TOP (3) WITH TIES ps.product_name, ps.sales FROM product_sales ps WHERE ps.category = c.category ORDER BY ps.sales DESC) t
ORDER BY c.category, t.sales DESC, t.product_name;

\echo '### Q03-rank'
-- @R 具名 WINDOW w 子句不支援 -> 每個 OVER 內重複寫 PARTITION/ORDER
WITH product_sales AS (
  SELECT p.category, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS sales
  FROM shop.order_items i JOIN shop.orders o ON o.order_id = i.order_id JOIN shop.products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED')
  GROUP BY p.category, p.product_name)
SELECT category, product_name, sales,
       ROW_NUMBER() OVER (PARTITION BY category ORDER BY sales DESC) AS rn,
       RANK() OVER (PARTITION BY category ORDER BY sales DESC) AS rnk
FROM product_sales
ORDER BY category, sales DESC, product_name;

\echo '### Q04'
-- @R LATERAL + LIMIT 2 -> CROSS APPLY + TOP 2；日期算術改 DATEADD，且以 +08:00 的 datetimeoffset 比較（DATE 轉 datetimeoffset 預設 +00:00，與 PG 的 session 時區 Asia/Taipei 不同）
SELECT c.customer_id, c.full_name, li.order_id, li.order_item_id, li.product_name, li.qty
FROM shop.customers c
CROSS APPLY (
  SELECT TOP (2) o.order_id, i.order_item_id, p.product_name, i.qty, o.order_at
  FROM shop.orders o JOIN shop.order_items i ON i.order_id = o.order_id JOIN shop.products p ON p.product_id = i.product_id
  WHERE o.customer_id = c.customer_id
  ORDER BY o.order_at DESC, i.order_item_id DESC) li
WHERE EXISTS (SELECT 1 FROM shop.orders r
              WHERE r.customer_id = c.customer_id
                AND r.order_at >= TODATETIMEOFFSET(DATEADD(DAY, -30, CAST('2026-06-30' AS datetime2)), '+08:00')
                AND r.order_at <  TODATETIMEOFFSET(DATEADD(DAY, 1, CAST('2026-06-30' AS datetime2)), '+08:00'))
ORDER BY c.customer_id, li.order_at DESC, li.order_item_id DESC;

\echo '### Q05-summary'
-- @R 預設定序大小寫不分：COUNT(DISTINCT email) 需 COLLATE Latin1_General_BIN2 才能像 PG（C 定序）區分 AMY.CHEN 與 amy.chen
SELECT COUNT(*) AS accounts, COUNT(DISTINCT email COLLATE Latin1_General_BIN2) AS distinct_raw, COUNT(DISTINCT lower(email)) AS distinct_email
FROM shop.customers;

\echo '### Q05-summary-ci'
-- @D 不加 COLLATE：預設 CI 定序下 distinct_raw 比 PG 少（大小寫視為相同）
SELECT COUNT(*) AS accounts, COUNT(DISTINCT email) AS distinct_raw, COUNT(DISTINCT lower(email)) AS distinct_email
FROM shop.customers;

\echo '### Q05'
-- @R ARRAY_AGG -> STRING_AGG WITHIN GROUP，手工加 { } 對齊 PG 陣列格式；相關子查詢引用 GROUP BY 運算式（lower(email)）在 Babelfish 報錯 -> 拆成 CTE 再 JOIN；string_agg(DISTINCT) -> 先 DISTINCT 再聚合
WITH g AS (SELECT lower(email) AS em, customer_id, full_name FROM shop.customers),
d AS (SELECT em, COUNT(*) AS cnt,
             '{' + STRING_AGG(CAST(customer_id AS varchar(20)), ',') WITHIN GROUP (ORDER BY customer_id) + '}' AS customer_ids
      FROM g GROUP BY em HAVING COUNT(*) > 1),
nm AS (SELECT em, STRING_AGG(full_name, ',') WITHIN GROUP (ORDER BY full_name) AS names FROM (SELECT DISTINCT em, full_name FROM g) z GROUP BY em)
SELECT d.em AS email, d.cnt, d.customer_ids, nm.names FROM d JOIN nm ON nm.em = d.em ORDER BY d.em;

\echo '### Q06'
-- @R md5() -> SUBSTRING(sys.fn_varbintohexstr(HASHBYTES('MD5', ...)),3,32)（Babelfish 的 CONVERT(varchar, varbinary, 2) 會忽略 style、回傳原始位元組，不是十六進位字串）；NULL 排序：T-SQL 預設 NULL 最小，改以 CASE 排到最後
SELECT city, customer_id, full_name, h
FROM (
  SELECT city, customer_id, full_name,
         SUBSTRING(sys.fn_varbintohexstr(HASHBYTES('MD5', CAST(customer_id AS varchar(20)) + 'seed2026')), 3, 32) AS h,
         ROW_NUMBER() OVER (PARTITION BY city ORDER BY SUBSTRING(sys.fn_varbintohexstr(HASHBYTES('MD5', CAST(customer_id AS varchar(20)) + 'seed2026')), 3, 32)) AS rn
  FROM shop.customers) s
WHERE rn <= 2
ORDER BY CASE WHEN city IS NULL THEN 1 ELSE 0 END, city, h;

\echo '### Q06-tablesample-pg'
-- @P TABLESAMPLE BERNOULLI (50) REPEATABLE (42)：隨機抽樣演算法為各引擎專屬，結果本就不可比

\echo '### Q07-notin'
-- @S NOT IN 遇 NULL 陷阱，兩邊皆回 0
SELECT COUNT(*) AS not_in_rows FROM shop.customers c
WHERE c.email NOT IN (SELECT b.email FROM shop.blocklist b);

\echo '### Q07'
-- @S
SELECT c.customer_id, c.email
FROM shop.customers c
WHERE NOT EXISTS (SELECT 1 FROM shop.blocklist b WHERE b.email = c.email)
ORDER BY c.customer_id;

\echo '### Q07-plan-pg'
-- @P EXPLAIN 輸出為 PG 專屬格式

\echo '### Q08-except'
-- @S EXCEPT 視 NULL = NULL
SELECT 'only_old' AS side, a.* FROM (SELECT * FROM shop.order_snapshot_old EXCEPT SELECT * FROM shop.order_snapshot_new) a
UNION ALL
SELECT 'only_new', b.* FROM (SELECT * FROM shop.order_snapshot_new EXCEPT SELECT * FROM shop.order_snapshot_old) b
ORDER BY 2, 1;

\echo '### Q08'
-- @R (a,b,c) IS DISTINCT FROM (...) 列建構子比較在 T-SQL 不存在 -> NOT EXISTS (SELECT ... INTERSECT SELECT ...) 做 NULL 安全比較
SELECT COALESCE(o.order_id, n.order_id) AS order_id,
       CASE WHEN o.order_id IS NULL THEN 'INSERTED'
            WHEN n.order_id IS NULL THEN 'DELETED'
            ELSE 'UPDATED' END AS change_type,
       o.status AS old_status, n.status AS new_status,
       o.coupon_code AS old_coupon, n.coupon_code AS new_coupon
FROM shop.order_snapshot_old o
FULL JOIN shop.order_snapshot_new n ON n.order_id = o.order_id
WHERE o.order_id IS NULL OR n.order_id IS NULL
   OR NOT EXISTS (SELECT o.status, o.total_amount, o.coupon_code INTERSECT SELECT n.status, n.total_amount, n.coupon_code)
ORDER BY 1;

\echo '### Q08-isdistinct'
-- @U SQL Server 2022 語法：單欄 IS DISTINCT FROM —— Babelfish 6.1 不支援（syntax error near 'DISTINCT'）
SELECT COALESCE(o.order_id, n.order_id) AS order_id
FROM shop.order_snapshot_old o
FULL JOIN shop.order_snapshot_new n ON n.order_id = o.order_id
WHERE o.order_id IS NULL OR n.order_id IS NULL
   OR o.status IS DISTINCT FROM n.status OR o.total_amount IS DISTINCT FROM n.total_amount OR o.coupon_code IS DISTINCT FROM n.coupon_code
ORDER BY 1;

\echo '### Q09'
-- @R array_position(ARRAY[...], tier) NULLS LAST -> CASE 排序鍵（不在清單與 NULL 都排最後）
SELECT customer_id, full_name, tier
FROM shop.customers
ORDER BY CASE tier WHEN 'VIP' THEN 1 WHEN 'GOLD' THEN 2 WHEN 'NORMAL' THEN 3 WHEN 'SUSPENDED' THEN 4 ELSE 5 END, customer_id;

\echo '### Q10'
-- @R array_agg(DISTINCT ... ORDER BY) / bool_or -> 先 DISTINCT 的 CTE + STRING_AGG + MAX(CASE) 條件聚合
WITH cp AS (
  SELECT DISTINCT o.customer_id, i.product_id
  FROM shop.orders o JOIN shop.order_items i ON i.order_id = o.order_id
  WHERE o.status IN ('PAID','SHIPPED'))
SELECT cp.customer_id, c.full_name,
       '{' + STRING_AGG(CAST(cp.product_id AS varchar(20)), ',') WITHIN GROUP (ORDER BY cp.product_id) + '}' AS bought
FROM cp JOIN shop.customers c ON c.customer_id = cp.customer_id
GROUP BY cp.customer_id, c.full_name
HAVING MAX(CASE WHEN cp.product_id = 1 THEN 1 ELSE 0 END) = 1
   AND MAX(CASE WHEN cp.product_id = 2 THEN 1 ELSE 0 END) = 1
   AND MAX(CASE WHEN cp.product_id = 4 THEN 1 ELSE 0 END) = 0
ORDER BY cp.customer_id;

\echo '### Q10-array-pg'
-- @P 陣列運算子 @>、&& 為 PG 專屬；T-SQL 等價寫法即上面 Q10 的條件聚合
