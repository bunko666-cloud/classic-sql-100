# 《經典 SQL 一百題》T-SQL 版：Babelfish for PostgreSQL 實測

> 第三個版本：把 100 題搬到 **T-SQL**，在 **Babelfish for PostgreSQL 6.1.0**（PostgreSQL 18.4 上的 SQL Server 相容層，TDS 1433）實機逐題驗證。
> 本版在 **Rocky Linux 10.3（aarch64／ARM64，Apple Silicon 上的虛擬機）** 上從原始碼編譯並執行；原始碼未做任何修改，只調整編譯旗標。

## 結論先看

| 判定 | 題數 | 說明 |
|---|---|---|
| ✅ 相同（語句原樣可跑） | 3 | Q07、Q42、Q59 |
| 🔁 改寫成 T-SQL 後結果相同 | 94 | 語法必須改寫（LIMIT→TOP、:: 轉型、FILTER→CASE、LATERAL→APPLY、陣列／JSONB／RANGE 型別改寫、PG 特有函式等），改寫後與 PG 逐列相同 |
| ⚠️ 仍有行為差異 | 3 | Q65、Q84、Q85（見下文） |
| ❌ 整題無法移植 | 0 | Babelfish 不支援的原生寫法，每題都找得到可行的等價改寫 |

- 含「PG 專屬子題」的題 19 題（EXPLAIN 計畫、pg_trgm、tsvector、multirange、TABLESAMPLE、EXCLUDE 等 T-SQL 本來就沒有對應）：Q1、Q6、Q7、Q10、Q34、Q42、Q46、Q57、Q61、Q67、Q83、Q84、Q85、Q87、Q88、Q89、Q98、Q99、Q100。這些子題標為 pg-only，不算失敗。
- 含「Babelfish 不支援的原生寫法」的題 14 題（題目本身以改寫繞過）：Q3、Q8、Q14、Q17、Q19、Q23、Q42、Q64、Q72、Q75、Q77、Q78、Q89、Q98。
- 在 Babelfish 實測中，共新發現 **11 個**事前功能檢核表（298 項）沒有的缺口，列在下方「Babelfish 缺口與繞法」。
- 功能驗證，只跑一次；**沒有做任何效能或空間量測**。

## 實測環境

| 項目 | 版本／數值 |
|---|---|
| 作業系統 | Rocky Linux release 10.3 (Red Quartz) |
| 核心／架構 | 6.12.0-264.24.1.el10_3.**aarch64**（**ARM64**，Apple Silicon 上的虛擬機） |
| 編譯器 | gcc 14.4.1 |
| Babelfish | 6.1.0（引擎 tag `BABEL_6_1_0__PG_18_4`、extensions tag `BABEL_6_1_0`），**於 ARM64 從原始碼編譯，未修改任何原始碼** |
| PostgreSQL | 18.4（Babelfish 引擎版，連接埠僅 localhost） |
| ANTLR | 4.13.2 |
| Java | OpenJDK 21.0.13 |
| 用戶端 | usql 0.21.6（亦可用 go-sqlcmd） |
| TDS 連接埠 | 1433；`migration_mode = multi-db` |
| 資料庫 | `classic_sql_100`（schema：shop／booking／hierarchy／events；25 張表、371 列 Seed） |

編譯時只需要調整編譯旗標（gcc 14 較嚴格的警告、ANTLR 4.13.2、OpenSSL 3 與 PG 18 的相容旗標），不需動原始碼。PG 19 與 Oracle 26ai 兩個版本則是在 Rocky Linux 10.3（x86_64）測試機上驗證。

## 怎麼跑

