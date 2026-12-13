-- 《經典 SQL 一百題》第 1 章：去重、取最新一筆與 Top-N（Q01–Q10）（Oracle AI Database 26ai Free）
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
COLUMN change_type FORMAT A12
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

PROMPT ### Q01-ansi
SELECT o.customer_id, o.order_id, TO_CHAR(o.order_at,'YYYY-MM-DD HH24:MI:SS') AS order_at
FROM orders o
WHERE o.order_at = (SELECT MAX(x.order_at) FROM orders x WHERE x.customer_id = o.customer_id)
  AND o.customer_id IN (1, 8, 14)
ORDER BY o.customer_id, o.order_id;

PROMPT ### Q01
-- Oracle 原生：KEEP (DENSE_RANK LAST ORDER BY ...) 在 GROUP BY 內直接取「最後一列」的任意欄位
SELECT customer_id,
       MAX(order_id) KEEP (DENSE_RANK LAST ORDER BY order_at, order_id) AS order_id,
       TO_CHAR(MAX(order_at),'YYYY-MM-DD HH24:MI:SS') AS order_at,
       MAX(status)   KEEP (DENSE_RANK LAST ORDER BY order_at, order_id) AS status
FROM orders
GROUP BY customer_id
ORDER BY customer_id;

PROMPT ### Q01-qualify-ora
-- 26ai 新增 QUALIFY：直接過濾視窗函式結果，免包子查詢
SELECT customer_id, order_id, TO_CHAR(order_at,'YYYY-MM-DD HH24:MI:SS') AS order_at, status
FROM orders
QUALIFY ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_at DESC, order_id DESC) = 1
ORDER BY customer_id;

PROMPT ### Q01-plan-ora
EXPLAIN PLAN FOR
SELECT customer_id, MAX(order_id) KEEP (DENSE_RANK LAST ORDER BY order_at, order_id)
FROM orders GROUP BY customer_id;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC'));

PROMPT ### Q02
-- Oracle：MAX/MIN ... KEEP (DENSE_RANK FIRST/LAST) 單次掃描；平手以 product_id 小者勝
SELECT category,
       MAX(unit_price) AS max_price,
       MIN(product_name) KEEP (DENSE_RANK FIRST ORDER BY unit_price DESC, product_id) AS max_product,
       MIN(unit_price) AS min_price,
       MIN(product_name) KEEP (DENSE_RANK FIRST ORDER BY unit_price ASC,  product_id) AS min_product
FROM products
GROUP BY category
ORDER BY category;

PROMPT ### Q02-ties-ora
-- KEEP 也能數「並列最高價」有幾件
SELECT category, COUNT(*) KEEP (DENSE_RANK LAST ORDER BY unit_price) AS max_price_ties
FROM products GROUP BY category ORDER BY category;

PROMPT ### Q03
WITH product_sales AS (
  SELECT p.category, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS sales
  FROM order_items i JOIN orders o ON o.order_id = i.order_id JOIN products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED')
  GROUP BY p.category, p.product_name
)
SELECT c.category, t.product_name, t.sales
FROM (SELECT DISTINCT category FROM products) c
CROSS APPLY (
  SELECT ps.product_name, ps.sales FROM product_sales ps
  WHERE ps.category = c.category
  ORDER BY ps.sales DESC
  FETCH FIRST 3 ROWS WITH TIES
) t
ORDER BY c.category, t.sales DESC, t.product_name;

PROMPT ### Q03-rank
WITH product_sales AS (
  SELECT p.category, p.product_name, SUM(i.qty * i.unit_price - i.discount_amt) AS sales
  FROM order_items i JOIN orders o ON o.order_id = i.order_id JOIN products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID','SHIPPED')
  GROUP BY p.category, p.product_name
)
SELECT category, product_name, sales,
       ROW_NUMBER() OVER (PARTITION BY category ORDER BY sales DESC) AS rn,
       RANK()       OVER (PARTITION BY category ORDER BY sales DESC) AS rnk
FROM product_sales
ORDER BY category, sales DESC, product_name;

PROMPT ### Q04
SELECT c.customer_id, c.full_name, li.order_id, li.order_item_id, li.product_name, li.qty
FROM customers c
OUTER APPLY (
  SELECT o.order_id, i.order_item_id, p.product_name, i.qty, o.order_at
  FROM orders o JOIN order_items i ON i.order_id = o.order_id JOIN products p ON p.product_id = i.product_id
  WHERE o.customer_id = c.customer_id
  ORDER BY o.order_at DESC, i.order_item_id DESC
  FETCH FIRST 2 ROWS ONLY
) li
WHERE EXISTS (SELECT 1 FROM orders r
              WHERE r.customer_id = c.customer_id
                AND r.order_at >= DATE '2026-06-30' - 30
                AND r.order_at <  DATE '2026-06-30' + 1)
ORDER BY c.customer_id, li.order_at DESC, li.order_item_id DESC;

PROMPT ### Q05-summary
SELECT COUNT(*) AS accounts, COUNT(DISTINCT email) AS distinct_raw, COUNT(DISTINCT LOWER(email)) AS distinct_email
FROM customers;

