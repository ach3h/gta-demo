# GTA Advance 风格 Sprite-Stacking 2.5D 俯视角 Demo（Godot 4.3 / 4.4）

纯 GDScript、零插件、零外部依赖的 GBA《GTA Advance》式俯视角开放城市 Demo：
**Sprite Stacking**（多层切片叠加 + 相对相机的透视倾斜）、街机驾驶/手刹漂移、上下车、
行人、0–5 星通缉与警车追捕、雷达小地图，地图可用内置程序化街区或 **LDtk** 关卡。

本工程已与协作者产出对齐（`/workspace/gta-demo/docs/design/*`、`/workspace/gta-demo/assets/*`），
设计文档是数值权威；美术素材通过 `ArtLibrary` 接入，缺图自动回退到程序化 GBA 调色板占位切片。

## 1. 运行

```bash
godot --path /workspace/gta-demo/game          # 编辑器: godot -e --path ...
# 本机（box）已安装: ~/.local/bin/godot (4.3.stable)  ~/.local/bin/godot-4.4 (4.4.1)
```
- 默认地图：**GTA 6 罪城浓缩版** `res://levels/vice_city.ldtk`（ViceCityMini 80×80，Jason 主控 + Lucia 同伴，
  8 个地面主线任务，见 §10）。
- 设计地图 *Harbor West*：在 `scenes/main.tscn` 的根节点 Inspector 把 `Ldtk Map Path` 设为
  `res://levels/harbor_west.ldtk`（带 GTA 6 M1 换皮任务 `gta6_m1`）；设为空 = 内置程序化测试街区。
- 直接开某个任务：`godot --path . -- --mission=gta6_m3`（或根节点 `Start Mission`）。
- 画面：480×270 基础分辨率（16 px tile，1 m = 8 px），`canvas_items` + `snap_2d_transforms_to_pixel`，
  窗口 1440×810（整数 3×），全部纹理 Nearest 过滤。

## 2. 操作

| 键 | 步行 | 驾驶 |
|----|------|------|
| W A S D / 方向键 | 移动 | 油门 / 刹车·倒车 / 转向 |
| 空格 | — | 手刹（低抓地 → 漂移 + 胎痕） |
| E / F | 靠近车门上车（提示 “[E] 上车”） | 下车（“[E] 下车”；>30 px/s 先自动刹车 ≤1 s） |
| Q / H | — | 警车警笛开/关 |
| J / Ctrl / 鼠标左键 | 开枪（60° 锥形自动瞄准） | — |
| C | 切换 Jason / Lucia（两人都步行，或同车） | 同左 |
| Enter | 跳过剧情卡 / 任务失败后重试 | 同左 |
| R | 重置（重新加载场景） | 同左 |
| F1 / F2 / F3 / F4 / F5 | 调试：任务菜单（1–9 直接开任务）/ 完成当前目标 / 传送到导航目标 / Lucia 囚服 / 重置进度 | 同左 |

HUD（设计 04 §6.3）：左上生命条 / 车况条 + 按键帮助；右上 5 颗通缉星（逃脱中闪烁）；
左下 64×64 雷达（1 px = 8 世界 px，红蓝闪烁的是追捕警车）；右下 KM/H（`use_mph` 切 MPH）+ 车名弹出；
底部中间交互提示；中央通知 / BUSTED / WASTED。

## 3. 目录结构

```
game/
├─ project.godot            输入映射 / 480x270 / Nearest / 物理层命名 / GL Compatibility
├─ export_presets.cfg       Linux / Windows / Web 预设
├─ scenes/main.tscn         根节点 GameWorld (scripts/game.gd)
├─ scripts/
│  ├─ game.gd               组装世界、生成实体、信号连线、重置 / BUSTED / WASTED
│  ├─ core/  sprite_stack_2d.gd   SpriteStack2D 渲染核心
│  │         procedural_slices.gd 程序化 GBA 占位切片（车/行人/建筑/道具/地面图集）
│  │         art_library.gd       美术素材接入（manifest.json / 设计命名），缺图回退
│  │         gba_palette.gd       32 色调色板（assets/palettes/gta_gba_32.hex）+ HUD 色
│  │         physics_layers.gd    碰撞层常量   wanted_manager.gd  通缉（热度模型）
│  ├─ vehicles/ vehicle_controller.gd 街机车辆物理 / 伤害阶段 / 警灯   vehicle_factory.gd 5 种车数值
│  │            skid_marks.gd        胎痕池
│  ├─ player/   player_controller.gd 步行、上下车、车门安全检测
│  ├─ camera/   gta_camera.gd        平滑跟随、前瞻、速度缩放、震屏
│  ├─ world/    city_map.gd   地图数据→TileMapLayer/碰撞/建筑/道具；内置街区生成；查询 API
│  │            ldtk_loader.gd LDtk 1.x 解析   building.gd / building_catalog.gd   prop.gd
│  ├─ ai/       pedestrian_ai.gd  police_ai.gd  population_manager.gd（行人/警车调度/BUSTED）
│  ├─ ui/       hud.gd  minimap.gd
│  └─ vfx/      explosion_fx.gd
├─ assets/                  美术交付副本（tools/sync_art_assets.sh 从 ../assets 同步）
├─ levels/harbor_west.ldtk  由设计 ASCII 地图生成的 80×80 LDtk 关卡
├─ fonts/gta_ui_font.otf    Fusion Pixel 12px 中文子集（OFL）
├─ tests/  run_tests.sh  lint_warnings.sh  smoke_test.gd  capture_previews.gd
├─ tools/  ascii_to_ldtk.py  ldtk_writer.py  make_ui_font.py  sync_art_assets.sh
└─ previews/                xvfb 实机截图
```

