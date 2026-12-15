\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 6 章（T-SQL / Babelfish 版）：樹狀階層、BOM 與防循環圖查詢（Q51–Q60）
-- Babelfish 忽略 OPTION (MAXRECURSION)，所有遞迴 CTE 一律在 WHERE 內手工加深度保護
\echo '### Q51'
-- @R WITH RECURSIVE ... SEARCH DEPTH FIRST BY 無對應 -> 遞迴時累積零補位的 sort key，最後 ORDER BY sort_key；repeat -> REPLICATE
WITH t AS (
  SELECT emp_id, emp_name, manager_id, 1 AS lvl, CAST(N'/' + emp_name AS nvarchar(400)) AS path,
         CAST(RIGHT('00000' + CAST(emp_id AS varchar(10)), 5) AS varchar(400)) AS ord
  FROM hierarchy.employees WHERE manager_id IS NULL
  UNION ALL
  SELECT e.emp_id, e.emp_name, e.manager_id, t.lvl + 1, CAST(t.path + N'/' + e.emp_name AS nvarchar(400)),
         CAST(t.ord + '.' + RIGHT('00000' + CAST(e.emp_id AS varchar(10)), 5) AS varchar(400))
  FROM hierarchy.employees e JOIN t ON e.manager_id = t.emp_id
  WHERE t.lvl < 20)
SELECT lvl, REPLICATE(N'  ', lvl - 1) + emp_name AS org_chart, emp_id, path
FROM t ORDER BY ord;

\echo '### Q52'
-- @R 去掉 RECURSIVE 關鍵字、加深度保護
WITH sub AS (
  SELECT emp_id AS root_id, emp_id, salary, 1 AS dep FROM hierarchy.employees
  UNION ALL
  SELECT s.root_id, e.emp_id, e.salary, s.dep + 1 FROM hierarchy.employees e JOIN sub s ON e.manager_id = s.emp_id WHERE s.dep < 20)
SELECT s.root_id AS manager_id, m.emp_name AS manager_name,
       COUNT(*) - 1 AS reports, SUM(s.salary) - m.salary AS reports_salary, SUM(s.salary) AS team_cost
FROM sub s JOIN hierarchy.employees m ON m.emp_id = s.root_id
GROUP BY s.root_id, m.emp_name, m.salary
HAVING COUNT(*) > 1
ORDER BY s.root_id;

\echo '### Q53'
-- @R 去掉 RECURSIVE、加深度保護（lvl < 20）
WITH t AS (
  SELECT emp_id, emp_name, 1 AS lvl, CAST(N'/' + emp_name AS nvarchar(400)) AS path FROM hierarchy.employees WHERE manager_id IS NULL
  UNION ALL
  SELECT e.emp_id, e.emp_name, t.lvl + 1, CAST(t.path + N'/' + e.emp_name AS nvarchar(400)) FROM hierarchy.employees e JOIN t ON e.manager_id = t.emp_id WHERE t.lvl < 20)
SELECT emp_id, emp_name, lvl, path FROM t
WHERE NOT EXISTS (SELECT 1 FROM hierarchy.employees x WHERE x.manager_id = t.emp_id)
ORDER BY emp_id;

\echo '### Q53-depth'
-- @R 同上
WITH t AS (
  SELECT emp_id AS root_id, emp_id, 1 AS lvl FROM hierarchy.employees WHERE manager_id IS NULL
  UNION ALL
  SELECT t.root_id, e.emp_id, t.lvl + 1 FROM hierarchy.employees e JOIN t ON e.manager_id = t.emp_id WHERE t.lvl < 20)
SELECT root_id, COUNT(*) AS members, MAX(lvl) AS max_depth FROM t GROUP BY root_id ORDER BY root_id;

\echo '### Q54'
-- @R ::numeric -> CAST(... AS decimal(18,4))（T-SQL 同樣要求錨點與遞迴項型別一致）；加深度保護
WITH x AS (
  SELECT b.parent_part AS top_part, b.child_part AS part, CAST(b.qty_per_parent AS decimal(18,4)) AS qty, 1 AS dep FROM hierarchy.bom_edges b
  WHERE NOT EXISTS (SELECT 1 FROM hierarchy.bom_edges p WHERE p.child_part = b.parent_part)
  UNION ALL
  SELECT x.top_part, b.child_part, CAST(x.qty * b.qty_per_parent AS decimal(18,4)), x.dep + 1 FROM x JOIN hierarchy.bom_edges b ON b.parent_part = x.part WHERE x.dep < 20)
SELECT top_part, part AS leaf_part, SUM(qty) AS total_qty
FROM x WHERE NOT EXISTS (SELECT 1 FROM hierarchy.bom_edges c WHERE c.parent_part = x.part)
GROUP BY top_part, part
ORDER BY top_part, part;

