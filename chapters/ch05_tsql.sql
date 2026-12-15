\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 5 章（T-SQL / Babelfish 版）：區間重疊、排程衝突與歷史快照（Q41–Q50）
-- 範圍型別 daterange/tsrange 與 &&、*、@>、range_agg、multirange 在 T-SQL 都不存在 -> 一律改以 [起, 迄) 兩欄位 + 比較運算子表達
\echo '### Q41'
-- @R a.stay_period && b.stay_period -> a.check_in < b.check_out AND b.check_in < a.check_out；交集 * -> 取較晚的入住與較早的退房（CASE）
SELECT a.room_id, a.res_id AS res_a, b.res_id AS res_b, a.status AS status_a, b.status AS status_b,
       CONVERT(varchar(10), CASE WHEN a.check_in > b.check_in THEN a.check_in ELSE b.check_in END, 23) AS overlap_from,
       CONVERT(varchar(10), CASE WHEN a.check_out < b.check_out THEN a.check_out ELSE b.check_out END, 23) AS overlap_to
FROM booking.reservations a
JOIN booking.reservations b ON b.room_id = a.room_id AND b.res_id > a.res_id
WHERE a.status <> 'CANCELLED' AND b.status <> 'CANCELLED' AND a.check_in < b.check_out AND b.check_in < a.check_out
ORDER BY a.room_id, a.res_id, b.res_id;

\echo '### Q41-greatest'
-- @R SQL Server 2022 的 GREATEST/LEAST（Babelfish 是否支援，測試之）
-- @ALIAS Q41
SELECT a.room_id, a.res_id AS res_a, b.res_id AS res_b, a.status AS status_a, b.status AS status_b,
       CONVERT(varchar(10), GREATEST(a.check_in, b.check_in), 23) AS overlap_from,
       CONVERT(varchar(10), LEAST(a.check_out, b.check_out), 23) AS overlap_to
FROM booking.reservations a
JOIN booking.reservations b ON b.room_id = a.room_id AND b.res_id > a.res_id
WHERE a.status <> 'CANCELLED' AND b.status <> 'CANCELLED' AND a.check_in < b.check_out AND b.check_in < a.check_out
ORDER BY a.room_id, a.res_id, b.res_id;

\echo '### Q42-constraint-pg'
-- @P pg_constraint / pg_get_constraintdef 為 PG 目錄；T-SQL 無 EXCLUDE 約束（見 Q42-exclude-attempt）

\echo '### Q42-demo-pg'
-- @P 示範 EXCLUDE USING gist 擋下重疊 CONFIRMED（SQLSTATE 23P01）；T-SQL 沒有等價約束，只能用觸發程序或 SERIALIZABLE 交易內檢查

\echo '### Q42-exclude-attempt'
-- @U EXCLUDE 約束 DDL 在 T-SQL / Babelfish 都不存在（語法錯誤）；以 CREATE TABLE 試之，不動既有表
create table booking.tmp_excl_attempt (room_id int, a date, b date, constraint x_ex exclude using gist (room_id with =))
\g

\echo '### Q42'
-- @S 還原後核對：Seed 仍為 15 筆、CONFIRMED 重疊組數為 0（Babelfish 版因無約束，此為純查詢核對）
SELECT (SELECT COUNT(*) FROM booking.reservations) AS reservations,
       (SELECT COUNT(*) FROM booking.reservations a JOIN booking.reservations b
          ON b.room_id = a.room_id AND b.res_id > a.res_id
         AND a.status = 'CONFIRMED' AND b.status = 'CONFIRMED'
         AND a.check_in < b.check_out AND b.check_in < a.check_out) AS confirmed_overlaps;

\echo '### Q43'
-- @R 僅 schema 前綴與 to_char -> CONVERT；掃描線邏輯相同
WITH ev AS (
  SELECT check_in AS d, 1 AS delta FROM booking.reservations WHERE status <> 'CANCELLED'
  UNION ALL
  SELECT check_out, -1 FROM booking.reservations WHERE status <> 'CANCELLED'),
daily AS (SELECT d, SUM(delta) AS net FROM ev GROUP BY d)
SELECT CONVERT(varchar(10), d, 23) AS event_day, net, SUM(net) OVER (ORDER BY d) AS occupied
FROM daily ORDER BY d;

