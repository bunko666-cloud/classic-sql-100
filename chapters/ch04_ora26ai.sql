-- 《經典 SQL 一百題》第 4 章：連續區間、斷點與模式比對（Q31–Q40）（Oracle AI Database 26ai Free）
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

COLUMN start_date FORMAT A10
COLUMN end_date FORMAT A10
COLUMN symbol FORMAT A6
COLUMN peak_date FORMAT A10
COLUMN bottom_date FORMAT A11
COLUMN window_end FORMAT A14
COLUMN signup FORMAT A10
COLUMN dormant_from FORMAT A12
COLUMN reactivated_on FORMAT A14
COLUMN room_code FORMAT A9
COLUMN base_from FORMAT A10
COLUMN final_from FORMAT A10
COLUMN free_from FORMAT A10
COLUMN free_to FORMAT A10
COLUMN busy FORMAT A60

PROMPT ### Q31-nodistinct
SELECT user_id, TO_CHAR(MIN(login_date), 'YYYY-MM-DD') AS start_date, TO_CHAR(MAX(login_date), 'YYYY-MM-DD') AS end_date, COUNT(*) AS days
FROM (SELECT user_id, login_date, login_date - ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date) AS grp
      FROM user_logins WHERE user_id = 1)
GROUP BY user_id, grp ORDER BY MIN(login_date);

PROMPT ### Q31-islands
-- MATCH_RECOGNIZE：A 開頭、B* 為「恰好是前一天 + 1」的連續日
SELECT user_id, TO_CHAR(s, 'YYYY-MM-DD') AS start_date, TO_CHAR(e, 'YYYY-MM-DD') AS end_date, days
FROM (SELECT DISTINCT user_id, login_date FROM user_logins)
MATCH_RECOGNIZE (
  PARTITION BY user_id ORDER BY login_date
  MEASURES FIRST(login_date) AS s, LAST(login_date) AS e, COUNT(*) AS days
  PATTERN (A B*)
  DEFINE B AS login_date = PREV(login_date) + 1
)
ORDER BY user_id, s;

PROMPT ### Q31
SELECT user_id, TO_CHAR(s, 'YYYY-MM-DD') AS start_date, TO_CHAR(e, 'YYYY-MM-DD') AS end_date, days
FROM (SELECT DISTINCT user_id, login_date FROM user_logins)
MATCH_RECOGNIZE (
  PARTITION BY user_id ORDER BY login_date
  MEASURES FIRST(login_date) AS s, LAST(login_date) AS e, COUNT(*) AS days
  PATTERN (A B*)
  DEFINE B AS login_date = PREV(login_date) + 1
)
QUALIFY ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY days DESC, s) = 1
ORDER BY user_id;

PROMPT ### Q32
-- 只要把 DEFINE 改成「<= 前一天 + 2」就容許中斷 1 天
SELECT user_id, TO_CHAR(s, 'YYYY-MM-DD') AS start_date, TO_CHAR(e, 'YYYY-MM-DD') AS end_date, e - s + 1 AS span_days, login_days
FROM (SELECT DISTINCT user_id, login_date FROM user_logins)
MATCH_RECOGNIZE (
  PARTITION BY user_id ORDER BY login_date
  MEASURES FIRST(login_date) AS s, LAST(login_date) AS e, COUNT(*) AS login_days
  PATTERN (A B*)
  DEFINE B AS login_date <= PREV(login_date) + 2
)
QUALIFY ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY e - s DESC, s) = 1
ORDER BY user_id;

PROMPT ### Q33
SELECT event_id + 1 AS gap_start, next_id - 1 AS gap_end, next_id - event_id - 1 AS missing
FROM (SELECT event_id, LEAD(event_id) OVER (ORDER BY event_id) AS next_id FROM app_events)
WHERE next_id - event_id > 1
ORDER BY gap_start;

PROMPT ### Q33-mr-ora
-- MATCH_RECOGNIZE 版：兩列一組（A, B），B 比 A 大超過 1 即缺口；SKIP TO LAST B 讓 B 成為下一組的 A
SELECT gap_start, gap_end, gap_end - gap_start + 1 AS missing
FROM app_events
MATCH_RECOGNIZE (
  ORDER BY event_id
  MEASURES A.event_id + 1 AS gap_start, B.event_id - 1 AS gap_end
  AFTER MATCH SKIP TO LAST B
  PATTERN (A B)
  DEFINE B AS event_id > PREV(event_id) + 1
)
ORDER BY gap_start;

