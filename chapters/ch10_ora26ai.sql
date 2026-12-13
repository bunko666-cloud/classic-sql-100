-- 《經典 SQL 一百題》第 10 章：綜合實戰魔王題（Q91–Q100）（Oracle AI Database 26ai Free）
-- 連線 classic_sql_100@FREEPDB1；全章唯讀（外部資料以 CTE 內嵌），計畫只看形狀
SET DEFINE OFF
SET SQLBLANKLINES ON
SET LINESIZE 220
SET PAGESIZE 200
SET FEEDBACK ON
SET TAB OFF
SET TRIMSPOOL ON
WHENEVER SQLERROR CONTINUE
ALTER SESSION SET TIME_ZONE = 'Asia/Taipei';
COLUMN recon_status FORMAT A18
COLUMN order_status FORMAT A12
COLUMN tier FORMAT A10
COLUMN plan_name FORMAT A24
COLUMN window_start FORMAT A16
COLUMN targets FORMAT A12
COLUMN alt_path FORMAT A26
COLUMN impacted FORMAT A8
COLUMN disrupted FORMAT A9
COLUMN room_type FORMAT A9
COLUMN order_at FORMAT A11
COLUMN source FORMAT A8
COLUMN campaign FORMAT A8
COLUMN title FORMAT A30
COLUMN tag FORMAT A12
COLUMN last_order FORMAT A10
COLUMN period FORMAT A7
COLUMN top3_json FORMAT A110
COLUMN alerts_json FORMAT A60
COLUMN table_name FORMAT A24
COLUMN plan_table_output FORMAT A100

PROMPT ### Q91
WITH ledger AS (
  SELECT order_id, total_amount AS amt FROM orders
  WHERE status IN ('PAID', 'SHIPPED') AND order_at >= TIMESTAMP '2026-06-01 00:00:00 +08:00' AND order_at < TIMESTAMP '2026-07-01 00:00:00 +08:00'),
gateway AS (
  SELECT 1015 AS order_id, 3680 AS amt FROM dual UNION ALL
  SELECT 1016, 11480 FROM dual UNION ALL
  SELECT 1017, 1290 FROM dual UNION ALL
  SELECT 1018, 890 FROM dual UNION ALL
  SELECT 1019, 3890 FROM dual UNION ALL
  SELECT 1021, 1380 FROM dual UNION ALL
  SELECT 1022, 5960 FROM dual UNION ALL
  SELECT 1023, 3490 FROM dual UNION ALL
  SELECT 1024, 2270 FROM dual),
recon AS (
  SELECT COALESCE(l.order_id, g.order_id) AS order_id, l.amt AS ledger_amt, g.amt AS gateway_amt,
         CASE WHEN g.order_id IS NULL THEN 'MISSING_AT_GATEWAY'
              WHEN l.order_id IS NULL THEN 'EXTRA_AT_GATEWAY'
              WHEN DECODE(l.amt, g.amt, 0, 1) = 1 THEN 'AMOUNT_DIFF' ELSE 'OK' END AS recon_status,
         NVL(g.amt, 0) - NVL(l.amt, 0) AS diff
  FROM ledger l FULL OUTER JOIN gateway g ON g.order_id = l.order_id)
SELECT r.order_id, r.recon_status, r.ledger_amt, r.gateway_amt, r.diff, o.status AS order_status
FROM recon r LEFT JOIN orders o ON o.order_id = r.order_id
WHERE r.recon_status <> 'OK' ORDER BY r.recon_status, r.order_id;
PROMPT ### Q91-summary
WITH ledger AS (
  SELECT order_id, total_amount AS amt FROM orders
  WHERE status IN ('PAID', 'SHIPPED') AND order_at >= TIMESTAMP '2026-06-01 00:00:00 +08:00' AND order_at < TIMESTAMP '2026-07-01 00:00:00 +08:00'),
gateway AS (
  SELECT 1015 AS order_id, 3680 AS amt FROM dual UNION ALL
  SELECT 1016, 11480 FROM dual UNION ALL
  SELECT 1017, 1290 FROM dual UNION ALL
  SELECT 1018, 890 FROM dual UNION ALL
  SELECT 1019, 3890 FROM dual UNION ALL
  SELECT 1021, 1380 FROM dual UNION ALL
  SELECT 1022, 5960 FROM dual UNION ALL
  SELECT 1023, 3490 FROM dual UNION ALL
  SELECT 1024, 2270 FROM dual),
