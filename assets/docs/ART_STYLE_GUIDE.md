# GTA-美术 · 统一美术规范（ART STYLE GUIDE）

> **2026-12-01 原创 IP 去敏（UTC+8）**：项目对外名改为《粉红警笛》`PINK SIREN`（城市 米拉索湾 Mirasol Bay，警局 MBPD），依据 `docs/design/gta6/06_original_ip_rename.md`。美术侧已落地：横幅 `LIGHTS OUT` / `CUFFED`、主菜单 Logo `ui/title_logo_pink_siren(_anim).png`、图标 `game/icon.svg` + `ui/icon_pink_siren_128.png`、The Velvet Ace / Sunbelt Savings / Escudo National Bank 建筑招牌、`props/signs/` 招牌贴图；生成顺序 `generate_gta6_assets.py → generate_p0_touch_assets.py → generate_rebrand_assets.py`。内部文件名 / 资源 ID（`jason_*`、`jack_of_hearts`、`gta_gba_*.hex` 等）按 06 §0 保留；本文其余处的旧名仅为历史记录，本文件不随包发布，对外分享前再整体清理。


> 版本 **1.1.0**（2026-11-30 UTC+8）· 风格基准：Game Boy Advance《Grand Theft Auto Advance》式顶视角都市 + **GTA 6 / Vice City · Ocean Beach 迈阿密霓虹** · 技术：Sprite-Stacking 伪 3D + Godot 4
> 资产由 `assets/scripts/generate_assets.py`（v1.0 首批）与 `assets/scripts/generate_gta6_assets.py`（v1.1 GTA 6 批次）生成，脚本内置色板 / 二值 Alpha / 确定性自动校验；**改资产先改脚本，再重新生成**（运行顺序：先 v1.0 脚本，再 v1.1 脚本，后者会把 manifest 合并回 v1.1）。
>
> **v1.1 变更摘要**：① 逻辑分辨率统一为 **480×270**（对齐 `docs/design/00_overview_mvp.md`，×4 = 1920×1080），240×160 / 320×180 降为历史参考；② 色板升级为 **v1.1 · 40 色**（索引 0–31 不变，新增 32–39 迈阿密洋红霓虹 / 青绿 / 粉彩）；③ 新增 **48×48 对话头像**规范（§9.2）；④ 新增 GTA 6 双主角、Ocean Beach 建筑 / 地标 / 道具与 Vice Beach 瓦片集（§7.2、§8.2、§9.1）。

---

## 1. 核心原则（红线）

1. **只用 v1.1 · 40 色色板**：任何不在 `palettes/gta_gba_v1_1.hex` 中的颜色都视为缺陷（脚本 `verify()` 会直接报错）。v1.0 资产只用其中 0–31（即 `gta_gba_32.hex`），天然兼容。
2. **零抗锯齿 / 零模糊**：alpha 只允许 0 或 255；所有缩放、旋转一律最近邻（NEAREST）。禁止双线性、禁止软边笔刷、禁止半透明阴影。
3. **整数倍放大**：预览、截图、游戏窗口均按整数倍放大（×2/×3/×4/×5/×6）。
4. **统一光源**：主光源固定在左上（西北，方位角 315°）。
5. **资产只存放在本地仓库与工作目录**，严禁托管到 Cursor Origin。
6. 文档全部中文；图片内标签使用英文像素字体（Press Start 2P，OFL 授权，`fonts/`），避免中文方块乱码。

## 2. 分辨率与比例

| 项目 | 规格 |
|---|---|
| **基准逻辑分辨率（v1.1 起统一）** | **480×270**（16:9，30×16.875 瓦片，步行镜头 `zoom_foot = 1.0` 可见范围，见 `docs/design/00_overview_mvp.md`） |
| 480×270 推荐放大 | ×2 = 960×540，×3 = 1440×810，**×4 = 1920×1080**（默认窗口），×8 = 3840×2160 |
| 历史参考（v1.0） | 240×160（GBA 原生 3:2，15×10 瓦片）、320×180（16:9 过渡方案）。仅用于对照 GBA 原作比例和旧预览图 `world_and_ui_preview.png`，**新资产与关卡不再以其为基准** |
| 瓦片 | **1 tile = 16×16 px** |
| 载具 | 车长 **32 px（2 tiles）**，车宽 **16 px（1 tile）**，车身实体约 30×12 px |
| 人物 | 画布 **16×16 px**，实际肩宽 10 px，前后厚 5 px，含 1px 墨色描边 |
| 建筑（小型） | 单层 **48×48 px（3×3 tiles）**，占地实体 40×40 px，16 层 ≈ 16 px 视高 |

Godot 项目设置（`manifest.json → project_settings` 已给出机器可读版本）：

