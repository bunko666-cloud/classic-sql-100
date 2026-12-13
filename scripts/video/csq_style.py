# -*- coding: utf-8 -*-
"""經典 SQL 一百題影片／圖卡共用：jp_style 日系白底編輯風 + 等寬格線繪字（psql 框線字元自繪，CJK 2 格、ASCII 1 格，保證對齊）。"""
import os, sys, json, re, unicodedata
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont
from jp_style import *

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DJV = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
BGS = {BLUE: BLUE_BG, RED: RED_BG, TEAL: TEAL_BG, VIOLET: VIOLET_BG, INK: SLATE_BG}
BOX = {'─':(1,1,0,0),'│':(0,0,1,1),'┌':(0,1,0,1),'┐':(1,0,0,1),'└':(0,1,1,0),'┘':(1,0,1,0),
       '├':(0,1,1,1),'┤':(1,0,1,1),'┬':(1,1,0,1),'┴':(1,1,1,0),'┼':(1,1,1,1)}
KW = set("""SELECT FROM WHERE GROUP BY ORDER HAVING JOIN LEFT RIGHT FULL OUTER INNER CROSS LATERAL APPLY ON AS WITH RECURSIVE
UNION ALL DISTINCT INSERT INTO VALUES UPDATE SET DELETE MERGE USING WHEN MATCHED NOT THEN ELSE END CASE AND OR IN IS NULL
EXISTS OVER PARTITION ROWS RANGE BETWEEN PRECEDING FOLLOWING CURRENT ROW UNBOUNDED FETCH FIRST NEXT ONLY LIMIT OFFSET TIES
KEEP DENSE_RANK LAST RETURNING OLD NEW CONFLICT DO NOTHING FILTER PIVOT UNPIVOT FOR QUALIFY IGNORE NULLS MATCH_RECOGNIZE
PATTERN DEFINE MEASURES PER MATCH ONE AFTER SKIP PAST LOCKED SEARCH DEPTH BREADTH CYCLE CONNECT PRIOR START NOCYCLE
GRAPH_TABLE COLUMNS BEGIN COMMIT ROLLBACK SAVEPOINT DECLARE EXCLUDE GIST CREATE INDEX INCLUDE TABLE SOURCE TARGET
DESC ASC LNNVL JSON_TRANSFORM JSON_TABLE JSON_EXISTS JSON_VALUE REMOVE NOWAIT""".split())

def cw(ch):
    if ch in BOX: return 1
    return 2 if unicodedata.east_asian_width(ch) in "WF" else 1

def wrap_cells(text, maxc):
    out, wrapped = [], False
    for para in text.split("\n"):
        cur, c = "", 0
        for ch in para:
            w = cw(ch)
            if c + w > maxc:
                out.append(cur); cur, c = "", 0; wrapped = True
            cur += ch; c += w
        out.append(cur)
    return out, wrapped

def LH(size, kind): return int(round(size * (1.42 if kind == "sql" else 1.30)))

def unbox(text):
    """單欄 psql 表格（如 QUERY PLAN）只去掉外框與行尾補白，內容逐字保留，避免字級被補白拖小。"""
    ls = text.split("\n")
    if not ls or not ls[0].startswith("┌") or "┬" in ls[0]: return text
    out = []
    for l in ls:
        if l[:1] in "┌└├": continue
        if l.startswith("│"): l = l[1:].rstrip()
        if l.endswith("│"): l = l[:-1].rstrip()
        out.append(l[1:] if l.startswith(" ") else l)
    return "\n".join(out)

