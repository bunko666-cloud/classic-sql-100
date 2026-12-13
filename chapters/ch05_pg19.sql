-- 《經典 SQL 一百題》第 5 章：區間重疊、排程衝突與歷史快照（Q41–Q50）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：整章包在顯式 BEGIN; ... COMMIT; 內（唯讀查詢）
\x off
\timing off
BEGIN;


\echo '### Q41'
-- 同房間、未取消的訂房兩兩比對：&& 判斷重疊，* 直接算出重疊區間
SELECT a.room_id, a.res_id AS res_a, b.res_id AS res_b, a.status AS status_a, b.status AS status_b,
       to_char(lower(a.stay_period * b.stay_period), 'YYYY-MM-DD') AS overlap_from,
       to_char(upper(a.stay_period * b.stay_period), 'YYYY-MM-DD') AS overlap_to
FROM reservations a
JOIN reservations b ON b.room_id = a.room_id AND b.res_id > a.res_id
WHERE a.status <> 'CANCELLED' AND b.status <> 'CANCELLED' AND a.stay_period && b.stay_period
ORDER BY a.room_id, a.res_id, b.res_id;

\echo '### Q42-constraint-pg'
-- 資料層防重疊約束本體（建表時已建立）
SELECT conname, pg_get_constraintdef(oid) AS definition
FROM pg_constraint WHERE conname = 'reservations_no_overlap';

\echo '### Q42-demo-pg'
-- 在 SAVEPOINT 內示範：重疊的 CONFIRMED 被約束擋下（以 DO 區塊捕捉錯誤並印出 SQLSTATE），
-- HOLD 與「退房日 = 入住日」的相鄰 CONFIRMED 則可寫入；最後 ROLLBACK TO SAVEPOINT 還原 Seed
SAVEPOINT q42;
DO $$
BEGIN
  INSERT INTO reservations (res_id, room_id, guest_name, check_in, check_out, status)
  VALUES (901, 1, '測試重疊', DATE '2026-07-02', DATE '2026-07-03', 'CONFIRMED');
  RAISE NOTICE 'Q42 inserted 901 (unexpected)';
EXCEPTION WHEN exclusion_violation THEN
  RAISE NOTICE 'Q42 rejected 901: SQLSTATE % / %', SQLSTATE, SQLERRM;
END $$;
INSERT INTO reservations (res_id, room_id, guest_name, check_in, check_out, status)
VALUES (902, 1, '測試保留', DATE '2026-07-02', DATE '2026-07-03', 'HOLD'),
       (903, 1, '測試相鄰', DATE '2026-07-06', DATE '2026-07-08', 'CONFIRMED');
SELECT res_id, status, to_char(check_in, 'YYYY-MM-DD') AS check_in, to_char(check_out, 'YYYY-MM-DD') AS check_out
FROM reservations WHERE room_id = 1 ORDER BY check_in, res_id;
ROLLBACK TO SAVEPOINT q42;

\echo '### Q42'
-- 還原後核對：Seed 仍為 15 筆、CONFIRMED 重疊組數為 0
SELECT (SELECT COUNT(*) FROM reservations) AS reservations,
       (SELECT COUNT(*) FROM reservations a JOIN reservations b
          ON b.room_id = a.room_id AND b.res_id > a.res_id
         AND a.status = 'CONFIRMED' AND b.status = 'CONFIRMED'
         AND a.check_in < b.check_out AND b.check_in < a.check_out) AS confirmed_overlaps;

\echo '### Q43'
-- 掃描線：入住 +1、退房 −1；同日先退房再入住（半開區間），累加即為當晚在住房間數
WITH ev AS (
  SELECT check_in AS d, 1 AS delta FROM reservations WHERE status <> 'CANCELLED'
  UNION ALL
  SELECT check_out, -1 FROM reservations WHERE status <> 'CANCELLED'
), daily AS (SELECT d, SUM(delta) AS net FROM ev GROUP BY d)
SELECT to_char(d, 'YYYY-MM-DD') AS event_day, net, SUM(net) OVER (ORDER BY d) AS occupied
FROM daily ORDER BY d;

\echo '### Q43-peak'
WITH ev AS (
  SELECT check_in AS d, 1 AS delta FROM reservations WHERE status <> 'CANCELLED'
  UNION ALL
  SELECT check_out, -1 FROM reservations WHERE status <> 'CANCELLED'
), daily AS (SELECT d, SUM(delta) AS net FROM ev GROUP BY d),
occ AS (SELECT d, SUM(net) OVER (ORDER BY d) AS occupied, LEAD(d) OVER (ORDER BY d) AS next_d FROM daily)
SELECT to_char(d, 'YYYY-MM-DD') AS peak_from, to_char(next_d, 'YYYY-MM-DD') AS peak_to, occupied
FROM occ WHERE occupied = (SELECT MAX(occupied) FROM occ)
ORDER BY d;