```
display/window/size/viewport_width  = 480   # v1.1 统一（历史：240 / 320）
display/window/size/viewport_height = 270   # v1.1 统一（历史：160 / 180）
display/window/size/window_width_override  = 1920   # ×4
display/window/size/window_height_override = 1080
display/window/stretch/mode         = "viewport"
display/window/stretch/aspect       = "keep"
display/window/stretch/scale_mode   = "integer"      # Godot 4.2+
rendering/textures/canvas_textures/default_texture_filter = Nearest
rendering/2d/snap/snap_2d_transforms_to_pixel = true
rendering/2d/snap/snap_2d_vertices_to_pixel   = true
```

## 3. 色板 v1.1（40 色）= GBA 复古 32 色 + 迈阿密扩展 8 色

文件：`palettes/gta_gba_v1_1.hex`（40 行，Lospec/Aseprite 可直接导入）与 `palettes/gta_gba_v1_1.png`（8×5 色块网格，×2）。旧文件 `palettes/gta_gba_32.hex/.png` 保留不动，v1.1 前 32 行与之逐行一致（`generate_gta6_assets.py` 启动时自动断言）。

### 3.1 索引 0–31（v1.0，未改动）

分组：灰阶 0–7（沥青/水泥/金属/高光）· 红 8–11（警灯/跑车/消防栓）· 棕褐 12–15（砖墙/皮肤/暖黄车漆）· 黄 16–17（道路标线/通缉星）· 绿 18–21（草地/绿篱）· 蓝 22–26（玻璃/护甲/警灯）· 紫 27–28（夜景/暗部）· 橙 29（火焰/转向灯）· 钢蓝 30–31（UI 金属框）。

| 索引 | 名称 | HEX |
|---|---|---|
| 00 | `ink` | `#0F0E17` |
| 01 | `night` | `#1B1B2F` |
| 02 | `slate` | `#2F2F45` |
| 03 | `asphalt` | `#45455A` |
| 04 | `asphalt_l` | `#5F5F73` |
| 05 | `concrete` | `#8B8B9C` |
| 06 | `silver` | `#BDBDC8` |
| 07 | `white` | `#F2F0E6` |
| 08 | `maroon` | `#5A1820` |
| 09 | `red` | `#A82830` |
| 10 | `red_l` | `#E04438` |
| 11 | `salmon` | `#FF8C70` |
| 12 | `brown` | `#5C341C` |
| 13 | `brick` | `#9A4E2A` |
| 14 | `tan` | `#CC8448` |
| 15 | `sand` | `#F0C27A` |
| 16 | `yellow` | `#F8E04A` |
| 17 | `ochre` | `#C0901E` |
| 18 | `forest` | `#1C3A28` |
| 19 | `green` | `#2E6A3A` |
| 20 | `grass` | `#5A9E46` |
| 21 | `lime` | `#A2D266` |
| 22 | `navy` | `#16285A` |
| 23 | `blue` | `#2854A8` |
| 24 | `sky` | `#3C8CE6` |
| 25 | `cyan` | `#7AD2F8` |
| 26 | `ice` | `#D0F4FF` |
| 27 | `plum` | `#3A2848` |
| 28 | `violet` | `#7A4C8C` |
| 29 | `orange` | `#FF9A22` |
| 30 | `steel` | `#56658A` |
| 31 | `steel_l` | `#8C9CBC` |

### 3.2 索引 32–39（v1.1 新增：迈阿密洋红霓虹 / 青绿 / 粉彩）

| 索引 | 名称 | HEX | 色组 / 阶 | 暗一档 | 亮一档 | 主要用途 |
|---|---|---|---|---|---|---|
| 32 | `magenta_d` | `#9E1F63` | 洋红霓虹·暗 | `plum` | `magenta` | 灯管暗部、霓虹光晕棋盘抖动、夜景招牌底、Lucia 发圈 |
| 33 | `magenta` | `#FF5FA2` | 洋红霓虹·主（= design/01 §1.3 霓虹粉） | `magenta_d` | `pink_l` | 霓虹灯管、Art Deco 招牌条、Jack of Hearts 外墙霓虹 |
| 34 | `pink_l` | `#FFB8D6` | 洋红霓虹·亮 / 粉彩粉 | `magenta` | `white` | 灯管高光、灯泡点、Art Deco 粉墙主色 |
| 35 | `teal_d` | `#146C6A` | 青绿·暗 | `forest` | `teal` | 浅海暗部 / 波纹、青绿霓虹光晕、玻璃暗部、纹身 |
| 36 | `teal` | `#2FB8A8` | 青绿·主 | `teal_d` | `mint` | 青绿浅海、迈阿密青绿霓虹、屋顶泳池、Fleeca 玻璃 |
| 37 | `mint` | `#9EEBD2` | 青绿·亮 / 粉彩薄荷 | `teal` | `white` | 波光、白沫过渡、薄荷 Art Deco 立面、霓虹高光 |
| 38 | `peach` | `#FFD0B0` | 粉彩珊瑚·亮 | `sand` | `white` | 珊瑚粉立面亮面、海滨方砖、鼻尖/肤色高光 |
| 39 | `sand_l` | `#FBE8B8` | 沙滩高光 / 奶油白 | `sand` | `white` | 干沙亮粒、奶油 Art Deco 立面、屋顶甲板 |

