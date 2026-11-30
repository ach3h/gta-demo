#!/usr/bin/env python3
"""Vice City 浓缩版（vice_city_mini）80x80 ASCII 地图生成 + 校验脚本。

单一数据源：本文件的 ROADS / LANDMARKS / POINTS 是 docs/design/gta6/01_vice_city_map_spec.md
坐标表的唯一来源；改布局请改这里，再重新生成并跑校验。

用法（在仓库根目录 /workspace/gta-demo 下）：
  python3 docs/design-notes/gen_vice_city_map.py            # 生成 ASCII + JSON，并校验
  python3 docs/design-notes/gen_vice_city_map.py --check    # 只校验已存在的 ASCII（不重写）
  python3 docs/design-notes/gen_vice_city_map.py --routes   # 额外打印关键路线的驾驶距离（tile）

输出：
  docs/design-notes/vice_city_ascii.txt      80x80 ASCII（格式与 map_ascii.txt 相同：两行 x 坐标头 + "YY  " + 80 字符）
  docs/design-notes/vice_city_entities.json  地标 / 任务点 / 实体清单（给 GTA-开发 写 LDtk 转换器用）
坐标：tile，左上 (0,0)，+x 向东，+y 向南；矩形一律写闭区间 (x0, y0, x1, y1)。
"""
import json, pathlib, sys
from collections import deque

HERE = pathlib.Path(__file__).resolve().parent
ASCII_OUT = HERE / "vice_city_ascii.txt"
JSON_OUT = HERE / "vice_city_entities.json"
W = H = 80

# ---------------------------------------------------------------- 图例 → Collision IntGrid
# 1..8 与 Harbor West 相同（design/01 §3.4）；9..11 为 GTA6 扩展（gta6/01 §4.2）。
# compat = 现有 ldtk_loader/CityMap 只认 1..8 时的降级映射。
LEGEND = {
    "#": ("SOLID", 1, 1, "地图边界高墙 / 高架桥墙"),
    "~": ("WATER", 2, 2, "海湾 / 大西洋（不可进入）"),
    "e": ("BARRIER_LOW", 3, 3, "护岸矮墙 / 堤道护栏"),
    ".": ("ROAD", 4, 4, "车道"),
    ",": ("SIDEWALK", 5, 5, "人行道"),
    ":": ("ALLEY", 6, 6, "小巷"),
    "L": ("LOT", 7, 7, "停车场 / 前庭 / 基站场坪"),
    "_": ("LOT", 7, 7, "码头作业区水泥地（复用 Harbor West）"),
    "X": ("LOT", 7, 7, "围栏院子（规划室院子 / 扣押场 / 拆车厂）"),
    "D": ("LOT", 7, 7, "交车区（叠加 MissionTarget）"),
    "s": ("LOT", 7, 7, "快喷车坊停车坪（叠加 SprayShop）"),
    "c": ("LOT", 7, 7, "集装箱（道具，3x1 tile 一个）"),
    "%": ("GRASS", 8, 8, "草地"),
    "z": ("SAND", 9, 8, "沙滩（车辆抓地 x0.6、极速 x0.7）"),
    "w": ("BOARDWALK", 10, 3, "海滨木栈道（仅步行，车辆不可进入）"),
    "h": ("CAUSEWAY", 11, 4, "堤道桥面（可驾驶，不刷行人/不刷停车）"),
    "B": ("SOLID", 1, 1, "通用建筑（大陆）"),
    "a": ("SOLID", 1, 1, "Ocean Beach 粉彩 Art Deco 建筑模块"),
    "f": ("SOLID", 1, 1, "铁丝网围栏"),
    "R": ("SOLID", 1, 1, "Raul 规划室 LM_RAUL"),
    "J": ("SOLID", 1, 1, "Jack of Hearts LM_JOH"),
    "N": ("SOLID", 1, 1, "Sinfrontera National Bank LM_BANK"),
    "F": ("SOLID", 1, 1, "Fleeca 小银行 LM_FLEECA_1..3"),
    "Y": ("SOLID", 1, 1, "Y Hotel LM_YHOTEL"),
    "A": ("SOLID", 1, 1, "通信基站铁塔 CELL_W/S/E"),
    "U": ("SOLID", 1, 1, "Bayside 屋顶酒吧 LM_ROOFBAR"),
    "K": ("SOLID", 1, 1, "Big House Storage 仓储 LM_STORAGE"),
    "Q": ("SOLID", 1, 1, "Venture Apartments LM_VENTURE"),
    "V": ("SOLID", 1, 1, "Leonida Auto World LM_AUTOWORLD"),
    "I": ("SOLID", 1, 1, "VCPD 扣押场岗亭 LM_IMPOUND"),
    "P": ("SOLID", 1, 1, "VCPD 警局 LM_POLICE"),
    "C": ("SOLID", 1, 1, "Vice City Hospital LM_HOSPITAL"),
    "H": ("SOLID", 1, 1, "Boobie 提供的公寓（安全屋）LM_SAFEHOUSE"),
    "S": ("SOLID", 1, 1, "快喷车坊 LM_SPRAY_W / LM_SPRAY_E"),
    "W": ("SOLID", 1, 1, "港口仓库（复用 Harbor West LM_WAREHOUSE）"),
}
DRIVABLE = {".", ",", ":", "L", "_", "X", "D", "s", "%", "z", "h"}   # 车辆可进入（c 为道具，另算）
ROADLIKE = {".", "h"}

