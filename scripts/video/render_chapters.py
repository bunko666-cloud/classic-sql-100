# -*- coding: utf-8 -*-
"""10 支分章實戰精華影片（1920x1080、無聲、日系白底編輯風）。SQL 與輸出逐字取自 chapters/*.md。
用法：python3 render_chapters.py [章號...] [--no-video]；投影片暫存 /workspace/classic-sql-100-render/chXX/。"""
import os, sys, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from csq_style import *
from chapter_config import CH

W, H = 1920, 1080
RENDER = "/workspace/classic-sql-100-render"
OUTDIR = os.path.join(ROOT, "videos")
FOOT = "Verified 2026-12-13 · rocky2 PostgreSQL 19.0 × Oracle AI Database 26ai Free · 131/131 區塊逐列一致"
ACC = [BLUE, RED, TEAL, VIOLET]
J = load_qs(); QS = J["qs"]; CHS = J["chapters"]
PAR = {1: 15, 2: 12, 3: 13, 4: 13, 5: 12, 6: 14, 7: 10, 8: 11, 9: 15, 10: 16}  # outputs/parity_*.txt 各章 MATCH 區塊數
N = 10

def frame(n, tag, title, sub, acc, chn):
    CUR["n"] = f"ch{chn:02d} slide {n}"
    img = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(img); topbar(d, W)
    pill(d, 88, 50, tag, F(22, True), acc, BGS[acc], padx=24, pady=8)
    pg = f"第 {chn} 章 · {n} / {N}"
    d.text((W - 88 - d.textlength(pg, font=F(22, True)), 60), pg, font=F(22, True), fill=LIGHT)
    b = T(d, (88, 122), title, F(46, True), INK, maxw=W - 176, maxlines=1)
    T(d, (88, b + 12), sub, F(26), MUTED, maxw=W - 176, maxlines=1)
    footer(d, W, H, FOOT)
    return img, d

def qr(chn): return f"Q{(chn-1)*10+1:02d}–Q{chn*10:02d}" if chn < 10 else "Q91–Q100"
def qids(chn): return [f"Q{i:02d}" if i < 100 else "Q100" for i in range((chn-1)*10+1, chn*10+1)]
def blk(q, i, a=None, b=None):
    body = QS[q]["allb"][i]["body"]
    if a is not None: body = "\n".join(body.split("\n")[a:b])
    return body, QS[q]["allb"][i]["lang"]