recon AS (
  SELECT CASE WHEN g.order_id IS NULL THEN 'MISSING_AT_GATEWAY' WHEN l.order_id IS NULL THEN 'EXTRA_AT_GATEWAY'
              WHEN DECODE(l.amt, g.amt, 0, 1) = 1 THEN 'AMOUNT_DIFF' ELSE 'OK' END AS recon_status,
         NVL(g.amt, 0) - NVL(l.amt, 0) AS diff, l.amt AS ledger_amt, g.amt AS gateway_amt
  FROM ledger l FULL OUTER JOIN gateway g ON g.order_id = l.order_id)
SELECT NVL(recon_status, 'TOTAL') AS recon_group, COUNT(*) AS n, NVL(SUM(ledger_amt), 0) AS ledger_sum,
       NVL(SUM(gateway_amt), 0) AS gateway_sum, SUM(diff) AS net_diff
FROM recon GROUP BY ROLLUP (recon_status) ORDER BY GROUPING(recon_status), recon_status;

PROMPT ### Q92
-- CROSS APPLY：每張訂單各自評估候選方案，取折扣最大者
WITH o AS (
  SELECT o.order_id, c.tier, o.total_amount AS amount FROM orders o JOIN customers c ON c.customer_id = o.customer_id
  WHERE o.order_id BETWEEN 1001 AND 1010 AND o.status IN ('PAID', 'SHIPPED')),
r AS (SELECT * FROM promo_rules WHERE rule_name NOT LIKE '停用%')
SELECT o.order_id, o.tier, o.amount, best.plan_name, best.pct,
       ROUND(o.amount * best.pct / 100, 0) AS discount, o.amount - ROUND(o.amount * best.pct / 100, 0) AS net_amount
FROM o
CROSS APPLY (
  SELECT plan_name, pct FROM (
    SELECT r.rule_name AS plan_name, r.discount_pct AS pct, r.priority AS prio
    FROM r WHERE NOT r.stackable AND o.amount >= r.min_amount
    UNION ALL
    SELECT LISTAGG(r.rule_name, '+') WITHIN GROUP (ORDER BY r.priority, r.rule_id), SUM(r.discount_pct), MIN(r.priority)
    FROM r WHERE r.stackable AND o.amount >= r.min_amount AND (r.rule_id <> 3 OR o.tier = 'VIP')
    HAVING COUNT(*) > 0
    UNION ALL
    SELECT '無', 0, 999 FROM dual
  ) ORDER BY pct DESC, prio FETCH FIRST 1 ROW ONLY) best
ORDER BY o.order_id;

PROMPT ### Q93-alloc
WITH batches AS (
  SELECT 'B1' AS batch_id, DATE '2026-01-01' AS received, 5 AS qty, 1700 AS unit_cost FROM dual UNION ALL
  SELECT 'B2', DATE '2026-02-01', 4, 1800 FROM dual UNION ALL
  SELECT 'B3', DATE '2026-03-01', 10, 1900 FROM dual),
ships AS (
  SELECT 'S1' AS ship_id, DATE '2026-01-10' AS shipped, 3 AS qty, 2990 AS unit_price FROM dual UNION ALL
  SELECT 'S2', DATE '2026-02-10', 4, 2990 FROM dual UNION ALL
  SELECT 'S3', DATE '2026-03-10', 5, 2990 FROM dual),
b AS (SELECT x.*, SUM(qty) OVER (ORDER BY received, batch_id) - qty AS lo, SUM(qty) OVER (ORDER BY received, batch_id) AS hi FROM batches x),
s AS (SELECT y.*, SUM(qty) OVER (ORDER BY shipped, ship_id) - qty AS lo, SUM(qty) OVER (ORDER BY shipped, ship_id) AS hi FROM ships y)
SELECT s.ship_id, b.batch_id, LEAST(s.hi, b.hi) - GREATEST(s.lo, b.lo) AS alloc_qty, b.unit_cost
FROM s JOIN b ON b.lo < s.hi AND s.lo < b.hi
ORDER BY s.ship_id, b.batch_id;
PROMPT ### Q93
WITH batches AS (
  SELECT 'B1' AS batch_id, DATE '2026-01-01' AS received, 5 AS qty, 1700 AS unit_cost FROM dual UNION ALL
  SELECT 'B2', DATE '2026-02-01', 4, 1800 FROM dual UNION ALL
  SELECT 'B3', DATE '2026-03-01', 10, 1900 FROM dual),
