-- 《經典 SQL 一百題》第 7 章：JSON、陣列與半結構化資料實戰（Q61–Q70）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：整章包在顯式 BEGIN; ... COMMIT; 內；Q65 的 UPDATE 示範在 SAVEPOINT 內並 ROLLBACK TO SAVEPOINT
\x off
\timing off
BEGIN;

\echo '### Q61'
-- 巢狀屬性篩選：@> 包含運算子，可直接使用 jsonb_path_ops GIN 索引
SELECT event_id, user_id, event_type, payload #>> '{device,ver}' AS os_ver
FROM app_events
WHERE payload @> '{"device":{"os":"iOS"}}'
ORDER BY event_id;

\echo '### Q61-plan-pg'
-- 資料只有 30 列，規劃器自然選循序掃描；暫時關閉 seqscan 證明這個條件「可以」走 GIN 索引（COSTS OFF，不含任何計時）
SET LOCAL enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT event_id FROM app_events WHERE payload @> '{"device":{"os":"iOS"}}';
RESET enable_seqscan;

\echo '### Q62'
-- JSONPath 篩選陣列元素：只取單價 > 1000 的明細
SELECT e.event_id, it ->> 'sku' AS sku, (it ->> 'qty')::int AS qty, (it ->> 'price')::numeric AS price
FROM app_events e,
     jsonb_path_query(e.payload, '$.items[*] ? (@.price > 1000)') AS it
ORDER BY e.event_id, sku;

\echo '### Q63'
-- 陣列展開並保留原始位置（WITH ORDINALITY 從 1 起算）
SELECT e.event_id, x.pos, x.it ->> 'sku' AS sku, (x.it ->> 'qty')::int AS qty
FROM app_events e
CROSS JOIN LATERAL jsonb_array_elements(e.payload -> 'items') WITH ORDINALITY AS x(it, pos)
WHERE e.event_type = 'checkout' OR e.event_id = 6
ORDER BY e.event_id, x.pos;

\echo '### Q64'
-- 一對多打包成巢狀 JSON：客戶 → 訂單陣列（含明細件數與金額）
SELECT c.customer_id,
       jsonb_build_object(
         'id', c.customer_id,
         'name', c.full_name,
         'orders', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                             'id', o.order_id, 'items', (SELECT COUNT(*) FROM order_items i WHERE i.order_id = o.order_id),
                             'status', o.status, 'amount', o.total_amount::int) ORDER BY o.order_id), '[]'::jsonb)
                    FROM orders o WHERE o.customer_id = c.customer_id)
       ) AS api_json
FROM customers c
WHERE c.customer_id IN (3, 7, 13)
ORDER BY c.customer_id;

\echo '### Q65'
-- 局部深層更新（不覆蓋兄弟鍵）：改分期數、新增銀行、移除 tags
SELECT event_id,
       new_doc #>> '{pay,method}' AS method,
       new_doc #>> '{pay,installments}' AS installments,
       new_doc #>> '{pay,bank}' AS bank,
       new_doc ? 'tags' AS has_tags
FROM (SELECT event_id,
             jsonb_set(jsonb_set(payload, '{pay,installments}', '6'), '{pay,bank}', '"CTBC"', true) - 'tags' AS new_doc
      FROM app_events WHERE event_id = 4) s;

\echo '### Q65-doc-pg'
SELECT jsonb_set(jsonb_set(payload, '{pay,installments}', '6'), '{pay,bank}', '"CTBC"', true) - 'tags' AS new_doc
FROM app_events WHERE event_id = 4;

\echo '### Q65-lax-pg'
-- jsonb_set_lax：新值為 SQL NULL 時，可選 'delete_key' 直接刪鍵（jsonb_set 遇 NULL 會讓整份文件變 NULL）
SELECT jsonb_set(payload, '{pay,installments}', NULL) IS NULL AS set_null_kills_doc,
       jsonb_set_lax(payload, '{pay,installments}', NULL, true, 'delete_key') -> 'pay' AS lax_delete_key
FROM app_events WHERE event_id = 15;

