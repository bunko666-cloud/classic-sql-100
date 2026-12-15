\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 10 章（T-SQL / Babelfish 版）：綜合實戰魔王題（Q91–Q100）
-- 全章唯讀（除了章尾額外的全文檢索嘗試用 \begin ... \rollback）；Seed 不被改動，章末 Q100-seed-check 驗證。
\echo '### Q91'
-- @R VALUES 不能直接當 CTE 本體 -> SELECT * FROM (VALUES ...) v(...)；IS DISTINCT FROM 不支援 -> 手寫 NULL 安全比較
WITH ledger AS (
  SELECT order_id, total_amount AS amt FROM shop.orders
  WHERE status IN ('PAID', 'SHIPPED') AND order_at >= CAST('2026-06-01 00:00:00 +08:00' AS datetimeoffset) AND order_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset)),
gateway AS (SELECT * FROM (VALUES (1015, 3680.00), (1016, 11480.00), (1017, 1290.00), (1018, 890.00), (1019, 3890.00), (1021, 1380.00), (1022, 5960.00), (1023, 3490.00), (1024, 2270.00)) v(order_id, amt)),
recon AS (
  SELECT COALESCE(l.order_id, g.order_id) AS order_id, l.amt AS ledger_amt, g.amt AS gateway_amt,
         CASE WHEN g.order_id IS NULL THEN 'MISSING_AT_GATEWAY'
              WHEN l.order_id IS NULL THEN 'EXTRA_AT_GATEWAY'
              WHEN (l.amt <> g.amt OR (l.amt IS NULL AND g.amt IS NOT NULL) OR (l.amt IS NOT NULL AND g.amt IS NULL)) THEN 'AMOUNT_DIFF' ELSE 'OK' END AS recon_status,
         COALESCE(g.amt, 0) - COALESCE(l.amt, 0) AS diff
  FROM ledger l FULL OUTER JOIN gateway g ON g.order_id = l.order_id)
SELECT r.order_id, r.recon_status, r.ledger_amt, r.gateway_amt, r.diff, o.status AS order_status
FROM recon r LEFT JOIN shop.orders o ON o.order_id = r.order_id
WHERE r.recon_status <> 'OK' ORDER BY r.recon_status, r.order_id;
\echo '### Q91-summary'
-- @R
WITH ledger AS (
  SELECT order_id, total_amount AS amt FROM shop.orders
  WHERE status IN ('PAID', 'SHIPPED') AND order_at >= CAST('2026-06-01 00:00:00 +08:00' AS datetimeoffset) AND order_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset)),
gateway AS (SELECT * FROM (VALUES (1015, 3680.00), (1016, 11480.00), (1017, 1290.00), (1018, 890.00), (1019, 3890.00), (1021, 1380.00), (1022, 5960.00), (1023, 3490.00), (1024, 2270.00)) v(order_id, amt)),
recon AS (
  SELECT CASE WHEN g.order_id IS NULL THEN 'MISSING_AT_GATEWAY' WHEN l.order_id IS NULL THEN 'EXTRA_AT_GATEWAY'
              WHEN (l.amt <> g.amt OR (l.amt IS NULL AND g.amt IS NOT NULL) OR (l.amt IS NOT NULL AND g.amt IS NULL)) THEN 'AMOUNT_DIFF' ELSE 'OK' END AS recon_status,
         CAST(COALESCE(g.amt, 0) - COALESCE(l.amt, 0) AS decimal(18,2)) AS diff, l.amt AS ledger_amt, g.amt AS gateway_amt
  FROM ledger l FULL OUTER JOIN gateway g ON g.order_id = l.order_id)
SELECT COALESCE(recon_status, 'TOTAL') AS recon_group, COUNT(*) AS n, COALESCE(SUM(ledger_amt), 0) AS ledger_sum,
       COALESCE(SUM(gateway_amt), 0) AS gateway_sum, SUM(diff) AS net_diff
FROM recon GROUP BY ROLLUP (recon_status) ORDER BY GROUPING(recon_status), recon_status;

\echo '### Q92'
-- @R LATERAL -> CROSS APPLY；LIMIT 1 -> TOP (1)；NOT stackable -> stackable = 0；string_agg(ORDER BY) -> WITHIN GROUP；round 前先 CAST 避免 numeric(38,8) 溢位
WITH o AS (
  SELECT o.order_id, c.tier, o.total_amount AS amount FROM shop.orders o JOIN shop.customers c ON c.customer_id = o.customer_id
  WHERE o.order_id BETWEEN 1001 AND 1010 AND o.status IN ('PAID', 'SHIPPED')),
