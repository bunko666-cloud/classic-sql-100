-- 《經典 SQL 一百題》第 6 章：樹狀階層、BOM 與防循環圖查詢（Q51–Q60）（Oracle AI Database 26ai Free）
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
COLUMN full_name FORMAT A10
COLUMN product_name FORMAT A12
COLUMN category FORMAT A8
COLUMN city FORMAT A8
COLUMN tier FORMAT A10
COLUMN status FORMAT A10
COLUMN order_at FORMAT A19
COLUMN coupon_code FORMAT A11
COLUMN customer_ids FORMAT A14
COLUMN names FORMAT A20
COLUMN max_product FORMAT A12
COLUMN min_product FORMAT A12
COLUMN bought FORMAT A20
COLUMN change_type FORMAT A10
COLUMN old_status FORMAT A10
COLUMN new_status FORMAT A10
COLUMN old_coupon FORMAT A10
COLUMN new_coupon FORMAT A10
COLUMN h FORMAT A32
COLUMN plan_table_output FORMAT A120
COLUMN dim FORMAT A6
COLUMN dim_value FORMAT A10
COLUMN city_label FORMAT A12
COLUMN cat_label FORMAT A10
COLUMN quarter FORMAT A7
COLUMN bucket_range FORMAT A16
COLUMN product_list FORMAT A60
COLUMN sale_day FORMAT A10
COLUMN outlier FORMAT A7

COLUMN org_chart FORMAT A20
COLUMN path FORMAT A40
COLUMN emp_name FORMAT A10
COLUMN manager_name FORMAT A12
COLUMN top_part FORMAT A8
COLUMN leaf_part FORMAT A9
COLUMN assembly FORMAT A8
COLUMN is_top FORMAT A6
COLUMN reached FORMAT A7
COLUMN a_acct FORMAT A6
COLUMN b_acct FORMAT A6
COLUMN c_acct FORMAT A6
COLUMN route FORMAT A30
COLUMN account_id FORMAT A10
COLUMN common_neighbor FORMAT A15
COLUMN supplier_id FORMAT A11
COLUMN supplier_name FORMAT A13
COLUMN disrupted_sources FORMAT A17
COLUMN cycle_path FORMAT A40
COLUMN cyc FORMAT A3

PROMPT ### Q51
-- Oracle 原生階層查詢：START WITH ... CONNECT BY PRIOR + ORDER SIBLINGS BY + SYS_CONNECT_BY_PATH
SELECT LEVEL AS lvl, LPAD(' ', 2 * (LEVEL - 1)) || emp_name AS org_chart, emp_id,
       SYS_CONNECT_BY_PATH(emp_name, '/') AS path
FROM employees
START WITH manager_id IS NULL
CONNECT BY PRIOR emp_id = manager_id
ORDER SIBLINGS BY emp_id;

PROMPT ### Q52
-- CONNECT_BY_ROOT：不寫 START WITH = 每一列都當一次根；每列都知道自己屬於哪個根
SELECT root_id AS manager_id, root_name AS manager_name,
       COUNT(*) - 1 AS reports, SUM(salary) - MAX(root_salary) AS reports_salary, SUM(salary) AS team_cost
FROM (SELECT CONNECT_BY_ROOT emp_id AS root_id, CONNECT_BY_ROOT emp_name AS root_name,
             CONNECT_BY_ROOT salary AS root_salary, emp_id, salary
      FROM employees
      CONNECT BY PRIOR emp_id = manager_id)
GROUP BY root_id, root_name
HAVING COUNT(*) > 1
ORDER BY root_id;

PROMPT ### Q53
-- CONNECT_BY_ISLEAF = 1 直接標出葉節點
SELECT emp_id, emp_name, LEVEL AS lvl, SYS_CONNECT_BY_PATH(emp_name, '/') AS path
FROM employees
WHERE CONNECT_BY_ISLEAF = 1
START WITH manager_id IS NULL
CONNECT BY PRIOR emp_id = manager_id
ORDER BY emp_id;

