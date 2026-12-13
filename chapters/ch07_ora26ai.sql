-- 《經典 SQL 一百題》第 7 章：JSON、陣列與半結構化資料實戰（Q61–Q70）（Oracle AI Database 26ai Free）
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
COLUMN os_ver FORMAT A8
COLUMN event_type FORMAT A12
COLUMN sku FORMAT A12
COLUMN api_json FORMAT A150
COLUMN new_doc FORMAT A120
COLUMN method FORMAT A12
COLUMN installments FORMAT A12
COLUMN bank FORMAT A6
COLUMN key FORMAT A12
COLUMN title FORMAT A30
COLUMN normalized FORMAT A40
COLUMN config_key FORMAT A12
COLUMN change_type FORMAT A11
COLUMN old_value FORMAT A14
COLUMN new_value FORMAT A14
COLUMN metric FORMAT A8
COLUMN value_types FORMAT A14
COLUMN o_path FORMAT A20
COLUMN o_type FORMAT A14
COLUMN has_tags FORMAT A8
COLUMN reviewed FORMAT A8
COLUMN w FORMAT A12

PROMPT ### Q61
-- JSON_EXISTS + 過濾式：Oracle 26ai 原生 JSON 型別（OSON 二進位）
SELECT event_id, user_id, event_type, JSON_VALUE(payload, '$.device.ver') AS os_ver
FROM app_events
WHERE JSON_EXISTS(payload, '$.device?(@.os == "iOS")')
ORDER BY event_id;

PROMPT ### Q62
-- JSON_TABLE 的列路徑直接帶過濾式：只展開單價 > 1000 的明細
SELECT e.event_id, j.sku, j.qty, j.price
FROM app_events e,
     JSON_TABLE(e.payload, '$.items[*]?(@.price > 1000)'
       COLUMNS (sku VARCHAR2(20) PATH '$.sku', qty NUMBER PATH '$.qty', price NUMBER PATH '$.price')) j
ORDER BY e.event_id, j.sku;

PROMPT ### Q63
-- FOR ORDINALITY：陣列位置從 1 起算
SELECT e.event_id, j.pos, j.sku, j.qty
FROM app_events e,
     JSON_TABLE(e.payload, '$.items[*]'
       COLUMNS (pos FOR ORDINALITY, sku VARCHAR2(20) PATH '$.sku', qty NUMBER PATH '$.qty')) j
WHERE e.event_type = 'checkout' OR e.event_id = 6
ORDER BY e.event_id, j.pos;

PROMPT ### Q64
-- 鍵的順序刻意寫成與 PG jsonb 內部排序（先比長度、再比位元組）相同，方便逐字比對
-- JSON_OBJECT + JSON_ARRAYAGG(... ORDER BY ... RETURNING JSON)；JSON_SERIALIZE 轉成文字輸出
SELECT c.customer_id,
       JSON_SERIALIZE(JSON_OBJECT(
         'id' VALUE c.customer_id,
         'name' VALUE c.full_name,
         'orders' VALUE NVL((SELECT JSON_ARRAYAGG(JSON_OBJECT(
                             'id' VALUE o.order_id,
                             'items' VALUE (SELECT COUNT(*) FROM order_items i WHERE i.order_id = o.order_id),
                             'amount' VALUE o.total_amount, 'status' VALUE o.status) ORDER BY o.order_id RETURNING JSON)
                    FROM orders o WHERE o.customer_id = c.customer_id), JSON('[]'))
         RETURNING JSON) RETURNING VARCHAR2(4000)) AS api_json
FROM customers c
WHERE c.customer_id IN (3, 7, 13)
ORDER BY c.customer_id;

PROMPT ### Q65
-- JSON_TRANSFORM：一次 SET / SET（不存在就新增）/ REMOVE，其他鍵原封不動
SELECT event_id,
       JSON_VALUE(new_doc, '$.pay.method') AS method,
       JSON_VALUE(new_doc, '$.pay.installments') AS installments,
       JSON_VALUE(new_doc, '$.pay.bank') AS bank,
       CASE WHEN JSON_EXISTS(new_doc, '$.tags') THEN 'TRUE' ELSE 'FALSE' END AS has_tags
