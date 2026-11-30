#!/usr/bin/env python3
"""GTA 6 Vice City (condensed) -> LDtk: levels/vice_city.ldtk (level `ViceCityMini`).

  python3 tools/vice_ascii_to_ldtk.py [vice_city_ascii.txt] [vice_city_entities.json] [out.ldtk]

Source of truth = GTA-设定 (docs/design/gta6/01 §2-§6):
  docs/design-notes/vice_city_ascii.txt     80x80 ASCII, legend -> Collision IntGrid 1..11
  docs/design-notes/vice_city_entities.json landmarks / zones / points / containers / roads
Nothing is hard coded that the JSON already defines: landmark rectangles, zones, key points
and containers come straight from the JSON (01 §6.3 field table for the entity fields).
Generic `B` blocks are split into 3..5 tile modules (shop_a/apt_a/apt_b/office_a), Ocean
Beach `a` blocks into Art Deco modules sized to the delivered art (3x3 / 3x2 + narrow
procedural fillers). Also writes the RoadGraph (junction waypoints, EntityRef links, both
causeways), props (containers C1-C8 with the Scoop variants C4/C6/C7, fences, palms,
umbrellas, lamps), parked cars, pickups and spawn / respawn points. Prints a validation
summary (01 §6.5) and exits 1 when a check fails."""
import json, pathlib, re, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from ldtk_writer import LdtkProject, G

ROOT = pathlib.Path(__file__).resolve().parent.parent
NOTES = ROOT.parent / "docs/design-notes"
src = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else NOTES / "vice_city_ascii.txt"
spec_path = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else NOTES / "vice_city_entities.json"
out = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else ROOT / "levels/vice_city.ldtk"
spec = json.loads(spec_path.read_text())

rows = [ln[4:84] for ln in src.read_text().splitlines() if len(ln) >= 84 and ln[:2].isdigit() and ln[2:4] == "  "]
H, W = len(rows), len(rows[0])
assert (W, H) == tuple(spec["size_tiles"]), (W, H)
grid = [list(r) for r in rows]
LEGEND = {ch: int(v["value"]) for ch, v in spec["legend"].items()}
p = LdtkProject(spec.get("level", "ViceCityMini"), W, H)
unknown = set()
for y in range(H):
    for x in range(W):
        ch = grid[y][x]
        if ch not in LEGEND:
            unknown.add(ch)
        p.set_cell(x, y, LEGEND.get(ch, 1))


def cpx(x, y):           # tile -> centre px
    return (x + 0.5) * G, (y + 0.5) * G


def angle_from(desc, default=0.0):
    m = re.search(r"angle\s*(\d+)", desc or "")
    return float(m.group(1)) if m else default


POINTS = {pt["id"]: tuple(pt["xy"]) for pt in spec["points"]}
ZONES = {z["id"]: z for z in spec["zones"]}
LMS = {lm["id"]: lm for lm in spec["landmarks"]}

# ------------------------------------------------------------------ buildings (01 §4.1)
for lm in spec["landmarks"]:
    x0, y0, x1, y1 = lm["rect"]
    bid = lm["building_id"]
    if bid == "-":            # chop shop = fenced yard, no building
        continue
    if bid == "prop_cell_tower":
        cx, cy = (x0 + x1 + 1) / 2 * G, (y0 + y1 + 1) / 2 * G
        p.add("Prop", cx, cy, {"prop_id": "cell_tower", "angle_deg": 0.0, "variant": "", "prop_tag": lm["id"]}, (x1 - x0 + 1) * G, (y1 - y0 + 1) * G)
        continue
    p.add("Building", x0 * G, y0 * G, {"building_id": bid, "angle_deg": 0.0, "overhead": False, "bake": False, "landmark_id": lm["id"]},
          (x1 - x0 + 1) * G, (y1 - y0 + 1) * G)
    ex, ey = lm["entry"]
    p.add("Point", *cpx(ex, ey), {"point_id": lm["id"] + "_ENTRY", "angle_deg": 0.0, "desc": lm["name"] + " 入口"})