def render(chn, video=True):
    c = CH[chn]; acc = ACC[(chn - 1) % 4]; out = f"{RENDER}/ch{chn:02d}"; os.makedirs(out, exist_ok=True)
    slides = []
    def save(img, n):
        pth = f"{out}/slide_{n:02d}.png"; img.save(pth); slides.append(pth)
    # 1 cover
    CUR["n"] = f"ch{chn:02d} slide 1"
    img = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(img); topbar(d, W)
    x = pill(d, 88, 64, "公益免費開源", F(24, True), TEAL, TEAL_BG, padx=26, pady=9)
    x = pill(d, x + 14, 64, "經典 SQL 一百題（不受限 ANSI 版）", F(24, True), VIOLET, VIOLET_BG, padx=26, pady=9)
    d.text((88, 160), f"第 {chn} 章", font=F(60, True), fill=acc)
    T(d, (88, 250), c["name"], F(96, True), INK, maxw=W - 176, maxlines=1)
    xx = 88; y = 390
    for txt, col in [(qr(chn) + "｜", INK), ("PostgreSQL 19", BLUE), (" × ", MUTED), ("Oracle 26ai Free", RED)]:
        d.text((xx, y), txt, font=F(44, True), fill=col); xx += d.textlength(txt, font=F(44, True))
    T(d, (88, 470), c["theme"], F(32), MUTED, maxw=W - 176, maxlines=1)
    kp = [(BLUE, "Schema", c["schema"]), (RED, "本片精選 3 題", "　".join(f["q"] for f in c["fl"])),
          (TEAL, "雙引擎逐列比對", f"本章 {PAR[chn]} 個區塊 MATCH"), (VIOLET, "影片形式", "1080p 無配音 · 約 2 分鐘")]
    cw_ = (W - 176 - 3 * 24) // 4
    for i, (cc, h, t) in enumerate(kp):
        x1 = 88 + i * (cw_ + 24); card(d, x1, 580, x1 + cw_, 840, accent=cc)
        T(d, (x1 + 30, 620), h, F(28, True), cc, maxw=cw_ - 60, maxlines=1)
        T(d, (x1 + 30, 690), t, F(30, True), INK, maxw=cw_ - 60, maxlines=2, maxbottom=830)
    T(d, (88, 890), "github.com/bunko666-cloud/classic-sql-100 ｜ chapters/" + CHS[str(chn)]["file"], FM(26, True), TEAL, maxw=W - 176, maxlines=1)
    footer(d, W, H, FOOT); save(img, 1)
    # 2 map
    img, d = frame(2, "本章 10 題地圖", f"第 {chn} 章：{c['name']}（{qr(chn)}）", "★ 為本片示範的旗艦題；全部 10 題的完整題解與實機輸出都在 GitHub", acc, chn)
    fls = [f["q"] for f in c["fl"]]
    gw = (W - 176 - 24) // 2; gh = 128
    for k, q in enumerate(qids(chn)):
        x1 = 88 + (k // 5) * (gw + 24); y1 = 262 + (k % 5) * (gh + 14)
        star = q in fls
        card(d, x1, y1, x1 + gw, y1 + gh, fill=BGS[acc] if star else CARD, radius=14, border=acc if star else BORDER)
        d.text((x1 + 26, y1 + 26), q, font=FM(34, True), fill=acc if star else MUTED)
        T(d, (x1 + 140, y1 + 22), QS[q]["title"], F(26, star), INK, maxw=gw - 170 - (90 if star else 0), maxlines=2, spacing=8, maxbottom=y1 + gh - 6)
        if star: pill(d, x1 + gw - 100, y1 + 44, "★ 精選", F(18, True), "#FFFFFF", acc, padx=12, pady=5)
    save(img, 2)
    # 3-8 flagships
    for j, f in enumerate(c["fl"]):
        q = f["q"]; title = f"{q}　{QS[q]['title']}"
        n = 3 + j * 2
        img, d = frame(n, f"旗艦題 {j+1} / 3 · 原生寫法並排", title, f"PostgreSQL 19：{f['vs'][0]}　×　Oracle 26ai：{f['vs'][1]}", acc, chn)
        pg, _ = blk(q, f["A"][0]); ora, _ = blk(q, f["A"][1])
        y0, y1 = 262, 985
        sw = (W - 176 - 28) // 2
        s_side = min(best_size(pg, sw - 48, y1 - y0 - 92, "sql"), best_size(ora, sw - 48, y1 - y0 - 92, "sql"))
        hh = (y1 - y0 - 24) // 2
        s_stack = min(best_size(pg, W - 176 - 48, hh - 92, "sql"), best_size(ora, W - 176 - 48, hh - 92, "sql"))
        if s_side >= s_stack:
            panel(d, 88, y0, 88 + sw, y1, "PostgreSQL 19 原生解", pg, "sql", BLUE, smax=24)
            panel(d, 88 + sw + 28, y0, W - 88, y1, "Oracle 26ai 原生解", ora, "sql", RED, smax=24)
        else:
            panel(d, 88, y0, W - 88, y0 + hh, "PostgreSQL 19 原生解", pg, "sql", BLUE, smax=24)
            panel(d, 88, y0 + hh + 24, W - 88, y1, "Oracle 26ai 原生解", ora, "sql", RED, smax=24)
        save(img, n)
        # B
        img, d = frame(n + 1, f"旗艦題 {j+1} / 3 · rocky2 實機輸出", title, "以下輸出逐字取自 chapters/ 題解（rocky2 實機原樣擷取，雙引擎逐列比對 MATCH）", acc, chn)
        bs = [(blk(q, *(b[0:1] + tuple(b[2:4])))[0] if len(b) > 2 else blk(q, b[0])[0], b[1], blk(q, b[0])[1]) for b in f["B"]]
        y0, y1 = 262, 790
        cols = [RED if lab.startswith("Oracle") else BLUE if ("PostgreSQL" in lab or "PG" in lab) else VIOLET for _, lab, _ in bs]
        if len(bs) == 1:
            t, lab, lg = bs[0]; panel(d, 88, y0, W - 88, y1, lab, t, "sql" if lg == "sql" else "out", cols[0], smax=26)
        else:
            sw = (W - 176 - 28) // 2; hh = (y1 - y0 - 20) // 2
            kind = ["sql" if lg == "sql" else "out" for _, _, lg in bs]
            s_side = min(best_size(bs[k][0], sw - 48, y1 - y0 - 92, kind[k]) for k in range(2))
            s_stack = min(best_size(bs[k][0], W - 176 - 48, hh - 92, kind[k]) for k in range(2))
            if s_side >= s_stack:
                panel(d, 88, y0, 88 + sw, y1, bs[0][1], bs[0][0], kind[0], cols[0], smax=24)
                panel(d, 88 + sw + 28, y0, W - 88, y1, bs[1][1], bs[1][0], kind[1], cols[1], smax=24)
            else:
                panel(d, 88, y0, W - 88, y0 + hh, bs[0][1], bs[0][0], kind[0], cols[0], smax=24)
                panel(d, 88, y0 + hh + 20, W - 88, y1, bs[1][1], bs[1][0], kind[1], cols[1], smax=24)
        hw = (W - 176 - 24) // 2
        for k, (cc, h, t) in enumerate([(TEAL, "工程重點", f["tip"]), (RED, "踩雷提醒", f["pit"])]):
            x1 = 88 + k * (hw + 24); card(d, x1, 812, x1 + hw, 985, accent=cc, fill=BGS[cc])
            T(d, (x1 + 28, 836), h, F(26, True), cc, maxw=hw - 56, maxlines=1)
            T(d, (x1 + 28, 880), t, F(25), INK, maxw=hw - 56, maxlines=3, spacing=8, maxbottom=980)
        save(img, n + 1)
    # 9 scorecard
    img, d = frame(9, "本章雙引擎記分板", f"第 {chn} 章實機觀察：各自的原生必殺技", f"本章 {PAR[chn]} 個共同結果區塊雙引擎逐列 MATCH（outputs/parity_*.txt）", acc, chn)
    hw = (W - 176 - 28) // 2
    for k, (cc, h, items) in enumerate([(BLUE, "PostgreSQL 19 強項", c["pg"]), (RED, "Oracle 26ai Free 強項", c["ora"])]):
        x1 = 88 + k * (hw + 28); card(d, x1, 262, x1 + hw, 860, accent=cc)
        T(d, (x1 + 36, 300), h, F(36, True), cc, maxw=hw - 72, maxlines=1)
        for i, it in enumerate(items):
            yy = 400 + i * 150
            d.ellipse([x1 + 40, yy + 12, x1 + 60, yy + 32], fill=cc)
            T(d, (x1 + 80, yy), it, F(30, True), INK, maxw=hw - 120, maxlines=2, spacing=10, maxbottom=yy + 140)
    card(d, 88, 884, W - 88, 975, fill=TEAL_BG, radius=14, border="#99F6E4")
    T(d, (118, 908), "不是誰贏誰輸：同一個業務問題，兩個引擎用各自最順手的原生語法，得到逐列相同的答案。", F(28, True), TEAL, maxw=W - 236, maxlines=1)
    save(img, 9)
    # 10 CTA
    img, d = frame(10, "100% FREE & OPEN SOURCE", "完整 10 題題解、腳本與實機輸出都在 GitHub", "公益開源・完全免費：歡迎自由學習、轉載與改作（請註明出處）", acc, chn)
    card(d, 88, 262, W - 88, 452, accent=TEAL, fill=TEAL_BG, border="#99F6E4")
    T(d, (128, 296), "GitHub 開源專案", F(28, True), TEAL, maxw=600, maxlines=1)
    T(d, (128, 348), "github.com/bunko666-cloud/classic-sql-100", FM(52, True), INK, maxw=W - 256, maxlines=1)
    f_ = CHS[str(chn)]["file"]
    inc = [(BLUE, "本章題解", f"chapters/{f_}"), (RED, "雙引擎腳本", f"chapters/ch{chn:02d}_pg19.sql\nchapters/ch{chn:02d}_ora26ai.sql"),
           (VIOLET, "實機輸出", f"outputs/ch{chn:02d}_pg19.out\noutputs/ch{chn:02d}_ora26ai.out")]
    iw = (W - 176 - 48) // 3
    for i, (cc, h, b) in enumerate(inc):
        x1 = 88 + i * (iw + 24); card(d, x1, 482, x1 + iw, 700, accent=cc)
        T(d, (x1 + 30, 518), h, F(30, True), cc, maxw=iw - 60, maxlines=1)
        T(d, (x1 + 30, 580), b, FM(22), INK, maxw=iw - 60, maxlines=3, spacing=14, maxbottom=690)
    card(d, 88, 730, W - 88, 975, fill=SLATE_BG, radius=18)
    if chn < 10:
        nc = CH[chn + 1]
        T(d, (128, 766), "下一章預告", F(28, True), MUTED, maxw=600, maxlines=1)
        T(d, (128, 820), f"第 {chn+1} 章　{nc['name']}（{qr(chn+1)}）", F(48, True), ACC[chn % 4], maxw=W - 256, maxlines=1)
        T(d, (128, 900), "旗艦題：" + "　".join(f"{x['q']} {QS[x['q']]['title']}" for x in nc["fl"][:2]), F(24), INK, maxw=W - 256, maxlines=1)
    else:
        T(d, (128, 766), "全 100 題完結", F(28, True), MUTED, maxw=600, maxlines=1)
        T(d, (128, 820), "100 / 100 題實機驗證 · 131 / 131 區塊逐列一致", F(48, True), VIOLET, maxw=W - 256, maxlines=1)
        T(d, (128, 900), "課程介紹頁：bunko666-cloud.github.io/courses/classic-sql-100/", FM(26, True), TEAL, maxw=W - 256, maxlines=1)
    save(img, 10)
    if not video: return
    durs = [10, 13] + [15] * 6 + [13, 10]; X = 0.8
    mp4 = f"{OUTDIR}/ch{chn:02d}.mp4"; os.makedirs(OUTDIR, exist_ok=True)
    cmd = ["nice", "-n", "10", "ffmpeg", "-y", "-hide_banner", "-loglevel", "error"]
    for pth, du in zip(slides, durs): cmd += ["-framerate", "30", "-loop", "1", "-t", f"{du}", "-i", pth]
    fc = []; prev = "[0:v]"; off = 0
    for i in range(1, len(slides)):
        off += durs[i - 1] - X
        fc.append(f"{prev}[{i}:v]xfade=transition=fade:duration={X}:offset={off:.3f}[v{i}]"); prev = f"[v{i}]"
    total = sum(durs) - (len(slides) - 1) * X
    fc.append(f"{prev}fade=t=in:st=0:d=0.4,fade=t=out:st={total-0.6:.3f}:d=0.6,format=yuv420p[vout]")
    cmd += ["-filter_complex", ";".join(fc), "-map", "[vout]", "-r", "30", "-c:v", "libx264", "-preset", "medium", "-crf", "18",
            "-pix_fmt", "yuv420p", "-an", "-movflags", "+faststart", "-threads", "4", mp4]
    subprocess.check_call(cmd); print("OK", mp4, f"{total:.1f}s")

if __name__ == "__main__":
    chs = [int(a) for a in sys.argv[1:] if a.isdigit()] or list(range(1, 11))
    for chn in chs: render(chn, "--no-video" not in sys.argv)
    print("WARN:", len(WARN))
    for w in WARN: print("  WARN:", w)
