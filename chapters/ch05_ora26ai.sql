-- 《經典 SQL 一百題》第 5 章：區間重疊、排程衝突與歷史快照（Q41–Q50）（Oracle AI Database 26ai Free）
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

COLUMN status_a FORMAT A9
COLUMN status_b FORMAT A9
COLUMN overlap_from FORMAT A12
COLUMN overlap_to FORMAT A10
COLUMN check_in FORMAT A10
COLUMN check_out FORMAT A10
COLUMN event_day FORMAT A10
COLUMN peak_from FORMAT A10
COLUMN peak_to FORMAT A10
COLUMN seg_from FORMAT A10
COLUMN seg_to FORMAT A10
COLUMN room_code FORMAT A9
COLUMN valid_from FORMAT A10
COLUMN valid_to FORMAT A10
COLUMN next_from FORMAT A10
COLUMN issue FORMAT A7
COLUMN free_from FORMAT A10
COLUMN free_to FORMAT A10
COLUMN ticket_id FORMAT A9
COLUMN opened FORMAT A16
COLUMN closed FORMAT A16
COLUMN shift_id FORMAT A8
COLUMN work_day FORMAT A10
COLUMN msg FORMAT A70
SET SERVEROUTPUT ON

PROMPT ### Q41
-- Oracle 沒有區間型別：重疊 = a.入住 < b.退房 AND b.入住 < a.退房；交集 = GREATEST(起) ~ LEAST(迄)
SELECT a.room_id, a.res_id AS res_a, b.res_id AS res_b, a.status AS status_a, b.status AS status_b,
       TO_CHAR(GREATEST(a.check_in, b.check_in), 'YYYY-MM-DD') AS overlap_from,
       TO_CHAR(LEAST(a.check_out, b.check_out), 'YYYY-MM-DD') AS overlap_to
FROM reservations a
JOIN reservations b ON b.room_id = a.room_id AND b.res_id > a.res_id
WHERE a.status <> 'CANCELLED' AND b.status <> 'CANCELLED' AND a.check_in < b.check_out AND b.check_in < a.check_out
ORDER BY a.room_id, a.res_id, b.res_id;

PROMPT ### Q42-demo-ora
-- Oracle 沒有 EXCLUDE 約束：交易內先鎖「父列」rooms（FOR UPDATE）序列化同房寫入，再檢查重疊後才 INSERT；
-- 示範結束 ROLLBACK，Seed 不變
DECLARE
  PROCEDURE book(p_id NUMBER, p_room NUMBER, p_in DATE, p_out DATE, p_status VARCHAR2) IS
    v_room NUMBER; v_cnt NUMBER;
  BEGIN
    SELECT room_id INTO v_room FROM rooms WHERE room_id = p_room FOR UPDATE;
    IF p_status = 'CONFIRMED' THEN
      SELECT COUNT(*) INTO v_cnt FROM reservations
      WHERE room_id = p_room AND status = 'CONFIRMED' AND check_in < p_out AND p_in < check_out;
    ELSE v_cnt := 0; END IF;
    IF v_cnt > 0 THEN
      DBMS_OUTPUT.PUT_LINE('Q42 rejected ' || p_id || ': overlaps ' || v_cnt || ' CONFIRMED reservation(s)');
    ELSE
      INSERT INTO reservations (res_id, room_id, guest_name, check_in, check_out, status)
      VALUES (p_id, p_room, 'TEST', p_in, p_out, p_status);
      DBMS_OUTPUT.PUT_LINE('Q42 inserted ' || p_id || ' (' || p_status || ')');
    END IF;
  END;
BEGIN
  book(901, 1, DATE '2026-07-02', DATE '2026-07-03', 'CONFIRMED');
  book(902, 1, DATE '2026-07-02', DATE '2026-07-03', 'HOLD');
  book(903, 1, DATE '2026-07-06', DATE '2026-07-08', 'CONFIRMED');
  ROLLBACK;
END;
/

PROMPT ### Q42
SELECT (SELECT COUNT(*) FROM reservations) AS reservations,
       (SELECT COUNT(*) FROM reservations a JOIN reservations b
          ON b.room_id = a.room_id AND b.res_id > a.res_id
         AND a.status = 'CONFIRMED' AND b.status = 'CONFIRMED'
         AND a.check_in < b.check_out AND b.check_in < a.check_out) AS confirmed_overlaps
