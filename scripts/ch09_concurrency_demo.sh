#!/usr/bin/env bash
# 《經典 SQL 一百題》第 9 章：雙連線（多連線）即時實測腳本
#   Q81 FOR UPDATE SKIP LOCKED 工作佇列｜Q82 FOR UPDATE NOWAIT 悲觀鎖｜Q90 鎖等待鏈偵測與安全中止
# 用法：bash scripts/ch09_concurrency_demo.sh   （在 rocky2 的 /rustboy/classic-sql-100 執行）
# 所有連線最後都 ROLLBACK，不改動任何 Seed 資料；輸出：outputs/ch09_concurrency_pg.out、outputs/ch09_concurrency_ora.out
set -u
cd /rustboy/classic-sql-100
mkdir -p outputs/conc
PSQL="/usr/pgsql-19/bin/psql -h /lake/pg19-oracle-migration/sock -p 55701 -d classic_sql_100"
ORA_PW=$(cat .ora_pw)
export NLS_LANG=AMERICAN_AMERICA.AL32UTF8
SQLP="sqlplus -s classic_sql_100/$ORA_PW@//localhost:1521/FREEPDB1"
SYSDBA="sudo -n -u oracle env ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree ORACLE_SID=FREE NLS_LANG=AMERICAN_AMERICA.AL32UTF8 /opt/oracle/product/26ai/dbhomeFree/bin/sqlplus -s / as sysdba"
D=outputs/conc
ts() { date '+%H:%M:%S.%3N'; }

########## PostgreSQL 19 ##########
# Q81：Worker A 先鎖 2 筆並持有 4 秒；Worker B 1 秒後用同一句 SKIP LOCKED 取下一批
cat > $D/q81_pg.sql <<'SQL'
\timing off
BEGIN;
SELECT job_id, job_type, priority FROM job_queue
WHERE status = 'READY' ORDER BY priority, run_after, job_id
LIMIT 2 FOR UPDATE SKIP LOCKED;
SELECT pg_sleep(4);
ROLLBACK;
SQL
echo "[A] $(ts) start" > $D/q81_pg_A.out; ( $PSQL -f $D/q81_pg.sql >> $D/q81_pg_A.out 2>&1; echo "[A] $(ts) end" >> $D/q81_pg_A.out ) &
sleep 1
echo "[B] $(ts) start" > $D/q81_pg_B.out; ( $PSQL -f $D/q81_pg.sql >> $D/q81_pg_B.out 2>&1; echo "[B] $(ts) end" >> $D/q81_pg_B.out ) &
wait
# Q82：A 以 FOR UPDATE 鎖住商品 3；B 用 NOWAIT 立刻失敗（55P03），不乾等
cat > $D/q82_pg_A.sql <<'SQL'
\timing off
BEGIN;
SELECT product_id, stock_qty FROM products WHERE product_id = 3 FOR UPDATE;
SELECT pg_sleep(4);
ROLLBACK;
SQL
cat > $D/q82_pg_B.sql <<'SQL'
\timing off
BEGIN;
SELECT product_id, stock_qty FROM products WHERE product_id = 3 FOR UPDATE NOWAIT;
ROLLBACK;
BEGIN;
SET LOCAL lock_timeout = '1s';
SELECT product_id, stock_qty FROM products WHERE product_id = 3 FOR UPDATE;
ROLLBACK;
SQL
echo "[A] $(ts) start" > $D/q82_pg_A.out; $PSQL -f $D/q82_pg_A.sql >> $D/q82_pg_A.out 2>&1 &
sleep 1
echo "[B] $(ts) start" > $D/q82_pg_B.out; $PSQL -f $D/q82_pg_B.sql >> $D/q82_pg_B.out 2>&1; echo "[B] $(ts) end" >> $D/q82_pg_B.out
wait
# Q90：A 更新商品 1 並持有 8 秒；B 更新同一列而被阻塞；監控連線查出等待鏈後以 pg_cancel_backend 安全中止 B
cat > $D/q90_pg_A.sql <<'SQL'
\timing off
BEGIN;
UPDATE products SET stock_qty = stock_qty WHERE product_id = 1;
SELECT pg_sleep(8);
ROLLBACK;
SQL
cat > $D/q90_pg_B.sql <<'SQL'
\timing off
BEGIN;
UPDATE products SET stock_qty = stock_qty - 1 WHERE product_id = 1;
ROLLBACK;
SQL
cat > $D/q90_pg_M.sql <<'SQL'
\timing off
BEGIN;
SELECT a.pid AS blocked_pid, pg_blocking_pids(a.pid) AS blocked_by, a.wait_event_type, a.wait_event,
       left(a.query, 60) AS blocked_query
