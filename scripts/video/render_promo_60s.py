# -*- coding: utf-8 -*-
"""《經典 SQL 一百題》60 秒無聲宣傳片（12 張 1920x1080 + ffmpeg xfade）。SQL／輸出逐字取自 chapters/*.md。"""
import os, sys, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from csq_style import *
from chapter_config import CH

W, H = 1920, 1080
SL = "/workspace/classic-sql-100-render/promo"; os.makedirs(SL, exist_ok=True)
OUT = os.path.join(ROOT, "videos", "classic-sql-100-promo-60s.mp4"); os.makedirs(os.path.dirname(OUT), exist_ok=True)
FOOT = "Verified 2026-12-13 · rocky2 PostgreSQL 19.0 × Oracle AI Database 26ai Free · 131/131 區塊逐列一致"
J = load_qs(); QS = J["qs"]
N = 12
def B(q, i, a=None, b=None):
    t = QS[q]["allb"][i]["body"]
    return "\n".join(t.split("\n")[a:b]) if a is not None else t
def frame(n, tag, title, sub, col):
    CUR["n"] = f"promo {n}"
    img = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(img); topbar(d, W)
    pill(d, 88, 50, tag, F(22, True), col, BGS[col], padx=24, pady=8)
    pg = f"{n} / {N}"; d.text((W - 88 - d.textlength(pg, font=F(22, True)), 60), pg, font=F(22, True), fill=LIGHT)
    b = T(d, (88, 122), title, F(48, True), INK, maxw=W - 176, maxlines=1)
    T(d, (88, b + 14), sub, F(26), MUTED, maxw=W - 176, maxlines=1)
    footer(d, W, H, FOOT); return img, d