\echo '### Q65-update-pg'
-- 真正寫入示範：SAVEPOINT 內 UPDATE ... RETURNING，隨即 ROLLBACK TO SAVEPOINT（Seed 不變）
SAVEPOINT q65;
UPDATE app_events SET payload = jsonb_set(payload, '{pay,installments}', '6') || '{"reviewed":true}'
WHERE event_id = 4
RETURNING event_id, payload -> 'pay' AS pay, payload -> 'reviewed' AS reviewed;
ROLLBACK TO SAVEPOINT q65;
SELECT payload -> 'pay' AS pay_after_rollback, payload ? 'reviewed' AS has_reviewed FROM app_events WHERE event_id = 4;

\echo '### Q66'
-- Schema Discovery：所有頂層 key 的出現次數與值型別
SELECT k.key, COUNT(*) AS occurrences, string_agg(DISTINCT jsonb_typeof(k.value), ',' ORDER BY jsonb_typeof(k.value)) AS value_types
FROM app_events e, jsonb_each(e.payload) AS k
GROUP BY k.key
ORDER BY occurrences DESC, k.key;

\echo '### Q67'
-- 標籤：@> 包含全部（sql 且 oracle）、&& 包含任一（json 或 pattern）
SELECT article_id, title,
       tags @> ARRAY['sql','oracle'] AS has_all,
       tags && ARRAY['json','pattern'] AS has_any,
       cardinality(tags) AS n_tags
FROM articles
WHERE tags @> ARRAY['sql','oracle'] OR tags && ARRAY['json','pattern']
ORDER BY article_id;

\echo '### Q67-plan-pg'
SET LOCAL enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT article_id FROM articles WHERE tags && ARRAY['json','pattern'];
RESET enable_seqscan;

\echo '### Q68'
-- 逗號字串拆列 → 去空白、轉小寫、去空值 → 去重後依字母重組
WITH src(id, raw_txt) AS (VALUES
  (1, ' SQL, PostgreSQL ,oracle,sql,, Oracle '),
  (2, 'json,  vector ,JSON,ai'),
  (3, 'window'))
SELECT id, string_agg(DISTINCT w, ',' ORDER BY w) AS normalized, COUNT(DISTINCT w) AS n_distinct
FROM (SELECT id, lower(btrim(t)) AS w FROM src, regexp_split_to_table(raw_txt, ',') AS t) s
WHERE w <> ''
GROUP BY id ORDER BY id;

\echo '### Q69'
-- 兩份設定檔比對：FULL OUTER JOIN 兩邊的 jsonb_each
WITH cfg(old_doc, new_doc) AS (VALUES (
  '{"timeout":30,"retries":3,"region":"tw","debug":false,"legacy_mode":true}'::jsonb,
  '{"timeout":60,"retries":3,"region":"tw","debug":true,"cache":{"ttl":300}}'::jsonb)),
o AS (SELECT k.key, k.value FROM cfg, jsonb_each(cfg.old_doc) k),
n AS (SELECT k.key, k.value FROM cfg, jsonb_each(cfg.new_doc) k)
SELECT COALESCE(o.key, n.key) AS config_key,
       CASE WHEN o.key IS NULL THEN 'ADDED' WHEN n.key IS NULL THEN 'REMOVED' ELSE 'CHANGED' END AS change_type,
       o.value::text AS old_value, n.value::text AS new_value
FROM o FULL OUTER JOIN n ON n.key = o.key
WHERE o.value IS DISTINCT FROM n.value
ORDER BY change_type, config_key;

\echo '### Q70'
-- 感測器陣列 [溫度, 濕度, PM2.5]：unnest WITH ORDINALITY 展開後，各裝置各指標的 P95 與 PM2.5 超標次數（> 35）
SELECT m.device_id,
       CASE r.idx WHEN 1 THEN 'temp' WHEN 2 THEN 'humidity' ELSE 'pm25' END AS metric,
       COUNT(r.val) AS n_valid, COUNT(*) - COUNT(r.val) AS n_null,
       round(percentile_cont(0.95) WITHIN GROUP (ORDER BY r.val)::numeric, 2) AS p95,
       MAX(r.val) AS max_val,
       COUNT(*) FILTER (WHERE r.idx = 3 AND r.val > 35) AS pm25_over_35
FROM metric_samples m
CROSS JOIN LATERAL unnest(m.readings) WITH ORDINALITY AS r(val, idx)
GROUP BY m.device_id, r.idx
ORDER BY m.device_id, r.idx;

COMMIT;
