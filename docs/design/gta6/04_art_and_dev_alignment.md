# 04 · 美术 / 开发对齐：历史差异决议 + GTA 6 增量清单 + G1–G4 验收

> GTA 6 改编 v0.1 · 读者：`GTA-美术`、`GTA-开发`、QA · 本页结论已逐个打开源文件实查（2026-11-30 UTC+8），下文“实查”列给出文件与原值。
> 地标占地 / 坐标引用 [01_vice_city_map_spec.md](01_vice_city_map_spec.md) §4；角色资产见 [02](02_characters_and_factions.md) §4；任务机制见 [03](03_ground_missions_spec.md)。

---

## 1. 两处历史文档差异：实查与统一决议

### 1.1 逻辑分辨率

| 来源 | 实查原值 | 状态 |
|---|---|---|
| `docs/design/README.md` §2 | 480×270（16:9），`stretch/mode=canvas_items`，`aspect=keep`；1080p 4×、4K 8× | 设计基准 |
| `docs/design/00`、`04`（HUD 坐标）、`05`（验收截图） | 480×270 | 与 README 一致 |
| `docs/research/03-art-audio-assets.md` §1 表 | “内部分辨率 480×270（或 320×180），整数倍放大” | 与设计一致（320×180 仅为备选） |
| `assets/docs/ART_STYLE_GUIDE.md` §2 | **240×160**（GBA 原生 3:2）+ 16:9 适配 **320×180**；建议 Godot `viewport 240×160`、`stretch/mode="viewport"`、`snap_2d_vertices_to_pixel=true`；§HUD 布局按 240×160（小地图 48×48 在 (188,108)） | **与设计冲突** |
| `assets/manifest.json` → `base_resolution` / `project_settings` | `gba [240,160]`、`modern_16_9 [320,180]`；`viewport_width 240`、`viewport_height 160`、`stretch/mode "viewport"`、`snap_2d_vertices_to_pixel true` | **与设计冲突**（机器可读，最容易被误用） |
| **`game/project.godot`（实际运行）** | `viewport_width=480`、`viewport_height=270`、`window_width/height_override=1440×810`（3×）、`stretch/mode="canvas_items"`、`aspect="keep"`、`scale_mode="integer"`、`snap_2d_transforms_to_pixel=true`、`snap_2d_vertices_to_pixel=false` | 已按设计实现 |
| `game/scripts/ui/hud.gd`、`camera/gta_camera.gd`、`game/README.md` | HUD 按 480×270 布局（04 §6.3 坐标）；`zoom 1.0 = 480×270 world px` | 已按设计实现 |

**决议：统一为 480×270（16:9）逻辑分辨率，`canvas_items` + `keep` + `integer`，不改代码。**

| 适配项 | 规则 |
|---|---|
| 整数缩放 | 720p → 2×（960×540，四周黑边）；1080p → **4×**（满屏）；1440p → 5×（2400×1350，黑边）；4K → **8×**（满屏）；窗口默认 1440×810（3×） |
| 镜头缩放 | 车速镜头 zoom 1.0 → 0.75（`docs/design/00` §5）：1080p 下世界像素 4× → 3×，仍为整数，不会出现半像素 |
| 可见范围 | zoom 1.0：30×16.9 tiles（GBA 15×10 的约 2 倍）；zoom 0.75：40×22.5 tiles |
| HUD | 全部在 `CanvasLayer`，不受镜头 zoom 影响；坐标以 `docs/design/04` §6.3（480×270）为准；GTA 6 新增 HUD 元素坐标见 §1.3 |
| 240×160 的定位 | **降级为“GBA 致敬取景框”**：美术自检时可裁 240×160 看细节密度，**不是**运行分辨率；HUD 不再按 240×160 布局 |
| 320×180 | 废弃（不再作为备选，避免第三套 HUD 坐标） |

**需要改的文件（交 `GTA-美术`，开发不动）**
1. `ART_STYLE_GUIDE.md` §2：基准改 480×270；240×160 改写为“致敬取景框（仅自检）”；Godot 设置块照抄 `game/project.godot`；HUD 布局段落删除，改为“见 `docs/design/04` §6.3”。
2. `manifest.json`：`base_resolution` 改为 `{"logical": [480,270], "gba_frame": [240,160]}`；`project_settings` 同步 `project.godot`（`canvas_items`、`snap_2d_vertices_to_pixel=false`）。改完跑 `generate_assets.py` 重新生成 manifest 时保持这两个字段。
3. 资产本身**不需要重画**：瓦片 16 px、车 32×16、角色 16×16 与分辨率无关。

