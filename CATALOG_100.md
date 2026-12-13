# 《經典 SQL 一百題（不受限 ANSI 版）》完整目錄（Q01–Q100）

> 基準環境：`rocky2` PostgreSQL 19.0 × Oracle 26ai Free｜共用 Schema：A（`shop`）、B（`booking`）、C（`hierarchy`）、D（`events`）

---

## 第 1 章：去重、取最新一筆與 Top-N（Q01–Q10）

| # | 題目 | Schema | PG 19 原生武器 | Oracle 26ai 原生武器 |
|---|---|---|---|---|
| Q01 | 每位客戶的「最新一筆訂單」（含同秒平手決定規則） | A | `DISTINCT ON (customer_id)` | `KEEP (DENSE_RANK LAST ORDER BY ...)` |
| Q02 | 每個商品分類的「最高價與最低價商品名稱」（單次掃描） | A | `DISTINCT ON` / `ORDER BY` 聚合 | `MIN/MAX ... KEEP (DENSE_RANK FIRST/LAST)` |
| Q03 | 每個分類銷售額 Top 3 商品（含並列處理差異） | A | `LATERAL` + `LIMIT 3` / `FETCH WITH TIES` | `CROSS APPLY` + `FETCH FIRST 3 ROWS WITH TIES` |
| Q04 | 找出最近 30 天有下單、且取得其最後 2 筆訂單明細 | A | `CROSS JOIN LATERAL (... LIMIT 2)` | `OUTER APPLY (... FETCH FIRST 2 ROWS ONLY)` |
| Q05 | 不重複 Email 清單與重複帳號合併清單（找出誰重複註冊） | A | `HAVING COUNT(*) > 1` + `ARRAY_AGG` | `LISTAGG(... ON OVERFLOW TRUNCATE)` |
| Q06 | 每個城市的客戶隨機抽樣 2 人（不重覆、可控制穩定性） | A | `ORDER BY md5(...)` / `TABLESAMPLE` | `SAMPLE` / `DBMS_RANDOM` + `FETCH FIRST` |
| Q07 | 排除特定條件清單（反連接 Anti-Join 避開 `NOT IN` NULL 陷阱） | A | `WHERE NOT EXISTS` / `LEFT JOIN ... IS NULL` | `NOT EXISTS`（對照 `HASH JOIN ANTI`） |
| Q08 | 兩張表「差集與對稱差集」（核對新舊訂單快照差異） | A | `EXCEPT` + `IS DISTINCT FROM` | `MINUS` + `DECODE` / `IS DISTINCT FROM` |
| Q09 | 依自訂業務優先順序排序（VIP > 一般 > 停權，NULL 置底） | A | `array_position(ARRAY[...], status)` + `NULLS LAST` | `DECODE(status, ...)` + `NULLS LAST` |
| Q10 | 查詢「恰好買過 A 與 B 兩種商品、沒買過 C」的客戶 | A | `BOOL_AND` / `BOOL_OR` / `ARRAY_AGG @>` | `HAVING COUNT(DISTINCT ...) + LISTAGG` |

---

## 第 2 章：條件聚合、樞紐與多維報表（Q11–Q20）

