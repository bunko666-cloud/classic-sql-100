-- 《經典 SQL 一百題》第 4 章：連續區間、斷點與模式比對（Q31–Q40）（PostgreSQL 19.0）
-- 連線資料庫 classic_sql_100（search_path = shop, booking, hierarchy, events, public）
-- ~/.psqlrc 設 AUTOCOMMIT off：整章包在顯式 BEGIN; ... COMMIT; 內（唯讀查詢）
\x off
\timing off
BEGIN;


\echo '### Q31-nodistinct'
-- 陷阱：同一天兩筆登入（user 1 在 6/2 有 iOS + Web）沒先去重，分島法會被切斷
SELECT user_id, to_char(MIN(login_date), 'YYYY-MM-DD') AS start_date, to_char(MAX(login_date), 'YYYY-MM-DD') AS end_date, COUNT(*) AS days
FROM (SELECT user_id, login_date, login_date - (ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date))::int AS grp
      FROM user_logins WHERE user_id = 1) s
GROUP BY user_id, grp ORDER BY MIN(login_date);

\echo '### Q31-islands'
-- 經典分島法：日期 - ROW_NUMBER() 在連續區段內是常數
WITH d AS (SELECT DISTINCT user_id, login_date FROM user_logins),
i AS (SELECT user_id, login_date, login_date - (ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date))::int AS grp FROM d)
SELECT user_id, to_char(MIN(login_date), 'YYYY-MM-DD') AS start_date, to_char(MAX(login_date), 'YYYY-MM-DD') AS end_date, COUNT(*) AS days
FROM i GROUP BY user_id, grp
ORDER BY user_id, MIN(login_date);

\echo '### Q31'
WITH d AS (SELECT DISTINCT user_id, login_date FROM user_logins),
i AS (SELECT user_id, login_date, login_date - (ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date))::int AS grp FROM d),
s AS (SELECT user_id, MIN(login_date) AS s, MAX(login_date) AS e, COUNT(*) AS days FROM i GROUP BY user_id, grp)
SELECT DISTINCT ON (user_id) user_id, to_char(s, 'YYYY-MM-DD') AS start_date, to_char(e, 'YYYY-MM-DD') AS end_date, days
FROM s ORDER BY user_id, days DESC, s;

\echo '### Q32'
-- 容許中斷 1 天：與前一個登入日相差 > 2 天才算新島；span_days = 跨度、login_days = 實際登入天數
WITH d AS (SELECT DISTINCT user_id, login_date FROM user_logins),
f AS (SELECT user_id, login_date,
             CASE WHEN login_date - LAG(login_date) OVER (PARTITION BY user_id ORDER BY login_date) <= 2 THEN 0 ELSE 1 END AS new_isl
      FROM d),
g AS (SELECT *, SUM(new_isl) OVER (PARTITION BY user_id ORDER BY login_date) AS isl FROM f),
s AS (SELECT user_id, MIN(login_date) AS s, MAX(login_date) AS e, COUNT(*) AS login_days FROM g GROUP BY user_id, isl)
SELECT DISTINCT ON (user_id) user_id, to_char(s, 'YYYY-MM-DD') AS start_date, to_char(e, 'YYYY-MM-DD') AS end_date,
       e - s + 1 AS span_days, login_days
FROM s ORDER BY user_id, e - s DESC, s;

\echo '### Q33'
-- 漏號區間：LEAD 看下一個編號，差距 > 1 即為缺口
SELECT event_id + 1 AS gap_start, next_id - 1 AS gap_end, next_id - event_id - 1 AS missing
FROM (SELECT event_id, LEAD(event_id) OVER (ORDER BY event_id) AS next_id FROM app_events) s
WHERE next_id - event_id > 1
ORDER BY gap_start;

\echo '### Q33-list-pg'
-- PG 對照：generate_series 產生完整序列再 EXCEPT，逐一列出缺號（適合小範圍稽核）
SELECT n AS missing_id FROM generate_series((SELECT MIN(event_id) FROM app_events), (SELECT MAX(event_id) FROM app_events)) AS n
EXCEPT SELECT event_id FROM app_events
ORDER BY 1;