FROM pg_stat_activity a
WHERE a.datname = 'classic_sql_100' AND cardinality(pg_blocking_pids(a.pid)) > 0;
SELECT l.pid, l.locktype, l.mode, l.granted
FROM pg_locks l JOIN pg_stat_activity a ON a.pid = l.pid
WHERE a.datname = 'classic_sql_100' AND l.locktype IN ('transactionid', 'tuple')
ORDER BY l.granted DESC, l.pid, l.locktype;
SELECT pid AS cancelled_pid, pg_cancel_backend(pid) AS cancel_sent
FROM pg_stat_activity
WHERE datname = 'classic_sql_100' AND cardinality(pg_blocking_pids(pid)) > 0;
COMMIT;
SQL
echo "[A] $(ts) start" > $D/q90_pg_A.out; $PSQL -f $D/q90_pg_A.sql >> $D/q90_pg_A.out 2>&1 &
sleep 1
echo "[B] $(ts) start" > $D/q90_pg_B.out; ( $PSQL -f $D/q90_pg_B.sql >> $D/q90_pg_B.out 2>&1; echo "[B] $(ts) end" >> $D/q90_pg_B.out ) &
sleep 2
echo "[M] $(ts) start" > $D/q90_pg_M.out; $PSQL -f $D/q90_pg_M.sql >> $D/q90_pg_M.out 2>&1
wait
{
  for f in q81_pg_A q81_pg_B q82_pg_A q82_pg_B q90_pg_A q90_pg_B q90_pg_M; do echo "### $f"; grep -v '^計時功能已停止。$' $D/$f.out; echo; done
} > outputs/ch09_concurrency_pg.out

########## Oracle 26ai ##########
cat > $D/q81_ora.sql <<'SQL'
SET LINESIZE 120 PAGESIZE 50 FEEDBACK ON
COLUMN job_type FORMAT A8
SELECT job_id, job_type, priority FROM job_queue
WHERE status = 'READY' ORDER BY priority, run_after, job_id
FETCH FIRST 2 ROWS ONLY FOR UPDATE SKIP LOCKED;
EXEC DBMS_SESSION.SLEEP(4)
ROLLBACK;
EXIT
SQL
cat > $D/q81_ora_B.sql <<'SQL'
SET LINESIZE 120 PAGESIZE 50 FEEDBACK ON SERVEROUTPUT ON
COLUMN job_type FORMAT A8
PROMPT -- B1：同一句 FETCH FIRST 2 ROWS ONLY FOR UPDATE SKIP LOCKED
SELECT job_id, job_type, priority FROM job_queue
WHERE status = 'READY' ORDER BY priority, run_after, job_id
FETCH FIRST 2 ROWS ONLY FOR UPDATE SKIP LOCKED;
ROLLBACK;
PROMPT -- B2：游標 FOR UPDATE SKIP LOCKED + BULK COLLECT LIMIT 2
DECLARE
  CURSOR c IS SELECT job_id FROM job_queue WHERE status = 'READY' ORDER BY priority, run_after, job_id FOR UPDATE SKIP LOCKED;
  TYPE t_ids IS TABLE OF NUMBER;
  v t_ids;
BEGIN
  OPEN c; FETCH c BULK COLLECT INTO v LIMIT 2; CLOSE c;
  FOR i IN 1 .. v.COUNT LOOP DBMS_OUTPUT.PUT_LINE('B2 locked job_id=' || v(i)); END LOOP;
