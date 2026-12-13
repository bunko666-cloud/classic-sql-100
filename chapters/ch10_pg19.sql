-- 《經典 SQL 一百題》第 10 章：綜合實戰魔王題（Q91–Q100）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：整章在顯式 BEGIN; ... ROLLBACK; 內（Q98 的 CREATE EXTENSION pg_trgm 也隨 ROLLBACK 消失）
-- 題目所需的外部資料（金流商對帳檔、入庫批次、即時轉帳流水）以 CTE 內嵌，不改動 Seed
\x off
\timing off
BEGIN;

\echo '### Q91'
-- 金融三方對帳：帳本（6 月已付款／已出貨訂單）× 金流商清款檔（內嵌），FULL OUTER JOIN 找出缺單、多單、金額差
WITH ledger AS (
  SELECT order_id, total_amount AS amt FROM orders
  WHERE status IN ('PAID', 'SHIPPED') AND order_at >= TIMESTAMPTZ '2026-06-01 00:00:00+08' AND order_at < TIMESTAMPTZ '2026-07-01 00:00:00+08'),
gateway(order_id, amt) AS (VALUES (1015, 3680.00), (1016, 11480.00), (1017, 1290.00), (1018, 890.00), (1019, 3890.00),
                                  (1021, 1380.00), (1022, 5960.00), (1023, 3490.00), (1024, 2270.00)),
recon AS (
  SELECT COALESCE(l.order_id, g.order_id) AS order_id, l.amt AS ledger_amt, g.amt AS gateway_amt,
         CASE WHEN g.order_id IS NULL THEN 'MISSING_AT_GATEWAY'
              WHEN l.order_id IS NULL THEN 'EXTRA_AT_GATEWAY'
              WHEN l.amt IS DISTINCT FROM g.amt THEN 'AMOUNT_DIFF' ELSE 'OK' END AS recon_status,
         COALESCE(g.amt, 0) - COALESCE(l.amt, 0) AS diff
  FROM ledger l FULL OUTER JOIN gateway g ON g.order_id = l.order_id)
SELECT r.order_id, r.recon_status, r.ledger_amt, r.gateway_amt, r.diff, o.status AS order_status
FROM recon r LEFT JOIN orders o ON o.order_id = r.order_id
WHERE r.recon_status <> 'OK' ORDER BY r.recon_status, r.order_id;
\echo '### Q91-summary'
WITH ledger AS (
  SELECT order_id, total_amount AS amt FROM orders
  WHERE status IN ('PAID', 'SHIPPED') AND order_at >= TIMESTAMPTZ '2026-06-01 00:00:00+08' AND order_at < TIMESTAMPTZ '2026-07-01 00:00:00+08'),
gateway(order_id, amt) AS (VALUES (1015, 3680.00), (1016, 11480.00), (1017, 1290.00), (1018, 890.00), (1019, 3890.00),
                                  (1021, 1380.00), (1022, 5960.00), (1023, 3490.00), (1024, 2270.00)),
recon AS (
  SELECT CASE WHEN g.order_id IS NULL THEN 'MISSING_AT_GATEWAY' WHEN l.order_id IS NULL THEN 'EXTRA_AT_GATEWAY'
              WHEN l.amt IS DISTINCT FROM g.amt THEN 'AMOUNT_DIFF' ELSE 'OK' END AS recon_status,
         COALESCE(g.amt, 0) - COALESCE(l.amt, 0) AS diff, l.amt AS ledger_amt, g.amt AS gateway_amt
  FROM ledger l FULL OUTER JOIN gateway g ON g.order_id = l.order_id)
SELECT COALESCE(recon_status, 'TOTAL') AS recon_group, COUNT(*) AS n, COALESCE(SUM(ledger_amt), 0) AS ledger_sum,
       COALESCE(SUM(gateway_amt), 0) AS gateway_sum, SUM(diff) AS net_diff
FROM recon GROUP BY ROLLUP (recon_status) ORDER BY GROUPING(recon_status), recon_status;