def save(img, n): img.save(f"{SL}/slide_{n:02d}.png")
def two(d, a, b, y0=262, y1=985, side=None):
    sw = (W - 176 - 28) // 2
    if side is None:
        side = min(best_size(a[1], sw - 48, y1 - y0 - 92, a[2]), best_size(b[1], sw - 48, y1 - y0 - 92, b[2])) >= \
               min(best_size(a[1], W - 224, (y1 - y0 - 24) // 2 - 92, a[2]), best_size(b[1], W - 224, (y1 - y0 - 24) // 2 - 92, b[2]))
    if side:
        panel(d, 88, y0, 88 + sw, y1, a[0], a[1], a[2], a[3], smax=28); panel(d, 88 + sw + 28, y0, W - 88, y1, b[0], b[1], b[2], b[3], smax=28)
    else:
        hh = (y1 - y0 - 24) // 2
        panel(d, 88, y0, W - 88, y0 + hh, a[0], a[1], a[2], a[3], smax=28); panel(d, 88, y0 + hh + 24, W - 88, y1, b[0], b[1], b[2], b[3], smax=28)
def strip(d, text, col, y=None):
    y = y or 880
    card(d, 88, y, W - 88, y + 96, fill=BGS[col], radius=14, border=BORDER)
    T(d, (118, y + 28), text, F(28, True), col, maxw=W - 236, maxlines=1)

# 1 cover
CUR["n"] = "promo 1"
img = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(img); topbar(d, W)
x = pill(d, 88, 64, "公益免費開源", F(24, True), TEAL, TEAL_BG, padx=26, pady=9)
pill(d, x + 14, 64, "不受限 ANSI 版", F(24, True), VIOLET, VIOLET_BG, padx=26, pady=9)
T(d, (88, 170), "《經典 SQL 一百題》", F(112, True), INK, maxw=W - 176, maxlines=1)
x = 88; y = 330
for txt, col in [("100 題業務實戰｜", INK), ("PostgreSQL 19", BLUE), (" × ", MUTED), ("Oracle 26ai Free", RED), (" 原生語法對照", INK)]:
    d.text((x, y), txt, font=F(48, True), fill=col); x += d.textlength(txt, font=F(48, True))
T(d, (88, 420), "打破 ANSI 最小公約數：每題同時給出兩大引擎寫得更短、跑得更快、併發下也安全的原生最佳解。", F(32), MUTED, maxw=1700, maxlines=2)
kp = [(BLUE, "100 / 100", "題全部在 rocky2\n實機跑過"), (RED, "131 / 131", "比對區塊\n雙引擎逐列 MATCH"),
      (TEAL, "4 套", "共用 Schema\n25 張表、371 列 Seed"), (VIOLET, "11 支", "10 支分章實戰影片\n＋ 60 秒宣傳片")]
cw_ = (W - 176 - 72) // 4
for i, (c, big, desc) in enumerate(kp):
    x1 = 88 + i * (cw_ + 24); card(d, x1, 570, x1 + cw_, 850, accent=c)
    T(d, (x1 + 32, 610), big, F(64, True), c, maxw=cw_ - 64, maxlines=1)
    d.line([(x1 + 32, 712), (x1 + 120, 712)], fill=c, width=4)
    T(d, (x1 + 32, 736), desc, F(24), INK, maxw=cw_ - 64, maxlines=2, spacing=10, maxbottom=840)
T(d, (88, 890), "不收費、無付費牆 ｜ github.com/bunko666-cloud/classic-sql-100", F(28, True), TEAL, maxw=W - 176, maxlines=1)
footer(d, W, H, FOOT); save(img, 1)

# 2 mission
img, d = frame(2, "為什麼要「不受限 ANSI」", "只求「哪裡都能跑」的寫法，常常是錯的或慢的", "例：相關子查詢 order_at = (SELECT MAX(...)) 遇到同秒平手，冒出兩列（Q01，雙引擎一致）", RED)
panel(d, 88, 262, 1000, 760, "ANSI 直覺寫法的實機結果（Q01）", B("Q01", 0), "out", RED, smax=28)
pts = [(BLUE, "每題四段式", "業務情境 → ANSI 痛點 → 雙引擎原生最佳解 → 原理解析"), (TEAL, "雙引擎逐列比對", "CSV 依 ### 標籤逐列比對，131 個區塊全部 MATCH、0 錯誤"),
       (VIOLET, "只講實機看到的", "輸出逐字收錄；計畫只列 Buffers／列數，不列耗時")]
for i, (c, h, b) in enumerate(pts):
    y1 = 262 + i * 168; card(d, 1028, y1, W - 88, y1 + 150, accent=c)
    T(d, (1058, y1 + 26), h, F(30, True), c, maxw=740, maxlines=1); T(d, (1058, y1 + 76), b, F(24), INK, maxw=740, maxlines=2, maxbottom=y1 + 146)
strip(d, "原生解：PG 19 一句 DISTINCT ON、Oracle 26ai 一句 KEEP (DENSE_RANK LAST)——每位客戶恰好一列。", BLUE, y=790)
save(img, 2)

# 3 schemas
img, d = frame(3, "4 套共用 Schema 貫穿 100 題", "建一次環境，一路刷完 100 題", "25 張表、371 列確定性 Seed；PG 19 與 Oracle 26ai 兩邊建表腳本都附上", TEAL)
sc = [(BLUE, "A  shop", "電商交易與會員", "customers · products · orders\norder_items · inventory_ledger · promo_rules", "Ch 1 / 2 / 3 / 8 / 9 / 10"),
      (RED, "B  booking", "排程、訂房與歷史價格", "rooms · reservations · rate_history\nuser_logins · stock_ticks · job_queue", "Ch 3 / 4 / 5 / 9"),
      (TEAL, "C  hierarchy", "組織、BOM 與供應鏈圖譜", "employees · bom_edges · accounts\ntransfers · suppliers · supply_links", "Ch 6 / 10"),
      (VIOLET, "D  events", "半結構化 JSON 與全文檢索", "app_events · articles\nmetric_samples", "Ch 7 / 10")]
cw2 = (W - 176 - 24) // 2
for i, (c, nm, desc, tabs, chs) in enumerate(sc):
    x1 = 88 + (i % 2) * (cw2 + 24); y1 = 262 + (i // 2) * 360
    card(d, x1, y1, x1 + cw2, y1 + 336, accent=c)
    d.text((x1 + 32, y1 + 34), nm, font=FM(40, True), fill=c)
    T(d, (x1 + 340, y1 + 40), desc, F(30, True), INK, maxw=cw2 - 380, maxlines=1)
    T(d, (x1 + 32, y1 + 120), tabs, FM(26), INK, maxw=cw2 - 64, maxlines=3, spacing=14, maxbottom=y1 + 260)
    pill(d, x1 + 32, y1 + 260, chs, F(22, True), c, BGS[c], padx=18, pady=6)
save(img, 3)

# 4 Q23
img, d = frame(4, "實機對決 ① 第 3 章 Q23", "PostgreSQL 19 新支援 IGNORE NULLS：向前填補一句搞定", "PG 寫在括號外 LAST_VALUE(x) IGNORE NULLS；Oracle 寫在括號內 LAST_VALUE(x IGNORE NULLS)", BLUE)
two(d, ("PostgreSQL 19", B("Q23", 0), "sql", BLUE), ("Oracle 26ai", B("Q23", 1), "sql", RED), y1=860)
strip(d, "rocky2 實機：PG 19.0 與 Oracle 結果 12 列逐列相同。", TEAL); save(img, 4)
# 5 Q34
img, d = frame(5, "實機對決 ② 第 4 章 Q34", "合併重疊區間：range_agg  vs  MATCH_RECOGNIZE", "PG 把區間聚合成 datemultirange；Oracle 用 PATTERN (A* B) 一路吞併", VIOLET)
two(d, ("PostgreSQL 19：range_agg", B("Q34", 0), "sql", BLUE), ("Oracle 26ai：MATCH_RECOGNIZE", B("Q34", 1), "sql", RED), y1=860)
strip(d, "R101 的 [7/1,7/4)、[7/4,7/6)、[7/5,7/7) 合併成 [7/1,7/7)；三種寫法 6 列逐列相同。", TEAL); save(img, 5)
# 6 Q42
img, d = frame(6, "實機對決 ③ 第 5 章 Q42", "資料層防重複訂房：EXCLUDE USING gist", "同房間 = 且期間 && 重疊的兩筆 CONFIRMED 不得並存；Oracle 沒有排除約束，改用父列 FOR UPDATE 序列化", RED)
two(d, ("PostgreSQL 19：建表時的排除約束", B("Q42", 0), "out", BLUE), ("PostgreSQL 19：重疊寫入被擋下（SQLSTATE 23P01）", B("Q42", 2, 0, 5), "out", BLUE), y1=860, side=False)
strip(d, "Oracle 26ai 父列鎖實機：Q42 rejected 901 · inserted 902 (HOLD) · inserted 903 (CONFIRMED)", RED); save(img, 6)
# 7 Q57
img, d = frame(7, "實機對決 ④ 第 6 章 Q57", "三角循環轉帳：Oracle 26ai GRAPH_TABLE（SQL/PGQ）", "直接畫出 (a)->(b)->(c)->(a)；PG 19 以 WITH RECURSIVE 路徑陣列得到相同結果", TEAL)
two(d, ("Oracle 26ai：GRAPH_TABLE MATCH", B("Q57", 1), "sql", RED), ("PostgreSQL 19 實機輸出", B("Q57", 2), "out", BLUE), y1=860, side=True)
strip(d, "兩個三角形 A01-A02-A03、A01-A05-A07，雙引擎一致。", TEAL); save(img, 7)
# 8 Q72
img, d = frame(8, "實機對決 ⑤ 第 8 章 Q72", "RETURNING OLD / NEW：一句取回異動前後值", "PG 18+ RETURNING old.*, new.*；Oracle 23ai/26ai RETURNING OLD ... NEW ... INTO", BLUE)
two(d, ("PostgreSQL 19", B("Q72", 0), "sql", BLUE), ("Oracle 26ai 實機輸出", B("Q72", 3), "out", RED), y1=860, side=True)
strip(d, "實機 stock 80 → 77，delta −3，雙引擎相同。", TEAL); save(img, 8)
# 9 Q99
img, d = frame(9, "實機對決 ⑥ 第 10 章 Q99", "慢查詢重寫：5 個關聯子查詢 → 單趟 CTE + RANK()", "PG EXPLAIN (ANALYZE, BUFFERS)，刻意不印耗時，只看讀了多少頁", VIOLET)
two(d, ("改寫前", B("Q99", 7, 0, 8), "out", RED), ("改寫後", B("Q99", 7, 29, 36), "out", TEAL), y1=760, side=False)
x = 88
for txt, col, sz in [("shared hit = ", MUTED, 56), ("225", RED, 96), ("  →  ", MUTED, 72), ("1", TEAL, 96), ("　改寫前後雙引擎都是 11 列、完全相同", INK, 30)]:
    bb = d.textbbox((0, 0), txt, font=F(sz, True)); d.text((x, 930 - bb[3]), txt, font=F(sz, True), fill=col); x += d.textlength(txt, font=F(sz, True))
save(img, 9)
# 10 Q100
img, d = frame(10, "終極魔王 第 10 章 Q100", "單句儀表板：營收、MoM、Top 3 JSON 一列搞定", "PG FILTER + jsonb_agg；Oracle CASE + JSON_ARRAYAGG——兩邊 JSON 文字逐字一致", RED)
panel(d, 88, 262, W - 88, 860, "Oracle 26ai Free 實機輸出（與 PG 19.0 一列一致）", B("Q100", 3), "out", RED, smax=28)
strip(d, "6 月營收 32,310，上月 12,711，MoM +154.2%；YoY = NULL（Seed 沒有 2025 年資料）才是正確答案。", TEAL); save(img, 10)
# 11 roadmap
img, d = frame(11, "10 章 × 10 題 ＋ 11 支影片", "從去重 Top-N 一路打到綜合魔王題", "每章一支 1080p 無配音實戰精華影片：3 道旗艦題的雙引擎原生解並排＋實機輸出", TEAL)
ACC = [BLUE, RED, TEAL, VIOLET]
gw = (W - 176 - 4 * 20) // 5
for k in range(10):
    c = CH[k + 1]; col = ACC[k % 4]; x1 = 88 + (k % 5) * (gw + 20); y1 = 262 + (k // 5) * 340
    card(d, x1, y1, x1 + gw, y1 + 316, accent=col)
    T(d, (x1 + 26, y1 + 30), f"第 {k+1} 章", F(26, True), col, maxw=gw - 52, maxlines=1)
    pill(d, x1 + gw - 26 - 150, y1 + 26, f"Q{k*10+1:02d}–{k*10+10:02d}" if k < 9 else "Q91–100", FM(20, True), col, BGS[col], padx=12, pady=5)
    T(d, (x1 + 26, y1 + 84), c["name"], F(30, True), INK, maxw=gw - 52, maxlines=2, spacing=8)
    T(d, (x1 + 26, y1 + 196), "精選 " + " · ".join(f["q"] for f in c["fl"]), FM(22, True), MUTED, maxw=gw - 52, maxlines=1)
    T(d, (x1 + 26, y1 + 246), f"ch{k+1:02d}.mp4", FM(22), col, maxw=gw - 52, maxlines=1)
save(img, 11)
# 12 CTA
img, d = frame(12, "100% FREE & OPEN SOURCE", "完全免費公益開源：不收費、無付費牆", "100 題題解、雙引擎腳本、實機輸出與比對紀錄全部公開，歡迎自由學習、轉載與改作", TEAL)
card(d, 88, 264, W - 88, 454, accent=TEAL, fill=TEAL_BG, border="#99F6E4")
T(d, (128, 300), "GitHub 開源專案", F(28, True), TEAL, maxw=600, maxlines=1)
T(d, (128, 352), "github.com/bunko666-cloud/classic-sql-100", FM(52, True), INK, maxw=W - 256, maxlines=1)
inc = [(BLUE, "10 章題解", "chapters/ch01–ch10\n每題四段式 Markdown"), (RED, "雙引擎腳本", "schema/pg19 · schema/ora26ai\nchapters/chXX_*.sql"), (VIOLET, "實機輸出", "outputs/*.out\noutputs/parity_*.txt")]
iw = (W - 176 - 48) // 3
for i, (c, h, b) in enumerate(inc):
    x1 = 88 + i * (iw + 24); card(d, x1, 490, x1 + iw, 770, accent=c)
    T(d, (x1 + 30, 530), h, F(32, True), c, maxw=iw - 60, maxlines=1)
    T(d, (x1 + 30, 596), b, FM(26), INK, maxw=iw - 60, maxlines=3, spacing=16, maxbottom=760)
card(d, 88, 800, W - 88, 960, fill=SLATE_BG, radius=18)
T(d, (128, 830), "課程介紹頁（含 10 支分章實戰影片）", F(26, True), MUTED, maxw=800, maxlines=1)
T(d, (128, 880), "bunko666-cloud.github.io/courses/classic-sql-100/", FM(36, True), VIOLET, maxw=W - 256, maxlines=1)
save(img, 12)
print("WARN:", len(WARN))
for w in WARN: print("  WARN:", w)
if "--no-video" in sys.argv: sys.exit(0)
X = 0.8; D = (60 + (N - 1) * X) / N
cmd = ["nice", "-n", "10", "ffmpeg", "-y", "-hide_banner", "-loglevel", "error"]
for i in range(1, N + 1): cmd += ["-framerate", "30", "-loop", "1", "-t", f"{D:.3f}", "-i", f"{SL}/slide_{i:02d}.png"]
fc = []; prev = "[0:v]"
for i in range(1, N):
    fc.append(f"{prev}[{i}:v]xfade=transition=fade:duration={X}:offset={i*(D-X):.3f}[v{i}]"); prev = f"[v{i}]"
total = N * D - (N - 1) * X
fc.append(f"{prev}fade=t=in:st=0:d=0.4,fade=t=out:st={total-0.6:.3f}:d=0.6,format=yuv420p[vout]")
cmd += ["-filter_complex", ";".join(fc), "-map", "[vout]", "-r", "30", "-c:v", "libx264", "-preset", "medium", "-crf", "18",
        "-pix_fmt", "yuv420p", "-an", "-movflags", "+faststart", "-threads", "4", OUT]
subprocess.check_call(cmd); print("OK", OUT, f"{total:.2f}s")