| # | 題目 | Schema | PG 19 原生武器 | Oracle 26ai 原生武器 |
|---|---|---|---|---|
| Q11 | 單次掃描統計各狀態訂單筆數、金額與平均客單價 | A | `COUNT(*) FILTER (WHERE status = ...)` | `SUM(CASE WHEN ...)` + `COUNT(CASE ...)` |
| Q12 | 月度銷售交叉表（行轉列：1～12 月固定欄位） | A | `FILTER (WHERE EXTRACT(MONTH ...) = k)` / `crosstab` | 原生 `PIVOT (SUM(amount) FOR m IN (1..12))` |
| Q13 | 寬表轉長表（列轉行：將季度或指標欄位正規化） | A | `CROSS JOIN LATERAL (VALUES (...))` | 原生 `UNPIVOT` |
| Q14 | 部門 × 類別的階層小計與總計（區分真實 NULL 與小計 NULL） | A | `GROUP BY ROLLUP(...)` + `GROUPING()` | `GROUP BY ROLLUP(...)` + `GROUPING_ID()` |
| Q15 | 多維交叉報表：同時產出城市小計、等級小計與總計 | A | `GROUP BY GROUPING SETS ((city), (tier), ())` | `GROUP BY GROUPING SETS` / `CUBE` |
| Q16 | 金額分級直方圖（自動計算區間分佈與佔比） | A | `width_bucket(amount, 0, 10000, 5)` | 原生 `WIDTH_BUCKET` + `RATIO_TO_REPORT` |
| Q17 | 計算客單價中位數、P90、P95 與四分位距 | A | `PERCENTILE_CONT(0.95) WITHIN GROUP (...)` | `PERCENTILE_CONT` / `MEDIAN()` 原生函式 |
| Q18 | 依客戶彙總已購商品清單（去重、排序、防字串過長） | A | `STRING_AGG(DISTINCT name, ', ' ORDER BY name)` | `LISTAGG(DISTINCT name, ', ' ON OVERFLOW TRUNCATE)` |
| Q19 | 補齊「零銷售日期」的連續日營收報表 | A | `generate_series(d1, d2, '1 day') LEFT JOIN` | `CONNECT BY LEVEL <= ...` / `LATERAL` 日期表 |
| Q20 | 加權平均毛利率與異常高離群訂單標記 | A | `SUM(x*w)/NULLIF(SUM(w),0)` + `STDDEV_POP` | `STATS_MODE` / `STDDEV_POP` + `NULLIF` |

---

## 第 3 章：進階視窗函式與時間序列（Q21–Q30）

| # | 題目 | Schema | PG 19 原生武器 | Oracle 26ai 原生武器 |
|---|---|---|---|---|
| Q21 | 7 日滑動平均與累計營收（區分 `ROWS` 與 `RANGE` 跳日差異） | A/B | `RANGE BETWEEN INTERVAL '6 days' PRECEDING AND CURRENT ROW` | `RANGE BETWEEN INTERVAL '6' DAY PRECEDING AND CURRENT ROW` |
| Q22 | 月對月（MoM）與年對年（YoY）成長率（含缺月防錯） | A | `LAG()` + `generate_series` 月曆骨架 | `LAG()` + `RATIO_TO_REPORT` |
| Q23 | 稀疏感測器數值「向前填補（LOCF / Forward Fill）」 | D | 視窗分組 + `FIRST_VALUE`（或 PG 19 `IGNORE NULLS`） | 原生 `LAST_VALUE(val IGNORE NULLS) OVER (...)` |
| Q24 | 客戶復購間隔天數分布（相鄰兩筆訂單時間差） | A | `order_at - LAG(order_at) OVER w` + `WINDOW w AS (...)` | `EXTRACT(DAY FROM ...)` + `LAG()` |
| Q25 | 80/20 法則（帕累托分析）：找出貢獻前 80% 營收的商品 | A | `SUM() OVER (...) / SUM() OVER ()` | `SUM() OVER (...)` + `RATIO_TO_REPORT` |
| Q26 | 新客留存率矩陣（Cohort Retention：第 0/1/7/30 天） | A/B | `date_trunc` + `FILTER (WHERE ...)` | `TRUNC(dt, 'MM')` + 條件聚合 |
| Q27 | 轉化漏斗（瀏覽 → 加購 → 下單 → 付款，限 24 小時內完成） | D | `WINDOW` + `LEAD` / `LATERAL` 時間窗 | `MATCH_RECOGNIZE` 或 `LEAD` 時間窗 |
| Q28 | 每個客戶消費金額的「去除最高與最低後的截尾平均」 | A | `ROW_NUMBER()` 雙向排序 + `COUNT(*) OVER ()` | `ROW_NUMBER()` 雙向排序 + `COUNT(*) OVER ()` |
| Q29 | 找出「連續 3 期業績高於全公司當期平均」的業務／門市 | A | `AVG() OVER (PARTITION BY ym)` + `BOOL_AND` 視窗 | `AVG() OVER (...)` + `SUM() OVER (ROWS 2 PRECEDING)` |
| Q30 | 依時間切分使用者 Session（間隔超過 30 分鐘算新 Session） | D | `EXTRACT(EPOCH FROM ...)` + `SUM((gap > 1800)::int) OVER` | `MATCH_RECOGNIZE` / `SUM(CASE WHEN ...)` |

