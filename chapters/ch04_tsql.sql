\pset format csv
\pset null NULL
-- 《經典 SQL 一百題》第 4 章（T-SQL / Babelfish 版）：連續區間、斷點與模式比對（Q31–Q40）
\echo '### Q31-nodistinct'
-- @R DATE - ROW_NUMBER()::int -> DATEADD(DAY, -ROW_NUMBER() OVER (...), 日期)
SELECT user_id, CONVERT(varchar(10), MIN(login_date), 23) AS start_date, CONVERT(varchar(10), MAX(login_date), 23) AS end_date, COUNT(*) AS days
FROM (SELECT user_id, login_date, DATEADD(DAY, -ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date), login_date) AS grp
      FROM booking.user_logins WHERE user_id = 1) s
GROUP BY user_id, grp ORDER BY MIN(login_date);

\echo '### Q31-islands'
-- @R 同上
WITH d AS (SELECT DISTINCT user_id, login_date FROM booking.user_logins),
i AS (SELECT user_id, login_date, DATEADD(DAY, -ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date), login_date) AS grp FROM d)
SELECT user_id, CONVERT(varchar(10), MIN(login_date), 23) AS start_date, CONVERT(varchar(10), MAX(login_date), 23) AS end_date, COUNT(*) AS days
FROM i GROUP BY user_id, grp
ORDER BY user_id, MIN(login_date);

\echo '### Q31'
-- @R DISTINCT ON -> ROW_NUMBER() = 1
WITH d AS (SELECT DISTINCT user_id, login_date FROM booking.user_logins),
i AS (SELECT user_id, login_date, DATEADD(DAY, -ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date), login_date) AS grp FROM d),
s AS (SELECT user_id, MIN(login_date) AS s, MAX(login_date) AS e, COUNT(*) AS days FROM i GROUP BY user_id, grp),
r AS (SELECT *, ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY days DESC, s) AS rn FROM s)
SELECT user_id, CONVERT(varchar(10), s, 23) AS start_date, CONVERT(varchar(10), e, 23) AS end_date, days
FROM r WHERE rn = 1 ORDER BY user_id;

\echo '### Q32'
-- @R DATE - DATE -> DATEDIFF；DISTINCT ON -> ROW_NUMBER
WITH d AS (SELECT DISTINCT user_id, login_date FROM booking.user_logins),
f AS (SELECT user_id, login_date,
             CASE WHEN DATEDIFF(DAY, LAG(login_date) OVER (PARTITION BY user_id ORDER BY login_date), login_date) <= 2 THEN 0 ELSE 1 END AS new_isl
      FROM d),
g AS (SELECT *, SUM(new_isl) OVER (PARTITION BY user_id ORDER BY login_date) AS isl FROM f),
s AS (SELECT user_id, MIN(login_date) AS s, MAX(login_date) AS e, COUNT(*) AS login_days FROM g GROUP BY user_id, isl),
r AS (SELECT *, ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY DATEDIFF(DAY, s, e) DESC, s) AS rn FROM s)
SELECT user_id, CONVERT(varchar(10), s, 23) AS start_date, CONVERT(varchar(10), e, 23) AS end_date,
       DATEDIFF(DAY, s, e) + 1 AS span_days, login_days
FROM r WHERE rn = 1 ORDER BY user_id;

\echo '### Q33'
-- @S LEAD 找缺口，語法相同
SELECT event_id + 1 AS gap_start, next_id - 1 AS gap_end, next_id - event_id - 1 AS missing
FROM (SELECT event_id, LEAD(event_id) OVER (ORDER BY event_id) AS next_id FROM events.app_events) s
WHERE next_id - event_id > 1
ORDER BY gap_start;

\echo '### Q33-list-pg'
-- @R generate_series -> 遞迴 CTE（終點為深度保護）+ EXCEPT
-- [可攜性] 遞迴成員內含聚合子查詢（SELECT MAX(...)）：Babelfish 6.1.0 可執行，真 SQL Server 2025 回 467。本腳本維持原樣以對應已發布輸出；
-- 真 SQL Server 請改用 chapters/ch04_q33_sqlserver.sql（MIN/MAX 先算在非遞迴 CTE；Babelfish 6.1.0 已補驗，結果相同（2026-12-16））。
WITH r AS (SELECT MIN(event_id) AS n FROM events.app_events
           UNION ALL SELECT n + 1 FROM r WHERE n < (SELECT MAX(event_id) FROM events.app_events))
SELECT n AS missing_id FROM r
EXCEPT SELECT event_id FROM events.app_events
ORDER BY 1;

