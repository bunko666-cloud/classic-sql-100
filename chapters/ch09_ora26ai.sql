-- 《經典 SQL 一百題》第 9 章：高併發、鎖定與效能防坑（Q81–Q90）（Oracle AI Database 26ai Free）
-- 連線 classic_sql_100@FREEPDB1；Oracle 的 DDL 會隱式 COMMIT，示範用索引在章首建立、章末 DROP；計畫只看形狀（DBMS_XPLAN BASIC +PREDICATE）
SET DEFINE OFF
SET SQLBLANKLINES ON
SET LINESIZE 220
SET PAGESIZE 200
SET FEEDBACK ON
SET TAB OFF
SET TRIMSPOOL ON
WHENEVER SQLERROR CONTINUE
ALTER SESSION SET TIME_ZONE = 'Asia/Taipei';
SET SERVEROUTPUT ON
COLUMN job_type FORMAT A8
COLUMN run_after FORMAT A11
COLUMN order_at FORMAT A16
COLUMN full_name FORMAT A10
COLUMN status FORMAT A10
COLUMN table_name FORMAT A24
COLUMN index_name FORMAT A22
COLUMN plan_table_output FORMAT A120
CREATE GLOBAL TEMPORARY TABLE IF NOT EXISTS ch09_wallet (wallet_id NUMBER PRIMARY KEY, balance NUMBER(12,2) NOT NULL, version NUMBER NOT NULL) ON COMMIT DELETE ROWS;
CREATE INDEX orders_at_id_ix ON orders (order_at DESC, order_id DESC);
CREATE INDEX orders_status_ix ON orders (status);
-- 部分索引：Oracle 不收「整個鍵都是 NULL」的列，CASE WHEN 只對 PENDING 產生鍵值 = 只索引 PENDING
CREATE INDEX orders_pending_fbi ON orders (CASE WHEN status = 'PENDING' THEN customer_id END);
-- 覆蓋索引：Oracle 沒有 INCLUDE，把要回傳的欄位放進複合索引尾端
CREATE INDEX orders_pending_cover_ix ON orders (status, customer_id, order_at, total_amount);

PROMPT ### Q81
SELECT job_id, job_type, priority, TO_CHAR(run_after, 'MM-DD HH24:MI') AS run_after
FROM job_queue WHERE status = 'READY'
ORDER BY priority, run_after, job_id
FETCH FIRST 4 ROWS ONLY;

PROMPT ### Q82-optimistic-ora
INSERT INTO ch09_wallet VALUES (1, 1000, 1);
DECLARE
  v_bal NUMBER; v_ver NUMBER;
BEGIN
  UPDATE ch09_wallet SET balance = balance - 300, version = version + 1 WHERE wallet_id = 1 AND version = 1
  RETURNING balance, version INTO v_bal, v_ver;
  DBMS_OUTPUT.PUT_LINE('B: ' || SQL%ROWCOUNT || ' row, balance=' || v_bal || ' version=' || v_ver);
  UPDATE ch09_wallet SET balance = balance - 500, version = version + 1 WHERE wallet_id = 1 AND version = 1;
  DBMS_OUTPUT.PUT_LINE('A: ' || SQL%ROWCOUNT || ' row（version 已不是 1，寫入被拒）');
END;
/
PROMPT ### Q82
SELECT wallet_id, balance, version FROM ch09_wallet;
ROLLBACK;

