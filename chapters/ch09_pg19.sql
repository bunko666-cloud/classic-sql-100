-- 《經典 SQL 一百題》第 9 章：高併發、鎖定與效能防坑（Q81–Q90）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：整章包在一個顯式 BEGIN; ... ROLLBACK; 內——示範用索引、暫存表、ANALYZE 全部隨 ROLLBACK 消失
-- 只看「執行計畫形狀」（EXPLAIN COSTS OFF，不含任何計時）；多連線鎖定實測見 scripts/ch09_concurrency_demo.sh
\x off
\timing off
BEGIN;

\echo '### Q81'
-- 工作佇列的取件順序（Worker 實際使用：... LIMIT 2 FOR UPDATE SKIP LOCKED，雙連線實測見 outputs/ch09_concurrency_pg.out）
SELECT job_id, job_type, priority, to_char(run_after, 'MM-DD HH24:MI') AS run_after
FROM job_queue WHERE status = 'READY'
ORDER BY priority, run_after, job_id
LIMIT 4;

\echo '### Q82-optimistic-pg'
-- 樂觀鎖：讀取時記下 version；寫回時 WHERE version = 讀到的值，0 列 = 有人搶先改過
CREATE TEMP TABLE wallet (wallet_id INT PRIMARY KEY, balance NUMERIC(12,2) NOT NULL, version INT NOT NULL) ON COMMIT DROP;
INSERT INTO wallet VALUES (1, 1000, 1);
-- 使用者 A、B 都讀到 version = 1；B 先寫入成功（version → 2）
UPDATE wallet SET balance = balance - 300, version = version + 1 WHERE wallet_id = 1 AND version = 1 RETURNING 'B' AS who, balance, version;
-- A 拿舊的 version = 1 寫回：0 列，應用程式據此提示「資料已被修改，請重新讀取」
UPDATE wallet SET balance = balance - 500, version = version + 1 WHERE wallet_id = 1 AND version = 1 RETURNING 'A' AS who, balance, version;
\echo '### Q82'
SELECT wallet_id, balance, version FROM wallet;

\echo '### Q83-p1'
-- Keyset 分頁：依 (order_at DESC, order_id DESC) 每頁 5 筆；下一頁以上一頁最後一筆的鍵值為起點
SELECT order_id, to_char(order_at, 'YYYY-MM-DD HH24:MI') AS order_at FROM orders
ORDER BY order_at DESC, order_id DESC LIMIT 5;
\echo '### Q83-p2'
SELECT order_id, to_char(order_at, 'YYYY-MM-DD HH24:MI') AS order_at FROM orders
WHERE (order_at, order_id) < (SELECT order_at, order_id FROM orders ORDER BY order_at DESC, order_id DESC OFFSET 4 LIMIT 1)
ORDER BY order_at DESC, order_id DESC LIMIT 5;
\echo '### Q83-p3'
-- 實務上第 3 頁的起點直接由應用程式帶入第 2 頁最後一筆 (order_at, order_id)；這裡用子查詢取得，確保可重現
SELECT order_id, to_char(order_at, 'YYYY-MM-DD HH24:MI') AS order_at FROM orders
WHERE (order_at, order_id) < (SELECT order_at, order_id FROM orders ORDER BY order_at DESC, order_id DESC OFFSET 9 LIMIT 1)
ORDER BY order_at DESC, order_id DESC LIMIT 5;
\echo '### Q83-offset'
-- 對照：OFFSET 10 的第 3 頁必須與 keyset 第 3 頁完全相同（排序鍵含唯一的 order_id，結果才有確定性）
SELECT order_id, to_char(order_at, 'YYYY-MM-DD HH24:MI') AS order_at FROM orders
ORDER BY order_at DESC, order_id DESC OFFSET 10 LIMIT 5;
\echo '### Q83-plan-pg'
CREATE INDEX orders_at_id_ix ON orders (order_at DESC, order_id DESC);
SET LOCAL enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT order_id FROM orders WHERE (order_at, order_id) < (TIMESTAMPTZ '2026-06-20 00:00:00+08', 1022) ORDER BY order_at DESC, order_id DESC LIMIT 5;
RESET enable_seqscan;

\echo '### Q84'
-- 兩種寫法結果必須相同：對欄位套函式 vs SARGable 半開區間
SELECT (SELECT COUNT(*) FROM orders WHERE EXTRACT(YEAR FROM order_at) = 2026) AS n_extract,
       (SELECT COUNT(*) FROM orders WHERE order_at >= TIMESTAMPTZ '2026-06-01 00:00:00+08' AND order_at < TIMESTAMPTZ '2026-07-01 00:00:00+08') AS n_june_range,
       (SELECT COUNT(*) FROM orders WHERE EXTRACT(YEAR FROM order_at) = 2026 AND EXTRACT(MONTH FROM order_at) = 6) AS n_june_extract;
