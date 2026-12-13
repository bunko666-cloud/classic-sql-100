# 4 套共用業務 Schema 設計書（貫穿全 100 題）

為了讓讀者不需每題重複建表、可一鍵建立完整實驗環境並一路刷完 100 題，全書共用以下 4 套精簡但貼近真實企業的 Schema（所有日期、金額與邊界案例皆採固定 Seed，確保雙引擎輸出完全可重現）。

## Schema A：電商交易與會員系統（`shop`）
- **適用章節**：Ch 1（Top-N／去重）、Ch 2（聚合／樞紐）、Ch 3（視窗／留存）、Ch 8（Upsert／異動）、Ch 9（分頁／鎖定）、Ch 10（促銷／對帳）
- **核心資料表**：
  1. `customers (customer_id, email, full_name, tier, city, created_at)`
  2. `products (product_id, sku, product_name, category, unit_price, stock_qty, is_active)`
  3. `orders (order_id, customer_id, status, order_at, total_amount, coupon_code, paid_at)`
  4. `order_items (order_item_id, order_id, product_id, qty, unit_price, discount_amt)`
  5. `inventory_ledger (ledger_id, product_id, delta_qty, reason, ref_order_id, created_at)`
  6. `promo_rules (rule_id, rule_name, min_amount, discount_pct, priority, stackable)`
- **雙引擎重點差異**：PG 用 `BIGINT GENERATED ALWAYS AS IDENTITY`、`TIMESTAMPTZ`、`NUMERIC(12,2)`；Oracle 26ai 用 `NUMBER GENERATED ALWAYS AS IDENTITY`、`TIMESTAMP WITH TIME ZONE`、`NUMBER(12,2)`，搭配刻意設計的 NULL `coupon_code`、同時間下單平手（ties）、退單負數與庫存邊界值。

## Schema B：排程、訂房與歷史價格系統（`booking`）
- **適用章節**：Ch 3（時間序列）、Ch 4（連續區間／斷點／模式比對）、Ch 5（區間重疊／SCD Type 2）、Ch 9（防重疊併發）
- **核心資料表**：
  1. `rooms (room_id, room_code, room_type, base_rate)`
  2. `reservations (res_id, room_id, guest_name, check_in, check_out, status)`
     - PG 19 另設衍生／專用欄位 `stay_period DATERANGE` 搭配 `EXCLUDE USING GIST (room_id WITH =, stay_period WITH &&)` 示範資料層防重疊。
  3. `rate_history (rate_id, room_id, nightly_rate, valid_from, valid_to)`（SCD Type 2 歷史費率快照）
  4. `user_logins (login_id, user_id, login_date, device_type)`（連續登入天數、流失回流、Gaps & Islands）
  5. `stock_ticks (symbol, trade_date, close_price, volume)`（股價連續上漲、V 型反轉、波峰波谷，Oracle `MATCH_RECOGNIZE` 主戰場）
  6. `job_queue (job_id, job_type, payload, status, priority, run_after, locked_at, attempts)`（`FOR UPDATE SKIP LOCKED` 佇列實戰）

## Schema C：組織架構、製造 BOM 與供應鏈圖譜（`hierarchy`）
- **適用章節**：Ch 6（樹狀階層／BOM／防循環圖查詢）、Ch 10（供應鏈斷鏈追蹤／金融循環轉帳）
- **核心資料表**：
  1. `employees (emp_id, emp_name, manager_id, dept, salary, hire_date)`（標準自關聯組織樹）
  2. `bom_edges (parent_part, child_part, qty_per_parent)`（多層物料清單 DAG，含共用零件彙總）
  3. `accounts (account_id, holder_name, risk_tier, balance)` & `transfers (tx_id, from_acct, to_acct, amount, tx_at)`（含刻意埋入的 3-hop 循環轉帳，測試 `CYCLE` 與 `SQL/PGQ`）
  4. `suppliers (supplier_id, supplier_name, region, is_disrupted)` & `supply_links (from_supplier, to_supplier, component, lead_days)`（供應鏈斷鏈影響範圍追蹤）

## Schema D：半結構化事件、JSON 日誌與全文檢索（`events`）
- **適用章節**：Ch 7（JSON／陣列／半結構化）、Ch 10（全文模糊檢索與混合分析）
- **核心資料表**：
  1. `app_events (event_id, user_id, event_type, occurred_at, payload)`
     - PG 19：`payload JSONB` + GIN 索引；Oracle 26ai：`payload JSON`（23ai/26ai 原生二進位 OSON JSON 型別）+ Search Index。
  2. `articles (article_id, title, tags, body, published_at)`
     - PG 19：`tags TEXT[]` + `tsvector` 全文檢索；Oracle 26ai：JSON array / 嵌套結構 + `JSON_TABLE` / 文字檢索。
  3. `metric_samples (device_id, sampled_at, readings)`（感測器陣列／JSON 數值展開與補值）

## 階段 0 實作補充（2026-12-13 18:29 臺北）
- `shop.products` 新增 `unit_cost NUMERIC(12,2)`（Q20 毛利率需要）。
- `shop` 新增 4 張輔助表：`blocklist`（含一列 NULL email，Q07 NOT IN 陷阱）、`order_snapshot_old` / `order_snapshot_new`（Q08 差異核對）、`sales_targets`（季度寬表，Q13 UNPIVOT，含 NULL）。
- PG 端：資料庫 `classic_sql_100`（builtin `C.UTF-8` 排序、`timezone = Asia/Taipei`、`search_path = shop, booking, hierarchy, events, public`），`reservations.stay_period` 為 `DATERANGE` 生成欄位 + `EXCLUDE USING gist ... WHERE (status = 'CONFIRMED')`；`articles.search_tsv` 生成欄位 + GIN。
- Oracle 端：單一使用者 `classic_sql_100` 承載全部 25 張表（表名不重複，查詢免加 schema 前綴）；原生 `BOOLEAN`、`JSON`（articles.tags / metric_samples.readings 以 JSON 陣列表示）。
- 各表列數：customers 14、products 13、orders 30、order_items 51、inventory_ledger 19、promo_rules 6、blocklist 3、order_snapshot_old 8、order_snapshot_new 8、sales_targets 4、rooms 6、reservations 15、rate_history 15、user_logins 23、stock_ticks 24、job_queue 10、employees 13、bom_edges 14、accounts 8、transfers 15、suppliers 10、supply_links 11、app_events 31、articles 8、metric_samples 12（合計 371；第 2 批追加 app_events 15 筆 login_failed、rate_history 2 筆 R102 調價，並把 rate_id 11 的 valid_to 改為 2026-05-01）。
