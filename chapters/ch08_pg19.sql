-- 《經典 SQL 一百題》第 8 章：資料異動與原子操作（Q71–Q80）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：每一題都是獨立的顯式 BEGIN; ... ROLLBACK;，Seed（25 表 371 列）一列都不會被改動
-- 注意：IDENTITY / 序列值不隨 ROLLBACK 退回，所以新產生的 ID 只放在引擎專屬區塊、不做雙引擎比對
\x off
\timing off

\echo '### Q71-upsert-pg'
BEGIN;
-- 冪等 Upsert：以 sku 為衝突鍵；WHERE 讓「值沒變」的列完全不寫入（第二次執行 = 0 列）
INSERT INTO products AS p (sku, product_name, category, unit_price, unit_cost, stock_qty)
VALUES ('SKU-3C-001', '無線耳機', '3C', 2790, 1800, 45),
       ('SKU-LF-004', '露營燈', '生活', 1590, 900, 25)
ON CONFLICT (sku) DO UPDATE
   SET unit_price = EXCLUDED.unit_price, stock_qty = EXCLUDED.stock_qty
 WHERE (p.unit_price, p.stock_qty) IS DISTINCT FROM (EXCLUDED.unit_price, EXCLUDED.stock_qty)
RETURNING p.sku, old.unit_price AS old_price, new.unit_price AS new_price, old.stock_qty AS old_stock, new.stock_qty AS new_stock,
          (old.sku IS NULL) AS inserted;
-- 同一批資料再送一次：衝突列的值已相同 → 0 列被寫入（冪等）
INSERT INTO products AS p (sku, product_name, category, unit_price, unit_cost, stock_qty)
VALUES ('SKU-3C-001', '無線耳機', '3C', 2790, 1800, 45),
       ('SKU-LF-004', '露營燈', '生活', 1590, 900, 25)
ON CONFLICT (sku) DO UPDATE
   SET unit_price = EXCLUDED.unit_price, stock_qty = EXCLUDED.stock_qty
 WHERE (p.unit_price, p.stock_qty) IS DISTINCT FROM (EXCLUDED.unit_price, EXCLUDED.stock_qty)
RETURNING p.sku;
\echo '### Q71'
SELECT sku, product_name, unit_price, stock_qty, is_active FROM products WHERE sku IN ('SKU-3C-001', 'SKU-LF-004') ORDER BY sku;
ROLLBACK;

\echo '### Q72-returning-pg'
BEGIN;
-- PG 18+：RETURNING 可同時取 OLD 與 NEW；INSERT 取回系統產生的 ID 與時間戳
UPDATE products SET stock_qty = stock_qty - 3 WHERE sku = 'SKU-3C-002'
RETURNING product_id, old.stock_qty AS old_stock, new.stock_qty AS new_stock, new.stock_qty - old.stock_qty AS delta;
INSERT INTO inventory_ledger (product_id, delta_qty, reason, created_at)
VALUES (2, -3, 'SALE', now())
RETURNING ledger_id, product_id, delta_qty, created_at IS NOT NULL AS has_ts;
\echo '### Q72'
SELECT p.sku, p.stock_qty,
       (SELECT COUNT(*) FROM inventory_ledger l WHERE l.product_id = p.product_id) AS ledger_rows,
       (SELECT SUM(delta_qty) FROM inventory_ledger l WHERE l.product_id = p.product_id) AS ledger_sum
FROM products p WHERE p.sku = 'SKU-3C-002';
ROLLBACK;

\echo '### Q73-move-pg'
BEGIN;
CREATE TEMP TABLE orders_archive (LIKE orders) ON COMMIT DROP;
CREATE TEMP TABLE order_items_archive (LIKE order_items) ON COMMIT DROP;
-- 一條語句完成：刪明細 → 歸檔明細 → 刪訂單 → 歸檔訂單（所有子句共用同一個快照，原子執行）
WITH del_items AS (
  DELETE FROM order_items WHERE order_id IN (SELECT order_id FROM orders WHERE status = 'CANCELLED' AND order_at < TIMESTAMPTZ '2026-07-01 00:00:00+08')
  RETURNING *),
ins_items AS (INSERT INTO order_items_archive SELECT * FROM del_items RETURNING order_item_id),
del_orders AS (
  DELETE FROM orders WHERE status = 'CANCELLED' AND order_at < TIMESTAMPTZ '2026-07-01 00:00:00+08'
  RETURNING *)
