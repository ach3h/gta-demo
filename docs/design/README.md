# 《港湾西区 Harbor West》GTA-Advance 风格 Sprite-Stacking Demo · 策划文档索引

> 版本：**v0.1 MVP**（首版策划，2026-11-30）
> 引擎 / 工具链：Godot 4（4.4+ 稳定版，团队锁定同一小版本）· Sprite-Stacking 伪 3D · LDtk 1.5.x 关卡编辑
> 参考对象：GBA《Grand Theft Auto Advance》——俯视角复古像素都市犯罪沙盒
> 读者：策划 / 程序 / `GTA-美术`

---

## 1. 文档导航

| # | 文件 | 内容 | 主要读者 |
|---|------|------|----------|
| — | `README.md` | 本页：导航、版本、术语与单位基准 | 全员 |
| 0 | [`00_overview_mvp.md`](00_overview_mvp.md) | Demo 定位、MVP 范围（做/不做）、核心循环、操作映射、镜头规则 | 全员 |
| 1 | [`01_world_and_map.md`](01_world_and_map.md) | 世界观基调、80×80 tiles 街区布局（ASCII）、地标、LDtk 图层/IntGrid/Entity 规格 | 关卡、程序、美术 |
| 2 | [`02_vehicles_and_handling.md`](02_vehicles_and_handling.md) | 5 款 P0 载具、手感数值表、驾驶物理、上下车/抢车、碰撞伤害、损毁阶段 | 程序、美术 |
| 3 | [`03_weapons_wanted_and_mission.md`](03_weapons_wanted_and_mission.md) | 武器/道具数值、通缉 1~3 星、警力响应、消星、示例任务 | 程序、策划 |
| 4 | [`04_state_machines_and_ui.md`](04_state_machines_and_ui.md) | 玩家/载具/通缉/任务状态机、HUD 信息架构与 ASCII 线框 | 程序、UI 美术 |
| 5 | [`05_art_asset_list_and_acceptance.md`](05_art_asset_list_and_acceptance.md) | 美术资产清单（P0/P1、命名、尺寸、层数）、MVP 验收清单 | 美术、程序、QA |

辅助文件：`../design-notes/gen_map.py`（生成 01 文档中 ASCII 地图的脚本，改布局请改脚本再重新生成）。

### 1.1 GTA 6 改编（增量文档，`gta6/`）

在本 MVP 之上的 GTA 6 改编规格：新关卡 `vice_city_mini`（80×80）、Jason / Lucia 双主角、地面劫案主线 M1 + M5 → M4 → M7 → M3 → M8 → M6 → M10、飞行任务核对、分辨率与色板统一决议。**上表 00–05 保持有效，`gta6/` 只做增量。**

| # | 文件 | 内容 | 主要读者 |
|---|------|------|----------|
| — | [`gta6/README.md`](gta6/README.md) | GTA 6 改编总览、G1–G4 里程碑、设计原则、历史差异结论、校验方法 | 全员 |
| 1 | [`gta6/01_vice_city_map_spec.md`](gta6/01_vice_city_map_spec.md) | Vice City 80×80 ASCII、坐标总表、LDtk IntGrid 9–11 / 实体规格 | 关卡、程序、美术 |
| 2 | [`gta6/02_characters_and_factions.md`](gta6/02_characters_and_factions.md) | 双主角、配角、阵营关系、角色资产 | 程序、美术 |
| 3 | [`gta6/03_ground_missions_spec.md`](gta6/03_ground_missions_spec.md) | M1 + 7 个核心地面任务规格、P2 摘要、飞行任务核对表 | 程序、QA |
| 4 | [`gta6/04_art_and_dev_alignment.md`](gta6/04_art_and_dev_alignment.md) | 分辨率 / `#FF5FA2` 色板决议、美术与开发增量、G1–G4 验收 | 美术、程序、QA |

GTA 6 辅助文件：`../design-notes/gen_vice_city_map.py`（Vice City 地图唯一数据源）、`../design-notes/check_gta6_design.py`（文档一致性检查）。

