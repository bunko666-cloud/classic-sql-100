# 《經典 SQL 一百題（不受限 ANSI 版｜PostgreSQL 19 × Oracle 26ai 實戰對照）》專案規劃

- **公益定位**：本書為 **公益開源、完全免費** 的教材（與《一個月午餐時間學好 SQL》同屬謙哥的公益系列），所有題目、腳本、輸出與講義皆開放自由學習與轉載（註明出處）。
- **專案定位**：與《一個月午餐時間學好 SQL》（30 節入門正統基礎）互補的進階實戰題庫。刻意打破 ANSI SQL 最小公約數束縛，展示真實開發與 DBA 現場如何善用 **PostgreSQL 19.0** 與 **Oracle 26ai Free** 的原生語法寫出更簡潔、更快速、更安全的解法。
- **驗證基準環境**：`rocky2`（PostgreSQL 19.0 + Oracle 26ai Free，所有 PG SQL 腳本強制顯式 `BEGIN; ... COMMIT;`）。
- **目錄結構**：
  - `PLAN.md`：專案規劃、版型規範與分批進度
  - `CATALOG_100.md`：10 章 × 10 題完整目錄、業務場景與雙引擎原生亮點
  - `SCHEMA_DESIGN.md`：4 套共用業務 Schema（電商交易、排程區間、組織與 BOM 階層、半結構化事件日誌）
  - `schema/pg19/` & `schema/ora26ai/`：雙引擎一鍵建表與確定性測試資料（Seed）腳本
  - `chapters/ch01` ～ `chapters/ch10`：每章 10 題完整題解 Markdown + 可執行 `.sql` 腳本
  - `outputs/`：雙引擎實機執行輸出與關鍵 `EXPLAIN` / `DBMS_XPLAN` 實證紀錄

## 每題固定四段式精簡版型
1. **業務情境與目標**：一句話講清真實場景 + 預期輸出欄位。
2. **ANSI / 直覺寫法的痛點**：點出多層子查詢、重掃資料表、或競態條件風險。
3. **雙引擎原生最佳解**：
   - **PostgreSQL 19 原生解**（標註專屬語法）
   - **Oracle 26ai 原生解**（標註專屬語法）
4. **實機驗證與原理解析**：附 `rocky2` 實機跑出的精簡輸出，以及關鍵題的 `EXPLAIN (ANALYZE, BUFFERS)` / 執行計畫差異點評。

## 分批推進節奏（共 5 批，每批 2 章 20 題）
- ✅ **階段 0（2026-12-13 18:29 臺北完成）**：`rocky2` PG 19.0（`classic_sql_100`，C.UTF-8 builtin 排序、`Asia/Taipei`）與 Oracle 26ai Free（`classic_sql_100@FREEPDB1`）建置 4 套共用 Schema、25 張表、354 列 Seed，雙引擎列數 25/25 一致、0 錯誤（`outputs/00_schema_verify.txt`）。
- ✅ **第 1 批（Ch 1–2，Q01–Q20，2026-12-13 18:29 臺北完成）**：去重／Top-N + 條件聚合／樞紐／多維報表。4 支腳本雙引擎 0 錯誤，27 個比對區塊逐列 MATCH（`outputs/parity_ch01_ch02.txt`）；講義 `chapters/ch01-dedup-latest-topn.md`、`chapters/ch02-conditional-agg-pivot-rollup.md`。
- ✅ **第 2 批（Ch 3–4，Q21–Q40，2026-12-13 18:42 臺北完成）**：進階視窗／時間序列 + 連續區間／斷點／模式比對。Seed 追加 15 筆 `login_failed` 事件（Q37，並刻意留 event_id 缺號 17、24、29–30 供 Q33）與 R102 連續調價 2 筆（Q39），雙引擎同步、重驗 25 表 371 列一致；4 支腳本 0 錯誤，26 個比對區塊逐列 MATCH（`outputs/parity_ch03_ch04.txt`）；講義 `chapters/ch03-window-timeseries.md`、`chapters/ch04-gaps-islands-pattern-matching.md`。
- ✅ **第 3 批（Ch 5–6，Q41–Q60）已完成（2026-12-13 18:51 臺北）**：時間區間重疊／歷史快照 + 樹狀階層／BOM／SQL/PGQ。雙引擎 0 錯誤，parity Ch5 12/12、Ch6 14/14 MATCH（`outputs/parity_ch05_ch06.txt`）。
  - 發現：PG `EXCLUDE USING gist` 實機拒絕重疊 CONFIRMED（SQLSTATE 23P01），HOLD 與相鄰 `[)` 區間放行；Oracle 以父列 `FOR UPDATE` 序列化示範同等效果；兩邊示範皆還原，reservations 仍 15 筆。
  - 發現：R202 費率表 6/30 缺口同時出現在 Q44（5 晚只計 4 晚）、Q45（快照 NULL）、Q46（GAP／range_agg 2 段）。
  - 發現：PG 遞迴 CTE 錨點 numeric(10,2) vs 遞迴項 numeric → ERROR 42804，需錨點轉型；Oracle 無此問題。
  - 發現：Oracle 26ai `CREATE PROPERTY GRAPH aml_graph` + `GRAPH_TABLE` 三角循環結果與 PG WITH RECURSIVE 一致；aml_graph 保留於 classic_sql_100 schema 作為教材物件（只是 metadata，不改資料）。PG 的 `CYCLE`／`SEARCH` 子句與 Oracle `NOCYCLE`／`CONNECT_BY_ROOT`／`CONNECT_BY_ISLEAF` 對照完成。
