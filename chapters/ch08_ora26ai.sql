-- 《經典 SQL 一百題》第 8 章：資料異動與原子操作（Q71–Q80）（Oracle AI Database 26ai Free）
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
SET SERVEROUTPUT ON
COLUMN sku FORMAT A12
COLUMN product_name FORMAT A12
COLUMN tier FORMAT A10
COLUMN full_name FORMAT A10
COLUMN archived_ids FORMAT A14
COLUMN campaign FORMAT A8
COLUMN logged FORMAT A10
COLUMN table_name FORMAT A24
COLUMN rid FORMAT A20
-- 第 8 章示範用的暫存表：Oracle 的 DDL 會隱式 COMMIT，所以在任何 DML 之前先建立「全域暫存表」（交易結束即清空），章末刪除
CREATE GLOBAL TEMPORARY TABLE IF NOT EXISTS ch08_orders_archive ON COMMIT DELETE ROWS AS SELECT * FROM orders WHERE 1 = 0;
CREATE GLOBAL TEMPORARY TABLE IF NOT EXISTS ch08_order_items_archive ON COMMIT DELETE ROWS AS SELECT * FROM order_items WHERE 1 = 0;
CREATE GLOBAL TEMPORARY TABLE IF NOT EXISTS ch08_price_log (sku VARCHAR2(20), price NUMBER(12,2), logged_at DATE) ON COMMIT DELETE ROWS;
CREATE GLOBAL TEMPORARY TABLE IF NOT EXISTS ch08_coupons (coupon_id NUMBER PRIMARY KEY, campaign VARCHAR2(10), claimed_by NUMBER) ON COMMIT DELETE ROWS;
-- 一人一張：Oracle 複合唯一鍵只有「全部欄位都 NULL」才不比對，(XMAS, NULL) 會互相衝突 → 改用函數索引，未領取的列整個索引鍵為 NULL
CREATE UNIQUE INDEX IF NOT EXISTS ch08_coupons_one_per_user ON ch08_coupons (CASE WHEN claimed_by IS NOT NULL THEN campaign END, claimed_by);

PROMPT ### Q71-merge-ora
-- MERGE 做 Upsert；WHEN MATCHED ... WHERE 讓值沒變的列不寫入（第二次執行 0 rows merged）
MERGE INTO products p
USING (SELECT 'SKU-3C-001' AS sku, '無線耳機' AS product_name, '3C' AS category, 2790 AS unit_price, 1800 AS unit_cost, 45 AS stock_qty FROM dual UNION ALL
       SELECT 'SKU-LF-004', '露營燈', '生活', 1590, 900, 25 FROM dual) s
ON (p.sku = s.sku)
WHEN MATCHED THEN UPDATE SET p.unit_price = s.unit_price, p.stock_qty = s.stock_qty
     WHERE p.unit_price <> s.unit_price OR p.stock_qty <> s.stock_qty
WHEN NOT MATCHED THEN INSERT (sku, product_name, category, unit_price, unit_cost, stock_qty)
     VALUES (s.sku, s.product_name, s.category, s.unit_price, s.unit_cost, s.stock_qty);
MERGE INTO products p
USING (SELECT 'SKU-3C-001' AS sku, '無線耳機' AS product_name, '3C' AS category, 2790 AS unit_price, 1800 AS unit_cost, 45 AS stock_qty FROM dual UNION ALL
       SELECT 'SKU-LF-004', '露營燈', '生活', 1590, 900, 25 FROM dual) s
ON (p.sku = s.sku)
WHEN MATCHED THEN UPDATE SET p.unit_price = s.unit_price, p.stock_qty = s.stock_qty
     WHERE p.unit_price <> s.unit_price OR p.stock_qty <> s.stock_qty
WHEN NOT MATCHED THEN INSERT (sku, product_name, category, unit_price, unit_cost, stock_qty)
     VALUES (s.sku, s.product_name, s.category, s.unit_price, s.unit_cost, s.stock_qty);
PROMPT ### Q71
SELECT sku, product_name, unit_price, stock_qty, is_active FROM products WHERE sku IN ('SKU-3C-001', 'SKU-LF-004') ORDER BY sku;
ROLLBACK;

PROMPT ### Q72-returning-ora
-- Oracle 23ai/26ai：RETURNING OLD / NEW ... INTO（PL/SQL 變數接收）
DECLARE
  v_pid NUMBER; v_old NUMBER; v_new NUMBER; v_lid NUMBER; v_ts TIMESTAMP WITH TIME ZONE;