PROMPT ### Q53-depth
SELECT CONNECT_BY_ROOT emp_id AS root_id, COUNT(*) AS members, MAX(LEVEL) AS max_depth
FROM employees
START WITH manager_id IS NULL
CONNECT BY PRIOR emp_id = manager_id
GROUP BY CONNECT_BY_ROOT emp_id
ORDER BY root_id;

PROMPT ### Q54
-- 數量連乘需要遞迴 CTE：Oracle 寫法不加 RECURSIVE 關鍵字，但必須列出欄位清單
WITH x (top_part, part, qty) AS (
  SELECT b.parent_part, b.child_part, b.qty_per_parent FROM bom_edges b
  WHERE NOT EXISTS (SELECT 1 FROM bom_edges p WHERE p.child_part = b.parent_part)
  UNION ALL
  SELECT x.top_part, b.child_part, x.qty * b.qty_per_parent FROM x JOIN bom_edges b ON b.parent_part = x.part
)
SELECT top_part, part AS leaf_part, SUM(qty) AS total_qty
FROM x WHERE NOT EXISTS (SELECT 1 FROM bom_edges c WHERE c.parent_part = x.part)
GROUP BY top_part, part
ORDER BY top_part, part;

PROMPT ### Q55
-- 反查只要把 PRIOR 換邊：PRIOR parent_part = child_part
SELECT assembly, MIN(lvl) AS min_level, MAX(lvl) AS max_level,
       CASE WHEN EXISTS (SELECT 1 FROM bom_edges c WHERE c.child_part = u.assembly) THEN 'N' ELSE 'Y' END AS is_top
FROM (SELECT parent_part AS assembly, LEVEL AS lvl FROM bom_edges
      START WITH child_part = 'BOLT'
      CONNECT BY PRIOR parent_part = child_part) u
GROUP BY assembly ORDER BY MIN(lvl), assembly;

PROMPT ### Q56
-- CONNECT BY NOCYCLE：遇到「祖先列」即停止，不會無窮迴圈
SELECT to_acct AS reached, MIN(LEVEL) AS min_hops
FROM (SELECT DISTINCT from_acct, to_acct FROM transfers)
START WITH from_acct = 'A01'
CONNECT BY NOCYCLE PRIOR to_acct = from_acct
GROUP BY to_acct ORDER BY min_hops, reached;

PROMPT ### Q56-cycle-ora
-- CONNECT_BY_ISCYCLE = 1：這一列「若再往下」就會回到祖先
SELECT 'A01' || SYS_CONNECT_BY_PATH(to_acct, '->') AS cycle_path, LEVEL AS hops
FROM (SELECT DISTINCT from_acct, to_acct FROM transfers)
WHERE CONNECT_BY_ISCYCLE = 1
START WITH from_acct = 'A01'
CONNECT BY NOCYCLE PRIOR to_acct = from_acct
ORDER BY hops, cycle_path
FETCH FIRST 5 ROWS ONLY;

PROMPT ### Q57-ddl-ora
-- Oracle 26ai 原生 SQL/PGQ：在既有關聯表上宣告屬性圖（只存中繼資料，不複製資料）
DROP PROPERTY GRAPH IF EXISTS aml_graph;
CREATE PROPERTY GRAPH aml_graph
  VERTEX TABLES (accounts KEY (account_id) LABEL account PROPERTIES (account_id, holder_name, risk_tier))
  EDGE TABLES (transfers KEY (tx_id)
    SOURCE KEY (from_acct) REFERENCES accounts (account_id)
    DESTINATION KEY (to_acct) REFERENCES accounts (account_id)
    LABEL transfer PROPERTIES (tx_id, amount, tx_at));

PROMPT ### Q57
-- GRAPH_TABLE + MATCH：(a)->(b)->(c)->(a) 直接畫出三角形循環
SELECT DISTINCT a_acct, b_acct, c_acct
FROM GRAPH_TABLE (aml_graph
  MATCH (a IS account) -[IS transfer]-> (b IS account) -[IS transfer]-> (c IS account) -[IS transfer]-> (a)
  WHERE a.account_id < b.account_id AND a.account_id < c.account_id
  COLUMNS (a.account_id AS a_acct, b.account_id AS b_acct, c.account_id AS c_acct))