> 组合即“暗 / 主 / 亮”三阶：洋红 `magenta_d → magenta → pink_l`；青绿 `teal_d → teal → mint`；粉彩暖色 `salmon(11) → peach → white`、`tan(14) → sand(15) → sand_l → white`。
> 场景色调速查：**Ocean Beach 粉彩 Art Deco** = `pink_l / mint / sand_l / peach` 立面 + `white` 眉檐 + `navy/blue/cyan` 玻璃；**海滨浅海** = `sand_l → sand → tan`（干→湿沙）→ `white/mint` 白沫 → `teal`（`mint`/`teal_d` 波纹）→ `blue/navy` 深海；**夜间洋红霓虹** = 灯管 `magenta` + 高光 `pink_l` + 一圈 `magenta_d` 棋盘抖动光晕，地面压暗到 `night/slate/plum`；青绿霓虹同理用 `teal_d / teal / mint`。

### 3.3 明暗阶梯

每个颜色在脚本 `DARKER` / `LIGHTER` 表中定义了“暗一档 / 亮一档”的同色相邻居（如 `red_l → red → maroon → plum`、`pink_l → magenta → magenta_d → plum`），所有阴影、高光、AO 只允许沿阶梯取色。v1.1 只**追加**新色的阶梯，未修改 0–31 的任何映射，因此 v1.0 资产重新生成结果逐像素不变。机器可读版本见 `manifest.json → palette[].darker / lighter`。

## 4. 光影规范

- **主光源**：西北 315°。平面精灵（瓦片、角色、UI、特效）左上边缘提亮一档，右下边缘压暗一档；路缘石朝北/西的立面用 `white`（受光），朝南/东的立面用 `slate`（背光）。
- **投影**：向东南偏移（载具 +1,+2，建筑 +2,+3 逻辑像素）。阴影 = 背景色沿阶梯压暗两档的核心区 + 一圈棋盘格抖动（压暗一档）形成“柔和边缘”，全程无半透明、无模糊。
- **Sprite-Stacking 高度梯度**（`stack_gradient()`）：
  - 底部约 20% 的切片整体压暗一档（底盘/地基 AO，接地感）；
  - 顶层切片的西北边缘像素提亮一档（顶部受光）；
  - 中间切片保持固有色。
- **描边**：平面角色烘焙 1px `ink` 描边；堆叠物体的 1px 外描边在渲染时添加（预览脚本 `outline()`，Godot 中可用 SubViewport + 描边着色器实现），切片本身不烘焙描边，以免旋转时出现锯齿“内线”。

## 5. Sprite-Stacking 通用规范

| 参数 | 规定 |
|---|---|
| 切片排布 | 水平条状 `W*N × H`，frame 0 = 最底层（slice 0），frame N-1 = 最顶层 |
| 层偏移 | `layer_offset_y = -1` 逻辑像素（屏幕空间，不随物体旋转） |
| 默认朝向 | 车头 / 正面朝 **+X（右）**，`rotation = 0` |
| 旋转约定 | 与 Godot 一致：y 轴向下，`rotation_degrees` 正值为顺时针 |
| pivot | 单层几何中心（载具 16,8；建筑 24,24），`centered = true` |
| 排序 | 以节点位置（pivot，底层中心）做 Y-Sort |
| 渲染分辨率 | 在 **480×270** 逻辑分辨率下逐层旋转后再整数放大（×4 = 1920×1080），保证像素格对齐 |

Godot 4 参考实现（每层一个 Sprite2D，共享同一张条状贴图）：

```gdscript
# sprite_stack.gd —— 挂在 Node2D 上
@tool
extends Node2D
@export var sheet: Texture2D
@export var layers: int = 10
@export var layer_offset_y: float = -1.0
@export var stack_rotation: float = 0.0:   # 弧度，0 = 朝 +X
	set(v):
		stack_rotation = v
		for s in get_children():
			if s is Sprite2D: s.rotation = v

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in layers:
		var s := Sprite2D.new()
		s.texture = sheet
		s.hframes = layers
		s.frame = i
		s.centered = true
		s.position = Vector2(0, i * layer_offset_y)   # 屏幕空间上移，不随旋转
		s.rotation = stack_rotation
		add_child(s)
```

> 相机旋转时：对所有堆叠物体统一叠加相机角度；层偏移始终沿屏幕 -Y，保证“俯视 + 高度”的错觉一致。

## 6. 载具

所有载具单层 32×16，车头 +X，底盘阴影/四轮在 slice 0。碰撞盒为 `RectangleShape2D`，略小于车身。

