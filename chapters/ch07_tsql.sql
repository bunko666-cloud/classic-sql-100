\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 7 章（T-SQL / Babelfish 版）：JSON、陣列與半結構化資料（Q61–Q70）
-- jsonb -> NVARCHAR(MAX) + JSON_VALUE / JSON_QUERY / OPENJSON / JSON_MODIFY / FOR JSON；陣列 -> JSON 陣列文字（無 GIN、無 @>、無 JSONPath 篩選）
\echo '### Q61'
-- @R payload @> '{"device":{"os":"iOS"}}' -> JSON_VALUE(payload, '$.device.os') = 'iOS'；#>> -> JSON_VALUE（無 GIN 索引可用）
SELECT event_id, user_id, event_type, JSON_VALUE(payload, '$.device.ver') AS os_ver
FROM events.app_events
WHERE JSON_VALUE(payload, '$.device.os') = 'iOS'
ORDER BY event_id;

\echo '### Q61-plan-pg'
-- @P EXPLAIN 示範 GIN 索引；T-SQL 無 JSON 索引（需用計算欄位 + 一般索引）

\echo '### Q62'
-- @R jsonb_path_query 的 JSONPath 篩選 ? (@.price > 1000) -> OPENJSON(..., '$.items') WITH (...) + WHERE（T-SQL 路徑不支援篩選語法）
SELECT e.event_id, it.sku, it.qty, it.price
FROM events.app_events e
CROSS APPLY OPENJSON(e.payload, '$.items') WITH (sku nvarchar(20) '$.sku', qty int '$.qty', price decimal(12,2) '$.price') AS it
WHERE it.price > 1000
ORDER BY e.event_id, it.sku;

\echo '### Q63'
-- @R jsonb_array_elements WITH ORDINALITY -> OPENJSON（預設綱要的 [key] 為 0 起算索引，+1 對齊）
SELECT e.event_id, CAST(x.[key] AS int) + 1 AS pos, JSON_VALUE(x.value, '$.sku') AS sku, CAST(JSON_VALUE(x.value, '$.qty') AS int) AS qty
FROM events.app_events e
CROSS APPLY OPENJSON(e.payload, '$.items') AS x
WHERE e.event_type = 'checkout' OR e.event_id = 6
ORDER BY e.event_id, CAST(x.[key] AS int);