\echo '### Q43-peak'
-- @R 同上
WITH ev AS (
  SELECT check_in AS d, 1 AS delta FROM booking.reservations WHERE status <> 'CANCELLED'
  UNION ALL
  SELECT check_out, -1 FROM booking.reservations WHERE status <> 'CANCELLED'),
daily AS (SELECT d, SUM(net_) AS net FROM (SELECT d, delta AS net_ FROM ev) e GROUP BY d),
occ AS (SELECT d, SUM(net) OVER (ORDER BY d) AS occupied, LEAD(d) OVER (ORDER BY d) AS next_d FROM daily)
SELECT CONVERT(varchar(10), d, 23) AS peak_from, CONVERT(varchar(10), next_d, 23) AS peak_to, occupied
FROM occ WHERE occupied = (SELECT MAX(occupied) FROM occ)
ORDER BY d;

\echo '### Q44-detail'
-- @R stay_period * daterange(valid_from, valid_to)（valid_to NULL = 無上限）-> 兩欄位比較 + CASE 取交集
SELECT r.res_id, r.room_id, CONVERT(varchar(10), s.lo, 23) AS seg_from, CONVERT(varchar(10), s.hi, 23) AS seg_to,
       DATEDIFF(DAY, s.lo, s.hi) AS nights, h.nightly_rate, DATEDIFF(DAY, s.lo, s.hi) * h.nightly_rate AS amount
FROM booking.reservations r
JOIN booking.rate_history h ON h.room_id = r.room_id AND r.check_in < COALESCE(h.valid_to, CAST('9999-12-31' AS date)) AND h.valid_from < r.check_out
CROSS APPLY (SELECT CASE WHEN r.check_in > h.valid_from THEN r.check_in ELSE h.valid_from END AS lo,
                    CASE WHEN r.check_out < COALESCE(h.valid_to, r.check_out) THEN r.check_out ELSE COALESCE(h.valid_to, r.check_out) END AS hi) s
WHERE r.res_id IN (9, 10, 13)
ORDER BY r.res_id, s.lo;

\echo '### Q44'
-- @R LEFT JOIN LATERAL ... ON TRUE -> OUTER APPLY；無費率列時 PG 的 daterange(NULL,NULL) 為無界 -> 交集等於整段住宿，故 CASE 以 h 為 NULL 時取住宿本身（重現 PG 行為）
SELECT r.res_id, r.room_id, DATEDIFF(DAY, r.check_in, r.check_out) AS nights,
       COALESCE(SUM(DATEDIFF(DAY, s.lo, s.hi)), 0) AS priced_nights,
       COALESCE(SUM(DATEDIFF(DAY, s.lo, s.hi) * h.nightly_rate), 0) AS amount
FROM booking.reservations r
LEFT JOIN booking.rate_history h ON h.room_id = r.room_id AND r.check_in < COALESCE(h.valid_to, CAST('9999-12-31' AS date)) AND h.valid_from < r.check_out
OUTER APPLY (SELECT CASE WHEN h.valid_from IS NULL OR r.check_in > h.valid_from THEN r.check_in ELSE h.valid_from END AS lo,
                    CASE WHEN r.check_out < COALESCE(h.valid_to, r.check_out) THEN r.check_out ELSE COALESCE(h.valid_to, r.check_out) END AS hi) s
WHERE r.status <> 'CANCELLED'
GROUP BY r.res_id, r.room_id, r.check_in, r.check_out
ORDER BY r.res_id;

\echo '### Q45'
-- @R FILTER + @> -> MAX(CASE WHEN valid_from <= d AND (valid_to IS NULL OR d < valid_to) ...)
SELECT rm.room_code,
       MAX(CASE WHEN h.valid_from <= CAST('2026-06-30' AS date) AND (h.valid_to IS NULL OR CAST('2026-06-30' AS date) < h.valid_to) THEN h.nightly_rate END) AS rate_0630,
       MAX(CASE WHEN h.valid_from <= CAST('2026-07-10' AS date) AND (h.valid_to IS NULL OR CAST('2026-07-10' AS date) < h.valid_to) THEN h.nightly_rate END) AS rate_0710,
       MAX(CASE WHEN h.valid_from <= CAST('2026-09-01' AS date) AND (h.valid_to IS NULL OR CAST('2026-09-01' AS date) < h.valid_to) THEN h.nightly_rate END) AS rate_0901