---

## 第 4 章：連續區間、斷點與模式比對（Q31–Q40）

| # | 題目 | Schema | PG 19 原生武器 | Oracle 26ai 原生武器 |
|---|---|---|---|---|
| Q31 | 經典 Gaps & Islands：每位使用者的「最長連續登入天數」 | B | `login_date - ROW_NUMBER()::int` 分島法 | `MATCH_RECOGNIZE` 一句收工（對照分島法） |
| Q32 | 容許「中斷 1 天補簽」的最長連續打卡天數 | B | `LAG()` 差值 `> 2` 切島 | `MATCH_RECOGNIZE`（`UP AS login_date - PREV(login_date) <= 2`） |
| Q33 | 找出訂單編號或發票號碼中的「漏號區間（Missing Ranges）」 | A | `LEAD(id) OVER` 找 `next_id - id > 1` | `MATCH_RECOGNIZE` 或 `LEAD()` |
| Q34 | 合併重疊或相鄰的時間區間（例如會員有效訂閱期合併） | B | **`range_agg(daterange)` 轉 `datemultirange` + `unnest`**（一招封神！） | `MAX(end_dt) OVER` 切島法 / `MATCH_RECOGNIZE` |
| Q35 | 找出「連續上漲至少 3 天」的股票波段起訖日與漲幅 | B | `LAG()` + 分島累計 | **`MATCH_RECOGNIZE (PATTERN (STRT UP{3,}))`** |
| Q36 | 股價「V 型反轉」偵測（連跌後連漲的谷底日期與反彈幅度） | B | 多段狀態機 CTE | **`MATCH_RECOGNIZE (PATTERN (STRT DOWN+ UP+))`** |
| Q37 | 找出 10 分鐘滑動視窗內「失敗登入 ≥ 5 次」的異常帳號 | D | `RANGE BETWEEN INTERVAL '10 min' PRECEDING` | `MATCH_RECOGNIZE` / `RANGE` 視窗 |
| Q38 | 偵測「從未下單 → 首次下單 → 超過 60 天沉睡 → 喚醒回購」軌跡 | A | 視窗狀態機 + `LEAD`/`LAG` | `MATCH_RECOGNIZE` 狀態模式 |
| Q39 | 找出「連續兩次價格調漲且累計漲幅超過 20%」的房型 | B | `LAG` + `WINDOW` | `MATCH_RECOGNIZE` |
| Q40 | 計算兩個日期集合的「純空檔時間（工作日減去休假與已預約時段）」 | B | **`datemultirange` 集合差集運算 `-`** | 區間切分掃描線法（Sweep Line） |

---

## 第 5 章：區間重疊、排程衝突與歷史快照（Q41–Q50）