\echo '### Q34'
-- PG 一招：range_agg(daterange) 把重疊「與相鄰」區間合併成 datemultirange，再 unnest 拆回列
SELECT room_id, to_char(lower(r), 'YYYY-MM-DD') AS start_date, to_char(upper(r), 'YYYY-MM-DD') AS end_date, upper(r) - lower(r) AS nights
FROM (SELECT room_id, unnest(range_agg(stay_period)) AS r
      FROM reservations WHERE status <> 'CANCELLED' GROUP BY room_id) s
ORDER BY room_id, lower(r);

\echo '### Q34-multirange-pg'
SELECT room_id, range_agg(stay_period) AS busy FROM reservations WHERE status <> 'CANCELLED' GROUP BY room_id ORDER BY room_id;

\echo '### Q35'
-- 分島：非上漲日開新島，島內 = 起漲基準日 + 後續連漲日
WITH t AS (
  SELECT symbol, trade_date, close_price,
         CASE WHEN close_price > LAG(close_price) OVER (PARTITION BY symbol ORDER BY trade_date) THEN 1 ELSE 0 END AS up
  FROM stock_ticks
), g AS (
  SELECT *, SUM(1 - up) OVER (PARTITION BY symbol ORDER BY trade_date) AS grp FROM t
)
SELECT symbol, to_char(MIN(trade_date), 'YYYY-MM-DD') AS start_date, to_char(MAX(trade_date), 'YYYY-MM-DD') AS end_date,
       SUM(up) AS up_days, MIN(close_price) AS start_price, MAX(close_price) AS end_price,
       ROUND(100.0 * (MAX(close_price) / MIN(close_price) - 1), 2) AS gain_pct
FROM g GROUP BY symbol, grp
HAVING SUM(up) >= 3
ORDER BY symbol, MIN(trade_date);

\echo '### Q36'
-- 多段狀態機：方向 sign(Δ) → 方向改變切段 → 「下跌段緊接上漲段」即 V 型
WITH t AS (
  SELECT symbol, trade_date, close_price,
         sign(close_price - LAG(close_price) OVER (PARTITION BY symbol ORDER BY trade_date)) AS dir
  FROM stock_ticks
), c AS (
  SELECT *, CASE WHEN dir IS NOT DISTINCT FROM LAG(dir) OVER (PARTITION BY symbol ORDER BY trade_date) THEN 0 ELSE 1 END AS chg FROM t
), r AS (
  SELECT *, SUM(chg) OVER (PARTITION BY symbol ORDER BY trade_date) AS run FROM c
), runs AS (
  SELECT symbol, run, MAX(dir) AS dir, MIN(trade_date) AS first_d, MAX(trade_date) AS last_d,
         (array_agg(close_price ORDER BY trade_date DESC))[1] AS last_price
  FROM r GROUP BY symbol, run
), v AS (
  SELECT symbol, dir, last_d AS bottom_d, last_price AS bottom_price,
         LAG(last_d) OVER p AS peak_d, LAG(last_price) OVER p AS peak_price,
         LEAD(dir) OVER p AS next_dir, LEAD(last_d) OVER p AS end_d, LEAD(last_price) OVER p AS end_price
  FROM runs WINDOW p AS (PARTITION BY symbol ORDER BY first_d)
)
SELECT symbol, to_char(peak_d, 'YYYY-MM-DD') AS peak_date, peak_price, to_char(bottom_d, 'YYYY-MM-DD') AS bottom_date, bottom_price,
       to_char(end_d, 'YYYY-MM-DD') AS end_date, end_price,
       ROUND(100.0 * (bottom_price / peak_price - 1), 2) AS drop_pct,
       ROUND(100.0 * (end_price / bottom_price - 1), 2) AS rebound_pct
FROM v WHERE dir = -1 AND next_dir = 1
ORDER BY symbol, peak_d;