FROM (SELECT event_id,
             JSON_TRANSFORM(payload, SET '$.pay.installments' = 6, SET '$.pay.bank' = 'CTBC', REMOVE '$.tags') AS new_doc
      FROM app_events WHERE event_id = 4);

PROMPT ### Q65-doc-ora
SELECT JSON_SERIALIZE(JSON_TRANSFORM(payload, SET '$.pay.installments' = 6, SET '$.pay.bank' = 'CTBC', REMOVE '$.tags')) AS new_doc
FROM app_events WHERE event_id = 4;

PROMPT ### Q65-update-ora
-- 真正寫入示範：UPDATE ... SET payload = JSON_TRANSFORM(...)，隨即 ROLLBACK（Seed 不變）
UPDATE app_events SET payload = JSON_TRANSFORM(payload, SET '$.pay.installments' = 6, SET '$.reviewed' = TRUE)
WHERE event_id = 4;
SELECT JSON_SERIALIZE(JSON_QUERY(payload, '$.pay')) AS new_doc, JSON_VALUE(payload, '$.reviewed') AS reviewed FROM app_events WHERE event_id = 4;
ROLLBACK;
SELECT JSON_SERIALIZE(JSON_QUERY(payload, '$.pay')) AS new_doc,
       CASE WHEN JSON_EXISTS(payload, '$.reviewed') THEN 'TRUE' ELSE 'FALSE' END AS has_tags
FROM app_events WHERE event_id = 4;

PROMPT ### Q66
-- Schema Discovery：每筆文件各做一次 JSON_DATAGUIDE（扁平格式），再用 JSON_TABLE 拆出頂層路徑與型別
SELECT SUBSTR(g.o_path, 3) AS key, COUNT(DISTINCT d.event_id) AS occurrences,
       LISTAGG(DISTINCT g.o_type, ',') WITHIN GROUP (ORDER BY g.o_type) AS value_types
FROM (SELECT event_id, JSON_DATAGUIDE(payload) AS dg FROM app_events GROUP BY event_id) d,
     JSON_TABLE(d.dg, '$[*]' COLUMNS (o_path VARCHAR2(200) PATH '$."o:path"', o_type VARCHAR2(20) PATH '$.type')) g
WHERE REGEXP_LIKE(g.o_path, '^\$\.[a-z_]+$')
GROUP BY g.o_path
ORDER BY occurrences DESC, key;

PROMPT ### Q66-dataguide-ora
-- 整欄一次彙總的 DataGuide（階層格式不展開，只看扁平格式的前幾條路徑）
SELECT g.o_path, g.o_type
FROM (SELECT JSON_DATAGUIDE(payload) AS dg FROM app_events) d,
     JSON_TABLE(d.dg, '$[*]' COLUMNS (o_path VARCHAR2(200) PATH '$."o:path"', o_type VARCHAR2(20) PATH '$.type')) g
WHERE g.o_path LIKE '$.pay%' OR g.o_path LIKE '$.items%'
ORDER BY g.o_path;

PROMPT ### Q67
-- tags 是 JSON 陣列：全部包含 = 多個 JSON_EXISTS 以 AND 串接；任一包含 = 過濾式內用 ||
SELECT article_id, title,
       CASE WHEN JSON_EXISTS(tags, '$[*]?(@ == "sql")') AND JSON_EXISTS(tags, '$[*]?(@ == "oracle")') THEN 'TRUE' ELSE 'FALSE' END AS has_all,
       CASE WHEN JSON_EXISTS(tags, '$[*]?(@ == "json" || @ == "pattern")') THEN 'TRUE' ELSE 'FALSE' END AS has_any,
       JSON_VALUE(tags, '$.size()') AS n_tags
FROM articles
WHERE (JSON_EXISTS(tags, '$[*]?(@ == "sql")') AND JSON_EXISTS(tags, '$[*]?(@ == "oracle")'))
   OR JSON_EXISTS(tags, '$[*]?(@ == "json" || @ == "pattern")')
ORDER BY article_id;

PROMPT ### Q68
-- 字串轉 JSON 陣列再用 JSON_TABLE 拆列（免 CONNECT BY），LISTAGG(DISTINCT) 去重重組
WITH src (id, raw_txt) AS (
  SELECT 1, ' SQL, PostgreSQL ,oracle,sql,, Oracle ' FROM dual UNION ALL
  SELECT 2, 'json,  vector ,JSON,ai' FROM dual UNION ALL
  SELECT 3, 'window' FROM dual)