END;
/
ROLLBACK;
EXIT
SQL
echo "[A] $(ts) start" > $D/q81_ora_A.out; ( $SQLP @$D/q81_ora.sql >> $D/q81_ora_A.out 2>&1; echo "[A] $(ts) end" >> $D/q81_ora_A.out ) &
sleep 1
echo "[B] $(ts) start" > $D/q81_ora_B.out; $SQLP @$D/q81_ora_B.sql >> $D/q81_ora_B.out 2>&1; echo "[B] $(ts) end" >> $D/q81_ora_B.out
wait
cat > $D/q82_ora_A.sql <<'SQL'
SET FEEDBACK ON
SELECT product_id, stock_qty FROM products WHERE product_id = 3 FOR UPDATE;
EXEC DBMS_SESSION.SLEEP(4)
ROLLBACK;
EXIT
SQL
cat > $D/q82_ora_B.sql <<'SQL'
SET FEEDBACK ON
SELECT product_id, stock_qty FROM products WHERE product_id = 3 FOR UPDATE NOWAIT;
ROLLBACK;
SELECT product_id, stock_qty FROM products WHERE product_id = 3 FOR UPDATE WAIT 1;
ROLLBACK;
EXIT
SQL
echo "[A] $(ts) start" > $D/q82_ora_A.out; $SQLP @$D/q82_ora_A.sql >> $D/q82_ora_A.out 2>&1 &
sleep 1
echo "[B] $(ts) start" > $D/q82_ora_B.out; $SQLP @$D/q82_ora_B.sql >> $D/q82_ora_B.out 2>&1; echo "[B] $(ts) end" >> $D/q82_ora_B.out
wait
cat > $D/q90_ora_A.sql <<'SQL'
SET FEEDBACK ON
UPDATE products SET stock_qty = stock_qty WHERE product_id = 1;
EXEC DBMS_SESSION.SLEEP(8)
ROLLBACK;
EXIT
SQL
cat > $D/q90_ora_B.sql <<'SQL'
SET FEEDBACK ON
UPDATE products SET stock_qty = stock_qty - 1 WHERE product_id = 1;
ROLLBACK;
EXIT
SQL
cat > $D/q90_ora_M.sql <<'SQL'
SET LINESIZE 160 PAGESIZE 50 FEEDBACK ON
ALTER SESSION SET CONTAINER = FREEPDB1;
COLUMN event FORMAT A30
SELECT s.sid, s.serial#, s.blocking_session, s.event, s.seconds_in_wait
FROM v$session s WHERE s.username = 'CLASSIC_SQL_100' AND s.blocking_session IS NOT NULL;
SELECT l.sid, l.type, l.lmode, l.request, l.block
FROM v$lock l JOIN v$session s ON s.sid = l.sid
WHERE s.username = 'CLASSIC_SQL_100' AND l.type = 'TX' ORDER BY l.block DESC, l.sid;
SET SERVEROUTPUT ON
BEGIN
  FOR r IN (SELECT sid, serial# AS ser FROM v$session WHERE username = 'CLASSIC_SQL_100' AND blocking_session IS NOT NULL) LOOP
    EXECUTE IMMEDIATE 'ALTER SYSTEM CANCEL SQL ''' || r.sid || ',' || r.ser || '''';
    DBMS_OUTPUT.PUT_LINE('cancel sql sent to sid=' || r.sid);
  END LOOP;
END;
/
EXIT
SQL
echo "[A] $(ts) start" > $D/q90_ora_A.out; $SQLP @$D/q90_ora_A.sql >> $D/q90_ora_A.out 2>&1 &
sleep 1
echo "[B] $(ts) start" > $D/q90_ora_B.out; ( $SQLP @$D/q90_ora_B.sql >> $D/q90_ora_B.out 2>&1; echo "[B] $(ts) end" >> $D/q90_ora_B.out ) &
sleep 3
echo "[M] $(ts) start" > $D/q90_ora_M.out; $SYSDBA @$D/q90_ora_M.sql >> $D/q90_ora_M.out 2>&1
wait
{
  for f in q81_ora_A q81_ora_B q82_ora_A q82_ora_B q90_ora_A q90_ora_B q90_ora_M; do echo "### $f"; cat $D/$f.out; echo; done
} > outputs/ch09_concurrency_ora.out
echo "done $(ts)"
