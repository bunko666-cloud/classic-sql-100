-- 《經典 SQL 一百題》T-SQL 種子資料：由 PG 19 種子檔機械轉換（TIMESTAMPTZ -> CAST AS DATETIMEOFFSET、TRUE/FALSE -> 1/0、陣列 -> JSON 文字、字串加 N 前綴）
\echo '### seed'
select 1 as _m where 1=0
set identity_insert shop.customers on
INSERT INTO shop.customers (customer_id, email, full_name, tier, city, created_at) VALUES
  (1, N'amy.chen@example.com', N'陳艾美', N'VIP', N'台北', CAST('2025-11-02 10:00:00 +08:00' AS DATETIMEOFFSET)),
  (2, N'ben.lin@example.com', N'林柏宏', N'GOLD', N'新北', CAST('2025-11-15 12:30:00 +08:00' AS DATETIMEOFFSET)),
  (3, N'cathy.wang@example.com', N'王凱西', N'NORMAL', N'台中', CAST('2025-12-01 09:00:00 +08:00' AS DATETIMEOFFSET)),
  (4, N'AMY.CHEN@example.com', N'陳艾美', N'NORMAL', N'台北', CAST('2026-01-20 22:10:00 +08:00' AS DATETIMEOFFSET)),
  (5, N'david.huang@example.com', N'黃大衛', N'VIP', N'高雄', CAST('2025-10-05 08:00:00 +08:00' AS DATETIMEOFFSET)),
  (6, N'eva.wu@example.com', N'吳依娃', N'SUSPENDED', N'台南', CAST('2025-12-24 18:00:00 +08:00' AS DATETIMEOFFSET)),
  (7, N'frank.lee@example.com', N'李法蘭', N'NORMAL', NULL, CAST('2026-02-02 11:11:00 +08:00' AS DATETIMEOFFSET)),
  (8, N'grace.chang@example.com', N'張葛瑞', N'GOLD', N'台北', CAST('2025-09-09 09:09:00 +08:00' AS DATETIMEOFFSET)),
  (9, N'ben.lin@example.com', N'林柏宏', N'NORMAL', N'新北', CAST('2026-03-03 15:00:00 +08:00' AS DATETIMEOFFSET)),
  (10, N'henry.tsai@example.com', N'蔡亨利', NULL, N'台中', CAST('2026-01-08 14:00:00 +08:00' AS DATETIMEOFFSET)),
  (11, N'ivy.ho@example.com', N'何艾薇', N'NORMAL', N'高雄', CAST('2026-02-14 20:00:00 +08:00' AS DATETIMEOFFSET)),
  (12, N'jack.kuo@example.com', N'郭傑克', N'GOLD', N'台中', CAST('2025-08-01 10:00:00 +08:00' AS DATETIMEOFFSET)),
  (13, N'kelly.su@example.com', N'蘇凱莉', N'NORMAL', N'台北', CAST('2026-05-05 05:05:00 +08:00' AS DATETIMEOFFSET)),
  (14, N'leo.yang@example.com', N'楊立歐', N'VIP', N'新北', CAST('2025-07-07 07:07:00 +08:00' AS DATETIMEOFFSET))
set identity_insert shop.customers off
\g
set identity_insert shop.products on
INSERT INTO shop.products (product_id, sku, product_name, category, unit_price, unit_cost, stock_qty, is_active) VALUES
  (1, N'SKU-3C-001', N'無線耳機', N'3C', 2990, 1800, 50, 1),
  (2, N'SKU-3C-002', N'行動電源', N'3C', 990, 520, 80, 1),
  (3, N'SKU-3C-003', N'機械鍵盤', N'3C', 3490, 2100, 20, 1),
  (4, N'SKU-3C-004', N'USB-C 線', N'3C', 330, 90, 200, 1),
  (5, N'SKU-HA-001', N'氣炸鍋', N'家電', 3990, 2600, 30, 1),
  (6, N'SKU-HA-002', N'吸塵器', N'家電', 8990, 6100, 15, 1),
  (7, N'SKU-HA-003', N'電熱水壺', N'家電', 1290, 700, 40, 1),
  (8, N'SKU-LF-001', N'保溫杯', N'生活', 690, 300, 120, 1),
  (9, N'SKU-LF-002', N'香氛蠟燭', N'生活', 490, 180, 60, 1),
  (10, N'SKU-LF-003', N'收納箱', N'生活', 690, 350, 90, 1),
  (11, N'SKU-FD-001', N'高山茶葉', N'食品', 890, 420, 70, 1),
  (12, N'SKU-FD-002', N'手工果醬', N'食品', 350, 150, 25, 0),
  (13, N'SKU-FD-003', N'堅果禮盒', N'食品', 1290, 800, 0, 1)
