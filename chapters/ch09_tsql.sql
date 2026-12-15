\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 9 章（T-SQL / Babelfish 版）：高併發、鎖定與效能防坑（Q81–Q90）
-- 單連線；PG 版的「雙連線鎖定實測」無法在單一 usql 工作階段重現，只驗證語句本身。EXPLAIN 計畫為 PG 專屬輸出（-pg 標籤），Babelfish 另有 SET BABELFISH_SHOWPLAN_ALL（見 *-showplan 額外標籤）。
\echo '### Q81'
-- @R LIMIT -> TOP；to_char(..,'MM-DD HH24:MI') -> CONVERT(120) 取子字串
\begin
SELECT TOP (4) job_id, job_type, priority, SUBSTRING(CONVERT(varchar(19), run_after, 120), 6, 11) AS run_after
FROM booking.job_queue WHERE status = 'READY'
ORDER BY priority, run_after, job_id;

\echo '### Q82-optimistic-pg'
-- @N 暫存表 + UPDATE ... OUTPUT（含常值欄位）取代 RETURNING；0 列的第二次 UPDATE 不輸出列
select 1 as _m where 1=0
create table #wallet (wallet_id int primary key, balance decimal(12,2) not null, version int not null)
insert into #wallet values (1, 1000, 1)
update #wallet set balance = balance - 300, version = version + 1 output 'B' as who, inserted.balance, inserted.version where wallet_id = 1 and version = 1
update #wallet set balance = balance - 500, version = version + 1 output 'A' as who, inserted.balance, inserted.version where wallet_id = 1 and version = 1
\g
\echo '### Q82'
-- @S
SELECT wallet_id, balance, version FROM #wallet;

\echo '### Q83-p1'
-- @R Keyset：LIMIT -> TOP；to_char -> CONVERT(120) 前 16 碼
SELECT TOP (5) order_id, LEFT(CONVERT(varchar(19), order_at, 120), 16) AS order_at FROM shop.orders
ORDER BY order_at DESC, order_id DESC;
\echo '### Q83-p2'
-- @R 列值比較 (a,b) < (x,y) 在 T-SQL 不存在 -> a < x OR (a = x AND b < y)
SELECT TOP (5) o.order_id, LEFT(CONVERT(varchar(19), o.order_at, 120), 16) AS order_at
FROM shop.orders o
CROSS JOIN (SELECT order_at, order_id FROM shop.orders ORDER BY order_at DESC, order_id DESC OFFSET 4 ROWS FETCH NEXT 1 ROWS ONLY) k
WHERE o.order_at < k.order_at OR (o.order_at = k.order_at AND o.order_id < k.order_id)
ORDER BY o.order_at DESC, o.order_id DESC;
\echo '### Q83-p3'
-- @R
SELECT TOP (5) o.order_id, LEFT(CONVERT(varchar(19), o.order_at, 120), 16) AS order_at
FROM shop.orders o
CROSS JOIN (SELECT order_at, order_id FROM shop.orders ORDER BY order_at DESC, order_id DESC OFFSET 9 ROWS FETCH NEXT 1 ROWS ONLY) k
WHERE o.order_at < k.order_at OR (o.order_at = k.order_at AND o.order_id < k.order_id)
ORDER BY o.order_at DESC, o.order_id DESC;
\echo '### Q83-offset'
-- @R
SELECT order_id, LEFT(CONVERT(varchar(19), order_at, 120), 16) AS order_at FROM shop.orders
ORDER BY order_at DESC, order_id DESC OFFSET 10 ROWS FETCH NEXT 5 ROWS ONLY;
\echo '### Q83-plan-pg'
-- @P EXPLAIN (COSTS OFF) 為 PG 專屬；Babelfish 的對應功能見 Q83-showplan

\echo '### Q84'
-- @R EXTRACT -> YEAR()/MONTH()；半開區間用 +08:00 datetimeoffset 常值
SELECT (SELECT COUNT(*) FROM shop.orders WHERE YEAR(order_at) = 2026) AS n_extract,
       (SELECT COUNT(*) FROM shop.orders WHERE order_at >= CAST('2026-06-01 00:00:00 +08:00' AS datetimeoffset) AND order_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset)) AS n_june_range,
       (SELECT COUNT(*) FROM shop.orders WHERE YEAR(order_at) = 2026 AND MONTH(order_at) = 6) AS n_june_extract;
\echo '### Q84-plan-pg'
-- @P EXPLAIN 為 PG 專屬；見 Q84-showplan
\echo '### Q84-fbi-pg'
-- @D PG 拒絕對 timestamptz 建 EXTRACT 函式索引（非 IMMUTABLE）；Babelfish 則接受「計算欄位 + 索引」（YEAR(datetimeoffset)），行為不同
alter table shop.orders add order_year as year(order_at)
\g
create index orders_year_fbi on shop.orders (order_year)
\g
SELECT 'index created' AS result, COUNT(*) AS indexed_rows FROM shop.orders WHERE order_year = 2026;