INSERT INTO orders_archive SELECT * FROM del_orders
RETURNING order_id, status, total_amount, (SELECT COUNT(*) FROM ins_items) AS items_archived;
\echo '### Q73'
SELECT (SELECT COUNT(*) FROM orders) AS orders_left, (SELECT COUNT(*) FROM order_items) AS items_left,
       (SELECT COUNT(*) FROM orders_archive) AS orders_archived, (SELECT COUNT(*) FROM order_items_archive) AS items_archived,
       (SELECT string_agg(order_id::text, ',' ORDER BY order_id) FROM orders_archive) AS archived_ids;
ROLLBACK;

\echo '### Q74-deduct-pg'
BEGIN;
-- 機械鍵盤（product 3）庫存 20：扣 30 → 條件不成立，0 列（不會變負數）；扣 15 → 成功並回傳剩餘
UPDATE products SET stock_qty = stock_qty - 30 WHERE product_id = 3 AND stock_qty >= 30 RETURNING product_id, stock_qty;
UPDATE products SET stock_qty = stock_qty - 15 WHERE product_id = 3 AND stock_qty >= 15 RETURNING product_id, stock_qty;
\echo '### Q74'
SELECT product_id, sku, stock_qty FROM products WHERE product_id = 3;
ROLLBACK;

\echo '### Q75-update-pg'
BEGIN;
-- 依已付款／已出貨金額重算等級（停權者不動），只更新「真的有變」的列，RETURNING 列出前後值
UPDATE customers c SET tier = s.new_tier
FROM (SELECT customer_id,
             CASE WHEN SUM(total_amount) >= 15000 THEN 'VIP' WHEN SUM(total_amount) >= 8000 THEN 'GOLD' ELSE 'NORMAL' END AS new_tier
      FROM orders WHERE status IN ('PAID', 'SHIPPED') GROUP BY customer_id) s
WHERE c.customer_id = s.customer_id
  AND c.tier IS DISTINCT FROM s.new_tier
  AND c.tier IS DISTINCT FROM 'SUSPENDED'
RETURNING c.customer_id, old.tier AS old_tier, new.tier AS new_tier;
\echo '### Q75'
SELECT customer_id, full_name, tier FROM customers ORDER BY customer_id;
ROLLBACK;

\echo '### Q76-delete-pg'
BEGIN;
-- DELETE ... USING：刪除「已取消訂單」的明細
DELETE FROM order_items oi USING orders o
WHERE o.order_id = oi.order_id AND o.status = 'CANCELLED'
RETURNING oi.order_item_id, oi.order_id, oi.product_id;
\echo '### Q76'
SELECT (SELECT COUNT(*) FROM order_items) AS items_left,
       (SELECT COUNT(*) FROM order_items oi JOIN orders o ON o.order_id = oi.order_id WHERE o.status = 'CANCELLED') AS cancelled_items_left;
ROLLBACK;

\echo '### Q77-merge-pg'
BEGIN;
-- 食品類全量同步：變更 → UPDATE、新品 → INSERT、來源已消失 → 軟刪除（WHEN NOT MATCHED BY SOURCE，PG 17+）
-- RETURNING merge_action()（PG 17+）回報每一列實際走了哪個分支
MERGE INTO products t
USING (VALUES ('SKU-FD-001', '高山茶葉', 950::numeric, 420::numeric, 70),
              ('SKU-FD-002', '手工果醬', 350::numeric, 150::numeric, 25),
              ('SKU-FD-004', '烏魚子', 1880::numeric, 1200::numeric, 12)) AS s(sku, product_name, unit_price, unit_cost, stock_qty)
ON t.sku = s.sku
WHEN MATCHED AND (t.unit_price, t.stock_qty, t.is_active) IS DISTINCT FROM (s.unit_price, s.stock_qty, TRUE) THEN
  UPDATE SET unit_price = s.unit_price, stock_qty = s.stock_qty, is_active = TRUE
WHEN NOT MATCHED THEN
  INSERT (sku, product_name, category, unit_price, unit_cost, stock_qty) VALUES (s.sku, s.product_name, '食品', s.unit_price, s.unit_cost, s.stock_qty)
WHEN NOT MATCHED BY SOURCE AND t.category = '食品' AND t.is_active THEN
  UPDATE SET is_active = FALSE
RETURNING merge_action() AS action, t.sku, old.unit_price AS old_price, new.unit_price AS new_price, old.is_active AS was_active, new.is_active AS now_active;
\echo '### Q77'
SELECT sku, product_name, unit_price, stock_qty, is_active FROM products WHERE category = '食品' ORDER BY sku;
ROLLBACK;

