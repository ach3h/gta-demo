#!/usr/bin/env python3
"""GTA 6 改编策划文档一致性检查（在仓库根目录运行）。

python3 docs/design-notes/check_gta6_design.py

检查项：
 1. vice_city_ascii.txt 恰好 80×80。
 2. gen_vice_city_map.py --check 全部通过（地图自身拓扑/地标一致性）。
 3. docs/design/gta6/01–04 中每个 `ID` 后紧跟的坐标（`x a–b, y c–d` 或 `(x, y)`）
    与 vice_city_entities.json 完全一致（地标的单点 = 入口点）。
 4. 03 文档 §2–§9（Vice City 任务）中出现的所有坐标都能在 01 数据中找到
    （矩形 = 某个地标/区域/道路/集装箱；单点 = 某个点位/入口/集装箱格，或落在被引用的矩形内）。
 5. 03 §10 飞行任务表与 docs/research/gta6/03-missions-ground.md §2.1/§2.2 条数、编号、名称一致。
 6. 03 核心任务章节顺序为 M1 → M5 → M4 → M7 → M3 → M8 → M6 → M10。
任何一项失败退出码 1。
"""
import json, re, subprocess, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
NOTES = ROOT / "docs/design-notes"
GTA6 = ROOT / "docs/design/gta6"
RESEARCH = ROOT / "docs/research/gta6/03-missions-ground.md"
DASH = "[–-]"
RECT_RE = re.compile(rf"x (\d+){DASH}(\d+), y (\d+){DASH}(\d+)")
PT_RE = re.compile(r"\((\d+), ?(\d+)\)")
ID_RE = re.compile(r"`([A-Z][A-Z0-9_]{1,})`")

fails = []
def ok(msg): print("  [OK]", msg)
def bad(msg): fails.append(msg); print("  [FAIL]", msg)

data = json.loads((NOTES / "vice_city_entities.json").read_text())
rects, points = {}, {}
for l in data["landmarks"]:
    rects[l["id"]] = tuple(l["rect"]); points[l["id"]] = tuple(l["entry"])
for z in data["zones"]: rects[z["id"]] = tuple(z["rect"])
for r in data["roads"]: rects[r["id"]] = tuple(r["rect"])
for c in data["containers"]: rects[c["id"]] = tuple(c["rect"])
for p in data["points"]: points[p["id"]] = tuple(p["xy"])
all_rects = set(rects.values())
all_points = set(points.values()) | {(x, y) for r in data["containers"] for x in range(r["rect"][0], r["rect"][2] + 1) for y in [r["rect"][1]]}

# 1. ASCII 尺寸 + 未手改
DRIVABLE = set(".,:L_XDs%zh")
print("1. ASCII 地图")
lines = (NOTES / "vice_city_ascii.txt").read_text().rstrip("\n").split("\n")
rows = [l[4:] for l in lines if re.match(r"^\d\d  ", l)]
grid = rows
if len(rows) == 80 and all(len(r) == 80 for r in rows):
    ok(f"vice_city_ascii.txt = {len(rows[0])}×{len(rows)}")
else:
    bad(f"ASCII 尺寸 {len(rows[0]) if rows else 0}×{len(rows)}")

print("2. gen_vice_city_map.py --check")
p = subprocess.run([sys.executable, str(NOTES / "gen_vice_city_map.py"), "--check"], capture_output=True, text=True, cwd=ROOT)
n_ok = p.stdout.count("[OK]")
(ok if p.returncode == 0 else bad)(f"退出码 {p.returncode}，{n_ok} 项 [OK]")

# 3. ID 绑定坐标
print("3. 文档中 `ID` 绑定坐标 ↔ vice_city_entities.json")
checked = 0
for f in sorted(GTA6.glob("0[1-4]_*.md")):
    for ln, line in enumerate(f.read_text().split("\n"), 1):
        ids = list(ID_RE.finditer(line))
        for i, m in enumerate(ids):
            ident = m.group(1)
            if ident not in rects and ident not in points:
                continue
            end = ids[i + 1].start() if i + 1 < len(ids) else len(line)
            seg = line[m.end():end]
            # 只取紧跟 ID 的坐标（ID 后 12 个字符内出现）
            mr = RECT_RE.search(seg); mp = PT_RE.search(seg)
            if mr and mr.start() <= 12:
                got = tuple(int(g) for g in (mr.group(1), mr.group(3), mr.group(2), mr.group(4)))
                checked += 1
                if rects.get(ident) != got:
                    bad(f"{f.name}:{ln} `{ident}` 矩形 {got} ≠ 数据 {rects.get(ident)}")
                # 矩形后若紧跟“入口 (x, y)”也核对
                me = re.search(r"入口 \((\d+), ?(\d+)\)", seg)
                if me:
                    checked += 1
                    if points.get(ident) != (int(me.group(1)), int(me.group(2))):
                        bad(f"{f.name}:{ln} `{ident}` 入口 {me.groups()} ≠ 数据 {points.get(ident)}")
            elif mp and mp.start() <= 12:
                got = (int(mp.group(1)), int(mp.group(2)))
                checked += 1
                if points.get(ident) != got:
                    bad(f"{f.name}:{ln} `{ident}` 点 {got} ≠ 数据 {points.get(ident)}")