## 4. Sprite Stacking 与美术切片规范

`SpriteStack2D`（`class_name`，可直接加到任意 Node2D 下）在一个 `_draw()` 中从底到顶绘制切片：
每层偏移 `(0, -h·vertical_lift) + clamp(rel · perspective_strength · h)`，`rel` = 物体相对相机中心的位置，
因此越靠屏幕边缘的高物体越向外倾（GTA Advance 式伪透视）。阴影是独立子节点（绝对 z），
`SILHOUETTE`（底层剪影）或 `EXTRUDED_RECT`（建筑挤出矩形）。离屏物体不重绘（`cull_margin`）。

| 属性 | 说明 |
|------|------|
| `spritesheet` + `slice_count` | 横向条带，**第 0 帧 = 最底层**；或直接给 `slices: Array[Texture2D]` |
| `layer_map` | 逻辑层 → 帧号（设计 05 §A3：一帧可重复多层） |
| `layer_spacing` | 每层像素间距（车/建筑 1 px） |
| `stack_rotation` / `follow_parent_rotation` | 切片朝向；美术**默认朝 +X（东）** |
| `perspective_strength` / `perspective_max` | 透视强度（每物体可调，建筑 0.004，车 0） |
| `shadow_mode` `shadow_offset`(2,2) `shadow_alpha`(0.4) `shadow_z_index` | 阴影 |
| `set_layer_texture(i, tex)` | 运行时替换某层（警灯、走路腿部动画） |

**交付文件**（任选其一，`ArtLibrary` 按顺序查找）：
1. 设计命名：`assets/vehicles/veh_<id>_stack.png`、`assets/buildings/bld_<id>_stack.png`、`assets/props/prop_<id>_stack.png`，
   可选同名 `.json`：`{"frame_w","frame_h","layers","layer_map":[...]}`；
2. `assets/manifest.json` 条目（当前美术批次）：`MANIFEST_ALIASES` 映射 `cruiser→police_cruiser`、`muscle→sports_car`、
   `taxi→sedan`、`shop_a→corner_shop`、`player→player_topdown`，读取 `frames / frame_size / collision`。

规格：横向条带、透明底、32 色调色板、1 px 深色描边、居中、朝 +X；
车辆尺寸 compact 28×14×8、taxi 32×16×10、muscle 32×16×9、cruiser 32×16×11（**最顶层 = 警灯层**；
可另交 `veh_cruiser_lightbar.png` = [红闪, 蓝闪] 两帧，否则自动由顶层红蓝互换生成）、van 36×18×14；
建筑每层 1 px、最多 40 层，占地 = tile 整数倍；道具见 `ProceduralSlices.PROP_SPECS`。
同步新素材：`tools/sync_art_assets.sh`；测试/调试强制占位：`ArtLibrary.enabled = false`。

## 5. LDtk 接入（设计 01 §3）

运行时自研解析器 `LDtkLoader.load_file(path, level="")`（无需插件，支持外部 `.ldtkl`、旧版稀疏 IntGrid）：

- **IntGrid `Collision`**（16 px）：`1 SOLID` `2 WATER` `3 BARRIER_LOW` `4 ROAD` `5 SIDEWALK` `6 ALLEY` `7 LOT` `8 GRASS`
  （按值标识符映射，大小写不敏感）。SOLID→WORLD 碰撞（挡视线）；WATER/BARRIER_LOW→LOW_OBSTACLE（不挡视线）；
  GRASS 抓地 ×0.7、极速 ×0.8。地面瓦片、路沿、双黄线、斑马线、虚线由 `CityMap` 按 IntGrid 自动铺（使用美术 road_tileset）。
