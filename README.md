# 經典 SQL 一百題（不受限 ANSI 版｜PostgreSQL 19 × Oracle 26ai × T-SQL／Babelfish 實戰對照）

> **公益開源・完全免費**：所有題目、腳本、實機輸出與講義皆可自由學習、轉載與改作（請註明出處）。

多數 SQL 題庫只用 ANSI 的最小公約數，好讓答案「哪裡都能跑」。但真實的開發與 DBA 現場，寫得更短、跑得更快、併發下也安全的解法，往往來自各引擎的**原生語法**。本書刻意打破這個限制：100 題業務實戰，每題同時給出 **PostgreSQL 19.0** 與 **Oracle 26ai Free** 的原生最佳解。

> **🆕 第三個版本：T-SQL（Babelfish for PostgreSQL 6.1.0）**。想把 SQL Server 應用搬到 PostgreSQL 的人，可以直接看這 100 題在 Babelfish 上跑得起來嗎：**3 題原樣相同、94 題改寫成 T-SQL 後結果與 PG 逐列相同、3 題行為有差異、0 題整題無法移植**，並整理出 11 個新發現的相容缺口與繞法。本版在 **Rocky Linux 10.3（aarch64／ARM64，Apple Silicon 上的虛擬機）** 上從原始碼編譯、實機驗證，原始碼未修改。詳見 [TSQL_BABELFISH.md](TSQL_BABELFISH.md)。

- **100 / 100 題在實機上跑過**：Rocky Linux 10.3（x86_64）測試機（PG 19.0 + Oracle 26ai Free），輸出逐字收錄，沒有任何手寫或捏造的結果。
- **T-SQL 版同樣 100 / 100 題實機驗證**：Rocky Linux 10.3（aarch64／ARM64）上的 Babelfish 6.1.0（PostgreSQL 18.4），以 usql 經 TDS 連線，輸出收在 [outputs/tsql/](outputs/tsql/)。
- **雙引擎逐列比對**：每章的共同結果都用 CSV 依 `### 標籤` 逐列比對，共 **131 個比對區塊全部 MATCH**、0 錯誤。只屬於單一引擎的執行計畫與錯誤示範另外標示，不納入比對。
- **每題四段式**：① 業務情境與目標 → ② ANSI／直覺寫法的痛點 → ③ 雙引擎原生最佳解 → ④ 原理解析（附實機輸出與執行計畫）。
- **只驗證正確性、計畫形狀與鎖定語意**，不做壓力測試；計畫中的數字只有 Buffers／列數，不列耗時。

## 測試環境正式規格

| 代稱 | 正式規格 | 用於 |
|---|---|---|
| rocky2 | Rocky Linux 10.3（x86_64）測試虛擬機 | PostgreSQL 19.0 與 Oracle AI Database 26ai Free 兩版（第 1～10 章） |
| — | Rocky Linux 10.3（Red Quartz，aarch64／ARM64，Apple Silicon 上的虛擬機） | T-SQL 第三版（Babelfish for PostgreSQL 6.1.0，PostgreSQL 18.4） |

> 以下各章與實機輸出中提到的 **rocky2**，都是指上表這台 Rocky Linux 10.3（x86_64）測試機的代稱。

## 目錄

| 章 | 主題 | 題號 |
|---|---|---|
| [第 1 章](chapters/ch01-dedup-latest-topn.md) | 去重、最新一筆與 Top-N | Q01–Q10 |
| [第 2 章](chapters/ch02-conditional-agg-pivot-rollup.md) | 條件聚合、樞紐與多維報表 | Q11–Q20 |
| [第 3 章](chapters/ch03-window-timeseries.md) | 進階視窗函式與時間序列 | Q21–Q30 |
| [第 4 章](chapters/ch04-gaps-islands-pattern-matching.md) | 連續區間、斷點與模式比對 | Q31–Q40 |
| [第 5 章](chapters/ch05-ranges-scheduling-temporal.md) | 時間區間重疊、排程與歷史快照 | Q41–Q50 |
| [第 6 章](chapters/ch06-hierarchy-bom-graph.md) | 樹狀階層、BOM 與圖查詢 | Q51–Q60 |
| [第 7 章](chapters/ch07-json-arrays-semistructured.md) | JSON、陣列與半結構化資料 | Q61–Q70 |
| [第 8 章](chapters/ch08-dml-upsert-atomic.md) | 資料異動、UPSERT 與原子操作 | Q71–Q80 |
| [第 9 章](chapters/ch09-concurrency-locking-antipatterns.md) | 高併發、鎖定與效能防坑 | Q81–Q90 |
| [第 10 章](chapters/ch10-capstone-boss-battles.md) | 綜合實戰魔王題 | Q91–Q100 |

