-- 於 master 執行（TDS，usql）。資料庫預設定序（Babelfish：bbf_unicode_cp1_ci_as，大小寫不分）
\echo '### create-db'
select 1 as _m where 1=0
drop database if exists classic_sql_100
\g
create database classic_sql_100
\g
select name, collation_name from sys.databases where name='classic_sql_100'
\g