| 文件 | 层数 | 尺寸 | 碰撞盒 | 切片结构（下 → 上） |
|---|---|---|---|---|
| `vehicles/police_cruiser_stack.png` | 10 | 320×16 | 28×14 | 0 底盘阴影+四轮 → 1 下裙/保险杠/轮毂 → 2 黑白撞色下车身+保险杠+前后灯 → 3 车身中段（门缝/门把手）→ 4 腰线+后视镜 → 5 黑色引擎盖/后备箱顶面+白色座舱底座 → 6 挡风玻璃与后窗（深蓝+亮青高光）→ 7 座舱上段 → 8 白色车顶+警灯底座 → 9 红蓝发光警灯 |
| `vehicles/sports_car_stack.png` | 8 | 256×16 | 28×13 | 0 底盘+宽后轮 → 1 深红下车身 → 2 亮红车身+侧进气+灯组+双排气 → 3 引擎盖/尾盖顶面+双白赛车条纹 → 4 深色座舱+尾翼立柱 → 5 座舱上段 → 6 条纹车顶+尾翼板 → 7 尾翼顶面 |
| `vehicles/sedan_stack.png` | 9 | 288×16 | 28×14 | 0 底盘+四轮 → 1 下车身+镀铬保险杠 → 2 暖黄车身+圆灯+镀铬格栅 → 3 镀铬腰线 → 4 引擎盖缝/中脊/立标+后备箱缝+后视镜 → 5 座舱下段 → 6 座舱上段 → 7 车顶+雨槽 → 8 车顶穹面 |

配色：警车 = `night` 黑 + `white` 白（洛城式黑白涂装），跑车 = `red`/`red_l` + `white` 双条纹，民用三厢 = `sand`/`tan` 暖黄 + `silver` 镀铬。玻璃统一 `navy` 底 + `cyan`/`ice` 斜向高光。

## 7. 建筑

`buildings/corner_shop_stack.png`：单层 48×48，16 层（768×48），占地 40×40，东南切角入口；店面朝南、朝东（临街）。

| 切片 | 内容 |
|---|---|
| 0 | 深色地基（外扩 1px） |
| 1 | 一楼踢脚线 |
| 2–3 | 临街橱窗（`sky`/`cyan`，`silver` 窗框），北/西面小窗，切角深蓝入口门 |
| 4 | 绿底黄点店招带 |
| 5–6 | 红白条纹遮阳棚（南/东外挑 3px → 1px，形成斜面） |
| 7 | 楼层腰线/檐口（外挑 1px） |
| 8–10 | 二楼砖墙（错缝砖纹）+ 规则窗户 + 窗台 |
| 11 | 楼层分隔线 |
| 12–13 | 三楼砖墙 + 窗户 |
| 14 | 灰水泥屋面 + 砖女儿墙 + 内侧阴影 + 空调外机/通风管/检修口底部 |
| 15 | 女儿墙压顶 + 两台空调外机顶面（风扇格栅）+ 通风管道口 + 检修口盖 |

碰撞：`ConvexPolygonShape2D`，点集见 manifest（40×40 去掉东南切角）。

### 7.2 GTA 6 · Ocean Beach 建筑与地标（v1.1）

通用：水平条状切片、frame 0 = 最底层、`layer_offset_y = -1`、主立面（临街）朝**南**、pivot = 单层几何中心、`centered = true`。每层内部填“屋面色”（只有最上层可见），外圈按立面着色：N/W 提亮一档、E 压暗一档、S 保持固有色；霓虹层不做方向光（自发光）。底部 ~20% 切片 AO、顶层西北边缘高光（同 `stack_gradient()`）。

| 文件 | 单层 | 层数 | 整图 | 碰撞 | 切片结构（下 → 上） |
|---|---|---|---|---|---|
| `buildings/art_deco_pink_stack.png` | 48×48 | 18 | 864×48 | 凸多边形 38×36，切角 3 | 0 地基 → 1-2 橱窗 + 青绿门 → 3 洋红霓虹招牌条（南侧外挑 1px）→ 4-12 三层客房（白色眉檐 + 南立面中央白色竖鳍）→ 13 白压顶 + 粉内圈女儿墙 → 14 二级退台洋红霓虹腰线 → 15 粉色二级屋面 → 16-17 三级“灯塔”+ 顶部洋红灯 |
| `buildings/art_deco_mint_stack.png` | 48×48 | 16 | 768×48 | 凸多边形 36×38，切角 6 | 0 地基 → 1-2 奶油首层 → 3 青绿霓虹带 → 4-11 薄荷 / 奶油横条纹 + 南立面竖向青绿灯箱 → 11 屋顶甲板 + 泳池（池壁内阴影、波光）→ 12 薄荷女儿墙 + 洋红/粉躺椅 → 13-15 楼梯间 + 青绿霓虹 |
| `buildings/art_deco_cream_stack.png` | 48×32 | 14 | 672×32 | 矩形 42×23 | 0 地基 → 1-3 临街橱窗 + 珊瑚边柱 → 4-5 珊瑚 / 白条纹遮阳棚（外挑 3→1px）→ 6 珊瑚腰线 → 7-10 二楼 → 11 珊瑚檐口（外挑 1px）→ 12-13 女儿墙 + 空调 + 中央山花 |
| `buildings/sinfrontera_bank_stack.png` | 64×48 | 20 | 1280×48 | 矩形 56×36 | 0-1 石材台阶 → 2-12 白色石柱廊（南北各 8 根）+ 深蓝玻璃 + 金框大门 → 8-9 金色门头 → 13 白色额枋 → 14 金色檐口 → 15-18 退台深蓝玻璃 → 19 屋顶直升机坪（金圈 + 白 H）+ 航空障碍灯 |
| `buildings/jack_of_hearts_stack.png` | 48×48 | 14 | 672×48 | 凸多边形 38×38，切角 3 | 0 地基 → 1-2 入口 → 3 洋红霓虹带 + 入口灯箱雨棚 → 4-9 深紫外墙 + 竖肋 → 10 顶部洋红霓虹 → 11-13 屋顶红心招牌（侧面 `maroon/red`，顶面 `red_l` + `pink_l/magenta` 霓虹描边 + 西北高光） |
| `buildings/fleeca_bank_stack.png` | 48×32 | 12 | 576×32 | 矩形 40×22 | 0 地基 → 1-4 首层 + 青绿玻璃门廊（南侧外挑）→ 5 门廊顶 → 6 绿色 Fleeca 招牌带 → 7-9 二层 → 10 绿色条带屋顶（屋顶识别符）→ 11 空调 / 天线 |