完整 100 題的題目、業務場景與雙引擎亮點，請見 [CATALOG_100.md](CATALOG_100.md)；共用 Schema 設計請見 [SCHEMA_DESIGN.md](SCHEMA_DESIGN.md)。

## 快速開始

4 套業務 Schema（電商交易、排程區間、組織與 BOM 階層、半結構化事件日誌）共 25 張表、371 列確定性 Seed。

**PostgreSQL 19**（腳本內已寫好 `BEGIN; ... COMMIT;`，在 AUTOCOMMIT 關閉的環境也能正確執行）：

```bash
createdb classic_sql_100
psql -v ON_ERROR_STOP=1 -d classic_sql_100 -f schema/pg19/00_schema_and_seed.sql
psql -v ON_ERROR_STOP=1 -d classic_sql_100 -f chapters/ch01_pg19.sql
```

**T-SQL／Babelfish 6.1.0**（用 [usql](https://github.com/xo/usql) 經 TDS 1433 連線；完整說明見 [TSQL_BABELFISH.md](TSQL_BABELFISH.md)）：

```bash
export BBF='ms://babelfish_user:<密碼>@localhost:1433'
usql "$BBF/master?encrypt=disable"          -f schema/tsql-babelfish/00_create_db.sql
usql "$BBF/classic_sql_100?encrypt=disable" -f schema/tsql-babelfish/01_ddl.sql
usql "$BBF/classic_sql_100?encrypt=disable" -f schema/tsql-babelfish/02_seed.sql
usql "$BBF/classic_sql_100?encrypt=disable" -f chapters/ch01_tsql.sql
```

**Oracle 26ai Free**（以一般使用者連 PDB，例如 FREEPDB1）：

```bash
export NLS_LANG=AMERICAN_AMERICA.AL32UTF8
sqlplus classic_sql_100/<密碼>@//localhost:1521/FREEPDB1 @schema/ora26ai/00_schema_and_seed.sql
sqlplus classic_sql_100/<密碼>@//localhost:1521/FREEPDB1 @chapters/ch01_ora26ai.sql
```

各章腳本互相獨立，會改資料的示範（第 5、8、9、10 章）在 PG 端都包在交易內並 ROLLBACK；Oracle 端的示範用暫存表（GTT）與章末 DROP，跑完後 Seed 仍是 25 表 371 列。實機輸出在 [outputs/](outputs/)，每兩章的比對結果在 `outputs/parity_chXX_chYY.txt`。第 9 章的多連線鎖定實測請用 [scripts/ch09_concurrency_demo.sh](scripts/ch09_concurrency_demo.sh)。

## 原生語法對決精選

| 題目 | PostgreSQL 19 | Oracle 26ai | 實機看到的重點 |
|---|---|---|---|
| Q03 每組最新一筆 | `DISTINCT ON (...) ORDER BY` | `QUALIFY ROW_NUMBER() OVER (...) = 1` | Oracle 26ai 支援 `QUALIFY`，PG 19 仍沒有 |
| Q11 條件聚合 | 聚合 `FILTER (WHERE ...)` | `CASE WHEN` ／ `PIVOT` | Oracle 不支援聚合 `FILTER` |
| 第 3 章 補值 | `LAST_VALUE(x) IGNORE NULLS OVER w` | `LAST_VALUE(x IGNORE NULLS) OVER w` | PG 19 新支援 `IGNORE NULLS`，寫在括號外 |
| 第 4 章 模式比對 | gaps-and-islands 視窗解 | `MATCH_RECOGNIZE` | PG 19 仍無 `MATCH_RECOGNIZE` |
| Q41 防止重複訂房 | `EXCLUDE USING gist (... WITH &&)` | 父列 `FOR UPDATE` 序列化 | PG 實機拒絕重疊（23P01），相鄰 `[)` 區間放行 |
| Q44 跨費率計價 | range 交集 `*` | `GREATEST` ／ `LEAST` | 同時抓到 R202 費率表 6/30 的缺口 |
| 第 6 章 循環偵測 | `WITH RECURSIVE ... CYCLE / SEARCH` | `CONNECT BY NOCYCLE`、`CONNECT_BY_ROOT` | PG 錨點型別不一致會報 42804 |
| 第 6 章 圖查詢 | 遞迴 CTE | `CREATE PROPERTY GRAPH` + `GRAPH_TABLE` | 反洗錢三角循環結果雙引擎一致 |
| 第 7 章 JSON 修改 | `jsonb_set` ／ `jsonb_set_lax` | `JSON_TRANSFORM` SET／REMOVE | PG `jsonb_set` 給 NULL 會讓整份文件變 NULL |
| 第 8 章 異動前後值 | `RETURNING old.*, new.*`（PG 19） | `RETURNING OLD ... NEW ... INTO`（26ai） | 兩個新版本都能直接取回異動前後的值 |
| 第 8 章 同步 | `MERGE ... WHEN NOT MATCHED BY SOURCE` + `merge_action()` | `MERGE`，USING 用 FULL OUTER JOIN | Oracle 沒有 NOT MATCHED BY SOURCE，一句也能完成 |
| 第 8 章 聯結更新 | `UPDATE ... FROM`、可寫入 CTE | 26ai `UPDATE ... FROM`／`DELETE ... FROM` | 多步驟原子操作：PG 可寫入 CTE、Oracle PL/SQL |
| 第 8 章 實體列 | `ctid` | `ROWID` | 去除完全重複列 |
| Q81 工作佇列 | `FOR UPDATE SKIP LOCKED LIMIT` | `FETCH FIRST n ROWS ONLY FOR UPDATE SKIP LOCKED` | 雙連線實測：A 拿 2、8，B 立刻拿 10、1 |
| Q82 拿不到鎖就放棄 | `NOWAIT`、`lock_timeout`（55P03） | `NOWAIT`、`WAIT n`（ORA-00054） | 立即報錯，不會卡住 |
| Q83 Keyset 分頁 | `(a, b) < (x, y)` 列值比較 | 展開的 OR 條件 | PG 成為 Index Only Scan 的 Index Cond；Oracle 右側放子查詢會報 ORA-01796 |
| Q87 部分索引 | `CREATE INDEX ... INCLUDE (...) WHERE` | `CASE` 函數索引 | 兩邊都只為 2 列建索引 |
| Q88 OR 條件 | BitmapOr | `USE_CONCAT` → CONCATENATION + `LNNVL` | NULL 安全比較：PG `IS DISTINCT FROM`、Oracle `LNNVL`／`DECODE` |
| Q90 找出並中止阻擋者 | `pg_blocking_pids` + `pg_cancel_backend` | `v$session.blocking_session` + `ALTER SYSTEM CANCEL SQL` | 只取消語句（57014／ORA-01013），不殺連線 |
| Q98 拼字容錯 | `pg_trgm` `similarity` = 0.615 | `UTL_MATCH.JARO_WINKLER_SIMILARITY` = 93 | PG 的 `CREATE EXTENSION` 可在交易內 ROLLBACK |
| Q99 慢查詢重寫 | CTE + `RANK() OVER` | 同左 | 改寫前後結果逐列相同；排名部分 Buffers 從 225 降到 1 |

## 授權與貢獻

本書為公益開源教材，歡迎自由使用、轉載與改作（請註明出處）。發現錯誤或有更好的原生寫法，歡迎提 Issue 或 Pull Request；請附上你實際跑出的輸出。
