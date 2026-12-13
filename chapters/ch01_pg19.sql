-- 《經典 SQL 一百題》第 1 章：去重、取最新一筆與 Top-N（Q01–Q10）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：整章包在顯式 BEGIN; ... COMMIT; 內（唯讀查詢）
\x off
\timing off
BEGIN;

\echo '### Q01-ansi'
-- ANSI 直覺寫法：相關子查詢取 MAX(order_at) —— 同秒平手時同一客戶會冒出 2 列
SELECT o.customer_id, o.order_id, to_char(o.order_at,'YYYY-MM-DD HH24:MI:SS') AS order_at
FROM orders o
WHERE o.order_at = (SELECT MAX(x.order_at) FROM orders x WHERE x.customer_id = o.customer_id)
  AND o.customer_id IN (1, 8, 14)
ORDER BY o.customer_id, o.order_id;

\echo '### Q01'
-- PG 原生：DISTINCT ON 每組只留排序後第一列；平手以 order_id DESC 決勝
SELECT DISTINCT ON (customer_id)
       customer_id, order_id, to_char(order_at,'YYYY-MM-DD HH24:MI:SS') AS order_at, status
FROM orders
ORDER BY customer_id, order_at DESC, order_id DESC;

\echo '### Q01-plan-pg'
EXPLAIN (COSTS OFF)
SELECT DISTINCT ON (customer_id) customer_id, order_id, order_at, status
FROM orders ORDER BY customer_id, order_at DESC, order_id DESC;

\echo '### Q02'
-- PG：有序聚合 (array_agg(... ORDER BY ...))[1] 單次掃描同時取最高價、最低價商品；平手取 product_id 小者
SELECT category,
       MAX(unit_price) AS max_price,
       (array_agg(product_name ORDER BY unit_price DESC, product_id))[1] AS max_product,
       MIN(unit_price) AS min_price,
       (array_agg(product_name ORDER BY unit_price ASC,  product_id))[1] AS min_product
FROM products
GROUP BY category
ORDER BY category;

\echo '### Q03'
-- PG：LATERAL 子查詢 + FETCH FIRST 3 ROWS WITH TIES（並列第 3 名一起帶出）
WITH product_sales AS (
  SELECT p.category, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS sales
  FROM order_items i JOIN orders o USING (order_id) JOIN products p USING (product_id)
  WHERE o.status IN ('PAID','SHIPPED')
  GROUP BY p.category, p.product_name
)
SELECT c.category, t.product_name, t.sales
FROM (SELECT DISTINCT category FROM products) c
CROSS JOIN LATERAL (
  SELECT ps.product_name, ps.sales FROM product_sales ps
  WHERE ps.category = c.category
  ORDER BY ps.sales DESC
  FETCH FIRST 3 ROWS WITH TIES
) t
ORDER BY c.category, t.sales DESC, t.product_name;

\echo '### Q03-rank'
-- 對照：ROW_NUMBER 會硬切 3 列、RANK 保留並列
WITH product_sales AS (
  SELECT p.category, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS sales
  FROM order_items i JOIN orders o USING (order_id) JOIN products p USING (product_id)
  WHERE o.status IN ('PAID','SHIPPED')
  GROUP BY p.category, p.product_name
)
SELECT category, product_name, sales,
       ROW_NUMBER() OVER w AS rn, RANK() OVER w AS rnk
FROM product_sales
WINDOW w AS (PARTITION BY category ORDER BY sales DESC)
ORDER BY category, sales DESC, product_name;

\echo '### Q04'
-- 基準日 2026-06-30：近 30 天（2026-05-31 起）有下單的客戶，各取最後 2 筆訂單明細
SELECT c.customer_id, c.full_name, li.order_id, li.order_item_id, li.product_name, li.qty
FROM customers c
CROSS JOIN LATERAL (
  SELECT o.order_id, i.order_item_id, p.product_name, i.qty, o.order_at
  FROM orders o JOIN order_items i USING (order_id) JOIN products p USING (product_id)
  WHERE o.customer_id = c.customer_id
  ORDER BY o.order_at DESC, i.order_item_id DESC
  LIMIT 2
) li
WHERE EXISTS (SELECT 1 FROM orders r
              WHERE r.customer_id = c.customer_id
                AND r.order_at >= DATE '2026-06-30' - 30
                AND r.order_at <  DATE '2026-06-30' + 1)
ORDER BY c.customer_id, li.order_at DESC, li.order_item_id DESC;

\echo '### Q05-summary'
SELECT COUNT(*) AS accounts, COUNT(DISTINCT email) AS distinct_raw, COUNT(DISTINCT lower(email)) AS distinct_email
FROM customers;