| # | 題目 | Schema | PG 19 原生武器 | Oracle 26ai 原生武器 |
|---|---|---|---|---|
| Q41 | 找出所有「同一間房時間重疊」的異常訂房紀錄 | B | `stay_period && other.stay_period`（GiST 加速） | `a.check_in < b.check_out AND b.check_in < a.check_out` |
| Q42 | 從資料庫層徹底禁止雙重訂房（零競態條件） | B | **`EXCLUDE USING GIST (room_id WITH =, stay_period WITH &&)`** | 觸發器／鎖定父資源列（`FOR UPDATE`）模式 |
| Q43 | 計算某一天的「最高同時在館房間數（最大併發尖峰）」 | B | 事件掃描線（`+1` 入住 / `-1` 退房）+ `SUM() OVER` | 事件掃描線 + `SUM() OVER` |
| Q44 | 依入住期間跨越多個費率區間，精算「跨季訂房總房價」 | B | `stay_period * rate_period`（區間交集運算 `*` + `upper - lower`） | `LEAST(out, valid_to) - GREATEST(in, valid_from)` |
| Q45 | 查詢指定歷史時間點的房價快照（As-Of Query / SCD Type 2） | B | `valid_period @> target_date`（GiST 範圍包含） | `target_date >= valid_from AND target_date < valid_to` |
| Q46 | 檢查 SCD Type 2 歷史表是否存在「時間缺口或重疊」 | B | `LEAD(valid_from) OVER` + `range_agg` 驗證 | `LEAD(valid_from) OVER` 連續性驗證 |
| Q47 | 合併兩張不同時間切點的歷史表（Temporal Join / 雙時間軸對齊） | B | `a.period * b.period` 交集直接切出有效段 | `GREATEST/LEAST` 交集過濾 |
| Q48 | 尋找未來 30 天內「連續 3 晚都有空房」的候選房型 | B | `datemultirange` 差集 + `upper - lower >= 3` | 日曆展開 + `MATCH_RECOGNIZE` / 分島 |
| Q49 | 計算客服工單「純上班時間處理耗時」（排除週末與非工時） | B | `generate_series` + `tsrange` 交集加總 | `CONNECT BY` 工作日曆 + 時間截斷加總 |
| Q50 | 自動切分跨午夜班表為每日工時統計（跨日拆分） | B | `CROSS JOIN LATERAL generate_series` + `tsrange` 交集 | `CROSS APPLY` 日期展開 + `LEAST`/`GREATEST` |

---

## 第 6 章：樹狀階層、BOM 與防循環圖查詢（Q51–Q60）

| # | 題目 | Schema | PG 19 原生武器 | Oracle 26ai 原生武器 |
|---|---|---|---|---|
| Q51 | 展開完整組織樹、縮排層級與從 CEO 到該員工的路徑 | C | `WITH RECURSIVE` + `SEARCH DEPTH FIRST` | `START WITH ... CONNECT BY PRIOR` + `SYS_CONNECT_BY_PATH` |
| Q52 | 計算每位主管轄下（含間接部屬）的總人數與總薪資成本 | C | `WITH RECURSIVE` 反向匯總 | `CONNECT_BY_ROOT` 一句搞定分組匯總！ |
| Q53 | 找出組織樹中所有「沒有下屬的葉節點」與「最深層級」 | C | `NOT EXISTS` / `WITH RECURSIVE` | 原生 `CONNECT_BY_ISLEAF = 1` + `MAX(LEVEL)` |
| Q54 | 多層製造 BOM 展階：計算組裝一台成品所需的「每個底層零件總數量」 | C | `WITH RECURSIVE` 乘積路徑 + `SUM(total_qty)` | `CONNECT BY` / `WITH` 遞迴乘積彙總 |
| Q55 | 反向追溯（Where-Used）：某顆零件缺貨會影響哪些最終成品？ | C | `WITH RECURSIVE` 向上展開 + `DISTINCT` | `CONNECT BY PRIOR parent = child` + `CONNECT_BY_ISLEAF` |
| Q56 | 防死循環查詢：安全走訪含有循環參照的轉帳圖 | C | `WITH RECURSIVE ... CYCLE acct SET is_cycle USING path` | `CONNECT BY NOCYCLE` + `CONNECT_BY_ISCYCLE` |
| Q57 | 找出 3-hop 循環洗錢轉帳路徑（A → B → C → A） | C | `WITH RECURSIVE`（附 PG 19 `pggql` `GRAPH_TABLE` 彩蛋） | **Oracle 26ai 原生 `GRAPH_TABLE (MATCH (a)->(b)->(c)->(a))`** |
| Q58 | 找出兩個節點之間的「最短跳數路徑（BFS 最短路徑）」 | C | `WITH RECURSIVE` + `SEARCH BREADTH FIRST` + `LIMIT 1` | `WITH` 遞迴 + `SEARCH BREADTH FIRST` + `FETCH FIRST 1` |
| Q59 | 計算圖中每個節點的入度、出度與共同鄰居（推薦／關聯分析） | C | 自關聯 / `GROUP BY` + `ARRAY_AGG` 交集 | 自關聯 + `GRAPH_TABLE` 鄰居比對 |
| Q60 | 供應鏈斷鏈影響清單：找出所有上游受波及的下游廠商與最長交期 | C | `WITH RECURSIVE` 累計 `lead_days` + `MAX()` | `GRAPH_TABLE` / `CONNECT BY` 累計交期 |