\echo '### Q85'
-- @S
SELECT order_id, status, total_amount FROM shop.orders WHERE order_id = 1001;
\echo '### Q85-plan-pg'
-- @P 計畫裡的 ::text 轉型是 PG 專屬輸出
\echo '### Q86'
-- @R PREPARE/EXECUTE + bigint[] 參數 -> 字串參數 + STRING_SPLIT（TVP 無法由 usql 綁定）；PG 端 usql 對 EXECUTE 不顯示列，另以 PG 18.4 等價寫法比對；Babelfish 的 filtered index + INCLUDE 見 Q87-showplan
select 1 as _m where 1=0
declare @ids nvarchar(100) = N'1,5,8,13'
SELECT c.customer_id, c.full_name, COUNT(o.order_id) AS n_orders, COALESCE(SUM(o.total_amount), 0) AS amount
FROM shop.customers c LEFT JOIN shop.orders o ON o.customer_id = c.customer_id
WHERE c.customer_id IN (SELECT CAST(value AS bigint) FROM STRING_SPLIT(@ids, ','))
GROUP BY c.customer_id, c.full_name ORDER BY c.customer_id
\g

\echo '### Q87'
-- @R
SELECT customer_id, LEFT(CONVERT(varchar(19), order_at, 120), 10) AS order_at, total_amount FROM shop.orders
WHERE status = 'PENDING' AND customer_id = 3;
\echo '### Q87-plan-pg'
-- @P 部分索引 + INCLUDE 的 EXPLAIN 為 PG 專屬；Babelfish 的 filtered index + INCLUDE 見 Q87-showplan
\echo '### Q87-indexed-rows'
-- @P pg_class.reltuples 為 PG 目錄；T-SQL 無對等欄位（見 Q89-estimate-tsql）

\echo '### Q88-or'
-- @R
SELECT order_id, customer_id, status FROM shop.orders WHERE customer_id = 1 OR status = 'PENDING' ORDER BY order_id;
\echo '### Q88-union'
-- @R IS DISTINCT FROM 不支援 -> (customer_id IS NULL OR customer_id <> 1)
SELECT order_id, customer_id, status FROM (
  SELECT order_id, customer_id, status FROM shop.orders WHERE customer_id = 1
  UNION ALL
  SELECT order_id, customer_id, status FROM shop.orders WHERE status = 'PENDING' AND (customer_id IS NULL OR customer_id <> 1)
) u ORDER BY order_id;
\echo '### Q88-plan-pg'
-- @P EXPLAIN 為 PG 專屬

\echo '### Q89'
-- @R
SELECT 'orders' AS table_name, COUNT(*) AS exact_rows FROM shop.orders
UNION ALL SELECT 'order_items', COUNT(*) FROM shop.order_items
UNION ALL SELECT 'app_events', COUNT(*) FROM events.app_events
ORDER BY table_name;
\echo '### Q89-estimate-pg'
-- @P ANALYZE + pg_class.reltuples 為 PG 專屬；見 Q89-estimate-tsql / Q89-updatestats
\echo '### Q89-estimate-tsql'
-- 額外：Babelfish 可讀 sys.partitions.rows 當估計列數（未 ANALYZE 的表可能為 0）
SELECT t.name AS table_name, p.rows AS est_rows FROM sys.tables t JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1) WHERE t.name IN ('orders', 'order_items', 'app_events') ORDER BY t.name;
\rollback

\echo '### Q87-showplan'
-- @N 額外：filtered index + INCLUDE（T-SQL 的部分索引）可建立；SET BABELFISH_SHOWPLAN_ALL 輸出 PG 計畫文字（含不固定的解析耗時，不比對）
\begin
create index orders_pending_cover_ix on shop.orders (customer_id) include (order_at, total_amount) where status = 'PENDING'
\g
set babelfish_showplan_all on
\g
select customer_id, order_at, total_amount from shop.orders where status = 'PENDING' and customer_id = 3
\g
set babelfish_showplan_all off
\g

\rollback

\echo '### Q84-showplan'
-- @N 額外：函式包欄位 vs 半開區間的計畫
\begin
create index orders_at_id_ix on shop.orders (order_at desc, order_id desc)
\g
set babelfish_showplan_all on
\g
select count(*) from shop.orders where year(order_at) = 2026 and month(order_at) = 6
\g
set babelfish_showplan_all off
\g

set babelfish_showplan_all on
\g
select count(*) from shop.orders where order_at >= cast('2026-06-01 00:00:00 +08:00' as datetimeoffset) and order_at < cast('2026-07-01 00:00:00 +08:00' as datetimeoffset)
\g
set babelfish_showplan_all off
\g

\rollback

\echo '### Q89-updatestats'
-- @U 額外：ANALYZE 的 T-SQL 對應 UPDATE STATISTICS（Babelfish 不支援）
\begin
update statistics shop.orders
\g
\rollback

\echo '### Q85-strict-pg'
-- @D 文字欄位比數字：PG 回 42883（不做隱性轉型）；T-SQL 會把 sku 轉 int（資料型別優先序），Babelfish 於執行期報轉型錯誤——同樣是錯誤，但錯誤碼與訊息不同
\begin
select 1 as r from shop.products where sku = 1001
\g
\rollback

\echo '### Q90-seed-check'
-- @R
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
SELECT COUNT(*) AS leftover_demo_indexes FROM sys.indexes WHERE name IN ('orders_at_id_ix', 'orders_pending_cover_ix', 'orders_status_ix', 'orders_year_fbi');
