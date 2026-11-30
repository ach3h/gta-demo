#!/usr/bin/env python3
"""Convert the design team's Harbor West ASCII layout (docs/design-notes/map_ascii.txt,
legend = docs/design/01 §2.2) into a playable LDtk project: levels/harbor_west.ldtk.

  python3 tools/ascii_to_ldtk.py [map_ascii.txt] [out.ldtk]

Collision IntGrid from the legend, landmark Building entities (§2.5), generic 'B' blocks
split into 3-5 tile building modules, Props from c/k/b/d/f/T/n, CarSpawn / PlayerSpawn /
PoliceSpawn / RespawnPoint / MissionTrigger entities and a RoadWaypoint loop (EntityRef demo).
Open the result in LDtk 1.5 to keep editing; the game reads the same identifiers."""
import pathlib, random, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from ldtk_writer import LdtkProject, G

ROOT = pathlib.Path(__file__).resolve().parent.parent
src = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT.parent / "docs/design-notes/map_ascii.txt"
out = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "levels/harbor_west.ldtk"
rng = random.Random(80)

rows = [ln[4:84] for ln in src.read_text().splitlines() if len(ln) >= 84 and ln[:2].isdigit() and ln[2:4] == "  "]
H, W = len(rows), len(rows[0])
grid = [list(r) for r in rows]
LEGEND = {"#": 1, "~": 2, "=": 2, "e": 3, ".": 4, ",": 5, ":": 6, "L": 7, "_": 7, "g": 7, "n": 7, "X": 7, "D": 7, "s": 7,
          "%": 8, "o": 1, "B": 1, "P": 1, "W": 1, "S": 1, "G": 1, "C": 1, "H": 1, "f": 1, "c": 7, "k": 7, "b": 7, "d": 6,
          "T": 8, "M": 7, "v": 7, "@": 5}
p = LdtkProject("HarborWest", W, H)
for y in range(H):
    for x in range(W):
        p.set_cell(x, y, LEGEND.get(grid[y][x], 1))

def px(x, y):            # tile -> centre px
    return (x + 0.5) * G, (y + 0.5) * G

# ---- landmarks (design 01 §2.5): (building_id, x0, y0, x1, y1, overhead)
LANDMARKS = [("warehouse", 12, 66, 19, 70, False), ("spray", 64, 13, 67, 15, False), ("gas_shop", 66, 42, 68, 43, False),
             ("gas_canopy", 60, 44, 63, 46, True), ("police", 24, 20, 31, 25, False), ("clinic", 52, 26, 55, 28, False),
             ("safehouse", 26, 56, 28, 58, False)]
for bid, x0, y0, x1, y1, over in LANDMARKS:
    p.add("Building", x0 * G, y0 * G, {"building_id": bid, "angle_deg": 0.0, "overhead": over, "bake": False}, (x1 - x0 + 1) * G, (y1 - y0 + 1) * G)

# ---- generic 'B' blocks -> rectangles -> 3..5 tile modules
def split(n):
    if n <= 5:
        return [n]
    unit = 4 if n % 4 == 0 else 3
    parts, left = [], n
    while left >= unit + 3 or left == unit:
        parts.append(unit); left -= unit
    if left:
        parts += [left] if left <= 5 else [3, left - 3]
    return parts

used = [[False] * W for _ in range(H)]
def module_id(w, h):
    if (w, h) == (3, 3):
        return "shop_a"
    if w == h == 4:
        return rng.choice(["apt_a", "office_a"])
    if sorted((w, h)) == [3, 4]:
        return "apt_b"
    return "generic"
for y in range(H):
    for x in range(W):
        if grid[y][x] != "B" or used[y][x]:
            continue
        x1 = x
        while x1 + 1 < W and grid[y][x1 + 1] == "B" and not used[y][x1 + 1]:
            x1 += 1
        y1 = y
        while y1 + 1 < H and all(grid[y1 + 1][i] == "B" and not used[y1 + 1][i] for i in range(x, x1 + 1)):
            y1 += 1
        for yy in range(y, y1 + 1):
            for xx in range(x, x1 + 1):
                used[yy][xx] = True
        oy = y
        for mh in split(y1 - y + 1):
            ox = x
            for mw in split(x1 - x + 1):
                bid = module_id(mw, mh)
                p.add("Building", ox * G, oy * G, {"building_id": bid, "angle_deg": 0.0, "layers": rng.choice([24, 28, 32, 36, 40]),
                                                   "overhead": False, "bake": False}, mw * G, mh * G)
                ox += mw
            oy += mh

# ---- props from the legend
def runs(ch, horizontal=True):
    seen = set()
    for y in range(H):
        for x in range(W):
            if grid[y][x] == ch and (x, y) not in seen:
                n = 0
                while x + n < W and grid[y][x + n] == ch:
                    seen.add((x + n, y)); n += 1
                yield x, y, n
for x, y, n in runs("c"):
    for i in range(0, n - 2, 3):
        cx, cy = px(x + i + 1, y)
        p.add("Prop", cx, cy, {"prop_id": "container", "angle_deg": 0.0}, 48, 16)
for x, y, n in runs("k"):
    for i in range(0, n - 1, 2):
        p.add("Prop", (x + i + 1) * G, (y + 0.5) * G, {"prop_id": "barrier_concrete", "angle_deg": 0.0}, 32, 16)
for x, y, n in runs("d"):
    p.add("Prop", (x + n / 2) * G, (y + 0.5) * G, {"prop_id": "dumpster", "angle_deg": 0.0}, 28, 14)