r AS (SELECT * FROM shop.promo_rules WHERE rule_name NOT LIKE N'停用%')
SELECT o.order_id, o.tier, o.amount, best.plan_name, best.pct,
       ROUND(CAST(o.amount * best.pct / 100 AS decimal(18,4)), 0) AS discount, o.amount - ROUND(CAST(o.amount * best.pct / 100 AS decimal(18,4)), 0) AS net_amount
FROM o
CROSS APPLY (
  SELECT TOP (1) plan_name, pct FROM (
    SELECT r.rule_name AS plan_name, CAST(r.discount_pct AS decimal(8,2)) AS pct, r.priority AS prio
    FROM r WHERE r.stackable = 0 AND o.amount >= r.min_amount
    UNION ALL
    SELECT STRING_AGG(r.rule_name, '+') WITHIN GROUP (ORDER BY r.priority, r.rule_id), CAST(SUM(r.discount_pct) AS decimal(8,2)), MIN(r.priority)
    FROM r WHERE r.stackable = 1 AND o.amount >= r.min_amount AND (r.rule_id <> 3 OR o.tier = 'VIP')
    HAVING COUNT(*) > 0
    UNION ALL
    SELECT N'無', CAST(0 AS decimal(8,2)), 999
  ) cand
  ORDER BY pct DESC, prio) best
ORDER BY o.order_id;

\echo '### Q93-alloc'
-- @R LEAST/GREATEST -> CASE；日期常值 DATE '..' -> CAST(.. AS date)
WITH batches AS (SELECT * FROM (VALUES ('B1', CAST('2026-01-01' AS date), 5, 1700), ('B2', CAST('2026-02-01' AS date), 4, 1800), ('B3', CAST('2026-03-01' AS date), 10, 1900)) v(batch_id, received, qty, unit_cost)),
ships AS (SELECT * FROM (VALUES ('S1', CAST('2026-01-10' AS date), 3, 2990), ('S2', CAST('2026-02-10' AS date), 4, 2990), ('S3', CAST('2026-03-10' AS date), 5, 2990)) v(ship_id, shipped, qty, unit_price)),
b AS (SELECT *, SUM(qty) OVER (ORDER BY received, batch_id) - qty AS lo, SUM(qty) OVER (ORDER BY received, batch_id) AS hi FROM batches),
s AS (SELECT *, SUM(qty) OVER (ORDER BY shipped, ship_id) - qty AS lo, SUM(qty) OVER (ORDER BY shipped, ship_id) AS hi FROM ships)
SELECT s.ship_id, b.batch_id, (CASE WHEN s.hi < b.hi THEN s.hi ELSE b.hi END) - (CASE WHEN s.lo > b.lo THEN s.lo ELSE b.lo END) AS alloc_qty, b.unit_cost
FROM s JOIN b ON b.lo < s.hi AND s.lo < b.hi
ORDER BY s.ship_id, b.batch_id;
\echo '### Q93'
-- @R
WITH batches AS (SELECT * FROM (VALUES ('B1', CAST('2026-01-01' AS date), 5, 1700), ('B2', CAST('2026-02-01' AS date), 4, 1800), ('B3', CAST('2026-03-01' AS date), 10, 1900)) v(batch_id, received, qty, unit_cost)),
ships AS (SELECT * FROM (VALUES ('S1', CAST('2026-01-10' AS date), 3, 2990), ('S2', CAST('2026-02-10' AS date), 4, 2990), ('S3', CAST('2026-03-10' AS date), 5, 2990)) v(ship_id, shipped, qty, unit_price)),
b AS (SELECT *, SUM(qty) OVER (ORDER BY received, batch_id) - qty AS lo, SUM(qty) OVER (ORDER BY received, batch_id) AS hi FROM batches),
s AS (SELECT *, SUM(qty) OVER (ORDER BY shipped, ship_id) - qty AS lo, SUM(qty) OVER (ORDER BY shipped, ship_id) AS hi FROM ships)
SELECT s.ship_id, s.qty, s.qty * s.unit_price AS revenue,
       SUM(((CASE WHEN s.hi < b.hi THEN s.hi ELSE b.hi END) - (CASE WHEN s.lo > b.lo THEN s.lo ELSE b.lo END)) * b.unit_cost) AS fifo_cost,
       s.qty * s.unit_price - SUM(((CASE WHEN s.hi < b.hi THEN s.hi ELSE b.hi END) - (CASE WHEN s.lo > b.lo THEN s.lo ELSE b.lo END)) * b.unit_cost) AS gross_profit
