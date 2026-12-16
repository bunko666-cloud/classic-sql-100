# 《經典 SQL 一百題》T-SQL（Babelfish）版逐題對照結果

判定：✅ 相同（語句原樣可跑）｜🔁 改寫後結果相同｜⚠️ 有差異｜❌ 整題無法移植（本次 0 題）。「PG 專屬子題」＝EXPLAIN 計畫、pg_trgm、tsvector、multirange、TABLESAMPLE、EXCLUDE 等 T-SQL 無對應之子項，標為 pg-only，不算失敗。標籤（如 Q01-plan-pg）對應 chapters/chNN_tsql.sql 中的 echo '### 標籤'；機器判定見 outputs/tsql/parity/chNN.compare.json。

## 逐題結果（100 題）

### 第 1 章 去重、取最新一筆與 Top-N（Q1–Q10）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q1 | 每位客戶的「最新一筆訂單」（含同秒平手決定規則） | 🔁 改寫後結果相同 | 相關子查詢取 MAX(order_at)；同秒平手會冒出 2 列 ｜PG 專屬子題：Q01-plan-pg |
| Q2 | 每個商品分類的「最高價與最低價商品名稱」（單次掃描） | 🔁 改寫後結果相同 | array_agg(...)[1] -> ROW_NUMBER 標記最高/最低列再條件聚合 |
| Q3 | 每個分類銷售額 Top 3 商品（含並列處理差異） | 🔁 改寫後結果相同 | LATERAL + FETCH FIRST 3 ROWS WITH TIES -> RANK() <= 3（並列第 3 名一併帶出） ｜原生寫法不支援：Q03-apply-ties |
| Q4 | 找出最近 30 天有下單、且取得其最後 2 筆訂單明細 | 🔁 改寫後結果相同 | LATERAL + LIMIT 2 -> CROSS APPLY + TOP 2；日期算術改 DATEADD，且以 +08:00 的 datetimeoffset 比較（DATE 轉 datetimeoffset 預設 +00:00，與 PG 的 session 時區 Asia/Taipei 不同） |
| Q5 | 不重複 Email 清單與重複帳號合併清單（找出誰重複註冊） | 🔁 改寫後結果相同 | 預設定序大小寫不分：COUNT(DISTINCT email) 需 COLLATE Latin1_General_BIN2 才能像 PG（C 定序）區分 AMY.CHEN 與 amy.chen |
| Q6 | 每個城市的客戶隨機抽樣 2 人（不重覆、可控制穩定性） | 🔁 改寫後結果相同 | md5() -> SUBSTRING(sys.fn_varbintohexstr(HASHBYTES('MD5', ...)),3,32)（Babelfish 的 CONVERT(varchar, varbinary, 2) 會忽略 style、回傳原始位元組，不是十六進位字串）；NULL 排序：T-SQL 預設 NULL 最小，改以 C… ｜PG 專屬子題：Q06-tablesample-pg |
| Q7 | 排除特定條件清單（反連接 Anti-Join 避開 `NOT IN` NULL 陷阱） | ✅ 相同（語句原樣可跑） | NOT IN 遇 NULL 陷阱，兩邊皆回 0 ｜PG 專屬子題：Q07-plan-pg |
| Q8 | 兩張表「差集與對稱差集」（核對新舊訂單快照差異） | 🔁 改寫後結果相同 | EXCEPT 視 NULL = NULL ｜原生寫法不支援：Q08-isdistinct |
| Q9 | 依自訂業務優先順序排序（VIP > 一般 > 停權，NULL 置底） | 🔁 改寫後結果相同 | array_position(ARRAY[...], tier) NULLS LAST -> CASE 排序鍵（不在清單與 NULL 都排最後） |
| Q10 | 查詢「恰好買過 A 與 B 兩種商品、沒買過 C」的客戶 | 🔁 改寫後結果相同 | array_agg(DISTINCT ... ORDER BY) / bool_or -> 先 DISTINCT 的 CTE + STRING_AGG + MAX(CASE) 條件聚合 ｜PG 專屬子題：Q10-array-pg |