### 1.2 色板与霓虹粉 `#FF5FA2`

**实查**
- `assets/palettes/gta_gba_32.hex`（与 `game/assets/palettes/` 副本逐字节相同）= 32 色，索引与名称见 `ART_STYLE_GUIDE.md` §3（`ink #0F0E17` … `steel_l #8C9CBC`）。**`#FF5FA2` 不在其中**；最接近的是 `salmon #FF8C70`，RGB 距离 67——是 22 个历史色里离色板最远的一个，说明“霓虹粉”确实是色板缺失的色相，抖动近似效果有限。
- 色板里同样没有**饱和青 / 青绿 / 海湾蓝**：`cyan #7AD2F8` 偏粉蓝，`sky`/`blue` 偏深。Vice City 视觉核心（调研 01 §5.2）缺两类色相。
- **附带发现**：`docs/design/01_world_and_map.md` §1.3 的“推荐主调色”、`docs/design/04` §6.3/§6.4 的 HUD 与雷达色（`#FF3040`、`#3070FF`、`#6CE06C`、`#F2C230`、IntGrid 编辑器色等），抽查的 **22 个色值全部不在 32 色板内**（`#FF5FA2` 只是最显眼的一个，最近色映射见附录 A）。`game/tools/ldtk_writer.py` 的 IntGrid / 实体编辑器色、`city_map.gd` 雷达底色、`minimap.gd` 背景 `#141018` 也沿用了这些历史值。`docs/design/05` A1 写的色板路径 `assets/palette/harbor_32.gpl` 实际不存在。
- 现有资产各色使用量（`assets/` 下 PNG，不含预览/色板图，共 160,761 个不透明像素）：最少的是 `forest` 100、`ice` 146、`steel_l` 164、`lime` 167、`ochre` 204——但 `forest`（Grassrivers 湿地）、`ice`（Y Hotel 主色）、`ochre`（Sinfrontera 金边）正是 GTA 6 要用的色，**不适合被替换**。

> 调研 01 §5.2 给过两条路：① 坚持 32 色用 `salmon + violet` 抖动近似；② 用 2 个低使用率槽位替换为 `#FF5FA2` / `#2FB8A8`。按上面的用量实查，低使用率槽位恰好是 GTA 6 要用的色，替换会让 Harbor West 旧资产变色并打乱明暗阶梯；抖动在 16 px 招牌上不可读。因此采用第三条路——扩展槽。

**决议：不替换任何现有槽位；发布色板 v1.1 =「Harbor West 32 色（索引 0–31 原样）+ Vice City 霓虹扩展槽 8 色（索引 32–39）」。**

| 索引 | 名称 | HEX | 用途 | 暗一档 → 亮一档（明暗阶梯） | 距最近原色 |
|---|---|---|---|---|---|
| 32 | `neon_pink` | `#FF5FA2` | 霓虹灯管、Jack of Hearts 红心、快喷车坊招牌、雷达快喷图标（沿用 04 §6.4 历史值） | `neon_pink_d` → `neon_pink` → `white` | `salmon` 67 |
| 33 | `neon_pink_d` | `#A8326E` | 霓虹管暗部、夜景粉色反光 | `plum` → `neon_pink_d` → `neon_pink` | `violet` 61 |
| 34 | `miami_cyan` | `#2CE8F5` | 霓虹青、Y Hotel 招牌、HUD 劫案倒计时 | `teal` → `miami_cyan` → `ice` | `cyan` 81 |
| 35 | `teal` | `#2FB8A8` | 青绿（调研 01 §5.2 建议值）：Art Deco 薄荷墙、Fleeca 招牌辅色 | `bay_blue` → `teal` → `miami_cyan` | `sky` 77 |
| 36 | `bay_blue` | `#1F7FB0` | 海湾中蓝（海湾水面主色，区别于 Harbor West 深港 `blue`） | `blue` → `bay_blue` → `teal` | `blue` 45 |
| 37 | `bay_shallow` | `#7FE0D8` | 浅海 / 泳池 / 沙滩浪线 | `teal` → `bay_shallow` → `ice` | `cyan` 35 |
| 38 | `deco_peach` | `#FFC8A8` | Ocean Beach 粉彩桃色立面 | `salmon` → `deco_peach` → `white` | `sand` 49 |
| 39 | `deco_lilac` | `#C8A8E8` | Ocean Beach 粉彩淡紫立面 | `violet` → `deco_lilac` → `white` | `silver` 40 |