BEGIN
  UPDATE products SET stock_qty = stock_qty - 3 WHERE sku = 'SKU-3C-002'
  RETURNING product_id, OLD stock_qty, NEW stock_qty INTO v_pid, v_old, v_new;
  DBMS_OUTPUT.PUT_LINE('product_id=' || v_pid || ' old_stock=' || v_old || ' new_stock=' || v_new || ' delta=' || (v_new - v_old));
  INSERT INTO inventory_ledger (product_id, delta_qty, reason, created_at) VALUES (2, -3, 'SALE', SYSTIMESTAMP)
  RETURNING ledger_id, created_at INTO v_lid, v_ts;
  DBMS_OUTPUT.PUT_LINE('ledger_id=' || v_lid || ' has_ts=' || CASE WHEN v_ts IS NOT NULL THEN 'TRUE' END);
END;
/
PROMPT ### Q72
SELECT p.sku, p.stock_qty,
       (SELECT COUNT(*) FROM inventory_ledger l WHERE l.product_id = p.product_id) AS ledger_rows,
       (SELECT SUM(delta_qty) FROM inventory_ledger l WHERE l.product_id = p.product_id) AS ledger_sum
FROM products p WHERE p.sku = 'SKU-3C-002';
ROLLBACK;

PROMPT ### Q73-move-ora
-- Oracle 沒有可寫入 CTE：同一交易內 INSERT ... SELECT 再 DELETE。
-- 為了不讓「歸檔」與「刪除」之間新進的資料被誤刪，DELETE 一律以「已歸檔的 ID」為準，而不是重跑原條件
INSERT INTO ch08_orders_archive SELECT * FROM orders WHERE status = 'CANCELLED' AND order_at < TIMESTAMP '2026-07-01 00:00:00 +08:00';
INSERT INTO ch08_order_items_archive SELECT * FROM order_items WHERE order_id IN (SELECT order_id FROM ch08_orders_archive);
DELETE FROM order_items WHERE order_id IN (SELECT order_id FROM ch08_orders_archive);
DELETE FROM orders WHERE order_id IN (SELECT order_id FROM ch08_orders_archive);
PROMPT ### Q73
SELECT (SELECT COUNT(*) FROM orders) AS orders_left, (SELECT COUNT(*) FROM order_items) AS items_left,
       (SELECT COUNT(*) FROM ch08_orders_archive) AS orders_archived, (SELECT COUNT(*) FROM ch08_order_items_archive) AS items_archived,
       (SELECT LISTAGG(order_id, ',') WITHIN GROUP (ORDER BY order_id) FROM ch08_orders_archive) AS archived_ids
FROM dual;
ROLLBACK;

PROMPT ### Q74-deduct-ora
DECLARE
  v_left NUMBER;
  PROCEDURE deduct(p_qty NUMBER) IS
  BEGIN
    v_left := NULL;
    UPDATE products SET stock_qty = stock_qty - p_qty WHERE product_id = 3 AND stock_qty >= p_qty
    RETURNING stock_qty INTO v_left;
    IF SQL%ROWCOUNT = 0 THEN DBMS_OUTPUT.PUT_LINE('deduct ' || p_qty || ': 0 rows（庫存不足，未扣）');
    ELSE DBMS_OUTPUT.PUT_LINE('deduct ' || p_qty || ': OK, stock_qty=' || v_left); END IF;
  END;
BEGIN
  deduct(30);
  deduct(15);
END;
/
PROMPT ### Q74
SELECT product_id, sku, stock_qty FROM products WHERE product_id = 3;
ROLLBACK;

PROMPT ### Q75-update-from-ora
-- Oracle 23ai/26ai 新語法：UPDATE ... FROM（直接聯結更新），不必再寫 MERGE 或相關子查詢
UPDATE customers c SET c.tier = s.new_tier
FROM (SELECT customer_id,
             CASE WHEN SUM(total_amount) >= 15000 THEN 'VIP' WHEN SUM(total_amount) >= 8000 THEN 'GOLD' ELSE 'NORMAL' END AS new_tier
      FROM orders WHERE status IN ('PAID', 'SHIPPED') GROUP BY customer_id) s
WHERE c.customer_id = s.customer_id
  AND DECODE(c.tier, s.new_tier, 0, 1) = 1
  AND DECODE(c.tier, 'SUSPENDED', 1, 0) = 0;
PROMPT ### Q75
SELECT customer_id, full_name, tier FROM customers ORDER BY customer_id;
ROLLBACK;