**冲突裁决顺序**：数值以各专题文档的数值表为准；单位与命名以本 README 为准；若两份文档矛盾，以编号较小的文档 + 本 README 为准，并提 issue 修正另一份。

---

## 2. 全局基准（所有文档统一，禁止各自另定）

| 项 | 取值 | 说明 |
|----|------|------|
| 基础瓦片 | **16×16 px** | LDtk 网格、Tileset、IntGrid 全部 16 px |
| 基准逻辑分辨率 | **480×270**（16:9） | Godot `display/window/size/viewport_width=480`、`viewport_height=270`；可见 30×16.9 tiles |
| 拉伸模式 | `stretch/mode = canvas_items`，`aspect = keep` | 1080p 下 4×、4K 下 8× 整数缩放；镜头缩放到 0.75 时 1080p 为 3× 仍是整数 |
| 致敬 GBA | GBA 240×160 = 15×10 tiles；我们 480×270 ≈ 横向 2× GBA 视野 | 同时保证 12 px 中文像素字可读 |
| 纹理过滤 | Nearest，关闭 Mipmap，无损压缩 | `rendering/textures/canvas_textures/default_texture_filter = Nearest` |
| 像素对齐 | `rendering/2d/snap/snap_2d_transforms_to_pixel = true` | 镜头位置按逻辑像素取整（zoom=1 时） |
| 物理帧 | 60 Hz | `physics/common/physics_ticks_per_second = 60` |
| 地图尺寸 | **80×80 tiles = 1280×1280 px = 160×160 m** | 单个 LDtk Level `HarborWest` |
| 世界坐标 | 原点左上，+X 向右（东），+Y 向下（南），角度 0° = 朝东，顺时针为正 | 与 Godot 2D 一致 |
| 镜头 | 固定正北朝上，**不旋转** | Sprite-Stacking 的高度偏移恒为屏幕向上 |

### 2.1 单位换算

| 量 | 单位 | 换算 |
|----|------|------|
| 距离 | px（逻辑像素） | **1 tile = 16 px = 2 m；1 m = 8 px** |
| 速度 | px/s | km/h ≈ px/s × 0.45（例：260 px/s ≈ 117 km/h） |
| 加速度 | px/s² | — |
| 角速度 | °/s | — |
| 时间 | s | 帧数只用于动画，逻辑一律用秒 |
| 金钱 | $（整数） | HUD 显示 8 位补零：`$00001250` |
| 生命 / 护甲 / 载具耐久 | HP（整数） | 玩家 HP 上限 100，护甲上限 100 |
| 通缉 | 热度 Heat（0~150）→ 星级 0~3 | 阈值见 03 文档 |

### 2.2 Sprite-Stacking 约定

| 项 | 约定 |
|----|------|
| 切片朝向 | 所有切片按**车头/正面朝东（+X，0°）**绘制 |
| 切片排序 | 精灵表横向排列，**最左 = 第 0 层（最底层）**，向右逐层升高 |
| 帧尺寸写法 | `长(X)×宽(Y)`，如车辆 `32×16` 表示车长 32 px、车宽 16 px |
| 层间距 | 默认 **1 px / 层**（屏幕向上偏移，`layer_spacing = 1.0`） |
| 超宽精灵表 | 表宽 > 4096 px 时换行：每行 16 帧，从左到右、从上到下 |
| 排序 | 以物体底面中心 Y 做 Y-Sort |
| 阴影 | 运行时绘制第 0 层的黑色剪影，偏移 (+2,+2) px，透明度 40% |
| 静态建筑 | 不旋转的建筑在加载时可烘焙（Bake）为单张纹理以节省绘制 |
| 建筑高度 | 逻辑层数 ≤ 40；允许"唯一切片 + `*_stack.json` 层映射"减少绘制量（见 05 §A2） |
| 遮挡透明 | 玩家被建筑上层切片遮挡时，该建筑 0.2 s 内淡至 50% 透明 |

---

## 3. 统一命名表（各文档必须一致）

### 3.1 载具 ID

