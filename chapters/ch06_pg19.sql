-- 《經典 SQL 一百題》第 6 章：樹狀階層、BOM 與防循環圖查詢（Q51–Q60）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：整章包在顯式 BEGIN; ... COMMIT; 內（唯讀查詢）
\x off
\timing off
BEGIN;


\echo '### Q51'
-- WITH RECURSIVE + SEARCH DEPTH FIRST BY（SQL 標準，PG 14+）：深度優先排序、縮排與路徑
WITH RECURSIVE t(emp_id, emp_name, manager_id, lvl, path) AS (
  SELECT emp_id, emp_name, manager_id, 1, '/' || emp_name::text FROM employees WHERE manager_id IS NULL
  UNION ALL
  SELECT e.emp_id, e.emp_name, e.manager_id, t.lvl + 1, t.path || '/' || e.emp_name
  FROM employees e JOIN t ON e.manager_id = t.emp_id
) SEARCH DEPTH FIRST BY emp_id SET ord
SELECT lvl, repeat('  ', lvl - 1) || emp_name AS org_chart, emp_id, path
FROM t ORDER BY ord;

\echo '### Q52'
-- 每位主管（含間接下屬）的人數與薪資總額：錨點把「每個人」都當成根
WITH RECURSIVE sub(root_id, emp_id, salary) AS (
  SELECT emp_id, emp_id, salary FROM employees
  UNION ALL
  SELECT s.root_id, e.emp_id, e.salary FROM employees e JOIN sub s ON e.manager_id = s.emp_id
)
SELECT s.root_id AS manager_id, m.emp_name AS manager_name,
       COUNT(*) - 1 AS reports, SUM(s.salary) - m.salary AS reports_salary, SUM(s.salary) AS team_cost
FROM sub s JOIN employees m ON m.emp_id = s.root_id
GROUP BY s.root_id, m.emp_name, m.salary
HAVING COUNT(*) > 1
ORDER BY s.root_id;

\echo '### Q53'
-- 葉節點（沒有下屬的人）與所在層級
WITH RECURSIVE t(emp_id, emp_name, lvl, path) AS (
  SELECT emp_id, emp_name, 1, '/' || emp_name::text FROM employees WHERE manager_id IS NULL
  UNION ALL
  SELECT e.emp_id, e.emp_name, t.lvl + 1, t.path || '/' || e.emp_name FROM employees e JOIN t ON e.manager_id = t.emp_id
)
SELECT emp_id, emp_name, lvl, path FROM t
WHERE NOT EXISTS (SELECT 1 FROM employees x WHERE x.manager_id = t.emp_id)
ORDER BY emp_id;

\echo '### Q53-depth'
WITH RECURSIVE t(root_id, emp_id, lvl) AS (
  SELECT emp_id, emp_id, 1 FROM employees WHERE manager_id IS NULL
  UNION ALL
  SELECT t.root_id, e.emp_id, t.lvl + 1 FROM employees e JOIN t ON e.manager_id = t.emp_id
)
SELECT root_id, COUNT(*) AS members, MAX(lvl) AS max_depth FROM t GROUP BY root_id ORDER BY root_id;

\echo '### Q54'
-- BOM 展開：沿路徑把 qty_per_parent 連乘，最後依「成品 × 葉零件」加總（共用零件 BOLT 會自動彙總）
WITH RECURSIVE x(top_part, part, qty) AS (
  SELECT b.parent_part, b.child_part, b.qty_per_parent::numeric FROM bom_edges b  -- PG 要求錨點與遞迴項型別完全一致
  WHERE NOT EXISTS (SELECT 1 FROM bom_edges p WHERE p.child_part = b.parent_part)
  UNION ALL
  SELECT x.top_part, b.child_part, x.qty * b.qty_per_parent FROM x JOIN bom_edges b ON b.parent_part = x.part
)
SELECT top_part, part AS leaf_part, SUM(qty) AS total_qty
FROM x WHERE NOT EXISTS (SELECT 1 FROM bom_edges c WHERE c.parent_part = x.part)
GROUP BY top_part, part
ORDER BY top_part, part;

