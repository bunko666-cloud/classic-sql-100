# 《經典 SQL 一百題》T-SQL 版：真 SQL Server 2025 對 Babelfish 逐題比對

- 真 SQL Server：Microsoft SQL Server 2025 (RTM-CU11-GDR) (KB5133577) 17.0.5075.4 (X64)，Developer Edition，Linux 容器（Ubuntu 24.04.5 LTS，x86_64），相容性層級 170，定序 SQL_Latin1_General_CP1_CI_AS。
- Babelfish：6.1.0（PostgreSQL 18.4），Rocky Linux 10.3 aarch64（ARM64），輸出見 [../tsql/](../tsql/)。
- 兩邊用同一套腳本、同一個 usql 0.21.6 逐章執行。逐題結果：**69 相同、28 差異、3 錯誤**。第 9 章輸出是補回 Q86／Q87 後的腳本重跑結果。
- 只做功能驗證，沒有效能量測。「compat 120」欄是同一批題目在相容性層級 120 的全新資料庫重跑後的對照。

| Q | 題目 | 判定 | 差異內容（標籤：原因；compat 120） |
|---|---|---|---|
| Q1 | 每位客戶的「最新一筆訂單」（含同秒平手決定規則） | 相同 | — |
| Q2 | 每個商品分類的「最高價與最低價商品名稱」（單次掃描） | 相同 | — |
| Q3 | 每個分類銷售額 Top 3 商品（含並列處理差異） | 差異 | Q03-apply-ties：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同） |
| Q4 | 找出最近 30 天有下單、且取得其最後 2 筆訂單明細 | 相同 | — |
| Q5 | 不重複 Email 清單與重複帳號合併清單（找出誰重複註冊） | 相同 | — |
| Q6 | 每個城市的客戶隨機抽樣 2 人（不重覆、可控制穩定性） | 相同 | — |
| Q7 | 排除特定條件清單（反連接 Anti-Join 避開 `NOT IN` NULL 陷阱） | 相同 | — |
| Q8 | 兩張表「差集與對稱差集」（核對新舊訂單快照差異） | 差異 | Q08-isdistinct：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同） |
| Q9 | 依自訂業務優先順序排序（VIP > 一般 > 停權，NULL 置底） | 相同 | — |
| Q10 | 查詢「恰好買過 A 與 B 兩種商品、沒買過 C」的客戶 | 相同 | — |
| Q11 | 單次掃描統計各狀態訂單筆數、金額與平均客單價 | 相同 | — |
| Q12 | 月度銷售交叉表（行轉列：1～12 月固定欄位） | 差異 | Q12：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同）<br>Q12-pivot：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同）<br>Q12-crosstab-pg：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q13 | 寬表轉長表（列轉行：將季度或指標欄位正規化） | 相同 | — |
| Q14 | 部門 × 類別的階層小計與總計（區分真實 NULL 與小計 NULL） | 差異 | Q14-groupingid：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同） |
| Q15 | 多維交叉報表：同時產出城市小計、等級小計與總計 | 相同 | — |
| Q16 | 金額分級直方圖（自動計算區間分佈與佔比） | 差異 | Q16：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q17 | 計算客單價中位數、P90、P95 與四分位距 | 差異 | Q17-native：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同） |
| Q18 | 依客戶彙總已購商品清單（去重、排序、防字串過長） | 相同 | — |
| Q19 | 補齊「零銷售日期」的連續日營收報表 | 差異 | Q19-generate-series：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：both-error-diff-message） |
| Q20 | 加權平均毛利率與異常高離群訂單標記 | 差異 | Q20-margin：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q21 | 7 日滑動平均與累計營收（區分 `ROWS` 與 `RANGE` 跳日差異） | 差異 | Q21：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q22 | 月對月（MoM）與年對年（YoY）成長率（含缺月防錯） | 差異 | Q22：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q23 | 稀疏感測器數值「向前填補（LOCF / Forward Fill）」 | 差異 | Q23：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同）<br>Q23-ignore-nulls：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同）<br>Q23-classic-pg：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q24 | 客戶復購間隔天數分布（相鄰兩筆訂單時間差） | 相同 | — |
| Q25 | 80/20 法則（帕累托分析）：找出貢獻前 80% 營收的商品 | 差異 | Q25：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q26 | 新客留存率矩陣（Cohort Retention：第 0/1/7/30 天） | 相同 | — |
| Q27 | 轉化漏斗（瀏覽 → 加購 → 下單 → 付款，限 24 小時內完成） | 相同 | — |
| Q28 | 每個客戶消費金額的「去除最高與最低後的截尾平均」 | 相同 | — |
| Q29 | 找出「連續 3 期業績高於全公司當期平均」的業務／門市 | 相同 | — |
| Q30 | 依時間切分使用者 Session（間隔超過 30 分鐘算新 Session） | 相同 | — |
| Q31 | 經典 Gaps & Islands：每位使用者的「最長連續登入天數」 | 相同 | — |
| Q32 | 容許「中斷 1 天補簽」的最長連續打卡天數 | 相同 | — |
| Q33 | 找出訂單編號或發票號碼中的「漏號區間（Missing Ranges）」 | 錯誤 | Q33-list-pg：SQL Server 467：遞迴 CTE 的遞迴部分不允許子查詢中的聚合（MAX）；Babelfish 可執行（compat 120：同） |
| Q34 | 合併重疊或相鄰的時間區間（例如會員有效訂閱期合併） | 相同 | — |
| Q35 | 找出「連續上漲至少 3 天」的股票波段起訖日與漲幅 | 相同 | — |
| Q36 | 股價「V 型反轉」偵測（連跌後連漲的谷底日期與反彈幅度） | 差異 | Q36：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q37 | 找出 10 分鐘滑動視窗內「失敗登入 ≥ 5 次」的異常帳號 | 相同 | — |
| Q38 | 偵測「從未下單 → 首次下單 → 超過 60 天沉睡 → 喚醒回購」軌跡 | 相同 | — |
| Q39 | 找出「連續兩次價格調漲且累計漲幅超過 20%」的房型 | 相同 | — |
| Q40 | 計算兩個日期集合的「純空檔時間（工作日減去休假與已預約時段）」 | 相同 | — |
| Q41 | 找出所有「同一間房時間重疊」的異常訂房紀錄 | 相同 | — |
| Q42 | 從資料庫層徹底禁止雙重訂房（零競態條件） | 差異 | Q42-exclude-attempt：EXCLUDE 兩邊皆語法錯誤：SQL Server 319；Babelfish 33557097（compat 120：同） |
| Q43 | 計算某一天的「最高同時在館房間數（最大併發尖峰）」 | 相同 | — |
| Q44 | 依入住期間跨越多個費率區間，精算「跨季訂房總房價」 | 相同 | — |
| Q45 | 查詢指定歷史時間點的房價快照（As-Of Query / SCD Type 2） | 相同 | — |
| Q46 | 檢查 SCD Type 2 歷史表是否存在「時間缺口或重疊」 | 相同 | — |
| Q47 | 合併兩張不同時間切點的歷史表（Temporal Join / 雙時間軸對齊） | 相同 | — |
| Q48 | 尋找未來 30 天內「連續 3 晚都有空房」的候選房型 | 相同 | — |
| Q49 | 計算客服工單「純上班時間處理耗時」（排除週末與非工時） | 相同 | — |
| Q50 | 自動切分跨午夜班表為每日工時統計（跨日拆分） | 相同 | — |
| Q51 | 展開完整組織樹、縮排層級與從 CEO 到該員工的路徑 | 相同 | — |
| Q52 | 計算每位主管轄下（含間接部屬）的總人數與總薪資成本 | 相同 | — |
| Q53 | 找出組織樹中所有「沒有下屬的葉節點」與「最深層級」 | 相同 | — |
| Q54 | 多層製造 BOM 展階：計算組裝一台成品所需的「每個底層零件總數量」 | 相同 | — |
| Q55 | 反向追溯（Where-Used）：某顆零件缺貨會影響哪些最終成品？ | 相同 | — |
| Q56 | 防死循環查詢：安全走訪含有循環參照的轉帳圖 | 相同 | — |
| Q57 | 找出 3-hop 循環洗錢轉帳路徑（A → B → C → A） | 相同 | — |
| Q58 | 找出兩個節點之間的「最短跳數路徑（BFS 最短路徑）」 | 相同 | — |
| Q59 | 計算圖中每個節點的入度、出度與共同鄰居（推薦／關聯分析） | 差異 | Q59：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q60 | 供應鏈斷鏈影響清單：找出所有上游受波及的下游廠商與最長交期 | 相同 | — |
| Q61 | 從 JSON 事件中篩選嵌套屬性並走索引加速 | 相同 | — |
| Q62 | 使用 JSONPath 取出巢狀陣列中「金額 > 1000」的所有明細 | 相同 | — |
| Q63 | 將 JSON 陣列展開為關聯資料列並保留原始順序編號 | 相同 | — |
| Q64 | 將關聯表「一對多」直接打包成巢狀 JSON API 回應 | 差異 | Q64：JSON 文字格式不同（Babelfish 經 jsonb 重排鍵順序、加空白）；內容語意相同（compat 120：同）<br>Q64-json-object：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同） |
| Q65 | 局部更新 JSON 文件中的深層欄位（不覆蓋其他鍵值） | 差異 | Q65-doc-pg：JSON 文字格式不同（鍵順序／空白）；語意相同（compat 120：同）<br>Q65-doc-literal：JSON_MODIFY 裸數字 6：SQL Server 寫成數字 6，Babelfish 寫成字串 "6"（compat 120：同）<br>Q65-lax-pg：JSON 文字格式不同（空白）；語意相同（compat 120：同）<br>Q65-update-pg：JSON_MODIFY 寫入 bit：SQL Server 寫成 JSON true，Babelfish 寫成 1（compat 120：同） |
| Q66 | 統計 JSON 物件中所有動態 Key 的出現頻率（Schema Discovery） | 相同 | — |
| Q67 | 標籤陣列查詢：包含全部指定標籤 vs 包含任一標籤 | 相同 | — |
| Q68 | 將逗號分隔字串拆列、去空白、去重再按字母重組 | 相同 | — |
| Q69 | 兩份 JSON 設定檔比對：找出新增、刪除與變更值的欄位 | 差異 | Q69：JSON 文字格式不同（空白）；語意相同（compat 120：mssql-error） |
| Q70 | 批次展開感測器陣列並直接計算每顆裝置的 P95 與異常點 | 相同 | — |
| Q71 | 冪等 Upsert：存在則更新金額並累加次數，否則新增 | 相同 | — |
| Q72 | 寫入後單趟取回系統生成的 ID、時間戳與更新後庫存 | 差異 | Q72-returning-pg：IDENTITY 新序號 10001 vs 10005（Babelfish 輸出產生前已有回滾插入耗用序號；文件已說明不比對 id）（compat 120：同）<br>Q72-output-deleted：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同） |
| Q73 | 批次原子搬移：把過期訂單從主表刪除並同步歸檔到歷史表 | 相同 | — |
| Q74 | 條件扣減庫存：確保庫存絕不扣成負數並回報成功與否 | 相同 | — |
| Q75 | 跨表關聯更新（依彙總結果批次更新客戶等級） | 差異 | Q75-update-from-output：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同） |
| Q76 | 跨表關聯刪除（安全刪除孤兒明細或過期草稿） | 相同 | — |
| Q77 | 批次同步對帳表（新增、更新、並標記來源已消失的資料為停用） | 差異 | Q77-merge-pg：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同） |
| Q78 | 安全清除歷史資料表中的重複紀錄（只保留每組最新一筆） | 差異 | Q78-delete-pg：DELETE…OUTPUT 未指定順序，列順序不同；集合相同（compat 120：同）<br>Q78-cte-delete：SQL Server 支援可寫入 CTE 刪除（probe 13 實證刪 1 列），usql 對 WITH 開頭批次期待結果集而報 result set has no columns（工具行為）；Babelfish 為 relation "d" does not exist（compat 120：同） |
| Q79 | 原子發放限量優惠券（一人一張，避免超發） | 相同 | — |
| Q80 | 單句 SQL 完成「建單 + 寫入明細 + 扣庫存」的交易結構比較 | 差異 | Q80-cte-pg：IDENTITY 新訂單號 10001 vs 10003（同上）（compat 120：同） |
| Q81 | 用資料庫做高併發工作佇列（多 Worker 不互鎖、不重複搶單） | 相同 | — |
| Q82 | 樂觀鎖（Version 欄位）vs 悲觀鎖（`FOR UPDATE NOWAIT`）實測 | 相同 | — |
| Q83 | Keyset（Seek）分頁取代 `OFFSET` 深分頁懸崖（含複合排序鍵） | 相同 | — |
| Q84 | 避免索引失效：對欄位套函式（`EXTRACT(YEAR FROM dt)`）改寫為區間查… | 錯誤 | Q84-showplan：SET BABELFISH_SHOWPLAN_ALL 為 Babelfish 專屬，SQL Server 195 不認得（預期）（compat 120：同） |
| Q85 | 隱性型別轉換陷阱（字串欄塞數字、數字欄比字串）與 `EXPLAIN` 抓漏 | 差異 | Q85-strict-pg：SQL Server 245 Conversion failed…；Babelfish 33557097 invalid input syntax for type integer（compat 120：同） |
| Q86 | 用單一 `JOIN` / 批次查詢根治應用層 N+1 查詢風暴 | 相同 | — |
| Q87 |  | 錯誤 | Q87-showplan：SET BABELFISH_SHOWPLAN_ALL 為 Babelfish 專屬，SQL Server 195 不認得（預期）（compat 120：同） |
| Q88 | `OR` 條件導致無法走索引？改寫為 `UNION ALL` 讓查詢快 10 倍 | 相同 | — |
| Q89 | 巨表估算筆數取代無條件 `SELECT COUNT(*)` 全表掃描 | 差異 | Q89-estimate-tsql：sys.partitions.rows：SQL Server 回實際列數 31，Babelfish 回 0（未 ANALYZE）（compat 120：同）<br>Q89-updatestats：Babelfish 缺口：原生寫法在 SQL Server 可執行（compat 120：同） |
| Q90 | 偵測並安全中止死鎖／長阻塞（查詢鎖定等待鏈） | 相同 | — |
| Q91 | **金融三方對帳引擎**：找出帳本 vs 金流商的「缺單、多單、金額差」與差額彙總 | 相同 | — |
| Q92 | **電商促銷規則最佳折扣計算**：多條滿額／疊加／互斥規則自動算出最優折抵 | 相同 | — |
| Q93 | **先進先出（FIFO）庫存成本核銷**：依批次入庫成本精算每筆出貨毛利 | 相同 | — |
| Q94 | **動態黑名單／反洗錢警報**：同一帳戶 1 小時內轉出給 ≥ 3 個高風險帳戶且總額破… | 相同 | — |
| Q95 | **台灣供應鏈斷鏈風險評分**：從單一停工供應商追蹤所有受影響品項、替補路徑與延遲天數 | 相同 | — |
| Q96 | **訂房動態定價＋連住優惠＋空房檢查一條龍** | 相同 | — |
| Q97 | **JSON 行為日誌 × 關聯訂單混合歸因（Last-Touch Attributio… | 相同 | — |
| Q98 | **全文檢索與模糊拼字容錯搜尋（支援權重排序與高亮）** | 差異 | Q98-fulltext-attempt：SQL Server 574「不能在使用者交易內 CREATE FULLTEXT CATALOG」（交易外可建，見 G11）；Babelfish 不支援（compat 120：同） |
| Q99 | **慢查詢重寫實戰**：把 5 層關聯子查詢改寫成單趟視窗＋CTE，對比實機耗時與 Bu… | 差異 | Q99-before：數值相同、小數位數不同（Babelfish decimal 聚合 scale 8 等）（compat 120：同） |
| Q100 | **終極綜合儀表板查詢**：單一 SQL 同時輸出本期、上期、YoY、Top 3 商品（… | 差異 | Q100：JSON 文字格式不同（空白）；語意相同（compat 120：同） |