> 8 个新色两两最小距离 60（`teal`↔`bay_blue`），与原 32 色最小距离 35，可辨。

**使用规则（写进 `ART_STYLE_GUIDE.md` §3 新增 §3.1）**
1. Harbor West 原有资产**只用 0–31**（不返工）；扩展槽 32–39 只用于 Vice City / GTA 6 增量资产。
2. 角色、车辆车身仍只用 0–31；扩展色只允许出现在：霓虹/招牌、Art Deco 立面、水体/沙滩瓦片、GTA 6 新 UI 图标。
3. 单个资产最多使用 4 个扩展色（保持 GBA 观感，避免“现代高饱和”）。
4. 夜景霓虹优先用扩展色做**自发光层**，地面压暗仍用 `night`/`slate`（调研 01 §5.1）。

**`GTA-美术` 执行步骤**
1. `assets/scripts/generate_assets.py`：`PALETTE` 末尾追加 8 项；`DARKER` / `LIGHTER` 阶梯表按上表补 8 色；`verify()` 无需改逻辑（它按 `PAL_SET` 校验，追加后自动接受新色）——但新增一个 `verify_hw_only(img)`，对 Harbor West 资产断言不含 32–39。
2. 生成 `palettes/gta_vice_40.hex` / `.png`（8×5 色块）；**保留** `gta_gba_32.hex` 不变（旧资产校验仍用它）。
3. `manifest.json` 的 `palette` 数组追加 32–39，加字段 `palette_version: "1.1"`。
4. 通知开发同步 `game/scripts/core/gba_palette.gd`：`HEX` 追加 8 项 + 常量 `NEON_PINK` 等（占位切片也能用）。

**开发侧顺带统一（非阻塞，G2 内完成）**：雷达/编辑器色改为色板色——`ROAD→asphalt`、`SIDEWALK→concrete`、`SOLID→ink`、`WATER→blue`、`BARRIER_LOW→tan`、`LOT→silver`、`GRASS→green`、`ALLEY→asphalt_l`，新值 `SAND→sand`、`BOARDWALK→brown`、`CAUSEWAY→asphalt_l`（与 01 文档 §6.2 一致）；快喷雷达图标 = `neon_pink`。完成后 `docs/design/01` §1.3、`04` §6.4 的历史色值改为色板名（交策划修订，§3.3）。

### 1.3 GTA 6 新增 HUD 元素（480×270 坐标）

| 元素 | 位置 (x, y) | 尺寸 | 颜色 | 规则 |
|---|---|---|---|---|
| 主控头像框 | (8, 166) | 20×20（内 16×16 缩略头像） | 边框 `steel_l` | 雷达上方；G4 切换时翻转 0.5 s |
| 搭档头像框 | (30, 166) | 20×20 | 边框 `steel` | 有 AI 搭档时显示；倒地时灰化 + 倒计时 |
| 帮派热度 | 右对齐 x = 472，y = 36 | 12×12 骷髅 + 数字 | `red_l` | M4：帮派追车数；`lose_gang` 后淡出 |
| 劫案倒计时 | (216, 24)（任务计时器下方） | 48×16 | `miami_cyan`，< 15 s 变 `neon_pink` 闪 | M10 室内 `T_police` |
| 抢劫 / 安放读条 | 玩家脚下 | 24×24 | `yellow` 进度圈 | 复用 `fx_arrest_ring` 换色 |
| 进度计数 | 任务提示条右端 | — | 白字 | “Fleeca 1/3”“基站 2/3”“现金 7/10” |

---

## 2. GTA 6 增量资产清单（面向 `GTA-美术`）