- **实体图层** `Entities` / `RoadGraph` / `Props` / `BuildingFootprint` 全部读取；位置统一换算为矩形中心（处理 pivot）。
  | 实体 | 字段 |
  |------|------|
  | `PlayerSpawn` | `angle_deg`, `is_default` |
  | `CarSpawn` | `vehicle_id`(compact/taxi/muscle/cruiser/van), `angle_deg`, `color_variant`(-1 随机), `locked`, `mission_only` |
  | `Building`（pivot 0,0，可缩放=占地） | `building_id`(warehouse/police/spray/gas_shop/gas_canopy/clinic/safehouse/shop_a/apt_a/apt_b/office_a/generic), `angle_deg`, `layers`, `overhead`, `bake` |
  | `Prop` | `prop_id`(lamp/barrel_red/gas_pump/container/barrier_concrete/dumpster/phonebooth/fountain/fence_seg/hydrant/bollard/crate/palm/tree/bin), `angle_deg` |
  | `PoliceSpawn` | `kind`, `min_wanted` |
  | `RoadWaypoint` | `next`(Array<EntityRef>) → `data["road_graph"]` |
  | `RespawnPoint` / `MissionTrigger` / `MissionTarget` / `SprayShop` | 解析并保留在 `CityMap.get_entities()` 供任务系统使用 |
- `angle_deg`：0 = 东，顺时针，单位度（保持原值，生成时再转弧度）。
- 旧名兼容：`PlayerStart`→`PlayerSpawn`，`Vehicle`/`kind`/`angle`→`CarSpawn`/`vehicle_id`/`angle_deg`。
- 示例：`levels/harbor_west.ldtk`（`python3 tools/ascii_to_ldtk.py` 由 `docs/design-notes/map_ascii.txt` 生成，
  可直接在 LDtk 1.5 打开继续编辑）。

## 6. 主要数值（摘自设计 02 / 03 / 04）

- 车辆（px/s, px/s²）：compact 900kg 加速 260 极速 190 / taxi 1200 240 210 / muscle 1300 320 260 /
  cruiser 1400 300 240（3★+ 252）/ van 2000 170 160；转向 = turn_rate·clamp(|v|/(0.25·top))·(1−0.35·v/top)，
  手刹转向 ×1.25；横向 `v_lat *= exp(−grip·dt)`，|v_lat|>40 = 漂移；km/h = px/s × 0.45。
- 碰撞伤害 = floor(2·max(0, v_rel−60)·m_other/(m_self+m_other))，墙按等质量，恢复系数 0.3；
  HP ≤85% 刮痕、≤50% 白烟、≤25% 黑烟（性能 ×0.85）、≤10% 起火 → burn_time 后爆炸（范围伤害）。
- 行人 HP 40，被撞伤害 0.4·v；≥80 px/s 撞倒。上车：车门点 24 px 内且车速 ≤40；下车 ≤30（否则自动刹车 ≤1 s），
  先驾驶侧门、再副驾侧，都被挡 → “无法下车”。
- 相机：步行 zoom 1.0，驾驶 1.0→0.75（260 px/s），前瞻 0.35 s 上限 96 px，撞击 >80 px/s 震屏 clamp((v−80)/40,0,4) px 0.18 s。
- 通缉：热度阈值 20/60/120/200/300 → 1–5★（设计 3★，按需求扩展到 5★；`max_level` 可改回 3）；
  撞行人 +10（被警察看见 +20）、撞死 +20/+30、撞警车 +15 且至少 1★、抢警车 +30 且至少 1★、毁警车 +40 且至少 2★；
  警察视线丢失 1 s 后开始逃脱计时（1★6 s/2★10 s/3★15 s/4★20 s/5★25 s），计满降 1 星（逐级衰减）。
  警车数 = 星数，生成于 400–560 px 外的屏外道路（优先 `PoliceSpawn`），>800 px 回收；
  BUSTED：步行时警车 16 px 内且 <40 px/s 持续 1 s，驾驶时车速 <15 被警车贴住 1.5 s。

## 7. 导出