\echo '### Q55'
-- Where-Used 反查：BOLT 被哪些組件直接或間接使用（往上爬）
WITH RECURSIVE u(assembly, lvl) AS (
  SELECT parent_part, 1 FROM bom_edges WHERE child_part = 'BOLT'
  UNION ALL
  SELECT b.parent_part, u.lvl + 1 FROM bom_edges b JOIN u ON b.child_part = u.assembly
)
SELECT assembly, MIN(lvl) AS min_level, MAX(lvl) AS max_level,
       CASE WHEN EXISTS (SELECT 1 FROM bom_edges c WHERE c.child_part = u.assembly) THEN 'N' ELSE 'Y' END AS is_top
FROM u GROUP BY assembly ORDER BY MIN(lvl), assembly;

\echo '### Q56'
-- 防循環走訪：CYCLE 子句（SQL 標準，PG 14+）自動在重訪時標記並停止
WITH RECURSIVE r(acct, hops) AS (
  SELECT to_acct, 1 FROM (SELECT DISTINCT from_acct, to_acct FROM transfers) e WHERE from_acct = 'A01'
  UNION ALL
  SELECT e.to_acct, r.hops + 1 FROM r JOIN (SELECT DISTINCT from_acct, to_acct FROM transfers) e ON e.from_acct = r.acct
) CYCLE acct SET is_cycle USING path
SELECT acct AS reached, MIN(hops) AS min_hops
FROM r WHERE NOT is_cycle
GROUP BY acct ORDER BY min_hops, acct;

\echo '### Q56-cycle-pg'
WITH RECURSIVE r(acct, hops) AS (
  SELECT to_acct, 1 FROM (SELECT DISTINCT from_acct, to_acct FROM transfers) e WHERE from_acct = 'A01'
  UNION ALL
  SELECT e.to_acct, r.hops + 1 FROM r JOIN (SELECT DISTINCT from_acct, to_acct FROM transfers) e ON e.from_acct = r.acct
) CYCLE acct SET is_cycle USING path
SELECT COUNT(*) FILTER (WHERE NOT is_cycle) AS normal_rows, COUNT(*) FILTER (WHERE is_cycle) AS cycle_rows,
       MIN(path::text) FILTER (WHERE is_cycle) AS sample_cycle_path
FROM r;

\echo '### Q57'
-- 3 跳循環轉帳 A → B → C → A：遞迴展開 3 層，最後一跳回到起點；a 取最小帳號去除旋轉重複
WITH RECURSIVE p(start_acct, acct, hops, path) AS (
  SELECT from_acct, to_acct, 1, ARRAY[from_acct, to_acct]::varchar[] FROM (SELECT DISTINCT from_acct, to_acct FROM transfers) e
  UNION ALL
  SELECT p.start_acct, e.to_acct, p.hops + 1, p.path || e.to_acct
  FROM p JOIN (SELECT DISTINCT from_acct, to_acct FROM transfers) e ON e.from_acct = p.acct
  WHERE p.hops < 3 AND (e.to_acct <> ALL (p.path) OR (p.hops = 2 AND e.to_acct = p.start_acct))
)
SELECT path[1] AS a_acct, path[2] AS b_acct, path[3] AS c_acct
FROM p
WHERE hops = 3 AND acct = start_acct AND path[1] < path[2] AND path[1] < path[3]
ORDER BY 1, 2, 3;

\echo '### Q57-chrono'
-- 洗錢偵測加嚴：三筆轉帳時間必須依序發生
SELECT t1.from_acct AS a_acct, t2.from_acct AS b_acct, t3.from_acct AS c_acct,
       t1.tx_id AS tx1, t2.tx_id AS tx2, t3.tx_id AS tx3, t1.amount AS amt1, t2.amount AS amt2, t3.amount AS amt3
FROM transfers t1
JOIN transfers t2 ON t2.from_acct = t1.to_acct AND t2.tx_at > t1.tx_at
JOIN transfers t3 ON t3.from_acct = t2.to_acct AND t3.to_acct = t1.from_acct AND t3.tx_at > t2.tx_at
ORDER BY t1.tx_at, t1.tx_id;