def fit(text, w, h, kind, smax=26, smin=13):
    text = unbox(text)
    for allow in (False, True):
        for s in range(smax, smin - 1, -1):
            lines, wr = wrap_cells(text, int(w // (s / 2)))
            if (allow or not wr) and len(lines) * LH(s, kind) <= h:
                return s, lines, False
    s = smin
    lines, _ = wrap_cells(text, int(w // (s / 2)))
    keep = max(1, h // LH(s, kind) - 1)
    return s, lines[:keep] + ["⋯"], True

_ff = {}
def font(path, size, index=0):
    k = (path, size, index)
    if k not in _ff: _ff[k] = ImageFont.truetype(path, size, index=index)
    return _ff[k]

def colors_sql(line, acc):
    cols = [INK] * len(line)
    # strings
    for m in re.finditer(r"'[^']*'", line):
        for i in range(m.start(), m.end()): cols[i] = VIOLET
    ci = None
    q = False
    for i, ch in enumerate(line):
        if ch == "'": q = not q
        if not q and line[i:i+2] == "--": ci = i; break
    for m in re.finditer(r"[A-Za-z_]+", line):
        if (ci is None or m.start() < ci) and m.group(0) in KW and cols[m.start()] == INK:
            for i in range(m.start(), m.end()): cols[i] = acc
    if ci is not None:
        for i in range(ci, len(line)): cols[i] = TEAL
    return cols

def draw_grid(d, x, y, lines, size, kind, acc=BLUE, boxcol=LIGHT):
    cell = size / 2; lh = LH(size, kind)
    fcjk = FM(size, kind == "sql_b"); fd = font(DJV, max(8, int(size * 0.83)))
    bb = fcjk.getbbox("0"); off = (bb[1] + bb[3]) / 2
    for r, line in enumerate(lines):
        cy = y + r * lh + lh / 2
        cols = colors_sql(line, acc) if kind == "sql" else [INK] * len(line)
        c = 0
        for i, ch in enumerate(line):
            w = cw(ch); x0 = x + c * cell
            if ch in BOX:
                L, R, U, D = BOX[ch]; cx = x0 + cell / 2
                if L: d.line([(x0, cy), (cx, cy)], fill=boxcol, width=2)
                if R: d.line([(cx, cy), (x0 + cell, cy)], fill=boxcol, width=2)
                if U: d.line([(cx, cy - lh / 2), (cx, cy)], fill=boxcol, width=2)
                if D: d.line([(cx, cy), (cx, cy + lh / 2)], fill=boxcol, width=2)
            elif ch != " ":
                if w == 1 and ord(ch) > 127:
                    bb2 = fd.getbbox("0"); d.text((x0, cy - (bb2[1] + bb2[3]) / 2), ch, font=fd, fill=cols[i])
                else:
                    d.text((x0, cy - off), ch, font=fcjk, fill=cols[i])
            c += w
    return y + len(lines) * lh

def panel(d, x1, y1, x2, y2, label, text, kind, acc, smax=26, smin=13, note=None):
    """卡片＋標籤＋等寬內容，自動選字級；回傳 (size, truncated)。"""
    card(d, x1, y1, x2, y2, accent=acc, fill="#FFFFFF")
    pill(d, x1 + 22, y1 + 22, label, F(22, True), acc, BGS.get(acc, SLATE_BG), padx=18, pady=5)
    iw, ih = x2 - x1 - 48, y2 - (y1 + 76) - 16
    s, lines, tr = fit(text, iw, ih, kind, smax, smin)
    draw_grid(d, x1 + 24, y1 + 76, lines, s, kind, acc)
    if tr or note:
        t = (note or "") + ("（節錄，完整見 outputs/）" if tr else "")
        d.text((x2 - 24 - d.textlength(t, font=F(18)), y1 + 30), t, font=F(18), fill=LIGHT)
    return s, tr

def best_size(text, w, h, kind, smax=26, smin=13):
    text = unbox(text)
    for s in range(smax, smin - 1, -1):
        lines, wr = wrap_cells(text, int(w // (s / 2)))
        if not wr and len(lines) * LH(s, kind) <= h: return s
    return smin - 1

def load_qs():
    """直接解析 chapters/*.md（不依賴暫存 JSON）。"""
    from parse_chapters import parse
    chapters, qs = parse()
    return {"chapters": {str(k): v for k, v in chapters.items()}, "qs": qs}