```bash
# 1) 安装导出模板（编辑器: Editor > Manage Export Templates，或手动解压到）
#    ~/.local/share/godot/export_templates/4.3.stable/
# 2) 导出
godot --headless --path . --export-release "Linux"           export/linux/gta_demo.x86_64
godot --headless --path . --export-release "Windows Desktop" export/windows/gta_demo.exe
godot --headless --path . --export-release "Web"             export/web/index.html
```
Web 预设使用 GL Compatibility（WebGL 2），关闭线程支持（无需 COOP/COEP 头，可直接放静态服务器）；
预设已包含 `levels/*.ldtk`、`data/*.json`、`data/missions/*.json`、`assets/*.json`（非资源文件需 include_filter），
排除 tests/tools/previews。任务列表在运行时用 `DirAccess` 读取 `res://data/missions/`（pck 内可列目录）；进度存到
`user://gta6_progress.json`（Windows：`%APPDATA%/Godot/app_userdata/<项目名>/`）。所有路径均为 `res://` / `user://`。
本机未安装导出模板，因此导出步骤未在 box 上实测。

## 8. 自测

```bash
tests/run_tests.sh                       # 4.3：导入 → 严格 lint（全部警告视为错误）→ 无头启动 600 帧 → 冒烟测试
tests/run_tests.sh ~/.local/bin/godot-4.4
godot --headless --path . -s res://tests/smoke_test.gd      # 仅冒烟（200 项）
xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tests/capture_previews.gd   # 截图到 previews/
```
冒烟测试覆盖：脚本编译、5 种车切片规格、美术条带/碰撞/警灯/回退、LDtk 解析（IntGrid、pivot、EntityRef）、
热度模型、步行/上车/加速/限速/手刹漂移/胎痕/撞墙伤害公式/弹开/震屏/撞人/通缉/警车追捕与警灯闪烁/
自动刹车下车/车门安全/伤害阶段→爆炸/BUSTED/逃脱降星/重置、LDtk 地图开局；GTA 6 部分：罪城地图（沙滩/木栈道/堤道、
18 个地标、路网 A*）、40 色调色板、角色/头像、通缉保底/锁星、枪战/帮派视锥/搭档上车与枪手、换人、快喷、路障、拾取物、
抢劫/安放读条、金库浮层，以及 M1(HW) 与 M1→M5→M4→M7→M3→M8→M6→M10 全链脚本通关（含失败/重试、两种结局、存档往返）。
预览截图 09–16 为罪城画面（海滩、简报头像、抢劫读条、堤道路障、警察/帮派追车、金库浮层、M8 包围）。

## 9. 与设计文档的差异（有意为之）

- 通缉上限 5★（任务要求），设计为 3★：阈值与逃脱时间按同规律外推，`WantedManager.max_level` 可设回 3。
- 未实现 NPC 交通 AI（路网只给警车/帮派车/逃跑车寻路用）。
- GTA 6 任务里通缉封顶 3★（任务 JSON `max_wanted`），自由活动仍为 0–5★。
- 地面使用 IntGrid 自动铺砖（美术 road_tileset + 程序化补充），LDtk 的 Tiles 图层（Ground/RoadMarkings）暂不读取。
- 生命值以外的“护甲”行在 HUD 中显示为车况（驾驶时）。

## 10. GTA 6 罪城改编（docs/design/gta6/*）

**严格只做地面玩法**：没有飞机 / 直升机 / 船只 / 游泳 / 跳伞 / 无人机（设计里的空中/水上桥段全部改成地面版本）。

| 里程碑 | 内容 |
|---|---|
| G1 | `levels/vice_city.ldtk`（80×80，沙滩 SAND / 木栈道 BOARDWALK（只走人）/ 堤道 CAUSEWAY）、v1.1 美术（vice_beach 瓦片、地标楼、棕榈、基站、角色条带、48×48 头像）、40 色调色板；`harbor_west` 保留 |
| G2 | Jason / Lucia / Lucia 囚服、同伴 `PartnerAI`、C 键换人、`MissionManager`（JSON 驱动，Idle/Active/ObjectiveComplete/Success/Failed）、HUD（头像、8 位金钱、计时、目标条、导航箭头、帮派骷髅）、剧情卡 |
| G3 | 抢劫/安放读条、帮派 `HostileNPC`（视锥）、AI 枪手、逼停 `PursuitTarget`、M8 包围、`WaveSpawner`、`bus` / `swat_van` / `armored` 等车型、金库 `HeistOverlay`（a→b1→b2→b3→c） |
| G4 | 全链 M1(vc) → M5 → M4 → M7 → M3 → M8 → M6 → M10，`heist_towers` / `heist_outcome` 跨任务变量，堤道路障解锁，结算卡，调试菜单与热键 |

- 任务数据：`data/missions/*.json`（由 `tools/make_missions.py` 生成，可直接手改 JSON）；剧情卡：`data/story_cards.json`。
- 新增中文后运行 `python3 tools/make_ui_font.py` 重建字体子集（扫描 `scripts/`、`tests/`、`data/**/*.json`）。