FROM dual;

PROMPT ### Q43
WITH ev AS (
  SELECT check_in AS d, 1 AS delta FROM reservations WHERE status <> 'CANCELLED'
  UNION ALL
  SELECT check_out, -1 FROM reservations WHERE status <> 'CANCELLED'
), daily AS (SELECT d, SUM(delta) AS net FROM ev GROUP BY d)
SELECT TO_CHAR(d, 'YYYY-MM-DD') AS event_day, net, SUM(net) OVER (ORDER BY d) AS occupied
FROM daily ORDER BY d;

PROMPT ### Q43-peak
WITH ev AS (
  SELECT check_in AS d, 1 AS delta FROM reservations WHERE status <> 'CANCELLED'
  UNION ALL
  SELECT check_out, -1 FROM reservations WHERE status <> 'CANCELLED'
), daily AS (SELECT d, SUM(delta) AS net FROM ev GROUP BY d),
occ AS (SELECT d, SUM(net) OVER (ORDER BY d) AS occupied, LEAD(d) OVER (ORDER BY d) AS next_d FROM daily)
SELECT TO_CHAR(d, 'YYYY-MM-DD') AS peak_from, TO_CHAR(next_d, 'YYYY-MM-DD') AS peak_to, occupied
FROM occ WHERE occupied = (SELECT MAX(occupied) FROM occ)
ORDER BY d;

PROMPT ### Q44-detail
-- 交集起 = GREATEST(入住, 生效)，交集迄 = LEAST(退房, NVL(失效, 遠未來))
SELECT r.res_id, r.room_id, TO_CHAR(GREATEST(r.check_in, h.valid_from), 'YYYY-MM-DD') AS seg_from,
       TO_CHAR(LEAST(r.check_out, NVL(h.valid_to, DATE '9999-12-31')), 'YYYY-MM-DD') AS seg_to,
       LEAST(r.check_out, NVL(h.valid_to, DATE '9999-12-31')) - GREATEST(r.check_in, h.valid_from) AS nights,
       h.nightly_rate,
       (LEAST(r.check_out, NVL(h.valid_to, DATE '9999-12-31')) - GREATEST(r.check_in, h.valid_from)) * h.nightly_rate AS amount
FROM reservations r
JOIN rate_history h ON h.room_id = r.room_id
 AND h.valid_from < r.check_out AND r.check_in < NVL(h.valid_to, DATE '9999-12-31')
WHERE r.res_id IN (9, 10, 13)
ORDER BY r.res_id, GREATEST(r.check_in, h.valid_from);

PROMPT ### Q44
SELECT r.res_id, r.room_id, r.check_out - r.check_in AS nights,
       NVL(SUM(LEAST(r.check_out, NVL(h.valid_to, DATE '9999-12-31')) - GREATEST(r.check_in, h.valid_from)), 0) AS priced_nights,
       NVL(SUM((LEAST(r.check_out, NVL(h.valid_to, DATE '9999-12-31')) - GREATEST(r.check_in, h.valid_from)) * h.nightly_rate), 0) AS amount
FROM reservations r
LEFT JOIN rate_history h ON h.room_id = r.room_id
 AND h.valid_from < r.check_out AND r.check_in < NVL(h.valid_to, DATE '9999-12-31')
WHERE r.status <> 'CANCELLED'
GROUP BY r.res_id, r.room_id, r.check_in, r.check_out
ORDER BY r.res_id;

PROMPT ### Q45
SELECT rm.room_code,
       MAX(CASE WHEN h.valid_from <= DATE '2026-06-30' AND (h.valid_to IS NULL OR DATE '2026-06-30' < h.valid_to) THEN h.nightly_rate END) AS rate_0630,
       MAX(CASE WHEN h.valid_from <= DATE '2026-07-10' AND (h.valid_to IS NULL OR DATE '2026-07-10' < h.valid_to) THEN h.nightly_rate END) AS rate_0710,
       MAX(CASE WHEN h.valid_from <= DATE '2026-09-01' AND (h.valid_to IS NULL OR DATE '2026-09-01' < h.valid_to) THEN h.nightly_rate END) AS rate_0901