ships AS (
  SELECT 'S1' AS ship_id, DATE '2026-01-10' AS shipped, 3 AS qty, 2990 AS unit_price FROM dual UNION ALL
  SELECT 'S2', DATE '2026-02-10', 4, 2990 FROM dual UNION ALL
  SELECT 'S3', DATE '2026-03-10', 5, 2990 FROM dual),
b AS (SELECT x.*, SUM(qty) OVER (ORDER BY received, batch_id) - qty AS lo, SUM(qty) OVER (ORDER BY received, batch_id) AS hi FROM batches x),
s AS (SELECT y.*, SUM(qty) OVER (ORDER BY shipped, ship_id) - qty AS lo, SUM(qty) OVER (ORDER BY shipped, ship_id) AS hi FROM ships y)
SELECT s.ship_id, s.qty, s.qty * s.unit_price AS revenue,
       SUM((LEAST(s.hi, b.hi) - GREATEST(s.lo, b.lo)) * b.unit_cost) AS fifo_cost,
       s.qty * s.unit_price - SUM((LEAST(s.hi, b.hi) - GREATEST(s.lo, b.lo)) * b.unit_cost) AS gross_profit
FROM s JOIN b ON b.lo < s.hi AND s.lo < b.hi
GROUP BY s.ship_id, s.qty, s.unit_price ORDER BY s.ship_id;

PROMPT ### Q94
WITH tx AS (
  SELECT tx_id, from_acct, to_acct, amount, tx_at FROM transfers
  UNION ALL SELECT 101, 'A07', 'A03', 60000, TIMESTAMP '2026-06-09 10:05:00 +08:00' FROM dual UNION ALL
  SELECT 102, 'A07', 'A06', 70000, TIMESTAMP '2026-06-09 10:20:00 +08:00' FROM dual UNION ALL
  SELECT 103, 'A07', 'A08', 80000, TIMESTAMP '2026-06-09 10:50:00 +08:00' FROM dual UNION ALL
  SELECT 104, 'A07', 'A03', 5000, TIMESTAMP '2026-06-09 11:30:00 +08:00' FROM dual UNION ALL
  SELECT 105, 'A05', 'A03', 30000, TIMESTAMP '2026-06-09 09:00:00 +08:00' FROM dual UNION ALL
  SELECT 106, 'A05', 'A06', 30000, TIMESTAMP '2026-06-09 11:30:00 +08:00' FROM dual),
hr AS (SELECT tx.* FROM tx JOIN accounts a ON a.account_id = tx.to_acct WHERE a.risk_tier = 'HIGH')
SELECT h.from_acct, TO_CHAR(h.tx_at, 'YYYY-MM-DD HH24:MI') AS window_start, w.n_high_risk, w.total_amount, w.targets
FROM hr h
CROSS APPLY (
  SELECT COUNT(DISTINCT x.to_acct) AS n_high_risk, SUM(x.amount) AS total_amount,
         LISTAGG(DISTINCT x.to_acct, ',') WITHIN GROUP (ORDER BY x.to_acct) AS targets
  FROM hr x WHERE x.from_acct = h.from_acct AND x.tx_at >= h.tx_at AND x.tx_at < h.tx_at + INTERVAL '1' HOUR) w
WHERE w.n_high_risk >= 3 AND w.total_amount >= 200000
ORDER BY h.from_acct, h.tx_at;

PROMPT ### Q95
WITH d (src, node, days, path) AS (
  SELECT s.supplier_id, s.supplier_id, 0, CAST(s.supplier_id AS VARCHAR2(200)) FROM suppliers s WHERE s.is_disrupted
  UNION ALL
  SELECT d.src, l.to_supplier, d.days + l.lead_days, d.path || '->' || l.to_supplier
  FROM d JOIN supply_links l ON l.from_supplier = d.node)
SELECT src AS disrupted, COUNT(DISTINCT CASE WHEN node <> src THEN node END) AS n_impacted,
       MAX(days) AS max_lead_days, COUNT(DISTINCT CASE WHEN node <> src THEN node END) * 10 + MAX(days) AS risk_score