- ✅ **第 4 批（Ch 7–8，Q61–Q80）已完成（2026-12-13 19:03 臺北）**：JSON／陣列半結構化 + 資料異動／原子操作／可寫入 CTE。雙引擎 0 錯誤，parity Ch7 10/10、Ch8 11/11 MATCH（含章末 Seed 核對：雙引擎 25 表 371 列），`outputs/parity_ch07_ch08.txt`。
  - 發現：PG 19 `RETURNING old.*/new.*`（Q71/Q72/Q75/Q77）與 `MERGE ... WHEN NOT MATCHED BY SOURCE ... RETURNING merge_action()` 實機可用；Oracle 26ai `RETURNING OLD/NEW ... INTO`、`UPDATE ... FROM`、`DELETE ... FROM` 直接聯結實機可用；Oracle MERGE 無 NOT MATCHED BY SOURCE，以「目標 FULL OUTER JOIN 來源」當 USING 一句完成。
  - 發現：Oracle `JSON_TRANSFORM` SET/REMOVE 與 PG `jsonb_set`/`-` 鍵值一致（jsonb 會重排鍵）；PG `jsonb_set` 給 NULL 會讓整份文件變 NULL，`jsonb_set_lax(..., 'delete_key')` 可避免；Oracle 以每列 `JSON_DATAGUIDE` 做 Schema Discovery、以 `WITH FUNCTION`（JSON_OBJECT_T）列鍵做設定檔 diff。
  - 踩雷：Oracle 保留字 `raw`（ORA-03050）；`WHERE CURRENT OF` 不可接 RETURNING（ORA-03049）；Oracle 複合唯一鍵 (campaign, NULL) 互相衝突（ORA-00001）→ 函數唯一索引；REGEXP_SUBSTR '[^,]*' 空比對錯位。
  - Seed：Ch8 每題 ROLLBACK；Oracle 示範 GTT（ch08_*）章首建立、章末 DROP PURGE，殘留 0；IDENTITY 序列值不隨 ROLLBACK 退回（不影響列數）。
