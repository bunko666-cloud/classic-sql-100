# -*- coding: utf-8 -*-
"""《經典 SQL 一百題》部落格三張 1600x900 日系白底編輯風圖卡。事實取自 README／chapters／outputs/parity_*。"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from csq_style import *
from chapter_config import CH
W, H = 1600, 900
OUT = "/home/box/rustboy/blog/static/images/courses/classic-sql-100"; os.makedirs(OUT, exist_ok=True)
FOOT = "Verified 2026-12-13 · rocky2 PostgreSQL 19.0 × Oracle AI Database 26ai Free · 131/131 區塊逐列一致"
ACC = [BLUE, RED, TEAL, VIOLET]
def base(name, tag, col, title, sub, ts=42):
    CUR["n"] = name
    img = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(img); topbar(d, W)
    pill(d, 72, 40, tag, F(20, True), col, BGS[col], padx=22, pady=6)
    b = T(d, (72, 96), title, F(ts, True), INK, maxw=W - 144, maxlines=1)
    T(d, (72, b + 10), sub, F(23), MUTED, maxw=W - 144, maxlines=1)
    footer(d, W, H, FOOT, size=18, m=72); return img, d
# hero
CUR["n"] = "hero"
img = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(img); topbar(d, W)
x = pill(d, 72, 52, "公益免費開源", F(22, True), TEAL, TEAL_BG, padx=22, pady=7)
pill(d, x + 12, 52, "不受限 ANSI 版", F(22, True), VIOLET, VIOLET_BG, padx=22, pady=7)
T(d, (72, 130), "《經典 SQL 一百題》", F(92, True), INK, maxw=W - 144, maxlines=1)
x = 72; y = 262
for txt, col in [("不受限 ANSI 版｜", INK), ("PG 19", BLUE), (" × ", MUTED), ("Oracle 26ai", RED), (" 實戰對照", INK)]:
    d.text((x, y), txt, font=F(44, True), fill=col); x += d.textlength(txt, font=F(44, True))
T(d, (72, 340), "100 題業務實戰，每題同時給出兩大引擎的原生最佳解：寫得更短、跑得更快、併發下也安全。", F(27), MUTED, maxw=W - 144, maxlines=1)
kp = [(TEAL, "公益免費開源", "不收費、無付費牆"), (BLUE, "100 題實機驗證", "rocky2 PG 19.0 × 26ai Free"), (RED, "131/131 逐列一致", "CSV 依標籤逐列比對"), (VIOLET, "10 支分章實戰影片", "＋ 60 秒宣傳片 · 1080p 無配音")]
cw_ = (W - 144 - 3 * 20) // 4
for i, (c, h, t) in enumerate(kp):
    x1 = 72 + i * (cw_ + 20); card(d, x1, 430, x1 + cw_, 650, accent=c)
    T(d, (x1 + 26, 470), h, F(30, True), c, maxw=cw_ - 52, maxlines=2, spacing=8)
    d.line([(x1 + 26, 560), (x1 + 100, 560)], fill=c, width=4)
    T(d, (x1 + 26, 580), t, F(20), INK, maxw=cw_ - 52, maxlines=2, maxbottom=645)
T(d, (72, 690), "github.com/bunko666-cloud/classic-sql-100", FM(30, True), TEAL, maxw=W - 144, maxlines=1)
T(d, (72, 742), "4 套共用 Schema（shop · booking · hierarchy · events）· 25 張表 · 371 列確定性 Seed", F(22), MUTED, maxw=W - 144, maxlines=1)
footer(d, W, H, FOOT, size=18, m=72); img.save(f"{OUT}/hero.png")
# dual-engine-showdown
img, d = base("showdown", "rocky2 實機發現 · 雙引擎原生武器", RED, "PostgreSQL 19 × Oracle 26ai：各自的原生必殺技", "同一個業務問題，兩邊用最順手的原生語法，得到逐列相同的答案", ts=40)
cards = [("Q01 每組最新一筆", "DISTINCT ON (customer_id)", "KEEP (DENSE_RANK LAST ...)", "ORDER BY 尾段即平手規則；26ai 另支援 QUALIFY"),
         ("Q34 合併重疊區間", "range_agg(daterange)", "MATCH_RECOGNIZE (A* B)", "R101 三筆合併成 [7/1,7/7)，三種寫法 6 列一致"),
         ("Q42 × Q57 各自的獨門武器", "EXCLUDE USING gist (... WITH &&)", "GRAPH_TABLE (SQL/PGQ)", "PG 重疊寫入被拒 23P01；Oracle 圖查詢找出 2 個三角循環"),
         ("Q77 × Q88 同步與 NULL 安全", "MERGE ... NOT MATCHED BY SOURCE", "LNNVL(customer_id = 1)", "PG 一句同步新增／更新／停用；Oracle LNNVL 補 OR 展開排重")]
cw2 = (W - 144 - 20) // 2; ch2 = 296
for i, (h, a, b, note) in enumerate(cards):
    x1 = 72 + (i % 2) * (cw2 + 20); y1 = 206 + (i // 2) * (ch2 + 20); c = ACC[i]
    card(d, x1, y1, x1 + cw2, y1 + ch2, accent=c)
    T(d, (x1 + 26, y1 + 28), h, F(26, True), c, maxw=cw2 - 52, maxlines=1)
    for k, (lab, txt, col) in enumerate([("PostgreSQL 19", a, BLUE), ("Oracle 26ai", b, RED)]):
        yy = y1 + 82 + k * 74
        d.rounded_rectangle([x1 + 26, yy, x1 + cw2 - 26, yy + 62], radius=10, fill=BGS[col])
        d.text((x1 + 42, yy + 18), lab, font=F(18, True), fill=col)
        T(d, (x1 + 200, yy + 15), txt, FM(22, True), INK, maxw=cw2 - 250, maxlines=1)
    T(d, (x1 + 26, y1 + 240), note, F(19), MUTED, maxw=cw2 - 52, maxlines=1)
img.save(f"{OUT}/dual-engine-showdown.png")
# roadmap
img, d = base("roadmap", "10 章 × 10 題學習路線", TEAL, "從去重 Top-N 到綜合魔王題：10 章學習路線圖", "每章 10 題、3 道旗艦題配 1 支 1080p 無配音實戰影片（ch01.mp4–ch10.mp4）", ts=40)
gw = (W - 144 - 4 * 14) // 5; gh = 262
for k in range(10):
    c = CH[k + 1]; col = ACC[k % 4]; x1 = 72 + (k % 5) * (gw + 14); y1 = 200 + (k // 5) * (gh + 16)
    card(d, x1, y1, x1 + gw, y1 + gh, accent=col)
    T(d, (x1 + 20, y1 + 24), f"Ch {k+1}", F(24, True), col, maxw=gw - 40, maxlines=1)
    pill(d, x1 + gw - 20 - 108, y1 + 22, f"Q{k*10+1:02d}–{k*10+10:02d}" if k < 9 else "Q91–100", FM(15, True), col, BGS[col], padx=10, pady=4)
    T(d, (x1 + 20, y1 + 70), c["name"].replace("與 Top-N", "與\nTop-N"), F(22, True), INK, maxw=gw - 40, maxlines=2, spacing=6)
    T(d, (x1 + 20, y1 + 150), "精選 " + " · ".join(f["q"] for f in c["fl"]), FM(16, True), MUTED, maxw=gw - 40, maxlines=1)
    T(d, (x1 + 20, y1 + 184), c["schema"], F(16), LIGHT, maxw=gw - 40, maxlines=2, maxbottom=y1 + gh - 6)
sc = [(BLUE, "A shop", "電商交易"), (RED, "B booking", "訂房與排程"), (TEAL, "C hierarchy", "組織／BOM／圖"), (VIOLET, "D events", "JSON 事件")]
fw = (W - 144 - 3 * 14) // 4
for i, (c, a, b) in enumerate(sc):
    x1 = 72 + i * (fw + 14); card(d, x1, 752, x1 + fw, 812, fill=BGS[c], radius=12, border=BORDER)
    d.text((x1 + 20, 768), a, font=FM(20, True), fill=c); ox = x1 + 36 + d.textlength(a, font=FM(20, True)); T(d, (ox, 768), b, F(20), INK, maxw=x1 + fw - 16 - ox, maxlines=1)
img.save(f"{OUT}/10-chapters-roadmap.png")
print("WARN:", len(WARN))
for w in WARN: print("  WARN:", w)