屋顶识别符（俯视 0° 一眼可辨）：粉色阶梯塔 = Art Deco 粉；泳池 = Art Deco 薄荷；条纹遮阳棚 = 奶油商铺；金圈 H = Sinfrontera；红心 = Jack of Hearts；绿条带 = Fleeca。

### 7.3 道具（v1.1）

| 文件 | 单层 | 层数 | 碰撞 | 切片结构 |
|---|---|---|---|---|
| `props/palm_tree_stack.png` | 32×32 | 14 | `CircleShape2D` r=2（只挡树干） | 0-10 2×2 树干，逐层向东南微弯（+4/+1.5 px），每 3 层一圈深色节；11-13 七叶星形树冠（11 外圈下垂叶尖 → 12 中圈 → 13 内圈 + 椰子），叶片西北侧 `lime` 受光 |
| `props/cell_tower_stack.png` | 24×24 | 20 | 矩形 16×16 | 0 水泥基座 + 机柜 → 1-17 收分铁塔（四角立柱，每 3 层一圈横撑 + X 斜撑，红白每 3 层交替）→ 14-16 面板天线 → 18 桅杆 → 19 红色障碍灯（对应开发侧 `CellTower` 实体） |

## 8. 道路瓦片集

`tiles/road_tileset.png`：96×64，16×16 瓦片，**6 列 × 4 行 = 24 块**，无边距无间隔。Godot：TileSet → Atlas，Texture Region Size 16×16。

| 索引 | 图集坐标 | 名称 | 说明 | 地形 | 碰撞 |
|---|---|---|---|---|---|
| 0 | (0,0) | `asphalt` | 沥青（基础路面，含颗粒噪点） | road | none |
| 1 | (1,0) | `asphalt_oil` | 沥青 + 油渍（随机点缀用） | road | none |
| 2 | (2,0) | `asphalt_manhole` | 沥青 + 井盖（路口中心点缀） | road | none |
| 3 | (3,0) | `yellow_double_h` | 双黄实线·横向道路中线 | road | none |
| 4 | (4,0) | `yellow_double_v` | 双黄实线·纵向道路中线 | road | none |
| 5 | (5,0) | `white_dash_h` | 白色虚线·横向车道分隔 | road | none |
| 6 | (0,1) | `white_dash_v` | 白色虚线·纵向车道分隔 | road | none |
| 7 | (1,1) | `zebra_h` | 斑马线·铺在横向道路上（行人纵向通过） | road | none |
| 8 | (2,1) | `zebra_v` | 斑马线·铺在纵向道路上（行人横向通过） | road | none |
| 9 | (3,1) | `stop_line_h` | 停止线·横向道路（白色竖条位于瓦片东侧） | road | none |
| 10 | (4,1) | `stop_line_v` | 停止线·纵向道路（白色横条位于瓦片南侧） | road | none |
| 11 | (5,1) | `sidewalk` | 人行道（8px 方砖，无路缘） | sidewalk | none |
| 12 | (0,2) | `curb_n` | 人行道 + 北侧路缘石（道路在北，受光立面） | sidewalk | none |
| 13 | (1,2) | `curb_s` | 人行道 + 南侧路缘石（道路在南，背光立面） | sidewalk | none |
| 14 | (2,2) | `curb_w` | 人行道 + 西侧路缘石（道路在西，受光立面） | sidewalk | none |
| 15 | (3,2) | `curb_e` | 人行道 + 东侧路缘石（道路在东，背光立面） | sidewalk | none |
| 16 | (4,2) | `corner_ne` | 路口转角·道路在北和东（东北圆角） | sidewalk | none |
| 17 | (5,2) | `corner_nw` | 路口转角·道路在北和西（西北圆角） | sidewalk | none |
| 18 | (0,3) | `corner_se` | 路口转角·道路在南和东（东南圆角） | sidewalk | none |
| 19 | (1,3) | `corner_sw` | 路口转角·道路在南和西（西南圆角） | sidewalk | none |
| 20 | (2,3) | `grass` | 草地 | grass | none |
| 21 | (3,3) | `grass_flowers` | 草地 + 小花 | grass | none |
| 22 | (4,3) | `hedge` | 灌木绿篱（不可通行装饰） | grass | full |
| 23 | (5,3) | `sidewalk_hydrant` | 人行道 + 红色消防栓 | sidewalk | none |