PROMPT ### Q83-p1
SELECT order_id, TO_CHAR(order_at, 'YYYY-MM-DD HH24:MI') AS order_at FROM orders
ORDER BY order_at DESC, order_id DESC FETCH FIRST 5 ROWS ONLY;
PROMPT ### Q83-p2
-- Oracle 26ai 實測：(a, b) < (常值, 常值) 可用（見 Q83-plan-ora），但右邊是子查詢時報 ORA-01796，所以這裡用展開條件
WITH k AS (SELECT order_at, order_id FROM orders ORDER BY order_at DESC, order_id DESC OFFSET 4 ROWS FETCH NEXT 1 ROW ONLY)
SELECT o.order_id, TO_CHAR(o.order_at, 'YYYY-MM-DD HH24:MI') AS order_at FROM orders o CROSS JOIN k
WHERE o.order_at < k.order_at OR (o.order_at = k.order_at AND o.order_id < k.order_id)
ORDER BY o.order_at DESC, o.order_id DESC FETCH FIRST 5 ROWS ONLY;
PROMPT ### Q83-p3
WITH k AS (SELECT order_at, order_id FROM orders ORDER BY order_at DESC, order_id DESC OFFSET 9 ROWS FETCH NEXT 1 ROW ONLY)
SELECT o.order_id, TO_CHAR(o.order_at, 'YYYY-MM-DD HH24:MI') AS order_at FROM orders o CROSS JOIN k
WHERE o.order_at < k.order_at OR (o.order_at = k.order_at AND o.order_id < k.order_id)
ORDER BY o.order_at DESC, o.order_id DESC FETCH FIRST 5 ROWS ONLY;
PROMPT ### Q83-offset
SELECT order_id, TO_CHAR(order_at, 'YYYY-MM-DD HH24:MI') AS order_at FROM orders
ORDER BY order_at DESC, order_id DESC OFFSET 10 ROWS FETCH NEXT 5 ROWS ONLY;
PROMPT ### Q83-plan-ora
-- 應用程式帶入綁定值時，列值比較 (order_at, order_id) < (:ts, :id) 在 26ai 可直接使用（此處以常值示範）
EXPLAIN PLAN FOR SELECT /*+ INDEX(o orders_at_id_ix) */ order_id FROM orders o WHERE (order_at, order_id) < (TIMESTAMP '2026-06-20 00:00:00 +08:00', 1022) ORDER BY order_at DESC, order_id DESC FETCH FIRST 5 ROWS ONLY;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC +PREDICATE'));

PROMPT ### Q84
SELECT (SELECT COUNT(*) FROM orders WHERE EXTRACT(YEAR FROM order_at) = 2026) AS n_extract,
       (SELECT COUNT(*) FROM orders WHERE order_at >= TIMESTAMP '2026-06-01 00:00:00 +08:00' AND order_at < TIMESTAMP '2026-07-01 00:00:00 +08:00') AS n_june_range,
       (SELECT COUNT(*) FROM orders WHERE EXTRACT(YEAR FROM order_at) = 2026 AND EXTRACT(MONTH FROM order_at) = 6) AS n_june_extract
FROM dual;
PROMPT ### Q84-plan-ora
EXPLAIN PLAN FOR SELECT /*+ INDEX(o orders_at_id_ix) */ COUNT(*) FROM orders o WHERE EXTRACT(YEAR FROM order_at) = 2026 AND EXTRACT(MONTH FROM order_at) = 6;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC +PREDICATE'));
EXPLAIN PLAN FOR SELECT /*+ INDEX(o orders_at_id_ix) */ COUNT(*) FROM orders o WHERE order_at >= TIMESTAMP '2026-06-01 00:00:00 +08:00' AND order_at < TIMESTAMP '2026-07-01 00:00:00 +08:00';
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC +PREDICATE'));
PROMPT ### Q84-fbi-ora
BEGIN
  EXECUTE IMMEDIATE 'CREATE INDEX orders_year_fbi ON orders (EXTRACT(YEAR FROM order_at))';
  DBMS_OUTPUT.PUT_LINE('Q84 函式索引建立成功');
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('Q84 函式索引失敗：' || SQLERRM);
END;
/

PROMPT ### Q85
SELECT order_id, status, total_amount FROM orders WHERE order_id = 1001;
PROMPT ### Q85-plan-ora
-- 數字欄位比字串常值：Oracle 把常值轉成數字，仍走主鍵
EXPLAIN PLAN FOR SELECT order_id FROM orders WHERE order_id = '1001';
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC +PREDICATE'));
-- 文字欄位比數字：Oracle 對「欄位」套 TO_NUMBER，索引失效，而且任何一列不是數字就 ORA-01722
EXPLAIN PLAN FOR SELECT product_id FROM products WHERE sku = 1001;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC +PREDICATE'));
PROMPT ### Q85-runtime-ora
BEGIN
  FOR r IN (SELECT product_id FROM products WHERE sku = 1001) LOOP NULL; END LOOP;
  DBMS_OUTPUT.PUT_LINE('Q85 sku = 1001 執行成功');
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('Q85 sku = 1001 執行期錯誤：' || SQLERRM);
END;
/