> 规格沿用 `ART_STYLE_GUIDE.md`（朝 +X、横向条带、最左 = 最底层、1 px `ink` 描边、二值透明）与 `docs/design/05` A2；建筑占地**必须**等于 01 文档 §4.1 的矩形（1 tile = 16 px），逻辑层数 ≤ 40。新增色按 §1.2 规则使用。

### 2.1 G1（Harbor West 换皮，1 周）

| 优先级 | 资产 | 规格 | 说明 |
|---|---|---|---|
| P0 | `characters/jason_topdown*.png` + `ui/portraits/jason_48.png` | 见 02 §4 | M1 主角 |
| P0 | `vehicles/muscle` 红色变体确认 | 32×16 ×9 层（现 `sports_car_stack.png` 为 8 层，按 05 A3 补到 9 层或保持 8 层并在 manifest 标注） | Phoenix 替身 |
| P1 | `characters/cal_topdown.png` + 头像 | 见 02 §4 | G1 只需头像（提示条） |
| P1 | `ui/icon_spray_neon.png` | 8×8 | 快喷雷达图标改 `neon_pink`（首个扩展色用例） |

### 2.2 G2（vice_city_mini 灰盒 → 可玩）

| 优先级 | 类别 | 资产 | 规格 | 说明 |
|---|---|---|---|---|
| P0 | 瓦片 | `tiles/vice_ground_16.png` | 16×16 网格，至少 24 块 | 沙滩 ×3 变体（`sand`/`white`/`deco_peach` 点）、沙滩↔人行道过渡 ×4、木栈道横/竖 ×2（`brown`/`tan`）、木栈道坡道缺口 ×1、堤道桥面 ×2（`asphalt_l` + 白线）、堤道护栏（直/端头）×2、护岸矮墙 ×2、海湾水 4 帧（`bay_blue`/`teal`）、浅海浪线 4 帧（`bay_shallow`） |
| P0 | 建筑 | `buildings/raul_planning_stack.png` | 占地 6×4（96×64 px），28 层 | 红砖工业棚、卷帘门朝南（院子）（调研 01 §5.3：`brick` + 卷帘门 + 院内厢式货车） |
| P0 | 建筑 | `buildings/sinfrontera_bank_stack.png` | 8×6（128×96），40 层，唯一切片 ≤ 14 + `*_stack.json` | `steel`+`white` 玻璃幕墙，屋顶直升机坪“H”+ `ochre` 金边（调研 01 §5.3），正门朝南 |
| P0 | 建筑 | `buildings/fleeca_stack.png` | 4×3（64×48），20 层 | `green`+`white` 绿色条带屋顶；入口朝向由实体 `angle_deg` 旋转（#1/#2 朝北、#3 朝东） |
| P0 | 建筑 | `buildings/jack_of_hearts_stack.png` | 6×5（96×80），24 层 | `violet`+`salmon` 墙，屋顶红心霓虹（`neon_pink`/`neon_pink_d`），正门朝北 |
| P0 | 道具 | `props/cell_tower_stack.png` | 32×32 帧（2×2 tiles），32 层，唯一切片 8 | 格构铁塔 + 底部围栏；顶层红灯 2 帧 |
| P0 | 道具 | `props/container_scoop_mask.png`、`props/container_open_stack.png` | 48×16 | M5：Scoop 标志变体、开门集装箱 |
| P0 | 道具 | `props/palm_stack.png`（05 A5 已列 P1，提到 P0） | 32×32，24 层 | 海滨大道 / 沙滩大量使用 |
| P1 | 建筑 | `buildings/rooftop_bar_stack.png`（5×3）、`storage_stack.png`（4×3）、`auto_world_stack.png`（4×4，展厅玻璃）、`impound_booth_stack.png`（2×1） | 16–28 层 | M5/M4/M1 |
| P1 | 建筑 | Ocean Beach Art Deco 模块 `deco_a/b/c_stack.png` | `deco_a` 5×4、`deco_b` 5×3、`deco_c` 5×5（填 x 61–65 的 `a` 区），28–36 层 | 粉彩：`deco_peach`/`deco_lilac`/`teal`/`ice`/`white`，霓虹招牌层用 `neon_pink`/`miami_cyan` |
| P1 | 角色 | Lucia、Raul、帮派打手 | 见 02 §4 | — |
| P1 | UI | `ui/icons_gta6.png`（8×8 ×10）：规划室 R、Fleeca $、基站塔、银行金库、帮派骷髅、搭档头像框、Y Hotel、Rialto/Waxman 换车点、交车区、剧情卡角标 | 8×8 | 雷达图标 |

