-- Q33-list-pg 的真 SQL Server 2025 可執行寫法（Babelfish 6.1.0 已補驗，結果相同（2026-12-16））。
-- 原寫法在遞迴成員內使用聚合子查詢 WHERE n < (SELECT MAX(...))：Babelfish 6.1.0 可執行，
-- 真 SQL Server 回 467「GROUP BY, HAVING, or aggregate functions are not allowed in the recursive part of a recursive common table expression」。
-- 改法：MIN/MAX 先算在非遞迴 CTE b，遞迴成員只連 b。遞迴深度由 r.n < b.hi 保護。
-- 在 SQL Server 2025 (17.0.5075.4) 驗證結果：17、24、29、30，與已發布的 Babelfish 輸出（outputs/tsql/ch04_tsql.out 的 Q33-list-pg）相同。
-- 用法：usql "ms://<帳號>:<密碼>@localhost:1433/classic_sql_100?encrypt=disable" -f chapters/ch04_q33_sqlserver.sql
\pset format csv
\pset null NULL
\echo '### Q33-list-sqlserver'
WITH b AS (SELECT MIN(event_id) AS lo, MAX(event_id) AS hi FROM events.app_events),
r AS (SELECT lo AS n FROM b
      UNION ALL SELECT r.n + 1 FROM r CROSS JOIN b WHERE r.n < b.hi)
SELECT n AS missing_id FROM r
EXCEPT SELECT event_id FROM events.app_events
ORDER BY 1;
