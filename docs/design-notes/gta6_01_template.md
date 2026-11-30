# 01 · Vice City 浓缩版地图规格（`vice_city_mini`，80×80 tiles）

> GTA 6 改编 v0.1 · 坐标单位 **tile (x, y)**，左上 (0,0)，+x 东、+y 南；矩形一律写**闭区间** `x a–b, y c–d`
> 网格基准沿用 Harbor West：16×16 px/tile，80×80 tiles = **1280×1280 px = 160×160 m**（1 tile = 2 m）
> **唯一数据源**：[`../../design-notes/gen_vice_city_map.py`](../../design-notes/gen_vice_city_map.py)（`LANDMARKS` / `ZONES` / `POINTS` / `ROADS`）。本页所有坐标表都由该脚本的数据导出，**改坐标先改脚本 → 重新生成 → 跑校验 → 再改本页**。
> 输出：[`vice_city_ascii.txt`](../../design-notes/vice_city_ascii.txt)（ASCII 地图）、[`vice_city_entities.json`](../../design-notes/vice_city_entities.json)（地标/区域/关键点/道路，给 `GTA-开发` 写转换器直接读）
> 事实来源：`docs/research/gta6/01-map-leonida.md` §2–§4（方位为【推断】的抽象拓扑，不是游戏内精确地图；街道名为 Demo 原创命名）

---

## 1. 空间拓扑（锁定）

```text
          x0        x10       x20       x30       x40 44   54 55      x66   72 74  78 79
   y0-3   ████████████████ 北：高架桥墙（SOLID）████████████████████████████████████████████
   y4-9   ═══════════════ 北环路 ═══════════════ ┃e ~~海湾~~ e┃═══ 岛北路 ═══┃木┃沙 ┃海
   y10-18 Stockyard(Raul)  ║  Crosstown(JoH,F#1) ║ ~ Waxman ~ ║快喷·东│Washington ┃栈┃滩 ┃
   y19-24 ═══════════════ 一号干道 ══════════════╬══ 北堤道 CW_1 ══╬═ 岛一号横街 ═══┃道┃   ┃
   y25-31 Bayside(安全屋)  ║  Downtown(VCPD/扣押场)║ ~~~~~~~~~~ ║医院   │ Beach   ┃  ┃东基站
   y32-37 ═══════════════ 中线路 ═══════════════ ┃ ~~~~~~~~~~ ┃       │         ┃  ┃   ┃
   y38-45 Salton(西基站/拆车厂)║ Tequesta(Sinfrontera)║ ~~~~~~ ║Y Hotel│Ocean     ┃  ┃   ┃
   y46-51 ═══════════════ 二号干道 ══════════════╬══ 南堤道 CW_2 ══╬═ 岛二号横街 ═══┃  ┃   ┃
   y52-59 Rockridge(F#2,Venture)║ Balsero(车行/快喷·西)║ ~ Rialto ~ ║F#3  │ Beach    ┃  ┃   ┃
   y60-65 ═══════════════ 码头路 ═══════════════ ┃ ~~~~~~~~~~ ┃═══ 岛南路 ═══┃  ┃   ┃
   y66-71 Port VC 码头作业区（复用 Harbor West，南基站）┃ ~~~~ ┃ 岛南端沙滩 ~~~~~~~~~~~~~~~~
   y72-79 ~~~~~~~~~~~~~~~~~~~~~~~~ 南：大海（WATER，不可进入）~~~~~~~~~~~~~~~~~~~~~~~~~~~
             西环路 x4–9      中央大道 x21–26   东滨路 x38–43   岛西路 x55–60  海滨大道 x66–71
```

| 区块 | 范围（tile） | 内容 | 对应调研 |
|---|---|---|---|
| 西侧大陆 | x 4–43, y 4–71 | 8 个街区（2 列 × 4 行）+ 南侧 Port VC 码头 | 01 §2.1、§4.1 方案 A |
| 中间海湾 | x 44–54, y 4–71（护岸 `e` 在 x 44 / x 54，水面 x 45–53） | `WATER` 不可进入；两座湾中小岛 Waxman（北）、Rialto（南） | 01 §2.2（Rialto Islands / Waxman Island 在海湾） |
| 东侧 Vice Beach 岛 | x 55–77, y 4–71 | 岛西路 + 海滨大道两条南北路；北段 Washington Beach、南段 Ocean Beach；东侧木栈道 x 72–73、沙滩 x 74–77 | 01 §2.2（Ocean Beach 南端、Washington Beach 北段） |
| 大西洋 | x 78–79（东）、y 72–79（南） | `WATER` | — |
| 堤道 ×2 | 北 `CW_1`（路段 x 43–55, y 19–24；桥面 x 44–54, y 20–23）；南 `CW_2`（路段 x 43–55, y 46–51；桥面 x 44–54, y 47–50） | 4 格桥面 `h`（双向各 1 车道）+ 两侧护栏 `e`；**大陆 ↔ 岛唯一通道** | 01 §2.4、§4.1 设计要点 1 |