### 2.3 G3（劫案链）

| 优先级 | 资产 | 规格 | 说明 |
|---|---|---|---|
| P0 | `buildings/y_hotel_stack.png` | 5×6（80×96），40 层 | `ice`+`cyan`/`miami_cyan` 弧形 Art Deco 塔楼 + “Y”招牌（调研 01 §5.3），正门朝东 |
| P0 | `buildings/venture_apts_stack.png` | 5×5（80×80），36 层 | Rockridge 公寓楼，楼门朝南 |
| P0 | `vehicles/bus_stack.png` | 48×20，16 层 | M10 紧急撤离 |
| P0 | `vehicles/swat_van_stack.png` | 36×18，14 层（`van` 换色 `ink`/`slate`） | M10 |
| P0 | `vehicles/cruiser_corrupt` 变体 | 32×16 | M8 Méndez 特遣队（深色涂装） |
| P0 | `ui/heist_overlay.png` | 480×270 背景 + 元件图集 | M10 室内浮层：大厅、金库门、钻孔 QTE 指针、线缆摄像头方向键、10 捆现金格子 |
| P0 | 角色 | Boobie、Cal、Karim、腐败警察、SWAT | 见 02 §4 |
| P1 | 夜间霓虹层 | 主要地标的 `*_emissive.png`（同表布局，只画灯管） | 程序在夜间模式叠加（调研 README：G3 加夜间霓虹） |
| P1 | `fx/sand_dust.png` | 16×16 ×4 | 沙地胎痕替代 |

### 2.4 G4（可选）

`keys_lento` / `port_gellhorn` 瓦片与建筑（调研 01 §1.1 表、§4.2 方案 B）、Lucia 囚服、`ambulance`/`armored`/`catering` 车型（`van` 换皮）、【待补】角色头像（对照官方素材后再画）。

---

## 3. 开发增量与 G1–G4 验收（面向 `GTA-开发`）

### 3.1 地图管线扩展

| # | 项 | 文件 | 内容 | 里程碑 |
|---|---|---|---|---|
| D1 | IntGrid 9–11 | `tools/ldtk_writer.py`、`scripts/world/city_map.gd`（`Cell` 枚举）、`scripts/world/ldtk_loader.gd`（`NAME_TO_CELL` 加 `sand`/`boardwalk`/`causeway`） | 值定义见 01 文档 §6.2 | G2 |
| D2 | Vice 转换器 | 新 `tools/vice_ascii_to_ldtk.py`（或给 `ascii_to_ldtk.py` 加 `--spec`） | 读 `docs/design-notes/vice_city_ascii.txt` + `vice_city_entities.json`；LEGEND 扩展；地标/实体不再硬编码；**现脚本直接跑会把 `h`/`z`/`w` 变成 SOLID（已实测）** | G2 |
| D3 | 地表修正 | `city_map.gd::get_surface` | `SAND`：抓地 ×0.6、极速 ×0.7、胎痕换扬尘；`CAUSEWAY` 同 `ROAD` | G2 |
| D4 | 木栈道碰撞 | `scripts/core/physics_layers.gd` | 新层 `vehicle_block`：只挡车辆，不挡行人/玩家步行 | G2 |
| D5 | 水体防卡死 | `vehicle_controller.gd` / `player_controller.gd` | 被撞入 `WATER` 格（理论上被护栏挡住）→ 0.2 s 内推回最近可通行格 | G2 |
| D6 | 堤道规则 | `population_manager.gd` | `CAUSEWAY` 不刷行人/停放车；`RoadblockPoint.causeway=true` 在 3★ 时优先 | G2 |
| D7 | 雷达 | `minimap.gd` / `city_map.gd` | 新 IntGrid 色 + 新图标（§2.2 UI）；颜色改色板色（§1.2） | G2 |
| D8 | 坐标一致性 | CI 脚本 | `python3 docs/design-notes/gen_vice_city_map.py --check` + `check_gta6_design.py` 进 `game/tests/run_tests.sh` | G2 |

### 3.2 任务引擎（仓库内尚无，需新建）