\echo '### Q78-before-pg'
BEGIN;
CREATE TEMP TABLE price_log (sku VARCHAR(20), price NUMERIC(12,2), logged_at TIMESTAMP) ON COMMIT DROP;  -- 沒有主鍵：完全重複的列只能靠 ctid 區分
INSERT INTO price_log VALUES
  ('SKU-3C-001', 2990, '2026-06-01 10:00'), ('SKU-3C-001', 2990, '2026-06-01 10:00'), ('SKU-3C-001', 2790, '2026-07-01 10:00'),
  ('SKU-3C-002', 990, '2026-06-01 10:00'), ('SKU-3C-002', 990, '2026-06-01 10:00'),
  ('SKU-HA-001', 3990, '2026-06-01 10:00'), ('SKU-HA-001', 3690, '2026-08-01 10:00'), ('SKU-HA-001', 3690, '2026-08-01 10:00');
SELECT ctid, sku, price, to_char(logged_at, 'YYYY-MM-DD') AS logged FROM price_log ORDER BY ctid;
\echo '### Q78-delete-pg'
-- ctid = 實體列位置（頁, 列）；同一組依時間由新到舊編號，只留第 1 筆
DELETE FROM price_log p
USING (SELECT ctid AS rid, ROW_NUMBER() OVER (PARTITION BY sku ORDER BY logged_at DESC, ctid DESC) AS rn FROM price_log) d
WHERE p.ctid = d.rid AND d.rn > 1
RETURNING p.ctid, p.sku, p.price;
\echo '### Q78'
SELECT sku, price, to_char(logged_at, 'YYYY-MM-DD') AS logged FROM price_log ORDER BY sku;
ROLLBACK;

\echo '### Q79-claim-pg'
BEGIN;
CREATE TEMP TABLE coupons (coupon_id INT PRIMARY KEY, campaign VARCHAR(10), claimed_by INT) ON COMMIT DROP;
CREATE UNIQUE INDEX coupons_one_per_user ON coupons (campaign, claimed_by);  -- 資料層保證一人一張（NULL 不互相衝突）
INSERT INTO coupons VALUES (1, 'XMAS', NULL), (2, 'XMAS', NULL), (3, 'XMAS', NULL);
-- 依序：101 領、102 領、101 重複領（0 列）、103 領、104 領（已發完，0 列）
PREPARE claim(int) AS
  UPDATE coupons SET claimed_by = $1
  WHERE coupon_id = (SELECT coupon_id FROM coupons
                     WHERE campaign = 'XMAS' AND claimed_by IS NULL
                       AND NOT EXISTS (SELECT 1 FROM coupons WHERE campaign = 'XMAS' AND claimed_by = $1)
                     ORDER BY coupon_id LIMIT 1 FOR UPDATE SKIP LOCKED)
  RETURNING coupon_id, claimed_by;
EXECUTE claim(101);
EXECUTE claim(102);
EXECUTE claim(101);
EXECUTE claim(103);
EXECUTE claim(104);
DEALLOCATE claim;
\echo '### Q79'
SELECT coupon_id, campaign, claimed_by FROM coupons ORDER BY coupon_id;
ROLLBACK;

\echo '### Q80-cte-pg'
BEGIN;
-- 單一語句：扣庫存（全部夠才扣）→ 建單 → 寫明細 → 寫庫存異動；任一步失敗整句都不生效
WITH cart(product_id, qty) AS (VALUES (1, 2), (8, 3)),
stock AS (
  UPDATE products p SET stock_qty = p.stock_qty - c.qty
  FROM cart c
  WHERE p.product_id = c.product_id
    AND NOT EXISTS (SELECT 1 FROM cart c2 JOIN products p2 ON p2.product_id = c2.product_id WHERE p2.stock_qty < c2.qty)
  RETURNING p.product_id, p.unit_price, c.qty, p.stock_qty),
ord AS (
  INSERT INTO orders (customer_id, status, order_at, total_amount)
  SELECT 3, 'PENDING', now(), SUM(unit_price * qty) FROM stock HAVING COUNT(*) = (SELECT COUNT(*) FROM cart)
  RETURNING order_id, total_amount),
items AS (
  INSERT INTO order_items (order_id, product_id, qty, unit_price)
  SELECT ord.order_id, s.product_id, s.qty, s.unit_price FROM ord, stock s RETURNING order_item_id),