def rects_of(ch):
    used = [[False] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if grid[y][x] != ch or used[y][x]:
                continue
            x1 = x
            while x1 + 1 < W and grid[y][x1 + 1] == ch and not used[y][x1 + 1]:
                x1 += 1
            y1 = y
            while y1 + 1 < H and all(grid[y1 + 1][i] == ch and not used[y1 + 1][i] for i in range(x, x1 + 1)):
                y1 += 1
            for yy in range(y, y1 + 1):
                for xx in range(x, x1 + 1):
                    used[yy][xx] = True
            yield x, y, x1, y1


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


mod_n = 0
def module_id(w, h):
    global mod_n
    mod_n += 1
    if (w, h) == (3, 3):
        return "shop_a"
    if w == h == 4:
        return ["apt_a", "office_a"][mod_n % 2]
    if sorted((w, h)) == [3, 4]:
        return "apt_b"
    return "generic"


LAYERS = [24, 28, 32, 36, 40]
for x, y, x1, y1 in rects_of("B"):
    oy = y
    for mh in split(y1 - y + 1):
        ox = x
        for mw in split(x1 - x + 1):
            mod_n += 1
            p.add("Building", ox * G, oy * G, {"building_id": module_id(mw, mh), "angle_deg": 0.0, "layers": LAYERS[mod_n % 5],
                                               "overhead": False, "bake": False}, mw * G, mh * G)
            ox += mw
        oy += mh


def split_deco_h(n):
    """3-wide Ocean Beach column heights: art modules are 3x3 (pink/mint) and 3x2 (cream)."""
    if n == 1:
        return [1]
    out = []
    while n > 0:
        if n in (2, 4):
            out.append(2); n -= 2
        else:
            out.append(3); n -= 3
    return out


DECO_COLORS = ["#FFD0B0", "#FFB8D6", "#9EEBD2", "#FBE8B8", "#D0F4FF"]
deco_n = 0
for x, y, x1, y1 in rects_of("a"):
    w, h = x1 - x + 1, y1 - y + 1
    cols = [3, w - 3] if w >= 5 else ([w] if w <= 3 else [3, w - 3])
    ox = x
    for cw in cols:
        if cw <= 0:
            continue
        oy = y
        for ch in (split_deco_h(h) if cw == 3 else [h]):
            deco_n += 1
            if (cw, ch) == (3, 3):
                bid = "deco_a" if deco_n % 2 else "deco_c"
            elif (cw, ch) == (3, 2):
                bid = "deco_b"
            else:
                bid = "deco_narrow"
            p.add("Building", ox * G, oy * G, {"building_id": bid, "angle_deg": 0.0, "layers": 20 + (deco_n % 3) * 4, "overhead": False,
                                               "bake": False, "color": DECO_COLORS[deco_n % len(DECO_COLORS)]}, cw * G, ch * G)
            oy += ch
        ox += cw

# ------------------------------------------------------------------ props
SCOOP = {"C4", "C6", "C7"}      # 03 §2: Scoop marked containers
for c in spec["containers"]:
    x0, y0, x1, y1 = c["rect"]
    p.add("Prop", (x0 + x1 + 1) / 2 * G, (y0 + y1 + 1) / 2 * G, {"prop_id": "container", "angle_deg": 0.0,
          "variant": "scoop" if c["id"] in SCOOP else "", "prop_tag": c["id"]}, (x1 - x0 + 1) * G, (y1 - y0 + 1) * G)
for y in range(H):
    for x in range(W):
        if grid[y][x] == "f":
            vertical = (y > 0 and grid[y - 1][x] == "f") or (y + 1 < H and grid[y + 1][x] == "f")
            horiz = (x > 0 and grid[y][x - 1] == "f") or (x + 1 < W and grid[y][x + 1] == "f")
            p.add("Prop", *cpx(x, y), {"prop_id": "fence_seg", "angle_deg": 90.0 if vertical and not horiz else 0.0}, 16, 4)
palms = 0
for y in range(H):        # Ocean Drive east sidewalk (x 71): one palm every 4 tiles
    if grid[y][71] == "," and y % 4 == 2:
        p.add("Prop", *cpx(71, y), {"prop_id": "palm", "angle_deg": 0.0}, 32, 32); palms += 1
    if grid[y][77] == "z" and y % 4 == 0 and not (26 <= y <= 31):
        p.add("Prop", *cpx(77, y), {"prop_id": "palm", "angle_deg": 0.0}, 32, 32); palms += 1
for x in range(56, 77, 4):   # south beach strip
    p.add("Prop", *cpx(x, 69), {"prop_id": "palm", "angle_deg": 0.0}, 32, 32); palms += 1
for y in (6, 17, 38, 46, 62):
    p.add("Prop", *cpx(75, y), {"prop_id": "beach_umbrella", "angle_deg": 0.0}, 16, 16)
for x in (60, 67):
    p.add("Prop", *cpx(x, 67), {"prop_id": "beach_umbrella", "angle_deg": 0.0}, 16, 16)
for xy in ((76, 12), (76, 52)):
    p.add("Prop", *cpx(*xy), {"prop_id": "lifeguard_tower", "angle_deg": 0.0}, 16, 16)
for bx in (29, 35):          # bank plaza: 2 concrete barriers (01 §6.4)
    p.add("Prop", bx * G, 44.5 * G, {"prop_id": "barrier_concrete", "angle_deg": 0.0}, 32, 16)
for xy in ((29, 16), (36, 17)):
    p.add("Prop", *cpx(*xy), {"prop_id": "dumpster", "angle_deg": 0.0}, 28, 14)
for y in range(H):           # lamps / hydrants on sidewalks next to roads
    for x in range(W):
        if grid[y][x] != "," or x >= 71:
            continue
        near_road = any(0 <= x + dx < W and 0 <= y + dy < H and grid[y + dy][x + dx] == "." for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        if near_road and x % 8 == 1 and y % 8 == 1:
            p.add("Prop", *cpx(x, y), {"prop_id": "lamp", "angle_deg": 0.0}, 8, 8)
        elif near_road and (x * 7 + y * 13) % 61 == 0:
            p.add("Prop", *cpx(x, y), {"prop_id": "hydrant", "angle_deg": 0.0}, 6, 6)

# ------------------------------------------------------------------ zones / points
for z in spec["zones"]:
    x0, y0, x1, y1 = z["rect"]
    p.add("Zone", x0 * G, y0 * G, {"zone_id": z["id"], "name": z["name"], "use": z.get("use", "")}, (x1 - x0 + 1) * G, (y1 - y0 + 1) * G)
for pt in spec["points"]:
    p.add("Point", *cpx(*pt["xy"]), {"point_id": pt["id"], "angle_deg": angle_from(pt["desc"]), "desc": pt["desc"]})

p.add("PlayerSpawn", *cpx(*POINTS["SPAWN_PLAYER"]), {"angle_deg": 270.0, "is_default": True})
p.add("RespawnPoint", *cpx(*POINTS["RESPAWN_HOSPITAL"]), {"kind": "hospital"})
p.add("RespawnPoint", *cpx(*POINTS["RESPAWN_POLICE"]), {"kind": "police"})

# mission givers / triggers (01 §6.3)
GIVERS = [("raul", "TRIG_RAUL", ["gta6_m3", "gta6_m6", "gta6_m10"]), ("brian", "TRIG_ROOFBAR", ["gta6_m5"]),
          ("boobie", "TRIG_JOH", ["gta6_m8"]), ("randy", "TRIG_AUTOWORLD", ["gta6_m4"])]
for gid, pid, missions in GIVERS:
    p.add("MissionGiver", *cpx(*POINTS[pid]), {"giver_id": gid, "missions": missions, "marker": "Ring", "radius": 24, "point_id": pid})
p.add("MissionTrigger", *cpx(*POINTS["TRIG_WAXMAN"]), {"mission_id": "gta6_m7", "radius": 24, "requires_on_foot": False, "point_id": "TRIG_WAXMAN"})
p.add("MissionTrigger", *cpx(*POINTS["TRIG_IMPOUND"]), {"mission_id": "gta6_m1_vc", "radius": 24, "requires_on_foot": True, "point_id": "TRIG_IMPOUND"})

for i, lid in enumerate(["LM_FLEECA_1", "LM_FLEECA_2", "LM_FLEECA_3"], 1):
    p.add("RobberyTarget", *cpx(*LMS[lid]["entry"]), {"type": "fleeca", "target_id": f"fleeca_{i}", "hold_sec": 4.0, "interior": "", "landmark_id": lid})
p.add("RobberyTarget", *cpx(*POINTS["BANK_DOOR"]), {"type": "bank", "target_id": "sinfrontera", "hold_sec": 0.0, "interior": "ui_overlay", "landmark_id": "LM_BANK"})
for tid in ("W", "S", "E"):
    lm = LMS["CELL_" + tid]
    p.add("CellTower", *cpx(*lm["entry"]), {"tower_id": tid, "plant_sec": 3.0, "landmark_id": lm["id"]})
for zid, mid in (("ZN_STORAGE_D", "gta6_m5"), ("ZN_AUTOWORLD_D", "gta6_m4"), ("ZN_RIALTO", "gta6_m7")):
    x0, y0, x1, y1 = ZONES[zid]["rect"]
    p.add("MissionTarget", x0 * G, y0 * G, {"mission_id": mid, "zone_id": zid}, (x1 - x0 + 1) * G, (y1 - y0 + 1) * G)
for zid, sid in (("ZN_SPRAY_W_PAD", "LM_SPRAY_W"), ("ZN_SPRAY_E_PAD", "LM_SPRAY_E")):
    x0, y0, x1, y1 = ZONES[zid]["rect"]
    p.add("SprayShop", x0 * G, y0 * G, {"price": 100, "cost": 100, "shop_id": sid, "door_angle_deg": 90.0}, (x1 - x0 + 1) * G, (y1 - y0 + 1) * G)
for rid in ("RB_CW1_W", "RB_CW1_E", "RB_CW2_W", "RB_CW2_E"):
    p.add("RoadblockPoint", *cpx(*POINTS[rid]), {"rb_id": rid, "angle_deg": 90.0, "min_wanted": 3, "causeway": True})
for rid, xy in (("RB_ST_C", (24, 13)), ("RB_ST_E", (40, 41)), ("RB_ST_IW", (58, 34)), ("RB_ST_OD", (69, 56))):
    p.add("RoadblockPoint", *cpx(*xy), {"rb_id": rid, "angle_deg": 0.0, "min_wanted": 3, "causeway": False})

# mission cars (01 §6.3, vehicle ids from §4.3) - spawned by MissionManager only
MISSION_CARS = [("CAR_ROOFBAR_VAN", "van", -1), ("CAR_RAUL_COMPACT", "compact", 3), ("CAR_IMPOUND_TARGET", "muscle", 0),
                ("CAR_CHOP_TARGET", "muscle", 1), ("CAR_RAUL_VAN", "van", -1), ("CAR_RIALTO_VAN", "van", -1),
                ("CAR_BANK_ESCAPE", "van", -1), ("CAR_BANK_BUS", "bus", -1), ("CAR_VENTURE_1", "compact", 1), ("CAR_VENTURE_2", "taxi", -1)]
desc = {pt["id"]: pt["desc"] for pt in spec["points"]}
for pid, vid, col in MISSION_CARS:
    p.add("CarSpawn", *cpx(*POINTS[pid]), {"vehicle_id": vid, "angle_deg": angle_from(desc[pid]), "color_variant": col, "locked": False,
                                          "mission_only": True, "point_id": pid, "respawn_sec": 0})
# parked cars: 14 at the curb lane, right-hand traffic (01 §6.3: mainland compact x5 taxi x3 van x2, island compact x2 muscle x1 taxi x1)
PARKED = [("compact", 8, 14, 270), ("compact", 22, 40, 90), ("compact", 25, 28, 270), ("compact", 39, 56, 90), ("compact", 16, 64, 0),
          ("taxi", 14, 5, 180), ("taxi", 33, 20, 180), ("taxi", 12, 36, 0), ("van", 42, 30, 270), ("van", 19, 47, 180),
          ("compact", 56, 40, 90), ("compact", 64, 64, 0), ("muscle", 68, 30, 90), ("taxi", 59, 12, 270)]
for vid, x, y, a in PARKED:
    p.add("CarSpawn", *cpx(x, y), {"vehicle_id": vid, "angle_deg": float(a), "color_variant": -1, "locked": False, "mission_only": False,
                                   "point_id": "", "respawn_sec": 60})
for xy in ((29, 33), (57, 30), (40, 62)):
    p.add("PoliceSpawn", *cpx(*xy), {"kind": "Cruiser", "min_wanted": 1})
for xy in ((28, 29), (30, 29)):
    p.add("PoliceSpawn", *cpx(*xy), {"kind": "Foot", "min_wanted": 1})
PICKUPS = [("pistol", (19, 25), 34), ("smg", (36, 45), 90), ("armor", (49, 15), 50), ("armor", (25, 66), 50), ("medkit", (60, 27), 50),
           ("medkit", (20, 57), 50), ("cash", (9, 27), 250), ("cash", (31, 16), 250), ("cash", (62, 9), 250), ("cash", (66, 45), 250),
           ("cash", (14, 46), 250), ("cash", (43, 13), 250)]
for kind, xy, amount in PICKUPS:
    p.add("Pickup", *cpx(*xy), {"kind": kind, "amount": amount})

# ------------------------------------------------------------------ RoadGraph (junction waypoints)
NS = {"W": 7, "C": 24, "E": 41, "IW": 58, "OD": 69}          # lane-centre x in tiles (px = v * 16)
EW = {"N": 7, "A1": 22, "M": 35, "A2": 49, "DOCK": 63}
EW_I = {"IN": 7, "IA1": 22, "IA2": 49, "IS": 63}
nodes = {}
for nk, nx in (("W", 7), ("C", 24), ("E", 41)):
    for ek, ey in EW.items():
        nodes[f"{nk}_{ek}"] = (nx, ey, False)
for nk, nx in (("IW", 58), ("OD", 69)):
    for ek, ey in EW_I.items():
        nodes[f"{nk}_{ek}"] = (nx, ey, False)
nodes["CW1_MID"] = (49.5, 22, True)
nodes["CW2_MID"] = (49.5, 49, True)
nodes["WAXMAN"] = (49.5, 16.5, False)
nodes["RIALTO"] = (49.5, 54.5, False)
edges = set()
def link(a, b):
    edges.add(tuple(sorted((a, b))))
for nk in ("W", "C", "E"):
    keys = list(EW)
    for a, b in zip(keys, keys[1:]):
        link(f"{nk}_{a}", f"{nk}_{b}")
for ek in EW:
    link(f"W_{ek}", f"C_{ek}"); link(f"C_{ek}", f"E_{ek}")
for nk in ("IW", "OD"):
    keys = list(EW_I)
    for a, b in zip(keys, keys[1:]):
        link(f"{nk}_{a}", f"{nk}_{b}")
for ek in EW_I:
    link(f"IW_{ek}", f"OD_{ek}")
link("E_A1", "CW1_MID"); link("CW1_MID", "IW_IA1"); link("CW1_MID", "WAXMAN")
link("E_A2", "CW2_MID"); link("CW2_MID", "IW_IA2"); link("CW2_MID", "RIALTO")
iids = {}
for nid, (nx, ny, cw) in nodes.items():
    iids[nid] = p.add("RoadWaypoint", nx * G, ny * G, {"next": [], "speed_limit": 120 if cw else 160, "node_id": nid, "causeway": cw})
by_iid = {e["iid"]: e for e in p.entities["RoadGraph"]}
for a, b in sorted(edges):
    for x, y in ((a, b), (b, a)):
        fi = by_iid[iids[x]]["fieldInstances"][0]
        fi["__value"].append({"entityIid": iids[y], "layerIid": "layer-roadgraph", "levelIid": "level-0", "worldIid": "world-0"})

# ------------------------------------------------------------------ weapons (classic GTA arsenal)
# Ammu-Nation counter on the sidewalk in front of the block west of the spawn + weapon / ammo
# pickups next to the spawn so every weapon can be tried right away (appended last: keeps iids).
p.add("AmmuNation", *cpx(9, 28), {"shop_id": "AMMU_OCEAN", "door_angle_deg": 0.0})
WEAPON_PICKUPS = [("shotgun", (14, 24), 8), ("grenade", (17, 24), 3), ("smg", (20, 19), 60), ("pistol", (9, 33), 34)]
for kind, xy, amount in WEAPON_PICKUPS:
    p.add("Pickup", *cpx(*xy), {"kind": kind, "amount": amount})

out.parent.mkdir(parents=True, exist_ok=True)
p.write(out)


# ------------------------------------------------------------------ validation (01 §6.5)
def count(ident, pred=lambda f: True):
    n = 0
    for layer in p.entities.values():
        for e in layer:
            if e["__identifier"] == ident and pred({f["__identifier"]: f["__value"] for f in e["fieldInstances"]}):
                n += 1
    return n


def graph_connected(skip=()):
    adj = {n: set() for n in nodes if n not in skip}
    for a, b in edges:
        if a in adj and b in adj:
            adj[a].add(b); adj[b].add(a)
    start = next(iter(adj)); seen = {start}; todo = [start]
    while todo:
        for nb in adj[todo.pop()]:
            if nb not in seen:
                seen.add(nb); todo.append(nb)
    return len(seen) == len(adj)


cells = p.cells
checks = [
    ("legend covers every ASCII char", not unknown),
    ("Collision has no 0 value", 0 not in cells),
    ("CAUSEWAY only on x 44-54", all(cells[i] != 11 or 44 <= i % W <= 54 for i in range(W * H))),
    ("4 causeway RoadblockPoints (2 per causeway)", count("RoadblockPoint", lambda f: f["causeway"]) == 4),
    ("RoadGraph connected with CW_1 closed", graph_connected(("CW1_MID", "WAXMAN"))),
    ("RoadGraph connected with CW_2 closed", graph_connected(("CW2_MID", "RIALTO"))),
    ("3 CellTower", count("CellTower") == 3),
    ("3 RobberyTarget(type=fleeca)", count("RobberyTarget", lambda f: f["type"] == "fleeca") == 3),
    ("2 SprayShop", count("SprayShop") == 2),
    (">= 3 MissionGiver", count("MissionGiver") >= 3),
    ("22 landmarks -> 18 Building + 3 cell towers + chop yard", count("Building", lambda f: f.get("landmark_id", "")) == 18 and count("Prop", lambda f: f["prop_id"] == "cell_tower") == 3),
    ("30 named points + 16 zones", count("Point", lambda f: f["point_id"] in POINTS) == 30 and count("Zone") == 16),
    (">= 30 palms", palms >= 30),
]
counts = {k: len(v) for k, v in p.entities.items()}
print(f"wrote {out}: {W}x{H} cells, entities {counts}, palms {palms}, roadgraph {len(nodes)} nodes / {len(edges)} edges")
ok = True
for name, res in checks:
    print(f"  [{'OK' if res else 'FAIL'}] {name}")
    ok = ok and res
sys.exit(0 if ok else 1)