FROM s JOIN b ON b.lo < s.hi AND s.lo < b.hi
GROUP BY s.ship_id, s.qty, s.unit_price ORDER BY s.ship_id;

\echo '### Q94'
-- @R INTERVAL '1 hour' -> DATEADD(hour,1,..)；LATERAL -> CROSS APPLY；string_agg(DISTINCT ...) -> 先 SELECT DISTINCT 的衍生表再 STRING_AGG
WITH tx AS (
  SELECT tx_id, from_acct, to_acct, amount, tx_at FROM hierarchy.transfers
  UNION ALL
  SELECT * FROM (VALUES (101, N'A07', N'A03', CAST(60000.00 AS decimal(14,2)), CAST('2026-06-09 10:05:00 +08:00' AS datetimeoffset)),
                        (102, N'A07', N'A06', CAST(70000.00 AS decimal(14,2)), CAST('2026-06-09 10:20:00 +08:00' AS datetimeoffset)),
                        (103, N'A07', N'A08', CAST(80000.00 AS decimal(14,2)), CAST('2026-06-09 10:50:00 +08:00' AS datetimeoffset)),
                        (104, N'A07', N'A03', CAST(5000.00 AS decimal(14,2)), CAST('2026-06-09 11:30:00 +08:00' AS datetimeoffset)),
                        (105, N'A05', N'A03', CAST(30000.00 AS decimal(14,2)), CAST('2026-06-09 09:00:00 +08:00' AS datetimeoffset)),
                        (106, N'A05', N'A06', CAST(30000.00 AS decimal(14,2)), CAST('2026-06-09 11:30:00 +08:00' AS datetimeoffset))) v(tx_id, from_acct, to_acct, amount, tx_at)),
hr AS (SELECT tx.* FROM tx JOIN hierarchy.accounts a ON a.account_id = tx.to_acct WHERE a.risk_tier = 'HIGH')
SELECT h.from_acct, LEFT(CONVERT(varchar(19), h.tx_at, 120), 16) AS window_start, w.n_high_risk, w.total_amount, w.targets
FROM hr h
CROSS APPLY (
  SELECT COUNT(DISTINCT x.to_acct) AS n_high_risk, SUM(x.amount) AS total_amount,
         (SELECT STRING_AGG(d.to_acct, ',') WITHIN GROUP (ORDER BY d.to_acct) FROM (SELECT DISTINCT y.to_acct FROM hr y WHERE y.from_acct = h.from_acct AND y.tx_at >= h.tx_at AND y.tx_at < DATEADD(hour, 1, h.tx_at)) d) AS targets
  FROM hr x WHERE x.from_acct = h.from_acct AND x.tx_at >= h.tx_at AND x.tx_at < DATEADD(hour, 1, h.tx_at)) w
WHERE w.n_high_risk >= 3 AND w.total_amount >= 200000
ORDER BY h.from_acct, h.tx_at;

\echo '### Q95'
-- @R 遞迴 CTE 欄位型別固定、路徑字串需 CAST；FILTER -> COUNT(DISTINCT CASE ...)；加深度上限 depth < 12 當防呆（原題為 DAG，不影響結果）
WITH d(src, node, days, depth) AS (
  SELECT s.supplier_id, s.supplier_id, 0, 0 FROM hierarchy.suppliers s WHERE s.is_disrupted = 1
  UNION ALL
  SELECT d.src, l.to_supplier, d.days + l.lead_days, d.depth + 1
  FROM d JOIN hierarchy.supply_links l ON l.from_supplier = d.node WHERE d.depth < 12)
SELECT src AS disrupted, COUNT(DISTINCT CASE WHEN node <> src THEN node END) AS n_impacted,
       MAX(days) AS max_lead_days, COUNT(DISTINCT CASE WHEN node <> src THEN node END) * 10 + MAX(days) AS risk_score
FROM d GROUP BY src ORDER BY risk_score DESC, src;
\echo '### Q95-alternate'
-- @R 遞迴 CTE 只允許 UNION ALL（PG 的 UNION 去重做環路防護）-> 改 UNION ALL + 深度上限，最後用 SELECT DISTINCT；alt 加路徑字串與深度
WITH hit0(node, depth) AS (
  SELECT supplier_id, 0 FROM hierarchy.suppliers WHERE is_disrupted = 1
  UNION ALL
  SELECT l.to_supplier, hit0.depth + 1 FROM hit0 JOIN hierarchy.supply_links l ON l.from_supplier = hit0.node WHERE hit0.depth < 12),