led AS (
  INSERT INTO inventory_ledger (product_id, delta_qty, reason, ref_order_id, created_at)
  SELECT s.product_id, -s.qty, 'SALE', ord.order_id, now() FROM ord, stock s RETURNING ledger_id)
SELECT ord.order_id, ord.total_amount, (SELECT COUNT(*) FROM items) AS n_items, (SELECT COUNT(*) FROM led) AS n_ledger FROM ord;
\echo '### Q80'
SELECT (SELECT COUNT(*) FROM orders) AS n_orders, (SELECT COUNT(*) FROM order_items) AS n_items, (SELECT COUNT(*) FROM inventory_ledger) AS n_ledger,
       (SELECT stock_qty FROM products WHERE product_id = 1) AS stock_p1, (SELECT stock_qty FROM products WHERE product_id = 8) AS stock_p8,
       (SELECT total_amount FROM orders WHERE customer_id = 3 AND status = 'PENDING' AND order_at > TIMESTAMPTZ '2026-12-01 00:00:00+08') AS new_order_total;
ROLLBACK;

\echo '### Q80-seed-check'
BEGIN;
-- 第 8 章全部示範結束後：25 張基礎表的列數必須與 Seed 完全一致（371 列）
SELECT table_name, row_count, SUM(row_count) OVER () AS total_rows, COUNT(*) OVER () AS n_tables FROM (
SELECT 'shop.customers' AS table_name, COUNT(*) AS row_count FROM shop.customers
UNION ALL
SELECT 'shop.products' AS table_name, COUNT(*) AS row_count FROM shop.products
UNION ALL
SELECT 'shop.orders' AS table_name, COUNT(*) AS row_count FROM shop.orders
UNION ALL
SELECT 'shop.order_items' AS table_name, COUNT(*) AS row_count FROM shop.order_items
UNION ALL
SELECT 'shop.inventory_ledger' AS table_name, COUNT(*) AS row_count FROM shop.inventory_ledger
UNION ALL
SELECT 'shop.promo_rules' AS table_name, COUNT(*) AS row_count FROM shop.promo_rules
UNION ALL
SELECT 'shop.blocklist' AS table_name, COUNT(*) AS row_count FROM shop.blocklist
UNION ALL
SELECT 'shop.order_snapshot_old' AS table_name, COUNT(*) AS row_count FROM shop.order_snapshot_old
UNION ALL
SELECT 'shop.order_snapshot_new' AS table_name, COUNT(*) AS row_count FROM shop.order_snapshot_new
UNION ALL
SELECT 'shop.sales_targets' AS table_name, COUNT(*) AS row_count FROM shop.sales_targets
UNION ALL
SELECT 'booking.rooms' AS table_name, COUNT(*) AS row_count FROM booking.rooms
UNION ALL
SELECT 'booking.reservations' AS table_name, COUNT(*) AS row_count FROM booking.reservations
UNION ALL
SELECT 'booking.rate_history' AS table_name, COUNT(*) AS row_count FROM booking.rate_history
UNION ALL
SELECT 'booking.user_logins' AS table_name, COUNT(*) AS row_count FROM booking.user_logins
UNION ALL
SELECT 'booking.stock_ticks' AS table_name, COUNT(*) AS row_count FROM booking.stock_ticks
UNION ALL
SELECT 'booking.job_queue' AS table_name, COUNT(*) AS row_count FROM booking.job_queue
UNION ALL
SELECT 'hierarchy.employees' AS table_name, COUNT(*) AS row_count FROM hierarchy.employees
UNION ALL
SELECT 'hierarchy.bom_edges' AS table_name, COUNT(*) AS row_count FROM hierarchy.bom_edges
UNION ALL
SELECT 'hierarchy.accounts' AS table_name, COUNT(*) AS row_count FROM hierarchy.accounts
UNION ALL
SELECT 'hierarchy.transfers' AS table_name, COUNT(*) AS row_count FROM hierarchy.transfers
UNION ALL
SELECT 'hierarchy.suppliers' AS table_name, COUNT(*) AS row_count FROM hierarchy.suppliers
UNION ALL
SELECT 'hierarchy.supply_links' AS table_name, COUNT(*) AS row_count FROM hierarchy.supply_links
UNION ALL
SELECT 'events.app_events' AS table_name, COUNT(*) AS row_count FROM events.app_events
UNION ALL
SELECT 'events.articles' AS table_name, COUNT(*) AS row_count FROM events.articles
UNION ALL
SELECT 'events.metric_samples' AS table_name, COUNT(*) AS row_count FROM events.metric_samples
) x ORDER BY table_name;
COMMIT;