### 第 2 章 條件聚合、樞紐與多維報表（Q11–Q20）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q11 | 單次掃描統計各狀態訂單筆數、金額與平均客單價 | 🔁 改寫後結果相同 | COUNT(*) FILTER (WHERE ...) -> SUM(CASE WHEN ... THEN 1 ELSE 0 END) / 聚合內 CASE |
| Q12 | 月度銷售交叉表（行轉列：1～12 月固定欄位） | 🔁 改寫後結果相同 | FILTER -> SUM(CASE ...)；EXTRACT(MONTH FROM x) -> MONTH(x) |
| Q13 | 寬表轉長表（列轉行：將季度或指標欄位正規化） | 🔁 改寫後結果相同 | CROSS JOIN LATERAL (VALUES ...) -> CROSS APPLY (VALUES ...) |
| Q14 | 部門 × 類別的階層小計與總計（區分真實 NULL 與小計 NULL） | 🔁 改寫後結果相同 | GROUPING(a, b) 多參數：Babelfish 連 GROUPING_ID() 也不支援 -> GROUPING(a)*2 + GROUPING(b)；NULLS LAST -> CASE 排序鍵；USING -> ON ｜原生寫法不支援：Q14-groupingid |
| Q15 | 多維交叉報表：同時產出城市小計、等級小計與總計 | 🔁 改寫後結果相同 | FILTER -> CASE；GROUPING(city, tier) -> (GROUPING(city) * 2 + GROUPING(tier)) |
| Q16 | 金額分級直方圖（自動計算區間分佈與佔比） | 🔁 改寫後結果相同 | width_bucket 在 T-SQL 不存在 -> CROSS APPLY + CASE 自算桶號（<0 為 0，>=10000 為溢位桶 6） |
| Q17 | 計算客單價中位數、P90、P95 與四分位距 | 🔁 改寫後結果相同 | PERCENTILE_CONT/DISC ... WITHIN GROUP 當聚合在 T-SQL 只能當視窗函式（Babelfish 連視窗版都不支援，見 Q17-native）-> 以 ROW_NUMBER + 線性內插手算 ｜原生寫法不支援：Q17-native |
| Q18 | 依客戶彙總已購商品清單（去重、排序、防字串過長） | 🔁 改寫後結果相同 | STRING_AGG(DISTINCT ... ORDER BY) -> 先 DISTINCT 的 CTE，再 STRING_AGG ... WITHIN GROUP (ORDER BY) |
| Q19 | 補齊「零銷售日期」的連續日營收報表 | 🔁 改寫後結果相同 | generate_series(date, date, interval) -> 遞迴 CTE（WHERE d < 終點 作為深度保護）；to_char -> CONVERT(...,23) ｜原生寫法不支援：Q19-generate-series |
| Q20 | 加權平均毛利率與異常高離群訂單標記 | 🔁 改寫後結果相同 | ROLLUP + mode() WITHIN GROUP -> T-SQL 無 mode()：先數各 qty 次數，取次數最大、平手取最小 qty；NULLS LAST -> CASE |