| ID | 中文名 | 英文显示名 | 优先级 |
|----|--------|-----------|--------|
| `compact` | 街车 | Compact | P0 |
| `taxi` | 出租车 | Taxi | P0 |
| `muscle` | 肌肉跑车 | Muscle | P0 |
| `cruiser` | 警车 | Cruiser | P0 |
| `van` | 厢式货车 | Van | P0 |
| `moto` | 摩托 | Moto | P1 |

### 3.2 武器 / 道具 ID

`fist`（拳头）· `pistol`（手枪）· `smg`（冲锋枪）· `medkit`（急救包）· `armor`（防弹衣）· `cash`（钞票）

### 3.3 地标 ID

| ID | 名称 | 作用 |
|----|------|------|
| `LM_WAREHOUSE` | 老码头仓库 Old Dock Warehouse | 任务起点 |
| `LM_SPRAY` | 快喷车坊 Quick Spray | 修车 + 清星 |
| `LM_GAS` | 海风加油站 Seabreeze Gas | 爆炸油桶点 |
| `LM_POLICE` | 港湾西区警局 Harbor West PD | 警力出生点、Busted 复活点 |
| `LM_FOUNTAIN` | 喷泉环岛 Fountain Circle | 中心地标（主干道交汇） |
| — | 北岸废车场 Northshore Scrapyard | 任务交货点 |
| — | 港湾诊所 Harbor Clinic | Wasted 复活点 |
| — | 安全屋 Safehouse | 新游戏出生点 |
| — | 集装箱停车场 Container Lot | 掩体区 |

### 3.4 状态名（代码枚举名即此名，区分大小写）

| 状态机 | 状态 |
|--------|------|
| 玩家 `PlayerState` | `Idle` / `Move` / `Attack` / `EnterVehicle` / `Driving` / `ExitVehicle` / `Wasted` / `Busted` |
| 载具 `VehicleState` | 占用区：`Parked` / `DrivenByNPC` / `DrivenByPlayer`；损毁区：`Intact`（默认）/ `DamagedSmoke` / `Burning` / `Exploded` |
| 通缉 `WantedState` | `Clear` / `ActiveChase` / `SearchingCooldown` / `Escaped` |
| 任务 `MissionState` | `Idle` / `Active` / `ObjectiveComplete` / `Success` / `Failed` |

---

## 4. 术语表

| 术语 | 含义 |
|------|------|
| Sprite-Stacking（切片堆叠） | 把物体按高度切成多张俯视切片，逐层向上偏移绘制，旋转时产生伪 3D 体积感 |
| 切片 / 层（Slice / Layer） | 精灵表中的一帧，代表物体在某一高度的横截面 |
| 逻辑像素 | 480×270 画布中的一个像素；所有尺寸数值都用逻辑像素 |
| Tile | 16×16 px 网格单元 |
| IntGrid | LDtk 的整数网格图层，用于碰撞/地表类型 |
| Entity | LDtk 实体（出生点、触发器、路点等），带自定义字段 |
| RoadGraph | 由 `RoadWaypoint` 实体连成的有向图，供 NPC 交通与警车寻路 |
| 热度 Heat | 犯罪累积值，决定警星 |
| 警星 Wanted Star | 1~3 星通缉等级（MVP 封顶 3 星） |
| 消星 | 通缉清零，方式：脱离视线冷却 或 进入快喷车坊 |
| Wasted | 玩家死亡（HP ≤ 0） |
| Busted | 玩家被捕 |
| 前瞻偏移 Look-ahead | 镜头朝移动/瞄准方向偏移，让玩家看到前方更多路面 |
| P0 / P1 | P0 = 跑通核心循环必需；P1 = 丰富体验，可在 MVP 后补 |

---

## 5. 范围红线（摘要，详见 00）

- **不做**：完整剧情、帮派系统、室内场景切换、游泳、飞机/船、多人、存档系统（MVP 仅单局）、车内射击（P1）。
- **只做**：一个 80×80 tiles 街区 + 5 款车 + 3 种武器 + 1~3 星通缉 + 1 个递送任务 + 1 个惹事逃脱挑战。
