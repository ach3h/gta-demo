# 《粉红警笛》PINK SIREN · 米拉索湾之夜（Godot 4.3 / 4.4）

> 引擎盖上是霓虹，后视镜里是警笛。—— 原创 IP（设计 `docs/design/gta6/06_original_ip_rename.md`），
> 玩家可见与随包文本已全部去敏（`bash docs/design-notes/ip_rename_scan.sh` = PASS）；内部 ID / 文件名（`gta6_m*`、
> `vice_city`、`jason`…）按 06 §0 刻意保留。

纯 GDScript、零插件、零外部依赖的 GBA 像素风俯视角开放城市犯罪飞车游戏：
**Sprite Stacking**（多层切片叠加 + 相对相机的透视倾斜）、街机驾驶/手刹漂移、上下车、
行人、0–5 星通缉与警车追捕、雷达小地图，地图可用内置程序化街区或 **LDtk** 关卡。

本工程已与协作者产出对齐（`/workspace/gta-demo/docs/design/*`、`/workspace/gta-demo/assets/*`），
设计文档是数值权威；美术素材通过 `ArtLibrary` 接入，缺图自动回退到程序化 GBA 调色板占位切片。

## 1. 运行

```bash
godot --path /workspace/gta-demo/game          # 编辑器: godot -e --path ...
# 本机（box）已安装: ~/.local/bin/godot (4.3.stable)  ~/.local/bin/godot-4.4 (4.4.1)
```
- 启动场景：`scenes/title.tscn`（主菜单：点击/任意键开始 → 继续游戏（有存档时）/ 新游戏（覆盖前确认）/ 按键说明 / 设置；
  首次点击同时解锁 Web 音频）。主菜单背后实例化 `scenes/main.tscn`（游戏世界），测试与截图直接用 main.tscn。
- 默认地图：米拉索湾 `res://levels/vice_city.ldtk`（内部文件名保留；80×80，Cole（内部 id `jason`）主控 + Nina（`lucia`）同伴，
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
| J / Ctrl / 鼠标左键 | 用当前武器攻击（枪 60° 锥形自动瞄准 / 拳头挥击 / 霰弹扇形 / 手雷抛投） | 车内射击：手枪 / 冲锋枪（当前武器不能车内用时自动改用冲锋枪→手枪） |
| 1 2 3 4 5 | 拳头 / 手枪 / 冲锋枪 / 霰弹枪 / 手雷（Ammu-Nation 菜单打开时 = 购买对应项） | 同左 |
| 鼠标滚轮 / Tab | 上一把 / 下一把武器（跳过未拥有或没子弹的） | 同左 |
| R | 换弹（手枪 12 发 / 1.1 s，冲锋枪 30 / 1.6 s，霰弹 6 发逐发 0.4 s；打空自动换弹） | 同左（车内换弹 ×1.5） |
| G | — | 在出租车 / 救护车 / 警车里开始载具支线（夜班出租 / 急救快车 / 治安巡逻，各 10 关） |
| F6 | 展开 / 折叠左上角按键帮助 | 同左 |
| C | 切换 Cole / Nina（两人都步行，或同车） | 同左 |
| Enter | 跳过剧情卡 / 任务失败后重试 | 同左 |
| Shift | 奔跑（Cole 96 px/s，Nina 104 px/s，无体力） | — |
| Esc / P | 暂停菜单（继续 / 重开任务 / 放弃任务 / 卡住脱困 / 设置 / 按键说明 / 重新载入 / 返回标题） | 同左 |
| F7 | 性能面板（FPS / 帧时 / DrawCall / 粒子 / 车·人 / 音频声部；也可 `?perf=1` 或暂停菜单开关） | 同左 |
| F8 / F1–F5 | **仅调试构建**（`OS.is_debug_build()`、`--debug-menu`、Web `?debug=1`）：F8 重新载入（原 R，R 现在是换弹），F1 任务菜单 / F2 完成目标 / F3 传送导航点 / F4 囚服 / F5 重置进度；正式包中无效（“重新载入”在暂停菜单里，有星或任务中禁用） | 同左 |