hit AS (SELECT DISTINCT node FROM hit0),
alt(node, days, path, depth) AS (
  SELECT s.supplier_id, 0, CAST(s.supplier_id AS nvarchar(400)), 0 FROM hierarchy.suppliers s
  WHERE s.is_disrupted = 0 AND NOT EXISTS (SELECT 1 FROM hierarchy.supply_links l WHERE l.to_supplier = s.supplier_id)
  UNION ALL
  SELECT l.to_supplier, alt.days + l.lead_days, CAST(alt.path + N'->' + l.to_supplier AS nvarchar(400)), alt.depth + 1
  FROM alt JOIN hierarchy.supply_links l ON l.from_supplier = alt.node
  JOIN hierarchy.suppliers t ON t.supplier_id = l.to_supplier AND t.is_disrupted = 0 WHERE alt.depth < 12)
SELECT h.node AS impacted, CASE WHEN MIN(a.days) IS NULL THEN 'N' ELSE 'Y' END AS has_alternate,
       MIN(a.days) AS alt_min_days,
       (SELECT TOP (1) a2.path FROM alt a2 WHERE a2.node = h.node ORDER BY a2.days, a2.path) AS alt_path
FROM hit h LEFT JOIN alt a ON a.node = h.node
WHERE h.node NOT IN (SELECT supplier_id FROM hierarchy.suppliers WHERE is_disrupted = 1)
GROUP BY h.node ORDER BY h.node;

\echo '### Q96'
-- @R daterange / && / * / upper-lower -> 半開區間手算：重疊 a.from < b.to AND b.from < a.to；晚數 = DATEDIFF(day, 較晚起點, 較早終點)；valid_to 為 NULL = 無上限
WITH req AS (SELECT CAST('2026-07-20' AS date) AS d_from, CAST('2026-07-25' AS date) AS d_to),
free AS (
  SELECT r.* FROM booking.rooms r CROSS JOIN req
  WHERE NOT EXISTS (SELECT 1 FROM booking.reservations x WHERE x.room_id = r.room_id AND x.status IN ('CONFIRMED', 'HOLD') AND x.check_in < req.d_to AND req.d_from < x.check_out)),
seg AS (
  SELECT f.room_id, f.room_code, f.room_type, h.nightly_rate,
         DATEDIFF(day, CASE WHEN h.valid_from > req.d_from THEN h.valid_from ELSE req.d_from END,
                       CASE WHEN h.valid_to IS NULL OR h.valid_to > req.d_to THEN req.d_to ELSE h.valid_to END) AS nights
  FROM free f CROSS JOIN req JOIN booking.rate_history h ON h.room_id = f.room_id AND h.valid_from < req.d_to AND (h.valid_to IS NULL OR req.d_from < h.valid_to)),
priced AS (SELECT room_id, room_code, room_type, CAST(SUM(nights * nightly_rate) AS decimal(18,2)) AS gross, SUM(nights) AS priced_nights FROM seg GROUP BY room_id, room_code, room_type)
SELECT room_code, room_type, priced_nights, gross,
       CASE WHEN priced_nights >= 5 THEN ROUND(gross * 0.10, 0) ELSE 0 END AS stay_discount,
       gross - CASE WHEN priced_nights >= 5 THEN ROUND(gross * 0.10, 0) ELSE 0 END AS net_total,
       RANK() OVER (ORDER BY gross - CASE WHEN priced_nights >= 5 THEN ROUND(gross * 0.10, 0) ELSE 0 END) AS price_rank
FROM priced ORDER BY price_rank, room_code;

\echo '### Q97'
-- @R LEFT JOIN LATERAL ... LIMIT 1 -> OUTER APPLY (SELECT TOP (1) ...)；payload ? 'utm'（鍵存在，即使值為 null）-> EXISTS (SELECT 1 FROM OPENJSON(payload) WHERE [key] = 'utm')；#>> -> JSON_VALUE
SELECT o.order_id, o.customer_id, SUBSTRING(CONVERT(varchar(19), o.order_at, 120), 6, 11) AS order_at, t.event_id AS touch_event,
       COALESCE(JSON_VALUE(t.payload, '$.utm.source'), 'direct') AS source, JSON_VALUE(t.payload, '$.utm.campaign') AS campaign