拼装规则：
- 双车道道路宽 3 瓦片：外侧两条 `asphalt`，中间 `yellow_double_h/v`；多车道之间用 `white_dash_h/v`。
- 道路两侧铺 `curb_*`（命名 = 道路所在方向），路口四角用 `corner_*`（命名 = 两条道路所在方向，圆角朝路口）。
- 斑马线铺在路口外侧一格：横向道路用 `zebra_h`，纵向道路用 `zebra_v`；停止线位于斑马线之前一格。
- 预览图 `world_and_ui_preview.png` 中含 15×10 瓦片的十字路口小街区（GBA 整屏 240×160，历史参考）和 5×5 路口拼装示例。

### 8.2 Vice Beach 瓦片集（v1.1）

`tiles/vice_beach_tileset.png`：128×48，16×16 瓦片，**8 列 × 3 行 = 24 块**，完整索引见 `tiles/vice_beach_tileset_index.md` 与 `manifest.json`。

| 类别 | 瓦片（索引） | IntGrid |
|---|---|---|
| 沙滩 | `sand_dry`(0) `sand_shells`(1) `sand_footprints`(2) `sand_towel`(3) `sand_wet`(4) `sand_dry_wet_e`(5) | `SAND(9)` |
| 海岸白沫 | `foam_e`(6) `foam_w`(7) `foam_n`(8) `foam_s`(9)（`<dir>` = 海所在方向） | `SAND(9)` |
| 海水 | `shallow`(10) `shallow_ripple`(11) `shallow_deep_e`(12) `deep`(13) `deep_wave`(14) | `WATER(2)`，碰撞 full |
| 海滨大道 | `promenade`(15) `promenade_palm`(23) | `SIDEWALK(5)` |
| 木栈道 | `boardwalk_h`(16) `boardwalk_v`(17) `boardwalk_cross`(18) `boardwalk_corner_ne/nw/se/sw`(19–22) | `BOARDWALK(10)` |

标准海滨断面（自西向东）：Ocean Drive（`road_tileset` 的 `curb_w`）→ `promenade(_palm)` → `boardwalk_v` → 干沙 → `sand_dry_wet_e` → `sand_wet` → `foam_e` → 浅海 → `shallow_deep_e` → 深海。白沫波形周期 16px，纵向四方连续。

## 9. 角色

`characters/player_topdown.png`：64×16，16×16 × 4 帧，朝 +X，pivot (8,8)，碰撞 `CircleShape2D` r=4。
帧序：0 并步 → 1 左腿前/右臂前 → 2 并步 → 3 右腿前/左臂前；`walk` 8 fps 循环，`idle` 用第 0 帧。白 T 恤 + 牛仔裤 + 深棕短发，1px 墨色描边。

### 9.1 GTA 6 双主角顶视行走帧（v1.1）

规格与 `player_topdown` 相同：64×16（16×16 × 4 帧）、朝 +X、pivot (8,8)、`CircleShape2D` r=4、`walk` 8 fps / `idle` 帧 0、1px `ink` 烘焙描边、零抗锯齿。与 v1.0 的差异：并步帧（0/2）双脚各露出 1px，保证鞋子 / 脚镣在待机时也可见。

| 文件 | 顶视识别点（头顶 + 肩是第一读） | 主色 |
|---|---|---|
| `characters/jason_topdown.png` | **反戴棒球帽**：4×4 深蓝帽冠（西北 `sky/blue` 高光）+ 向 -X 伸出 2px 的后檐 + 1px 银色后扣；白背心（肩外沿露肤）、裸臂 + `teal_d` 纹身点、卡其工装短裤 | `navy` 帽 / `white` / `tan` / `ochre` |
| `characters/lucia_topdown.png` | **深棕高马尾**：向 -X 拖出 3px（2px → 1px 尾尖）；头两侧 1px 金色耳环点；白背心、浅蓝牛仔、白球鞋 | `brown` 发 / `white` / `cyan·sky` / `yellow` |
| `characters/lucia_prison_topdown.png` | 同马尾轮廓；**橙色囚服连体衣**（含袖、裤）；右脚踝电子脚镣 = `asphalt` 黑灰环 + `red_l` 红灯像素（每帧可见） | `orange·tan` / `asphalt` / `red_l` |

同屏区分：Jason = 蓝色头顶 + 卡其腿；Lucia = 棕色头顶 + 马尾 + 浅蓝腿；囚服 = 整体橙色。