\echo '### Q64'
-- @R jsonb_build_object / jsonb_agg -> 巢狀 FOR JSON PATH；空陣列用 ISNULL(..., '[]') 再以 JSON_QUERY 包住避免被當字串跳脫
SELECT c.customer_id,
       (SELECT c2.customer_id AS id, c2.full_name AS name,
               JSON_QUERY(ISNULL((SELECT o.order_id AS id,
                                         (SELECT COUNT(*) FROM shop.order_items i WHERE i.order_id = o.order_id) AS items,
                                         o.status AS status, CAST(o.total_amount AS int) AS amount
                                  FROM shop.orders o WHERE o.customer_id = c2.customer_id ORDER BY o.order_id FOR JSON PATH), '[]')) AS orders
        FROM shop.customers c2 WHERE c2.customer_id = c.customer_id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS api_json
FROM shop.customers c
WHERE c.customer_id IN (3, 7, 13)
ORDER BY c.customer_id;

\echo '### Q64-json-object'
-- @U SQL Server 2022 的 JSON_OBJECT / JSON_ARRAY 建構函式
SELECT JSON_OBJECT('id': c.customer_id, 'name': c.full_name) AS j FROM shop.customers c WHERE c.customer_id = 3;

\echo '### Q65'
-- @R jsonb_set 兩層 + '- tags' -> 巢狀 JSON_MODIFY；? 'tags'（鍵存在）-> JSON_QUERY/JSON_VALUE 非 NULL
SELECT event_id,
       JSON_VALUE(new_doc, '$.pay.method') AS method,
       JSON_VALUE(new_doc, '$.pay.installments') AS installments,
       JSON_VALUE(new_doc, '$.pay.bank') AS bank,
       CAST(CASE WHEN ISNULL(JSON_QUERY(new_doc, '$.tags'), JSON_VALUE(new_doc, '$.tags')) IS NOT NULL THEN 1 ELSE 0 END AS bit) AS has_tags
FROM (SELECT event_id, JSON_MODIFY(JSON_MODIFY(JSON_MODIFY(payload, '$.pay.installments', CAST(6 AS int)), '$.pay.bank', 'CTBC'), '$.tags', NULL) AS new_doc
      FROM events.app_events WHERE event_id = 4) s;

\echo '### Q65-doc-pg'
-- @R 整份新文件。重點：JSON_MODIFY(..., 6) 的裸數字常值會被寫成字串 "6"，必須 CAST(6 AS int) 才寫成 JSON 數字（見 Q65-doc-literal）
SELECT JSON_MODIFY(JSON_MODIFY(JSON_MODIFY(payload, '$.pay.installments', CAST(6 AS int)), '$.pay.bank', 'CTBC'), '$.tags', NULL) AS new_doc
FROM events.app_events WHERE event_id = 4;

\echo '### Q65-doc-literal'
-- @D 同 Q65-doc-pg，但保留原本的裸數字常值 6：Babelfish 寫成字串 "6"（SQL Server 則是數字 6）
-- @ALIAS Q65-doc-pg
SELECT JSON_MODIFY(JSON_MODIFY(JSON_MODIFY(payload, '$.pay.installments', 6), '$.pay.bank', 'CTBC'), '$.tags', NULL) AS new_doc
FROM events.app_events WHERE event_id = 4;

\echo '### Q65-lax-pg'
-- @D jsonb_set(..., NULL) 會讓整份文件變 NULL、jsonb_set_lax 才能 delete_key；T-SQL 的 JSON_MODIFY(..., NULL) 本來就是「刪鍵」，沒有「NULL 毒死整份文件」的陷阱 -> set_null_kills_doc 恆為 false
SELECT CAST(CASE WHEN JSON_MODIFY(payload, '$.pay.installments', NULL) IS NULL THEN 1 ELSE 0 END AS bit) AS set_null_kills_doc,
       JSON_QUERY(JSON_MODIFY(payload, '$.pay.installments', NULL), '$.pay') AS lax_delete_key
FROM events.app_events WHERE event_id = 15;

\echo '### Q65-update-pg'
-- @D 另：JSON_MODIFY 寫入 bit 值會變成字串 "1"（非 JSON true），故 reviewed 與 PG 的 true 不同。SAVEPOINT + UPDATE ... RETURNING -> BEGIN TRAN + UPDATE ... OUTPUT inserted.* + ROLLBACK（批次以 select 起頭，避免 usql 攔截 BEGIN）
select 1 as _m where 1=0
begin transaction
update events.app_events set payload = JSON_MODIFY(JSON_MODIFY(payload, '$.pay.installments', CAST(6 AS int)), '$.reviewed', CAST(1 AS bit))
output inserted.event_id, JSON_QUERY(inserted.payload, '$.pay') as pay, JSON_VALUE(inserted.payload, '$.reviewed') as reviewed
where event_id = 4
rollback transaction
select JSON_QUERY(payload, '$.pay') as pay_after_rollback, CAST(CASE WHEN JSON_VALUE(payload, '$.reviewed') IS NOT NULL THEN 1 ELSE 0 END AS bit) as has_reviewed from events.app_events where event_id = 4
\g

\echo '### Q66'
-- @R jsonb_each / jsonb_typeof -> OPENJSON 預設綱要的 type 碼 (0 null,1 string,2 number,3 boolean,4 array,5 object) 轉成型別名；string_agg(DISTINCT) -> 先 DISTINCT 再 STRING_AGG
WITH k AS (SELECT k.[key] AS [key], CASE k.type WHEN 0 THEN 'null' WHEN 1 THEN 'string' WHEN 2 THEN 'number' WHEN 3 THEN 'boolean' WHEN 4 THEN 'array' ELSE 'object' END AS vtype
           FROM events.app_events e CROSS APPLY OPENJSON(e.payload) AS k),
c AS (SELECT [key], COUNT(*) AS occurrences FROM k GROUP BY [key]),
t AS (SELECT [key], STRING_AGG(vtype, ',') WITHIN GROUP (ORDER BY vtype) AS value_types FROM (SELECT DISTINCT [key], vtype FROM k) z GROUP BY [key])
SELECT c.[key], c.occurrences, t.value_types
FROM c JOIN t ON t.[key] = c.[key]
ORDER BY c.occurrences DESC, c.[key];

\echo '### Q67'
-- @R tags @> ARRAY[...] / && / cardinality -> 對 OPENJSON(tags) 計數；布林欄位 -> CAST(CASE ... AS bit)
SELECT article_id, title,
       CAST(CASE WHEN has_sql > 0 AND has_ora > 0 THEN 1 ELSE 0 END AS bit) AS has_all,
       CAST(CASE WHEN has_json > 0 OR has_pat > 0 THEN 1 ELSE 0 END AS bit) AS has_any,
       n_tags
FROM (SELECT a.article_id, a.title,
             (SELECT COUNT(*) FROM OPENJSON(a.tags) WHERE value = 'sql') AS has_sql,
             (SELECT COUNT(*) FROM OPENJSON(a.tags) WHERE value = 'oracle') AS has_ora,
             (SELECT COUNT(*) FROM OPENJSON(a.tags) WHERE value = 'json') AS has_json,
             (SELECT COUNT(*) FROM OPENJSON(a.tags) WHERE value = 'pattern') AS has_pat,
             (SELECT COUNT(*) FROM OPENJSON(a.tags)) AS n_tags
      FROM events.articles a) s
WHERE (has_sql > 0 AND has_ora > 0) OR has_json > 0 OR has_pat > 0
ORDER BY article_id;

\echo '### Q67-plan-pg'
-- @P EXPLAIN 示範 GIN 索引

\echo '### Q68'
-- @R regexp_split_to_table -> STRING_SPLIT；btrim -> LTRIM(RTRIM())；string_agg(DISTINCT) -> 先 DISTINCT
WITH src AS (SELECT id, raw_txt FROM (VALUES
  (1, N' SQL, PostgreSQL ,oracle,sql,, Oracle '),
  (2, N'json,  vector ,JSON,ai'),
  (3, N'window')) AS v(id, raw_txt)),
s AS (SELECT DISTINCT id, LOWER(LTRIM(RTRIM(t.value))) AS w FROM src CROSS APPLY STRING_SPLIT(src.raw_txt, ',') AS t)
SELECT id, STRING_AGG(w, ',') WITHIN GROUP (ORDER BY w) AS normalized, COUNT(*) AS n_distinct
FROM s WHERE w <> ''
GROUP BY id ORDER BY id;

\echo '### Q69'
-- @R jsonb_each 兩份設定 FULL JOIN -> OPENJSON；IS DISTINCT FROM -> 鍵缺一邊或值不同；value::text -> OPENJSON 的 value（字串無引號，物件為原文）
WITH cfg AS (SELECT old_doc, new_doc FROM (VALUES (
  N'{"timeout":30,"retries":3,"region":"tw","debug":false,"legacy_mode":true}',
  N'{"timeout":60,"retries":3,"region":"tw","debug":true,"cache":{"ttl":300}}')) AS v(old_doc, new_doc)),
o AS (SELECT k.[key] AS [key], k.value AS value FROM cfg CROSS APPLY OPENJSON(cfg.old_doc) AS k),
n AS (SELECT k.[key] AS [key], k.value AS value FROM cfg CROSS APPLY OPENJSON(cfg.new_doc) AS k)
SELECT COALESCE(o.[key], n.[key]) AS config_key,
       CASE WHEN o.[key] IS NULL THEN 'ADDED' WHEN n.[key] IS NULL THEN 'REMOVED' ELSE 'CHANGED' END AS change_type,
       o.value AS old_value, n.value AS new_value
FROM o FULL OUTER JOIN n ON n.[key] = o.[key]
WHERE o.[key] IS NULL OR n.[key] IS NULL OR o.value <> n.value
ORDER BY change_type, config_key;

\echo '### Q70'
-- @R unnest(readings) WITH ORDINALITY -> OPENJSON（[key]+1 為欄位序）；percentile_cont(0.95) WITHIN GROUP -> 手算線性內插；FILTER -> SUM(CASE)
WITH r AS (SELECT m.device_id, CAST(k.[key] AS int) + 1 AS idx, CAST(k.value AS decimal(10,2)) AS val
           FROM events.metric_samples m CROSS APPLY OPENJSON(m.readings) AS k),
s AS (SELECT device_id, idx, val, ROW_NUMBER() OVER (PARTITION BY device_id, idx ORDER BY val) AS rn, COUNT(*) OVER (PARTITION BY device_id, idx) AS n
      FROM r WHERE val IS NOT NULL),
p AS (SELECT device_id, idx, MAX(n) AS n, 1 + (MAX(n) - 1) * CAST(0.95 AS decimal(5,2)) AS pos FROM s GROUP BY device_id, idx),
pv AS (SELECT p.device_id, p.idx,
              MAX(CASE WHEN s.rn = CAST(FLOOR(p.pos) AS int) THEN s.val END) AS lo,
              MAX(CASE WHEN s.rn = CAST(CEILING(p.pos) AS int) THEN s.val END) AS hi,
              p.pos - FLOOR(p.pos) AS frac
       FROM p JOIN s ON s.device_id = p.device_id AND s.idx = p.idx GROUP BY p.device_id, p.idx, p.pos),
a AS (SELECT device_id, idx, COUNT(val) AS n_valid, COUNT(*) - COUNT(val) AS n_null, MAX(val) AS max_val,
             SUM(CASE WHEN idx = 3 AND val > 35 THEN 1 ELSE 0 END) AS pm25_over_35
      FROM r GROUP BY device_id, idx)
SELECT a.device_id, CASE a.idx WHEN 1 THEN 'temp' WHEN 2 THEN 'humidity' ELSE 'pm25' END AS metric,
       a.n_valid, a.n_null, ROUND(pv.lo + pv.frac * (pv.hi - pv.lo), 2) AS p95, a.max_val, a.pm25_over_35
FROM a LEFT JOIN pv ON pv.device_id = a.device_id AND pv.idx = a.idx
ORDER BY a.device_id, a.idx;