FROM shop.orders o
OUTER APPLY (
  SELECT TOP (1) e.event_id, e.payload FROM events.app_events e
  WHERE e.user_id = o.customer_id AND EXISTS (SELECT 1 FROM OPENJSON(e.payload) j WHERE j.[key] = 'utm') AND e.occurred_at < o.order_at
  ORDER BY e.occurred_at DESC, e.event_id DESC) t
WHERE o.order_at >= CAST('2026-06-01 00:00:00 +08:00' AS datetimeoffset) AND o.order_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset) AND o.customer_id <= 6
ORDER BY o.order_id;
\echo '### Q97-summary'
-- @R
SELECT source, COUNT(*) AS orders, SUM(total_amount) AS revenue FROM (
  SELECT o.total_amount, COALESCE(JSON_VALUE(t.payload, '$.utm.source'), 'direct') AS source
  FROM shop.orders o
  OUTER APPLY (
    SELECT TOP (1) e.payload FROM events.app_events e
    WHERE e.user_id = o.customer_id AND EXISTS (SELECT 1 FROM OPENJSON(e.payload) j WHERE j.[key] = 'utm') AND e.occurred_at < o.order_at
    ORDER BY e.occurred_at DESC, e.event_id DESC) t
  WHERE o.order_at >= CAST('2026-06-01 00:00:00 +08:00' AS datetimeoffset) AND o.order_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset) AND o.customer_id <= 6) s
GROUP BY source ORDER BY revenue DESC, source;

\echo '### Q98'
-- @R regexp_count -> (LEN(x) - LEN(REPLACE(x, 'json', ''))) / 4；本資料庫預設大小寫不敏感，lower() 仍保留與 PG 對照
SELECT article_id, title,
       CASE WHEN lower(title) LIKE '%json%' THEN 3 ELSE 0 END + (LEN(lower(body)) - LEN(REPLACE(lower(body), 'json', ''))) / 4 AS score
FROM events.articles
WHERE lower(title) LIKE '%json%' OR lower(body) LIKE '%json%'
ORDER BY score DESC, article_id;
\echo '### Q98-fts-pg'
-- @P tsvector / ts_rank / ts_headline 為 PG 專屬；T-SQL 對應是 CONTAINS / FREETEXT（見 Q98-fulltext-attempt）
\echo '### Q98-trgm-pg'
-- @P pg_trgm（similarity、% 運算子）為 PG 擴充；T-SQL 無對應（SOUNDEX/DIFFERENCE 是另一種語意）
\echo '### Q98-fulltext-attempt'
-- @U 額外：SQL Server 的全文檢索要先 CREATE FULLTEXT CATALOG / INDEX；Babelfish 不支援
\begin
create fulltext catalog ft_cat as default
\g
\rollback