# ---------------------------------------------------------------- 道路（闭区间，含两侧人行道）
# (id, 中文名, x0, y0, x1, y1, 车道方向 'EW'|'NS')
ROADS = [
    ("RD_N", "北环路", 4, 4, 43, 9, "EW"),
    ("RD_W", "西环路", 4, 4, 9, 65, "NS"),
    ("RD_C", "中央大道", 21, 4, 26, 65, "NS"),
    ("RD_E", "东滨路（大陆滨海）", 38, 4, 43, 65, "NS"),
    ("RD_A1", "一号干道（接北堤道）", 4, 19, 43, 24, "EW"),
    ("RD_M", "中线路", 4, 32, 43, 37, "EW"),
    ("RD_A2", "二号干道（接南堤道）", 4, 46, 43, 51, "EW"),
    ("RD_DOCK", "码头路（复用 Harbor West）", 4, 60, 43, 65, "EW"),
    ("CW_1", "北堤道 Causeway 1", 43, 19, 55, 24, "EW"),
    ("CW_2", "南堤道 Causeway 2", 43, 46, 55, 51, "EW"),
    ("RD_IN", "岛北路", 55, 4, 71, 9, "EW"),
    ("RD_IW", "岛西路", 55, 4, 60, 65, "NS"),
    ("RD_OD", "海滨大道（Ocean Beach）", 66, 4, 71, 65, "NS"),
    ("RD_IA1", "岛一号横街", 55, 19, 71, 24, "EW"),
    ("RD_IA2", "岛二号横街", 55, 46, 71, 51, "EW"),
    ("RD_IS", "岛南路", 55, 60, 71, 65, "EW"),
]

# ---------------------------------------------------------------- 地标（建筑占地，闭区间）
# id: (字符, 名称, 区域, (x0,y0,x1,y1), 入口朝向, 入口/交互点(x,y), building_id, 关联任务)
LANDMARKS = {
    "LM_RAUL": ("R", "Raul 规划室（Planning Room）", "Stockyard", (11, 11, 16, 14), "S", (13, 15), "raul_planning", "M3/M6/M10 发布点"),
    "LM_JOH": ("J", "Jack of Hearts 脱衣舞俱乐部", "Crosstown", (28, 10, 33, 14), "N", (30, 9), "jack_of_hearts", "M8 发布 + 交差点 / 剧情枢纽"),
    "LM_BANK": ("N", "Sinfrontera National Bank", "Tequesta", (28, 38, 35, 43), "S", (31, 44), "sinfrontera_bank", "M10 劫案目标"),
    "LM_YHOTEL": ("Y", "Y Hotel", "Ocean Beach", (61, 38, 65, 43), "E", (66, 40), "y_hotel", "M10 结算点（第 4 章住所）"),
    "LM_FLEECA_1": ("F", "Fleeca #1（Crosstown 分行）", "Crosstown", (34, 10, 37, 12), "N", (35, 9), "fleeca", "M3 第 1 家"),
    "LM_FLEECA_2": ("F", "Fleeca #2（Rockridge 分行）", "Rockridge", (11, 52, 14, 54), "N", (12, 51), "fleeca", "M3 第 2 家"),
    "LM_FLEECA_3": ("F", "Fleeca #3（Ocean Beach 分行）", "Ocean Beach", (62, 53, 65, 55), "E", (66, 54), "fleeca", "M3 第 3 家"),
    "CELL_W": ("A", "西基站", "Salton", (11, 39, 12, 40), "S", (11, 41), "prop_cell_tower", "M6"),
    "CELL_S": ("A", "南基站", "Port Vice City", (42, 66, 43, 67), "W", (41, 66), "prop_cell_tower", "M6"),
    "CELL_E": ("A", "东基站", "Vice Beach 沙滩", (75, 28, 76, 29), "W", (74, 28), "prop_cell_tower", "M6"),
    "LM_SPRAY_W": ("S", "快喷车坊·西（大陆 Balsero）", "Balsero", (33, 54, 36, 56), "S", (34, 58), "spray", "全任务消星"),
    "LM_SPRAY_E": ("S", "快喷车坊·东（Washington Beach）", "Washington Beach", (61, 10, 64, 12), "S", (62, 14), "spray", "全任务消星"),
    "LM_ROOFBAR": ("U", "Bayside 屋顶酒吧", "Bayside", (15, 26, 19, 28), "N", (17, 25), "rooftop_bar", "M5 触发点"),
    "LM_STORAGE": ("K", "Big House Storage 仓储", "Bayside", (11, 29, 14, 31), "E", (15, 30), "storage", "M5 / M1（G2 版）交车点"),
    "LM_SAFEHOUSE": ("H", "Boobie 提供的公寓（安全屋）", "Bayside", (11, 26, 13, 28), "N", (12, 25), "safehouse", "玩家出生 / 存档"),
    "LM_POLICE": ("P", "VCPD 警局", "Downtown", (27, 25, 31, 28), "S", (29, 29), "police", "Busted 复活 / 警力出生"),
    "LM_IMPOUND": ("I", "VCPD 扣押场岗亭", "Downtown", (35, 26, 36, 26), "S", (35, 27), "impound_booth", "M1（G2 版）"),
    "LM_HOSPITAL": ("C", "Vice City Hospital", "Washington Beach", (61, 25, 64, 27), "W", (60, 26), "clinic", "Wasted 复活 / M11"),
    "LM_CHOPSHOP": ("X", "Salton 帮派拆车厂（院子）", "Salton", (15, 39, 19, 44), "S", (17, 45), "-", "M4 偷车点"),
    "LM_AUTOWORLD": ("V", "Leonida Auto World（Randy 车行）", "Balsero", (28, 52, 31, 55), "S", (29, 56), "auto_world", "M4 发布 + 交车点"),
    "LM_VENTURE": ("Q", "Venture Apartments", "Rockridge", (16, 52, 20, 56), "S", (18, 57), "venture_apts", "M8 突袭点"),
    "LM_PORT_WH": ("W", "港口仓库（复用 Harbor West 老码头仓库）", "Port Vice City", (12, 66, 19, 70), "E", (20, 68), "warehouse", "M5 场景"),
}