### 第 3 章 視窗函式與時間序列（Q21–Q30）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q21 | 7 日滑動平均與累計營收（區分 `ROWS` 與 `RANGE` 跳日差異） | 🔁 改寫後結果相同 | 另：SUM() 回傳 numeric(38,8)，再 /7 會 Arithmetic overflow（SQL Server 會自動降 scale）-> 先 CAST 成 decimal(18,2)。RANGE BETWEEN INTERVAL '6 days' PRECEDING 在 T-SQL 不存在（SQL Server 也只允許 … |
| Q22 | 月對月（MoM）與年對年（YoY）成長率（含缺月防錯） | 🔁 改寫後結果相同 | generate_series -> 遞迴 CTE（以 < 終點為深度保護）；date_trunc('month') -> DATEFROMPARTS；具名 WINDOW -> 每個 OVER 重寫 |
| Q23 | 稀疏感測器數值「向前填補（LOCF / Forward Fill）」 | 🔁 改寫後結果相同 | CONVERT(varchar, datetimeoffset, 108) 在 Babelfish 會忽略 style（回傳整串日期時間），改先 CAST 成 time。readings[1] 陣列下標 -> JSON_VALUE(readings,'$[0]')（Babelfish 的 JSON null 會回字串 'null'，需 N… ｜原生寫法不支援：Q23-ignore-nulls |
| Q24 | 客戶復購間隔天數分布（相鄰兩筆訂單時間差） | 🔁 改寫後結果相同 | DATE - DATE -> DATEDIFF(DAY, 前, 後)；具名 WINDOW -> 內嵌 |
| Q25 | 80/20 法則（帕累托分析）：找出貢獻前 80% 營收的商品 | 🔁 改寫後結果相同 | USING -> ON；SELECT * 在 CTE 內照用 |
| Q26 | 新客留存率矩陣（Cohort Retention：第 0/1/7/30 天） | 🔁 改寫後結果相同 | COUNT(DISTINCT x) FILTER (WHERE ...) -> COUNT(DISTINCT CASE WHEN ... THEN x END)；DATE + int -> DATEADD |
| Q27 | 轉化漏斗（瀏覽 → 加購 → 下單 → 付款，限 24 小時內完成） | 🔁 改寫後結果相同 | LEFT JOIN LATERAL ... ON TRUE -> OUTER APPLY；+ INTERVAL '24 hours' -> DATEADD(HOUR, 24, ...) |
| Q28 | 每個客戶消費金額的「去除最高與最低後的截尾平均」 | 🔁 改寫後結果相同 | AVG(...) FILTER (WHERE ...) -> AVG(CASE WHEN ... THEN ... END) |
| Q29 | 找出「連續 3 期業績高於全公司當期平均」的業務／門市 | 🔁 改寫後結果相同 | generate_series -> 遞迴 CTE；boolean 欄位 -> 0/1；bool_and -> MIN(0/1)；INTERVAL -> DATEADD；具名 WINDOW -> 內嵌 |
| Q30 | 依時間切分使用者 Session（間隔超過 30 分鐘算新 Session） | 🔁 改寫後結果相同 | EXTRACT(EPOCH FROM a - b) -> DATEDIFF(SECOND, b, a)；to_char -> CONVERT(...,120) 取子字串 |

### 第 4 章 區間、重疊與時間有效性（Q31–Q40）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q31 | 經典 Gaps & Islands：每位使用者的「最長連續登入天數」 | 🔁 改寫後結果相同 | DATE - ROW_NUMBER()::int -> DATEADD(DAY, -ROW_NUMBER() OVER (...), 日期) |
| Q32 | 容許「中斷 1 天補簽」的最長連續打卡天數 | 🔁 改寫後結果相同 | DATE - DATE -> DATEDIFF；DISTINCT ON -> ROW_NUMBER |
| Q33 | 找出訂單編號或發票號碼中的「漏號區間（Missing Ranges）」 | 🔁 改寫後結果相同 | LEAD 找缺口，語法相同；Q33-list-pg 的遞迴 CTE 內含聚合子查詢，真 SQL Server 回 467，改寫版見 chapters/ch04_q33_sqlserver.sql（Babelfish 6.1.0 已補驗，結果相同（2026-12-16）） |
| Q34 | 合併重疊或相鄰的時間區間（例如會員有效訂閱期合併） | 🔁 改寫後結果相同 | range_agg(daterange) 無對應 -> 以「前面最大 check_out」判斷是否與前段重疊/相鄰，累計旗標分島後取 MIN/MAX（半開區間：check_in = 前段 check_out 視為相鄰合併） ｜PG 專屬子題：Q34-multirange-pg |
| Q35 | 找出「連續上漲至少 3 天」的股票波段起訖日與漲幅 | 🔁 改寫後結果相同 | 僅 schema 前綴與 to_char -> CONVERT；其餘（LAG、SUM OVER、HAVING）相同 |
| Q36 | 股價「V 型反轉」偵測（連跌後連漲的谷底日期與反彈幅度） | 🔁 改寫後結果相同 | IS NOT DISTINCT FROM -> (a = b OR (a IS NULL AND b IS NULL))；array_agg(...ORDER BY ... DESC)[1] -> ROW_NUMBER 標記該段最後一列；具名 WINDOW -> 內嵌 |
| Q37 | 找出 10 分鐘滑動視窗內「失敗登入 ≥ 5 次」的異常帳號 | 🔁 改寫後結果相同 | RANGE BETWEEN INTERVAL '10 minutes' PRECEDING（T-SQL 視窗 RANGE 不支援數值/時間偏移）-> 相關子查詢計數 |
| Q38 | 偵測「從未下單 → 首次下單 → 超過 60 天沉睡 → 喚醒回購」軌跡 | 🔁 改寫後結果相同 | ::date -> CAST；日期相減 -> DATEDIFF；USING -> ON |
| Q39 | 找出「連續兩次價格調漲且累計漲幅超過 20%」的房型 | 🔁 改寫後結果相同 | 具名 WINDOW -> 內嵌 OVER；USING -> ON；LAG(decimal) 回傳 numeric(38,8)，後續 / 運算 Arithmetic overflow -> 先 CAST 回 decimal(10,2) |
| Q40 | 計算兩個日期集合的「純空檔時間（工作日減去休假與已預約時段）」 | 🔁 改寫後結果相同 | datemultirange 集合差無對應 -> 7 月逐日日曆（遞迴 CTE）排除被占用日，再以「日期 - ROW_NUMBER」分島，free_to = 最後空檔日 + 1 |