for y in range(H):
    for x in range(W):
        c = grid[y][x]
        if c == "b":
            p.add("Prop", *px(x, y), {"prop_id": "barrel_red", "angle_deg": 0.0}, 12, 12)
        elif c == "f":
            vertical = (y > 0 and grid[y - 1][x] == "f") or (y + 1 < H and grid[y + 1][x] == "f")
            p.add("Prop", *px(x, y), {"prop_id": "fence_seg", "angle_deg": 90.0 if vertical and not (x > 0 and grid[y][x - 1] == "f") else 0.0}, 16, 4)
        elif c == "T":
            p.add("Prop", *px(x, y), {"prop_id": "phonebooth", "angle_deg": 0.0}, 12, 12)
            p.add("MissionTrigger", *px(x, y), {"mission_id": "street_rampage", "radius": 16})
        elif c == "M":
            p.add("MissionTrigger", *px(x, y), {"mission_id": "hot_delivery", "radius": 16})
for gx, gy in [(61, 45), (62, 45), (61, 46), (62, 46)]:   # 4 gas pumps under the canopy
    p.add("Prop", (gx + 0.5) * G, gy * G, {"prop_id": "gas_pump", "angle_deg": 90.0}, 12, 8)
p.add("Prop", 40 * G, 36 * G, {"prop_id": "fountain", "angle_deg": 0.0}, 64, 64)
p.add("MissionTarget", *px(51, 14), {"mission_id": "hot_delivery"}, 48, 48)
p.add("SprayShop", 66 * G, 11.5 * G, {"price": 0}, 64, 48)
# street lamps / hydrants on sidewalk tiles next to roads, every 8 tiles
for y in range(H):
    for x in range(W):
        if grid[y][x] != ",":
            continue
        near_road = any(0 <= x + dx < W and 0 <= y + dy < H and grid[y + dy][x + dx] == "." for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        if near_road and (x % 8 == 2 and y % 8 == 2):
            p.add("Prop", *px(x, y), {"prop_id": "lamp", "angle_deg": 0.0}, 8, 8)
        elif near_road and (x * 7 + y * 13) % 53 == 0:
            p.add("Prop", *px(x, y), {"prop_id": "hydrant", "angle_deg": 0.0}, 6, 6)
# trees on grass edges
for y in range(H):
    for x in range(W):
        if grid[y][x] == "%" and (x * 3 + y * 5) % 7 == 0:
            p.add("Prop", *px(x, y), {"prop_id": "tree" if (x + y) % 3 else "palm", "angle_deg": 0.0}, 16, 16)

# ---- spawns (angle_deg: 0 = east, clockwise)
p.add("PlayerSpawn", *px(27, 60), {"angle_deg": 90.0, "is_default": True})
p.add("CarSpawn", 30 * G, 63.5 * G, {"vehicle_id": "muscle", "angle_deg": 0.0, "color_variant": 0, "locked": False, "mission_only": False})
p.add("CarSpawn", 22 * G, 63.5 * G, {"vehicle_id": "compact", "angle_deg": 0.0, "color_variant": 1, "locked": False, "mission_only": False})
for cx in (14, 18):
    p.add("CarSpawn", (cx + 0.5) * G, 24.5 * G, {"vehicle_id": "cruiser", "angle_deg": 270.0, "color_variant": -1, "locked": False, "mission_only": False})
p.add("CarSpawn", 23 * G, 68.5 * G, {"vehicle_id": "van", "angle_deg": 0.0, "color_variant": -1, "locked": False, "mission_only": True})
PARKED = [("taxi", 43, 20, 270), ("taxi", 37, 50, 90), ("compact", 60, 39, 180), ("compact", 15, 33, 0), ("muscle", 72, 50, 270),
          ("taxi", 55, 7, 180), ("van", 7, 45, 90), ("compact", 50, 62, 180), ("taxi", 26, 38, 0), ("compact", 66, 33, 180)]
for vid, x, y, a in PARKED:
    p.add("CarSpawn", (x + 0.5) * G, (y + 0.5) * G, {"vehicle_id": vid, "angle_deg": float(a), "color_variant": -1, "locked": False, "mission_only": False})
for x, y in [(28, 27), (6, 15), (73, 20), (40, 6), (60, 62), (6, 55)]:
    p.add("PoliceSpawn", *px(x, y), {"kind": "cruiser", "min_wanted": 1})
p.add("RespawnPoint", *px(53, 29), {"kind": "hospital"})
p.add("RespawnPoint", *px(28, 26), {"kind": "police"})
# ---- RoadWaypoint loop on the outer ring (right-hand traffic, clockwise on the inner lane)
corners = [(6.5, 7.5), (72.5, 7.5), (72.5, 62.5), (6.5, 62.5)]
pts = []
for (ax, ay), (bx, by) in zip(corners, corners[1:] + corners[:1]):
    steps = int(max(abs(bx - ax), abs(by - ay)) // 8)
    for i in range(steps):
        pts.append((ax + (bx - ax) * i / steps, ay + (by - ay) * i / steps))
iids = [f"roadwaypoint-{i:03d}" for i in range(len(pts))]
for i, (x, y) in enumerate(pts):
    iid = p.add("RoadWaypoint", x * G, y * G, {"next": [], "speed_limit": 120})
    iids[i] = iid
for layer_ent, nxt in zip(p.entities["RoadGraph"], iids[1:] + iids[:1]):
    layer_ent["fieldInstances"][0]["__value"] = [{"entityIid": nxt, "layerIid": "layer-roadgraph", "levelIid": "level-0", "worldIid": "world-0"}]

out.parent.mkdir(parents=True, exist_ok=True)
p.write(out)
counts = {k: len(v) for k, v in p.entities.items()}
print(f"wrote {out}: {W}x{H} cells, entities {counts}")