# 区域型（非建筑）矩形：(字符, 名称, 矩形, 用途)
ZONES = {
    "ZN_RAUL_YARD": ("X", "规划室院子", (11, 15, 19, 17), "M6/M10 出车（Karim 的 van）"),
    "ZN_IMPOUND_YARD": ("X", "VCPD 扣押场院子", (33, 27, 36, 30), "M1（G2 版）目标车停放"),
    "ZN_CHOP_YARD": ("X", "拆车厂院子", (15, 39, 19, 44), "M4 目标车 + 帮派 NPC"),
    "ZN_STORAGE_D": ("D", "仓储交车区", (15, 29, 17, 31), "M5 MissionTarget"),
    "ZN_AUTOWORLD_D": ("D", "车行交车区", (28, 56, 31, 59), "M4 MissionTarget"),
    "ZN_SPRAY_W_PAD": ("s", "快喷·西停车坪", (33, 57, 36, 59), "SprayShop"),
    "ZN_SPRAY_E_PAD": ("s", "快喷·东停车坪", (61, 13, 64, 15), "SprayShop"),
    "ZN_VENTURE_LOT": ("L", "Venture 停车场", (10, 57, 20, 59), "M8 包围圈"),
    "ZN_BANK_PLAZA": ("L", "银行前庭", (27, 44, 35, 45), "M10 外部阶段"),
    "ZN_BANK_GARAGE": ("L", "银行地下车库出入口", (36, 38, 37, 45), "M10 逃跑车停靠"),
    "ZN_WAXMAN": ("L", "Waxman Island 停车场（北堤道湾中小岛）", (47, 14, 51, 18), "M7 起点"),
    "ZN_RIALTO": ("L", "Rialto Islands 停车场（南堤道湾中小岛）", (47, 52, 51, 56), "M7 换车点"),
    "ZN_PORT_APRON": ("_", "Port VC 码头作业区", (4, 66, 43, 70), "M5 集装箱阵"),
    "ZN_POLICE_LOT": ("L", "VCPD 警局门前停车场", (27, 29, 31, 31), "警局复活点 / M13（G4）"),
    "ZN_RAMP_E1": ("z", "木栈道下滩坡道·北（车辆可穿过木栈道）", (72, 27, 73, 30), "M6 东基站下滩"),
    "ZN_RAMP_E2": ("z", "木栈道下滩坡道·南", (72, 56, 73, 57), "沙滩追逐备用出入口"),
}