FROM d GROUP BY src ORDER BY risk_score DESC, src;
PROMPT ### Q95-alternate
WITH hit (node) AS (
  SELECT supplier_id FROM suppliers WHERE is_disrupted
  UNION ALL
  SELECT l.to_supplier FROM hit JOIN supply_links l ON l.from_supplier = hit.node),
alt (node, days, path) AS (
  SELECT s.supplier_id, 0, CAST(s.supplier_id AS VARCHAR2(200)) FROM suppliers s
  WHERE NOT s.is_disrupted AND NOT EXISTS (SELECT 1 FROM supply_links l WHERE l.to_supplier = s.supplier_id)
  UNION ALL
  SELECT l.to_supplier, alt.days + l.lead_days, alt.path || '->' || l.to_supplier
  FROM alt JOIN supply_links l ON l.from_supplier = alt.node
  JOIN suppliers t ON t.supplier_id = l.to_supplier AND NOT t.is_disrupted),
h AS (SELECT DISTINCT node FROM hit WHERE node NOT IN (SELECT supplier_id FROM suppliers WHERE is_disrupted))
SELECT h.node AS impacted, CASE WHEN MIN(a.days) IS NULL THEN 'N' ELSE 'Y' END AS has_alternate,
       MIN(a.days) AS alt_min_days,
       MIN(a.path) KEEP (DENSE_RANK FIRST ORDER BY a.days, a.path) AS alt_path
FROM h LEFT JOIN alt a ON a.node = h.node
GROUP BY h.node ORDER BY h.node;

PROMPT ### Q96
-- 沒有區間型別：重疊 = a.起 < b.迄 AND b.起 < a.迄；交集夜數 = LEAST(迄) - GREATEST(起)
WITH req AS (SELECT DATE '2026-07-20' AS ci, DATE '2026-07-25' AS co FROM dual),
free AS (
  SELECT r.* FROM rooms r, req
  WHERE NOT EXISTS (SELECT 1 FROM reservations x WHERE x.room_id = r.room_id AND x.status IN ('CONFIRMED', 'HOLD')
                    AND x.check_in < req.co AND req.ci < x.check_out)),
priced AS (
  SELECT f.room_id, f.room_code, f.room_type,
         SUM((LEAST(req.co, NVL(h.valid_to, DATE '9999-12-31')) - GREATEST(req.ci, h.valid_from)) * h.nightly_rate) AS gross,
         SUM(LEAST(req.co, NVL(h.valid_to, DATE '9999-12-31')) - GREATEST(req.ci, h.valid_from)) AS priced_nights
  FROM free f CROSS JOIN req JOIN rate_history h ON h.room_id = f.room_id
       AND h.valid_from < req.co AND req.ci < NVL(h.valid_to, DATE '9999-12-31')
  GROUP BY f.room_id, f.room_code, f.room_type)
SELECT room_code, room_type, priced_nights, gross,
       CASE WHEN priced_nights >= 5 THEN ROUND(gross * 0.10, 0) ELSE 0 END AS stay_discount,
       gross - CASE WHEN priced_nights >= 5 THEN ROUND(gross * 0.10, 0) ELSE 0 END AS net_total,
       RANK() OVER (ORDER BY gross - CASE WHEN priced_nights >= 5 THEN ROUND(gross * 0.10, 0) ELSE 0 END) AS price_rank
FROM priced ORDER BY price_rank, room_code;

PROMPT ### Q97
-- OUTER APPLY + JSON_EXISTS / JSON_VALUE：最近一次帶 utm 的事件
SELECT o.order_id, o.customer_id, TO_CHAR(o.order_at, 'MM-DD HH24:MI') AS order_at, t.event_id AS touch_event,
       NVL(JSON_VALUE(t.payload, '$.utm.source'), 'direct') AS source, JSON_VALUE(t.payload, '$.utm.campaign') AS campaign
FROM orders o
OUTER APPLY (
  SELECT e.event_id, e.payload FROM app_events e
  WHERE e.user_id = o.customer_id AND JSON_EXISTS(e.payload, '$.utm') AND e.occurred_at < o.order_at
  ORDER BY e.occurred_at DESC, e.event_id DESC FETCH FIRST 1 ROW ONLY) t
