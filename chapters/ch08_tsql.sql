\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 8 章（T-SQL / Babelfish 版）：資料異動與原子操作（Q71–Q80）
-- 每題一個 \begin ... \rollback（usql 的交易指令），Seed 不被改動。標籤註記 @N = DML 步驟，只判斷成功/失敗，不逐列比對（PG 端經 usql 執行 RETURNING 只會顯示筆數標籤）。
-- 重點：Babelfish 沒有 MERGE、沒有可寫入的 CTE（DELETE/UPDATE 目標）、UPDATE ... FROM ... OUTPUT inserted.* 會失敗；錯誤會中止整個 usql 交易，所以預期失敗的測試各自獨立成一個交易。
\echo '### Q71-upsert-pg'
-- @N MERGE / INSERT ... ON CONFLICT -> UPDATE（只改有變的列）+ INSERT ... WHERE NOT EXISTS；用 @@ROWCOUNT 回報第一次與第二次的筆數（冪等：第二次 0 / 0）
\begin
select 1 as _m where 1=0
declare @u int, @i int
update p set unit_price = s.unit_price, stock_qty = s.stock_qty
from shop.products p join (values (N'SKU-3C-001', 2790, 45), (N'SKU-LF-004', 1590, 25)) s(sku, unit_price, stock_qty) on p.sku = s.sku
where p.unit_price <> s.unit_price or p.stock_qty <> s.stock_qty
set @u = @@rowcount
insert into shop.products (sku, product_name, category, unit_price, unit_cost, stock_qty)
select s.sku, s.product_name, s.category, s.unit_price, s.unit_cost, s.stock_qty
from (values (N'SKU-3C-001', N'無線耳機', N'3C', 2790, 1800, 45), (N'SKU-LF-004', N'露營燈', N'生活', 1590, 900, 25)) s(sku, product_name, category, unit_price, unit_cost, stock_qty)
where not exists (select 1 from shop.products p where p.sku = s.sku)
set @i = @@rowcount
select 'first' as pass, @u as updated, @i as inserted
\g

select 1 as _m where 1=0
declare @u int, @i int
update p set unit_price = s.unit_price, stock_qty = s.stock_qty
from shop.products p join (values (N'SKU-3C-001', 2790, 45), (N'SKU-LF-004', 1590, 25)) s(sku, unit_price, stock_qty) on p.sku = s.sku
where p.unit_price <> s.unit_price or p.stock_qty <> s.stock_qty
set @u = @@rowcount
insert into shop.products (sku, product_name, category, unit_price, unit_cost, stock_qty)
select s.sku, s.product_name, s.category, s.unit_price, s.unit_cost, s.stock_qty
from (values (N'SKU-3C-001', N'無線耳機', N'3C', 2790, 1800, 45), (N'SKU-LF-004', N'露營燈', N'生活', 1590, 900, 25)) s(sku, product_name, category, unit_price, unit_cost, stock_qty)
where not exists (select 1 from shop.products p where p.sku = s.sku)
set @i = @@rowcount
select 'second' as pass, @u as updated, @i as inserted
\g

\echo '### Q71'
-- @R 驗證 SELECT
SELECT sku, product_name, unit_price, stock_qty, is_active FROM shop.products WHERE sku IN ('SKU-3C-001', 'SKU-LF-004') ORDER BY sku;
\rollback

\echo '### Q72-returning-pg'
-- @N UPDATE ... RETURNING old/new -> OUTPUT inserted.（UPDATE 的 OUTPUT deleted.col 在 Babelfish 會失敗，見 Q72-output-deleted，故只取 new 值）；now() -> SYSDATETIMEOFFSET()（批次以 select 起頭才能看到 OUTPUT 結果集）
\begin
select 1 as _m where 1=0
update shop.products set stock_qty = stock_qty - 3 output inserted.product_id, inserted.stock_qty as new_stock where sku = 'SKU-3C-002'
insert into shop.inventory_ledger (product_id, delta_qty, reason, created_at) output inserted.ledger_id, inserted.product_id, inserted.delta_qty values (2, -3, 'SALE', sysdatetimeoffset())
\g
\echo '### Q72'
-- @S
SELECT p.sku, p.stock_qty,
       (SELECT COUNT(*) FROM shop.inventory_ledger l WHERE l.product_id = p.product_id) AS ledger_rows,
       (SELECT SUM(delta_qty) FROM shop.inventory_ledger l WHERE l.product_id = p.product_id) AS ledger_sum