# 集装箱：沿用 Harbor West 码头 8 个（编号 C1..C8，3x1 tile）；C1-C4 原位，C5-C8 整组西移 6 tile，
# 给南基站 CELL_S 让出 x30-43 的车道（否则码头东南角被集装箱 + 基站围成死角）
CONTAINERS = [("C1", 36, 67), ("C2", 39, 67), ("C3", 36, 68), ("C4", 39, 68),
              ("C5", 24, 69), ("C6", 27, 69), ("C7", 24, 70), ("C8", 27, 70)]

# 关键点（单 tile）
POINTS = {
    "SPAWN_PLAYER": ((12, 25), "PlayerSpawn，angle 270（面朝北）"),
    "RESPAWN_HOSPITAL": ((60, 26), "RespawnPoint(Hospital)"),
    "RESPAWN_POLICE": ((29, 29), "RespawnPoint(PoliceStation)"),
    "TRIG_RAUL": ((13, 15), "MissionTrigger：M3 / M6 / M10"),
    "TRIG_ROOFBAR": ((17, 25), "MissionTrigger：M5"),
    "TRIG_JOH": ((30, 9), "MissionTrigger：M8（Boobie / Dre'Quan 线）"),
    "TRIG_WAXMAN": ((49, 16), "MissionTrigger：M7"),
    "TRIG_IMPOUND": ((35, 32), "MissionTrigger：M1（G2 版，扣押场门外人行道）"),
    "TRIG_AUTOWORLD": ((30, 60), "MissionTrigger：M4（Randy 车行门前人行道）"),
    "CAR_ROOFBAR_VAN": ((19, 25), "M5 出发 van，angle 0"),
    "CAR_RAUL_COMPACT": ((13, 16), "M3 低调车 compact，angle 0"),
    "CAR_IMPOUND_TARGET": ((34, 29), "M1 目标车 muscle（红），angle 180"),
    "CAR_CHOP_TARGET": ((17, 41), "M4 目标车 muscle（Schafter 替身），angle 90"),
    "CAR_RAUL_VAN": ((17, 16), "Karim 的 van（M6），angle 0"),
    "CAR_RIALTO_VAN": ((49, 54), "M7 换乘 van，angle 270"),
    "CAR_BANK_ESCAPE": ((37, 41), "M10 Felipe 逃跑车 van，angle 90"),
    "CAR_BANK_BUS": ((32, 45), "M10 紧急撤离巴士 bus，angle 0"),
    "CAR_VENTURE_1": ((12, 58), "M8 停车场可抢 compact，angle 0"),
    "CAR_VENTURE_2": ((15, 58), "M8 停车场可抢 taxi，angle 0"),
    "NPC_LUCIA_M8": ((10, 59), "M8 被压制的 Lucia（接应点）"),
    "M8_COP_1": ((11, 57), "M8 包围警车 1（停车场西北角）"),
    "M8_COP_2": ((20, 59), "M8 包围警车 2（停车场东南角）"),
    "M8_COP_3": ((12, 62), "M8 包围警车 3（码头路西行车道）"),
    "M8_COP_4": ((18, 63), "M8 包围警车 4（码头路东行车道）"),
    "BANK_DOOR": ((31, 44), "M10 银行正门（淡出进入室内阶段）"),
    "VENTURE_DOOR": ((18, 57), "M8 公寓楼门（淡出室内过场）"),
    "RB_CW1_W": ((43, 21), "RoadblockPoint 北堤道西口，angle 90，min_wanted 3"),
    "RB_CW1_E": ((55, 21), "RoadblockPoint 北堤道东口，angle 90，min_wanted 3"),
    "RB_CW2_W": ((43, 48), "RoadblockPoint 南堤道西口，angle 90，min_wanted 3"),
    "RB_CW2_E": ((55, 48), "RoadblockPoint 南堤道东口，angle 90，min_wanted 3"),
}

# ---------------------------------------------------------------- 生成
g = [["#"] * W for _ in range(H)]