set identity_insert shop.products off
\g
set identity_insert shop.orders on
INSERT INTO shop.orders (order_id, customer_id, status, order_at, total_amount, coupon_code, paid_at) VALUES
  (1001, 1, N'PAID', CAST('2026-01-05 10:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-01-05 10:05:00 +08:00' AS DATETIMEOFFSET)),
  (1002, 2, N'SHIPPED', CAST('2026-01-12 14:30:00 +08:00' AS DATETIMEOFFSET), 0, N'NEWYEAR', CAST('2026-01-12 14:35:00 +08:00' AS DATETIMEOFFSET)),
  (1003, 3, N'PAID', CAST('2026-02-03 09:15:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-02-03 09:20:00 +08:00' AS DATETIMEOFFSET)),
  (1004, 1, N'SHIPPED', CAST('2026-02-14 20:00:00 +08:00' AS DATETIMEOFFSET), 0, N'VALENTINE', CAST('2026-02-14 20:05:00 +08:00' AS DATETIMEOFFSET)),
  (1005, 5, N'PAID', CAST('2026-02-20 11:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-02-20 11:05:00 +08:00' AS DATETIMEOFFSET)),
  (1006, 8, N'CANCELLED', CAST('2026-03-01 00:30:00 +08:00' AS DATETIMEOFFSET), 0, NULL, NULL),
  (1007, 2, N'PAID', CAST('2026-03-08 16:45:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-03-08 16:50:00 +08:00' AS DATETIMEOFFSET)),
  (1008, 5, N'REFUNDED', CAST('2026-03-15 13:20:00 +08:00' AS DATETIMEOFFSET), 0, N'SPRING', CAST('2026-03-15 13:25:00 +08:00' AS DATETIMEOFFSET)),
  (1009, 7, N'PAID', CAST('2026-03-28 19:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-03-28 19:05:00 +08:00' AS DATETIMEOFFSET)),
  (1010, 10, N'SHIPPED', CAST('2026-04-02 10:10:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-04-02 10:15:00 +08:00' AS DATETIMEOFFSET)),
  (1011, 12, N'PAID', CAST('2026-05-01 00:20:00 +08:00' AS DATETIMEOFFSET), 0, N'SPRING', CAST('2026-05-01 00:25:00 +08:00' AS DATETIMEOFFSET)),
  (1012, 3, N'PAID', CAST('2026-05-01 12:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-05-01 12:05:00 +08:00' AS DATETIMEOFFSET)),
  (1013, 1, N'PAID', CAST('2026-05-20 09:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-05-20 09:05:00 +08:00' AS DATETIMEOFFSET)),
  (1014, 11, N'SHIPPED', CAST('2026-05-22 15:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-05-22 15:05:00 +08:00' AS DATETIMEOFFSET)),
  (1015, 8, N'PAID', CAST('2026-06-01 10:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-06-01 10:05:00 +08:00' AS DATETIMEOFFSET)),
  (1016, 5, N'PAID', CAST('2026-06-02 11:30:00 +08:00' AS DATETIMEOFFSET), 0, N'SUMMER', CAST('2026-06-02 11:35:00 +08:00' AS DATETIMEOFFSET)),
  (1017, 2, N'PAID', CAST('2026-06-05 18:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-06-05 18:05:00 +08:00' AS DATETIMEOFFSET)),
  (1018, 1, N'PAID', CAST('2026-06-10 12:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-06-10 12:05:00 +08:00' AS DATETIMEOFFSET)),
  (1019, 1, N'PAID', CAST('2026-06-10 12:00:00 +08:00' AS DATETIMEOFFSET), 0, N'SUMMER', CAST('2026-06-10 12:05:00 +08:00' AS DATETIMEOFFSET)),
  (1020, 4, N'PENDING', CAST('2026-06-12 08:30:00 +08:00' AS DATETIMEOFFSET), 0, NULL, NULL),
  (1021, 12, N'PAID', CAST('2026-06-14 20:15:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-06-14 20:20:00 +08:00' AS DATETIMEOFFSET)),
  (1022, 14, N'SHIPPED', CAST('2026-06-20 09:45:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-06-20 09:50:00 +08:00' AS DATETIMEOFFSET)),
  (1023, 9, N'CANCELLED', CAST('2026-06-22 13:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, NULL),
  (1024, 10, N'PAID', CAST('2026-06-25 17:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-06-25 17:05:00 +08:00' AS DATETIMEOFFSET)),
  (1025, 6, N'PAID', CAST('2026-06-28 22:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-06-28 22:05:00 +08:00' AS DATETIMEOFFSET)),
  (1026, 3, N'PENDING', CAST('2026-06-29 07:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, NULL),
  (1027, 5, N'SHIPPED', CAST('2026-08-08 10:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-08-08 10:05:00 +08:00' AS DATETIMEOFFSET)),
  (1028, 8, N'PAID', CAST('2026-11-11 00:00:00 +08:00' AS DATETIMEOFFSET), 0, N'DOUBLE11', CAST('2026-11-11 00:05:00 +08:00' AS DATETIMEOFFSET)),
  (1029, 14, N'PAID', CAST('2026-11-11 00:00:00 +08:00' AS DATETIMEOFFSET), 0, N'DOUBLE11', CAST('2026-11-11 00:05:00 +08:00' AS DATETIMEOFFSET)),
  (1030, 2, N'PAID', CAST('2026-12-03 20:00:00 +08:00' AS DATETIMEOFFSET), 0, NULL, CAST('2026-12-03 20:05:00 +08:00' AS DATETIMEOFFSET))
set identity_insert shop.orders off
\g
set identity_insert shop.order_items on
INSERT INTO shop.order_items (order_item_id, order_id, product_id, qty, unit_price, discount_amt) VALUES
  (1, 1001, 1, 1, 2990, 0),
  (2, 1001, 2, 1, 990, 0),
  (3, 1002, 1, 1, 2990, 300),
  (4, 1002, 4, 2, 330, 0),
  (5, 1003, 8, 1, 690, 0),
  (6, 1003, 9, 2, 490, 0),
  (7, 1004, 5, 1, 3990, 400),
  (8, 1004, 10, 1, 690, 0),
  (9, 1005, 1, 1, 2990, 0),
  (10, 1006, 2, 1, 990, 0),
  (11, 1006, 6, 1, 8990, 0),
  (12, 1007, 2, 1, 990, 0),
  (13, 1007, 11, 2, 890, 0),
  (14, 1008, 6, 1, 8990, 900),
  (15, 1009, 3, 1, 3490, 0),
  (16, 1009, 4, 2, 330, 0),
  (17, 1010, 7, 1, 1290, 0),
  (18, 1010, 8, 2, 690, 0),
  (19, 1011, 1, 1, 2990, 299),
  (20, 1011, 2, 1, 990, 0),
  (21, 1012, 11, 3, 890, 0),
  (22, 1012, 12, 2, 350, 0),
  (23, 1013, 9, 2, 490, 0),
  (24, 1014, 5, 1, 3990, 0),
  (25, 1014, 10, 1, 690, 0),
  (26, 1015, 1, 1, 2990, 0),
  (27, 1015, 8, 1, 690, 0),
  (28, 1016, 6, 1, 8990, 1000),
  (29, 1016, 3, 1, 3490, 0),
  (30, 1017, 7, 1, 1290, 0),
  (31, 1018, 11, 1, 890, 0),
  (32, 1019, 5, 1, 3990, 500),
  (33, 1019, 9, 1, 490, 0),
  (34, 1020, 1, 1, 2990, 0),
  (35, 1021, 8, 2, 690, 0),
  (36, 1022, 1, 1, 2990, 0),
  (37, 1022, 2, 2, 990, 0),
  (38, 1022, 4, 3, 330, 0),
  (39, 1023, 3, 1, 3490, 0),
  (40, 1024, 11, 2, 890, 0),
  (41, 1024, 9, 1, 490, 0),
  (42, 1025, 10, 2, 690, 0),
  (43, 1026, 7, 1, 1290, 0),
  (44, 1027, 5, 1, 3990, 0),
  (45, 1027, 2, 1, 990, 0),
  (46, 1028, 6, 1, 8990, 899),
  (47, 1028, 1, 1, 2990, 0),
  (48, 1029, 9, 3, 490, 0),
  (49, 1029, 12, 1, 350, 0),
  (50, 1030, 3, 1, 3490, 0),
  (51, 1030, 8, 1, 690, 0)
set identity_insert shop.order_items off
\g
set identity_insert shop.inventory_ledger on
INSERT INTO shop.inventory_ledger (ledger_id, product_id, delta_qty, reason, ref_order_id, created_at) VALUES
  (1, 1, 50, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (2, 2, 80, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (3, 3, 20, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (4, 4, 200, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (5, 5, 30, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (6, 6, 15, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (7, 7, 40, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (8, 8, 120, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (9, 9, 60, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (10, 10, 90, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (11, 11, 70, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (12, 12, 25, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (13, 13, 10, N'INIT', NULL, CAST('2026-01-01 00:00:00 +08:00' AS DATETIMEOFFSET)),
  (14, 1, -1, N'SALE', 1001, CAST('2026-01-05 10:05:00 +08:00' AS DATETIMEOFFSET)),
  (15, 6, -1, N'SALE', 1008, CAST('2026-03-15 13:25:00 +08:00' AS DATETIMEOFFSET)),
  (16, 6, 1, N'RETURN', 1008, CAST('2026-03-20 10:00:00 +08:00' AS DATETIMEOFFSET)),
  (17, 13, -10, N'ADJUST', NULL, CAST('2026-04-01 09:00:00 +08:00' AS DATETIMEOFFSET)),
  (18, 2, -2, N'SALE', 1022, CAST('2026-06-20 09:50:00 +08:00' AS DATETIMEOFFSET)),
  (19, 4, -3, N'SALE', 1022, CAST('2026-06-20 09:50:00 +08:00' AS DATETIMEOFFSET))
set identity_insert shop.inventory_ledger off
\g
INSERT INTO shop.promo_rules (rule_id, rule_name, min_amount, discount_pct, priority, stackable) VALUES
  (1, N'滿千折5%', 1000, 5, 30, 1),
  (2, N'滿三千折10%', 3000, 10, 20, 0),
  (3, N'VIP加碼3%', 0, 3, 10, 1),
  (4, N'滿萬折15%', 10000, 15, 5, 0),
  (5, N'週年慶8%', 2000, 8, 20, 1),
  (6, N'停用測試', 500, 50, 99, 0)
\g
INSERT INTO shop.blocklist (block_id, email, reason) VALUES
  (1, N'eva.wu@example.com', N'拒付爭議'),
  (2, NULL, N'匯入錯誤空白列'),
  (3, N'jack.kuo@example.com', N'詐騙調查')
\g
INSERT INTO shop.order_snapshot_old (order_id, status, total_amount, coupon_code) VALUES
  (1001, N'PAID', 3980, NULL),
  (1002, N'SHIPPED', 3350, N'NEWYEAR'),
  (1003, N'PAID', 1670, NULL),
  (1004, N'PAID', 4280, N'VALENTINE'),
  (1005, N'PAID', 2990, NULL),
  (1006, N'CANCELLED', 9980, NULL),
  (1007, N'PAID', 2770, NULL),
  (1008, N'PAID', 8090, N'SPRING')
\g
INSERT INTO shop.order_snapshot_new (order_id, status, total_amount, coupon_code) VALUES
  (1002, N'SHIPPED', 3350, N'NEWYEAR'),
  (1003, N'PAID', 1670, NULL),
  (1004, N'SHIPPED', 4280, N'VALENTINE'),
  (1005, N'PAID', 2990, NULL),
  (1006, N'CANCELLED', 9980, NULL),
  (1007, N'PAID', 2770, N'FIX10'),
  (1008, N'REFUNDED', 8090, N'SPRING'),
  (1009, N'PAID', 4150, NULL)
\g
INSERT INTO shop.sales_targets (category, q1_target, q2_target, q3_target, q4_target) VALUES
  (N'3C', 20000, 25000, 22000, 30000),
  (N'家電', 30000, NULL, 28000, 40000),
  (N'生活', 5000, 6000, NULL, 8000),
  (N'食品', 3000, 3500, 4000, NULL)
\g
INSERT INTO booking.rooms (room_id, room_code, room_type, base_rate) VALUES
  (1, N'R101', N'STANDARD', 2400),
  (2, N'R102', N'STANDARD', 2400),
  (3, N'R201', N'DELUXE', 3600),
  (4, N'R202', N'DELUXE', 3600),
  (5, N'R301', N'SUITE', 6800),
  (6, N'R302', N'FAMILY', 4800)
\g
INSERT INTO booking.reservations (res_id, room_id, guest_name, check_in, check_out, status) VALUES
  (1, 1, N'王小明', CAST('2026-07-01' AS DATE), CAST('2026-07-04' AS DATE), N'CONFIRMED'),
  (2, 1, N'李小華', CAST('2026-07-04' AS DATE), CAST('2026-07-06' AS DATE), N'CONFIRMED'),
  (3, 1, N'張大同', CAST('2026-07-05' AS DATE), CAST('2026-07-07' AS DATE), N'HOLD'),
  (4, 2, N'陳美玲', CAST('2026-07-02' AS DATE), CAST('2026-07-09' AS DATE), N'CONFIRMED'),
  (5, 2, N'林志豪', CAST('2026-07-03' AS DATE), CAST('2026-07-05' AS DATE), N'CANCELLED'),
  (6, 3, N'黃怡君', CAST('2026-07-10' AS DATE), CAST('2026-07-15' AS DATE), N'CONFIRMED'),
  (7, 3, N'吳建宏', CAST('2026-07-12' AS DATE), CAST('2026-07-13' AS DATE), N'HOLD'),
  (8, 3, N'周雅婷', CAST('2026-07-15' AS DATE), CAST('2026-07-18' AS DATE), N'CONFIRMED'),
  (9, 4, N'鄭家豪', CAST('2026-06-28' AS DATE), CAST('2026-07-03' AS DATE), N'CONFIRMED'),
  (10, 5, N'謝佳穎', CAST('2026-07-01' AS DATE), CAST('2026-07-31' AS DATE), N'CONFIRMED'),
  (11, 5, N'蔡宗翰', CAST('2026-07-20' AS DATE), CAST('2026-07-22' AS DATE), N'HOLD'),
  (12, 6, N'劉怡廷', CAST('2026-07-06' AS DATE), CAST('2026-07-08' AS DATE), N'CONFIRMED'),
  (13, 6, N'許志明', CAST('2026-07-08' AS DATE), CAST('2026-07-11' AS DATE), N'CONFIRMED'),
  (14, 6, N'楊淑芬', CAST('2026-07-09' AS DATE), CAST('2026-07-10' AS DATE), N'HOLD'),
  (15, 4, N'郭俊傑', CAST('2026-07-03' AS DATE), CAST('2026-07-05' AS DATE), N'CONFIRMED')
\g
INSERT INTO booking.rate_history (rate_id, room_id, nightly_rate, valid_from, valid_to) VALUES
  (1, 1, 2400, CAST('2026-01-01' AS DATE), CAST('2026-07-01' AS DATE)),
  (2, 1, 2800, CAST('2026-07-01' AS DATE), CAST('2026-09-01' AS DATE)),
  (3, 1, 2500, CAST('2026-09-01' AS DATE), NULL),
  (4, 3, 3600, CAST('2026-01-01' AS DATE), CAST('2026-07-10' AS DATE)),
  (5, 3, 4200, CAST('2026-07-10' AS DATE), CAST('2026-08-31' AS DATE)),
  (6, 3, 3800, CAST('2026-08-31' AS DATE), NULL),
  (7, 5, 6800, CAST('2026-01-01' AS DATE), CAST('2026-07-15' AS DATE)),
  (8, 5, 7500, CAST('2026-07-15' AS DATE), NULL),
  (9, 6, 4800, CAST('2026-01-01' AS DATE), CAST('2026-07-09' AS DATE)),
  (10, 6, 5200, CAST('2026-07-09' AS DATE), NULL),
  (11, 2, 2400, CAST('2026-01-01' AS DATE), CAST('2026-05-01' AS DATE)),
  (12, 4, 3600, CAST('2026-01-01' AS DATE), CAST('2026-06-30' AS DATE)),
  (13, 4, 3900, CAST('2026-07-01' AS DATE), NULL)
\g
INSERT INTO booking.user_logins (login_id, user_id, login_date, device_type) VALUES
  (1, 1, CAST('2026-06-01' AS DATE), N'iOS'),
  (2, 1, CAST('2026-06-02' AS DATE), N'iOS'),
  (3, 1, CAST('2026-06-02' AS DATE), N'Web'),
  (4, 1, CAST('2026-06-03' AS DATE), N'iOS'),
  (5, 1, CAST('2026-06-05' AS DATE), N'iOS'),
  (6, 1, CAST('2026-06-06' AS DATE), N'Web'),
  (7, 1, CAST('2026-06-07' AS DATE), N'iOS'),
  (8, 1, CAST('2026-06-08' AS DATE), N'iOS'),
  (9, 1, CAST('2026-06-12' AS DATE), N'Android'),
  (10, 2, CAST('2026-06-01' AS DATE), N'Android'),
  (11, 2, CAST('2026-06-03' AS DATE), N'Android'),
  (12, 2, CAST('2026-06-04' AS DATE), N'Android'),
  (13, 2, CAST('2026-06-05' AS DATE), N'Web'),
  (14, 2, CAST('2026-06-20' AS DATE), N'Android'),
  (15, 2, CAST('2026-06-21' AS DATE), N'Android'),
  (16, 3, CAST('2026-06-10' AS DATE), N'Web'),
  (17, 3, CAST('2026-06-11' AS DATE), N'Web'),
  (18, 3, CAST('2026-06-12' AS DATE), N'Web'),
  (19, 3, CAST('2026-06-13' AS DATE), N'iOS'),
  (20, 3, CAST('2026-06-14' AS DATE), N'Web'),
  (21, 3, CAST('2026-06-30' AS DATE), N'Web'),
  (22, 4, CAST('2026-06-01' AS DATE), N'iOS'),
  (23, 4, CAST('2026-06-25' AS DATE), N'iOS')
\g
INSERT INTO booking.stock_ticks (symbol, trade_date, close_price, volume) VALUES
  (N'2330', CAST('2026-06-01' AS DATE), 1000, 31000),
  (N'2330', CAST('2026-06-02' AS DATE), 1010, 28000),
  (N'2330', CAST('2026-06-03' AS DATE), 1025, 35500),
  (N'2330', CAST('2026-06-04' AS DATE), 1040, 40200),
  (N'2330', CAST('2026-06-05' AS DATE), 1030, 33000),
  (N'2330', CAST('2026-06-08' AS DATE), 1005, 45800),
  (N'2330', CAST('2026-06-09' AS DATE), 990, 52000),
  (N'2330', CAST('2026-06-10' AS DATE), 1000, 38000),
  (N'2330', CAST('2026-06-11' AS DATE), 1020, 36500),
  (N'2330', CAST('2026-06-12' AS DATE), 1045, 41000),
  (N'2330', CAST('2026-06-15' AS DATE), 1060, 47300),
  (N'2330', CAST('2026-06-16' AS DATE), 1055, 30100),
  (N'2317', CAST('2026-06-01' AS DATE), 200, 88000),
  (N'2317', CAST('2026-06-02' AS DATE), 198, 90500),
  (N'2317', CAST('2026-06-03' AS DATE), 195, 95000),
  (N'2317', CAST('2026-06-04' AS DATE), 195, 60000),
  (N'2317', CAST('2026-06-05' AS DATE), 199, 72000),
  (N'2317', CAST('2026-06-08' AS DATE), 203, 81000),
  (N'2317', CAST('2026-06-09' AS DATE), 206, 99000),
  (N'2317', CAST('2026-06-10' AS DATE), 204, 70000),
  (N'2317', CAST('2026-06-11' AS DATE), 201, 65500),
  (N'2317', CAST('2026-06-12' AS DATE), 197, 93000),
  (N'2317', CAST('2026-06-15' AS DATE), 200, 77000),
  (N'2317', CAST('2026-06-16' AS DATE), 205, 84000)
\g
set identity_insert booking.job_queue on
INSERT INTO booking.job_queue (job_id, job_type, payload, status, priority, run_after, locked_at, attempts) VALUES
  (1, N'email', N'{"to":"amy.chen@example.com","tpl":"welcome"}', N'READY', 5, CAST('2026-06-01 09:00:00 +08:00' AS DATETIMEOFFSET), NULL, 0),
  (2, N'email', N'{"to":"ben.lin@example.com","tpl":"receipt"}', N'READY', 1, CAST('2026-06-01 09:00:00 +08:00' AS DATETIMEOFFSET), NULL, 0),
  (3, N'report', N'{"name":"daily_sales","date":"2026-05-31"}', N'RUNNING', 3, CAST('2026-06-01 08:55:00 +08:00' AS DATETIMEOFFSET), CAST('2026-06-01 09:01:00 +08:00' AS DATETIMEOFFSET), 1),
  (4, N'sms', N'{"phone":"0912-000-111","text":"出貨通知"}', N'DONE', 5, CAST('2026-06-01 08:00:00 +08:00' AS DATETIMEOFFSET), CAST('2026-06-01 08:00:05 +08:00' AS DATETIMEOFFSET), 1),
  (5, N'report', N'{"name":"monthly_kpi","month":"2026-05"}', N'FAILED', 3, CAST('2026-06-01 07:00:00 +08:00' AS DATETIMEOFFSET), CAST('2026-06-01 07:00:10 +08:00' AS DATETIMEOFFSET), 3),
  (6, N'webhook', N'{"url":"https://hooks.example.com/a","event":"paid"}', N'READY', 5, CAST('2026-06-01 09:00:00 +08:00' AS DATETIMEOFFSET), NULL, 0),
  (7, N'email', N'{"to":"kelly.su@example.com","tpl":"reminder"}', N'READY', 9, CAST('2026-06-02 09:00:00 +08:00' AS DATETIMEOFFSET), NULL, 0),
  (8, N'sms', N'{"phone":"0922-000-222","text":"驗證碼"}', N'READY', 2, CAST('2026-06-01 09:10:00 +08:00' AS DATETIMEOFFSET), NULL, 0),
  (9, N'webhook', N'{"url":"https://hooks.example.com/b","event":"refund"}', N'RUNNING', 4, CAST('2026-06-01 07:30:00 +08:00' AS DATETIMEOFFSET), CAST('2026-06-01 08:00:00 +08:00' AS DATETIMEOFFSET), 2),
  (10, N'report', N'{"name":"stock_check"}', N'READY', 5, CAST('2026-06-01 08:30:00 +08:00' AS DATETIMEOFFSET), NULL, 0)
set identity_insert booking.job_queue off
\g
INSERT INTO hierarchy.employees (emp_id, emp_name, manager_id, dept, salary, hire_date) VALUES
  (1, N'林董事長', NULL, N'董事會', 300000, CAST('2010-01-01' AS DATE)),
  (2, N'王總經理', 1, N'總經理室', 200000, CAST('2012-03-01' AS DATE)),
  (3, N'陳技術長', 2, N'研發', 180000, CAST('2014-05-01' AS DATE)),
  (4, N'李財務長', 2, N'財務', 170000, CAST('2015-07-01' AS DATE)),
  (5, N'張經理', 3, N'研發', 120000, CAST('2018-02-01' AS DATE)),
  (6, N'劉經理', 3, N'研發', 118000, CAST('2019-04-15' AS DATE)),
  (7, N'黃工程師', 5, N'研發', 80000, CAST('2021-08-01' AS DATE)),
  (8, N'吳工程師', 5, N'研發', 80000, CAST('2022-01-10' AS DATE)),
  (9, N'鄭工程師', 6, N'研發', 76000, CAST('2023-03-01' AS DATE)),
  (10, N'謝會計', 4, N'財務', 65000, CAST('2020-06-01' AS DATE)),
  (11, N'蔡出納', 4, N'財務', 52000, CAST('2024-09-01' AS DATE)),
  (12, N'周實習生', 7, N'研發', 30000, CAST('2026-07-01' AS DATE)),
  (13, N'許顧問', NULL, N'外部', 90000, CAST('2025-01-01' AS DATE))
\g
INSERT INTO hierarchy.bom_edges (parent_part, child_part, qty_per_parent) VALUES
  (N'BIKE', N'FRAME', 1),
  (N'BIKE', N'WHEEL', 2),
  (N'BIKE', N'SEAT', 1),
  (N'WHEEL', N'RIM', 1),
  (N'WHEEL', N'SPOKE', 32),
  (N'WHEEL', N'BOLT', 4),
  (N'FRAME', N'TUBE', 3),
  (N'FRAME', N'BOLT', 6),
  (N'SEAT', N'BOLT', 2),
  (N'SEAT', N'FOAM', 1),
  (N'EBIKE', N'FRAME', 1),
  (N'EBIKE', N'WHEEL', 2),
  (N'EBIKE', N'MOTOR', 1),
  (N'MOTOR', N'BOLT', 8)
\g
INSERT INTO hierarchy.accounts (account_id, holder_name, risk_tier, balance) VALUES
  (N'A01', N'甲公司', N'LOW', 500000),
  (N'A02', N'乙貿易', N'MEDIUM', 120000),
  (N'A03', N'丙控股', N'HIGH', 80000),
  (N'A04', N'丁個人', N'LOW', 30000),
  (N'A05', N'戊科技', N'MEDIUM', 250000),
  (N'A06', N'己商行', N'HIGH', 15000),
  (N'A07', N'庚基金', N'LOW', 900000),
  (N'A08', N'辛人頭', N'HIGH', 1000)
\g
INSERT INTO hierarchy.transfers (tx_id, from_acct, to_acct, amount, tx_at) VALUES
  (1, N'A01', N'A02', 100000, CAST('2026-06-01 09:00:00 +08:00' AS DATETIMEOFFSET)),
  (2, N'A02', N'A03', 95000, CAST('2026-06-01 09:30:00 +08:00' AS DATETIMEOFFSET)),
  (3, N'A03', N'A01', 90000, CAST('2026-06-01 10:00:00 +08:00' AS DATETIMEOFFSET)),
  (4, N'A04', N'A05', 5000, CAST('2026-06-02 10:00:00 +08:00' AS DATETIMEOFFSET)),
  (5, N'A05', N'A06', 4800, CAST('2026-06-02 11:00:00 +08:00' AS DATETIMEOFFSET)),
  (6, N'A06', N'A08', 4700, CAST('2026-06-02 12:00:00 +08:00' AS DATETIMEOFFSET)),
  (7, N'A08', N'A04', 4600, CAST('2026-06-02 13:00:00 +08:00' AS DATETIMEOFFSET)),
  (8, N'A07', N'A01', 200000, CAST('2026-06-03 09:00:00 +08:00' AS DATETIMEOFFSET)),
  (9, N'A01', N'A05', 30000, CAST('2026-06-04 14:00:00 +08:00' AS DATETIMEOFFSET)),
  (10, N'A05', N'A07', 10000, CAST('2026-06-05 10:00:00 +08:00' AS DATETIMEOFFSET)),
  (11, N'A03', N'A06', 20000, CAST('2026-06-05 11:00:00 +08:00' AS DATETIMEOFFSET)),
  (12, N'A06', N'A03', 19000, CAST('2026-06-06 09:00:00 +08:00' AS DATETIMEOFFSET)),
  (13, N'A01', N'A02', 100000, CAST('2026-06-07 09:00:00 +08:00' AS DATETIMEOFFSET)),
  (14, N'A04', N'A07', 1000, CAST('2026-06-08 16:00:00 +08:00' AS DATETIMEOFFSET)),
  (15, N'A02', N'A03', 50000, CAST('2026-06-08 16:30:00 +08:00' AS DATETIMEOFFSET))
\g
INSERT INTO hierarchy.suppliers (supplier_id, supplier_name, region, is_disrupted) VALUES
  (N'S01', N'晶圓代工A', N'新竹', 0),
  (N'S02', N'封測B', N'高雄', 0),
  (N'S03', N'材料C', N'日本', 1),
  (N'S04', N'化學D', N'韓國', 0),
  (N'S05', N'模組E', N'台中', 0),
  (N'S06', N'組裝F', N'越南', 0),
  (N'S07', N'物流G', N'新加坡', 1),
  (N'S08', N'品牌H', N'台北', 0),
  (N'S09', N'光罩I', N'新竹', 0),
  (N'S10', N'散熱J', N'桃園', 0)
\g
INSERT INTO hierarchy.supply_links (from_supplier, to_supplier, component, lead_days) VALUES
  (N'S03', N'S01', N'光阻劑', 30),
  (N'S04', N'S01', N'特用化學品', 21),
  (N'S09', N'S01', N'光罩', 14),
  (N'S01', N'S02', N'晶圓', 10),
  (N'S02', N'S05', N'晶片', 7),
  (N'S10', N'S05', N'散熱片', 5),
  (N'S05', N'S06', N'模組', 12),
  (N'S07', N'S06', N'海運服務', 3),
  (N'S06', N'S08', N'成品', 9),
  (N'S04', N'S10', N'塗料', 18),
  (N'S03', N'S09', N'石英', 25)
\g
INSERT INTO events.app_events (event_id, user_id, event_type, occurred_at, payload) VALUES
  (1, 1, N'page_view', CAST('2026-06-01 09:00:00 +08:00' AS DATETIMEOFFSET), N'{"page":"/home","device":{"os":"iOS","ver":"18.2"},"utm":{"source":"line","campaign":"summer"}}'),
  (2, 1, N'add_to_cart', CAST('2026-06-01 09:05:00 +08:00' AS DATETIMEOFFSET), N'{"page":"/p/SKU-3C-001","device":{"os":"iOS","ver":"18.2"},"items":[{"sku":"SKU-3C-001","qty":1,"price":2990}]}'),
  (3, 1, N'checkout', CAST('2026-06-01 09:10:00 +08:00' AS DATETIMEOFFSET), N'{"items":[{"sku":"SKU-3C-001","qty":1,"price":2990},{"sku":"SKU-3C-002","qty":1,"price":990}],"coupon":"SUMMER","device":{"os":"iOS","ver":"18.2"}}'),
  (4, 1, N'purchase', CAST('2026-06-01 09:12:00 +08:00' AS DATETIMEOFFSET), N'{"txn":"T-0001","amount":3980,"pay":{"method":"credit_card","installments":3},"tags":["promo","vip"]}'),
  (5, 2, N'page_view', CAST('2026-06-01 10:00:00 +08:00' AS DATETIMEOFFSET), N'{"page":"/home","device":{"os":"Android","ver":"15"},"utm":{"source":"google"}}'),
  (6, 2, N'add_to_cart', CAST('2026-06-01 10:03:00 +08:00' AS DATETIMEOFFSET), N'{"items":[{"sku":"SKU-HA-001","qty":1,"price":3990},{"sku":"SKU-LF-001","qty":2,"price":690}],"device":{"os":"Android","ver":"15"}}'),
  (7, 2, N'error', CAST('2026-06-01 10:04:00 +08:00' AS DATETIMEOFFSET), N'{"code":"PAY_TIMEOUT","message":"付款逾時","retry":true,"device":{"os":"Android","ver":"15"}}'),
  (8, 2, N'purchase', CAST('2026-06-01 10:20:00 +08:00' AS DATETIMEOFFSET), N'{"txn":"T-0002","amount":5370,"pay":{"method":"line_pay"},"tags":["retry"]}'),
  (9, 3, N'page_view', CAST('2026-06-02 20:00:00 +08:00' AS DATETIMEOFFSET), N'{"page":"/category/3C","device":{"os":"Windows"},"utm":null}'),
  (10, 3, N'add_to_cart', CAST('2026-06-02 20:05:00 +08:00' AS DATETIMEOFFSET), N'{"items":[{"sku":"SKU-3C-003","qty":1,"price":3490}],"device":{"os":"Windows"}}'),
  (11, 3, N'page_view', CAST('2026-06-02 20:30:00 +08:00' AS DATETIMEOFFSET), N'{"page":"/cart","device":{"os":"Windows"}}'),
  (12, 4, N'page_view', CAST('2026-06-03 08:00:00 +08:00' AS DATETIMEOFFSET), N'{"page":"/home","device":{"os":"iOS","ver":"17.5"},"tags":[]}'),
  (13, 4, N'search', CAST('2026-06-03 08:01:00 +08:00' AS DATETIMEOFFSET), N'{"keyword":"氣炸鍋","results":3,"device":{"os":"iOS","ver":"17.5"}}'),
  (14, 4, N'add_to_cart', CAST('2026-06-03 08:03:00 +08:00' AS DATETIMEOFFSET), N'{"items":[{"sku":"SKU-HA-001","qty":1,"price":3990}],"device":{"os":"iOS","ver":"17.5"}}'),
  (15, 4, N'purchase', CAST('2026-06-03 08:10:00 +08:00' AS DATETIMEOFFSET), N'{"txn":"T-0003","amount":3990,"pay":{"method":"credit_card","installments":null},"tags":["new_user","promo"]}'),
  (16, 5, N'error', CAST('2026-06-03 23:59:59 +08:00' AS DATETIMEOFFSET), N'{"code":"500","message":"Internal error","device":{}}')
\g
INSERT INTO events.articles (article_id, title, tags, body, published_at) VALUES
  (1, N'PostgreSQL 19 新功能總覽', N'["postgresql","release","sql"]', N'PostgreSQL 19 帶來 SQL/PGQ 圖查詢、效能改進與更多 JSON 函式。', CAST('2026-09-01 10:00:00 +08:00' AS DATETIMEOFFSET)),
  (2, N'Oracle 26ai 向量搜尋入門', N'["oracle","vector","ai"]', N'Oracle AI Database 26ai 內建 VECTOR 型別與 HNSW 索引，支援語意搜尋。', CAST('2026-08-15 09:00:00 +08:00' AS DATETIMEOFFSET)),
  (3, N'JSON 欄位設計的五個陷阱', N'["json","design","postgresql","oracle"]', N'JSONB 與 Oracle 原生 JSON 都很方便，但濫用會讓查詢與約束變得困難。', CAST('2026-07-20 14:00:00 +08:00' AS DATETIMEOFFSET)),
  (4, N'Window Function 實戰', N'["sql","window"]', N'視窗函式可以在不 GROUP BY 的情況下計算排名、累計與移動平均。', CAST('2026-06-30 08:00:00 +08:00' AS DATETIMEOFFSET)),
  (5, N'索引不是萬靈丹', N'["index","performance"]', N'錯誤的索引會拖慢寫入；先看執行計畫再決定。', CAST('2026-06-01 12:00:00 +08:00' AS DATETIMEOFFSET)),
  (6, N'遞迴 CTE 與組織樹', N'["sql","recursive","hierarchy"]', N'WITH RECURSIVE 與 CONNECT BY 都能展開組織樹與 BOM。', CAST('2026-05-10 16:00:00 +08:00' AS DATETIMEOFFSET)),
  (7, N'草稿：尚未分類', N'[]', N'這是一篇沒有標籤的草稿。', NULL),
  (8, N'MATCH_RECOGNIZE 抓股價型態', N'["oracle","pattern","sql"]', N'MATCH_RECOGNIZE 能用正規表示式語法描述連續上漲與 V 型反轉。', CAST('2026-10-01 09:30:00 +08:00' AS DATETIMEOFFSET))
\g
INSERT INTO events.metric_samples (device_id, sampled_at, readings) VALUES
  (N'D01', CAST('2026-06-01 00:00:00 +08:00' AS DATETIMEOFFSET), N'[25.1,60.2,12]'),
  (N'D01', CAST('2026-06-01 01:00:00 +08:00' AS DATETIMEOFFSET), N'[24.8,61,null]'),
  (N'D01', CAST('2026-06-01 02:00:00 +08:00' AS DATETIMEOFFSET), N'[24.5,null,15]'),
  (N'D01', CAST('2026-06-01 03:00:00 +08:00' AS DATETIMEOFFSET), N'[null,null,null]'),
  (N'D01', CAST('2026-06-01 04:00:00 +08:00' AS DATETIMEOFFSET), N'[23.9,63.4,30]'),
  (N'D01', CAST('2026-06-01 05:00:00 +08:00' AS DATETIMEOFFSET), N'[24.2,62.8,28]'),
  (N'D02', CAST('2026-06-01 00:00:00 +08:00' AS DATETIMEOFFSET), N'[30.5,55,40]'),
  (N'D02', CAST('2026-06-01 01:00:00 +08:00' AS DATETIMEOFFSET), N'[31.2,54.1,42]'),
  (N'D02', CAST('2026-06-01 02:00:00 +08:00' AS DATETIMEOFFSET), N'[33.8,50,80]'),
  (N'D02', CAST('2026-06-01 03:00:00 +08:00' AS DATETIMEOFFSET), N'[32,52.5,null]'),
  (N'D02', CAST('2026-06-01 04:00:00 +08:00' AS DATETIMEOFFSET), N'[29.9,56.7,35]'),
  (N'D02', CAST('2026-06-01 05:00:00 +08:00' AS DATETIMEOFFSET), N'[29.5,57,33]')
\g
INSERT INTO events.app_events (event_id, user_id, event_type, occurred_at, payload) VALUES
  (18, 6, N'login_failed', CAST('2026-06-04 02:00:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"203.0.113.7"}'),
  (19, 6, N'login_failed', CAST('2026-06-04 02:01:30 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"203.0.113.7"}'),
  (20, 6, N'login_failed', CAST('2026-06-04 02:03:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"203.0.113.7"}'),
  (21, 6, N'login_failed', CAST('2026-06-04 02:05:10 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"203.0.113.8"}'),
  (22, 6, N'login_failed', CAST('2026-06-04 02:08:45 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"203.0.113.8"}'),
  (23, 6, N'login_failed', CAST('2026-06-04 02:09:59 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"203.0.113.8"}'),
  (25, 7, N'login_failed', CAST('2026-06-04 09:00:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"198.51.100.2"}'),
  (26, 7, N'login_failed', CAST('2026-06-04 09:02:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"198.51.100.2"}'),
  (27, 7, N'login_failed', CAST('2026-06-04 09:03:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"198.51.100.2"}'),
  (28, 7, N'login_failed', CAST('2026-06-04 09:04:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"198.51.100.2"}'),
  (31, 8, N'login_failed', CAST('2026-06-04 12:00:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"192.0.2.10"}'),
  (32, 8, N'login_failed', CAST('2026-06-04 12:04:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"192.0.2.10"}'),
  (33, 8, N'login_failed', CAST('2026-06-04 12:08:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"192.0.2.10"}'),
  (34, 8, N'login_failed', CAST('2026-06-04 12:12:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"192.0.2.10"}'),
  (35, 8, N'login_failed', CAST('2026-06-04 12:16:00 +08:00' AS DATETIMEOFFSET), N'{"reason":"bad_password","ip":"192.0.2.10"}')
\g
INSERT INTO booking.rate_history (rate_id, room_id, nightly_rate, valid_from, valid_to) VALUES
  (14, 2, 2600, CAST('2026-05-01' AS DATE), CAST('2026-08-01' AS DATE)),
  (15, 2, 3000, CAST('2026-08-01' AS DATE), NULL)
\g
update o set total_amount = (select sum(i.qty * i.unit_price - i.discount_amt) from shop.order_items i where i.order_id = o.order_id) from shop.orders o
\g