**分区与 Harbor West 的关系**：Port VC 码头作业区（y 66–71）与码头路（y 60–65）**逐行沿用 Harbor West 同 y 坐标的结构**（作业区水泥地 `_`、老码头仓库 `W` 原坐标 x 12–19, y 66–70、护边 `e` 在 y 71、南侧海水 y 72–79），见 §3。

### 1.1 尺度校验

| 路线（脚本 `--routes` 实测，可驾驶格 BFS 最短步数） | tiles | px | `muscle` 260 px/s 理想 | `van` 160 px/s 理想 |
|---|---|---|---|---|
{{ROUTES}}

> 与 Harbor West 一样“路短、靠追逐拉长”：任务限时按 **理想耗时 × 3 + 甩警 40~60 s** 估算（见 03 文档）。堤道桥面只有 11 tiles（176 px，`muscle` 0.7 s），它的价值是**瓶颈**而不是距离。

---

## 2. ASCII 地图（1 字符 = 1 tile，可直接对照 LDtk 网格涂刷）

> 由 `python3 docs/design-notes/gen_vice_city_map.py` 生成；顶部两行为 x 坐标十位/个位，左侧为 y 坐标。格式与 Harbor West 的 `map_ascii.txt` 完全相同（`game/tools/ascii_to_ldtk.py` 的行解析可直接读取，已实测 80×80）。

```text
{{ASCII}}
```

### 2.1 图例 → `Collision` IntGrid

| 字符 | 含义 | IntGrid | 值 | 降级值（现有 loader 只认 1–8 时） |
|---|---|---|---|---|
{{LEGEND}}

**沿用的 Harbor West 规则**：静态环境碰撞来自 IntGrid；集装箱 `c`、基站铁塔道具、围栏视觉等由道具场景自带碰撞（`c` 下层仍涂 `LOT`）；`B`/`a` 区用通用建筑模块填满，模块缝隙仍为 `SOLID`。

---

## 3. 港口码头：如何复用 Harbor West

| 项 | Harbor West（`docs/design/01` §2.5） | Vice City 浓缩版 | 复用方式 |
|---|---|---|---|
| 码头路 | y 60–65, x 4–75 | `RD_DOCK` y 60–65, x 4–43 | 同 y、截到海湾西岸 x 43 |
| 作业区水泥地 `_` | y 66–70, x 4–75 | `ZN_PORT_APRON`（x 4–43, y 66–70） | 同 y，截短 |
| 老码头仓库 `W` | x 12–19, y 66–70（8×5） | `LM_PORT_WH`（x 12–19, y 66–70，入口 (20, 68)） | **原坐标、原资产** `bld_warehouse_stack.png`，屋顶编号可改为 Port VC 编号 |
| 集装箱 ×8 | 码头 2 组：x 36–41, y 67–68；x 30–35, y 69–70 | C1–C4 原位 x 36–41, y 67–68；C5–C8 整组西移 6 tile 到 x 24–29, y 69–70 | 第二组西移是为了给南基站 `CELL_S` 让出车道（原位会把东南角围成死角，脚本校验会报“隔绝区域”） |
| 护边 `e` | y 71 | y 71, x 4–43 | 同 y |
| 南侧海水 | y 72–79 | y 72–79（全宽） | 同 y |
| 新增 | — | 南基站 `CELL_S`（x 42–43, y 66–67，交互点 (41, 66)） | 新道具 |

**集装箱编号（M5 搜索用）**：

| 编号 | 占地 | 编号 | 占地 |
|---|---|---|---|
{{CONTAINERS}}

---

## 4. 关键地标与任务点坐标总表（锁定）

### 4.1 建筑 / 地标（`Building` 实体矩形 = 占地，必须与资产占地完全一致）

{{LANDMARKS}}