def R(x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = c


def build():
    R(0, 0, 79, 79, "#")
    R(0, 72, 79, 79, "~")                 # 南：大海
    R(4, 4, 43, 71, "B")                  # 大陆
    R(44, 4, 53, 71, "~")                 # 海湾
    R(44, 4, 44, 71, "e"); R(54, 4, 54, 71, "e")   # 两岸护岸
    R(55, 4, 79, 71, "a")                 # 岛（先填 Art Deco，后覆盖）
    # 道路：先人行道整块，再车道
    for _id, _n, x0, y0, x1, y1, d in ROADS:
        if _id.startswith("CW"):
            continue
        R(x0, y0, x1, y1, ",")
    for _id, _n, x0, y0, x1, y1, d in ROADS:
        if _id.startswith("CW"):
            continue
        if d == "EW":
            R(x0, y0 + 1, x1, y1 - 1, ".")
        else:
            R(x0 + 1, y0, x1 - 1, y1, ".")
    # 道路交汇处把人行道补成车道（十字 / T 路口内部）
    for _a in ROADS:
        for _b in ROADS:
            if _a[6] == "EW" and _b[6] == "NS":
                ax0, ay0, ax1, ay1 = _a[2:6]; bx0, by0, bx1, by1 = _b[2:6]
                ix0, ix1 = max(ax0, bx0), min(ax1, bx1); iy0, iy1 = max(ay0, by0), min(ay1, by1)
                if ix0 <= ix1 and iy0 <= iy1 and not _a[0].startswith("CW"):
                    R(max(ix0, bx0 + 1), iy0 + 1, min(ix1, bx1 - 1), iy1 - 1, ".")   # 东西向车道穿过
                    R(ix0 + 1 if ix0 == bx0 else ix0, max(iy0, ay0 + 1), ix1 - 1 if ix1 == bx1 else ix1, min(iy1, ay1 - 1), ".")
    # 堤道：两侧护栏 + 4 格桥面；引桥口把大陆/岛的人行道打通为车道
    for cid, y0 in (("CW_1", 19), ("CW_2", 46)):
        R(44, y0, 54, y0, "e"); R(44, y0 + 5, 54, y0 + 5, "e")
        R(44, y0 + 1, 54, y0 + 4, "h")
        R(43, y0 + 1, 43, y0 + 4, "."); R(55, y0 + 1, 55, y0 + 4, ".")
    # 湾中小岛：Waxman（北堤道北侧）、Rialto（南堤道南侧）
    R(46, 13, 52, 18, "e"); R(47, 14, 51, 19, "L")
    R(46, 51, 52, 57, "e"); R(47, 51, 51, 56, "L")
    # 海滨：木栈道 / 沙滩 / 海
    R(72, 4, 73, 71, "w"); R(74, 4, 77, 71, "z"); R(78, 4, 79, 71, "~")
    R(55, 66, 73, 71, "z")                # 岛南端沙滩
    R(72, 27, 73, 30, "z")                # 东基站下滩坡道（车辆可穿过木栈道）
    R(72, 56, 73, 57, "z")                # 南段下滩坡道
    # ---------------- 大陆街区
    # Stockyard：Raul 规划室 + 围栏院子
    R(10, 15, 20, 18, "f"); R(11, 15, 19, 17, "X"); R(14, 18, 16, 18, "X")   # 南门 x14-16
    # Crosstown：Jack of Hearts + Fleeca#1 + 后巷
    R(27, 16, 37, 17, ":")
    # Bayside：前庭 + 公寓 + 屋顶酒吧 + 仓储 + 交车区
    R(10, 25, 20, 25, "L")
    # Downtown：警局 + 警局停车场 + 扣押场
    R(27, 29, 31, 31, "L")
    R(32, 25, 37, 31, "f"); R(33, 26, 36, 30, "X"); R(34, 31, 35, 31, "X")    # 扣押场南门 x34-35
    # Salton：西基站场坪 + 拆车厂
    R(10, 38, 13, 41, "L")
    R(14, 38, 20, 45, "f"); R(15, 39, 19, 44, "X"); R(16, 45, 18, 45, "X"); R(16, 38, 17, 38, "X")
    # Tequesta：银行 + 前庭 + 车库出入口
    # Rockridge：Fleeca#2 + Venture + 停车场
    # Balsero：车行 + 交车区 + 快喷·西
    # 港口：复用 Harbor West 作业区 + 护边
    R(4, 66, 43, 70, "_"); R(4, 71, 43, 71, "e")
    for _cid, cx, cy in CONTAINERS:
        R(cx, cy, cx + 2, cy, "c")
    # ---------------- 岛：Washington Beach（北）/ Ocean Beach（南）——通用块用 'B'（北段）与 'a'（南段 Art Deco）
    for y in range(10, 31):
        for x in range(61, 66):
            if g[y][x] == "a":
                g[y][x] = "B"
    # 区域与地标落笔（区域先、建筑后）
    for zid, (ch, _n, (x0, y0, x1, y1), _u) in ZONES.items():
        if zid in ("ZN_WAXMAN", "ZN_RIALTO", "ZN_PORT_APRON"):
            continue
        R(x0, y0, x1, y1, ch)
    for lid, (ch, *_r) in LANDMARKS.items():
        if lid == "LM_CHOPSHOP":
            continue
        x0, y0, x1, y1 = _r[2]
        R(x0, y0, x1, y1, ch)


def render():
    out = ["    " + "".join(str(x // 10) for x in range(W)), "    " + "".join(str(x % 10) for x in range(W))]
    out += [f"{y:02d}  " + "".join(g[y]) for y in range(H)]
    return "\n".join(out) + "\n"


def parse(text):
    rows = [ln[4:84] for ln in text.splitlines() if len(ln) >= 84 and ln[:2].isdigit() and ln[2:4] == "  "]
    return [list(r) for r in rows]


# ---------------------------------------------------------------- 校验
def components(grid, ok):
    seen, comps = set(), []
    for y in range(H):
        for x in range(W):
            if (x, y) in seen or not ok(grid[y][x]):
                continue
            q, comp = deque([(x, y)]), []
            seen.add((x, y))
            while q:
                cx, cy = q.popleft(); comp.append((cx, cy))
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and ok(grid[ny][nx]):
                        seen.add((nx, ny)); q.append((nx, ny))
            comps.append(comp)
    return comps


def bfs_dist(grid, start, ok):
    dist = {start: 0}
    q = deque([start])
    while q:
        cx, cy = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in dist and ok(grid[ny][nx]):
                dist[(nx, ny)] = dist[(cx, cy)] + 1; q.append((nx, ny))
    return dist


def check(grid, verbose=True):
    errs = []
    log = print if verbose else (lambda *a, **k: None)
    # 1. 维度
    if len(grid) != H or any(len(r) != W for r in grid):
        errs.append(f"维度错误：{len(grid)} 行，列宽 {set(len(r) for r in grid)}")
        return errs
    log(f"[OK] 维度 {W}x{H}")
    # 2. 图例完整
    bad = {grid[y][x] for y in range(H) for x in range(W)} - set(LEGEND)
    if bad:
        errs.append(f"未定义字符：{bad}")
    else:
        log("[OK] 所有字符均在图例中（无未涂格 / 值 0）")
    # 3. 地标占地与正文坐标一致
    for lid, (ch, name, _a, (x0, y0, x1, y1), face, (px_, py_), _b, _m) in LANDMARKS.items():
        cells = [(x, y) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]
        wrong = [(x, y) for x, y in cells if grid[y][x] != ch]
        # 边界外一圈不得是同字符（保证占地 = 字符连通块的包围盒）
        ring = [(x, y) for y in range(y0 - 1, y1 + 2) for x in range(x0 - 1, x1 + 2)
                if not (x0 <= x <= x1 and y0 <= y <= y1) and 0 <= x < W and 0 <= y < H]
        leak = [(x, y) for x, y in ring if grid[y][x] == ch and ch not in "X"]
        if wrong or leak:
            errs.append(f"{lid} 占地不一致：缺 {wrong[:4]} 溢出 {leak[:4]}")
        # 入口点必须可通行，且在占地外
        if grid[py_][px_] not in DRIVABLE or (x0 <= px_ <= x1 and y0 <= py_ <= y1):
            errs.append(f"{lid} 入口点 ({px_},{py_}) 不可通行或在占地内：'{grid[py_][px_]}'")
    for zid, (ch, _n, (x0, y0, x1, y1), _u) in ZONES.items():
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if grid[y][x] != ch and not (zid == "ZN_PORT_APRON" and grid[y][x] in "cWA"):
                    errs.append(f"{zid} ({x},{y}) 应为 '{ch}' 实为 '{grid[y][x]}'"); break
    for pid, ((x, y), _d) in POINTS.items():
        if grid[y][x] not in DRIVABLE:
            errs.append(f"{pid} ({x},{y}) 落在不可通行格 '{grid[y][x]}'")
    for cid, cx, cy in CONTAINERS:
        if "".join(grid[cy][cx:cx + 3]) != "ccc":
            errs.append(f"集装箱 {cid} ({cx}-{cx+2},{cy}) 不完整")
    # 同字符地标数量（F×3、A×3、S×2）
    for ch, n in (("F", 3), ("A", 3), ("S", 2), ("N", 1), ("R", 1), ("J", 1), ("Y", 1)):
        k = len(components(grid, lambda c, ch=ch: c == ch))
        if k != n:
            errs.append(f"字符 '{ch}' 连通块 {k} 个，应为 {n}")
    if not any(e for e in errs if "占地" in e or "入口" in e or "应为" in e or "落在" in e or "连通块" in e):
        log(f"[OK] {len(LANDMARKS)} 个地标、{len(ZONES)} 个区域、{len(POINTS)} 个关键点、{len(CONTAINERS)} 个集装箱坐标与数据表一致")
    # 4. 车道连通：ROAD + CAUSEWAY 必须是 1 个连通块
    rc = components(grid, lambda c: c in ROADLIKE)
    if len(rc) != 1:
        errs.append(f"车道（. + h）分成 {len(rc)} 块：{[len(c) for c in rc]}")
    else:
        log(f"[OK] 车道 + 堤道桥面连通（{len(rc[0])} 格）")
    # 5. 双堤道连通两岸：分别封掉一条后仍连通；两条都封则东西断开
    def road_ok_without(block_ids):
        blocked = set()
        for cid, y0 in (("CW_1", 19), ("CW_2", 46)):
            if cid in block_ids:
                blocked |= {(x, y) for x in range(45, 54) for y in range(y0, y0 + 6)}
        mainland, island = (40, 21), (57, 21)
        d = bfs_dist_blocked(grid, mainland, blocked)
        return island in d
    def bfs_dist_blocked(grid, start, blocked):
        return bfs_dist([[("#" if (x, y) in blocked else grid[y][x]) for x in range(W)] for y in range(H)], start, lambda c: c in ROADLIKE)
    for cid, y0 in (("CW_1", 19), ("CW_2", 46)):
        deck = all(grid[y][x] == "h" for x in range(44, 55) for y in range(y0 + 1, y0 + 5))
        rail = all(grid[y0][x] == "e" or grid[y0][x] == "L" for x in range(44, 55)) and all(grid[y0 + 5][x] in "eL" for x in range(44, 55))
        if not (deck and rail):
            errs.append(f"{cid} 桥面/护栏不完整")
    ok1, ok2, ok0 = road_ok_without({"CW_2"}), road_ok_without({"CW_1"}), road_ok_without({"CW_1", "CW_2"})
    if ok1 and ok2 and not ok0:
        log("[OK] 北/南堤道各自独立连通东西两岸；两条都封锁时两岸断开（堤道是唯一通道）")
    else:
        errs.append(f"堤道连通性异常：仅北={ok1} 仅南={ok2} 都封={ok0}")
    # 6. 道路无死路：每条道路段两端都接到其他道路段；段图无桥（每段都在环上）
    def rect_overlap(a, b):
        return not (a[2] < b[0] or b[2] < a[0] or a[3] < b[1] or b[3] < a[1])
    segs = {r[0]: (r[2], r[3], r[4], r[5], r[6]) for r in ROADS}
    adj = {k: set() for k in segs}
    for a in segs:
        for b in segs:
            if a != b and rect_overlap(segs[a][:4], segs[b][:4]):
                adj[a].add(b)
    for k, (x0, y0, x1, y1, d) in segs.items():
        ends = [(x0, y0, x0, y1), (x1, y0, x1, y1)] if d == "EW" else [(x0, y0, x1, y0), (x0, y1, x1, y1)]
        for e in ends:
            if not any(rect_overlap(e, segs[o][:4]) for o in segs if o != k):
                errs.append(f"道路段 {k} 端头 {e} 是死路")
    # 桥边检测（Tarjan）
    idx, low, bridges, t = {}, {}, [], [0]
    def dfs(u, parent):
        idx[u] = low[u] = t[0]; t[0] += 1
        for v in adj[u]:
            if v not in idx:
                dfs(v, u); low[u] = min(low[u], low[v])
                if low[v] > idx[u]:
                    bridges.append((u, v))
            elif v != parent:
                low[u] = min(low[u], idx[v])
    dfs(next(iter(adj)), None)
    if len(idx) != len(adj):
        errs.append("道路段图不连通")
    if bridges:
        errs.append(f"道路段图存在桥边（断一条就成死胡同）：{bridges}")
    if not any("死路" in e or "桥边" in e or "段图" in e for e in errs):
        log(f"[OK] {len(segs)} 条道路段两端均接路口、段图 2-边连通（无死胡同；警车/玩家任何一段都有绕行）")
    # 7. 所有可驾驶格都能从道路到达（院子、停车场、沙滩没有被墙封死）
    dc = components(grid, lambda c: c in DRIVABLE)
    big = max(dc, key=len)
    iso = [c for c in dc if c is not big]
    if iso:
        errs.append(f"有 {len(iso)} 块可驾驶区域与路网隔绝：{[c[0] for c in iso][:6]}")
    else:
        log(f"[OK] 全部可驾驶格（{len(big)} 格，含院子/停车场/沙滩/码头）都能从路网开进去")
    return errs


ROUTES = [
    ("M1 扣押场 → 快喷·西", "CAR_IMPOUND_TARGET", ("LM_SPRAY_W", 6)),
    ("M1(G2) 扣押场 → 仓储交车区", "CAR_IMPOUND_TARGET", ("ZN_STORAGE_D", None)),
    ("M5 屋顶酒吧 → 码头 C1", "CAR_ROOFBAR_VAN", ("ZN_PORT_APRON", None)),
    ("M5 码头集装箱 → 仓储交车区", (36, 66), ("ZN_STORAGE_D", None)),
    ("M4 车行 → 拆车厂", "TRIG_AUTOWORLD", ("LM_CHOPSHOP", 7)),
    ("M4 拆车厂 → 车行交车区", "CAR_CHOP_TARGET", ("ZN_AUTOWORLD_D", None)),
    ("M7 Waxman → Rialto", "TRIG_WAXMAN", ("ZN_RIALTO", None)),
    ("M7 Rialto → 规划室院子", "CAR_RIALTO_VAN", ("ZN_RAUL_YARD", None)),
    ("M3 规划室 → Fleeca#1", "TRIG_RAUL", ("LM_FLEECA_1", 7)),
    ("M3 Fleeca#1 → Fleeca#2", (35, 9), ("LM_FLEECA_2", 7)),
    ("M3 Fleeca#2 → Fleeca#3", (12, 51), ("LM_FLEECA_3", 7)),
    ("M3 Fleeca#3 → 快喷·东", (66, 54), ("ZN_SPRAY_E_PAD", None)),
    ("M3 Fleeca#3 → 安全屋", (66, 54), ("LM_SAFEHOUSE", 7)),
    ("M8 Jack of Hearts → Venture 楼门", "TRIG_JOH", ("LM_VENTURE", 7)),
    ("M8 Venture 楼门 → 快喷·东", "VENTURE_DOOR", ("ZN_SPRAY_E_PAD", None)),
    ("M8 Venture 楼门 → Jack of Hearts", "VENTURE_DOOR", ("LM_JOH", 7)),
    ("M6 规划室 → 西基站", "CAR_RAUL_VAN", ("CELL_W", 7)),
    ("M6 西基站 → 南基站", (11, 41), ("CELL_S", 7)),
    ("M6 南基站 → 东基站", (41, 66), ("CELL_E", 7)),
    ("M6 东基站 → 规划室院子", (74, 28), ("ZN_RAUL_YARD", None)),
    ("M10 规划室 → 银行前庭", "CAR_RAUL_VAN", ("ZN_BANK_PLAZA", None)),
    ("M10 银行车库 → Y Hotel（经南堤道）", "CAR_BANK_ESCAPE", ("LM_YHOTEL", 7)),
]


def routes(grid):
    def pt(v):
        if isinstance(v, tuple):
            return v
        return POINTS[v][0]
    drv = lambda c: c in DRIVABLE
    print("\n关键路线（可驾驶格 BFS 最短步数，1 步 = 1 tile = 16 px）：")
    res = []
    for name, a, (bid, idx) in ROUTES:
        start = pt(a)
        d = bfs_dist(grid, start, drv)
        if bid in LANDMARKS:
            tgt = [LANDMARKS[bid][5]]
        else:
            x0, y0, x1, y1 = ZONES[bid][2]
            tgt = [(x, y) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]
        best = min((d[t] for t in tgt if t in d), default=None)
        res.append((name, best))
        print(f"  {name:<32} {best} tiles ≈ {best * 16 if best else '-'} px")
    return res


def export_json():
    data = {
        "level": "ViceCityMini", "size_tiles": [W, H], "tile_px": 16,
        "legend": {k: {"intgrid": v[0], "value": v[1], "compat_value": v[2], "desc": v[3]} for k, v in LEGEND.items()},
        "roads": [{"id": r[0], "name": r[1], "rect": r[2:6], "axis": r[6]} for r in ROADS],
        "landmarks": [{"id": k, "char": v[0], "name": v[1], "district": v[2], "rect": list(v[3]), "door": v[4],
                       "entry": list(v[5]), "building_id": v[6], "missions": v[7]} for k, v in LANDMARKS.items()],
        "zones": [{"id": k, "char": v[0], "name": v[1], "rect": list(v[2]), "use": v[3]} for k, v in ZONES.items()],
        "containers": [{"id": c, "rect": [x, y, x + 2, y]} for c, x, y in CONTAINERS],
        "points": [{"id": k, "xy": list(v[0]), "desc": v[1]} for k, v in POINTS.items()],
    }
    JSON_OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    if "--check" in sys.argv:
        grid = parse(ASCII_OUT.read_text(encoding="utf-8"))
    else:
        build()
        ASCII_OUT.write_text(render(), encoding="utf-8")
        export_json()
        print(f"wrote {ASCII_OUT.relative_to(HERE.parent.parent)} / {JSON_OUT.relative_to(HERE.parent.parent)}")
        grid = parse(ASCII_OUT.read_text(encoding="utf-8"))
    errs = check(grid)
    if "--routes" in sys.argv:
        routes(grid)
    if errs:
        print("\n校验失败：")
        for e in errs:
            print("  ✗", e)
        sys.exit(1)
    print("\n全部校验通过 ✅")
