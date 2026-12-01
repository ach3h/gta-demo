# 科奇纳岛海滩（Isla Coquina）瓦片集索引（`tiles/vice_beach_tileset.png`，文件名为内部 ID）

> 由 `scripts/generate_gta6_assets.py` 生成 · 色板 v1.1 · 128×48 px，16×16 瓦片，**8 列 × 3 行 = 24 块**，无边距无间隔。
> Godot：TileSet → Atlas，Texture Region Size 16×16；IntGrid 对齐开发侧 `Collision`：`SAND(9)` / `BOARDWALK(10)` / `WATER(2)` / `SIDEWALK(5)`。

| 索引 | 图集坐标 | 名称 | 说明 | IntGrid | 碰撞 |
|---|---|---|---|---|---|
| 0 | (0,0) | `sand_dry` | 干沙滩（基础，颗粒噪点） | `SAND(9)` | none |
| 1 | (1,0) | `sand_shells` | 干沙滩 + 贝壳/海星点缀 | `SAND(9)` | none |
| 2 | (2,0) | `sand_footprints` | 干沙滩 + 脚印（随机点缀） | `SAND(9)` | none |
| 3 | (3,0) | `sand_towel` | 干沙滩 + 洋红/青绿条纹沙滩巾（装饰） | `SAND(9)` | none |
| 4 | (4,0) | `sand_wet` | 湿沙滩（基础） | `SAND(9)` | none |
| 5 | (5,0) | `sand_dry_wet_e` | 干→湿沙过渡（湿沙在东） | `SAND(9)` | none |
| 6 | (6,0) | `foam_e` | 海岸白沫·海在东（西侧湿沙） | `SAND(9)` | none |
| 7 | (7,0) | `foam_w` | 海岸白沫·海在西（东侧湿沙） | `SAND(9)` | none |
| 8 | (0,1) | `foam_n` | 海岸白沫·海在北（南侧湿沙） | `SAND(9)` | none |
| 9 | (1,1) | `foam_s` | 海岸白沫·海在南（北侧湿沙） | `SAND(9)` | none |
| 10 | (2,1) | `shallow` | 青绿浅海（基础） | `WATER(2)` | full |
| 11 | (3,1) | `shallow_ripple` | 青绿浅海 + 波光 | `WATER(2)` | full |
| 12 | (4,1) | `shallow_deep_e` | 浅海→深海过渡（深海在东） | `WATER(2)` | full |
| 13 | (5,1) | `deep` | 深海（基础） | `WATER(2)` | full |
| 14 | (6,1) | `deep_wave` | 深海 + 白浪 | `WATER(2)` | full |
| 15 | (7,1) | `promenade` | 海滨大道粉彩方砖（奶油/珊瑚） | `SIDEWALK(5)` | none |
| 16 | (0,2) | `boardwalk_h` | 木栈道·横向（东西走向，南北侧护木） | `BOARDWALK(10)` | none |
| 17 | (1,2) | `boardwalk_v` | 木栈道·纵向（南北走向，东西侧护木） | `BOARDWALK(10)` | none |
| 18 | (2,2) | `boardwalk_cross` | 木栈道·十字/平台（四角立柱） | `BOARDWALK(10)` | none |
| 19 | (3,2) | `boardwalk_corner_ne` | 木栈道·转角，连通北与东（西/南侧护木） | `BOARDWALK(10)` | none |
| 20 | (4,2) | `boardwalk_corner_nw` | 木栈道·转角，连通北与西（东/南侧护木） | `BOARDWALK(10)` | none |
| 21 | (5,2) | `boardwalk_corner_se` | 木栈道·转角，连通南与东（西/北侧护木） | `BOARDWALK(10)` | none |
| 22 | (6,2) | `boardwalk_corner_sw` | 木栈道·转角，连通南与西（东/北侧护木） | `BOARDWALK(10)` | none |
| 23 | (7,2) | `promenade_palm` | 粉彩方砖 + 棕榈马赛克装饰地砖 | `SIDEWALK(5)` | none |

拼装规则（自西向东的标准海滨断面）：

`promenade(_palm)` → `boardwalk_v` → `sand_dry`/`sand_shells`/`sand_footprints`/`sand_towel` → `sand_dry_wet_e` → `sand_wet` → `foam_e` → `shallow`/`shallow_ripple` → `shallow_deep_e` → `deep`/`deep_wave`。

- 海岸线朝向：`foam_<dir>` 的 `<dir>` = 海所在方向；`foam_w/n/s` 由 `foam_e` 旋转得到，波形周期 16px，纵向四方连续。
- 木栈道：`boardwalk_h` 东西走向、`boardwalk_v` 南北走向；`boardwalk_corner_<两个连通方向>`，护木画在不连通的两侧；`boardwalk_cross` 为平台/十字口。木栈道外沿用 `BARRIER_LOW` 包边（见地图设计文档 §4.3）。
- 随机点缀：`sand_shells` ≤ 12%、`sand_footprints` ≤ 8%、`shallow_ripple` ≈ 30%、`deep_wave` ≈ 25%；`sand_towel` 手工摆放。
- 与道路瓦片集（`road_tileset.png`）衔接：海滨大道（Shore Drive）东侧人行道用 `curb_w`，再接 `promenade`。