- ✅ **第 5 批（Ch 9–10，Q81–Q100）已完成（2026-12-13 19:17 臺北）**：高併發鎖定／防坑 + 綜合實戰魔王題。雙引擎 0 錯誤，parity Ch9 15/15、Ch10 16/16 MATCH（含章末 Seed 核對：雙引擎 25 表 371 列；Q98 pg_trgm 已隨 ROLLBACK 移除），`outputs/parity_ch09_ch10.txt`；多連線實測 `scripts/ch09_concurrency_demo.sh`。
  - 發現：SKIP LOCKED 雙連線（A 2、8 → B 10、1）雙引擎一致；NOWAIT/lock_timeout 55P03 vs ORA-00054（WAIT 1 也是 ORA-00054）；阻擋者以 pg_cancel_backend（57014）／ALTER SYSTEM CANCEL SQL（ORA-01013）安全中止。
  - 發現：PG 列值比較 keyset 成為 Index Only Scan 的 Index Cond；Oracle 列值 `<` 右側放子查詢 ORA-01796；PG timestamptz 的 EXTRACT 函數索引 42P17（非 IMMUTABLE）；Oracle 隱式轉型 TO_NUMBER("SKU") 實際執行 ORA-01722；PG 部分 INCLUDE 索引 vs Oracle CASE FBI（皆 2 列）；Oracle USE_CONCAT 產生 LNNVL。
  - 踩雷：Oracle ROLLUP 輸出別名與欄位同名 ORA-00979；SQL*Plus COLUMN 格式撞名顯示 ###。
  - Q99：改寫前後結果逐列相同，排名部分 Buffers shared hit 225 → 1。
- ✅ **全書 100 題完成**：10 章 × 10 題，雙引擎 0 錯誤，比對區塊合計 131/131 MATCH；根目錄 `README.md` 完成。
- **收尾上架**：開源 GitHub Repo + 部落格專區 + Google Drive 備份。

## 實機執行方式（rocky2）
- 工作目錄：`/rustboy/classic-sql-100/`（box 為正本：`/home/box/rustboy/課程/classic-sql-100/`）
- PG 19.0：`psql -h /lake/pg19-oracle-migration/sock -p 55701 -v ON_ERROR_STOP=1 -d classic_sql_100 -f chapters/chXX_pg19.sql`（~/.psqlrc AUTOCOMMIT off，腳本皆顯式 BEGIN/COMMIT）
- Oracle 26ai Free：以 `classic_sql_100` 連 `//localhost:1521/FREEPDB1`（測試密碼存 `/rustboy/classic-sql-100/.ora_pw`，mode 600），`@chapters/chXX_ora26ai.sql`
- 雙引擎一致性：psql `--csv`（分隔 `|`）與 SQL*Plus `SET MARKUP CSV ON DELIMITER |` 依 `### 標籤` 逐列比對

## 已實測的雙引擎差異（持續累積）
- Oracle 26ai 不支援 `IS DISTINCT FROM`（ORA-00908）與聚合 `FILTER`；支援 `QUALIFY`、`EXCEPT`、`VALUES` 表建構子、`BOOLEAN_OR_AGG/BOOLEAN_AND_AGG`、GROUP BY 別名。
- Oracle `EXTRACT` 作用於 TIMESTAMP WITH TIME ZONE 回傳 UTC 值（1011 訂單台北 5/1 00:20 → 4 月）；需 `CAST(... AS DATE)`。
- Oracle 不允許 TIMESTAMP WITH TIME ZONE 欄位當 PK/UNIQUE（ORA-02329）→ `metric_samples` 改一般索引。
- **PG 19.0 支援視窗函式 `IGNORE NULLS`**（寫在括號外：`LAST_VALUE(x) IGNORE NULLS OVER w`；Oracle 寫在括號內）。PG 19 仍無 `MATCH_RECOGNIZE`、`QUALIFY`。
- Oracle：TSTZ 相減得 INTERVAL，`EXTRACT(DAY ...)` 只取完整天數（67 個日曆日被算成 66）；`share` 為保留字（ORA-00923）；MATCH_RECOGNIZE 輸出別名與 JOIN 表欄位撞名需加前綴（ORA-00918）。
- PG 19.0 無 `min_by/max_by`（有 `any_value`）；`UNPIVOT` 預設排除 NULL、PG `LATERAL VALUES` 預設保留 NULL。