\echo '### Q34'
-- @R range_agg(daterange) 無對應 -> 以「前面最大 check_out」判斷是否與前段重疊/相鄰，累計旗標分島後取 MIN/MAX（半開區間：check_in = 前段 check_out 視為相鄰合併）
WITH r AS (SELECT room_id, check_in, check_out,
                  MAX(check_out) OVER (PARTITION BY room_id ORDER BY check_in, check_out ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS prev_max
           FROM booking.reservations WHERE status <> 'CANCELLED'),
f AS (SELECT *, CASE WHEN prev_max IS NULL OR check_in > prev_max THEN 1 ELSE 0 END AS ns FROM r),
g AS (SELECT *, SUM(ns) OVER (PARTITION BY room_id ORDER BY check_in, check_out ROWS UNBOUNDED PRECEDING) AS grp FROM f)
SELECT room_id, CONVERT(varchar(10), MIN(check_in), 23) AS start_date, CONVERT(varchar(10), MAX(check_out), 23) AS end_date,
       DATEDIFF(DAY, MIN(check_in), MAX(check_out)) AS nights
FROM g GROUP BY room_id, grp
ORDER BY room_id, MIN(check_in);

\echo '### Q34-multirange-pg'
-- @P datemultirange 為 PG 專屬型別（輸出 {[a,b),...} 格式），T-SQL 無對應；等價結果見 Q34

\echo '### Q35'
-- @R 僅 schema 前綴與 to_char -> CONVERT；其餘（LAG、SUM OVER、HAVING）相同
WITH t AS (
  SELECT symbol, trade_date, close_price,
         CASE WHEN close_price > LAG(close_price) OVER (PARTITION BY symbol ORDER BY trade_date) THEN 1 ELSE 0 END AS up
  FROM booking.stock_ticks),
g AS (SELECT *, SUM(1 - up) OVER (PARTITION BY symbol ORDER BY trade_date) AS grp FROM t)
SELECT symbol, CONVERT(varchar(10), MIN(trade_date), 23) AS start_date, CONVERT(varchar(10), MAX(trade_date), 23) AS end_date,
       SUM(up) AS up_days, MIN(close_price) AS start_price, MAX(close_price) AS end_price,
       ROUND(100.0 * (MAX(close_price) / MIN(close_price) - 1), 2) AS gain_pct
FROM g GROUP BY symbol, grp
HAVING SUM(up) >= 3
ORDER BY symbol, MIN(trade_date);

\echo '### Q36'
-- @R IS NOT DISTINCT FROM -> (a = b OR (a IS NULL AND b IS NULL))；array_agg(...ORDER BY ... DESC)[1] -> ROW_NUMBER 標記該段最後一列；具名 WINDOW -> 內嵌
WITH t AS (
  SELECT symbol, trade_date, close_price,
         SIGN(close_price - LAG(close_price) OVER (PARTITION BY symbol ORDER BY trade_date)) AS dir
  FROM booking.stock_ticks),
c AS (
  SELECT *, CASE WHEN dir = LAG(dir) OVER (PARTITION BY symbol ORDER BY trade_date)
                   OR (dir IS NULL AND LAG(dir) OVER (PARTITION BY symbol ORDER BY trade_date) IS NULL) THEN 0 ELSE 1 END AS chg FROM t),
r AS (SELECT *, SUM(chg) OVER (PARTITION BY symbol ORDER BY trade_date) AS run FROM c),
r2 AS (SELECT *, ROW_NUMBER() OVER (PARTITION BY symbol, run ORDER BY trade_date DESC) AS rn_last FROM r),
runs AS (
  SELECT symbol, run, MAX(dir) AS dir, MIN(trade_date) AS first_d, MAX(trade_date) AS last_d,
         MAX(CASE WHEN rn_last = 1 THEN close_price END) AS last_price
  FROM r2 GROUP BY symbol, run),
v AS (
  SELECT symbol, dir, last_d AS bottom_d, last_price AS bottom_price,
         LAG(last_d) OVER (PARTITION BY symbol ORDER BY first_d) AS peak_d, LAG(last_price) OVER (PARTITION BY symbol ORDER BY first_d) AS peak_price,
         LEAD(dir) OVER (PARTITION BY symbol ORDER BY first_d) AS next_dir, LEAD(last_d) OVER (PARTITION BY symbol ORDER BY first_d) AS end_d,
         LEAD(last_price) OVER (PARTITION BY symbol ORDER BY first_d) AS end_price
  FROM runs)
SELECT symbol, CONVERT(varchar(10), peak_d, 23) AS peak_date, peak_price, CONVERT(varchar(10), bottom_d, 23) AS bottom_date, bottom_price,
       CONVERT(varchar(10), end_d, 23) AS end_date, end_price,
       ROUND(100.0 * (bottom_price / peak_price - 1), 2) AS drop_pct,
       ROUND(100.0 * (end_price / bottom_price - 1), 2) AS rebound_pct
FROM v WHERE dir = -1 AND next_dir = 1
ORDER BY symbol, peak_d;

\echo '### Q37'
-- @R RANGE BETWEEN INTERVAL '10 minutes' PRECEDING（T-SQL 視窗 RANGE 不支援數值/時間偏移）-> 相關子查詢計數
SELECT user_id, SUBSTRING(CONVERT(varchar(19), occurred_at, 120), 6, 14) AS window_end, cnt
FROM (SELECT e.user_id, e.occurred_at,
             (SELECT COUNT(*) FROM events.app_events x
              WHERE x.user_id = e.user_id AND x.event_type = 'login_failed'
                AND x.occurred_at >= DATEADD(MINUTE, -10, e.occurred_at) AND x.occurred_at <= e.occurred_at) AS cnt
      FROM events.app_events e WHERE e.event_type = 'login_failed') s
WHERE cnt >= 5
ORDER BY user_id, occurred_at;

\echo '### Q37-summary'
-- @R 同上
SELECT user_id, COUNT(*) AS failures, MAX(cnt) AS max_in_10min
FROM (SELECT e.user_id,
             (SELECT COUNT(*) FROM events.app_events x
              WHERE x.user_id = e.user_id AND x.event_type = 'login_failed'
                AND x.occurred_at >= DATEADD(MINUTE, -10, e.occurred_at) AND x.occurred_at <= e.occurred_at) AS cnt
      FROM events.app_events e WHERE e.event_type = 'login_failed') s
GROUP BY user_id ORDER BY user_id;

\echo '### Q38'
-- @R ::date -> CAST；日期相減 -> DATEDIFF；USING -> ON
WITH v AS (SELECT customer_id, order_id, CAST(order_at AS date) AS d FROM shop.orders WHERE status IN ('PAID','SHIPPED')),
g AS (SELECT customer_id, d, LAG(d) OVER (PARTITION BY customer_id ORDER BY d, order_id) AS prev_d,
             MIN(d) OVER (PARTITION BY customer_id) AS first_d FROM v)
SELECT g.customer_id, CONVERT(varchar(10), CAST(c.created_at AS date), 23) AS signup, DATEDIFF(DAY, CAST(c.created_at AS date), g.first_d) AS days_to_first,
       CONVERT(varchar(10), g.prev_d, 23) AS dormant_from, CONVERT(varchar(10), g.d, 23) AS reactivated_on, DATEDIFF(DAY, g.prev_d, g.d) AS dormant_days
FROM g JOIN shop.customers c ON c.customer_id = g.customer_id
WHERE DATEDIFF(DAY, g.prev_d, g.d) > 60
ORDER BY g.customer_id, g.d;

\echo '### Q39'
-- @R 具名 WINDOW -> 內嵌 OVER；USING -> ON；LAG(decimal) 回傳 numeric(38,8)，後續 / 運算 Arithmetic overflow -> 先 CAST 回 decimal(10,2)
SELECT r.room_code, CONVERT(varchar(10), valid_from_2, 23) AS base_from, rate_2 AS base_rate, rate_1 AS mid_rate, nightly_rate AS final_rate,
       CONVERT(varchar(10), valid_from, 23) AS final_from, ROUND(100.0 * (nightly_rate / rate_2 - 1), 2) AS cum_pct
FROM (SELECT room_id, nightly_rate, valid_from,
             CAST(LAG(nightly_rate, 1) OVER (PARTITION BY room_id ORDER BY valid_from) AS decimal(10,2)) AS rate_1,
             CAST(LAG(nightly_rate, 2) OVER (PARTITION BY room_id ORDER BY valid_from) AS decimal(10,2)) AS rate_2,
             LAG(valid_from, 2) OVER (PARTITION BY room_id ORDER BY valid_from) AS valid_from_2
      FROM booking.rate_history) h
JOIN booking.rooms r ON r.room_id = h.room_id
WHERE nightly_rate > rate_1 AND rate_1 > rate_2 AND nightly_rate > rate_2 * 1.2
ORDER BY r.room_code;

\echo '### Q40'
-- @R datemultirange 集合差無對應 -> 7 月逐日日曆（遞迴 CTE）排除被占用日，再以「日期 - ROW_NUMBER」分島，free_to = 最後空檔日 + 1
WITH maint AS (SELECT room_id, s, e FROM (VALUES (3, CAST('2026-07-20' AS date), CAST('2026-07-22' AS date)), (6, CAST('2026-07-25' AS date), CAST('2026-07-27' AS date))) AS v(room_id, s, e)),
busy AS (SELECT room_id, check_in AS s, check_out AS e FROM booking.reservations WHERE status <> 'CANCELLED' UNION ALL SELECT room_id, s, e FROM maint),
cal AS (SELECT CAST('2026-07-01' AS date) AS d UNION ALL SELECT DATEADD(DAY, 1, d) FROM cal WHERE d < CAST('2026-07-31' AS date)),
fd AS (SELECT r.room_id, r.room_code, c.d FROM booking.rooms r CROSS JOIN cal c
       WHERE NOT EXISTS (SELECT 1 FROM busy b WHERE b.room_id = r.room_id AND b.s <= c.d AND c.d < b.e)),
g AS (SELECT *, DATEADD(DAY, -ROW_NUMBER() OVER (PARTITION BY room_id ORDER BY d), d) AS grp FROM fd)
SELECT room_code, CONVERT(varchar(10), MIN(d), 23) AS free_from, CONVERT(varchar(10), DATEADD(DAY, 1, MAX(d)), 23) AS free_to, COUNT(*) AS nights
FROM g GROUP BY room_code, room_id, grp
ORDER BY room_code, MIN(d);