### 第 5 章 缺口、島嶼與連續性（Q41–Q50）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q41 | 找出所有「同一間房時間重疊」的異常訂房紀錄 | 🔁 改寫後結果相同 | a.stay_period && b.stay_period -> a.check_in < b.check_out AND b.check_in < a.check_out；交集 * -> 取較晚的入住與較早的退房（CASE） |
| Q42 | 從資料庫層徹底禁止雙重訂房（零競態條件） | ✅ 相同（語句原樣可跑） | 還原後核對：Seed 仍為 15 筆、CONFIRMED 重疊組數為 0（Babelfish 版因無約束，此為純查詢核對） ｜原生寫法不支援：Q42-exclude-attempt ｜PG 專屬子題：Q42-constraint-pg、Q42-demo-pg |
| Q43 | 計算某一天的「最高同時在館房間數（最大併發尖峰）」 | 🔁 改寫後結果相同 | 僅 schema 前綴與 to_char -> CONVERT；掃描線邏輯相同 |
| Q44 | 依入住期間跨越多個費率區間，精算「跨季訂房總房價」 | 🔁 改寫後結果相同 | stay_period * daterange(valid_from, valid_to)（valid_to NULL = 無上限）-> 兩欄位比較 + CASE 取交集 |
| Q45 | 查詢指定歷史時間點的房價快照（As-Of Query / SCD Type 2） | 🔁 改寫後結果相同 | FILTER + @> -> MAX(CASE WHEN valid_from <= d AND (valid_to IS NULL OR d < valid_to) ...) |
| Q46 | 檢查 SCD Type 2 歷史表是否存在「時間缺口或重疊」 | 🔁 改寫後結果相同 | 日期相減 -> DATEDIFF ｜PG 專屬子題：Q46-rangeagg-pg |
| Q47 | 合併兩張不同時間切點的歷史表（Temporal Join / 雙時間軸對齊） | 🔁 改寫後結果相同 | 兩條費率軸交集：a.p && b.p 與 a.p * b.p -> 比較 + CASE（上界 NULL = 無上限，取另一邊） |
| Q48 | 尋找未來 30 天內「連續 3 晚都有空房」的候選房型 | 🔁 改寫後結果相同 | datemultirange 差集 -> 7/1~7/30 逐日日曆排除被占用日，再分島取 >= 3 晚（free_to 為最後空檔日 + 1） |
| Q49 | 計算客服工單「純上班時間處理耗時」（排除週末與非工時） | 🔁 改寫後結果相同 | tsrange 交集 + generate_series(逐日) + ISODOW -> 數字表（0~9 天，深度保護）+ 以 1900-01-01（週一）為基準的 DATEDIFF % 7 判斷週一至週五 + CASE 取交集；Dy -> LEFT(DATENAME(WEEKDAY),3) |
| Q50 | 自動切分跨午夜班表為每日工時統計（跨日拆分） | 🔁 改寫後結果相同 | LATERAL generate_series 逐日展開 + tsrange 交集 -> 數字表 + CASE 取交集，保留交集非空者 |