ORDER BY 1, 2, 3;

PROMPT ### Q57-chrono
SELECT a_acct, b_acct, c_acct, tx1, tx2, tx3, amt1, amt2, amt3
FROM GRAPH_TABLE (aml_graph
  MATCH (a IS account) -[e1 IS transfer]-> (b IS account) -[e2 IS transfer]-> (c IS account) -[e3 IS transfer]-> (a)
  WHERE e1.tx_at < e2.tx_at AND e2.tx_at < e3.tx_at
  COLUMNS (a.account_id AS a_acct, b.account_id AS b_acct, c.account_id AS c_acct,
           e1.tx_id AS tx1, e2.tx_id AS tx2, e3.tx_id AS tx3,
           e1.amount AS amt1, e2.amount AS amt2, e3.amount AS amt3, e1.tx_at AS t1))
ORDER BY t1, tx1;

PROMPT ### Q58
SELECT 'A04' || SYS_CONNECT_BY_PATH(to_acct, '->') AS route, LEVEL AS hops
FROM (SELECT DISTINCT from_acct, to_acct FROM transfers)
WHERE to_acct = 'A03'
START WITH from_acct = 'A04'
CONNECT BY NOCYCLE PRIOR to_acct = from_acct AND to_acct <> 'A04'
ORDER BY hops, route
FETCH FIRST 1 ROW ONLY;

PROMPT ### Q59
SELECT a.account_id,
       (SELECT COUNT(DISTINCT t.from_acct) FROM transfers t WHERE t.to_acct = a.account_id) AS in_degree,
       (SELECT COUNT(DISTINCT t.to_acct) FROM transfers t WHERE t.from_acct = a.account_id) AS out_degree,
       (SELECT NVL(SUM(t.amount), 0) FROM transfers t WHERE t.to_acct = a.account_id) AS in_amount,
       (SELECT NVL(SUM(t.amount), 0) FROM transfers t WHERE t.from_acct = a.account_id) AS out_amount
FROM accounts a ORDER BY a.account_id;

PROMPT ### Q59-common
SELECT nb AS common_neighbor FROM (
  SELECT to_acct AS nb FROM transfers WHERE from_acct = 'A03' UNION SELECT from_acct FROM transfers WHERE to_acct = 'A03'
)
INTERSECT
SELECT nb FROM (
  SELECT to_acct AS nb FROM transfers WHERE from_acct = 'A05' UNION SELECT from_acct FROM transfers WHERE to_acct = 'A05'
)
ORDER BY 1;

PROMPT ### Q60
-- CONNECT_BY_ROOT 標出每條下游路徑源自哪個斷鏈點
SELECT d.supplier_id, s.supplier_name, MIN(d.hops) AS min_hops,
       LISTAGG(DISTINCT d.src, ',') WITHIN GROUP (ORDER BY d.src) AS disrupted_sources
FROM (SELECT CONNECT_BY_ROOT from_supplier AS src, to_supplier AS supplier_id, LEVEL AS hops
      FROM supply_links
      START WITH from_supplier IN (SELECT supplier_id FROM suppliers WHERE is_disrupted = TRUE)
      CONNECT BY PRIOR to_supplier = from_supplier) d
JOIN suppliers s ON s.supplier_id = d.supplier_id
GROUP BY d.supplier_id, s.supplier_name
ORDER BY min_hops, d.supplier_id;

PROMPT ### Q60-longest
WITH p (supplier_id, path, total_days, hops) AS (
  SELECT s.supplier_id, CAST(s.supplier_id AS VARCHAR2(200)), 0, 0 FROM suppliers s
  WHERE NOT EXISTS (SELECT 1 FROM supply_links l WHERE l.to_supplier = s.supplier_id)
  UNION ALL
  SELECT l.to_supplier, p.path || '->' || l.to_supplier, p.total_days + l.lead_days, p.hops + 1
  FROM p JOIN supply_links l ON l.from_supplier = p.supplier_id
)
SELECT path, total_days, hops FROM p WHERE supplier_id = 'S08'
ORDER BY total_days DESC, path
FETCH FIRST 3 ROWS ONLY;

EXIT