PROMPT ### Q75-merge-ora
-- 傳統寫法（所有版本可用）：MERGE INTO ... USING 彙總子查詢，結果列數相同
MERGE INTO customers c
USING (SELECT customer_id,
              CASE WHEN SUM(total_amount) >= 15000 THEN 'VIP' WHEN SUM(total_amount) >= 8000 THEN 'GOLD' ELSE 'NORMAL' END AS new_tier
       FROM orders WHERE status IN ('PAID', 'SHIPPED') GROUP BY customer_id) s
ON (c.customer_id = s.customer_id)
WHEN MATCHED THEN UPDATE SET c.tier = s.new_tier
     WHERE DECODE(c.tier, s.new_tier, 0, 1) = 1 AND DECODE(c.tier, 'SUSPENDED', 1, 0) = 0;
ROLLBACK;

PROMPT ### Q76-delete-ora
-- 經典寫法：DELETE ... WHERE EXISTS
DELETE FROM order_items oi
WHERE EXISTS (SELECT 1 FROM orders o WHERE o.order_id = oi.order_id AND o.status = 'CANCELLED');
PROMPT ### Q76
SELECT (SELECT COUNT(*) FROM order_items) AS items_left,
       (SELECT COUNT(*) FROM order_items oi JOIN orders o ON o.order_id = oi.order_id WHERE o.status = 'CANCELLED') AS cancelled_items_left
FROM dual;
ROLLBACK;
PROMPT ### Q76-direct-join-ora
-- 23ai/26ai 新語法：DELETE ... FROM（直接聯結刪除），刪除列數應與上面相同
DELETE order_items oi FROM orders o
WHERE o.order_id = oi.order_id AND o.status = 'CANCELLED';
ROLLBACK;

PROMPT ### Q77-merge-ora
-- Oracle MERGE 沒有 WHEN NOT MATCHED BY SOURCE：把「目標範圍 FULL OUTER JOIN 來源」當成 USING，
-- 來源已消失的列（s.sku IS NULL）仍會 MATCHED，於是一句 MERGE 同時完成更新、新增、軟刪除
MERGE INTO products t
USING (SELECT tg.product_id, f.sku, f.product_name, f.unit_price, f.unit_cost, f.stock_qty
       FROM (SELECT product_id, sku FROM products WHERE category = '食品') tg
       FULL OUTER JOIN (SELECT 'SKU-FD-001' AS sku, '高山茶葉' AS product_name, 950 AS unit_price, 420 AS unit_cost, 70 AS stock_qty FROM dual UNION ALL
                        SELECT 'SKU-FD-002', '手工果醬', 350, 150, 25 FROM dual UNION ALL
                        SELECT 'SKU-FD-004', '烏魚子', 1880, 1200, 12 FROM dual) f
       ON f.sku = tg.sku) s
ON (t.product_id = s.product_id)
WHEN MATCHED THEN UPDATE SET
     t.unit_price = NVL(s.unit_price, t.unit_price),
     t.stock_qty  = NVL(s.stock_qty, t.stock_qty),
     t.is_active  = CASE WHEN s.sku IS NULL THEN FALSE ELSE TRUE END
     WHERE (s.sku IS NULL AND t.is_active)
        OR (s.sku IS NOT NULL AND (t.unit_price <> s.unit_price OR t.stock_qty <> s.stock_qty OR NOT t.is_active))
WHEN NOT MATCHED THEN INSERT (sku, product_name, category, unit_price, unit_cost, stock_qty)
     VALUES (s.sku, s.product_name, '食品', s.unit_price, s.unit_cost, s.stock_qty);
PROMPT ### Q77
SELECT sku, product_name, unit_price, stock_qty, is_active FROM products WHERE category = '食品' ORDER BY sku;
ROLLBACK;

PROMPT ### Q78-before-ora
INSERT INTO ch08_price_log
SELECT 'SKU-3C-001', 2990, DATE '2026-06-01' FROM dual UNION ALL SELECT 'SKU-3C-001', 2990, DATE '2026-06-01' FROM dual UNION ALL
SELECT 'SKU-3C-001', 2790, DATE '2026-07-01' FROM dual UNION ALL SELECT 'SKU-3C-002', 990, DATE '2026-06-01' FROM dual UNION ALL
SELECT 'SKU-3C-002', 990, DATE '2026-06-01' FROM dual UNION ALL SELECT 'SKU-HA-001', 3990, DATE '2026-06-01' FROM dual UNION ALL
SELECT 'SKU-HA-001', 3690, DATE '2026-08-01' FROM dual UNION ALL SELECT 'SKU-HA-001', 3690, DATE '2026-08-01' FROM dual;
SELECT ROWIDTOCHAR(ROWID) AS rid, sku, price, TO_CHAR(logged_at, 'YYYY-MM-DD') AS logged FROM ch08_price_log ORDER BY ROWID;
PROMPT ### Q78-delete-ora
-- ROWID = 實體列位址；同一組依時間由新到舊編號，只留第 1 筆
DELETE FROM ch08_price_log
WHERE ROWID IN (SELECT rid FROM (SELECT ROWID AS rid, ROW_NUMBER() OVER (PARTITION BY sku ORDER BY logged_at DESC, ROWID DESC) AS rn FROM ch08_price_log)
                WHERE rn > 1);