\echo '### Q05'
-- PG：不分大小寫找重複註冊，ARRAY_AGG 一次列出所有帳號
SELECT lower(email) AS email, COUNT(*) AS cnt,
       array_agg(customer_id ORDER BY customer_id) AS customer_ids,
       string_agg(DISTINCT full_name, ',') AS names
FROM customers
GROUP BY lower(email)
HAVING COUNT(*) > 1
ORDER BY email;

\echo '### Q06'
-- 穩定抽樣：md5(id || 鹽) 排序，同一個鹽每次結果相同（NULL 城市也自成一組）
SELECT city, customer_id, full_name, h
FROM (
  SELECT city, customer_id, full_name, md5(customer_id::text || 'seed2026') AS h,
         ROW_NUMBER() OVER (PARTITION BY city ORDER BY md5(customer_id::text || 'seed2026')) AS rn
  FROM customers
) s
WHERE rn <= 2
ORDER BY city, h;

\echo '### Q06-tablesample-pg'
-- 對照：TABLESAMPLE BERNOULLI 是整表機率抽樣（不保證每組 2 人），REPEATABLE 固定種子
SELECT customer_id, city FROM customers TABLESAMPLE BERNOULLI (50) REPEATABLE (42) ORDER BY customer_id;

\echo '### Q07-notin'
-- NOT IN 陷阱：blocklist 有一列 email 為 NULL → 整個條件變 UNKNOWN，回傳 0 列
SELECT COUNT(*) AS not_in_rows FROM customers c
WHERE c.email NOT IN (SELECT b.email FROM blocklist b);

\echo '### Q07'
SELECT c.customer_id, c.email
FROM customers c
WHERE NOT EXISTS (SELECT 1 FROM blocklist b WHERE b.email = c.email)
ORDER BY c.customer_id;

\echo '### Q07-plan-pg'
EXPLAIN (COSTS OFF)
SELECT c.customer_id FROM customers c
WHERE NOT EXISTS (SELECT 1 FROM blocklist b WHERE b.email = c.email);

\echo '### Q08-except'
-- 集合運算視 NULL = NULL（1006 的 coupon 兩邊都 NULL 不算差異）
SELECT 'only_old' AS side, * FROM (SELECT * FROM order_snapshot_old EXCEPT SELECT * FROM order_snapshot_new) a
UNION ALL
SELECT 'only_new', * FROM (SELECT * FROM order_snapshot_new EXCEPT SELECT * FROM order_snapshot_old) b
ORDER BY 2, 1;

\echo '### Q08'
-- 精準差異報表：FULL JOIN + IS DISTINCT FROM（NULL 安全比較）
SELECT COALESCE(o.order_id, n.order_id) AS order_id,
       CASE WHEN o.order_id IS NULL THEN 'INSERTED'
            WHEN n.order_id IS NULL THEN 'DELETED'
            ELSE 'UPDATED' END AS change_type,
       o.status AS old_status, n.status AS new_status,
       o.coupon_code AS old_coupon, n.coupon_code AS new_coupon
FROM order_snapshot_old o
FULL JOIN order_snapshot_new n ON n.order_id = o.order_id
WHERE o.order_id IS NULL OR n.order_id IS NULL
   OR (o.status, o.total_amount, o.coupon_code) IS DISTINCT FROM (n.status, n.total_amount, n.coupon_code)
ORDER BY 1;

\echo '### Q09'
-- 自訂業務排序：array_position 回傳位置，不在清單（NULL）排最後
SELECT customer_id, full_name, tier
FROM customers
ORDER BY array_position(ARRAY['VIP','GOLD','NORMAL','SUSPENDED']::varchar[], tier) NULLS LAST, customer_id;

\echo '### Q10'
-- 買過 1(無線耳機) 與 2(行動電源)、但沒買過 4(USB-C 線)；只計 PAID/SHIPPED
SELECT o.customer_id, c.full_name,
       array_agg(DISTINCT i.product_id ORDER BY i.product_id) AS bought
FROM orders o JOIN order_items i USING (order_id) JOIN customers c USING (customer_id)
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY o.customer_id, c.full_name
HAVING bool_or(i.product_id = 1) AND bool_or(i.product_id = 2) AND NOT bool_or(i.product_id = 4)
ORDER BY o.customer_id;

\echo '### Q10-array-pg'
-- 另一種寫法：陣列包含運算子 @> 與重疊運算子 &&
SELECT o.customer_id
FROM orders o JOIN order_items i USING (order_id)
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY o.customer_id
HAVING array_agg(i.product_id) @> ARRAY[1,2]::bigint[] AND NOT array_agg(i.product_id) && ARRAY[4]::bigint[]
ORDER BY 1;

COMMIT;