SELECT id, LISTAGG(DISTINCT w, ',') WITHIN GROUP (ORDER BY w) AS normalized, COUNT(DISTINCT w) AS n_distinct
FROM (SELECT s.id, LOWER(TRIM(j.t)) AS w
      FROM src s, JSON_TABLE('["' || REPLACE(s.raw_txt, ',', '","') || '"]', '$[*]' COLUMNS (t VARCHAR2(100) PATH '$')) j)
WHERE w IS NOT NULL
GROUP BY id ORDER BY id;

PROMPT ### Q68-regexp-ora
-- 傳統寫法：REGEXP_SUBSTR + CONNECT BY LEVEL（只示範第 1 筆）。注意不能用 '[^,]*'（會產生空比對而錯位），要用子運算式取第 1 組
SELECT LEVEL AS pos, LOWER(TRIM(REGEXP_SUBSTR(' SQL, PostgreSQL ,oracle,sql,, Oracle ', '([^,]*)(,|$)', 1, LEVEL, NULL, 1))) AS w
FROM dual CONNECT BY LEVEL <= REGEXP_COUNT(' SQL, PostgreSQL ,oracle,sql,, Oracle ', ',') + 1;

PROMPT ### Q69
-- Oracle 沒有「列出物件所有鍵與值」的 SQL 函式：以 WITH FUNCTION 內嵌 PL/SQL（JSON_OBJECT_T）展開，再 FULL OUTER JOIN
WITH
  FUNCTION kv(doc VARCHAR2) RETURN SYS.ODCIVARCHAR2LIST IS
    o JSON_OBJECT_T := JSON_OBJECT_T.parse(doc);
    k JSON_KEY_LIST := o.get_keys;
    r SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  BEGIN
    FOR i IN 1 .. k.COUNT LOOP
      r.EXTEND; r(r.COUNT) := k(i) || CHR(31) || o.get(k(i)).to_string;
    END LOOP;
    RETURN r;
  END;
  cfg AS (SELECT '{"timeout":30,"retries":3,"region":"tw","debug":false,"legacy_mode":true}' AS old_doc,
                 '{"timeout":60,"retries":3,"region":"tw","debug":true,"cache":{"ttl":300}}' AS new_doc FROM dual),
  o AS (SELECT SUBSTR(column_value, 1, INSTR(column_value, CHR(31)) - 1) AS key,
               SUBSTR(column_value, INSTR(column_value, CHR(31)) + 1) AS val FROM cfg, TABLE(kv(cfg.old_doc))),
  n AS (SELECT SUBSTR(column_value, 1, INSTR(column_value, CHR(31)) - 1) AS key,
               SUBSTR(column_value, INSTR(column_value, CHR(31)) + 1) AS val FROM cfg, TABLE(kv(cfg.new_doc)))
SELECT COALESCE(o.key, n.key) AS config_key,
       CASE WHEN o.key IS NULL THEN 'ADDED' WHEN n.key IS NULL THEN 'REMOVED' ELSE 'CHANGED' END AS change_type,
       o.val AS old_value, n.val AS new_value
FROM o FULL OUTER JOIN n ON n.key = o.key
WHERE DECODE(o.val, n.val, 0, 1) = 1
ORDER BY change_type, config_key
/

PROMPT ### Q70
-- JSON_TABLE 展開數值陣列（JSON null → SQL NULL），PERCENTILE_CONT 計算 P95
SELECT m.device_id,
       CASE r.idx WHEN 1 THEN 'temp' WHEN 2 THEN 'humidity' ELSE 'pm25' END AS metric,
       COUNT(r.val) AS n_valid, COUNT(*) - COUNT(r.val) AS n_null,
       ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY r.val), 2) AS p95,
       MAX(r.val) AS max_val,
       COUNT(CASE WHEN r.idx = 3 AND r.val > 35 THEN 1 END) AS pm25_over_35
FROM metric_samples m,
     JSON_TABLE(m.readings, '$[*]' COLUMNS (idx FOR ORDINALITY, val NUMBER PATH '$')) r
GROUP BY m.device_id, r.idx
ORDER BY m.device_id, r.idx;

EXIT