### 第 6 章 階層、圖與遞迴（Q51–Q60）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q51 | 展開完整組織樹、縮排層級與從 CEO 到該員工的路徑 | 🔁 改寫後結果相同 | WITH RECURSIVE ... SEARCH DEPTH FIRST BY 無對應 -> 遞迴時累積零補位的 sort key，最後 ORDER BY sort_key；repeat -> REPLICATE |
| Q52 | 計算每位主管轄下（含間接部屬）的總人數與總薪資成本 | 🔁 改寫後結果相同 | 去掉 RECURSIVE 關鍵字、加深度保護 |
| Q53 | 找出組織樹中所有「沒有下屬的葉節點」與「最深層級」 | 🔁 改寫後結果相同 | 去掉 RECURSIVE、加深度保護（lvl < 20） |
| Q54 | 多層製造 BOM 展階：計算組裝一台成品所需的「每個底層零件總數量」 | 🔁 改寫後結果相同 | ::numeric -> CAST(... AS decimal(18,4))（T-SQL 同樣要求錨點與遞迴項型別一致）；加深度保護 |
| Q55 | 反向追溯（Where-Used）：某顆零件缺貨會影響哪些最終成品？ | 🔁 改寫後結果相同 | 去掉 RECURSIVE、加深度保護 |
| Q56 | 防死循環查詢：安全走訪含有循環參照的轉帳圖 | 🔁 改寫後結果相同 | CYCLE ... SET is_cycle USING path 無對應 -> 手工維護 path 字串；重訪即標記 is_cycle 並不再往下展開 |
| Q57 | 找出 3-hop 循環洗錢轉帳路徑（A → B → C → A） | 🔁 改寫後結果相同 | 固定 3 跳的環不需遞迴 -> 三次自連接（DISTINCT 邊）；a 取最小帳號去旋轉重複 ｜PG 專屬子題：Q57-pggql-pg |
| Q58 | 找出兩個節點之間的「最短跳數路徑（BFS 最短路徑）」 | 🔁 改寫後結果相同 | SEARCH BREADTH FIRST + LIMIT 1 -> 遞迴累積 path 字串、hops < 6 保護，最後 ORDER BY hops, route + TOP 1；array_to_string -> 直接拼 '->'；<> ALL (path) -> CHARINDEX = 0（帳號皆 3 碼，無歧義） |
| Q59 | 計算圖中每個節點的入度、出度與共同鄰居（推薦／關聯分析） | ✅ 相同（語句原樣可跑） | 相關純量子查詢，語法相同 |
| Q60 | 供應鏈斷鏈影響清單：找出所有上游受波及的下游廠商與最長交期 | 🔁 改寫後結果相同 | TRUE -> 1；去掉 RECURSIVE、加深度保護；string_agg(DISTINCT ... ORDER BY) -> 先 DISTINCT 再 STRING_AGG WITHIN GROUP |