\echo '### Q55'
-- @R 去掉 RECURSIVE、加深度保護
WITH u AS (
  SELECT parent_part AS assembly, 1 AS lvl FROM hierarchy.bom_edges WHERE child_part = 'BOLT'
  UNION ALL
  SELECT b.parent_part, u.lvl + 1 FROM hierarchy.bom_edges b JOIN u ON b.child_part = u.assembly WHERE u.lvl < 20)
SELECT assembly, MIN(lvl) AS min_level, MAX(lvl) AS max_level,
       CASE WHEN EXISTS (SELECT 1 FROM hierarchy.bom_edges c WHERE c.child_part = u.assembly) THEN 'N' ELSE 'Y' END AS is_top
FROM u GROUP BY assembly ORDER BY MIN(lvl), assembly;

\echo '### Q56'
-- @R CYCLE ... SET is_cycle USING path 無對應 -> 手工維護 path 字串；重訪即標記 is_cycle 並不再往下展開
WITH e AS (SELECT DISTINCT from_acct, to_acct FROM hierarchy.transfers),
r AS (
  SELECT CAST(to_acct AS nvarchar(8)) AS acct, 1 AS hops, CAST('(' + to_acct + ')' AS nvarchar(400)) AS path, 0 AS is_cycle
  FROM e WHERE from_acct = 'A01'
  UNION ALL
  SELECT e.to_acct, r.hops + 1, CAST(r.path + ',(' + e.to_acct + ')' AS nvarchar(400)),
         CASE WHEN CHARINDEX('(' + e.to_acct + ')', r.path) > 0 THEN 1 ELSE 0 END
  FROM r JOIN e ON e.from_acct = r.acct
  WHERE r.is_cycle = 0 AND r.hops < 20)
SELECT acct AS reached, MIN(hops) AS min_hops
FROM r WHERE is_cycle = 0
GROUP BY acct ORDER BY min_hops, acct;

\echo '### Q56-cycle-pg'
-- @R 同上；COUNT(*) FILTER -> SUM(CASE)；path::text 的 PG 陣列格式 {(a),(b)} 以字串拼出
WITH e AS (SELECT DISTINCT from_acct, to_acct FROM hierarchy.transfers),
r AS (
  SELECT CAST(to_acct AS nvarchar(8)) AS acct, 1 AS hops, CAST('(' + to_acct + ')' AS nvarchar(400)) AS path, 0 AS is_cycle
  FROM e WHERE from_acct = 'A01'
  UNION ALL
  SELECT e.to_acct, r.hops + 1, CAST(r.path + ',(' + e.to_acct + ')' AS nvarchar(400)),
         CASE WHEN CHARINDEX('(' + e.to_acct + ')', r.path) > 0 THEN 1 ELSE 0 END
  FROM r JOIN e ON e.from_acct = r.acct
  WHERE r.is_cycle = 0 AND r.hops < 20)
SELECT SUM(CASE WHEN is_cycle = 0 THEN 1 ELSE 0 END) AS normal_rows, SUM(CASE WHEN is_cycle = 1 THEN 1 ELSE 0 END) AS cycle_rows,
       '{' + MIN(CASE WHEN is_cycle = 1 THEN path END) + '}' AS sample_cycle_path
FROM r;

\echo '### Q57'
-- @R 固定 3 跳的環不需遞迴 -> 三次自連接（DISTINCT 邊）；a 取最小帳號去旋轉重複
WITH e AS (SELECT DISTINCT from_acct, to_acct FROM hierarchy.transfers)
SELECT e1.from_acct AS a_acct, e1.to_acct AS b_acct, e2.to_acct AS c_acct
FROM e e1 JOIN e e2 ON e2.from_acct = e1.to_acct JOIN e e3 ON e3.from_acct = e2.to_acct AND e3.to_acct = e1.from_acct
WHERE e2.to_acct <> e1.from_acct AND e2.to_acct <> e1.to_acct AND e1.from_acct < e1.to_acct AND e1.from_acct < e2.to_acct
ORDER BY 1, 2, 3;

\echo '### Q57-chrono'
-- @S 三筆轉帳依時間先後，純 JOIN 語法相同
SELECT t1.from_acct AS a_acct, t2.from_acct AS b_acct, t3.from_acct AS c_acct,
       t1.tx_id AS tx1, t2.tx_id AS tx2, t3.tx_id AS tx3, t1.amount AS amt1, t2.amount AS amt2, t3.amount AS amt3
FROM hierarchy.transfers t1
JOIN hierarchy.transfers t2 ON t2.from_acct = t1.to_acct AND t2.tx_at > t1.tx_at
JOIN hierarchy.transfers t3 ON t3.from_acct = t2.to_acct AND t3.to_acct = t1.from_acct AND t3.tx_at > t2.tx_at
ORDER BY t1.tx_at, t1.tx_id;