\echo '### Q37'
-- RANGE 時間視窗：每次失敗往回看 10 分鐘（含邊界）共有幾次
SELECT user_id, to_char(occurred_at, 'MM-DD HH24:MI:SS') AS window_end, cnt
FROM (SELECT user_id, occurred_at,
             COUNT(*) OVER (PARTITION BY user_id ORDER BY occurred_at
                            RANGE BETWEEN INTERVAL '10 minutes' PRECEDING AND CURRENT ROW) AS cnt
      FROM app_events WHERE event_type = 'login_failed') s
WHERE cnt >= 5
ORDER BY user_id, occurred_at;

\echo '### Q37-summary'
SELECT user_id, COUNT(*) AS failures, MAX(cnt) AS max_in_10min
FROM (SELECT user_id, COUNT(*) OVER (PARTITION BY user_id ORDER BY occurred_at
                                     RANGE BETWEEN INTERVAL '10 minutes' PRECEDING AND CURRENT ROW) AS cnt
      FROM app_events WHERE event_type = 'login_failed') s
GROUP BY user_id ORDER BY user_id;

\echo '### Q38'
-- 生命週期：註冊 → 首購 → 沉睡 > 60 天 → 喚醒（只計有效訂單）
WITH v AS (SELECT customer_id, order_id, order_at::date AS d FROM orders WHERE status IN ('PAID','SHIPPED')),
g AS (SELECT customer_id, d, LAG(d) OVER (PARTITION BY customer_id ORDER BY d, order_id) AS prev_d,
             MIN(d) OVER (PARTITION BY customer_id) AS first_d FROM v)
SELECT g.customer_id, to_char(c.created_at, 'YYYY-MM-DD') AS signup, g.first_d - c.created_at::date AS days_to_first,
       to_char(g.prev_d, 'YYYY-MM-DD') AS dormant_from, to_char(g.d, 'YYYY-MM-DD') AS reactivated_on, g.d - g.prev_d AS dormant_days
FROM g JOIN customers c USING (customer_id)
WHERE g.d - g.prev_d > 60
ORDER BY g.customer_id, g.d;

\echo '### Q39'
-- 連續兩次調漲且累計 > 20%：LAG 1、LAG 2 同時比較
SELECT r.room_code, to_char(valid_from_2, 'YYYY-MM-DD') AS base_from, rate_2 AS base_rate, rate_1 AS mid_rate, nightly_rate AS final_rate,
       to_char(valid_from, 'YYYY-MM-DD') AS final_from, ROUND(100.0 * (nightly_rate / rate_2 - 1), 2) AS cum_pct
FROM (SELECT room_id, nightly_rate, valid_from,
             LAG(nightly_rate, 1) OVER w AS rate_1, LAG(nightly_rate, 2) OVER w AS rate_2, LAG(valid_from, 2) OVER w AS valid_from_2
      FROM rate_history WINDOW w AS (PARTITION BY room_id ORDER BY valid_from)) h
JOIN rooms r USING (room_id)
WHERE nightly_rate > rate_1 AND rate_1 > rate_2 AND nightly_rate > rate_2 * 1.2
ORDER BY r.room_code;

\echo '### Q40'
-- datemultirange 集合差：7 月整月 − 已占用（非取消訂房 + 維修封房）= 純空檔
WITH maint(room_id, p) AS (VALUES (3, daterange('2026-07-20', '2026-07-22')), (6, daterange('2026-07-25', '2026-07-27'))),
busy AS (SELECT room_id, stay_period AS p FROM reservations WHERE status <> 'CANCELLED' UNION ALL SELECT room_id, p FROM maint)
SELECT r.room_code, to_char(lower(f), 'YYYY-MM-DD') AS free_from, to_char(upper(f), 'YYYY-MM-DD') AS free_to, upper(f) - lower(f) AS nights
FROM rooms r
CROSS JOIN LATERAL unnest(
  datemultirange(daterange('2026-07-01', '2026-08-01'))
  - COALESCE((SELECT range_agg(b.p) FROM busy b WHERE b.room_id = r.room_id), '{}'::datemultirange)
) AS f
ORDER BY r.room_code, lower(f);

COMMIT;