**手机触屏**（自动检测触屏 / 移动端 Web，设置里可 自动 / 开 / 关）：左下浮动摇杆（步行 360°、推满奔跑；驾驶时为转向辅助：
摇杆方向 = 目标车头方向，背后则倒车），右下 开火 / 上下车 / 手刹 / 切枪 / 换人，顶部中间暂停键；触屏模式下雷达与头像移到左上、
按键帮助隐藏、车速上移，枪店菜单可点选。横竖屏均可（`stretch/aspect = expand`）。触屏激活时鼠标左键不再绑定开火（避免模拟点击误开枪）。

HUD（设计 04 §6.3）：左上生命条 / 车况条 + 按键帮助（开局 12 s 后自动折叠为一行“F6 按键帮助”，
剧情卡 / 金库浮层打开时隐藏，中央提示会挡到时临时折叠）；右上 5 颗通缉星（逃脱中闪烁）、金钱，其下是武器框
（像素图标 + 武器名 + `弹匣/备弹`，拳头显示“无限”，5 个槽位指示点；换弹时左侧闪烁 `ui/icon_reload.png`、框下 2 px 进度条、
人物头顶进度条；触屏点武器框 = 换弹；剧情卡打开时隐藏），其下是载具支线提示条（如 “G 出租 Lv1”，触屏可点）；
雷达右侧（触屏：雷达下方）是 24 小时像素时钟 + 日/月图标（任务锁定时段时变橙色）；Ammu-Nation 菜单在右侧；
左下 64×64 雷达（1 px = 8 世界 px，红蓝闪烁的是追捕警车）；右下 KM/H（`use_mph` 切 MPH）+ 车名弹出；
底部中间交互提示；中央通知；死亡 / 被捕演出为 `LIGHTS OUT` / `CUFFED` 横幅（原创改名，美术 v1.3 横幅）。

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
│  │            traffic_manager.gd（民用车流池）  traffic_ai.gd（单车巡航大脑）
│  ├─ player/   weapon_inventory.gd（5 槽武器库 / 弹药）   world/ammu_nation.gd（武器店）
│  ├─ vfx/      grenade.gd（手雷抛物线 + 延时爆炸）   ui/weapon_icons.gd（像素武器图标）
│  ├─ ui/       hud.gd  minimap.gd
│  └─ vfx/      explosion_fx.gd
├─ assets/                  美术交付副本（tools/sync_art_assets.sh 从 ../assets 同步）
├─ levels/harbor_west.ldtk  由设计 ASCII 地图生成的 80×80 LDtk 关卡
├─ fonts/ui_pixel_font.otf   Fusion Pixel 12px 中文子集（OFL）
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
godot --headless --path . --export-release "Linux"           export/linux/pink_siren.x86_64
godot --headless --path . --export-release "Windows Desktop" export/windows/pink_siren.exe
godot --headless --path . --export-release "Web"             export/web/index.html
```
Web 预设使用 GL Compatibility（WebGL 2），关闭线程支持（无需 COOP/COEP 头，可直接放静态服务器）；
预设已包含 `levels/*.ldtk`、`data/*.json`、`data/missions/*.json`、`assets/*.json`（非资源文件需 include_filter），
排除 tests/tools/previews。任务列表在运行时用 `DirAccess` 读取 `res://data/missions/`（pck 内可列目录）；存档 v2 存到
`user://pink_siren_save.json`、设置存 `user://settings.json`（`config/use_custom_user_dir` → 桌面端目录名 `pink_siren`；Web 端在 IndexedDB）。
找不到新存档时会一次性读取改名前的内部测试存档（`gta6_save_v2.json` → `gta6_progress.json`，缺字段补默认值）。
Web 单线程导出已在 box 上实测（见 §14）。

## 8. 自测

```bash
tests/run_tests.sh                       # 4.3：导入 → 严格 lint（全部警告视为错误）→ 无头启动 600 帧 → 冒烟测试
tests/run_tests.sh ~/.local/bin/godot-4.4
godot --headless --path . -s res://tests/smoke_test.gd      # 仅冒烟（416 项）
SMOKE_ONLY_P0=1 godot --headless --path . -s res://tests/smoke_test.gd   # 只跑 [15]–[17] P0 / 触屏 / 主菜单（77 项）
SMOKE_ONLY_P2=1 godot --headless --path . -s res://tests/smoke_test.gd   # 只跑 [19]–[20] P1 夜景 + P2（77 项）
CAPTURE_ONLY_P2=1 xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tests/capture_previews.gd   # 只截 28–36
xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tests/capture_previews.gd   # 截图到 previews/
```
冒烟测试覆盖：脚本编译、5 种车切片规格、美术条带/碰撞/警灯/回退、LDtk 解析（IntGrid、pivot、EntityRef）、
热度模型、步行/上车/加速/限速/手刹漂移/胎痕/撞墙伤害公式/弹开/震屏/撞人/通缉/警车追捕与警灯闪烁/
自动刹车下车/车门安全/伤害阶段→爆炸/BUSTED/逃脱降星/重置、LDtk 地图开局；GTA 6 部分：罪城地图（沙滩/木栈道/堤道、
18 个地标、路网 A*）、40 色调色板、角色/头像、通缉保底/锁星、枪战/帮派视锥/搭档上车与枪手、换人、快喷、路障、拾取物、
抢劫/安放读条、金库浮层，以及 M1(HW) 与 M1→M5→M4→M7→M3→M8→M6→M10 全链脚本通关（含失败/重试、两种结局、存档往返）。
新增 [12]–[14]：罪城 / Harbor West 民用车流（环形刷新、上限、沿车道巡航、路口平滑转弯、限速、为玩家停车并鸣笛、
停在前车 / 路障警车 / 雪糕筒后、超车绕过违停车、抢车交权 + 司机逃跑 + 不被回收、>850 px 回收、卡死只在屏外回收、
无路网/坏路点容错、重置清池）、M4 交付燃烧车不自燃不伤人，以及武器库（1–5 / 滚轮 / Tab 切枪、HUD 文字与布局不重叠、
字体 0 缺字、拳头、手枪、霰弹 6 弹片、手雷抛物与延时范围爆炸、冲锋枪车内射击、拾取补弹、Ammu-Nation 买枪/补弹/钱不够、
F6 折叠帮助、剧情卡时隐藏帮助与武器框）。
预览截图 09–16 为罪城画面（海滩、简报头像、抢劫读条、堤道路障、警察/帮派追车、金库浮层、M8 包围），
17 `17_vice_traffic.png` 民用车流 + 展开的按键帮助，18 `18_vice_weapons.png` Ammu-Nation 菜单 + 武器框 + 手雷爆炸。

## 9. 与设计文档的差异（有意为之）

- 通缉上限 5★（任务要求），设计为 3★：阈值与逃脱时间按同规律外推，`WantedManager.max_level` 可设回 3。
- 民用车流只走 RoadWaypoint 路网（无红绿灯，路口靠前向检测 + “编号小的先走”让行），Harbor West 路网为单向环线。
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

## 11. 常规 NPC 民用车流 AI

`PopulationManager` 创建子节点 `Traffic`（`TrafficManager`），每辆民用车挂一个 `TrafficAI` 大脑（节点名 `TrafficAI`）。

- **路网**：读取 `CityMap.road_graph`（LDtk `RoadWaypoint` + `next` 有向连接）。车辆沿 a→b 段右侧车道行驶
  （车道线 = 路段向右平移 `DEFAULT_LANE_OFFSET` 8 px：4 格宽道路的内侧车道，外侧路沿车道留给路边停车），
  纯追踪（pure pursuit）28 px 前视点越过段尾时落到下一段的车道线上 → 路口平滑转弯；分叉随机选 `next`（不掉头，死路才掉头）；
  巡航速度 = min(115, speed_limit×0.75) px/s，急弯前减速到 55 px/s。被撞离车道 >96 px 时重新找最近路点。
  缺路网 / 坏路点：管理器不刷车；单车标记 `lost`、原地手刹，离开视野后回收（不报错不卡死）。
- **前向检测（每 0.1 s，错峰）**：纯向量运算检查车头车道带内的车辆（含路障警车）、步行玩家与同伴、行人、敌对 NPC，
  外加 1 条短射线（VEHICLE_STATIC：雪糕筒、墙、木栈道护栏）；按距离减速跟车、留 10 px 停车。玩家挡路 → 停车并鸣笛“嘀!”；
  违停 / 报废车挡道 1.2 s → 压中线超车（路障警车、玩家、行驶中的车不超）；互相挡住 → 实例编号小的先以 35 px/s 蠕行通过。
  卡住 3 s 倒车脱困；卡住 >6 s / 迷路 / 堵 >12 s 且在屏外 → 回收。
- **抢车**：`VehicleController.traffic_controlled` 的车在 ≤40 px/s 时可按 E/F 上车；驾驶模式一变，`TrafficAI.release()`
  立即解除控制、移出车流池、在副驾门生成逃跑的司机（`CarjackedDriver`），车辆成为普通玩家车，车流池不会再回收它。
- **数量与距离（Web 单线程友好）**：`max_active` 7 辆，0.5 s 维护一次、每次最多 1 辆 / 8 个候选点；刷新在玩家 320–720 px
  的车道点、屏幕外、距路障 >150 px、不与车/玩家/墙重叠（1 次形状查询）；>850 px 回收。任务开始清掉屏外车流，
  R / 重生 / BUSTED / WASTED 清空车流池；不接管任务车、警车、帮派追车、停放车。
- 参数：`PopulationManager.traffic_enabled / traffic_max_active`，`TrafficManager.spawn_min / spawn_max / despawn_distance /
  tick_interval`，`TrafficAI.cruise_speed / turn_speed / lookahead / detect_range / stop_gap / sense_interval`。

## 12. 武器库（经典 GTA）与 Ammu-Nation

| 槽 | 武器 | 伤害 / 间隔 / 射程 | 车内 | 上限 | 商店（新购 / 补弹） |
|---|---|---|---|---|---|
| 1 | 拳头 | 22 / 0.4 s / 22 px，100° 挥击，行人被打倒 | 否 | 无限 | — |
| 2 | 手枪 | 34 / 0.35 s / 200 px，命中 85 % | 是 | 240 | $200 / $60 +34 |
| 3 | 冲锋枪 | 16 / 0.12 s / 190 px，命中 60 % | 是 | 480 | $600 / $120 +90 |
| 4 | 霰弹枪 | 6 弹片×14 / 0.9 s / 130 px，34° 扇形 | 否 | 60 | $900 / $150 +8 |
| 5 | 手雷 | 抛物线 120 px，1.6 s 引信，半径 56 px，140 伤害（车辆 ×1–3），复用 `ExplosionFX` | 否 | 15 | $750 / $300 +3 |

- 开局：拳头 + 手枪 102 发 + 冲锋枪 90 + 霰弹 8 + 手雷 2（`WeaponInventory.START_AMMO`）。弹药打光自动切到下一把可用武器。
- 拾取：`Pickup` 的 `pistol / smg / shotgun / grenade`（`amount` = 发数，首次拾取解锁并切换，满弹时不拾取）；
  罪城出生点旁新增霰弹枪、手雷、冲锋枪、手枪弹药各 1 个（共 16 个拾取点）。
- Ammu-Nation：LDtk 实体 `AmmuNation`（罪城 tile (9,28)，出生点西侧人行道）。橙色光圈 + 招牌 + 雷达橙点；圈内 [E] 打开菜单，
  1 护甲 $150、2–5 买枪 / 补弹，钱不够 / 弹药已满会提示；离开光圈自动关闭。地图由 `tools/vice_ascii_to_ldtk.py` 生成（实体追加在末尾，原 iid 不变）。
- 打警察（含手雷波及警车）加通缉热度；手雷也会伤到 0.6×半径内的步行玩家。

## 13. 修复记录（本轮）

- **左上角按键帮助重叠**：帮助框固定在血条/护甲/车况条下方；12 s 后自动折叠为一行、F6 切换；剧情/简报/结算卡与金库浮层打开时隐藏；
  中央通知/提示文字会压到时临时折叠。武器框在右上金钱下方，剧情卡打开时同样隐藏。
- **M4 交车后残血车自燃波及玩家**：`VehicleController.secure_after_delivery()`（燃烧→黑烟、HP 抬到 12 %、清掉起火倒计时，
  4 s 免伤）；M4 `s4` 完成时执行新动作 `secure_vehicle`（`tools/make_missions.py` 已同步），`MissionManager._cleanup(success)`
  对所有保留下来的任务车也会执行，链式测试验证燃烧状态交车后不爆炸、不伤人。

## 14. P0 体验优化 + 手机触屏 + 原创 IP 改名（`docs/design/gta6/05` / `06`）

**Batch A（菜单 / 暂停 / 线上安全）**：主菜单（`TitleScreen`）、暂停菜单（`PauseMenu`，Esc / P / 触屏键；窗口或标签页失焦自动暂停并存档）、
设置（主音量 20 % 步进 / 静音 / 震屏 / 触屏模式 / 性能面板，存 `user://settings.json`）、调试键只在调试构建生效、R 键不再能“免费洗星”
（正式包 R 无效；重新载入在暂停菜单且需确认，有星或任务中禁用）、F7 性能面板（`PerfPanel`，每秒刷新 4 次）。

**Batch B（手感）**：`AudioManager`（Master→Music / SFX / UI 总线，12 声部池 + 优先级（武器 > 爆炸 > 警笛 > 撞车 > 其他），320 px 外不播，
Web 首次点击解锁），`tools/gen_sfx.py` 程序化合成 25 个原创音效（`assets/audio/sfx/*.wav`，22.05 kHz 单声道，共约 684 KB，见 `assets/audio/LICENSES.md`），
引擎循环音高随车速 0.8→1.6；`Juice`：枪口火光 / 曳光 / 弹壳（≤30）/ 命中火花 / 白闪 / 击退 / 震屏，漂移烟（≤32），撞车火花与音效，喇叭；
`TimeFX` 顿帧（击杀 50 ms、重撞 60 ms、爆炸 80 ms、撞人 40 ms，0.3 s 内只取一次）；受击暗角 + 来向弧线 + 低血心跳；Shift 奔跑。

**Batch C（规则 / 导航 / 存档）**：`shots_fired` 3 s 节流；0★ 目击修复（步行警察 256 px / 警车 320 px 且视线通）；
瞄准优先级 敌人 > 警察（≥1★）> 平民；行人可被击倒（HP 40，50 % 掉 $5–30，枪声 200 px / 爆炸 320 px 内惊逃 6 s）；
死亡医疗费 clamp(10 %, min(现金,100), 1000)、保留枪、护甲清零、医院复活 2 s 无敌；被捕保释金 clamp(5 %, min(现金,200), 500)、没收枪械，
需要枪的任务开局补手枪 + 34 发；死亡 / 被捕演出：0.3 倍慢动作 1.5 s（真实时间）→ 去色 → 横幅 → 0.5 s 黑屏 → 复活 → 淡入；
目标箭头（屏外贴边 12 px + 距离 “120m / 1.2km”，屏内 ▼，30 m 内不显示距离）；雷达 GPS（`CityMap.find_road_path` A*，每 0.5 s 或偏离 2 格重算，
1 px 黄线）；存档 v2（缺字段补默认、兼容 v1、1 s 防抖，购买 / 拾取 / 任务结算 / 惩罚 / 暂停 / 失焦时保存）。

**原创 IP 改名（06）**：标题《粉红警笛》PINK SIREN、`config/name`、描述、图标（美术提供）、导出文件名、存档路径、字体文件名
`fonts/ui_pixel_font.otf`；9 个任务 JSON 由 `tools/make_missions.py` 重新生成（`source` = `设计 06 · <id>`），`story_cards.json` 整体替换，
脚本显示名（Cole / Nina / Rocco / Tito / Dusty …，兜底“同伙”）、热铅枪械、金盾国民银行、阳光带、海鸥翼集装箱标；
LDtk 描述经 `docs/design-notes/gen_vice_city_map.py` → `vice_city_entities.json` → `tools/vice_ascii_to_ldtk.py` 重生成。
美术 v1.3：主菜单 2 帧闪烁 Logo `ui/title_logo_pink_siren_anim.png`、LIGHTS OUT / CUFFED 横幅、喷漆铺雷达图标 `props/signs/sign_flash_coat_radar.png`。

新增冒烟 [15]–[17]（77 项）；新增预览 19–27（暂停 + 性能面板、开火特效、行人掉钱、贴边箭头 + GPS、受击暗角、LIGHTS OUT、CUFFED、
触屏横屏 / 竖屏、主菜单）。

**自测与工具备注**
- `tests/run_tests.sh`：Godot 4.3 首次重新导入**改动过的**项目字体时会刷一批 `Parameter "fd" is null`，第二遍导入是干净的。
  所以第一遍导入报错时脚本会自动再导入一次，然后只检查第二遍的日志。
- `tools/make_ui_font.py` 会扫描全部脚本、JSON 和 LDtk 文本，并报告缺字数（当前 793 字、0 缺字）。字体内容不变时不会重写文件，避免无谓地重新导入。
- 音效：A2 的 16 个核心 SFX 加上循环音和提示音，共 25 个 WAV（P2 后为 32 个，约 945 KB，≤1.5 MB），全部由 `tools/gen_sfx.py` 原创合成。
  这里没有使用 Kenney 等外部素材，许可见 `assets/audio/LICENSES.md`。
- Web 导出（4.3，单线程 `thread_support=false`）：`godot --headless --path . --export-release "Web" /tmp/gta-web-export/index.html`，
  主要体积是 `index.wasm` ≈ 35.4 MB（引擎）和 `index.pck` ≈ 2.2 MB（游戏数据）。

## 15. P1 夜景 / 日夜循环 + P2 全部 7 项（`docs/design/gta6/05` §3.2–3.3）

**P1 夜景（V1–V3，不做车载电台，不用 `Light2D`）**
- `DayNightCycle`（`scripts/core/day_night_cycle.gd`）：1 游戏小时 = 35 s，一天 14 min（840 s），新游戏 10:00 开始；
  世界画布上 1 个 `CanvasModulate` 分级调色：白天 07–17 `#FFFFFF`、黄昏 17–20 `#F2B8C6`、夜 20–05 `#5A6AA8`、黎明 05–07 `#C8C0E0`，
  每次切换线性过渡 1 游戏小时；霓虹 / 路灯 19:00 起淡入、05:00 起淡出（06:00 前消失），车灯 18:00 起亮。时钟存进存档 v2 `clock`。
- 任务 JSON `time_of_day`：M10 金盾之夜 = 夜 21:00，M3 阳光带三连取 = 白天 11:00，M2 = 白天，M13 = 夜；任务进行中时钟冻结，结束 / 失败 / 放弃后继续走。
- 设置（暂停菜单 + 主菜单，存 `settings.json`）：“时段 自动循环 / 白天 12:00 / 黄昏 18:30 / 夜晚 22:00”，“夜景特效 开/关”
  （关 = 只保留调色，夜色提亮到 `#8090C0`，ADD 层全部隐藏）。
- `NightLights`（`scripts/vfx/night_lights.gd`）：独立 `CanvasLayer`（layer 1，`follow_viewport_enabled = true`，不受 CanvasModulate 影响），
  全部精灵用共享 `CanvasItemMaterial`（`BLEND_MODE_ADD` + `LIGHT_MODE_UNSHADED`）。素材全部用 GTA-美术 manifest 1.3.0 官方图
  （`assets/vfx/night/headlight_cone / taillight_glow / siren_glow_sheet / streetlight_glow / window_warm_glow.png`、
  `assets/buildings/glow/*_glow.png` 按 manifest `layer_index` L10–L14 贴到 SpriteStack 对应层并随堆叠旋转）；缺图时 `GlowTextures` 才用程序化兜底。
  车头灯锥（黄昏 / 夜，随车旋转，燃烧 / 报废熄灭）、尾灯（刹车 1.0 亮、倒车白 `#F2F0E6`）、警车红蓝警灯光晕（2 帧表，白天 0.35）、
  路灯（路网每 112 px 交替两侧人行道）、建筑霓虹（丝绒王牌、阳光带储蓄、金盾、装饰艺术楼）、热铅枪械红霓虹、闪色喷漆粉霓虹、商店 / 地标暖窗。
  预算：屏内 ADD 精灵 ≤ 40（锥 10 + 尾灯 8 + 警灯 4 + 静态 18），按离镜头距离取最近的。
- HUD 24 小时像素时钟：桌面在雷达右侧底边，触屏在雷达下方，不压任何 HUD 元素（冒烟测试校验）。

**P2（7 项全部落地）**
| 项 | 实现 |
|---|---|
| A6 环境音 | `AudioManager` 新增两个专用循环播放器：城市底噪 `city_loop`，靠近沙滩 / 水 / 堤道 / 木栈道 56 px 内 0.8 s 淡入海浪 `waves_loop`；警察目击犯罪（或已有星）时播放警用无线电 `radio_chirp`（5 s 节流）。12 声部池不变，环境音不占用。 |
| V4 红绿灯 | `TrafficLights`：路网中连 ≥3 条路的节点即路口，东西向 绿 8 / 黄 2 / 红 10 s，南北向相反（每个路口有错相偏移），四角像素信号灯；`TrafficAI` 在停止线（离路口中心 38 px）前红灯停车，黄灯能停则停；排队等灯不算“卡死”。玩家在警察视线内闯红灯会触发 `run_red_light` 并 +3 热度（与 hit_vehicle 同级）。原来“实例 id 小的先走”的互锁规则只作为无灯时的兜底。 |
| J5 弹匣 | `WeaponInventory.mag`：手枪 12 / 1.1 s，冲锋枪 30 / 1.6 s，霰弹 6 发，逐发 0.4 s 装填（开火会打断装填）；拳头和手雷没有弹匣。换弹时不能开火，车内换弹时间 ×1.5；R 手动换弹，打空自动换弹；没有备弹时提示“没有备弹”。HUD 显示 `弹匣/备弹`，并有换弹图标、进度条和头顶进度条；`gen_sfx.py` 新增 `reload_out / reload_in / shell_in`。触屏会自动换弹，点武器框也能换弹。存档 v2 会写入 `mag`，旧存档读入时补满弹匣（取弹匣容量与携带弹药的较小值）。 |
| D5 载具支线 | `SideJobs`：开局在医院停一辆救护车、MBPD 门口停一辆警车，坐进出租车 / 救护车 / 警车后按 G 或点提示条开始。每关都是运行时生成的 MissionManager 任务，共用 GPS、目标、计时器和结算卡，奖励为 $100 × 关数，共 10 关，难度递增（距离更远、时间更紧、嫌犯车更快）。成功后只要人还在车上就自动接下一关；超时、车毁、弃车 8 s、LIGHTS OUT 或 CUFFED 都算失败，本轮结束。夜班出租：接客停稳后送到目的地。急救快车：接伤员送米拉索综合医院。治安巡逻：嫌犯车逃逸，逼停即算落网。最高关数存入 `job_<kind>_best`。 |
| D6 收集 / 特技 / 狂欢 | `Collectibles`：20 枚霓虹徽章（按地图固定种子分布在可步行格，每枚 $100）。集齐后奖励 $5,000 和全武器满弹 + 护甲，之后回安全屋门口还会补给（120 s 冷却）。6 个特技坡道（最长的直路中点，车速 ≥120 px/s 冲上去会腾空，0.45 倍慢动作，车身放大表现离地，按车速奖励 $50–300，每个坡道只计一次）。4 个火力狂欢点（步行、0★ 时走进骷髅标记即开始：发放武器，60 s 内击倒 10 个灰狗帮，奖励 $1,000）。进度存进 `values.badges / jumps / rampages`。 |
| D7 双主角被动 | `CharacterPerks`：Cole Ryder 车损 −10%、漂移回正（侧向抓地）+10%，只在他亲自开车时生效；Nina Solís 奔跑 +8%（96→104 px/s），拳头击倒率 35%（Cole 为 25%；击杀一定倒地；被击倒但未死的敌人倒地 1.6 s 后起身，没击倒的行人被推开并惊逃）。按 C 或点触屏换人时，通知分两行：“切换到 Nina Solís”和“奔跑 +8% · 拳头击倒 35%”，前面带徽章 `ui/badge_passive_*.png`。暂停菜单新增“主角被动”页，列出两人的被动、徽章、收集进度和各支线最高关数。 |
| D8 其余地面主线（轻量版） | `tools/make_missions.py` 新增 6 个任务：`gta6_prologue` 序章：阳光带速取（无前置）、`gta6_m2` 早餐速抢（3 处收银台连抢 + 计时 + 甩警）、`gta6_m9` 断电行动（摆 3 个路锥 → 打掉押运员 → 撬后门 → 3★ 开运钞车去拆车厂）、`gta6_m11` 出院时间（医院门口两波守点 → 接人 → 救护车 2★ → 回安全屋）、`gta6_m12` 码头游戏（鹈鹕港清场 → 逼停逃跑的头目）、`gta6_m13` 保护性拘留（夜，关闭被捕，取回武器 → 3 波 Kroll 特遣队 → 冲出去甩掉追兵）。新增步骤 `kill_hostiles`、动作 `make_fleeing` / `give_weapon`、内联抢劫目标 `targets` 和世界坐标 `world`。**简化说明**：M9 的路锥只做读条，没有放置道具；M11 没做“背人减速”；M12 用码头作业区代替水泥厂。`gta6_m14`（需要新的货运区关卡）以及 donnie / tourist_trap / moses / afternoon / 货运区突袭 / end_road 这些任务都需要新关卡，本轮暂缓。 |

**其他**：调试重载从 R 改到 F8（R = 换弹）；新增冒烟 [19]–[20]（P1 夜景 + P2，共 77 项）；
新增预览 28–36：夜景霓虹 + 车灯锥 + 警灯、黄昏、换弹条 + 弹匣/备弹、换人被动通知、暂停“主角被动”页、红绿灯 + 支线提示条、特技坡道、火力狂欢标记、霓虹徽章。
xvfb 软件渲染（llvmpipe，1440×810）下同一场景白天 / 夜景各测 120 帧：白天 52.8 / 夜景 52.0 FPS（降 0.8，≤5；ADD 精灵 24、锥光 4）。软件渲染本身就低于 55 FPS，多次运行在 52–58 之间波动；在 GPU 上 ≥55 FPS 仍需真机复测。