\echo '### Q57-pggql-pg'
-- @P pg_available_extensions 為 PG 目錄（pg_gql 擴充檢查）

\echo '### Q58'
-- @R SEARCH BREADTH FIRST + LIMIT 1 -> 遞迴累積 path 字串、hops < 6 保護，最後 ORDER BY hops, route + TOP 1；array_to_string -> 直接拼 '->'；<> ALL (path) -> CHARINDEX = 0（帳號皆 3 碼，無歧義）
WITH e AS (SELECT DISTINCT from_acct, to_acct FROM hierarchy.transfers),
p AS (
  SELECT CAST('A04' AS nvarchar(8)) AS acct, 0 AS hops, CAST('A04' AS nvarchar(400)) AS path
  UNION ALL
  SELECT e.to_acct, p.hops + 1, CAST(p.path + '->' + e.to_acct AS nvarchar(400))
  FROM p JOIN e ON e.from_acct = p.acct
  WHERE CHARINDEX(e.to_acct, p.path) = 0 AND p.hops < 6)
SELECT TOP (1) path AS route, hops
FROM p WHERE acct = 'A03'
ORDER BY hops, path;

\echo '### Q59'
-- @S 相關純量子查詢，語法相同
SELECT a.account_id,
       (SELECT COUNT(DISTINCT t.from_acct) FROM hierarchy.transfers t WHERE t.to_acct = a.account_id) AS in_degree,
       (SELECT COUNT(DISTINCT t.to_acct) FROM hierarchy.transfers t WHERE t.from_acct = a.account_id) AS out_degree,
       (SELECT COALESCE(SUM(t.amount), 0) FROM hierarchy.transfers t WHERE t.to_acct = a.account_id) AS in_amount,
       (SELECT COALESCE(SUM(t.amount), 0) FROM hierarchy.transfers t WHERE t.from_acct = a.account_id) AS out_amount
FROM hierarchy.accounts a ORDER BY a.account_id;

\echo '### Q59-common'
-- @S INTERSECT 語法相同
SELECT nb AS common_neighbor FROM (
  SELECT to_acct AS nb FROM hierarchy.transfers WHERE from_acct = 'A03' UNION SELECT from_acct FROM hierarchy.transfers WHERE to_acct = 'A03'
) x
INTERSECT
SELECT nb FROM (
  SELECT to_acct AS nb FROM hierarchy.transfers WHERE from_acct = 'A05' UNION SELECT from_acct FROM hierarchy.transfers WHERE to_acct = 'A05'
) y
ORDER BY 1;

\echo '### Q60'
-- @R TRUE -> 1；去掉 RECURSIVE、加深度保護；string_agg(DISTINCT ... ORDER BY) -> 先 DISTINCT 再 STRING_AGG WITHIN GROUP
WITH d AS (
  SELECT supplier_id AS src, supplier_id, 0 AS hops FROM hierarchy.suppliers WHERE is_disrupted = 1
  UNION ALL
  SELECT d.src, l.to_supplier, d.hops + 1 FROM d JOIN hierarchy.supply_links l ON l.from_supplier = d.supplier_id WHERE d.hops < 20),
agg AS (SELECT supplier_id, MIN(hops) AS min_hops FROM d WHERE hops > 0 GROUP BY supplier_id),
srcs AS (SELECT supplier_id, STRING_AGG(src, ',') WITHIN GROUP (ORDER BY src) AS disrupted_sources
         FROM (SELECT DISTINCT supplier_id, src FROM d WHERE hops > 0) z GROUP BY supplier_id)
SELECT a.supplier_id, s.supplier_name, a.min_hops, x.disrupted_sources
FROM agg a JOIN hierarchy.suppliers s ON s.supplier_id = a.supplier_id JOIN srcs x ON x.supplier_id = a.supplier_id
ORDER BY a.min_hops, a.supplier_id;

\echo '### Q60-longest'
-- @R FETCH FIRST 3 ROWS ONLY -> TOP (3)（本題無並列問題）；去掉 RECURSIVE、加深度保護
WITH p AS (
  SELECT s.supplier_id, CAST(s.supplier_id AS nvarchar(400)) AS path, 0 AS total_days, 0 AS hops FROM hierarchy.suppliers s
  WHERE NOT EXISTS (SELECT 1 FROM hierarchy.supply_links l WHERE l.to_supplier = s.supplier_id)
  UNION ALL
  SELECT l.to_supplier, CAST(p.path + '->' + l.to_supplier AS nvarchar(400)), p.total_days + l.lead_days, p.hops + 1
  FROM p JOIN hierarchy.supply_links l ON l.from_supplier = p.supplier_id WHERE p.hops < 20)
SELECT TOP (3) path, total_days, hops FROM p WHERE supplier_id = 'S08'
ORDER BY total_days DESC, path;