PROMPT ### Q78
SELECT sku, price, TO_CHAR(logged_at, 'YYYY-MM-DD') AS logged FROM ch08_price_log ORDER BY sku;
ROLLBACK;

PROMPT ### Q79-claim-ora
INSERT INTO ch08_coupons SELECT LEVEL, 'XMAS', NULL FROM dual CONNECT BY LEVEL <= 3;
DECLARE
  PROCEDURE claim(p_user NUMBER) IS
    CURSOR c IS SELECT coupon_id FROM ch08_coupons WHERE campaign = 'XMAS' AND claimed_by IS NULL ORDER BY coupon_id FOR UPDATE SKIP LOCKED;
    v_id NUMBER; v_got NUMBER;
  BEGIN
    OPEN c; FETCH c INTO v_id;
    IF c%NOTFOUND THEN DBMS_OUTPUT.PUT_LINE('user ' || p_user || ': 0 rows（已發完）'); CLOSE c; RETURN; END IF;
    BEGIN
      UPDATE ch08_coupons SET claimed_by = p_user WHERE coupon_id = v_id RETURNING coupon_id INTO v_got;  -- WHERE CURRENT OF 不能接 RETURNING（ORA-03049），改用主鍵
      DBMS_OUTPUT.PUT_LINE('user ' || p_user || ': coupon_id=' || v_got);
    EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
      DBMS_OUTPUT.PUT_LINE('user ' || p_user || ': 0 rows（已領過，唯一約束 ' || SQLCODE || '）');
    END;
    CLOSE c;
  END;
BEGIN
  claim(101); claim(102); claim(101); claim(103); claim(104);
END;
/
PROMPT ### Q79
SELECT coupon_id, campaign, claimed_by FROM ch08_coupons ORDER BY coupon_id;
ROLLBACK;

PROMPT ### Q80-plsql-ora
-- Oracle：顯式交易區塊（PL/SQL 匿名區塊 = 一個原子單元，失敗即整段回滾）+ RETURNING INTO 串起各步
DECLARE
  TYPE t_num IS TABLE OF NUMBER;
  v_pids t_num := t_num(1, 8);
  v_qtys t_num := t_num(2, 3);
  v_price NUMBER; v_stock NUMBER; v_total NUMBER := 0; v_order NUMBER;
BEGIN
  FOR i IN 1 .. v_pids.COUNT LOOP  -- 先鎖住並檢查所有商品，任何一項不足就整單放棄
    SELECT unit_price, stock_qty INTO v_price, v_stock FROM products WHERE product_id = v_pids(i) FOR UPDATE;
    IF v_stock < v_qtys(i) THEN RAISE_APPLICATION_ERROR(-20001, 'insufficient stock: ' || v_pids(i)); END IF;
    v_total := v_total + v_price * v_qtys(i);
  END LOOP;
  INSERT INTO orders (customer_id, status, order_at, total_amount) VALUES (3, 'PENDING', SYSTIMESTAMP, v_total)
  RETURNING order_id INTO v_order;
  FORALL i IN 1 .. v_pids.COUNT
    INSERT INTO order_items (order_id, product_id, qty, unit_price)
    SELECT v_order, product_id, v_qtys(i), unit_price FROM products WHERE product_id = v_pids(i);
  FORALL i IN 1 .. v_pids.COUNT
    UPDATE products SET stock_qty = stock_qty - v_qtys(i) WHERE product_id = v_pids(i);
  FORALL i IN 1 .. v_pids.COUNT
    INSERT INTO inventory_ledger (product_id, delta_qty, reason, ref_order_id, created_at) VALUES (v_pids(i), -v_qtys(i), 'SALE', v_order, SYSTIMESTAMP);
  DBMS_OUTPUT.PUT_LINE('order_id=' || v_order || ' total_amount=' || v_total || ' n_items=' || v_pids.COUNT);