FROM booking.rooms rm LEFT JOIN booking.rate_history h ON h.room_id = rm.room_id
GROUP BY rm.room_code ORDER BY rm.room_code;

\echo '### Q46'
-- @R 日期相減 -> DATEDIFF
SELECT rm.room_code, h.rate_id, CONVERT(varchar(10), h.valid_from, 23) AS valid_from, CONVERT(varchar(10), h.valid_to, 23) AS valid_to,
       CONVERT(varchar(10), h.next_from, 23) AS next_from,
       CASE WHEN h.valid_to IS NULL OR h.valid_to > h.next_from THEN 'OVERLAP' ELSE 'GAP' END AS issue,
       ABS(COALESCE(DATEDIFF(DAY, h.valid_to, h.next_from), 0)) AS days
FROM (SELECT *, LEAD(valid_from) OVER (PARTITION BY room_id ORDER BY valid_from) AS next_from FROM booking.rate_history) h
JOIN booking.rooms rm ON rm.room_id = h.room_id
WHERE h.next_from IS NOT NULL AND (h.valid_to IS NULL OR h.valid_to <> h.next_from)
ORDER BY rm.room_code, h.valid_from;

\echo '### Q46-rangeagg-pg'
-- @P range_agg 與 multirange 為 PG 專屬型別；T-SQL 的等價做法即上面 Q46 的 LEAD 缺口/重疊檢查

\echo '### Q47'
-- @R 兩條費率軸交集：a.p && b.p 與 a.p * b.p -> 比較 + CASE（上界 NULL = 無上限，取另一邊）
SELECT CONVERT(varchar(10), CASE WHEN a.valid_from > b.valid_from THEN a.valid_from ELSE b.valid_from END, 23) AS seg_from,
       CONVERT(varchar(10), CASE WHEN a.valid_to IS NULL THEN b.valid_to WHEN b.valid_to IS NULL THEN a.valid_to
                                 WHEN a.valid_to < b.valid_to THEN a.valid_to ELSE b.valid_to END, 23) AS seg_to,
       a.nightly_rate AS r101_rate, b.nightly_rate AS r102_rate, b.nightly_rate - a.nightly_rate AS diff
FROM (SELECT nightly_rate, valid_from, valid_to FROM booking.rate_history WHERE room_id = 1) a
JOIN (SELECT nightly_rate, valid_from, valid_to FROM booking.rate_history WHERE room_id = 2) b
  ON a.valid_from < COALESCE(b.valid_to, CAST('9999-12-31' AS date)) AND b.valid_from < COALESCE(a.valid_to, CAST('9999-12-31' AS date))
ORDER BY CASE WHEN a.valid_from > b.valid_from THEN a.valid_from ELSE b.valid_from END;

\echo '### Q48'
-- @R datemultirange 差集 -> 7/1~7/30 逐日日曆排除被占用日，再分島取 >= 3 晚（free_to 為最後空檔日 + 1）
WITH cal AS (SELECT CAST('2026-07-01' AS date) AS d UNION ALL SELECT DATEADD(DAY, 1, d) FROM cal WHERE d < CAST('2026-07-30' AS date)),
fd AS (SELECT rm.room_id, rm.room_code, c.d FROM booking.rooms rm CROSS JOIN cal c
       WHERE NOT EXISTS (SELECT 1 FROM booking.reservations r WHERE r.room_id = rm.room_id AND r.status <> 'CANCELLED' AND r.check_in <= c.d AND c.d < r.check_out)),
g AS (SELECT *, DATEADD(DAY, -ROW_NUMBER() OVER (PARTITION BY room_id ORDER BY d), d) AS grp FROM fd)
SELECT room_code, CONVERT(varchar(10), MIN(d), 23) AS free_from, CONVERT(varchar(10), DATEADD(DAY, 1, MAX(d)), 23) AS free_to, COUNT(*) AS nights
FROM g GROUP BY room_code, room_id, grp
HAVING COUNT(*) >= 3
ORDER BY room_code, MIN(d);