PROMPT ### Q05
-- Oracle：LISTAGG ... ON OVERFLOW TRUNCATE 防止超過 VARCHAR2 上限時整句報錯
SELECT LOWER(email) AS email, COUNT(*) AS cnt,
       LISTAGG(customer_id, ',' ON OVERFLOW TRUNCATE '...' WITH COUNT) WITHIN GROUP (ORDER BY customer_id) AS customer_ids,
       LISTAGG(DISTINCT full_name, ',') WITHIN GROUP (ORDER BY full_name) AS names
FROM customers
GROUP BY LOWER(email)
HAVING COUNT(*) > 1
ORDER BY email;

PROMPT ### Q06
-- STANDARD_HASH(...,'MD5') 轉成小寫十六進位，與 PG md5() 逐位元相同 → 雙引擎抽到同一批人
SELECT city, customer_id, full_name, h
FROM (
  SELECT city, customer_id, full_name,
         LOWER(RAWTOHEX(STANDARD_HASH(TO_CHAR(customer_id) || 'seed2026', 'MD5'))) AS h
  FROM customers
)
QUALIFY ROW_NUMBER() OVER (PARTITION BY city ORDER BY h) <= 2
ORDER BY city, h;

PROMPT ### Q06-sample-ora
-- 對照：SAMPLE (50) SEED (42) 為列層級機率抽樣，結果與 PG TABLESAMPLE 不同
SELECT customer_id, city FROM customers SAMPLE (50) SEED (42) ORDER BY customer_id;

PROMPT ### Q07-notin
SELECT COUNT(*) AS not_in_rows FROM customers c
WHERE c.email NOT IN (SELECT b.email FROM blocklist b);

PROMPT ### Q07
SELECT c.customer_id, c.email
FROM customers c
WHERE NOT EXISTS (SELECT 1 FROM blocklist b WHERE b.email = c.email)
ORDER BY c.customer_id;

PROMPT ### Q07-plan-ora
EXPLAIN PLAN FOR
SELECT c.customer_id FROM customers c WHERE NOT EXISTS (SELECT 1 FROM blocklist b WHERE b.email = c.email);
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC'));
EXPLAIN PLAN FOR
SELECT c.customer_id FROM customers c WHERE c.email NOT IN (SELECT b.email FROM blocklist b);
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC'));

PROMPT ### Q08-except
-- Oracle 傳統用 MINUS；21c 起也接受 EXCEPT 關鍵字
SELECT 'only_old' AS side, a.* FROM (SELECT * FROM order_snapshot_old MINUS SELECT * FROM order_snapshot_new) a
UNION ALL
SELECT 'only_new', b.* FROM (SELECT * FROM order_snapshot_new EXCEPT SELECT * FROM order_snapshot_old) b
ORDER BY 2, 1;

PROMPT ### Q08
-- Oracle 26ai 仍不支援 IS DISTINCT FROM（ORA-00908），用 DECODE 的 NULL 相等語意代替
SELECT COALESCE(o.order_id, n.order_id) AS order_id,
       CASE WHEN o.order_id IS NULL THEN 'INSERTED'
            WHEN n.order_id IS NULL THEN 'DELETED'
            ELSE 'UPDATED' END AS change_type,
       o.status AS old_status, n.status AS new_status,
       o.coupon_code AS old_coupon, n.coupon_code AS new_coupon
FROM order_snapshot_old o
FULL JOIN order_snapshot_new n ON n.order_id = o.order_id
WHERE o.order_id IS NULL OR n.order_id IS NULL
   OR DECODE(o.status, n.status, 0, 1) = 1
   OR DECODE(o.total_amount, n.total_amount, 0, 1) = 1
   OR DECODE(o.coupon_code, n.coupon_code, 0, 1) = 1
ORDER BY 1;

PROMPT ### Q09
SELECT customer_id, full_name, tier
FROM customers
ORDER BY DECODE(tier, 'VIP', 1, 'GOLD', 2, 'NORMAL', 3, 'SUSPENDED', 4) NULLS LAST, customer_id;

PROMPT ### Q10
SELECT o.customer_id, c.full_name,
       LISTAGG(DISTINCT i.product_id, ',') WITHIN GROUP (ORDER BY i.product_id) AS bought
FROM orders o JOIN order_items i ON i.order_id = o.order_id JOIN customers c ON c.customer_id = o.customer_id
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY o.customer_id, c.full_name
HAVING COUNT(DISTINCT CASE WHEN i.product_id IN (1, 2) THEN i.product_id END) = 2
   AND COUNT(CASE WHEN i.product_id = 4 THEN 1 END) = 0
ORDER BY o.customer_id;

PROMPT ### Q10-boolagg-ora
-- 23ai 起的 BOOLEAN 聚合：BOOLEAN_OR_AGG / BOOLEAN_AND_AGG，語意等同 PG bool_or / bool_and
SELECT o.customer_id
FROM orders o JOIN order_items i ON i.order_id = o.order_id
WHERE o.status IN ('PAID','SHIPPED')
GROUP BY o.customer_id
HAVING BOOLEAN_OR_AGG(i.product_id = 1) AND BOOLEAN_OR_AGG(i.product_id = 2) AND NOT BOOLEAN_OR_AGG(i.product_id = 4)
ORDER BY 1;

EXIT