### 第 7 章 JSON、半結構化與文字（Q61–Q70）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q61 | 從 JSON 事件中篩選嵌套屬性並走索引加速 | 🔁 改寫後結果相同 | payload @> '{"device":{"os":"iOS"}}' -> JSON_VALUE(payload, '$.device.os') = 'iOS'；#>> -> JSON_VALUE（無 GIN 索引可用） ｜PG 專屬子題：Q61-plan-pg |
| Q62 | 使用 JSONPath 取出巢狀陣列中「金額 > 1000」的所有明細 | 🔁 改寫後結果相同 | jsonb_path_query 的 JSONPath 篩選 ? (@.price > 1000) -> OPENJSON(..., '$.items') WITH (...) + WHERE（T-SQL 路徑不支援篩選語法） |
| Q63 | 將 JSON 陣列展開為關聯資料列並保留原始順序編號 | 🔁 改寫後結果相同 | jsonb_array_elements WITH ORDINALITY -> OPENJSON（預設綱要的 [key] 為 0 起算索引，+1 對齊） |
| Q64 | 將關聯表「一對多」直接打包成巢狀 JSON API 回應 | 🔁 改寫後結果相同 | jsonb_build_object / jsonb_agg -> 巢狀 FOR JSON PATH；空陣列用 ISNULL(..., '[]') 再以 JSON_QUERY 包住避免被當字串跳脫 ｜原生寫法不支援：Q64-json-object |
| Q65 | 局部更新 JSON 文件中的深層欄位（不覆蓋其他鍵值） | ⚠️ 有差異 | jsonb_set 兩層 + '- tags' -> 巢狀 JSON_MODIFY；? 'tags'（鍵存在）-> JSON_QUERY/JSON_VALUE 非 NULL |
| Q66 | 統計 JSON 物件中所有動態 Key 的出現頻率（Schema Discovery） | 🔁 改寫後結果相同 | jsonb_each / jsonb_typeof -> OPENJSON 預設綱要的 type 碼 (0 null,1 string,2 number,3 boolean,4 array,5 object) 轉成型別名；string_agg(DISTINCT) -> 先 DISTINCT 再 STRING_AGG |
| Q67 | 標籤陣列查詢：包含全部指定標籤 vs 包含任一標籤 | 🔁 改寫後結果相同 | tags @> ARRAY[...] / && / cardinality -> 對 OPENJSON(tags) 計數；布林欄位 -> CAST(CASE ... AS bit) ｜PG 專屬子題：Q67-plan-pg |
| Q68 | 將逗號分隔字串拆列、去空白、去重再按字母重組 | 🔁 改寫後結果相同 | regexp_split_to_table -> STRING_SPLIT；btrim -> LTRIM(RTRIM())；string_agg(DISTINCT) -> 先 DISTINCT |
| Q69 | 兩份 JSON 設定檔比對：找出新增、刪除與變更值的欄位 | 🔁 改寫後結果相同 | jsonb_each 兩份設定 FULL JOIN -> OPENJSON；IS DISTINCT FROM -> 鍵缺一邊或值不同；value::text -> OPENJSON 的 value（字串無引號，物件為原文） |
| Q70 | 批次展開感測器陣列並直接計算每顆裝置的 P95 與異常點 | 🔁 改寫後結果相同 | unnest(readings) WITH ORDINALITY -> OPENJSON（[key]+1 為欄位序）；percentile_cont(0.95) WITHIN GROUP -> 手算線性內插；FILTER -> SUM(CASE) |

