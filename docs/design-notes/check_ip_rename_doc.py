#!/usr/bin/env python3
"""自检 docs/design/gta6/06_original_ip_rename.md：
1) 所有表格中表头含“新”/“可选原创”的列，单元格不得含原敏感词（大小写敏感，内部小写 ID 不算）；
2) §6 的 story_cards JSON 可解析、key 与 game/data/story_cards.json 一致、占位符保留、文本无敏感词；
3) §1 标题 / Slogan 行无敏感词。"""
import json, re, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parents[2]
DOC = ROOT / "docs/design/gta6/06_original_ip_rename.md"
SENS = re.compile(r"GTA|Grand Theft|Rockstar|Take-Two|\bVice\b|Leonida|Jason|Lucia|Raul|M[ée]ndez|VCPD|VCIA|Fleeca|Ammu|Sinfrontera|Jack of Hearts|Ocean Beach|Y Hotel|Waxman|Rialto|Venture|Auto World|Quick Spray|Pay.?n.?Spray|Phoenix|Scoop|Salton|Harbor West|Stockyard|Crosstown|Tequesta|Rockridge|Balsero|Washington Beach|Bayside|Little Cuba|Port VC|Big House|Boobie|Dre.?Quan|Brian|Randy|Karim|Nicole|Felipe|Valentina|Andrea|Yasmani|Kozlov|Heder|Hampton|Bautista|Caminos|Duval|Polilla|Only Raw|Schafter|Gellhorn|Lento|Kordell|Gallo|Tomás|罪城|快喷|WASTED|BUSTED")
# 允许出现在“新”列里的说明性片段（指代原名的括注 / 内部 ID），先剔除再查
ALLOW = [r"`[^`]*`", r"（[^）]*(原作|原创名|MVP)[^）]*）"]
lines = DOC.read_text(encoding="utf-8").splitlines()
errs, checked = [], 0
i = 0
while i < len(lines):
    if lines[i].startswith("|") and i + 1 < len(lines) and re.match(r"^\|[-| :]+\|$", lines[i + 1]):
        hdr = [c.strip() for c in lines[i].strip("|").split("|")]
        cols = [k for k, h in enumerate(hdr) if ("新" in h or "可选原创" in h) and "原" not in h.replace("原创", "")]
        j = i + 2
        while j < len(lines) and lines[j].startswith("|"):
            cells = [c.strip() for c in lines[j].strip("|").split("|")]
            for k in cols:
                if k < len(cells):
                    cell = cells[k]
                    for a in ALLOW: cell = re.sub(a, "", cell)
                    checked += 1
                    m = SENS.search(cell)
                    if m: errs.append(f"L{j+1} col '{hdr[k]}': '{m.group(0)}' in {cells[k]!r}")
            j += 1
        i = j
    else:
        i += 1
txt = "\n".join(lines)
blk = re.search(r"## §6.*?```json\n(.*?)```", txt, re.S)
cards = json.loads(blk.group(1))
orig = json.loads((ROOT / "game/data/story_cards.json").read_text(encoding="utf-8"))
if set(cards) != set(orig): errs.append(f"story_cards keys differ: {set(cards) ^ set(orig)}")
for k, c in cards.items():
    if set(c) != set(orig[k]): errs.append(f"{k}: fields differ")
    if c["portrait"] != orig[k]["portrait"]: errs.append(f"{k}: portrait changed")
    for s in [c["title"], *c["lines"]]:
        m = SENS.search(s)
        if m: errs.append(f"story {k}: '{m.group(0)}' in {s!r}")
    if "{towers}" in json.dumps(orig[k], ensure_ascii=False) and "{towers}" not in json.dumps(c, ensure_ascii=False):
        errs.append(f"{k}: lost {{towers}}")
sec1 = re.search(r"### 1.1 标题(.*?)### 1.2", txt, re.S).group(1)
for row in sec1.splitlines():
    if row.startswith("| **主标题") or row.startswith("| 副标题") or "Slogan" in row or "一句话" in row:
        m = SENS.search(row)
        if m: errs.append(f"§1 title row: '{m.group(0)}'")
print(f"checked {checked} new-name cells, {len(cards)} story cards")
if errs:
    print("FAIL"); [print(" -", e) for e in errs]; sys.exit(1)
print("PASS: 新原创名 / 新文案 0 敏感词")