### 9.2 48×48 对话头像规范（v1.1 新增）

| 项目 | 规定 |
|---|---|
| 画布 | **48×48 px**（3×3 tiles），单帧 PNG，二值 Alpha（整张不透明） |
| 构图 | 正面半身肖像：头部约 18×22 px，居中略偏上（头顶 y≈6–9，下巴 y≈32），肩线 y≈34–37 起扩到画面两侧；背景占满画布 |
| 外轮廓 | 角色层烘焙 **1px `ink` 外轮廓**（8 邻域膨胀）；整张头像外再加 1px `ink` 画框，直接放进对话框即可 |
| 光源 | **西北 315°**：额头 / 左颊 / 鼻梁用亮一档（`sand`、`peach` 点高光），右颊 / 下颌 / 颈部用暗一档（`brick`）；下巴在颈部投 2 行阴影 |
| 五官 | 眼睛 4px 宽：上眼睑 1 行 `ink` + 眼白 / 虹膜 / 瞳孔 / 眼白（瞳孔靠鼻侧）；眉毛在眼睑上方 3 行；鼻 = 1 列受光 + 1 列右侧阴影 + 鼻孔 2 点；嘴 1–2 行。女性角色外眼角加 1px 上挑睫毛 |
| 像素纪律 | 零抗锯齿、无半透明、无渐变笔刷；背景渐变只用 4×4 有序抖动过渡；只用 v1.1 40 色 |
| 显示 | Godot `TextureRect`，`stretch_mode = KEEP`，在 480×270 下以 ×1（48 px）或 ×2（96 px）整数显示，过滤 Nearest |

| 文件 | 要点 | 背景 |
|---|---|---|
| `portraits/jason_48.png` | 棕色短寸（两鬓）、**反戴深蓝棒球帽**（前额是帽后部半圆开口 + 调节扣带，帽檐从头后右上方探出）、浅胡茬（`brick` 点阵）、浅色眼睛 `sky`、白背心 + 银链、肩部 `teal_d` 纹身边缘 | 暖色迈阿密落日：`magenta_d → magenta → salmon → orange → yellow` 抖动渐变 + 落日 + 棕榈剪影 + 海面倒影 |
| `portraits/lucia_48.png` | 深棕束发 + 高马尾（右侧颈后垂下）+ `magenta_d` 发圈、**小号金色圈耳环**（3×4 空心环）、棕色眼睛 + 上挑睫毛、红唇、白背心 + V 形金链吊坠 | 夜景：`night → plum → magenta_d`，左上洋红霓虹横管、右侧青绿霓虹竖管（暗阶棋盘光晕） |
| `portraits/lucia_prison_48.png` | 深棕束发（散落碎发、无耳环）、**橙色囚服 V 领 + 胸前编号牌**、嘴角微垂、眼下阴影 | 冷灰监狱：混凝土墙 + 身高刻度线 + 铁栏 |

## 10. 特效

| 文件 | 规格 | 用法 |
|---|---|---|
| `vfx/tire_mark.png` | 32×16，单帧，两条轮迹对齐后轮 y=2–4 / 11–13 | 右端新、左端旧（抖动渐稀）；按车身朝向贴花，pivot (32,8) 对齐后轴；通过 `modulate.a` 在渲染层 3 秒淡出 |
| `vfx/smoke_explosion_sheet.png` | 96×16，16×16 × 6 帧 | 0 白黄闪光+火星 → 1 橙红火球 → 2 火球扩张+暗部 → 3 火焰转黑烟 → 4 灰烟（边缘抖动）→ 5 棋盘抖动消散；12 fps 不循环，伤害判定帧 1–3，r=7 |

## 11. UI / HUD

`ui/hud_elements.png`：128×64 图集，用 `AtlasTexture` 切区域；血条/护甲条用 `TextureProgressBar`（under = frame，progress = fill，填充区偏移 9,2）。

| 区域 | 坐标 x,y | 尺寸 |
|---|---|---|
| `star_lit` | 0,0 | 9×9 |
| `star_dim` | 10,0 | 9×9 |
| `health_frame` | 0,12 | 56×8 |
| `health_fill_area` | 9,14 | 45×4 |
| `armor_frame` | 0,22 | 56×8 |
| `armor_fill_area` | 9,24 | 45×4 |
| `health_fill` | 0,32 | 45×4 |
| `armor_fill` | 0,38 | 45×4 |
| `weapon_slot` | 0,44 | 24×20 |
| `minimap_border` | 64,0 | 48×48 |
| `minimap_inner` | 68,4 | 40×40 |

布局建议（**480×270**，HUD 保持 1× 像素尺寸）：左上血条 (8,8)、护甲条 (8,18)；右上通缉星 6 颗（右对齐 x=472，间距 10px）+ 金钱 `$01250`（`lime`）；右下 48×48 小地图 (424,214)；对话框底部居中，头像 48×48 放在框内左侧 4px 边距。
（历史 240×160 布局：血条 (4,4)、护甲条 (4,13)、小地图 (188,108)。）