---

## 第 7 章：JSON、陣列與半結構化資料實戰（Q61–Q70）

| # | 題目 | Schema | PG 19 原生武器 | Oracle 26ai 原生武器 |
|---|---|---|---|---|
| Q61 | 從 JSON 事件中篩選嵌套屬性並走索引加速 | D | `payload @> '{"device":"ios"}'`（GIN 索引） | `JSON_EXISTS(payload, '$?(@.device == "ios")')` |
| Q62 | 使用 JSONPath 取出巢狀陣列中「金額 > 1000」的所有明細 | D | `jsonb_path_query(payload, '$.items[*] ? (@.amt > 1000)')` | `JSON_TABLE(payload, '$.items[*]' COLUMNS ...)` |
| Q63 | 將 JSON 陣列展開為關聯資料列並保留原始順序編號 | D | `jsonb_array_elements(arr) WITH ORDINALITY` | `JSON_TABLE(... FOR ORDINALITY)` |
| Q64 | 將關聯表「一對多」直接打包成巢狀 JSON API 回應 | A | `jsonb_build_object` + `jsonb_agg` | `JSON_OBJECT` + `JSON_ARRAYAGG`（支援 `RETURNING JSON`） |
| Q65 | 局部更新 JSON 文件中的深層欄位（不覆蓋其他鍵值） | D | `jsonb_set` / `jsonb_set_lax` / `||` 合併與 `-` 刪鍵 | `JSON_TRANSFORM(payload, SET '$.a.b' = ..., REMOVE ...)` |
| Q66 | 統計 JSON 物件中所有動態 Key 的出現頻率（Schema Discovery） | D | `jsonb_each(payload)` + `GROUP BY key` | `JSON_DATAGUIDE` / `JSON_TABLE` 動態剖析 |
| Q67 | 標籤陣列查詢：包含全部指定標籤 vs 包含任一標籤 | D | `tags @> ARRAY['pg','sql']` vs `tags && ARRAY[...]`（GIN） | `JSON_EXISTS` / `JSON_TABLE` 集合比對 |
| Q68 | 將逗號分隔字串拆列、去空白、去重再按字母重組 | D | `regexp_split_to_table` + `STRING_AGG(DISTINCT ...)` | `JSON_TABLE` / `REGEXP_SUBSTR` + `LISTAGG(DISTINCT ...)` |
| Q69 | 兩份 JSON 設定檔比對：找出新增、刪除與變更值的欄位 | D | `FULL OUTER JOIN` 搭配 `jsonb_each` | `FULL OUTER JOIN` 搭配 `JSON_TABLE` |
| Q70 | 批次展開感測器陣列並直接計算每顆裝置的 P95 與異常點 | D | `unnest(readings) WITH ORDINALITY` + `PERCENTILE_CONT` | `JSON_TABLE` 展開 + `PERCENTILE_CONT` |

---

## 第 8 章：資料異動與原子操作（Q71–Q80）