END;
/
PROMPT ### Q80
SELECT (SELECT COUNT(*) FROM orders) AS n_orders, (SELECT COUNT(*) FROM order_items) AS n_items, (SELECT COUNT(*) FROM inventory_ledger) AS n_ledger,
       (SELECT stock_qty FROM products WHERE product_id = 1) AS stock_p1, (SELECT stock_qty FROM products WHERE product_id = 8) AS stock_p8,
       (SELECT total_amount FROM orders WHERE customer_id = 3 AND status = 'PENDING' AND order_at > TIMESTAMP '2026-12-01 00:00:00 +08:00') AS new_order_total
FROM dual;
ROLLBACK;

-- 章末清理：示範用全域暫存表（交易已 ROLLBACK，表內無資料）
DROP TABLE IF EXISTS ch08_orders_archive PURGE;
DROP TABLE IF EXISTS ch08_order_items_archive PURGE;
DROP TABLE IF EXISTS ch08_price_log PURGE;
DROP TABLE IF EXISTS ch08_coupons PURGE;

PROMPT ### Q80-seed-check
-- 第 8 章全部示範結束後：25 張基礎表的列數必須與 Seed 完全一致（371 列）
SELECT table_name, row_count, SUM(row_count) OVER () AS total_rows, COUNT(*) OVER () AS n_tables FROM (
SELECT 'shop.customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL
SELECT 'shop.products' AS table_name, COUNT(*) AS row_count FROM products
UNION ALL
SELECT 'shop.orders' AS table_name, COUNT(*) AS row_count FROM orders
UNION ALL
SELECT 'shop.order_items' AS table_name, COUNT(*) AS row_count FROM order_items
UNION ALL
SELECT 'shop.inventory_ledger' AS table_name, COUNT(*) AS row_count FROM inventory_ledger
UNION ALL
SELECT 'shop.promo_rules' AS table_name, COUNT(*) AS row_count FROM promo_rules
UNION ALL
SELECT 'shop.blocklist' AS table_name, COUNT(*) AS row_count FROM blocklist
UNION ALL
SELECT 'shop.order_snapshot_old' AS table_name, COUNT(*) AS row_count FROM order_snapshot_old
UNION ALL
SELECT 'shop.order_snapshot_new' AS table_name, COUNT(*) AS row_count FROM order_snapshot_new
UNION ALL
SELECT 'shop.sales_targets' AS table_name, COUNT(*) AS row_count FROM sales_targets
UNION ALL
SELECT 'booking.rooms' AS table_name, COUNT(*) AS row_count FROM rooms
UNION ALL
SELECT 'booking.reservations' AS table_name, COUNT(*) AS row_count FROM reservations
UNION ALL
SELECT 'booking.rate_history' AS table_name, COUNT(*) AS row_count FROM rate_history
UNION ALL
SELECT 'booking.user_logins' AS table_name, COUNT(*) AS row_count FROM user_logins
UNION ALL
SELECT 'booking.stock_ticks' AS table_name, COUNT(*) AS row_count FROM stock_ticks
UNION ALL
SELECT 'booking.job_queue' AS table_name, COUNT(*) AS row_count FROM job_queue
UNION ALL
SELECT 'hierarchy.employees' AS table_name, COUNT(*) AS row_count FROM employees
UNION ALL
SELECT 'hierarchy.bom_edges' AS table_name, COUNT(*) AS row_count FROM bom_edges
UNION ALL
SELECT 'hierarchy.accounts' AS table_name, COUNT(*) AS row_count FROM accounts
UNION ALL
SELECT 'hierarchy.transfers' AS table_name, COUNT(*) AS row_count FROM transfers
UNION ALL
SELECT 'hierarchy.suppliers' AS table_name, COUNT(*) AS row_count FROM suppliers
UNION ALL
SELECT 'hierarchy.supply_links' AS table_name, COUNT(*) AS row_count FROM supply_links
UNION ALL
SELECT 'events.app_events' AS table_name, COUNT(*) AS row_count FROM app_events
UNION ALL
SELECT 'events.articles' AS table_name, COUNT(*) AS row_count FROM articles
UNION ALL
SELECT 'events.metric_samples' AS table_name, COUNT(*) AS row_count FROM metric_samples
) x ORDER BY table_name;
PROMPT ### Q80-cleanup-ora
SELECT COUNT(*) AS leftover_ch08_tables FROM user_tables WHERE table_name LIKE 'CH08%';

EXIT
