# -*- coding: utf-8 -*-
"""解析 chapters/chXX-*.md，抽出每題的 PG／Oracle 原生解 SQL 與實機輸出（逐字，不改寫）。"""
import re, json, glob, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

def blocks(text):
    """回傳 [(lang, body, start_pos)]"""
    out = []
    for m in re.finditer(r"^\x60\x60\x60(\w*)\n(.*?)^\x60\x60\x60\s*$", text, re.S | re.M):
        out.append((m.group(1), m.group(2).rstrip("\n"), m.start()))
    return out

def section(qtext, head):
    m = re.search(r"^#{3,4} " + re.escape(head) + r".*?$", qtext, re.M)
    if not m: return ""
    rest = qtext[m.end():]
    n = re.search(r"^#{2,4} ", rest, re.M)
    return rest[: n.start()] if n else rest

def bullets(txt):
    res = []
    for line in txt.split("\n"):
        if line.startswith("- "):
            res.append(line[2:].strip())
    return res

def parse():
    qs = {}
    chapters = {}
    for f in sorted(glob.glob(os.path.join(ROOT, "chapters", "ch*.md"))):
        ch = int(re.search(r"ch(\d+)", os.path.basename(f)).group(1))
        text = open(f, encoding="utf-8").read()
        title = text.split("\n", 1)[0].lstrip("# ").strip()
        chapters[ch] = {"title": title, "file": os.path.basename(f)}
        parts = re.split(r"^## (Q\d{2,3})\s*[　 ]?(.*)$", text, flags=re.M)
        for i in range(1, len(parts), 3):
            qid, qtitle, body = parts[i], parts[i + 1].strip(), parts[i + 2]
            pg = [b for b in blocks(section(body, "PostgreSQL 19 原生解")) if b[0] == "sql"]
            ora = [b for b in blocks(section(body, "Oracle 26ai 原生解")) if b[0] == "sql"]
            outsec = section(body, "實機驗證輸出")
            outs = [b[1] for b in blocks(outsec) if b[0] in ("text", "")]
            allb = []
            for (lang, b, pos) in blocks(body):
                pre = body[:pos].rstrip("\n").split("\n")
                head = next((l for l in reversed(pre) if l.startswith("###")), "")
                lab = next((l for l in reversed(pre) if l.strip() and not l.startswith("\x60\x60\x60")), "")
                allb.append({"lang": lang, "head": head.lstrip("# ").strip(), "label": lab.strip(), "body": b})
            qs[qid] = {"allb": allb, "id": qid, "ch": ch, "title": qtitle,
                       "pg": pg[0][1] if pg else "", "ora": ora[0][1] if ora else "",
                       "outs": outs, "pain": section(body, "2. ANSI").strip(),
                       "why": bullets(section(body, "4. 原理解析"))}
    return chapters, qs

if __name__ == "__main__":
    chapters, qs = parse()
    json.dump({"chapters": chapters, "qs": qs}, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    import unicodedata
    def w(s): return sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in s)
    for q in qs.values():
        def m(s): 
            L = s.split("\n") if s else []
            return f"{len(L)}x{max([w(l) for l in L] or [0])}"
        print(q["id"], m(q["pg"]), m(q["ora"]), "outs:", [m(o) for o in q["outs"]][:4], "why", len(q["why"]), q["title"][:30])