| # | 題目 | Schema | PG 19 原生武器 | Oracle 26ai 原生武器 |
|---|---|---|---|---|
| Q71 | 冪等 Upsert：存在則更新金額並累加次數，否則新增 | A | `INSERT ... ON CONFLICT (sku) DO UPDATE SET ...` | `MERGE INTO ... WHEN MATCHED THEN UPDATE ...` |
| Q72 | 寫入後單趟取回系統生成的 ID、時間戳與更新後庫存 | A | `INSERT/UPDATE ... RETURNING *` | `INSERT/UPDATE ... RETURNING ... INTO`（23ai/26ai 支援 `OLD`/`NEW`） |
| Q73 | 批次原子搬移：把過期訂單從主表刪除並同步歸檔到歷史表 | A | **資料修改 CTE：`WITH moved AS (DELETE ... RETURNING *) INSERT INTO archive SELECT * FROM moved`** | 交易內 `INSERT ... SELECT` + `DELETE`（含一致快照） |
| Q74 | 條件扣減庫存：確保庫存絕不扣成負數並回報成功與否 | A | `UPDATE products SET stock_qty = stock_qty - $1 WHERE id = $2 AND stock_qty >= $1 RETURNING stock_qty` | `UPDATE ... WHERE stock_qty >= :qty RETURNING stock_qty INTO ...` |
| Q75 | 跨表關聯更新（依彙總結果批次更新客戶等級） | A | `UPDATE customers c SET tier = s.tier FROM (...) s WHERE c.id = s.id` | `MERGE INTO customers c USING (...) s ON (...)` / 26ai `UPDATE ... FROM` |
| Q76 | 跨表關聯刪除（安全刪除孤兒明細或過期草稿） | A | `DELETE FROM order_items oi USING orders o WHERE ...` | `DELETE FROM ... WHERE EXISTS (...)` |
| Q77 | 批次同步對帳表（新增、更新、並標記來源已消失的資料為停用） | A | `MERGE INTO`（PG 15+ 原生，PG 17/19 支援 `RETURNING merge_action()`） | `MERGE INTO` + `DELETE WHERE` |
| Q78 | 安全清除歷史資料表中的重複紀錄（只保留每組最新一筆） | A | `DELETE FROM t USING (SELECT ctid, ROW_NUMBER() ...) d` | `DELETE FROM t WHERE ROWID NOT IN (SELECT MAX(ROWID) ...)` |
| Q79 | 原子發放限量優惠券（一人一張，避免超發） | A | `UPDATE ... WHERE id = (SELECT id ... FOR UPDATE SKIP LOCKED LIMIT 1) RETURNING *` | `FOR UPDATE SKIP LOCKED` + `UPDATE ... RETURNING` |
| Q80 | 單句 SQL 完成「建單 + 寫入明細 + 扣庫存」的交易結構比較 | A | 多段可寫入 CTE（單一語句原子執行） | 顯式 `BEGIN ... COMMIT` 交易區塊 / `RETURNING` |

---

## 第 9 章：高併發、鎖定與效能防坑（Q81–Q90）