\echo '### Q99-before'
-- @R to_char -> CONVERT(120) 前 10 碼
SELECT c.customer_id,
       (SELECT COUNT(*) FROM shop.orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS n_orders,
       (SELECT SUM(o.total_amount) FROM shop.orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS spend,
       (SELECT LEFT(CONVERT(varchar(19), MAX(o.order_at), 120), 10) FROM shop.orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS last_order,
       (SELECT COUNT(*) FROM shop.order_items i JOIN shop.orders o ON o.order_id = i.order_id WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS n_items,
       (SELECT COUNT(*) + 1 FROM shop.customers c2
         WHERE (SELECT SUM(o2.total_amount) FROM shop.orders o2 WHERE o2.customer_id = c2.customer_id AND o2.status IN ('PAID', 'SHIPPED'))
             > (SELECT SUM(o3.total_amount) FROM shop.orders o3 WHERE o3.customer_id = c.customer_id AND o3.status IN ('PAID', 'SHIPPED'))) AS spend_rank
FROM shop.customers c
WHERE EXISTS (SELECT 1 FROM shop.orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED'))
ORDER BY spend_rank, c.customer_id;
\echo '### Q99-after'
-- @R SUM((SELECT COUNT(*) ...)) 在 T-SQL 不允許（聚合內含子查詢）-> 先把 order_items 依訂單彙總再 LEFT JOIN
WITH s AS (
  SELECT o.customer_id, COUNT(*) AS n_orders, SUM(o.total_amount) AS spend, MAX(o.order_at) AS last_at, SUM(COALESCE(i.n, 0)) AS n_items
  FROM shop.orders o LEFT JOIN (SELECT order_id, COUNT(*) AS n FROM shop.order_items GROUP BY order_id) i ON i.order_id = o.order_id
  WHERE o.status IN ('PAID', 'SHIPPED') GROUP BY o.customer_id)
SELECT customer_id, n_orders, spend, LEFT(CONVERT(varchar(19), last_at, 120), 10) AS last_order, n_items,
       RANK() OVER (ORDER BY spend DESC) AS spend_rank
FROM s ORDER BY spend_rank, customer_id;
\echo '### Q99-plan-pg'
-- @P EXPLAIN (ANALYZE, BUFFERS) 為 PG 專屬

\echo '### Q100'
-- @R date_trunc -> DATEFROMPARTS；FILTER -> SUM/COUNT(CASE)；jsonb_agg(jsonb_build_object ... ORDER BY) -> FOR JSON PATH（JSON_OBJECT 不支援）；字串陣列 -> STRING_AGG + STRING_ESCAPE；數字轉文字前先 CAST 成 decimal(6,1)
WITH m AS (
  SELECT DATEFROMPARTS(YEAR(order_at), MONTH(order_at), 1) AS mon,
         SUM(CASE WHEN status IN ('PAID', 'SHIPPED') THEN total_amount END) AS revenue,
         COUNT(CASE WHEN status IN ('PAID', 'SHIPPED') THEN 1 END) AS paid_orders,
         COUNT(*) AS all_orders,
         COUNT(CASE WHEN status = 'CANCELLED' THEN 1 END) AS cancelled
  FROM shop.orders GROUP BY DATEFROMPARTS(YEAR(order_at), MONTH(order_at), 1)),
cur AS (SELECT * FROM m WHERE mon = CAST('2026-06-01' AS date)),
prev AS (SELECT * FROM m WHERE mon = CAST('2026-05-01' AS date)),
yoy AS (SELECT * FROM m WHERE mon = CAST('2025-06-01' AS date)),
top3 AS (
  SELECT TOP (3) p.sku, SUM(i.qty) AS qty, CAST(SUM(i.qty * i.unit_price) AS int) AS revenue
  FROM shop.order_items i JOIN shop.orders o ON o.order_id = i.order_id JOIN shop.products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID', 'SHIPPED') AND o.order_at >= CAST('2026-06-01 00:00:00 +08:00' AS datetimeoffset) AND o.order_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset)
  GROUP BY p.sku ORDER BY SUM(i.qty * i.unit_price) DESC, p.sku),
alerts AS (
  SELECT CAST('CANCEL_RATE_' + CAST(CAST(ROUND(100.0 * cur.cancelled / cur.all_orders, 1) AS decimal(6,1)) AS varchar(10)) + '%' AS nvarchar(100)) AS msg FROM cur WHERE 1.0 * cur.cancelled / cur.all_orders > 0.05
  UNION ALL
  SELECT 'ERROR_EVENTS_' + CAST(COUNT(*) AS varchar(10)) FROM events.app_events WHERE event_type IN ('error', 'login_failed')
     AND occurred_at >= CAST('2026-06-01 00:00:00 +08:00' AS datetimeoffset) AND occurred_at < CAST('2026-07-01 00:00:00 +08:00' AS datetimeoffset) HAVING COUNT(*) > 0
  UNION ALL
  SELECT 'OUT_OF_STOCK_' + sku FROM shop.products WHERE is_active = 1 AND stock_qty = 0)
SELECT LEFT(CONVERT(varchar(10), cur.mon, 23), 7) AS period, CAST(cur.revenue AS int) AS revenue, CAST(prev.revenue AS int) AS prev_revenue,
       ROUND(CAST(100.0 * (cur.revenue - prev.revenue) / prev.revenue AS decimal(18,4)), 1) AS mom_pct,
       ROUND(CAST(100.0 * (cur.revenue - yoy.revenue) / NULLIF(yoy.revenue, 0) AS decimal(18,4)), 1) AS yoy_pct,
       cur.paid_orders, ROUND(CAST(cur.revenue / cur.paid_orders AS decimal(18,4)), 0) AS aov,
       (SELECT qty, sku, revenue FROM top3 ORDER BY revenue DESC, sku FOR JSON PATH) AS top3_json,
       (SELECT '[' + STRING_AGG('"' + STRING_ESCAPE(msg, 'json') + '"', ',') WITHIN GROUP (ORDER BY msg) + ']' FROM alerts) AS alerts_json
FROM cur CROSS JOIN prev LEFT JOIN yoy ON 1 = 1;

\echo '### Q100-seed-check'
-- @R 全書最後：25 張基礎表列數核對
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
\echo '### Q100-trgm-pg'
-- @P pg_extension / pg_trgm 為 PG 專屬