### 第 8 章 資料異動與原子操作（Q71–Q80）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q71 | 冪等 Upsert：存在則更新金額並累加次數，否則新增 | 🔁 改寫後結果相同 | MERGE / INSERT ... ON CONFLICT -> UPDATE（只改有變的列）+ INSERT ... WHERE NOT EXISTS；用 @@ROWCOUNT 回報第一次與第二次的筆數（冪等：第二次 0 / 0） |
| Q72 | 寫入後單趟取回系統生成的 ID、時間戳與更新後庫存 | 🔁 改寫後結果相同 | UPDATE ... RETURNING old/new -> OUTPUT inserted.（UPDATE 的 OUTPUT deleted.col 在 Babelfish 會失敗，見 Q72-output-deleted，故只取 new 值）；now() -> SYSDATETIMEOFFSET()（批次以 select 起頭才能看… ｜原生寫法不支援：Q72-output-deleted |
| Q73 | 批次原子搬移：把過期訂單從主表刪除並同步歸檔到歷史表 | 🔁 改寫後結果相同 | 可寫入的 CTE 鏈（DELETE ... RETURNING 餵 INSERT）在 T-SQL 不存在 -> 暫存表 + DELETE ... OUTPUT deleted.* INTO #archive（先子表後父表） |
| Q74 | 條件扣減庫存：確保庫存絕不扣成負數並回報成功與否 | 🔁 改寫後結果相同 | 條件式扣庫存：OUTPUT inserted.* 取代 RETURNING；扣 30 條件不成立 0 列，扣 15 成功 |
| Q75 | 跨表關聯更新（依彙總結果批次更新客戶等級） | 🔁 改寫後結果相同 | UPDATE ... FROM (子查詢) + RETURNING old/new：T-SQL 的 UPDATE ... FROM ... OUTPUT inserted.* 在 Babelfish 會失敗（見 Q75-update-from-output），故此處不帶 OUTPUT；IS DISTINCT FROM -> (a IS N… ｜原生寫法不支援：Q75-update-from-output |
| Q76 | 跨表關聯刪除（安全刪除孤兒明細或過期草稿） | 🔁 改寫後結果相同 | DELETE ... USING ... RETURNING -> DELETE oi OUTPUT deleted.* FROM ... JOIN |
| Q77 | 批次同步對帳表（新增、更新、並標記來源已消失的資料為停用） | 🔁 改寫後結果相同 | MERGE（含 WHEN NOT MATCHED BY SOURCE）在 Babelfish 完全不支援 ｜原生寫法不支援：Q77-merge-pg |
| Q78 | 安全清除歷史資料表中的重複紀錄（只保留每組最新一筆） | 🔁 改寫後結果相同 | 無主鍵暫存表 + 完全重複的列：PG 用 ctid 區分；T-SQL 沒有 ctid，需先有可區分的欄位 -> 這裡給暫存表一個 IDENTITY rid ｜原生寫法不支援：Q78-cte-delete |
| Q79 | 原子發放限量優惠券（一人一張，避免超發） | 🔁 改寫後結果相同 | FOR UPDATE SKIP LOCKED -> WITH (UPDLOCK, READPAST)；唯一索引需加 WHERE claimed_by IS NOT NULL（T-SQL 唯一索引只允許一個 NULL，PG 的 NULL 不互相衝突）；PREPARE/EXECUTE -> 以變數 @u 重複同一語句 |
| Q80 | 單句 SQL 完成「建單 + 寫入明細 + 扣庫存」的交易結構比較 | 🔁 改寫後結果相同 | 單一語句的可寫入 CTE 鏈 -> 交易內四步 + @@ROWCOUNT 判斷「購物車全部扣得到才建單」+ SCOPE_IDENTITY() |

### 第 9 章 併發、鎖定與效能防坑（Q81–Q90）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q81 | 用資料庫做高併發工作佇列（多 Worker 不互鎖、不重複搶單） | 🔁 改寫後結果相同 | LIMIT -> TOP；to_char(..,'MM-DD HH24:MI') -> CONVERT(120) 取子字串 |
| Q82 | 樂觀鎖（Version 欄位）vs 悲觀鎖（`FOR UPDATE NOWAIT`）實測 | 🔁 改寫後結果相同 | 暫存表 + UPDATE ... OUTPUT（含常值欄位）取代 RETURNING；0 列的第二次 UPDATE 不輸出列 |
| Q83 | Keyset（Seek）分頁取代 `OFFSET` 深分頁懸崖（含複合排序鍵） | 🔁 改寫後結果相同 | Keyset：LIMIT -> TOP；to_char -> CONVERT(120) 前 16 碼 ｜PG 專屬子題：Q83-plan-pg |
| Q84 | 避免索引失效：對欄位套函式（`EXTRACT(YEAR FROM dt)`）改寫為區間查… | ⚠️ 有差異 | EXTRACT -> YEAR()/MONTH()；半開區間用 +08:00 datetimeoffset 常值 ｜PG 專屬子題：Q84-plan-pg |
| Q85 | 隱性型別轉換陷阱（字串欄塞數字、數字欄比字串）與 `EXPLAIN` 抓漏 | ⚠️ 有差異 | 文字欄位比數字：PG 回 42883（不做隱性轉型）；T-SQL 會把 sku 轉 int（資料型別優先序），Babelfish 於執行期報轉型錯誤——同樣是錯誤，但錯誤碼與訊息不同 ｜PG 專屬子題：Q85-plan-pg |
| Q86 | 用單一 `JOIN` / 批次查詢根治應用層 N+1 查詢風暴 | 🔁 改寫後結果相同 | PREPARE/EXECUTE + bigint[] 參數 -> 字串參數 + STRING_SPLIT（TVP 無法由 usql 綁定）；PG 端 usql 對 EXECUTE 不顯示列，另以 PG 18.4 等價寫法比對；Babelfish 的 filtered index + INCLUDE 見 Q87-showplan ｜PG 專屬子題：Q87-plan-pg、Q87-indexed-rows |
| Q88 | `OR` 條件導致無法走索引？改寫為 `UNION ALL` 讓查詢快 10 倍 | 🔁 改寫後結果相同 | IS DISTINCT FROM 不支援 -> (customer_id IS NULL OR customer_id <> 1) ｜PG 專屬子題：Q88-plan-pg |
| Q89 | 巨表估算筆數取代無條件 `SELECT COUNT(*)` 全表掃描 | 🔁 改寫後結果相同 | ANALYZE + pg_class.reltuples 為 PG 專屬；見 Q89-estimate-tsql / Q89-updatestats ｜原生寫法不支援：Q89-updatestats ｜PG 專屬子題：Q89-estimate-pg |
| Q90 | 偵測並安全中止死鎖／長阻塞（查詢鎖定等待鏈） | 🔁 改寫後結果相同 |  |

### 第 10 章 綜合實戰魔王題（Q91–Q100）

| Q | 題目 | 判定 | 說明 |
|---|---|---|---|
| Q91 | **金融三方對帳引擎**：找出帳本 vs 金流商的「缺單、多單、金額差」與差額彙總 | 🔁 改寫後結果相同 | VALUES 不能直接當 CTE 本體 -> SELECT * FROM (VALUES ...) v(...)；IS DISTINCT FROM 不支援 -> 手寫 NULL 安全比較 |
| Q92 | **電商促銷規則最佳折扣計算**：多條滿額／疊加／互斥規則自動算出最優折抵 | 🔁 改寫後結果相同 | LATERAL -> CROSS APPLY；LIMIT 1 -> TOP (1)；NOT stackable -> stackable = 0；string_agg(ORDER BY) -> WITHIN GROUP；round 前先 CAST 避免 numeric(38,8) 溢位 |
| Q93 | **先進先出（FIFO）庫存成本核銷**：依批次入庫成本精算每筆出貨毛利 | 🔁 改寫後結果相同 | LEAST/GREATEST -> CASE；日期常值 DATE '..' -> CAST(.. AS date) |
| Q94 | **動態黑名單／反洗錢警報**：同一帳戶 1 小時內轉出給 ≥ 3 個高風險帳戶且總額破… | 🔁 改寫後結果相同 | INTERVAL '1 hour' -> DATEADD(hour,1,..)；LATERAL -> CROSS APPLY；string_agg(DISTINCT ...) -> 先 SELECT DISTINCT 的衍生表再 STRING_AGG |
| Q95 | **台灣供應鏈斷鏈風險評分**：從單一停工供應商追蹤所有受影響品項、替補路徑與延遲天數 | 🔁 改寫後結果相同 | 遞迴 CTE 欄位型別固定、路徑字串需 CAST；FILTER -> COUNT(DISTINCT CASE ...)；加深度上限 depth < 12 當防呆（原題為 DAG，不影響結果） |
| Q96 | **訂房動態定價＋連住優惠＋空房檢查一條龍** | 🔁 改寫後結果相同 | daterange / && / * / upper-lower -> 半開區間手算：重疊 a.from < b.to AND b.from < a.to；晚數 = DATEDIFF(day, 較晚起點, 較早終點)；valid_to 為 NULL = 無上限 |
| Q97 | **JSON 行為日誌 × 關聯訂單混合歸因（Last-Touch Attributio… | 🔁 改寫後結果相同 | LEFT JOIN LATERAL ... LIMIT 1 -> OUTER APPLY (SELECT TOP (1) ...)；payload ? 'utm'（鍵存在，即使值為 null）-> EXISTS (SELECT 1 FROM OPENJSON(payload) WHERE [key] = 'utm')；#>> -> JSO… |
| Q98 | **全文檢索與模糊拼字容錯搜尋（支援權重排序與高亮）** | 🔁 改寫後結果相同 | regexp_count -> (LEN(x) - LEN(REPLACE(x, 'json', ''))) / 4；本資料庫預設大小寫不敏感，lower() 仍保留與 PG 對照 ｜原生寫法不支援：Q98-fulltext-attempt ｜PG 專屬子題：Q98-fts-pg、Q98-trgm-pg |
| Q99 | **慢查詢重寫實戰**：把 5 層關聯子查詢改寫成單趟視窗＋CTE，對比實機耗時與 Bu… | 🔁 改寫後結果相同 | to_char -> CONVERT(120) 前 10 碼 ｜PG 專屬子題：Q99-plan-pg |
| Q100 | **終極綜合儀表板查詢**：單一 SQL 同時輸出本期、上期、YoY、Top 3 商品（… | 🔁 改寫後結果相同 | date_trunc -> DATEFROMPARTS；FILTER -> SUM/COUNT(CASE)；jsonb_agg(jsonb_build_object ... ORDER BY) -> FOR JSON PATH（JSON_OBJECT 不支援）；字串陣列 -> STRING_AGG + STRING_ESCAPE；數字轉文… ｜PG 專屬子題：Q100-trgm-pg |