\echo '### Q92'
-- 促銷規則引擎：互斥規則擇一 vs 可疊加規則全部相加，取折扣最大者（同折扣取優先序數字小者）；VIP 加碼只限 VIP；「停用」規則排除
WITH o AS (
  SELECT o.order_id, c.tier, o.total_amount AS amount FROM orders o JOIN customers c ON c.customer_id = o.customer_id
  WHERE o.order_id BETWEEN 1001 AND 1010 AND o.status IN ('PAID', 'SHIPPED')),
r AS (SELECT * FROM promo_rules WHERE rule_name NOT LIKE '停用%')
SELECT o.order_id, o.tier, o.amount, best.plan_name, best.pct,
       round(o.amount * best.pct / 100, 0) AS discount, o.amount - round(o.amount * best.pct / 100, 0) AS net_amount
FROM o
CROSS JOIN LATERAL (
  SELECT plan_name, pct FROM (
    SELECT r.rule_name AS plan_name, r.discount_pct AS pct, r.priority AS prio
    FROM r WHERE NOT r.stackable AND o.amount >= r.min_amount
    UNION ALL
    SELECT string_agg(r.rule_name, '+' ORDER BY r.priority, r.rule_id), SUM(r.discount_pct), MIN(r.priority)
    FROM r WHERE r.stackable AND o.amount >= r.min_amount AND (r.rule_id <> 3 OR o.tier = 'VIP')
    HAVING COUNT(*) > 0
    UNION ALL
    SELECT '無', 0, 999
  ) cand
  ORDER BY pct DESC, prio LIMIT 1) best
ORDER BY o.order_id;

\echo '### Q93-alloc'
-- FIFO 成本核銷：入庫批次與出貨各自算累計區間 [前累計, 累計)，兩區間的交集長度 = 該批次分配給該出貨的數量
WITH batches(batch_id, received, qty, unit_cost) AS (VALUES ('B1', DATE '2026-01-01', 5, 1700), ('B2', DATE '2026-02-01', 4, 1800), ('B3', DATE '2026-03-01', 10, 1900)),
ships(ship_id, shipped, qty, unit_price) AS (VALUES ('S1', DATE '2026-01-10', 3, 2990), ('S2', DATE '2026-02-10', 4, 2990), ('S3', DATE '2026-03-10', 5, 2990)),
b AS (SELECT *, SUM(qty) OVER (ORDER BY received, batch_id) - qty AS lo, SUM(qty) OVER (ORDER BY received, batch_id) AS hi FROM batches),
s AS (SELECT *, SUM(qty) OVER (ORDER BY shipped, ship_id) - qty AS lo, SUM(qty) OVER (ORDER BY shipped, ship_id) AS hi FROM ships)
SELECT s.ship_id, b.batch_id, LEAST(s.hi, b.hi) - GREATEST(s.lo, b.lo) AS alloc_qty, b.unit_cost
FROM s JOIN b ON b.lo < s.hi AND s.lo < b.hi
ORDER BY s.ship_id, b.batch_id;
\echo '### Q93'
WITH batches(batch_id, received, qty, unit_cost) AS (VALUES ('B1', DATE '2026-01-01', 5, 1700), ('B2', DATE '2026-02-01', 4, 1800), ('B3', DATE '2026-03-01', 10, 1900)),
ships(ship_id, shipped, qty, unit_price) AS (VALUES ('S1', DATE '2026-01-10', 3, 2990), ('S2', DATE '2026-02-10', 4, 2990), ('S3', DATE '2026-03-10', 5, 2990)),
b AS (SELECT *, SUM(qty) OVER (ORDER BY received, batch_id) - qty AS lo, SUM(qty) OVER (ORDER BY received, batch_id) AS hi FROM batches),
s AS (SELECT *, SUM(qty) OVER (ORDER BY shipped, ship_id) - qty AS lo, SUM(qty) OVER (ORDER BY shipped, ship_id) AS hi FROM ships)
SELECT s.ship_id, s.qty, s.qty * s.unit_price AS revenue,
       SUM((LEAST(s.hi, b.hi) - GREATEST(s.lo, b.lo)) * b.unit_cost) AS fifo_cost,
       s.qty * s.unit_price - SUM((LEAST(s.hi, b.hi) - GREATEST(s.lo, b.lo)) * b.unit_cost) AS gross_profit