PROMPT ### Q86
SELECT c.customer_id, c.full_name, COUNT(o.order_id) AS n_orders, NVL(SUM(o.total_amount), 0) AS amount
FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id
WHERE c.customer_id IN (SELECT column_value FROM TABLE(sys.odcinumberlist(1, 5, 8, 13)))
GROUP BY c.customer_id, c.full_name ORDER BY c.customer_id;

PROMPT ### Q87
SELECT customer_id, TO_CHAR(order_at, 'YYYY-MM-DD') AS order_at, total_amount FROM orders
WHERE CASE WHEN status = 'PENDING' THEN customer_id END = 3;
PROMPT ### Q87-plan-ora
EXPLAIN PLAN FOR SELECT /*+ INDEX(o orders_pending_fbi) */ customer_id FROM orders o WHERE CASE WHEN status = 'PENDING' THEN customer_id END = 3;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC +PREDICATE'));
EXPLAIN PLAN FOR SELECT /*+ INDEX(o orders_pending_cover_ix) */ customer_id, order_at, total_amount FROM orders o WHERE status = 'PENDING' AND customer_id = 3;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC +PREDICATE'));
PROMPT ### Q87-indexed-rows
SELECT num_rows AS indexed_rows FROM user_indexes WHERE index_name = 'ORDERS_PENDING_FBI';

PROMPT ### Q88-or
SELECT order_id, customer_id, status FROM orders WHERE customer_id = 1 OR status = 'PENDING' ORDER BY order_id;
PROMPT ### Q88-union
-- LNNVL(條件)：條件為 FALSE 或 UNKNOWN 時回傳 TRUE——正好是「不在第 1 分支」且 NULL 安全
SELECT order_id, customer_id, status FROM (
  SELECT order_id, customer_id, status FROM orders WHERE customer_id = 1
  UNION ALL
  SELECT order_id, customer_id, status FROM orders WHERE status = 'PENDING' AND LNNVL(customer_id = 1)
) ORDER BY order_id;
PROMPT ### Q88-plan-ora
-- 讓優化器自己做 OR 展開（USE_CONCAT），計畫的第 2 分支會自動加上 LNNVL
EXPLAIN PLAN FOR SELECT /*+ USE_CONCAT */ order_id FROM orders WHERE customer_id = 1 OR status = 'PENDING';
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC +PREDICATE'));

PROMPT ### Q89
SELECT 'orders' AS table_name, COUNT(*) AS exact_rows FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'app_events', COUNT(*) FROM app_events
ORDER BY table_name;
PROMPT ### Q89-estimate-ora
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ORDERS');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ORDER_ITEMS');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'APP_EVENTS');
END;
/
SELECT LOWER(table_name) AS table_name, num_rows AS est_rows, blocks, TO_CHAR(last_analyzed, 'YYYY-MM-DD') AS analyzed
FROM user_tables WHERE table_name IN ('ORDERS', 'ORDER_ITEMS', 'APP_EVENTS') ORDER BY table_name;

-- 章末清理：示範索引與暫存表
DROP INDEX orders_at_id_ix;
DROP INDEX orders_status_ix;
DROP INDEX orders_pending_fbi;
DROP INDEX orders_pending_cover_ix;
DROP INDEX IF EXISTS orders_year_fbi;
DROP TABLE IF EXISTS ch09_wallet PURGE;

PROMPT ### Q90-seed-check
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
SELECT COUNT(*) AS leftover_demo_indexes FROM user_indexes WHERE index_name IN ('ORDERS_AT_ID_IX', 'ORDERS_PENDING_COVER_IX', 'ORDERS_STATUS_IX', 'ORDERS_YEAR_FBI', 'ORDERS_PENDING_FBI');

EXIT