FROM rooms rm LEFT JOIN rate_history h ON h.room_id = rm.room_id
GROUP BY rm.room_code ORDER BY rm.room_code;

PROMPT ### Q46
SELECT rm.room_code, h.rate_id, TO_CHAR(h.valid_from, 'YYYY-MM-DD') AS valid_from, TO_CHAR(h.valid_to, 'YYYY-MM-DD') AS valid_to,
       TO_CHAR(h.next_from, 'YYYY-MM-DD') AS next_from,
       CASE WHEN h.valid_to IS NULL OR h.valid_to > h.next_from THEN 'OVERLAP' ELSE 'GAP' END AS issue,
       ABS(NVL(h.next_from - h.valid_to, 0)) AS days
FROM (SELECT x.*, LEAD(valid_from) OVER (PARTITION BY room_id ORDER BY valid_from) AS next_from FROM rate_history x) h
JOIN rooms rm ON rm.room_id = h.room_id
WHERE h.next_from IS NOT NULL AND (h.valid_to IS NULL OR h.valid_to <> h.next_from)
ORDER BY rm.room_code, h.valid_from;

PROMPT ### Q47
SELECT TO_CHAR(GREATEST(a.valid_from, b.valid_from), 'YYYY-MM-DD') AS seg_from,
       CASE WHEN a.valid_to IS NULL AND b.valid_to IS NULL THEN NULL
            ELSE TO_CHAR(LEAST(NVL(a.valid_to, DATE '9999-12-31'), NVL(b.valid_to, DATE '9999-12-31')), 'YYYY-MM-DD') END AS seg_to,
       a.nightly_rate AS r101_rate, b.nightly_rate AS r102_rate, b.nightly_rate - a.nightly_rate AS diff
FROM (SELECT * FROM rate_history WHERE room_id = 1) a
JOIN (SELECT * FROM rate_history WHERE room_id = 2) b
  ON a.valid_from < NVL(b.valid_to, DATE '9999-12-31') AND b.valid_from < NVL(a.valid_to, DATE '9999-12-31')
ORDER BY GREATEST(a.valid_from, b.valid_from);

PROMPT ### Q48
-- 日曆展開（每房 30 晚）扣掉已占用的夜，再以 MATCH_RECOGNIZE 找連續 >= 3 晚的空檔
WITH cal AS (SELECT DATE '2026-07-01' + LEVEL - 1 AS d FROM dual CONNECT BY LEVEL <= 30),
free_nights AS (
  SELECT rm.room_id, rm.room_code, c.d
  FROM rooms rm CROSS JOIN cal c
  WHERE NOT EXISTS (SELECT 1 FROM reservations r
                    WHERE r.room_id = rm.room_id AND r.status <> 'CANCELLED' AND c.d >= r.check_in AND c.d < r.check_out)
)
SELECT room_code, TO_CHAR(s, 'YYYY-MM-DD') AS free_from, TO_CHAR(e + 1, 'YYYY-MM-DD') AS free_to, nights
FROM free_nights
MATCH_RECOGNIZE (
  PARTITION BY room_code ORDER BY d
  MEASURES FIRST(d) AS s, LAST(d) AS e, COUNT(*) AS nights
  PATTERN (A B{2,})
  DEFINE B AS d = PREV(d) + 1
)
ORDER BY room_code, s;

PROMPT ### Q49
-- CONNECT BY 產生工作日曆，GREATEST/LEAST 取每天 09:00–18:00 與工單的交集（DATE 相減 × 24 = 小時）
WITH tickets AS (
    SELECT 'T1' AS ticket_id, TO_DATE('2026-06-05 16:00:00','YYYY-MM-DD HH24:MI:SS') AS opened_at, TO_DATE('2026-06-08 10:30:00','YYYY-MM-DD HH24:MI:SS') AS closed_at FROM dual UNION ALL
    SELECT 'T2' AS ticket_id, TO_DATE('2026-06-09 08:00:00','YYYY-MM-DD HH24:MI:SS') AS opened_at, TO_DATE('2026-06-09 12:00:00','YYYY-MM-DD HH24:MI:SS') AS closed_at FROM dual UNION ALL
    SELECT 'T3' AS ticket_id, TO_DATE('2026-06-10 19:00:00','YYYY-MM-DD HH24:MI:SS') AS opened_at, TO_DATE('2026-06-11 09:15:00','YYYY-MM-DD HH24:MI:SS') AS closed_at FROM dual UNION ALL
    SELECT 'T4' AS ticket_id, TO_DATE('2026-06-12 17:30:00','YYYY-MM-DD HH24:MI:SS') AS opened_at, TO_DATE('2026-06-15 17:30:00','YYYY-MM-DD HH24:MI:SS') AS closed_at FROM dual UNION ALL
    SELECT 'T5' AS ticket_id, TO_DATE('2026-06-13 10:00:00','YYYY-MM-DD HH24:MI:SS') AS opened_at, TO_DATE('2026-06-14 15:00:00','YYYY-MM-DD HH24:MI:SS') AS closed_at FROM dual),