PROMPT ### Q34
-- Oracle 經典「A* B」合併法：A 定義為「目前為止最大的退房日 >= 下一列的入住日」
SELECT room_id, TO_CHAR(s, 'YYYY-MM-DD') AS start_date, TO_CHAR(e, 'YYYY-MM-DD') AS end_date, e - s AS nights
FROM (SELECT room_id, check_in, check_out FROM reservations WHERE status <> 'CANCELLED')
MATCH_RECOGNIZE (
  PARTITION BY room_id ORDER BY check_in, check_out
  MEASURES FIRST(check_in) AS s, MAX(check_out) AS e
  PATTERN (A* B)
  DEFINE A AS MAX(check_out) >= NEXT(check_in)
)
ORDER BY room_id, s;

PROMPT ### Q34-islands-ora
-- 對照：不用 MATCH_RECOGNIZE 的「前面所有列最大退房日」切島法
SELECT room_id, TO_CHAR(MIN(check_in), 'YYYY-MM-DD') AS start_date, TO_CHAR(MAX(check_out), 'YYYY-MM-DD') AS end_date, MAX(check_out) - MIN(check_in) AS nights
FROM (SELECT x.*, SUM(new_isl) OVER (PARTITION BY room_id ORDER BY check_in, check_out) AS isl
      FROM (SELECT room_id, check_in, check_out,
                   CASE WHEN check_in <= MAX(check_out) OVER (PARTITION BY room_id ORDER BY check_in, check_out
                                                              ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) THEN 0 ELSE 1 END AS new_isl
            FROM reservations WHERE status <> 'CANCELLED') x)
GROUP BY room_id, isl
ORDER BY room_id, MIN(check_in);

PROMPT ### Q35
SELECT symbol, TO_CHAR(start_d, 'YYYY-MM-DD') AS start_date, TO_CHAR(end_d, 'YYYY-MM-DD') AS end_date, up_days,
       start_price, end_price, ROUND(100 * (end_price / start_price - 1), 2) AS gain_pct
FROM stock_ticks
MATCH_RECOGNIZE (
  PARTITION BY symbol ORDER BY trade_date
  MEASURES STRT.trade_date AS start_d, LAST(UP.trade_date) AS end_d, COUNT(UP.*) AS up_days,
           STRT.close_price AS start_price, LAST(UP.close_price) AS end_price
  ONE ROW PER MATCH
  PATTERN (STRT UP{3,})
  DEFINE UP AS close_price > PREV(close_price)
)
ORDER BY symbol, start_d;

PROMPT ### Q36
SELECT symbol, TO_CHAR(peak_d, 'YYYY-MM-DD') AS peak_date, peak_price, TO_CHAR(bottom_d, 'YYYY-MM-DD') AS bottom_date, bottom_price,
       TO_CHAR(end_d, 'YYYY-MM-DD') AS end_date, end_price,
       ROUND(100 * (bottom_price / peak_price - 1), 2) AS drop_pct,
       ROUND(100 * (end_price / bottom_price - 1), 2) AS rebound_pct
FROM stock_ticks
MATCH_RECOGNIZE (
  PARTITION BY symbol ORDER BY trade_date
  MEASURES STRT.trade_date AS peak_d, STRT.close_price AS peak_price,
           LAST(DOWN.trade_date) AS bottom_d, LAST(DOWN.close_price) AS bottom_price,
           LAST(UP.trade_date) AS end_d, LAST(UP.close_price) AS end_price
  ONE ROW PER MATCH
  PATTERN (STRT DOWN+ UP+)
  DEFINE DOWN AS close_price < PREV(close_price),
         UP   AS close_price > PREV(close_price)
)
ORDER BY symbol, peak_d;

PROMPT ### Q37
SELECT user_id, TO_CHAR(occurred_at, 'MM-DD HH24:MI:SS') AS window_end, cnt
FROM (SELECT user_id, occurred_at,
             COUNT(*) OVER (PARTITION BY user_id ORDER BY occurred_at
                            RANGE BETWEEN INTERVAL '10' MINUTE PRECEDING AND CURRENT ROW) AS cnt
      FROM app_events WHERE event_type = 'login_failed')
WHERE cnt >= 5
ORDER BY user_id, occurred_at;

PROMPT ### Q37-summary
SELECT user_id, COUNT(*) AS failures, MAX(cnt) AS max_in_10min
FROM (SELECT user_id, COUNT(*) OVER (PARTITION BY user_id ORDER BY occurred_at
                                     RANGE BETWEEN INTERVAL '10' MINUTE PRECEDING AND CURRENT ROW) AS cnt
      FROM app_events WHERE event_type = 'login_failed')
GROUP BY user_id ORDER BY user_id;

PROMPT ### Q37-mr-ora
-- MATCH_RECOGNIZE 版：從第一次失敗起 10 分鐘內連續 ≥ 5 次失敗即成一個「攻擊段」
SELECT user_id, TO_CHAR(first_at, 'MM-DD HH24:MI:SS') AS window_end, failures
FROM (SELECT * FROM app_events WHERE event_type = 'login_failed')
MATCH_RECOGNIZE (
  PARTITION BY user_id ORDER BY occurred_at
  MEASURES FIRST(occurred_at) AS first_at, COUNT(*) AS failures
  PATTERN (F{5,})
  DEFINE F AS occurred_at <= FIRST(occurred_at) + INTERVAL '10' MINUTE
)
ORDER BY user_id;