\echo '### Q49'
-- @R tsrange 交集 + generate_series(逐日) + ISODOW -> 數字表（0~9 天，深度保護）+ 以 1900-01-01（週一）為基準的 DATEDIFF % 7 判斷週一至週五 + CASE 取交集；Dy -> LEFT(DATENAME(WEEKDAY),3)
WITH tickets AS (SELECT ticket_id, opened_at, closed_at FROM (VALUES
    ('T1', CAST('2026-06-05 16:00:00' AS datetime2), CAST('2026-06-08 10:30:00' AS datetime2)),
    ('T2', CAST('2026-06-09 08:00:00' AS datetime2), CAST('2026-06-09 12:00:00' AS datetime2)),
    ('T3', CAST('2026-06-10 19:00:00' AS datetime2), CAST('2026-06-11 09:15:00' AS datetime2)),
    ('T4', CAST('2026-06-12 17:30:00' AS datetime2), CAST('2026-06-15 17:30:00' AS datetime2)),
    ('T5', CAST('2026-06-13 10:00:00' AS datetime2), CAST('2026-06-14 15:00:00' AS datetime2))) AS v(ticket_id, opened_at, closed_at)),
n AS (SELECT n FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS v(n)),
seg AS (
  SELECT t.ticket_id, x.d,
         CASE WHEN DATEADD(HOUR, 9, x.d) > t.opened_at THEN DATEADD(HOUR, 9, x.d) ELSE t.opened_at END AS lo,
         CASE WHEN DATEADD(HOUR, 18, x.d) < t.closed_at THEN DATEADD(HOUR, 18, x.d) ELSE t.closed_at END AS hi
  FROM tickets t CROSS JOIN n
  CROSS APPLY (SELECT DATEADD(DAY, n.n, CAST(CAST(t.opened_at AS date) AS datetime2)) AS d) x
  WHERE x.d <= t.closed_at AND DATEDIFF(DAY, CAST('1900-01-01' AS datetime2), x.d) % 7 < 5)
SELECT t.ticket_id,
       SUBSTRING(CONVERT(varchar(19), t.opened_at, 120), 6, 11) + ' ' + LEFT(DATENAME(WEEKDAY, t.opened_at), 3) AS opened,
       SUBSTRING(CONVERT(varchar(19), t.closed_at, 120), 6, 11) + ' ' + LEFT(DATENAME(WEEKDAY, t.closed_at), 3) AS closed,
       ROUND(DATEDIFF(SECOND, t.opened_at, t.closed_at) / 3600.0, 2) AS wall_hours,
       ROUND(COALESCE(SUM(CASE WHEN s.hi > s.lo THEN DATEDIFF(SECOND, s.lo, s.hi) END), 0) / 3600.0, 2) AS business_hours
FROM tickets t LEFT JOIN seg s ON s.ticket_id = t.ticket_id
GROUP BY t.ticket_id, t.opened_at, t.closed_at
ORDER BY t.ticket_id;

\echo '### Q50'
-- @R LATERAL generate_series 逐日展開 + tsrange 交集 -> 數字表 + CASE 取交集，保留交集非空者
WITH shifts AS (SELECT shift_id, emp_id, start_at, end_at FROM (VALUES
    ('S1', 7, CAST('2026-06-01 22:00:00' AS datetime2), CAST('2026-06-02 06:00:00' AS datetime2)),
    ('S2', 8, CAST('2026-06-02 18:00:00' AS datetime2), CAST('2026-06-03 02:30:00' AS datetime2)),
    ('S3', 9, CAST('2026-06-03 09:00:00' AS datetime2), CAST('2026-06-03 17:00:00' AS datetime2)),
    ('S4', 7, CAST('2026-06-05 23:00:00' AS datetime2), CAST('2026-06-07 01:00:00' AS datetime2))) AS v(shift_id, emp_id, start_at, end_at)),
n AS (SELECT n FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS v(n)),
seg AS (
  SELECT s.shift_id, s.emp_id, x.d,
         CASE WHEN x.d > s.start_at THEN x.d ELSE s.start_at END AS lo,
         CASE WHEN DATEADD(DAY, 1, x.d) < s.end_at THEN DATEADD(DAY, 1, x.d) ELSE s.end_at END AS hi
  FROM shifts s CROSS JOIN n
  CROSS APPLY (SELECT DATEADD(DAY, n.n, CAST(CAST(s.start_at AS date) AS datetime2)) AS d) x
  WHERE x.d <= s.end_at)
SELECT shift_id, emp_id, CONVERT(varchar(10), d, 23) AS work_day, ROUND(DATEDIFF(SECOND, lo, hi) / 3600.0, 2) AS hours
FROM seg WHERE hi > lo
ORDER BY shift_id, d;
