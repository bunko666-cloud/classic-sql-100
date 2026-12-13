# -*- coding: utf-8 -*-
"""日系白底編輯風共用繪圖工具（Qiita light style）：細頂部色條、四色語意、圓角頂色卡、淺色頁尾。"""
from PIL import Image, ImageDraw, ImageFont

REG = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
BOLD = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
SANS_TC, MONO_TC = 3, 8   # Noto Sans CJK TC / Noto Sans Mono CJK TC (index in .ttc)

BG = "#FFFFFF"; CARD = "#F8FAFC"; BORDER = "#E2E8F0"; INK = "#0F172A"; MUTED = "#475569"; LIGHT = "#94A3B8"
BLUE = "#2563EB"; RED = "#DC2626"; TEAL = "#0D9488"; VIOLET = "#7C3AED"
BLUE_BG = "#EFF6FF"; RED_BG = "#FEF2F2"; TEAL_BG = "#F0FDFA"; VIOLET_BG = "#F5F3FF"; SLATE_BG = "#F1F5F9"
CODE_BG = "#FFFFFF"

WARN = []
CUR = {"n": ""}
_fc = {}

def F(size, bold=False):
    k = ("s", size, bold)
    if k not in _fc:
        f = ImageFont.truetype(BOLD if bold else REG, size, index=SANS_TC)
        assert "TC" in f.getname()[0], f.getname()
        _fc[k] = f
    return _fc[k]

def FM(size, bold=False):
    k = ("m", size, bold)
    if k not in _fc:
        f = ImageFont.truetype(BOLD if bold else REG, size, index=MONO_TC)
        assert "Mono CJK TC" in f.getname()[0], f.getname()
        _fc[k] = f
    return _fc[k]

def wrap_lines(d, text, font, maxw):
    out = []
    for para in text.split("\n"):
        if not para:
            out.append(""); continue
        cur = ""
        for ch in para:
            if d.textlength(cur + ch, font=font) <= maxw:
                cur += ch
            else:
                out.append(cur); cur = ch
        out.append(cur)
    return out

def T(d, xy, text, font, fill, maxw=None, spacing=10, maxlines=None, maxbottom=None):
    """畫文字（自動換行），回傳底部 y；超寬／超行數／超底線會記入 WARN。"""
    x, y = xy
    lines = wrap_lines(d, text, font, maxw) if maxw else text.split("\n")
    if maxlines and len(lines) > maxlines:
        WARN.append(f"{CUR['n']}: '{text[:20]}' wraps to {len(lines)} lines > {maxlines}")
    d.multiline_text((x, y), "\n".join(lines), font=font, fill=fill, spacing=spacing)
    bb = d.multiline_textbbox((x, y), "\n".join(lines), font=font, spacing=spacing)
    if maxbottom and bb[3] > maxbottom:
        WARN.append(f"{CUR['n']}: '{text[:20]}' bottom {bb[3]} > {maxbottom}")
    if maxw:
        for l in lines:
            if d.textlength(l, font=font) > maxw + 1:
                WARN.append(f"{CUR['n']}: '{l[:20]}' too wide")
    return bb[3]

def card(d, x1, y1, x2, y2, accent=None, fill=CARD, radius=18, border=BORDER):
    d.rounded_rectangle([x1, y1, x2, y2], radius=radius, fill=fill, outline=border, width=2)
    if accent:
        d.rounded_rectangle([x1 + 2, y1 + 2, x2 - 2, y1 + 9], radius=4, fill=accent)

def pill(d, x, y, text, font, fg, bg, padx=22, pady=9):
    w = d.textlength(text, font=font)
    h = font.size + pady * 2
    d.rounded_rectangle([x, y, x + w + padx * 2, y + h], radius=h // 2, fill=bg)
    d.text((x + padx, y + pady - 2), text, font=font, fill=fg)
    return x + w + padx * 2

def topbar(d, W):
    seg = W // 4
    for i, col in enumerate([BLUE, RED, TEAL, VIOLET]):
        d.rectangle([i * seg, 0, (i + 1) * seg if i < 3 else W, 10], fill=col)

def footer(d, W, H, left, right="謙哥的實戰基地 ｜ bunko666-cloud.github.io", size=20, m=88):
    d.line([(m, H - 72), (W - m, H - 72)], fill=BORDER, width=2)
    d.text((m, H - 54), left, font=F(size), fill=LIGHT)
    d.text((W - m - d.textlength(right, font=F(size)), H - 54), right, font=F(size), fill=LIGHT)

def code(d, x1, y1, x2, y2, text, accent, size=24, fill=CODE_BG, pad=22, spacing=8, bold=False):
    d.rounded_rectangle([x1, y1, x2, y2], radius=12, fill=fill, outline=BORDER, width=2)
    d.rounded_rectangle([x1, y1 + 10, x1 + 7, y2 - 10], radius=3, fill=accent)
    return T(d, (x1 + pad + 6, y1 + pad - 4), text, FM(size, bold), INK, maxw=x2 - x1 - pad * 2 - 6, spacing=spacing, maxbottom=y2 - 8)