PROMPT ### Q38
-- MATCH_RECOGNIZE 狀態模式：A（沉睡前最後一單）緊接 W（距 A > 60 天的喚醒單）
SELECT m.customer_id, TO_CHAR(c.created_at, 'YYYY-MM-DD') AS signup, f.first_d - TRUNC(CAST(c.created_at AS DATE)) AS days_to_first,
       TO_CHAR(m.dormant_from, 'YYYY-MM-DD') AS dormant_from, TO_CHAR(m.reactivated_on, 'YYYY-MM-DD') AS reactivated_on,
       m.reactivated_on - m.dormant_from AS dormant_days
FROM (SELECT customer_id, order_id, TRUNC(CAST(order_at AS DATE)) AS d FROM orders WHERE status IN ('PAID','SHIPPED'))
MATCH_RECOGNIZE (
  PARTITION BY customer_id ORDER BY d, order_id
  MEASURES A.d AS dormant_from, W.d AS reactivated_on
  AFTER MATCH SKIP TO LAST W
  PATTERN (A W)
  DEFINE W AS d - PREV(d) > 60
) m
JOIN customers c ON c.customer_id = m.customer_id
JOIN (SELECT customer_id, MIN(TRUNC(CAST(order_at AS DATE))) AS first_d FROM orders WHERE status IN ('PAID','SHIPPED') GROUP BY customer_id) f
  ON f.customer_id = m.customer_id
ORDER BY m.customer_id, m.reactivated_on;

PROMPT ### Q39
-- 注意：rooms 也有 base_rate 欄位，MATCH_RECOGNIZE 輸出欄位要加別名 m. 避免 ORA-00918
SELECT r.room_code, TO_CHAR(m.base_from, 'YYYY-MM-DD') AS base_from, m.base_rate, m.mid_rate, m.final_rate,
       TO_CHAR(m.final_from, 'YYYY-MM-DD') AS final_from, ROUND(100 * (m.final_rate / m.base_rate - 1), 2) AS cum_pct
FROM rate_history
MATCH_RECOGNIZE (
  PARTITION BY room_id ORDER BY valid_from
  MEASURES BASE.valid_from AS base_from, BASE.nightly_rate AS base_rate, UP1.nightly_rate AS mid_rate,
           UP2.nightly_rate AS final_rate, UP2.valid_from AS final_from
  AFTER MATCH SKIP TO NEXT ROW
  PATTERN (BASE UP1 UP2)
  DEFINE UP1 AS nightly_rate > PREV(nightly_rate),
         UP2 AS nightly_rate > PREV(nightly_rate) AND nightly_rate > BASE.nightly_rate * 1.2
) m
JOIN rooms r ON r.room_id = m.room_id
ORDER BY r.room_code;

PROMPT ### Q40
-- 掃描線（Sweep Line）：占用區間裁切到 7 月，加上首尾哨兵，依起點排序；
-- 若「目前起點」> 「之前所有區間的最大終點」→ 中間就是空檔
WITH maint AS (
  SELECT 3 AS room_id, DATE '2026-07-20' AS s, DATE '2026-07-22' AS e FROM dual UNION ALL
  SELECT 6, DATE '2026-07-25', DATE '2026-07-27' FROM dual
), busy AS (
  SELECT room_id, GREATEST(check_in, DATE '2026-07-01') AS s, LEAST(check_out, DATE '2026-08-01') AS e
  FROM reservations WHERE status <> 'CANCELLED' AND check_out > DATE '2026-07-01' AND check_in < DATE '2026-08-01'
  UNION ALL SELECT room_id, s, e FROM maint
  UNION ALL SELECT room_id, DATE '2026-07-01', DATE '2026-07-01' FROM rooms
  UNION ALL SELECT room_id, DATE '2026-08-01', DATE '2026-08-01' FROM rooms
), sw AS (
  SELECT room_id, s, MAX(e) OVER (PARTITION BY room_id ORDER BY s, e ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS prev_max_e
  FROM busy
)
SELECT r.room_code, TO_CHAR(sw.prev_max_e, 'YYYY-MM-DD') AS free_from, TO_CHAR(sw.s, 'YYYY-MM-DD') AS free_to, sw.s - sw.prev_max_e AS nights
FROM sw JOIN rooms r ON r.room_id = sw.room_id
WHERE sw.s > sw.prev_max_e
ORDER BY r.room_code, sw.prev_max_e;

EXIT