> - **3 家 Fleeca** 分布在 3 个不同街区（Crosstown / Rockridge / Ocean Beach），M3 路线自北向南再跨堤道上岛，第 3 家出门正好撞上 3★ 堤道路障（03 文档 M3）。
> - **3 座基站** 西（Salton）/ 南（Port VC）/ 东（Vice Beach 沙滩），对应原作“东/南/西三座基站”（调研 03 §3 M6）。东基站在沙滩上，车辆从木栈道缺口 x 72–73, y 27–30（沙滩坡道）开下去，沙滩降速 = 天然难点。
> - **2 处快喷车坊**：大陆一处（Balsero，紧邻码头路，覆盖 M1/M4/M5/M8 的大陆追逐）+ 岛上一处（Washington Beach，覆盖 M3 第 3 家 / M7 / M10 上岛后的甩警）。两处隔着海湾，**带星过堤道 → 岛上喷漆**是推荐的高手路线。
> - Sinfrontera 银行地下车库出入口 `ZN_BANK_GARAGE` 直通东滨路 → 南堤道西口，正对“银行 → 堤道 → 岛”的 M10 逃亡动线。
> - 医院放在岛上（Washington Beach）：大陆上 Busted 回警局、Wasted 回岛上医院，两种复活点分在海湾两侧，避免复活后立刻被同一批警车围住。

### 4.2 区域（非建筑矩形）

{{ZONES}}

### 4.3 关键点（单 tile，实体 pivot 放在该 tile 中心）

{{POINTS}}

### 4.4 道路段

| ID | 名称 | 范围（含两侧人行道） | 走向 | 截面 |
|---|---|---|---|---|
{{ROADS}}

- 所有道路统一 6 格截面：人行道 1 + 车道 4 + 人行道 1（双向各 1 车道，车道宽 2 tiles）；与 Harbor West 环路截面相同，`RoadWaypoint` 规则不变（直道 8 tiles 一个点、路口进入/驶出点）。
- 堤道：两侧人行道换成护栏 `e`（**桥上不刷行人、不刷停车**），桥面 `h` 只走交通与警车；NPC 限速 120 px/s。
- 靠右行驶、0° = 东，与 Harbor West 一致。

---

## 5. 校验结论（脚本自动检查，任何一项失败脚本退出码 1）

| # | 检查项 | 结果 |
|---|---|---|
{{CHECKS}}