cal AS (SELECT DATE '2026-06-01' + LEVEL - 1 AS d FROM dual CONNECT BY LEVEL <= 30
        ), work AS (
  SELECT t.ticket_id,
         GREATEST(c.d + 9/24, t.opened_at) AS s, LEAST(c.d + 18/24, t.closed_at) AS e
  FROM tickets t JOIN cal c ON c.d >= TRUNC(t.opened_at) AND c.d <= t.closed_at
  WHERE TO_CHAR(c.d, 'DY', 'NLS_DATE_LANGUAGE=AMERICAN') NOT IN ('SAT', 'SUN')
)
SELECT t.ticket_id, TO_CHAR(t.opened_at, 'MM-DD HH24:MI Dy', 'NLS_DATE_LANGUAGE=AMERICAN') AS opened,
       TO_CHAR(t.closed_at, 'MM-DD HH24:MI Dy', 'NLS_DATE_LANGUAGE=AMERICAN') AS closed,
       ROUND((t.closed_at - t.opened_at) * 24, 2) AS wall_hours,
       ROUND(NVL(SUM(CASE WHEN w.e > w.s THEN (w.e - w.s) * 24 END), 0), 2) AS business_hours
FROM tickets t LEFT JOIN work w ON w.ticket_id = t.ticket_id
GROUP BY t.ticket_id, t.opened_at, t.closed_at
ORDER BY t.ticket_id;

PROMPT ### Q50
-- CROSS APPLY + 相關 CONNECT BY 逐日展開，LEAST/GREATEST 切出每天的工時
WITH shifts AS (
    SELECT 'S1' AS shift_id, 7 AS emp_id, TO_DATE('2026-06-01 22:00:00','YYYY-MM-DD HH24:MI:SS') AS start_at, TO_DATE('2026-06-02 06:00:00','YYYY-MM-DD HH24:MI:SS') AS end_at FROM dual UNION ALL
    SELECT 'S2' AS shift_id, 8 AS emp_id, TO_DATE('2026-06-02 18:00:00','YYYY-MM-DD HH24:MI:SS') AS start_at, TO_DATE('2026-06-03 02:30:00','YYYY-MM-DD HH24:MI:SS') AS end_at FROM dual UNION ALL
    SELECT 'S3' AS shift_id, 9 AS emp_id, TO_DATE('2026-06-03 09:00:00','YYYY-MM-DD HH24:MI:SS') AS start_at, TO_DATE('2026-06-03 17:00:00','YYYY-MM-DD HH24:MI:SS') AS end_at FROM dual UNION ALL
    SELECT 'S4' AS shift_id, 7 AS emp_id, TO_DATE('2026-06-05 23:00:00','YYYY-MM-DD HH24:MI:SS') AS start_at, TO_DATE('2026-06-07 01:00:00','YYYY-MM-DD HH24:MI:SS') AS end_at FROM dual)
SELECT s.shift_id, s.emp_id, TO_CHAR(d.d, 'YYYY-MM-DD') AS work_day,
       ROUND((LEAST(s.end_at, d.d + 1) - GREATEST(s.start_at, d.d)) * 24, 2) AS hours
FROM shifts s
CROSS APPLY (SELECT TRUNC(s.start_at) + LEVEL - 1 AS d FROM dual
             CONNECT BY LEVEL <= TRUNC(s.end_at) - TRUNC(s.start_at) + 1) d
WHERE LEAST(s.end_at, d.d + 1) > GREATEST(s.start_at, d.d)
ORDER BY s.shift_id, d.d;

EXIT