WHERE o.order_at >= TIMESTAMP '2026-06-01 00:00:00 +08:00' AND o.order_at < TIMESTAMP '2026-07-01 00:00:00 +08:00' AND o.customer_id <= 6
ORDER BY o.order_id;
PROMPT ### Q97-summary
SELECT source, COUNT(*) AS orders, SUM(total_amount) AS revenue FROM (
  SELECT o.total_amount, NVL(JSON_VALUE(t.payload, '$.utm.source'), 'direct') AS source
  FROM orders o
  OUTER APPLY (
  SELECT e.event_id, e.payload FROM app_events e
  WHERE e.user_id = o.customer_id AND JSON_EXISTS(e.payload, '$.utm') AND e.occurred_at < o.order_at
  ORDER BY e.occurred_at DESC, e.event_id DESC FETCH FIRST 1 ROW ONLY) t
  WHERE o.order_at >= TIMESTAMP '2026-06-01 00:00:00 +08:00' AND o.order_at < TIMESTAMP '2026-07-01 00:00:00 +08:00' AND o.customer_id <= 6)
GROUP BY source ORDER BY revenue DESC, source;

PROMPT ### Q98
SELECT article_id, title,
       CASE WHEN LOWER(title) LIKE '%json%' THEN 3 ELSE 0 END + REGEXP_COUNT(LOWER(body), 'json') AS score
FROM articles
WHERE LOWER(title) LIKE '%json%' OR LOWER(body) LIKE '%json%'
ORDER BY score DESC, article_id;
PROMPT ### Q98-fuzzy-ora
-- 拼字容錯：UTL_MATCH（Jaro-Winkler 相似度 0–100、編輯距離）對每個標籤評分
SELECT a.article_id, t.tag, UTL_MATCH.JARO_WINKLER_SIMILARITY(t.tag, 'postgress') AS jw_sim, UTL_MATCH.EDIT_DISTANCE(t.tag, 'postgress') AS edit_dist
FROM articles a, JSON_TABLE(a.tags, '$[*]' COLUMNS (tag VARCHAR2(30) PATH '$')) t
WHERE UTL_MATCH.JARO_WINKLER_SIMILARITY(t.tag, 'postgress') >= 85
ORDER BY jw_sim DESC, a.article_id;