运行：`cd /workspace/gta-demo && python3 docs/design-notes/gen_vice_city_map.py --routes`；只校验现有 ASCII：`--check`。文档坐标一致性另由 [`../../design-notes/check_gta6_design.py`](../../design-notes/check_gta6_design.py) 检查（见 [README §6](README.md#6-校验改任何坐标或任务后必跑)）。

---

## 6. LDtk 落地规格（对照 `game/tools/ascii_to_ldtk.py`）

### 6.1 项目与 Level

| 项 | 值 |
|---|---|
| 文件 | `game/levels/vice_city_mini.ldtk`（新文件，**不改** `harbor_west.ldtk`） |
| Level | `ViceCityMini`，1280×1280 px（80×80），网格 16 px |
| 图层结构 | 与 Harbor West 完全相同：`Entities` / `RoadGraph` / `Props` / `BuildingFootprint` / `Collision`(IntGrid) / `RoadMarkings` / `Ground` |
| 运行时切换 | `scenes/main.tscn` 根节点 `Ldtk Map Path` = `res://levels/vice_city_mini.ldtk`（G2 起），同一时间单 Level |

### 6.2 `Collision` IntGrid 扩展（9–11）

| 值 | 标识 | 编辑器/雷达色（必须在色板内，见 04 文档 §1.2） | 角色可走 | 车辆可开 | 挡子弹 | 挡视线 | 地表修正 / 规则 |
|---|---|---|---|---|---|---|---|
| 1–8 | 同 Harbor West | 同 Harbor West | — | — | — | — | 不变 |
| **9** | `SAND` | `sand #F0C27A` | ✓ | ✓ | ✗ | ✗ | 车辆抓地 ×0.6、极速 ×0.7（调研 01 §4.1 建议）；胎痕换沙地扬尘；行人游走可选 |
| **10** | `BOARDWALK` | `brown #5C341C` | ✓ | ✗ | ✗ | ✗ | 仅步行：需新增“只挡车辆”的碰撞层（现有 `BARRIER_LOW` 人车都挡，不能直接复用）；行人密度 ×2 |
| **11** | `CAUSEWAY` | `asphalt_l #5F5F73` | ✓ | ✓ | ✗ | ✗ | 与 `ROAD` 同手感；**不刷行人/停放车**；`RoadWaypoint` 照放；雷达用 `asphalt_l` 区分桥面；3★ 时堤道口 `RoadblockPoint` 优先级最高 |
| 2 | `WATER`（复用） | 现值 | ✗ | ✗ | ✗ | ✗ | 海湾、大西洋；角色/车辆误入（被撞飞）= 立即推回最近可通行格（不做游泳） |

**现有代码兼容**：`ascii_to_ldtk.py` 的 `LEGEND` 对未知字符一律回落为 `1 SOLID`（实测：直接跑本 ASCII 会把 `h`/`z`/`w` 全部变成墙，堤道不通）。G2 前 `GTA-开发` 二选一：
1. **推荐**：新建 `tools/vice_ascii_to_ldtk.py`（或给现脚本加 `--spec vice_city_entities.json`），LEGEND 增加 `{"h": 11, "z": 9, "w": 10, "a": 1, "R": 1, "J": 1, "N": 1, "F": 1, "Y": 1, "A": 1, "U": 1, "K": 1, "Q": 1, "V": 1, "I": 1}`，地标/实体从 JSON 读取（不再硬编码 Harbor West 坐标）；`ldtk_writer.INTGRID` 追加 `(9,"SAND",…)(10,"BOARDWALK",…)(11,"CAUSEWAY",…)`；`CityMap.Cell` 与 `ldtk_loader.NAME_TO_CELL` 同步加 `sand/boardwalk/causeway`。
2. **灰盒兜底**：用 JSON 里每个图例的 `compat_value` 降级（`SAND→8 GRASS`、`BOARDWALK→3 BARRIER_LOW`（灰盒期木栈道人也上不去，可接受）、`CAUSEWAY→4 ROAD`），手感略有偏差但可立即跑通。

### 6.3 Entity 放置清单（`Entities` 图层）

> 字段沿用 `docs/design/01` §3.5；**新增实体**按调研 01 §4.3：`MissionGiver`、`RobberyTarget`、`Roadblock`（= 现有 `RoadblockPoint` 加 `causeway` 标记）、`CellTower`。

| 实体 | 位置（tile） | 关键字段 |
|---|---|---|
| `PlayerSpawn` | `SPAWN_PLAYER` (12, 25) | `angle_deg=270`，`is_default=true` |
| `RespawnPoint` Hospital | `RESPAWN_HOSPITAL` (60, 26) | — |
| `RespawnPoint` PoliceStation | `RESPAWN_POLICE` (29, 29) | — |
| `MissionGiver` Raul | `TRIG_RAUL` (13, 15) | `giver_id="raul"`，`missions=["gta6_m3","gta6_m6","gta6_m10"]`，`marker=Ring` |
| `MissionGiver` Brian（屋顶酒吧） | `TRIG_ROOFBAR` (17, 25) | `giver_id="brian"`，`missions=["gta6_m5"]` |
| `MissionGiver` Boobie / Dre'Quan | `TRIG_JOH` (30, 9) | `giver_id="boobie"`，`missions=["gta6_m8"]` |
| `MissionTrigger` M7 | `TRIG_WAXMAN` (49, 16) | `mission_id="gta6_m7"` |
| `MissionTrigger` M1（G2 版） | `TRIG_IMPOUND` (35, 32) | `mission_id="gta6_m1_vc"`，`requires_on_foot=true` |
| `MissionGiver` Randy | `TRIG_AUTOWORLD` (30, 60) | `giver_id="randy"`，`missions=["gta6_m4"]` |
| `RobberyTarget` ×3 | `LM_FLEECA_1` 入口 (35, 9)；`LM_FLEECA_2` 入口 (12, 51)；`LM_FLEECA_3` 入口 (66, 54) | `type=fleeca`，`target_id="fleeca_1/2/3"`，`hold_sec=4.0`，`heat_on_complete=见 03 文档` |
| `RobberyTarget` 银行 | `BANK_DOOR` (31, 44) | `type=bank`，`target_id="sinfrontera"`，`interior="ui_overlay"` |
| `CellTower` ×3 | `CELL_W` 交互点 (11, 41)；`CELL_S` 交互点 (41, 66)；`CELL_E` 交互点 (74, 28) | `tower_id="W"/"S"/"E"`，`plant_sec=3.0` |
| `MissionTarget` | `ZN_STORAGE_D`（x 15–17, y 29–31）；`ZN_AUTOWORLD_D`（x 28–31, y 56–59）；`ZN_RIALTO`（x 47–51, y 52–56） | `mission_id` 见 03 文档各任务 |
| `SprayShop` ×2 | `ZN_SPRAY_W_PAD`（x 33–36, y 57–59）`door_angle_deg=90`；`ZN_SPRAY_E_PAD`（x 61–64, y 13–15）`door_angle_deg=90`（两处都是建筑在北、停车坪在南） | `cost=100`（与 Harbor West 一致） |
| `RoadblockPoint` ×4 | `RB_CW1_W` (43, 21)、`RB_CW1_E` (55, 21)、`RB_CW2_W` (43, 48)、`RB_CW2_E` (55, 48) | `angle_deg=90`（横跨东西向桥面），`min_wanted=3`，新增 `causeway=true`（优先选用） |
| `RoadblockPoint` ×4（街面） | 中央大道 (24, 13)、东滨路 (40, 41)、岛西路 (58, 34)、海滨大道 (69, 56) | `min_wanted=3`；均为南北向道路，`angle_deg=0`（车头朝东横跨路面，同 Harbor West Pier Ave 规则） |
| `CarSpawn`（任务车） | `CAR_ROOFBAR_VAN` (19, 25)、`CAR_RAUL_COMPACT` (13, 16)、`CAR_IMPOUND_TARGET` (34, 29)、`CAR_CHOP_TARGET` (17, 41)、`CAR_RAUL_VAN` (17, 16)、`CAR_RIALTO_VAN` (49, 54)、`CAR_BANK_ESCAPE` (37, 41)、`CAR_BANK_BUS` (32, 45)、`CAR_VENTURE_1` (12, 58)、`CAR_VENTURE_2` (15, 58) | `mission_only=true`，`vehicle_id` 见 §4.3 |
| `CarSpawn`（停放） | 每个街区路边 1~2 辆，共 14 辆：大陆 `compact`×5、`taxi`×3、`van`×2；岛上 `compact`×2、`muscle`×1（海滨大道 (68, 30)）、`taxi`×1 | `respawn_sec=60` |
| `PoliceSpawn` | Cruiser：(29, 33)（警局门前中线路）、(57, 30)、(40, 62)；Foot：(28, 29)、(30, 29) | 与 Harbor West 规则一致 |
| `Pickup` | pistol (19, 25)；smg (36, 45)（银行前庭角落）；armor (49, 15)（Waxman）、(25, 66)；medkit (60, 27)、(20, 57)；cash ×6 分散 | 数值同 Harbor West |

### 6.4 `Props` / `BuildingFootprint`

| 类别 | 内容 |
|---|---|
| 复用 Props | `container`（C1–C8）、`fence_seg`（所有 `f`）、`lamp`、`hydrant`、`dumpster`、`barrier_concrete`（银行前庭 2 个） |
| 新 Props | `palm`（木栈道 / 沙滩 / 海滨大道东侧人行道，每 4 tiles 一棵）、`prop_cell_tower`（2×2，铁塔 + 围栏，P0）、`beach_umbrella`、`lifeguard_tower`（沙滩装饰，P1）、`traffic_cone`（M9 用，P1） |
| 新 `building_id` | `raul_planning`、`jack_of_hearts`、`sinfrontera_bank`、`y_hotel`、`fleeca`、`rooftop_bar`、`storage`、`venture_apts`、`auto_world`、`impound_booth`、`deco_a/deco_b/deco_c`（Ocean Beach Art Deco 模块，填 `a` 区） |
| 复用 `building_id` | `police`、`clinic`（医院先换皮）、`safehouse`、`spray`、`warehouse`、`shop_a`/`apt_a`/`apt_b`/`office_a`（填 `B` 区） |

### 6.5 导出校验（在 Harbor West §3.7 基础上新增）

- [ ] `Collision` 无 0 值；`CAUSEWAY` 只出现在 x 44–54 的两条堤道上。
- [ ] 两条堤道各有 2 个 `RoadblockPoint(causeway=true)`；`RoadGraph` 在封掉任一堤道后仍强连通（脚本已验证 tile 层面，LDtk 路点层面由开发复验）。
- [ ] `CellTower` 3 个、`RobberyTarget(type=fleeca)` 3 个、`SprayShop` 2 个、`MissionGiver` ≥ 3 个。
- [ ] 所有 `Building` 矩形与本页 §4.1 一致（`check_gta6_design.py` 读 JSON 比对）。