| # | 机制 | 说明 | 用到的任务 | 里程碑 |
|---|---|---|---|---|
| E1 | `MissionManager` 自动加载 + JSON 读取 | 按 `docs/design/03` §4.3 + 本目录 03 §0.2；状态名严格用 `Idle/Active/ObjectiveComplete/Success/Failed`；旧 ID 别名：`hot_delivery→delivery_01`、`street_rampage→rampage_01` | 全部 | G1 |
| E2 | `spray_vehicle` 步骤 | 监听快喷成功事件；`cost_override` | M1 | G1 |
| E3 | `MissionVars` | 任务间变量（`heist_towers`、`heist_outcome`、任务完成表）；G3 落盘 `user://gta6_progress.json` | M6→M10 | G3 |
| E4 | `MissionGiver` / `RobberyTarget` / `CellTower` 实体 | 字段见 01 §6.3；`interact_hold` 进度圈 | M3、M6、M10 | G2 |
| E5 | 帮派阵营 `gang_salton` | 发现判定、步行打手、追车（复用警车 AI 去掉抓捕）、`lose_gang`、骷髅 HUD | M4 | G2 |
| E6 | `swap_vehicle` | 上车瞬间无 LOS → 直接 `Escaped` | M7 | G2 |
| E7 | AI 搭档 `Follow` / `Gunner` | 02 §1.3、03 §4 参数；搭档不死（倒地 8 s） | M7、M8、M6 | G3 |
| E8 | 包围生成器 + `set_busted_enabled` + `spray_shop_refuse` + 星级锁定 20 s | 03 §6 | M8 | G3 |
| E9 | 室内 UI 浮层（`qte`、`cash_grab`）+ `branch` | 浮层期间暂停街面 AI；`T_police` 倒计时 | M10 | G3 |
| E10 | 新车型 `bus`、`swat_van`；`muscle`/`cruiser` 颜色变体 | 数值见 03 §8 | M10、M8 | G3 |
| E11 | `story_card` 剧情卡浮层 | 03 §10.4 | 链路衔接 | G3 |
| E12 | 双主角自由切换 | 02 §1.3 G4 行 | — | G4 |

**代码现状与设计的已知偏差（本次顺手发现，供排期判断，不在 GTA 6 范围内强制修复）**

| 项 | 设计 | 代码现状 | 建议 |
|---|---|---|---|
| 通缉上限 | 1~3★，脱离视线冷却结束**一次清零** | `wanted_manager.gd`：0–5★，冷却结束**逐星衰减** | GTA 6 任务按 3★ 设计；M8 的“锁 3★ 20 s”、M10 的 `set_min_wanted 3` 两种衰减方式都能工作；是否回归“一次清零”由开发 + 策划另议 |
| HUD 护甲行 | 04 §6.3 为护甲条 | `hud.gd` 用作“车况条” | GTA 6 不依赖护甲行；M8 安全阀给护甲时需要护甲显示 |
| 角色帧规格 | `docs/design/05` A6：24×24、5 方向逐帧 | 实际资产 `player_topdown.png`：16×16 ×4、朝 +X 程序旋转 | GTA 6 角色全部按实际实现（02 §4）；05 A6 待策划修订 |
| 任务 ID | `delivery_01` / `rampage_01` | `ascii_to_ldtk.py`：`hot_delivery` / `street_rampage` | E1 别名 |

### 3.3 文档待修订（交 `GTA-设定`，本轮不改原 Harbor West 文档正文）

1. `docs/design/01` §1.3、`04` §6.3/§6.4：历史色值 → 色板名（§1.2 映射）。
2. `docs/design/05` A1：色板路径改 `assets/palettes/gta_gba_32.hex`（v1.1 后为 `gta_vice_40.hex`）；A6 角色帧规格改 16×16 程序旋转。

### 3.4 分阶段验收 Checklist

**G1 · Harbor West 换皮（1 周）**
- [ ] `MissionManager` 读取 `gta6_m1.json` 与 `delivery_01`，两者互斥运行；03 §1.4 全部勾选。
- [ ] Jason 精灵替换默认主角，头像出现在提示条左侧。
- [ ] 快喷雷达图标为 `neon_pink`（扩展色首个用例，验证色板 v1.1 管线）。
- [ ] `generate_assets.py` 色板校验通过（HW 资产不含 32–39）。