FROM shop.products p WHERE p.sku = 'SKU-3C-002';
\rollback

\echo '### Q72-output-deleted'
-- @U UPDATE ... OUTPUT deleted.stock_qty（取舊值）-> Babelfish 報 relation "products" does not exist
\begin
select 1 as _m where 1=0
update shop.products set stock_qty = stock_qty - 3 output inserted.product_id, deleted.stock_qty as old_stock, inserted.stock_qty as new_stock where sku = 'SKU-3C-002'
\g
\rollback

\echo '### Q73-move-pg'
-- @N 可寫入的 CTE 鏈（DELETE ... RETURNING 餵 INSERT）在 T-SQL 不存在 -> 暫存表 + DELETE ... OUTPUT deleted.* INTO #archive（先子表後父表）
\begin
select 1 as _m where 1=0
create table #order_items_archive (order_item_id bigint, order_id bigint, product_id bigint, qty int, unit_price decimal(12,2), discount_amt decimal(12,2))
create table #orders_archive (order_id bigint, customer_id bigint, status nvarchar(12), order_at datetimeoffset, total_amount decimal(12,2), coupon_code nvarchar(20), paid_at datetimeoffset)
delete from shop.order_items
  output deleted.order_item_id, deleted.order_id, deleted.product_id, deleted.qty, deleted.unit_price, deleted.discount_amt into #order_items_archive
  where order_id in (select order_id from shop.orders where status = 'CANCELLED' and order_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset))
delete from shop.orders
  output deleted.order_id, deleted.customer_id, deleted.status, deleted.order_at, deleted.total_amount, deleted.coupon_code, deleted.paid_at into #orders_archive
  where status = 'CANCELLED' and order_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset)