| # | 題目 | Schema | PG 19 原生武器 | Oracle 26ai 原生武器 |
|---|---|---|---|---|
| Q81 | 用資料庫做高併發工作佇列（多 Worker 不互鎖、不重複搶單） | B | `SELECT ... FOR UPDATE SKIP LOCKED LIMIT 5` | `SELECT ... FOR UPDATE SKIP LOCKED FETCH FIRST 5 ROWS ONLY` |
| Q82 | 樂觀鎖（Version 欄位）vs 悲觀鎖（`FOR UPDATE NOWAIT`）實測 | A | `FOR UPDATE NOWAIT`（立刻拋錯不乾等） | `FOR UPDATE NOWAIT` / `WAIT 3` |
| Q83 | Keyset（Seek）分頁取代 `OFFSET` 深分頁懸崖（含複合排序鍵） | A | Row Value Comparison：`(order_at, order_id) < ($1, $2)` | `(order_at, order_id) < (:ts, :id)`（或展開複合條件） |
| Q84 | 避免索引失效：對欄位套函式（`EXTRACT(YEAR FROM dt)`）改寫為區間查詢 | A | SARGable 區間改寫 + 函式索引對照 | SARGable 區間改寫 + Function-Based Index |
| Q85 | 隱性型別轉換陷阱（字串欄塞數字、數字欄比字串）與 `EXPLAIN` 抓漏 | A | `EXPLAIN (ANALYZE, BUFFERS)` 檢查 `::text` 轉型 | `DBMS_XPLAN` 檢查 `INTERNAL_FUNCTION` / `TO_NUMBER` |
| Q86 | 用單一 `JOIN` / 批次查詢根治應用層 N+1 查詢風暴 | A | `WHERE id = ANY($1::bigint[])` + `JOIN` | `TABLE(sys.odcinumberlist(...))` / `JOIN` |
| Q87 | 部分索引（Partial Index）與覆蓋索引（`INCLUDE`）實測 | A | `CREATE INDEX ... INCLUDE (...) WHERE status = 'pending'` | Function-Based Partial Index（`CASE WHEN`）+ 複合索引 |
| Q88 | `OR` 條件導致無法走索引？改寫為 `UNION ALL` 讓查詢快 10 倍 | A | `UNION ALL` + `LNNVL`/排重條件（附 `EXPLAIN` 對照） | `UNION ALL` + 原生 `LNNVL()` 防重覆！ |
| Q89 | 巨表估算筆數取代無條件 `SELECT COUNT(*)` 全表掃描 | A | `pg_class.reltuples` / `pg_stat_user_tables` | `USER_TABLES.NUM_ROWS` / 條件計數策略 |
| Q90 | 偵測並安全中止死鎖／長阻塞（查詢鎖定等待鏈） | A | `pg_locks` + `pg_blocking_pids()` | `V$SESSION`（`BLOCKING_SESSION`）+ `V$LOCK` |

---

## 第 10 章：綜合實戰魔王題（Q91–Q100）

| # | 題目 | Schema | 核心跨章技術組合 |
|---|---|---|---|
| Q91 | **金融三方對帳引擎**：找出帳本 vs 金流商的「缺單、多單、金額差」與差額彙總 | A | `FULL OUTER JOIN` + `IS DISTINCT FROM` + `COALESCE` |
| Q92 | **電商促銷規則最佳折扣計算**：多條滿額／疊加／互斥規則自動算出最優折抵 | A | `LATERAL` / `CROSS APPLY` + 優先級篩選 + 條件聚合 |
| Q93 | **先進先出（FIFO）庫存成本核銷**：依批次入庫成本精算每筆出貨毛利 | A | 累計數量視窗 `SUM() OVER` + 區間交集（`LEAST`/`GREATEST`） |
| Q94 | **動態黑名單／反洗錢警報**：同一帳戶 1 小時內轉出給 ≥ 3 個高風險帳戶且總額破門檻 | C | `RANGE` 時間視窗 + `DISTINCT` 彙總 / `MATCH_RECOGNIZE` |
| Q95 | **台灣供應鏈斷鏈風險評分**：從單一停工供應商追蹤所有受影響品項、替補路徑與延遲天數 | C | `WITH RECURSIVE` / `GRAPH_TABLE` + 路徑成本彙總 |
| Q96 | **訂房動態定價＋連住優惠＋空房檢查一條龍** | B | `daterange`/`multirange` + SCD 費率交集 + `EXCLUDE` |
| Q97 | **JSON 行為日誌 × 關聯訂單混合歸因（Last-Touch Attribution）** | A+D | `JSONB`/`JSON_TABLE` + `LATERAL` 最近一次點擊歸因 |
| Q98 | **全文檢索與模糊拼字容錯搜尋（支援權重排序與高亮）** | D | PG `tsvector`/`ts_rank` + `pg_trgm` vs Oracle Text / `UTL_MATCH` |
| Q99 | **慢查詢重寫實戰**：把 5 層關聯子查詢改寫成單趟視窗＋CTE，對比實機耗時與 Buffers | A | `EXPLAIN (ANALYZE, BUFFERS)` 實機改寫前後對照 |
| Q100 | **終極綜合儀表板查詢**：單一 SQL 同時輸出本期、上期、YoY、Top 3 商品（JSON 嵌入）與異常警示 | A+D | CTE 管線 + `FILTER` + `LATERAL` + `jsonb_agg`/`JSON_ARRAYAGG` |