if not [x for x in fails if "≠ 数据" in x]:
    ok(f"{checked} 处 ID 绑定坐标全部一致")

# 4. 03 §2–§9 所有坐标可溯源
print("4. 03 文档 Vice City 任务坐标可溯源")
t03 = (GTA6 / "03_ground_missions_spec.md").read_text()
sec = re.split(r"\n(?=## \d+\. )", t03)
vice = "\n".join(s for s in sec if re.match(r"## ([2-9])\. ", s))
# M1 的 G2 版（gta6_m1_vc 列 / JSON）也属于 Vice City
m1 = next(s for s in sec if s.startswith("## 1. "))
vice_m1 = "\n".join(l.split("|")[3] if l.count("|") >= 4 else "" for l in m1.split("\n") if l.startswith("|"))
n4 = 0
for label, txt in (("§2–§9", vice), ("§1 gta6_m1_vc 列", vice_m1)):
    for ln in txt.split("\n"):
        if "HW" in ln and label == "§2–§9":
            continue  # 明确标注 Harbor West 坐标的行不属于 Vice City
        for mr in RECT_RE.finditer(ln):
            r = tuple(int(g) for g in (mr.group(1), mr.group(3), mr.group(2), mr.group(4))); n4 += 1
            if r not in all_rects: bad(f"03 {label} 矩形 {r} 不在 01 数据中：{ln.strip()[:80]}")
        for mp in PT_RE.finditer(ln):
            pt = (int(mp.group(1)), int(mp.group(2))); n4 += 1
            inside = any(a <= pt[0] <= c and b <= pt[1] <= d for a, b, c, d in all_rects if (c - a) < 30 and (d - b) < 30)
            near_container = any(c["rect"][0] - 1 <= pt[0] <= c["rect"][2] + 1 and c["rect"][1] - 1 <= pt[1] <= c["rect"][3] + 1
                                 and grid[pt[1]][pt[0]] in DRIVABLE for c in data["containers"])  # 集装箱门外出车格
            if pt not in all_points and not inside and not near_container:
                bad(f"03 {label} 点 {pt} 不在 01 数据中：{ln.strip()[:80]}")
if not [x for x in fails if "不在 01 数据中" in x]:
    ok(f"{n4} 处坐标全部可在 01 数据中找到")

# 4b. M1（G1）Harbor West 坐标：落在 Harbor West 地图的可通行格上
print("4b. 03 §1 Harbor West 坐标（对照 docs/design-notes/map_ascii.txt）")
hw = [l[4:] for l in (NOTES / "map_ascii.txt").read_text().split("\n") if re.match(r"^\d\d  ", l)]
HW_OPEN = set(".,:L_XDs%@vM")  # M = 任务触发点（人行道上）
nhw = 0
for ln in m1.split("\n"):
    for m in re.finditer(r"HW \((\d+), ?(\d+)\)((?:、\((\d+), ?(\d+)\))*)", ln):
        pts = [(int(m.group(1)), int(m.group(2)))] + [(int(a), int(b)) for a, b in re.findall(r"\((\d+), ?(\d+)\)", m.group(3))]
        for x, y in pts:
            nhw += 1
            if hw[y][x] not in HW_OPEN: bad(f"HW ({x},{y}) 是 '{hw[y][x]}'，不可通行")
    for m in re.finditer(rf"HW (?:警局停车场 )?x (\d+){DASH}(\d+), y (\d+){DASH}(\d+)", ln):
        x0, x1, y0, y1 = map(int, m.groups()); nhw += 1
        cells = {hw[y][x] for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)}
        if not (cells & HW_OPEN): bad(f"HW 矩形 x {x0}–{x1}, y {y0}–{y1} 无可通行格")
if not [x for x in fails if x.startswith("HW")]:
    ok(f"{nhw} 处 Harbor West 坐标都落在可通行格上")

# 5. 飞行表
print("5. 飞行任务核对（对照调研 03 §2.1/§2.2）")
def rows_of(text, start, stop):
    blk = text.split(start, 1)[1].split(stop, 1)[0]
    return [(int(m.group(1)), m.group(2).strip()) for m in re.finditer(r"^\| (\d+) \| ([^|]+) \|", blk, re.M)]
rt = RESEARCH.read_text()
r21, r22 = rows_of(rt, "### 2.1", "### 2.2"), rows_of(rt, "### 2.2", "### 2.3")
d21, d22 = rows_of(t03, "### 10.1", "### 10.2"), rows_of(t03, "### 10.2", "### 10.3")
for name, a, b in (("整条跳过", r21, d21), ("剔除片段", r22, d22)):
    (ok if a == b else bad)(f"{name}：调研 {len(a)} 条 / 设定 {len(b)} 条，{'编号与名称一致' if a == b else f'差异 调研={a} 设定={b}'}")

# 6. 顺序
print("6. 核心任务章节顺序")
order = re.findall(r"^## \d+\. (M\d+) ·", t03, re.M)
want = ["M1", "M5", "M4", "M7", "M3", "M8", "M6", "M10"]
(ok if order == want else bad)(" → ".join(order))

print("\n结果：", "全部通过" if not fails else f"{len(fails)} 项失败")
sys.exit(1 if fails else 0)