## 12. Godot 4 导入参数

所有 PNG 统一：

| 选项 | 值 |
|---|---|
| Importer | Texture2D |
| Compress → Mode | **Lossless** |
| Mipmaps → Generate | **关闭** |
| Process → Fix Alpha Border | 开启 |
| CanvasItem Texture Filter | **Nearest**（项目默认即可） |
| Repeat | Disabled（瓦片由 TileMapLayer 平铺） |

## 13. manifest.json 字段

| 字段 | 含义 |
|---|---|
| `id` / `type` | 资产标识 / 类型（vehicle_stack、building_stack、tileset、animated_sprite、decal、ui_atlas） |
| `path` / `file` | Godot `res://` 路径 / 相对 assets 的路径 |
| `cell_size` | 单层/单帧/单瓦片尺寸 |
| `count`（`layers`/`frames`） | 层数、帧数或瓦片数 |
| `sheet_size`、`hframes`、`vframes` | 整图尺寸与切分方式 |
| `layer_offset_y` | 堆叠层偏移（堆叠物体 -1，其余 0） |
| `default_facing` | 默认朝向（+X） |
| `pivot`、`centered` | 原点 |
| `collision` | Godot 形状类型、尺寸/半径/点集 |
| `animations` | 帧序、fps、是否循环 |
| `tiles` / `regions` | 瓦片索引表 / UI 图集区域 |
| `project_settings`、`godot_import_defaults` | 项目与导入设置 |

## 14. 目录与命名

```
assets/
├── docs/ART_STYLE_GUIDE.md        本规范
├── palettes/gta_gba_v1_1.{png,hex} 色板 v1.1（40 色，现行）
├── palettes/gta_gba_32.{png,hex}  色板 v1.0（32 色，保留兼容）
├── vehicles/<name>_stack.png       载具切片条
├── buildings/<name>_stack.png      建筑切片条
├── tiles/road_tileset.png          道路瓦片集（+ road_tileset_index.md）
├── tiles/vice_beach_tileset.png    Vice Beach 瓦片集（+ vice_beach_tileset_index.md）
├── characters/<name>_<view>.png    角色帧
├── portraits/<name>_48.png         48×48 对话头像
├── props/<name>_stack.png          道具切片条
├── vfx/<name>[_sheet].png          特效
├── ui/hud_elements.png             HUD 图集
├── fonts/PressStart2P-Regular.ttf  预览标签用像素字体（OFL）
├── previews/*.png                  验收预览（非游戏资产）
├── scripts/generate_assets.py      生成脚本（v1.0 首批）
├── scripts/generate_gta6_assets.py 生成脚本（v1.1 GTA 6 批次，复用 v1.0 工具）
└── manifest.json                   机器可读清单
```

命名：小写 + 下划线；堆叠资产以 `_stack` 结尾，序列帧以 `_sheet` 结尾。

## 15. 扩展流程（新增资产）

1. 在 `generate_assets.py`（v1.0 资产）或 `generate_gta6_assets.py`（v1.1 / GTA 6 资产，建筑可直接用 `R()/chamfer()/grow()/slab()` 按立面着色）中新写 `build_<name>()`，返回切片/帧列表（每层 `new(W,H)`，只用色板名）。
2. 载具登记到 `VEHICLES`（含碰撞盒）；其他类型在 `main()` 中照现有条目追加 manifest。
3. 运行 `python3 scripts/generate_assets.py`，再运行 `python3 scripts/generate_gta6_assets.py`：后者自动做 v1.1 色板校验、二值 Alpha 校验、前 32 色向后兼容断言、两次构建逐字节确定性比较，并刷新 GTA 6 预览图与 manifest（合并、幂等）。
4. 用预览图做目视验收（第 16 节清单）。

## 16. 验收清单

- [ ] 色板校验通过（脚本输出 `OK`，v1.1 40 色）
- [ ] 确定性检查通过（两次构建 sha256 一致）
- [ ] 无半透明像素、无抗锯齿边
- [ ] 堆叠在 0°/35°/125°/225° 下轮廓连贯，无层间错位或空洞
- [ ] 光影方向一致（西北受光，东南投影）
- [ ] 车头朝 +X、pivot 居中、碰撞盒小于视觉轮廓
- [ ] 瓦片四方连续无接缝，路缘石方向命名正确
- [ ] 图中文字为英文像素字体，无乱码
- [ ] 16×16 角色同屏可辨（帽 / 马尾 / 囚服橙），48×48 头像五官清晰、1px `ink` 外轮廓完整
- [ ] 霓虹只用 `magenta_d/magenta/pink_l`、`teal_d/teal/mint` 三阶，光晕用棋盘抖动而非半透明
- [ ] GTA 6 验收预览：`previews/gta6_characters_preview.png`、`previews/gta6_ocean_beach_preview.png`（含 480×270 整屏合景，原尺寸版 `previews/gta6_ocean_beach_scene_480x270.png`）