FROM s JOIN b ON b.lo < s.hi AND s.lo < b.hi
GROUP BY s.ship_id, s.qty, s.unit_price ORDER BY s.ship_id;

\echo '### Q94'
-- 反洗錢：同一帳戶 1 小時內轉給 ≥ 3 個不同高風險帳戶、且總額 ≥ 200,000（Seed 轉帳 + 6/9 即時流水內嵌）
-- PG 的視窗函式不支援 COUNT(DISTINCT)，所以每筆高風險轉帳當「視窗起點」，用 LATERAL 往後看 1 小時
WITH tx AS (
  SELECT tx_id, from_acct, to_acct, amount, tx_at FROM transfers
  UNION ALL
  SELECT * FROM (VALUES (101, 'A07', 'A03', 60000.00, TIMESTAMPTZ '2026-06-09 10:05:00+08'),
                        (102, 'A07', 'A06', 70000.00, TIMESTAMPTZ '2026-06-09 10:20:00+08'),
                        (103, 'A07', 'A08', 80000.00, TIMESTAMPTZ '2026-06-09 10:50:00+08'),
                        (104, 'A07', 'A03', 5000.00, TIMESTAMPTZ '2026-06-09 11:30:00+08'),
                        (105, 'A05', 'A03', 30000.00, TIMESTAMPTZ '2026-06-09 09:00:00+08'),
                        (106, 'A05', 'A06', 30000.00, TIMESTAMPTZ '2026-06-09 11:30:00+08')) v(tx_id, from_acct, to_acct, amount, tx_at)),
hr AS (SELECT tx.* FROM tx JOIN accounts a ON a.account_id = tx.to_acct WHERE a.risk_tier = 'HIGH')
SELECT h.from_acct, to_char(h.tx_at, 'YYYY-MM-DD HH24:MI') AS window_start, w.n_high_risk, w.total_amount, w.targets
FROM hr h
CROSS JOIN LATERAL (
  SELECT COUNT(DISTINCT x.to_acct) AS n_high_risk, SUM(x.amount) AS total_amount,
         string_agg(DISTINCT x.to_acct, ',' ORDER BY x.to_acct) AS targets
  FROM hr x WHERE x.from_acct = h.from_acct AND x.tx_at >= h.tx_at AND x.tx_at < h.tx_at + INTERVAL '1 hour') w
WHERE w.n_high_risk >= 3 AND w.total_amount >= 200000
ORDER BY h.from_acct, h.tx_at;

\echo '### Q95'
-- 斷鏈風險評分：每個停工供應商波及的下游數、最長累計交期，風險分 = 波及數 × 10 + 最長交期
WITH RECURSIVE d(src, node, days, path) AS (
  SELECT s.supplier_id, s.supplier_id, 0, s.supplier_id::text FROM suppliers s WHERE s.is_disrupted
  UNION ALL
  SELECT d.src, l.to_supplier, d.days + l.lead_days, d.path || '->' || l.to_supplier
  FROM d JOIN supply_links l ON l.from_supplier = d.node)
SELECT src AS disrupted, COUNT(DISTINCT node) FILTER (WHERE node <> src) AS n_impacted,
       MAX(days) AS max_lead_days, COUNT(DISTINCT node) FILTER (WHERE node <> src) * 10 + MAX(days) AS risk_score
FROM d GROUP BY src ORDER BY risk_score DESC, src;
\echo '### Q95-alternate'
-- 替補路徑：受波及節點中，哪些仍能從「未停工的源頭」繞過所有停工節點而到達？最短替補交期多少？
WITH RECURSIVE hit(node) AS (
  SELECT supplier_id FROM suppliers WHERE is_disrupted
  UNION
  SELECT l.to_supplier FROM hit JOIN supply_links l ON l.from_supplier = hit.node),
alt(node, days, path) AS (
  SELECT s.supplier_id, 0, s.supplier_id::text FROM suppliers s
  WHERE NOT s.is_disrupted AND NOT EXISTS (SELECT 1 FROM supply_links l WHERE l.to_supplier = s.supplier_id)
  UNION ALL
  SELECT l.to_supplier, alt.days + l.lead_days, alt.path || '->' || l.to_supplier
  FROM alt JOIN supply_links l ON l.from_supplier = alt.node
  JOIN suppliers t ON t.supplier_id = l.to_supplier AND NOT t.is_disrupted)