\echo '### Q44-detail'
-- 跨季計價：stay_period * 費率期間 = 實際適用的夜數區段（R202 的 6/30 費率缺口會「漏價」）
SELECT r.res_id, r.room_id, to_char(lower(x), 'YYYY-MM-DD') AS seg_from, to_char(upper(x), 'YYYY-MM-DD') AS seg_to,
       upper(x) - lower(x) AS nights, h.nightly_rate, (upper(x) - lower(x)) * h.nightly_rate AS amount
FROM reservations r
JOIN rate_history h ON h.room_id = r.room_id AND r.stay_period && daterange(h.valid_from, h.valid_to)
CROSS JOIN LATERAL (SELECT r.stay_period * daterange(h.valid_from, h.valid_to) AS x) s
WHERE r.res_id IN (9, 10, 13)
ORDER BY r.res_id, lower(x);

\echo '### Q44'
SELECT r.res_id, r.room_id, r.check_out - r.check_in AS nights,
       COALESCE(SUM(upper(x) - lower(x)), 0) AS priced_nights,
       COALESCE(SUM((upper(x) - lower(x)) * h.nightly_rate), 0) AS amount
FROM reservations r
LEFT JOIN rate_history h ON h.room_id = r.room_id AND r.stay_period && daterange(h.valid_from, h.valid_to)
LEFT JOIN LATERAL (SELECT r.stay_period * daterange(h.valid_from, h.valid_to) AS x) s ON TRUE
WHERE r.status <> 'CANCELLED'
GROUP BY r.res_id, r.room_id, r.check_in, r.check_out
ORDER BY r.res_id;

\echo '### Q45'
-- As-Of 快照：daterange(valid_from, valid_to) @> 指定日（valid_to NULL = 無上限）
SELECT rm.room_code,
       MAX(h.nightly_rate) FILTER (WHERE daterange(h.valid_from, h.valid_to) @> DATE '2026-06-30') AS rate_0630,
       MAX(h.nightly_rate) FILTER (WHERE daterange(h.valid_from, h.valid_to) @> DATE '2026-07-10') AS rate_0710,
       MAX(h.nightly_rate) FILTER (WHERE daterange(h.valid_from, h.valid_to) @> DATE '2026-09-01') AS rate_0901
FROM rooms rm LEFT JOIN rate_history h USING (room_id)
GROUP BY rm.room_code ORDER BY rm.room_code;

\echo '### Q46'
-- SCD Type 2 稽核：與下一版的起日比較，找出缺口（GAP）與重疊（OVERLAP）
SELECT rm.room_code, h.rate_id, to_char(h.valid_from, 'YYYY-MM-DD') AS valid_from, to_char(h.valid_to, 'YYYY-MM-DD') AS valid_to,
       to_char(h.next_from, 'YYYY-MM-DD') AS next_from,
       CASE WHEN h.valid_to IS NULL OR h.valid_to > h.next_from THEN 'OVERLAP' ELSE 'GAP' END AS issue,
       ABS(COALESCE(h.next_from - h.valid_to, 0)) AS days
FROM (SELECT *, LEAD(valid_from) OVER (PARTITION BY room_id ORDER BY valid_from) AS next_from FROM rate_history) h
JOIN rooms rm USING (room_id)
WHERE h.next_from IS NOT NULL AND (h.valid_to IS NULL OR h.valid_to <> h.next_from)
ORDER BY rm.room_code, h.valid_from;

\echo '### Q46-rangeagg-pg'
-- PG 加碼：range_agg 合併後若不只 1 段，代表時間軸有缺口
SELECT room_id, coverage, (SELECT COUNT(*) FROM unnest(coverage)) AS segments
FROM (SELECT room_id, range_agg(daterange(valid_from, valid_to)) AS coverage FROM rate_history GROUP BY room_id) s
ORDER BY room_id;

\echo '### Q47'
-- Temporal Join：R101 與 R102 兩條費率時間軸對齊，期間交集 * 產生共同區段
SELECT to_char(lower(a.p * b.p), 'YYYY-MM-DD') AS seg_from, to_char(upper(a.p * b.p), 'YYYY-MM-DD') AS seg_to,
       a.nightly_rate AS r101_rate, b.nightly_rate AS r102_rate, b.nightly_rate - a.nightly_rate AS diff