\echo '### Q57-pggql-pg'
-- pg_gql（ISO GQL 擴充）在本機叢集的可用狀態：本書資料庫刻意不安裝，維持純 SQL 對照
SELECT name, default_version, installed_version FROM pg_available_extensions WHERE name = 'pg_gql';

\echo '### Q58'
-- 最短跳數：SEARCH BREADTH FIRST 依層展開，取第一條抵達 A03 的路徑
WITH RECURSIVE p(acct, hops, path) AS (
  SELECT 'A04'::varchar, 0, ARRAY['A04']::varchar[]
  UNION ALL
  SELECT e.to_acct, p.hops + 1, p.path || e.to_acct
  FROM p JOIN (SELECT DISTINCT from_acct, to_acct FROM transfers) e ON e.from_acct = p.acct
  WHERE e.to_acct <> ALL (p.path) AND p.hops < 6
) SEARCH BREADTH FIRST BY acct SET ord
SELECT array_to_string(path, '->') AS route, hops
FROM p WHERE acct = 'A03'
ORDER BY hops, route
LIMIT 1;

\echo '### Q59'
-- 入度／出度（不同交易對手數）與金額
SELECT a.account_id,
       (SELECT COUNT(DISTINCT t.from_acct) FROM transfers t WHERE t.to_acct = a.account_id) AS in_degree,
       (SELECT COUNT(DISTINCT t.to_acct) FROM transfers t WHERE t.from_acct = a.account_id) AS out_degree,
       (SELECT COALESCE(SUM(t.amount), 0) FROM transfers t WHERE t.to_acct = a.account_id) AS in_amount,
       (SELECT COALESCE(SUM(t.amount), 0) FROM transfers t WHERE t.from_acct = a.account_id) AS out_amount
FROM accounts a ORDER BY a.account_id;

\echo '### Q59-common'
-- A03 與 A05 的共同鄰居（不分方向）
SELECT nb AS common_neighbor FROM (
  SELECT to_acct AS nb FROM transfers WHERE from_acct = 'A03' UNION SELECT from_acct FROM transfers WHERE to_acct = 'A03'
) x
INTERSECT
SELECT nb FROM (
  SELECT to_acct AS nb FROM transfers WHERE from_acct = 'A05' UNION SELECT from_acct FROM transfers WHERE to_acct = 'A05'
) y
ORDER BY 1;

\echo '### Q60'
-- 斷鏈影響：從 is_disrupted 供應商往下游展開
WITH RECURSIVE d(src, supplier_id, hops) AS (
  SELECT supplier_id, supplier_id, 0 FROM suppliers WHERE is_disrupted = TRUE
  UNION ALL
  SELECT d.src, l.to_supplier, d.hops + 1 FROM d JOIN supply_links l ON l.from_supplier = d.supplier_id
)
SELECT d.supplier_id, s.supplier_name, MIN(d.hops) AS min_hops,
       string_agg(DISTINCT d.src, ',' ORDER BY d.src) AS disrupted_sources
FROM d JOIN suppliers s USING (supplier_id)
WHERE d.hops > 0
GROUP BY d.supplier_id, s.supplier_name
ORDER BY min_hops, d.supplier_id;

\echo '### Q60-longest'
-- 到品牌商 S08 的最長累計前置天數路徑（關鍵路徑）
WITH RECURSIVE p(supplier_id, path, total_days, hops) AS (
  SELECT s.supplier_id, s.supplier_id::text, 0, 0 FROM suppliers s
  WHERE NOT EXISTS (SELECT 1 FROM supply_links l WHERE l.to_supplier = s.supplier_id)
  UNION ALL
  SELECT l.to_supplier, p.path || '->' || l.to_supplier, p.total_days + l.lead_days, p.hops + 1
  FROM p JOIN supply_links l ON l.from_supplier = p.supplier_id
)
SELECT path, total_days, hops FROM p WHERE supplier_id = 'S08'
ORDER BY total_days DESC, path
FETCH FIRST 3 ROWS ONLY;

COMMIT;