\g
\echo '### Q73'
-- @R string_agg(order_id::text, ',' ORDER BY ...) -> STRING_AGG(CAST(...)) WITHIN GROUP
SELECT (SELECT COUNT(*) FROM shop.orders) AS orders_left, (SELECT COUNT(*) FROM shop.order_items) AS items_left,
       (SELECT COUNT(*) FROM #orders_archive) AS orders_archived, (SELECT COUNT(*) FROM #order_items_archive) AS items_archived,
       (SELECT STRING_AGG(CAST(order_id AS varchar(20)), ',') WITHIN GROUP (ORDER BY order_id) FROM #orders_archive) AS archived_ids;
\rollback

\echo '### Q74-deduct-pg'
-- @N 條件式扣庫存：OUTPUT inserted.* 取代 RETURNING；扣 30 條件不成立 0 列，扣 15 成功
\begin
select 1 as _m where 1=0
update shop.products set stock_qty = stock_qty - 30 output inserted.product_id, inserted.stock_qty where product_id = 3 and stock_qty >= 30
update shop.products set stock_qty = stock_qty - 15 output inserted.product_id, inserted.stock_qty where product_id = 3 and stock_qty >= 15
\g
\echo '### Q74'
-- @S
SELECT product_id, sku, stock_qty FROM shop.products WHERE product_id = 3;
\rollback

\echo '### Q75-update-pg'
-- @N UPDATE ... FROM (子查詢) + RETURNING old/new：T-SQL 的 UPDATE ... FROM ... OUTPUT inserted.* 在 Babelfish 會失敗（見 Q75-update-from-output），故此處不帶 OUTPUT；IS DISTINCT FROM -> (a IS NULL OR a <> b)
\begin
select 1 as _m where 1=0
update c set tier = s.new_tier
from shop.customers c
join (select customer_id,
             case when sum(total_amount) >= 15000 then 'VIP' when sum(total_amount) >= 8000 then 'GOLD' else 'NORMAL' end as new_tier
      from shop.orders where status in ('PAID', 'SHIPPED') group by customer_id) s on c.customer_id = s.customer_id
where (c.tier is null or c.tier <> s.new_tier) and (c.tier is null or c.tier <> 'SUSPENDED')
select @@rowcount as updated_rows
\g
\echo '### Q75'
-- @S
SELECT customer_id, full_name, tier FROM shop.customers ORDER BY customer_id;
\rollback

\echo '### Q75-update-from-output'
-- @U UPDATE ... FROM ... JOIN ... OUTPUT inserted.*（SQL Server 常見寫法）-> Babelfish 報 missing FROM-clause entry
\begin
select 1 as _m where 1=0
update p set unit_price = s.up output inserted.sku, inserted.unit_price as newp from shop.products p join (values (N'SKU-3C-001', 2790)) s(sku, up) on p.sku = s.sku where p.unit_price <> s.up
\g
\rollback

\echo '### Q76-delete-pg'
-- @N DELETE ... USING ... RETURNING -> DELETE oi OUTPUT deleted.* FROM ... JOIN
\begin
select 1 as _m where 1=0
delete oi output deleted.order_item_id, deleted.order_id, deleted.product_id from shop.order_items oi join shop.orders o on o.order_id = oi.order_id where o.status = 'CANCELLED'
\g
\echo '### Q76'
-- @S
SELECT (SELECT COUNT(*) FROM shop.order_items) AS items_left,
       (SELECT COUNT(*) FROM shop.order_items oi JOIN shop.orders o ON o.order_id = oi.order_id WHERE o.status = 'CANCELLED') AS cancelled_items_left;
\rollback

\echo '### Q77-merge-pg'
-- @U MERGE（含 WHEN NOT MATCHED BY SOURCE）在 Babelfish 完全不支援
\begin
merge shop.products as t
using (values (N'SKU-FD-001', N'高山茶葉', 950, 420, 70)) as s(sku, product_name, unit_price, unit_cost, stock_qty) on t.sku = s.sku
when matched then update set unit_price = s.unit_price
when not matched by source and t.category = N'食品' then update set is_active = 0;
\rollback

\echo '### Q77-three-step'
-- @N 改寫：UPDATE（變更）+ INSERT ... WHERE NOT EXISTS（新品）+ UPDATE（來源消失 -> 軟刪除）三條語句，包在同一個交易
\begin
select 1 as _m where 1=0
declare @a int, @b int, @c int
update t set unit_price = s.unit_price, stock_qty = s.stock_qty, is_active = 1
from shop.products t join (values (N'SKU-FD-001', 950, 70), (N'SKU-FD-002', 350, 25)) s(sku, unit_price, stock_qty) on t.sku = s.sku
where t.unit_price <> s.unit_price or t.stock_qty <> s.stock_qty or t.is_active <> 1
set @a = @@rowcount
insert into shop.products (sku, product_name, category, unit_price, unit_cost, stock_qty)
select s.sku, s.product_name, N'食品', s.unit_price, s.unit_cost, s.stock_qty
from (values (N'SKU-FD-004', N'烏魚子', 1880, 1200, 12)) s(sku, product_name, unit_price, unit_cost, stock_qty)
where not exists (select 1 from shop.products p where p.sku = s.sku)
set @b = @@rowcount
update t set is_active = 0
from shop.products t
where t.category = N'食品' and t.is_active = 1 and t.sku not in ('SKU-FD-001', 'SKU-FD-002', 'SKU-FD-004')
set @c = @@rowcount
select @a as updated, @b as inserted, @c as soft_deleted
\g
\echo '### Q77'
-- @R
SELECT sku, product_name, unit_price, stock_qty, is_active FROM shop.products WHERE category = N'食品' ORDER BY sku;
\rollback

\echo '### Q78-before-pg'
-- @N 無主鍵暫存表 + 完全重複的列：PG 用 ctid 區分；T-SQL 沒有 ctid，需先有可區分的欄位 -> 這裡給暫存表一個 IDENTITY rid
\begin
select 1 as _m where 1=0
create table #price_log (rid int identity(1,1), sku nvarchar(20), price decimal(12,2), logged_at datetime2)
insert into #price_log (sku, price, logged_at) values
  (N'SKU-3C-001', 2990, '2026-06-01 10:00'), (N'SKU-3C-001', 2990, '2026-06-01 10:00'), (N'SKU-3C-001', 2790, '2026-07-01 10:00'),
  (N'SKU-3C-002', 990, '2026-06-01 10:00'), (N'SKU-3C-002', 990, '2026-06-01 10:00'),
  (N'SKU-HA-001', 3990, '2026-06-01 10:00'), (N'SKU-HA-001', 3690, '2026-08-01 10:00'), (N'SKU-HA-001', 3690, '2026-08-01 10:00')
select rid, sku, price, convert(varchar(10), logged_at, 23) as logged from #price_log order by rid
\g
\echo '### Q78-delete-pg'
-- @N ctid + DELETE ... USING -> 以 rid 為鍵 DELETE ... JOIN（可寫入 CTE 的標準解法在 Babelfish 不支援，見 Q78-cte-delete）
select 1 as _m where 1=0
delete p output deleted.rid, deleted.sku, deleted.price
from #price_log p join (select rid, row_number() over (partition by sku order by logged_at desc, rid desc) as rn from #price_log) d on p.rid = d.rid
where d.rn > 1
\g
\echo '### Q78'
-- @R
SELECT sku, price, CONVERT(varchar(10), logged_at, 23) AS logged FROM #price_log ORDER BY sku;
\rollback

\echo '### Q78-cte-delete'
-- @U SQL Server 去重慣用法：WITH d AS (SELECT ..., ROW_NUMBER() OVER (...) rn FROM t) DELETE FROM d WHERE rn > 1 —— Babelfish 不支援（relation "d" does not exist）
\begin
select 1 as _m where 1=0
create table #pl2 (sku nvarchar(10), price decimal(10,2))
insert into #pl2 values (N'a', 1), (N'a', 1), (N'b', 2)
\g
with d as (select *, row_number() over (partition by sku order by price) rn from #pl2) delete from d where rn > 1
\g
\rollback

\echo '### Q79-claim-pg'
-- @N FOR UPDATE SKIP LOCKED -> WITH (UPDLOCK, READPAST)；唯一索引需加 WHERE claimed_by IS NOT NULL（T-SQL 唯一索引只允許一個 NULL，PG 的 NULL 不互相衝突）；PREPARE/EXECUTE -> 以變數 @u 重複同一語句
\begin
select 1 as _m where 1=0
create table #coupons (coupon_id int primary key, campaign nvarchar(10), claimed_by int)
create unique index coupons_one_per_user on #coupons (campaign, claimed_by) where claimed_by is not null
insert into #coupons values (1, N'XMAS', NULL), (2, N'XMAS', NULL), (3, N'XMAS', NULL)
declare @u int
set @u = 101
update #coupons set claimed_by = @u output inserted.coupon_id, inserted.claimed_by where coupon_id = (select top (1) coupon_id from #coupons with (updlock, readpast) where campaign = N'XMAS' and claimed_by is null and not exists (select 1 from #coupons where campaign = N'XMAS' and claimed_by = @u) order by coupon_id)
set @u = 102
update #coupons set claimed_by = @u output inserted.coupon_id, inserted.claimed_by where coupon_id = (select top (1) coupon_id from #coupons with (updlock, readpast) where campaign = N'XMAS' and claimed_by is null and not exists (select 1 from #coupons where campaign = N'XMAS' and claimed_by = @u) order by coupon_id)
set @u = 101
update #coupons set claimed_by = @u output inserted.coupon_id, inserted.claimed_by where coupon_id = (select top (1) coupon_id from #coupons with (updlock, readpast) where campaign = N'XMAS' and claimed_by is null and not exists (select 1 from #coupons where campaign = N'XMAS' and claimed_by = @u) order by coupon_id)
set @u = 103
update #coupons set claimed_by = @u output inserted.coupon_id, inserted.claimed_by where coupon_id = (select top (1) coupon_id from #coupons with (updlock, readpast) where campaign = N'XMAS' and claimed_by is null and not exists (select 1 from #coupons where campaign = N'XMAS' and claimed_by = @u) order by coupon_id)
set @u = 104
update #coupons set claimed_by = @u output inserted.coupon_id, inserted.claimed_by where coupon_id = (select top (1) coupon_id from #coupons with (updlock, readpast) where campaign = N'XMAS' and claimed_by is null and not exists (select 1 from #coupons where campaign = N'XMAS' and claimed_by = @u) order by coupon_id)
\g
\echo '### Q79'
-- @S
SELECT coupon_id, campaign, claimed_by FROM #coupons ORDER BY coupon_id;
\rollback

\echo '### Q80-cte-pg'
-- @N 單一語句的可寫入 CTE 鏈 -> 交易內四步 + @@ROWCOUNT 判斷「購物車全部扣得到才建單」+ SCOPE_IDENTITY()
\begin
select 1 as _m where 1=0
declare @n int, @oid bigint
update p set stock_qty = p.stock_qty - c.qty
from shop.products p join (values (1, 2), (8, 3)) c(product_id, qty) on p.product_id = c.product_id
where not exists (select 1 from (values (1, 2), (8, 3)) c2(product_id, qty) join shop.products p2 on p2.product_id = c2.product_id where p2.stock_qty < c2.qty)
set @n = @@rowcount
if @n = 2
begin
  insert into shop.orders (customer_id, status, order_at, total_amount)
  select 3, 'PENDING', sysdatetimeoffset(), sum(p.unit_price * c.qty) from shop.products p join (values (1, 2), (8, 3)) c(product_id, qty) on p.product_id = c.product_id
  set @oid = scope_identity()
  insert into shop.order_items (order_id, product_id, qty, unit_price)
  select @oid, p.product_id, c.qty, p.unit_price from shop.products p join (values (1, 2), (8, 3)) c(product_id, qty) on p.product_id = c.product_id
  insert into shop.inventory_ledger (product_id, delta_qty, reason, ref_order_id, created_at)
  select c.product_id, -c.qty, 'SALE', @oid, sysdatetimeoffset() from (values (1, 2), (8, 3)) c(product_id, qty)
end
select @n as stock_rows_updated, @oid as new_order_id
\g
\echo '### Q80'
-- @R now() 之後的時間比較改用 +08:00 datetimeoffset 常值
SELECT (SELECT COUNT(*) FROM shop.orders) AS n_orders, (SELECT COUNT(*) FROM shop.order_items) AS n_items, (SELECT COUNT(*) FROM shop.inventory_ledger) AS n_ledger,
       (SELECT stock_qty FROM shop.products WHERE product_id = 1) AS stock_p1, (SELECT stock_qty FROM shop.products WHERE product_id = 8) AS stock_p8,
       (SELECT total_amount FROM shop.orders WHERE customer_id = 3 AND status = 'PENDING' AND order_at > CAST('2026-12-01 00:00:00 +08:00' AS datetimeoffset)) AS new_order_total;
\rollback

\echo '### Q80-seed-check'
-- @R 第 8 章結束後 25 張表的列數必須等於 Seed（371 列）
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