SELECT h.node AS impacted, CASE WHEN MIN(a.days) IS NULL THEN 'N' ELSE 'Y' END AS has_alternate,
       MIN(a.days) AS alt_min_days,
       (SELECT a2.path FROM alt a2 WHERE a2.node = h.node ORDER BY a2.days, a2.path LIMIT 1) AS alt_path
FROM hit h LEFT JOIN alt a ON a.node = h.node
WHERE h.node NOT IN (SELECT supplier_id FROM suppliers WHERE is_disrupted)
GROUP BY h.node ORDER BY h.node;

\echo '### Q96'
-- 訂房一條龍：7/20 入住、7/25 退房（5 晚）→ 空房檢查（CONFIRMED／HOLD 皆佔房）→ 逐段費率交集計價 → 連住 ≥ 5 晚 9 折
WITH req AS (SELECT daterange(DATE '2026-07-20', DATE '2026-07-25') AS stay),
free AS (
  SELECT r.* FROM rooms r, req
  WHERE NOT EXISTS (SELECT 1 FROM reservations x WHERE x.room_id = r.room_id AND x.status IN ('CONFIRMED', 'HOLD') AND x.stay_period && req.stay)),
priced AS (
  SELECT f.room_id, f.room_code, f.room_type,
         SUM((upper(req.stay * daterange(h.valid_from, h.valid_to)) - lower(req.stay * daterange(h.valid_from, h.valid_to))) * h.nightly_rate) AS gross,
         SUM(upper(req.stay * daterange(h.valid_from, h.valid_to)) - lower(req.stay * daterange(h.valid_from, h.valid_to))) AS priced_nights
  FROM free f CROSS JOIN req JOIN rate_history h ON h.room_id = f.room_id AND daterange(h.valid_from, h.valid_to) && req.stay
  GROUP BY f.room_id, f.room_code, f.room_type)
SELECT room_code, room_type, priced_nights, gross,
       CASE WHEN priced_nights >= 5 THEN round(gross * 0.10, 0) ELSE 0 END AS stay_discount,
       gross - CASE WHEN priced_nights >= 5 THEN round(gross * 0.10, 0) ELSE 0 END AS net_total,
       RANK() OVER (ORDER BY gross - CASE WHEN priced_nights >= 5 THEN round(gross * 0.10, 0) ELSE 0 END) AS price_rank
FROM priced ORDER BY price_rank, room_code;