\echo '### Q84-plan-pg'
SET LOCAL enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT COUNT(*) FROM orders WHERE EXTRACT(YEAR FROM order_at) = 2026 AND EXTRACT(MONTH FROM order_at) = 6;
EXPLAIN (COSTS OFF) SELECT COUNT(*) FROM orders WHERE order_at >= TIMESTAMPTZ '2026-06-01 00:00:00+08' AND order_at < TIMESTAMPTZ '2026-07-01 00:00:00+08';
RESET enable_seqscan;
\echo '### Q84-fbi-pg'
-- 想建「EXTRACT(YEAR FROM timestamptz)」函式索引？PG 直接拒絕：結果依 TimeZone 設定而變，不是 IMMUTABLE
DO $$
BEGIN
  EXECUTE 'CREATE INDEX orders_year_fbi ON orders ((EXTRACT(YEAR FROM order_at)))';
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'Q84 函式索引失敗：SQLSTATE % / %', SQLSTATE, SQLERRM;
END $$;

\echo '### Q85'
SELECT order_id, status, total_amount FROM orders WHERE order_id = 1001;
\echo '### Q85-plan-pg'
SET LOCAL enable_seqscan = off;
-- 正確：數字欄位比數字，走主鍵索引
EXPLAIN (COSTS OFF) SELECT order_id FROM orders WHERE order_id = 1001;
-- 陷阱：把數字欄位轉成文字比對（ORM 常見），計畫裡出現 ::text，主鍵索引用不上
EXPLAIN (COSTS OFF) SELECT order_id FROM orders WHERE order_id::text = '1001';
RESET enable_seqscan;
\echo '### Q85-strict-pg'
-- 反過來：文字欄位比數字，PG 不做隱性轉型，直接報錯（42883），而不是悄悄全表轉型
DO $$
BEGIN
  EXECUTE 'SELECT 1 FROM products WHERE sku = 1001';
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'Q85 sku = 1001：SQLSTATE % / %', SQLSTATE, SQLERRM;
END $$;

\echo '### Q86'
-- 一次帶入 ID 陣列（應用程式綁定一個 bigint[] 參數），取代 N 次「每位客戶查一次」
PREPARE q86(bigint[]) AS
  SELECT c.customer_id, c.full_name, COUNT(o.order_id) AS n_orders, COALESCE(SUM(o.total_amount), 0) AS amount
  FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id
  WHERE c.customer_id = ANY($1)
  GROUP BY c.customer_id, c.full_name ORDER BY c.customer_id;
EXECUTE q86('{1,5,8,13}');
DEALLOCATE q86;

\echo '### Q87'
SELECT customer_id, to_char(order_at, 'YYYY-MM-DD') AS order_at, total_amount FROM orders
WHERE status = 'PENDING' AND customer_id = 3;
\echo '### Q87-plan-pg'
-- 部分索引（只收 PENDING）+ 覆蓋欄位（INCLUDE），查詢只讀索引即可回答
CREATE INDEX orders_pending_cover_ix ON orders (customer_id) INCLUDE (order_at, total_amount) WHERE status = 'PENDING';
SET LOCAL enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT customer_id, order_at, total_amount FROM orders WHERE status = 'PENDING' AND customer_id = 3;
RESET enable_seqscan;
\echo '### Q87-indexed-rows'
SELECT reltuples::int AS indexed_rows FROM pg_class WHERE relname = 'orders_pending_cover_ix';

\echo '### Q88-or'
SELECT order_id, customer_id, status FROM orders WHERE customer_id = 1 OR status = 'PENDING' ORDER BY order_id;
\echo '### Q88-union'
-- 改寫：兩個分支各自走索引；第 2 分支排除已在第 1 分支出現的列（NULL 安全：IS DISTINCT FROM）
SELECT order_id, customer_id, status FROM (
  SELECT order_id, customer_id, status FROM orders WHERE customer_id = 1
  UNION ALL
  SELECT order_id, customer_id, status FROM orders WHERE status = 'PENDING' AND customer_id IS DISTINCT FROM 1
) u ORDER BY order_id;
\echo '### Q88-plan-pg'
CREATE INDEX orders_status_ix ON orders (status);
SET LOCAL enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT order_id FROM orders WHERE customer_id = 1 OR status = 'PENDING';
RESET enable_seqscan;

\echo '### Q89'
SELECT 'orders' AS table_name, COUNT(*) AS exact_rows FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'app_events', COUNT(*) FROM app_events
ORDER BY table_name;
\echo '### Q89-estimate-pg'
ANALYZE orders, order_items, app_events;
SELECT c.relname AS table_name, c.reltuples::bigint AS est_rows, c.relpages AS pages
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname IN ('shop', 'events') AND c.relname IN ('orders', 'order_items', 'app_events')
ORDER BY c.relname;

ROLLBACK;

\echo '### Q90-seed-check'
BEGIN;
-- 本章結束：示範索引已隨 ROLLBACK 消失；Seed 列數核對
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
SELECT COUNT(*) AS leftover_demo_indexes FROM pg_indexes WHERE indexname IN ('orders_at_id_ix', 'orders_pending_cover_ix', 'orders_status_ix', 'orders_year_fbi');
COMMIT;