FROM (SELECT nightly_rate, daterange(valid_from, valid_to) AS p FROM rate_history WHERE room_id = 1) a
JOIN (SELECT nightly_rate, daterange(valid_from, valid_to) AS p FROM rate_history WHERE room_id = 2) b ON a.p && b.p
ORDER BY lower(a.p * b.p);

\echo '### Q48'
-- 未來 30 晚（7/1 起）的空檔：datemultirange 差集後只留 >= 3 晚的區段
SELECT rm.room_code, to_char(lower(f), 'YYYY-MM-DD') AS free_from, to_char(upper(f), 'YYYY-MM-DD') AS free_to, upper(f) - lower(f) AS nights
FROM rooms rm
CROSS JOIN LATERAL unnest(
  datemultirange(daterange('2026-07-01', '2026-07-31'))
  - COALESCE((SELECT range_agg(r.stay_period) FROM reservations r WHERE r.room_id = rm.room_id AND r.status <> 'CANCELLED'), '{}'::datemultirange)
) AS f
WHERE upper(f) - lower(f) >= 3
ORDER BY rm.room_code, lower(f);

\echo '### Q49'
-- 只算上班時間（週一至週五 09:00–18:00）：每天的上班 tsrange 與工單 tsrange 取交集
WITH tickets(ticket_id, opened_at, closed_at) AS (VALUES
    ('T1', TIMESTAMP '2026-06-05 16:00:00', TIMESTAMP '2026-06-08 10:30:00'),
    ('T2', TIMESTAMP '2026-06-09 08:00:00', TIMESTAMP '2026-06-09 12:00:00'),
    ('T3', TIMESTAMP '2026-06-10 19:00:00', TIMESTAMP '2026-06-11 09:15:00'),
    ('T4', TIMESTAMP '2026-06-12 17:30:00', TIMESTAMP '2026-06-15 17:30:00'),
    ('T5', TIMESTAMP '2026-06-13 10:00:00', TIMESTAMP '2026-06-14 15:00:00'))
SELECT t.ticket_id, to_char(t.opened_at, 'MM-DD HH24:MI Dy') AS opened, to_char(t.closed_at, 'MM-DD HH24:MI Dy') AS closed,
       ROUND(EXTRACT(EPOCH FROM t.closed_at - t.opened_at) / 3600, 2) AS wall_hours,
       ROUND(COALESCE(SUM(EXTRACT(EPOCH FROM upper(w) - lower(w))), 0) / 3600, 2) AS business_hours
FROM tickets t
LEFT JOIN LATERAL (
  SELECT tsrange(d + TIME '09:00', d + TIME '18:00') * tsrange(t.opened_at, t.closed_at) AS w
  FROM generate_series(date_trunc('day', t.opened_at), t.closed_at, INTERVAL '1 day') AS d
  WHERE EXTRACT(ISODOW FROM d) < 6
) b ON NOT isempty(b.w)
GROUP BY t.ticket_id, t.opened_at, t.closed_at
ORDER BY t.ticket_id;

\echo '### Q50'
-- 跨午夜班表拆日：LATERAL generate_series 逐日展開，tsrange 交集取每天實際工時
WITH shifts(shift_id, emp_id, start_at, end_at) AS (VALUES
    ('S1', 7, TIMESTAMP '2026-06-01 22:00:00', TIMESTAMP '2026-06-02 06:00:00'),
    ('S2', 8, TIMESTAMP '2026-06-02 18:00:00', TIMESTAMP '2026-06-03 02:30:00'),
    ('S3', 9, TIMESTAMP '2026-06-03 09:00:00', TIMESTAMP '2026-06-03 17:00:00'),
    ('S4', 7, TIMESTAMP '2026-06-05 23:00:00', TIMESTAMP '2026-06-07 01:00:00'))
SELECT s.shift_id, s.emp_id, to_char(d, 'YYYY-MM-DD') AS work_day,
       ROUND(EXTRACT(EPOCH FROM upper(x) - lower(x)) / 3600, 2) AS hours
FROM shifts s
CROSS JOIN LATERAL generate_series(date_trunc('day', s.start_at), s.end_at, INTERVAL '1 day') AS d
CROSS JOIN LATERAL (SELECT tsrange(d, d + INTERVAL '1 day') * tsrange(s.start_at, s.end_at) AS x) i
WHERE NOT isempty(x)
ORDER BY s.shift_id, d;

COMMIT;