\echo '### Q97'
-- Last-Touch 歸因：每張 6 月訂單，找同一使用者在下單前「最後一次帶 utm 的事件」；utm 為 null 或沒有 = direct
SELECT o.order_id, o.customer_id, to_char(o.order_at, 'MM-DD HH24:MI') AS order_at, t.event_id AS touch_event,
       COALESCE(t.payload #>> '{utm,source}', 'direct') AS source, t.payload #>> '{utm,campaign}' AS campaign
FROM orders o
LEFT JOIN LATERAL (
  SELECT e.event_id, e.payload FROM app_events e
  WHERE e.user_id = o.customer_id AND e.payload ? 'utm' AND e.occurred_at < o.order_at
  ORDER BY e.occurred_at DESC, e.event_id DESC LIMIT 1) t ON TRUE
WHERE o.order_at >= TIMESTAMPTZ '2026-06-01 00:00:00+08' AND o.order_at < TIMESTAMPTZ '2026-07-01 00:00:00+08' AND o.customer_id <= 6
ORDER BY o.order_id;
\echo '### Q97-summary'
SELECT source, COUNT(*) AS orders, SUM(total_amount) AS revenue FROM (
  SELECT o.total_amount, COALESCE(t.payload #>> '{utm,source}', 'direct') AS source
  FROM orders o
  LEFT JOIN LATERAL (
    SELECT e.payload FROM app_events e
    WHERE e.user_id = o.customer_id AND e.payload ? 'utm' AND e.occurred_at < o.order_at
    ORDER BY e.occurred_at DESC, e.event_id DESC LIMIT 1) t ON TRUE
  WHERE o.order_at >= TIMESTAMPTZ '2026-06-01 00:00:00+08' AND o.order_at < TIMESTAMPTZ '2026-07-01 00:00:00+08' AND o.customer_id <= 6) s
GROUP BY source ORDER BY revenue DESC, source;

\echo '### Q98'
-- 可攜的加權關鍵字分數（雙引擎逐列比對）：標題命中 × 3 + 內文出現次數 × 1
SELECT article_id, title,
       CASE WHEN lower(title) LIKE '%json%' THEN 3 ELSE 0 END + regexp_count(lower(body), 'json') AS score
FROM articles
WHERE lower(title) LIKE '%json%' OR lower(body) LIKE '%json%'
ORDER BY score DESC, article_id;
\echo '### Q98-fts-pg'
-- PG 原生全文檢索：setweight 讓標題（A）權重高於內文（B），ts_rank 排序、ts_headline 高亮
SELECT article_id,
       round(ts_rank(setweight(to_tsvector('simple', title), 'A') || setweight(to_tsvector('simple', body), 'B'), to_tsquery('simple', 'json | sql'))::numeric, 4) AS rank,
       ts_headline('simple', title, to_tsquery('simple', 'json | sql'), 'StartSel=【, StopSel=】') AS highlight
FROM articles
WHERE search_tsv @@ to_tsquery('simple', 'json | sql')
ORDER BY rank DESC, article_id;
\echo '### Q98-trgm-pg'
-- 拼字容錯：pg_trgm 在本交易內安裝（CREATE EXTENSION 可交易，章末 ROLLBACK 即移除），對標籤找最像 'postgress' 的文章
CREATE EXTENSION IF NOT EXISTS pg_trgm;
SELECT a.article_id, t.tag, round(similarity(t.tag, 'postgress')::numeric, 3) AS trgm_sim
FROM articles a CROSS JOIN LATERAL unnest(a.tags) AS t(tag)
WHERE t.tag % 'postgress'
ORDER BY trgm_sim DESC, a.article_id;

\echo '### Q99-before'
-- 改寫前：5 個關聯子查詢（其中排名再巢狀 2 層），每位客戶重算一次彙總
SELECT c.customer_id,
       (SELECT COUNT(*) FROM orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS n_orders,
       (SELECT SUM(o.total_amount) FROM orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS spend,
       (SELECT to_char(MAX(o.order_at), 'YYYY-MM-DD') FROM orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS last_order,
       (SELECT COUNT(*) FROM order_items i JOIN orders o ON o.order_id = i.order_id WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS n_items,
       (SELECT COUNT(*) + 1 FROM customers c2
         WHERE (SELECT SUM(o2.total_amount) FROM orders o2 WHERE o2.customer_id = c2.customer_id AND o2.status IN ('PAID', 'SHIPPED'))
             > (SELECT SUM(o3.total_amount) FROM orders o3 WHERE o3.customer_id = c.customer_id AND o3.status IN ('PAID', 'SHIPPED'))) AS spend_rank
FROM customers c
WHERE EXISTS (SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED'))
ORDER BY spend_rank, c.customer_id;
\echo '### Q99-after'
-- 改寫後：單趟彙總 CTE + 視窗 RANK()
WITH s AS (
  SELECT o.customer_id, COUNT(*) AS n_orders, SUM(o.total_amount) AS spend, MAX(o.order_at) AS last_at,
         SUM((SELECT COUNT(*) FROM order_items i WHERE i.order_id = o.order_id)) AS n_items
  FROM orders o WHERE o.status IN ('PAID', 'SHIPPED') GROUP BY o.customer_id)
SELECT customer_id, n_orders, spend, to_char(last_at, 'YYYY-MM-DD') AS last_order, n_items,
       RANK() OVER (ORDER BY spend DESC) AS spend_rank
FROM s ORDER BY spend_rank, customer_id;
\echo '### Q99-plan-pg'
-- 計畫形狀與 Buffers（TIMING OFF、SUMMARY OFF：不印任何耗時，只看讀了多少個 8KB 頁）
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF, SUMMARY OFF)
SELECT c.customer_id,
       (SELECT COUNT(*) + 1 FROM customers c2
         WHERE (SELECT SUM(o2.total_amount) FROM orders o2 WHERE o2.customer_id = c2.customer_id AND o2.status IN ('PAID', 'SHIPPED'))
             > (SELECT SUM(o3.total_amount) FROM orders o3 WHERE o3.customer_id = c.customer_id AND o3.status IN ('PAID', 'SHIPPED'))) AS spend_rank
FROM customers c;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF, SUMMARY OFF)
WITH s AS (SELECT customer_id, SUM(total_amount) AS spend FROM orders WHERE status IN ('PAID', 'SHIPPED') GROUP BY customer_id)
SELECT customer_id, RANK() OVER (ORDER BY spend DESC) AS spend_rank FROM s;

\echo '### Q100'
-- 終極單句儀表板：本期（2026-06）、上期（2026-05）、去年同期（2025-06）、MoM／YoY、Top 3 商品 JSON、異常警示陣列，一趟回傳
WITH m AS (
  SELECT date_trunc('month', order_at)::date AS mon,
         SUM(total_amount) FILTER (WHERE status IN ('PAID', 'SHIPPED')) AS revenue,
         COUNT(*) FILTER (WHERE status IN ('PAID', 'SHIPPED')) AS paid_orders,
         COUNT(*) AS all_orders,
         COUNT(*) FILTER (WHERE status = 'CANCELLED') AS cancelled
  FROM orders GROUP BY 1),
cur AS (SELECT * FROM m WHERE mon = DATE '2026-06-01'),
prev AS (SELECT * FROM m WHERE mon = DATE '2026-05-01'),
yoy AS (SELECT * FROM m WHERE mon = DATE '2025-06-01'),
top3 AS (
  SELECT p.sku, SUM(i.qty) AS qty, SUM(i.qty * i.unit_price) AS revenue
  FROM order_items i JOIN orders o ON o.order_id = i.order_id JOIN products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID', 'SHIPPED') AND o.order_at >= TIMESTAMPTZ '2026-06-01 00:00:00+08' AND o.order_at < TIMESTAMPTZ '2026-07-01 00:00:00+08'
  GROUP BY p.sku ORDER BY revenue DESC, p.sku LIMIT 3),
alerts AS (
  SELECT 'CANCEL_RATE_' || round(100.0 * cur.cancelled / cur.all_orders, 1) || '%' AS msg FROM cur WHERE 1.0 * cur.cancelled / cur.all_orders > 0.05
  UNION ALL
  SELECT 'ERROR_EVENTS_' || COUNT(*) FROM app_events WHERE event_type IN ('error', 'login_failed')
     AND occurred_at >= TIMESTAMPTZ '2026-06-01 00:00:00+08' AND occurred_at < TIMESTAMPTZ '2026-07-01 00:00:00+08' HAVING COUNT(*) > 0
  UNION ALL
  SELECT 'OUT_OF_STOCK_' || sku FROM products WHERE is_active AND stock_qty = 0)
SELECT to_char(cur.mon, 'YYYY-MM') AS period, cur.revenue::int AS revenue, prev.revenue::int AS prev_revenue,
       round(100.0 * (cur.revenue - prev.revenue) / prev.revenue, 1) AS mom_pct,
       round(100.0 * (cur.revenue - yoy.revenue) / NULLIF(yoy.revenue, 0), 1) AS yoy_pct,
       cur.paid_orders, round(cur.revenue / cur.paid_orders, 0) AS aov,
       (SELECT jsonb_agg(jsonb_build_object('qty', qty, 'sku', sku, 'revenue', revenue::int) ORDER BY revenue DESC, sku) FROM top3) AS top3_json,
       (SELECT jsonb_agg(msg ORDER BY msg) FROM alerts) AS alerts_json
FROM cur CROSS JOIN prev LEFT JOIN yoy ON TRUE;

ROLLBACK;

\echo '### Q100-seed-check'
BEGIN;
-- 全書最後：25 張基礎表列數核對；pg_trgm 已隨 ROLLBACK 移除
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
SELECT COUNT(*) AS pg_trgm_installed FROM pg_extension WHERE extname = 'pg_trgm';
COMMIT;