1. 準備一個跑著的 Babelfish（參考 [babelfishpg.org](https://babelfishpg.org/) 與 babelfish_extensions 的 INSTALLING 文件），建立一個 TDS 登入帳號（以下範例為 `babelfish_user`）。
2. 安裝 [usql](https://github.com/xo/usql)（單一執行檔，內建 SQL Server 與 PostgreSQL 驅動）；也可改用 sqlcmd，但要自己處理 `\echo`／`\pset` 這類 usql 指令。
3. 建庫、建表、灌 Seed（在 `master` 執行建庫腳本，之後連到 `classic_sql_100`）：

```bash
export BBF='ms://babelfish_user:<密碼>@localhost:1433'
usql "$BBF/master?encrypt=disable"            -f schema/tsql-babelfish/00_create_db.sql
usql "$BBF/classic_sql_100?encrypt=disable"   -f schema/tsql-babelfish/01_ddl.sql
usql "$BBF/classic_sql_100?encrypt=disable"   -f schema/tsql-babelfish/02_seed.sql
usql "$BBF/classic_sql_100?encrypt=disable"   -f schema/tsql-babelfish/03_rowcounts.sql   # 應為 25 表、共 371 列
```

4. 逐章執行（各章互相獨立；會改資料的示範都包在 `\begin ... \rollback` 內，跑完 Seed 不變）：

```bash
usql "$BBF/classic_sql_100?encrypt=disable" -f chapters/ch01_tsql.sql
```

每題以 `\echo '### Q01'` 這類標籤分段，輸出為 CSV，原始輸出收在 [outputs/tsql/](outputs/tsql/)（例如 `outputs/tsql/ch01_tsql.out`），你的輸出應與它逐字相同。

> usql 的注意事項：以 `SELECT`／`WITH` 開頭的批次才會取回結果集，所以不回傳結果的批次，章節腳本都以 `select 1 as _m where 1=0` 起頭；usql 也不顯示 `EXECUTE` 與 `UPDATE ... RETURNING` 的結果列，這是工具行為，不是 Babelfish 的問題。

## 檔案一覽

| 路徑 | 內容 |
|---|---|
| [schema/tsql-babelfish/](schema/tsql-babelfish/) | 建庫、DDL、Seed、列數核對（由 PG 版機械轉換） |
| [chapters/ch01_tsql.sql](chapters/) ～ `ch10_tsql.sql` | 100 題 T-SQL 改寫版；每題註解標明改寫類型（@S 僅加 schema 前綴、@R 需改寫、@U 預期不支援、@D 預期有差異、@P PG 專屬、@N DML 步驟） |
| [outputs/tsql/chNN_tsql.out](outputs/tsql/) | 每章在 Babelfish 上的實機輸出（CSV） |
| [outputs/tsql/parity/chNN.compare.json](outputs/tsql/parity/) | 每個標籤與 PG 的逐列比對判定 |
| [outputs/tsql/PARITY_BY_QUESTION.md](outputs/tsql/PARITY_BY_QUESTION.md) | 100 題逐題判定與改寫說明 |
| [outputs/tsql/rowcounts_after_load.csv](outputs/tsql/rowcounts_after_load.csv)、[rowcounts_after_all_chapters.csv](outputs/tsql/rowcounts_after_all_chapters.csv) | 載入後與整份驗證結束後的列數（兩者相同：25 表 371 列） |

## 比對方式與基準說明

- 同一章分別在 PG 與 Babelfish 各跑一次，依 `### 標籤` 對齊，數字、日期、布林、JSON 正規化後逐列比對。
- **PG 基準是 Babelfish 底下那個 PostgreSQL 18.4，不是 PG 19。** 有 3 段在比對的 PG 側需要改用 PG 18.4 可執行的等價寫法當基準：Q23 的 `IGNORE NULLS`（PG 19 新語法，PG 18.4 不支援）、Q65 的 `UPDATE ... RETURNING` 與 Q86 的 `EXECUTE`（usql 不顯示這兩種語句的結果列，PG 側改以等價寫法取得結果）。PG 19 版的原題與結果仍以本倉庫的 `chNN_pg19.sql` 為準。
- 第 9 章的「雙連線鎖定實測」無法在單一 usql 連線重現，T-SQL 版只驗證**語句層級**可執行；真正的雙連線行為請看 PG／Oracle 版的 `scripts/ch09_concurrency_demo.sh`。
- 第 8 章的 DML 題只判斷成功／失敗，結果由後面的狀態查詢逐列比對；IDENTITY 序號不隨 ROLLBACK 回退，故新插入列的 id 可能與 PG 不同（不比對 id）。
- Seed 完整性：整份驗證結束後 25 張表列數與載入時逐列相同（371 列）。

## 判定為「有差異」的題
- **Q65 局部更新 JSON 文件中的深層欄位（不覆蓋其他鍵值）**
  - `Q65-lax-pg`：jsonb_set(..., NULL) 會讓整份文件變 NULL、jsonb_set_lax 才能 delete_key；T-SQL 的 JSON_MODIFY(..., NULL) 本來就是「刪鍵」，沒有「NULL 毒死整份文件」的陷阱 -> set_null_kills_doc 恆為 false
  - `Q65-update-pg`：另：JSON_MODIFY 寫入 bit 值會變成字串 "1"（非 JSON true），故 reviewed 與 PG 的 true 不同。SAVEPOINT + UPDATE ... RETURNING -> BEGIN TRAN + UPDATE ... OUTPUT inserted.* + ROLLBACK（批次以 select 起頭，避免 usql 攔截 BEGIN）
  - `Q65-doc-literal`：同 Q65-doc-pg，但保留原本的裸數字常值 6：Babelfish 寫成字串 "6"（SQL Server 則是數字 6）
- **Q84 避免索引失效：對欄位套函式（`EXTRACT(YEAR FROM dt)`）改寫為區間查詢**
  - `Q84-fbi-pg`：PG 拒絕對 timestamptz 建 EXTRACT 函式索引（非 IMMUTABLE）；Babelfish 則接受「計算欄位 + 索引」（YEAR(datetimeoffset)），行為不同
- **Q85 隱性型別轉換陷阱（字串欄塞數字、數字欄比字串）與 `EXPLAIN` 抓漏**
  - `Q85-strict-pg`：文字欄位比數字：PG 回 42883（不做隱性轉型）；T-SQL 會把 sku 轉 int（資料型別優先序），Babelfish 於執行期報轉型錯誤——同樣是錯誤，但錯誤碼與訊息不同

## Babelfish 缺口與繞法

標「新」＝事前 298 項功能檢核表沒有的項目；標「既有」＝檢核表已列為不支援或部分支援，這次在真實題目裡再次踩到。

| # | 缺口 | 與事前檢核表 | 受影響題 | 繞法 |
|---|---|---|---|---|
| 1 | `GROUPING_ID(a,b)` → `GROUPING_ID() is not currently supported` | 新 | Q14 | `GROUPING(a)*2 + GROUPING(b)` |
| 2 | `IS [NOT] DISTINCT FROM` → 語法錯誤 | 新 | Q08、Q88、Q91 等 | `(a <> b OR (a IS NULL AND b IS NOT NULL) OR (a IS NOT NULL AND b IS NULL))`；Q08 用 `EXCEPT` |
| 3 | `CONVERT(varchar, varbinary, 1 或 2)` 忽略 style，回傳原始位元組 | 新 | Q06（md5 排序） | `SUBSTRING(sys.fn_varbintohexstr(HASHBYTES(...)),3,32)` |
| 4 | `CONVERT(varchar, datetimeoffset, 108)` 忽略 style（120 正常） | 新（先前只測 datetime） | Q23（時間格式化） | 先 `CAST(x AS time)`，或 `SUBSTRING(CONVERT(...,120),…)` |
| 5 | `SUM()`／`LAG()` 對 decimal(10,2) 回 numeric(38,8)；後續 `/` 溢位 `Arithmetic overflow error for data type numeric` | 既有（scale-8）＋新（會溢位） | Q21、Q39、Q70 | 把聚合結果 CAST 回 decimal(18,2) 再運算 |
| 6 | 相關子查詢引用外層 GROUP BY 運算式 → `subquery uses ungrouped column ... from outer query` | 新 | Q05 | 拆成 CTE 再 JOIN |
| 7 | `JSON_MODIFY`：裸數字常值或 bit 被寫成 JSON 字串（`"6"`、`"1"`）；`JSON_MODIFY(...,NULL)` 為刪鍵（符合 SQL Server） | 既有（T09 numbers→strings）＋新（bit 無法寫成 true） | Q65 | 數字用 `CAST(6 AS int)` 可寫成數字；bit 無解 |
| 8 | `LAST_VALUE(...) IGNORE NULLS OVER` 語法錯誤（SQL Server 2022 支援） | 新 | Q23 | `MAX(CASE ...) OVER (ROWS UNBOUNDED PRECEDING)` 的 fill-down 寫法 |
| 9 | `GENERATE_SERIES(...) AS g` 再用 `g.value` → column does not exist | 既有（F19） | Q19 | 用 `SELECT * FROM GENERATE_SERIES` 或遞迴 CTE／數字表 |
| 10 | `PERCENTILE_CONT ... WITHIN GROUP ... OVER ()` 不支援 | 既有（T10） | Q17 | 改 `SELECT DISTINCT PERCENTILE_CONT(...) OVER (PARTITION BY ...)` 或手算分位 |
| 11 | `TOP (n) WITH TIES` 於 CROSS APPLY 內不支援 | 既有（F24） | Q03 | ROW_NUMBER／RANK 篩選 |
| 12 | `JSON_OBJECT('k': v)` 不支援 | 既有（T10） | Q64、Q100 | `FOR JSON PATH`（巢狀也可） |
| 13 | 具名視窗 `WINDOW w AS (...)` 不支援；視窗 `RANGE` 帶數值偏移連 SQL Server 本身也不支援 | 既有（T11） | Q21、Q37 | 相關子查詢取代 RANGE 偏移；視窗內重複寫完整定義 |
| 14 | `MERGE`（含 NOT MATCHED BY SOURCE）完全不支援 | 既有（02_merge） | Q71、Q77 | UPDATE + INSERT ... WHERE NOT EXISTS + UPDATE（同一交易） |
| 15 | `WITH d AS (...) DELETE/UPDATE d`（可寫入 CTE 當目標）→ `relation "d" does not exist` | 既有（04_cte T06/T07） | Q73、Q78 | 暫存表 + `DELETE ... OUTPUT deleted.* INTO #t`；以 identity rid 做 JOIN 刪除 |
| 16 | `UPDATE ... FROM ... JOIN ... OUTPUT inserted.*` → `missing FROM-clause entry for table`（暫存表、schema 表皆然） | **新** | Q75 | 拿掉 OUTPUT，另用 SELECT 驗證；或不含 FROM 的相關子查詢式 UPDATE |
| 17 | `UPDATE ... OUTPUT deleted.col`：自引用 SET 時 `column reference is ambiguous`；目標為 schema 限定名（shop.products）時 `relation "products" does not exist` | 既有（G08）＋新（schema 限定名變體） | Q72 | 只取 `inserted.`（新值）；舊值用交易內先讀 |
| 18 | `UPDATE STATISTICS`（對應 PG ANALYZE）不支援 | 新 | Q89 | 估計列數讀 `sys.partitions.rows`（未 ANALYZE 的表可能是 0） |
| 19 | `CREATE FULLTEXT CATALOG / INDEX`（CONTAINS／FREETEXT）不支援 | 新 | Q98 | LIKE + LEN/REPLACE 計次的可攜寫法（Q98 本題即此） |
| 20 | 範圍型別與排除約束：`EXCLUDE USING gist`、daterange 的 `&&`／`*` 無對應 | 新（相對 T-SQL 本來就沒有） | Q42、Q96 | 半開區間比較 `a.from < b.to AND b.from < a.to`；觸發器或應用層檢查 |
| 21 | `EXECUTE`（預備語句）／`UPDATE ... RETURNING` 在 **usql** 不顯示結果列（工具限制，非 Babelfish） | 工具行為 | Q65、Q86（PG 端） | PG 端用 `WITH u AS (UPDATE ... RETURNING ...) SELECT`；T-SQL 端批次以 `select 1 as _m where 1=0` 開頭 |

**行為差異（非缺口）**：預設定序 `bbf_unicode_cp1_ci_as` 不分大小寫，PG 為 C.UTF-8；DISTINCT／GROUP BY／比較結果可能不同（例如 Q05 distinct_raw 12 vs 13），需區分大小寫時用 `COLLATE Latin1_General_BIN2`。T-SQL 的 NULL 排序為 NULL 最小（先出），PG 預設最大；整數 `AVG` 在 T-SQL 為整數除法（Q24 的 int-avg 陷阱，PG 回 1.5、T-SQL 回 1）；date 轉 datetimeoffset 一律當 +00:00，需明確 `TODATETIMEOFFSET(x,'+08:00')`。

**Babelfish 支援且超出預期的項目**：交易內 `CREATE INDEX`／暫存表／`DELETE ... OUTPUT ... INTO #temp`；`WITH (UPDLOCK, READPAST)`（對應 FOR UPDATE SKIP LOCKED）；filtered unique index、filtered index + INCLUDE；計算欄位上建索引（`year(order_at)`，PG 對 timestamptz 的 EXTRACT 函式索引反而拒絕）；`SET BABELFISH_SHOWPLAN_ALL ON`（輸出 PG 計畫文字，見 Q84／Q87 的 *-showplan）；`OPENJSON` 鍵存在檢查；巢狀 `FOR JSON PATH`；遞迴 CTE（需 UNION ALL 與深度防呆）；`STRING_AGG ... WITHIN GROUP`；`FORMAT`（樣式不含 CJK 時）。

## 真 SQL Server 2025 對照

> 2026-12-15 補充。前面所有比較都是「Babelfish 對 PostgreSQL」；這一節補上搬家團隊最想知道的另一半：**跟真的 SQL Server 比，結果一樣嗎？**

### 白話版

做法很單純：用微軟官方的 SQL Server 2025 Linux 容器，把**同一套 T-SQL 腳本、同一個 usql 版本、同樣逐章執行**，再把輸出和上面已發布的 Babelfish 輸出逐題對照。

| 結果 | 題數 | 白話意思 |
|---|---|---|
| 相同 | 69 | 真 SQL Server 與 Babelfish 的輸出逐字相同 |
| 有差異 | 28 | 大多是「長得不一樣、意思一樣」（小數位數、JSON 排版、列順序），少數是 Babelfish 真的做不到 |
| 在真 SQL Server 報錯 | 3 | Q33（真正的可攜性陷阱）、Q84 與 Q87（只出在 Babelfish 專屬的執行計畫指令） |

用一句話說：**Babelfish 對這 100 題的答案，有接近七成（69 題）和真 SQL Server 逐字相同；剩下的差異裡，真正會讓結果算錯的很少，多半是格式與錯誤訊息。** 反過來也要小心：有一題（Q33）在 Babelfish 上跑得好好的，搬到真 SQL Server 會直接報錯——所以「在 Babelfish 上能跑」不等於「寫的是標準 T-SQL」。

### 驗證一：對照環境

| 項目 | 真 SQL Server 這一方 | Babelfish 這一方（上文） |
|---|---|---|
| 引擎 | Microsoft SQL Server 2025 (RTM-CU11-GDR) (KB5133577) **17.0.5075.4** (X64)，Developer Edition，Linux 容器（映像 2025-CU11-GDR1-ubuntu-24.04） | Babelfish for PostgreSQL 6.1.0（PostgreSQL 18.4） |
| 主機架構 | Ubuntu 24.04.5 LTS，**x86_64** | Rocky Linux 10.3，**aarch64／ARM64** |
| 資料庫 | 相容性層級（compatibility level）**170**；定序 SQL_Latin1_General_CP1_CI_AS | bbf_unicode_cp1_ci_as |
| 用戶端 | usql 0.21.6（linux-amd64） | usql 0.21.6（linux-arm64） |

兩邊的 CPU 架構不同（x86_64 對 ARM64），但這是功能與結果驗證，不涉及效能。一樣沒有做任何效能或空間量測。

### 驗證二：差異從哪裡來

195 個題目標籤中，153 個輸出逐字相同。差異歸成幾類：

| 差異類型 | 題 |
|---|---|
| Babelfish 缺口：原生 T-SQL 寫法在真 SQL Server 可正常執行（見驗證三） | Q3、Q8、Q14、Q17、Q19、Q23、Q64、Q72、Q75、Q77、Q89 |
| 數值相同，只有小數位數不同（Babelfish 的 decimal SUM／LAG 結果是 scale 8；SQL Server 保留原本的 scale） | Q12、Q16、Q20、Q21、Q22、Q23、Q25、Q36、Q59、Q99 |
| JSON 文字排版不同（Babelfish 會重排鍵的順序並加空白），語意相同 | Q64、Q65、Q69、Q100 |
| JSON 值的型別不同（真正的行為差異） | Q65 |
| IDENTITY 序號不同（本來就不比對 id） | Q72、Q80 |
| 沒有 ORDER BY，列的順序不同，集合相同 | Q78 |
| 系統目錄的值不同：`sys.partitions.rows` 在真 SQL Server 是實際列數 31，Babelfish 未 ANALYZE 時是 0 | Q89 |
| 兩邊都報錯，但錯誤號與訊息不同 | Q42、Q78、Q85、Q98 |

### 驗證三：前面點名的幾題，真 SQL Server 怎麼說

- **Q05（DISTINCT 計數 12 對 13）**：真 SQL Server 與 Babelfish **完全相同**。加上 `COLLATE Latin1_General_BIN2` 回 14、13、12；用預設不分大小寫定序回 14、12、12。所以 12 對 13 來自「不分大小寫定序」對上 PG 的 C 定序，不是 Babelfish 的缺陷，真 SQL Server 行為一致。
- **Q24（整數 AVG）**：真 SQL Server 回 `1`，與 Babelfish 相同（PG 回 1.5）。整數除法是 T-SQL 本身的語意。
- **Q85（隱性型別轉換）**：兩邊都報錯，但真 SQL Server 的是 `245: Conversion failed when converting the nvarchar value 'SKU-3C-001' to data type int.`，Babelfish 是 PostgreSQL 的 `33557097: invalid input syntax for type integer`。**錯誤號 245 在這次第一次由真機證實。**
- **Q65（JSON_MODIFY）**：主查詢相同。差在 Babelfish：裸數字 6 被寫成字串 `"6"`（真 SQL Server 寫成數字 `6`）；寫入 bit 值時，真 SQL Server 寫成 JSON `true`，Babelfish 變成 `1`。這兩點是 Babelfish 的缺口。另外真 SQL Server 會保留原本的鍵順序、不加空白，Babelfish 會重排並加空白，只是排版差異。
- **Q84**：Q84 與「計算欄位 + 索引」（`Q84-fbi-pg`）和 Babelfish 相同，真 SQL Server 也接受對 YEAR(datetimeoffset) 建計算欄位索引。只有 `SET babelfish_showplan_all` 在真 SQL Server 回 `195: 'babelfish_showplan_all' is not a recognized SET option`，這是 Babelfish 專屬指令，預期之中。

### 驗證四：11 個 Babelfish 缺口，在真 SQL Server 全部原生可執行

| # | 缺口寫法 | 真 SQL Server 2025 結果 |
|---|---|---|
| 1 | `GROUPING_ID(city, tier)` | 可用 |
| 2 | `IS [NOT] DISTINCT FROM` | 可用（NULL 也被算進去：11，而 `<>` 只算到 10） |
| 3 | `CONVERT(varchar, varbinary, 1／2)` | style 有效（0x… 與無前綴兩種） |
| 4 | `CONVERT(varchar, datetimeoffset, 108)` | style 有效（回 `12:34:56`） |
| 5 | decimal 的 SUM／LAG 小數位數 | 保持 scale 2，後續相除不溢位 |
| 6 | 相關子查詢引用外層 GROUP BY 運算式 | 可用 |
| 7 | `LAST_VALUE(...) IGNORE NULLS OVER` | 可用（compatibility level 170） |
| 8 | `UPDATE ... FROM ... JOIN ... OUTPUT` | 可用 |
| 9 | `UPDATE shop.products ... OUTPUT deleted.*`（schema 限定目標） | 可用 |
| 10 | `UPDATE STATISTICS ... WITH FULLSCAN` | 可用 |
| 11 | `CREATE FULLTEXT CATALOG` | 容器沒有安裝全文檢索元件（`FULLTEXTSERVICEPROPERTY('IsFullTextInstalled')` 為 0），但在交易外建立目錄的中繼資料會成功；在交易內建立回 `574`。沒有測 `CREATE FULLTEXT INDEX` 與 `CONTAINS` |

另外，章節裡其他「原生寫法」的標籤（`TOP WITH TIES` 放在 APPLY 內、`PERCENTILE_CONT ... OVER ()`、`GENERATE_SERIES`、`IGNORE NULLS`、`JSON_OBJECT`、`MERGE`、可寫入 CTE 的 `DELETE`）在真 SQL Server 也都能跑。

### 驗證五：Q33 是真正的可攜性陷阱（Babelfish 接受，真 SQL Server 拒絕）

Q33 的「列出所有缺號」用遞迴 CTE 產生完整序列，再 EXCEPT 掉實際存在的編號。遞迴成員裡原本寫了一個聚合子查詢當終點：

```sql
-- 原寫法（Babelfish 6.1.0 可執行；真 SQL Server 2025 回 467）
WITH r AS (SELECT MIN(event_id) AS n FROM events.app_events
           UNION ALL SELECT n + 1 FROM r WHERE n < (SELECT MAX(event_id) FROM events.app_events))
SELECT n AS missing_id FROM r
EXCEPT SELECT event_id FROM events.app_events
ORDER BY 1;
```

真 SQL Server 的錯誤是：`467: GROUP BY, HAVING, or aggregate functions are not allowed in the recursive part of a recursive common table expression 'r'.` 規則是「遞迴成員內不能有聚合」，而 Babelfish 沒有擋。解法是把 MIN／MAX 先算在一個**非遞迴**的 CTE，遞迴成員只去連它：

```sql
-- 真 SQL Server 2025 可執行的寫法（Babelfish 6.1.0 已補驗，結果相同（2026-12-16））
WITH b AS (SELECT MIN(event_id) AS lo, MAX(event_id) AS hi FROM events.app_events),
r AS (SELECT lo AS n FROM b
      UNION ALL SELECT r.n + 1 FROM r CROSS JOIN b WHERE r.n < b.hi)
SELECT n AS missing_id FROM r
EXCEPT SELECT event_id FROM events.app_events
ORDER BY 1;
```

在 SQL Server 2025 上回 17、24、29、30，與上文已發布的 Babelfish 輸出相同（遞迴深度由 `n < hi` 保護）。**這個改寫版先前只在真 SQL Server 驗證過；2026-12-16 已在 Babelfish 6.1.0 補驗，結果相同**；原寫法則維持不動，繼續對應已發布的 Babelfish 輸出。要提醒的是：如果你的目標是「將來也要能回到真 SQL Server」，用 Babelfish 測試通過並不保證語法合規。

### 驗證六：相容性層級與「2014」版本字串

把整套題目在相容性層級 **120**（SQL Server 2014）的全新資料庫上重跑一次：

- 原本有差異的題，差異**全部照舊**，與相容性層級無關。
- 多出來的錯誤全都是「功能需要較新的層級」：`OPENJSON`（Q63、Q66、Q67、Q69、Q70、Q97）與 `STRING_SPLIT`（Q68、Q86）需要 130 以上；Q62 的 `OPENJSON ... WITH` 路徑語法在 120 也會錯；`GENERATE_SERIES`（Q19）需要 160 以上。
- 所以這 100 題的 T-SQL 腳本，實際需要 **相容性層級 130 以上**（用到 GENERATE_SERIES 則要 160 以上）。
- Babelfish 的 `@@VERSION` 回報的是 12.0（SQL Server 2014 的版本字串），卻接受 OPENJSON、STRING_SPLIT 這些在真 SQL Server 的 120 層級下會失敗的語法。**別把 Babelfish 的版本字串當成它的語法能力**。

### 驗證七：腳本修正與重現

- `schema/tsql-babelfish/01_ddl.sql` 的第一個批次是 `select 1 as _m where 1=0` 接著 `create schema shop`，真 SQL Server 回 `111: 'CREATE SCHEMA' must be the first statement in a query batch`。現在已在兩者之間加了批次分隔（usql 的 `\g`），Babelfish 與真 SQL Server 都能照同一份腳本載入。
- `chapters/ch09_tsql.sql` 先前少了 Q86 的查詢、Q87 與 Q87-plan-pg 共 14 行，和已發布輸出對不上，現已補回；補回後在真 SQL Server 重跑，Q86／Q87 輸出與已發布的 Babelfish 輸出逐字相同。
- 真 SQL Server 的原始輸出與逐題對照表放在 GitHub：[outputs/tsql-sqlserver2025/](https://github.com/bunko666-cloud/classic-sql-100/tree/main/outputs/tsql-sqlserver2025)；Q33 的改寫版在 [chapters/ch04_q33_sqlserver.sql](https://github.com/bunko666-cloud/classic-sql-100/blob/main/chapters/ch04_q33_sqlserver.sql)。
- 限制：第 9 章的鎖定題只在單一連線上驗證到「語句可執行」，與 Babelfish 版相同，沒有驗證真正的雙連線行為。

## 給 SQL Server 搬家團隊的建議

- 先用這 100 題的改寫清單當作「語法體檢表」：整份 100 題裡沒有任何一題完全無法移植，但有 94 題需要改寫——越多用到 `MERGE`、可寫入 CTE、`UPDATE ... FROM ... OUTPUT`、`IS DISTINCT FROM`、全文檢索的程式，搬家成本越高。
- 預設定序不分大小寫、decimal 聚合 scale 變 8、`TRY/CATCH` 抓不到部分未對應錯誤，這些行為差異比「語法不支援」更容易在上線後才被發現。
- 本版只驗證功能與結果正確性，不代表效能；任何效能結論請另行實測。