PROMPT ### Q99-before
SELECT c.customer_id,
       (SELECT COUNT(*) FROM orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS n_orders,
       (SELECT SUM(o.total_amount) FROM orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS spend,
       (SELECT TO_CHAR(MAX(o.order_at), 'YYYY-MM-DD') FROM orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS last_order,
       (SELECT COUNT(*) FROM order_items i JOIN orders o ON o.order_id = i.order_id WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED')) AS n_items,
       (SELECT COUNT(*) + 1 FROM customers c2
         WHERE (SELECT SUM(o2.total_amount) FROM orders o2 WHERE o2.customer_id = c2.customer_id AND o2.status IN ('PAID', 'SHIPPED'))
             > (SELECT SUM(o3.total_amount) FROM orders o3 WHERE o3.customer_id = c.customer_id AND o3.status IN ('PAID', 'SHIPPED'))) AS spend_rank
FROM customers c
WHERE EXISTS (SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id AND o.status IN ('PAID', 'SHIPPED'))
ORDER BY spend_rank, c.customer_id;
PROMPT ### Q99-after
WITH s AS (
  SELECT o.customer_id, COUNT(*) AS n_orders, SUM(o.total_amount) AS spend, MAX(o.order_at) AS last_at,
         SUM((SELECT COUNT(*) FROM order_items i WHERE i.order_id = o.order_id)) AS n_items
  FROM orders o WHERE o.status IN ('PAID', 'SHIPPED') GROUP BY o.customer_id)
SELECT customer_id, n_orders, spend, TO_CHAR(last_at, 'YYYY-MM-DD') AS last_order, n_items,
       RANK() OVER (ORDER BY spend DESC) AS spend_rank
FROM s ORDER BY spend_rank, customer_id;
PROMPT ### Q99-plan-ora
EXPLAIN PLAN FOR SELECT c.customer_id,
       (SELECT COUNT(*) + 1 FROM customers c2
         WHERE (SELECT SUM(o2.total_amount) FROM orders o2 WHERE o2.customer_id = c2.customer_id AND o2.status IN ('PAID', 'SHIPPED'))
             > (SELECT SUM(o3.total_amount) FROM orders o3 WHERE o3.customer_id = c.customer_id AND o3.status IN ('PAID', 'SHIPPED'))) AS spend_rank
FROM customers c;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC'));
EXPLAIN PLAN FOR WITH s AS (SELECT customer_id, SUM(total_amount) AS spend FROM orders WHERE status IN ('PAID', 'SHIPPED') GROUP BY customer_id)
SELECT customer_id, RANK() OVER (ORDER BY spend DESC) AS spend_rank FROM s;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, NULL, 'BASIC'));

PROMPT ### Q100
-- 單句儀表板：條件聚合（Oracle 無 FILTER，用 CASE）+ JSON_ARRAYAGG 嵌入 Top 3 與警示（鍵順序對齊 PG jsonb 的排序）
WITH m AS (
  SELECT TRUNC(CAST(order_at AS DATE), 'MM') AS mon,
         SUM(CASE WHEN status IN ('PAID', 'SHIPPED') THEN total_amount END) AS revenue,
         COUNT(CASE WHEN status IN ('PAID', 'SHIPPED') THEN 1 END) AS paid_orders,
         COUNT(*) AS all_orders,
         COUNT(CASE WHEN status = 'CANCELLED' THEN 1 END) AS cancelled
  FROM orders GROUP BY TRUNC(CAST(order_at AS DATE), 'MM')),
cur AS (SELECT * FROM m WHERE mon = DATE '2026-06-01'),
prev AS (SELECT * FROM m WHERE mon = DATE '2026-05-01'),
yoy AS (SELECT * FROM m WHERE mon = DATE '2025-06-01'),
top3 AS (
  SELECT p.sku, SUM(i.qty) AS qty, SUM(i.qty * i.unit_price) AS revenue
  FROM order_items i JOIN orders o ON o.order_id = i.order_id JOIN products p ON p.product_id = i.product_id
  WHERE o.status IN ('PAID', 'SHIPPED') AND o.order_at >= TIMESTAMP '2026-06-01 00:00:00 +08:00' AND o.order_at < TIMESTAMP '2026-07-01 00:00:00 +08:00'
  GROUP BY p.sku ORDER BY revenue DESC, p.sku FETCH FIRST 3 ROWS ONLY),
alerts AS (
  SELECT 'CANCEL_RATE_' || TO_CHAR(ROUND(100 * cur.cancelled / cur.all_orders, 1), 'FM990.0') || '%' AS msg FROM cur WHERE cur.cancelled / cur.all_orders > 0.05
  UNION ALL
  SELECT 'ERROR_EVENTS_' || COUNT(*) FROM app_events WHERE event_type IN ('error', 'login_failed')
     AND occurred_at >= TIMESTAMP '2026-06-01 00:00:00 +08:00' AND occurred_at < TIMESTAMP '2026-07-01 00:00:00 +08:00' HAVING COUNT(*) > 0
  UNION ALL
  SELECT 'OUT_OF_STOCK_' || sku FROM products WHERE is_active AND stock_qty = 0)
SELECT TO_CHAR(cur.mon, 'YYYY-MM') AS period, cur.revenue AS revenue, prev.revenue AS prev_revenue,
       ROUND(100 * (cur.revenue - prev.revenue) / prev.revenue, 1) AS mom_pct,
       ROUND(100 * (cur.revenue - yoy.revenue) / NULLIF(yoy.revenue, 0), 1) AS yoy_pct,
       cur.paid_orders, ROUND(cur.revenue / cur.paid_orders, 0) AS aov,
       (SELECT JSON_SERIALIZE(JSON_ARRAYAGG(JSON_OBJECT('qty' VALUE qty, 'sku' VALUE sku, 'revenue' VALUE revenue) ORDER BY revenue DESC, sku RETURNING JSON)) FROM top3) AS top3_json,
       (SELECT JSON_SERIALIZE(JSON_ARRAYAGG(msg ORDER BY msg RETURNING JSON)) FROM alerts) AS alerts_json
FROM cur CROSS JOIN prev LEFT JOIN yoy ON 1 = 1;

PROMPT ### Q100-seed-check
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

EXIT