**G2 · vice_city_mini 灰盒可玩**
- [ ] `gen_vice_city_map.py --check` 与 `check_gta6_design.py` 通过；`vice_city_mini.ldtk` 由转换器生成，LDtk 1.5 可打开。
- [ ] 两条堤道可驾驶，桥上无行人/停车；木栈道车辆进不去、行人可走；沙滩降速可感知。
- [ ] 22 个地标 `Building` 占地与 01 §4.1 完全一致（脚本比对 JSON）。
- [ ] M5、M4、M7(lite)、M3 按链路可连续通关；帮派追车、抢劫读条、换车清星工作正常。
- [ ] 3★ 时堤道口路障生成且可冲卡；封任一堤道 RoadGraph 仍连通（开发复验路点层）。
- [ ] 60 FPS（与 MVP B1 相同标准，场景含 30+ 棕榈与 Art Deco 堆叠建筑）。

**G3 · 劫案链**
- [ ] M7 完整版 `Gunner`、M8 包围突围、M6 基站、M10 两种结局全部通关；`heist_towers` 跨任务生效并落盘。
- [ ] M10：`heist_towers`=1/2/3 → 60/120/180 s；完美 $150,000 / 紧急 $100,000。
- [ ] 室内浮层期间街面 AI 暂停；浮层可用手柄完成全部 QTE。
- [ ] Y Hotel、Venture、Ocean Beach Art Deco 模块、夜间霓虹层到位。
- [ ] 剧情卡在 03 §10.4 的 5 个插入点出现，内容为调研要点转述。

**G4 · 可选扩展**
- [ ] 双主角自由切换（02 §1.3）；03 §9 摘要表中选定任务落地；方案 B Level 切换（调研 01 §4.2）。
- [ ] 若计划公开发布：按调研 README §1 第 5 条把专有名词改为致敬式原创命名（地名/人名/任务名一次性替换表）。

---

## 附录 A · 历史色值 → 32 色板最近色（RGB 欧氏距离）

| 用途（原文档） | 历史色值 | 建议改用 | 距离 |
|---|---|---|---|
| 描边/最暗 | `#141018` | `ink` `#0F0E17` | 5 |
| 沥青路面 | `#3B3D4A` | `slate` `#2F2F45`（或 `asphalt` `#45455A`） | 19 |
| 人行道 | `#8A8F9E` | `concrete` `#8B8B9C` | 5 |
| 车道白线 | `#E8E8E0` | `white` `#F2F0E6` | 14 |
| 中心黄线 | `#E8C040` | `yellow` `#F8E04A` | 37 |
| 海水深 | `#2A5C8A` | `blue` `#2854A8` | 31 |
| 海水浅 | `#3F86B8` | `sky` `#3C8CE6`（Vice 海湾改用 `bay_blue`） | 46 |
| 草地 | `#4F7A3A` | `green` `#2E6A3A` | 37 |
| 红砖仓库 | `#9C4A3A` | `brick` `#9A4E2A` | 17 |
| 出租车黄 | `#F2C230` | `yellow` `#F8E04A` | 40 |
| 警车深蓝 | `#1D2B53` | `navy` `#16285A` | 10 |
| 肌肉车红 | `#C8323C` | `red_l` `#E04438` | 30 |
| 货车米白 | `#D8D4C8` | `silver` `#BDBDC8` | 35 |
| **霓虹粉** | **`#FF5FA2`** | 32 色内无合适色（`salmon` 67）→ **v1.1 `neon_pink`** | 67 |
| 火焰橙 | `#FF8A20` | `orange` `#FF9A22` | 16 |
| 烟雾灰 | `#A0A0A0` | `concrete` `#8B8B9C` | 30 |
| 警灯红 | `#FF3040` | `red_l` `#E04438` | 38 |
| 警灯蓝 | `#3070FF` | `sky` `#3C8CE6` | 39 |
| HUD 金钱绿 | `#6CE06C` | `lime` `#A2D266` | 56 |
| 小巷 | `#5A4E46` | `asphalt` `#45455A` | 30 |
| 停车场 | `#9A9890` | `concrete` `#8B8B9C` | 23 |
| 矮墙 | `#C0A040` | `tan` `#CC8448` | 31 |
