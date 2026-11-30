# 02 · Godot 4 Sprite-Stacking、LDtk 工作流与俯视角车辆 / 行人实现方案

> 查证日期：2026-11-30（UTC+8）。GitHub Star 数、协议、最后推送时间均通过 GitHub REST API 在当天读取，**Star 数会变动，仅供参考**。
> 当前 Godot 最新稳定版为 **4.7.2-stable**（GitHub Releases，发布于 2026-08-19 UTC+8）。官方文档 stable 分支已是 4.7。
> 文中的 GDScript / Shader 代码标注了【示例代码】，是按 Godot 4 API 编写的参考实现：GDScript 片段已用 **Godot 4.7.2 headless `--check-only` 通过语法 / 类型检查**（§5.4 Post-Import 示例依赖插件类型和项目场景，没有单独检查），Shader 已在 4.7.2 中成功编译。但**手感参数和视觉效果还没有在实际场景中调校**，接入时需要实测。

---

## 1. Sprite-Stacking 原理速览

把一个 3D 物体**水平切片**（就像 CT 扫描或切面包），每片是一张小的 2D 像素图。渲染时从最底层开始，每层向屏幕上方偏移 1 px（或 N px），**所有层旋转同一个角度**，就形成了伪 3D 效果。这项技术因 Ojiro "Moppin" Fumoto 的 **NIUM**（2016）在独立游戏圈流行。

- 原理入门（含历史和作品）：AASpriteStacker Primer https://aasprite.com/primer/
- GameMaker 实战长文（MagicaVoxel 建模 → slice 导出 → 动画 → 深度排序 → 镜头旋转）：Sam DeLaughter https://samdelaughter.neocities.org/devlogs/sprite-stacking
- 适用性讨论（静态物体最适合，复杂逐帧动画很难做）：Connor Wolf《Sprite Stacking in Godot》https://www.connorwolf.com/post/sprite-stacking-in-godot

**对 GTA 类 Demo 的关键判断**：GTA 的镜头**不旋转**（始终北朝上），所以：
- **静态建筑 / 道具**的朝向永远不变 → 可以**预烘焙成单张贴图**，运行时零额外开销；
- 只有**车辆**（以及可选的行人）需要实时旋转 → 可以实时绘制，也可以预渲染 N 个角度缓存起来。

---

## 2. 已核实的 Godot 4 Sprite-Stacking 开源项目 / 插件 / 教程

| 名称 | 链接 | 协议 | Star（2026-11-30） | 状态 / 要点 |
| --- | --- | --- | --- | --- |
| **Shader-Stacker** | https://github.com/x3cca/Shader-Stacker ；Asset Library：https://godotengine.org/asset-library/asset/763 ；文档：https://x3c.ca/Shader-Stacker/ | **MPL-2.0** | 71 | 面向 Godot 4。`SpriteStack` 节点读取**单列**切片图（底层在最下面一行），属性有 `layers` / `pitch`（层间距）/ `yaw` / `z`；`StackCamera`（继承 Camera2D）每帧按屏幕位置和高度给 `z_index` 排序，还能把 `zoom.y < zoom.x` 压扁成等距视角；`Reset2D` 让普通 2D 节点不受镜头旋转和压扁影响。**README 注明 Godot 4 版改用 CanvasItem 绘制 API，不再是自定义 shader**。最后推送 2026-08-02 |
| **SpriteStack2D** | https://github.com/VitSoonYoung/SpriteStack2D | **MIT** | 233 | 2026-07 新项目，作者称在 Godot 4.7 测试。输入是 **2×2 正交视图图**（TOP/FRONT/SIDE/BACK），由插件自动“雕刻”出切片；**按角度缓存最终输出图，所有同参数实例共享缓存**（作者称约 1000 个旋转物体 ≈160 FPS）。思路很适合大量相同车辆 |
| stacked-sprite-plugin | https://github.com/mattwilldev/stacked-sprite-plugin | MIT | 1 | **Godot 3.x**，只适合学习原理（`StackedSprite` 节点，水平帧切片图） |
| 教程：Connor Wolf 博客 | https://www.connorwolf.com/post/sprite-stacking-in-godot | 未标注（博客文章） | — | Godot 中做 Sprite-Stack 角色的经验、限制与适用场景 |
| Sam DeLaughter 长文 | https://samdelaughter.neocities.org/devlogs/sprite-stacking | 未标注 | — | GameMaker 实现，但深度排序、镜头旋转、动画拆件的思路通用 |

> 也搜到 Patreon 上的付费视频教程（Mostly Mad Productions《Sprite Stacking in Godot 4.5》），属于付费内容，这里不推荐、不展开。

**选型结论**
- 想**快速出效果**：直接用 **Shader-Stacker**（MPL-2.0 是文件级 copyleft：修改了它的源文件需要以 MPL 公开这些文件，自己的游戏代码不受影响；商用可以）。
- 想要**最大性能且朝向固定**：自研“预渲染角度缓存”（参考 SpriteStack2D 的缓存思路，MIT）。
- 推荐路线：**自研轻量 `StackSprite` 节点（_draw 实现）+ 车辆角度缓存**，Shader-Stacker 作为参考实现和备选方案。

---

## 3. 渲染方案横向对比

| 方案 | 实现 | 绘制开销 | 旋转 | 优点 | 缺点 | 适用 |
| --- | --- | --- | --- | --- | --- | --- |
| **A. 多个 `Sprite2D` 子节点** | 每层一个 Sprite2D，`position.y = -i*spacing`，统一设置 `rotation` | N 层 = N 个 CanvasItem；同纹理时可合批（4.4+） | 每帧更新 N 个节点 | 最直观，编辑器里可见 | 节点数爆炸（20 层 × 200 物体 = 4000 节点），内存和 SceneTree 开销大 | 原型、少量物体 |
| **B. `CanvasItem._draw()`** | 一个节点里循环 `draw_set_transform()` + `draw_texture_rect_region()` | 1 个 CanvasItem、N 条绘制命令，同纹理可合批 | 角度变化时 `queue_redraw()` | 节点少，Shader-Stacker 的 Godot 4 版就用这种方式 | 每次重绘都要重建命令列表；GDScript 循环有成本 | **主力方案**（车辆、动态物体） |
| **C. 自定义 CanvasItem Shader** | 一个四边形，片元着色器从顶层往下逐层采样，找到第一个不透明像素 | 1 次绘制；GPU 每像素循环 N 次 | 改 uniform 即可 | CPU 零开销，适合大量实例；可以和 instance uniform 配合（4.4+ 支持 CanvasItem 实例 uniform，且不破坏合批） | 片元开销 = 像素数 × 层数；像素对齐、描边、阴影都要自己写；调试难 | 大量同类物体、追求 CPU 性能 |
| **D. `MultiMeshInstance2D`** | 每“层×物体”是一个实例，用 per-instance transform + custom data 指定层索引 | 1 次绘制完成成千上万个实例 | 更新实例 transform 缓冲 | 极致合批，适合大量相同静态道具（路灯、树、停着的车） | 排序只能按实例顺序，**不能和其他节点 Y-Sort 交错**；需要配合 shader 取层 | 背景层大批量道具 |
| **E. 2.5D 混合（预烘焙 + 实时）** | 静态建筑离线或启动时烘焙成单张贴图（或 N 个角度）；车辆实时绘制或使用角度缓存 | 静态物体 = 1 个 Sprite2D | 车辆：按最近角度取帧（例如 64 个方向） | **镜头不旋转时性价比最高**；可以和 TileMapLayer、Y-Sort 自然结合 | 烘焙管线需要工具化；角度量化会有轻微跳变 | **推荐的 Demo 主路线** |
| F. 真 3D（Camera3D 正交 + 体素网格） | MagicaVoxel 导出网格，用 3D 渲染 | GPU 3D 管线 | 任意 | 排序和光照全自动 | 失去 2D 工作流（LDtk / TileMap），像素风要额外做后处理 | 不推荐用于本 Demo |

参考文档（均为 Godot 官方，已核实 200）：
- CanvasItem（`_draw`、`draw_set_transform`、Y-Sort 等）：https://docs.godotengine.org/en/stable/classes/class_canvasitem.html
- CanvasItem Shader 参考：https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html
- MultiMeshInstance2D：https://docs.godotengine.org/en/stable/classes/class_multimeshinstance2d.html
- 官方 demo（MIT）`2d/custom_drawing`、`2d/sprite_shaders`、`2d/instancing`：https://github.com/godotengine/godot-demo-projects

### 3.1 【示例代码】方案 B：`_draw()` 版 StackSprite

```gdscript
@tool
class_name StackSprite
extends Node2D
## 水平排列的切片条：第 0 帧 = 最底层。MagicaVoxel 导出 slice 后需要确认顺序（可能需要反转）。
@export var sheet: Texture2D:
	set(v): sheet = v; queue_redraw()
@export var layer_count := 16:
	set(v): layer_count = max(1, v); queue_redraw()
@export var layer_spacing := 1.0:          # 每层向屏幕上方偏移的像素
	set(v): layer_spacing = v; queue_redraw()
@export var angle := 0.0:                  # 物体朝向（弧度），由车辆逻辑写入
	set(v):
		if not is_equal_approx(v, angle):
			angle = v; queue_redraw()
@export var draw_shadow := true

func _process(_dt: float) -> void:
	# 关键：父节点（车身）会旋转，但层偏移必须始终朝“屏幕上方”，
	# 所以每帧把自身全局旋转清零，朝向只通过 angle 传入
	global_rotation = 0.0

func _draw() -> void:
	if sheet == null:
		return
	var w := float(sheet.get_width()) / layer_count
	var h := float(sheet.get_height())
	var dst := Rect2(-w * 0.5, -h * 0.5, w, h)
	if draw_shadow:   # 用底层切片压暗、向右下偏移，充当投影
		draw_set_transform(Vector2(2, 2), angle, Vector2.ONE)
		draw_texture_rect_region(sheet, dst, Rect2(0, 0, w, h), Color(0, 0, 0, 0.35))
	for i in layer_count:
		draw_set_transform(Vector2(0, -i * layer_spacing), angle, Vector2.ONE)
		draw_texture_rect_region(sheet, dst, Rect2(i * w, 0, w, h))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
```

用法：`CharacterBody2D(车) → StackSprite`，每帧执行 `$StackSprite.angle = rotation`。项目设置里把 **Rendering → Textures → Canvas Textures → Default Texture Filter 设为 Nearest**（Shader-Stacker 文档也特别强调了这一点）。

### 3.2 【示例代码】方案 C：单四边形 Shader 版（挂在 ColorRect / Sprite2D 上）

```glsl
shader_type canvas_item;
uniform sampler2D slices : filter_nearest;   // 水平切片条，宽 = slice_size.x * layer_count
uniform int layer_count = 16;
uniform vec2 slice_size = vec2(32.0, 32.0);
uniform vec2 canvas_size = vec2(48.0, 64.0); // 挂载节点的像素尺寸（需大于切片，留出层高）
instance uniform float angle = 0.0;           // 4.4+：每个实例独立的值，不破坏合批
uniform float layer_spacing = 1.0;

void fragment() {
	vec2 px = floor(UV * canvas_size) + 0.5;  // 像素中心，保证像素对齐
	vec2 base = vec2(canvas_size.x * 0.5, canvas_size.y - slice_size.y * 0.5);
	vec4 col = vec4(0.0);
	float c = cos(-angle);
	float s = sin(-angle);
	for (int i = layer_count - 1; i >= 0; i--) {          // 从顶层往下找第一个不透明像素
		vec2 p = px - base + vec2(0.0, float(i) * layer_spacing);
		vec2 local = vec2(c * p.x - s * p.y, s * p.x + c * p.y) + slice_size * 0.5;
		if (all(greaterThanEqual(local, vec2(0.0))) && all(lessThan(local, slice_size))) {
			vec2 uv = vec2((float(i) * slice_size.x + local.x) / (slice_size.x * float(layer_count)),
			               local.y / slice_size.y);
			vec4 t = texture(slices, uv);
			if (t.a > 0.5) { col = t; break; }
		}
	}
	COLOR = col;
}
```

### 3.3 Y-Sort 遮挡排序
- Godot 4：在父节点上开启 `CanvasItem.y_sort_enabled`，子节点按 `global_position.y` 排序；**StackSprite 的原点要放在“底层切片中心 / 接地点”**，否则排序会错位。
- `TileMapLayer` 也支持 `y_sort_enabled` 和 `y_sort_origin`，可以把“建筑瓦片”与车辆、行人放进同一个 Y-Sort 父节点。
- **大型建筑的坑**：一栋占地很深的楼只有一个排序点，车开到楼的“侧后方”时会排序错误。解决：① 把建筑按行（每 1–2 瓦片深）拆成多个 Stack 分段；② 或者高楼的上半部分放到更高的 `z_index` 层（“屋顶层”永远盖住车辆），类似 GTA 2 车辆从高楼下方经过的效果。
- Shader-Stacker 的 `StackCamera` 用“屏幕位置 + 高度 z”计算 `z_index`，可以参考它处理车辆上桥 / 立交（z 高度）的情况。

### 3.4 旋转与垂直层偏移
- 层偏移方向永远是屏幕 `-Y`，**不能**跟随物体旋转（见 §3.1 的 `global_rotation = 0`）。
- `layer_spacing` 取 1 px 最“像素”；取 1.5–2 px 会让物体显得更高（Shader-Stacker 的 `pitch` 就是这个参数）。
- 车辆转向时会出现像素抖动（旋转走样），这是 Sprite-Stack 的固有现象（AASpriteStacker Primer 提到“旋转走样被视为风格的一部分”）。缓解办法：**按 64 或 128 个离散角度预渲染缓存**，并对位置做像素对齐（`position.round()`）。

### 3.5 投影 / 阴影
- **最廉价**：底层切片染黑、加半透明、向固定方向（例如右下 2 px）偏移（见 §3.1）。
- **建筑投影**：烘焙阶段用切片高度生成“拉长阴影”贴图，作为单独的 Sprite 放在地面层，`z_index` 低于车辆。
- 动态阴影（Light2D + LightOccluder2D）在俯视角城市里成本高、效果一般，MVP 不建议。

### 3.6 光照（白天 / 霓虹夜景）
- 夜景：`CanvasModulate`（整体压暗偏蓝）+ `PointLight2D`（路灯、霓虹、车头灯，用纹理灯光）。文档：https://docs.godotengine.org/en/stable/tutorials/2d/2d_lights_and_shadows.html
- 法线贴图：SpriteStack 导出的 spritesheet“同时包含颜色贴图和法线贴图”（spritestack.io 官网 FAQ）；LDtk 导入插件也支持把图集导入为 `CanvasTexture`，从而使用法线贴图（插件 README）。
- 霓虹发光：使用 HDR 2D 与 Glow（官方 demo `2d/glow`），或者在调色板里用高亮色直接“画”出光晕（更省性能，复古味也更足）。

---

## 4. 性能优化

| 技巧 | 说明 |
| --- | --- |
| **纹理图集** | 所有切片条合并到 1–2 张图集。Godot 4.4 起 **Forward+ / Mobile 渲染器也支持 2D 合批**（以前只有 Compatibility 支持），“共享同一纹理的重复精灵”能大幅减少 Draw Call（Godot 4.4 发布说明：https://godotengine.org/releases/4.4/ ） |
| **同材质** | 合批要求材质和 shader 一致；需要逐实例差异时用 `instance uniform`（4.4+，不破坏合批），不要为每辆车复制材质 |
| **静 / 动分离** | 静态建筑在启动或导入时**烘焙成单张贴图**（`SubViewport` 渲染一次后 `get_texture().get_image()` 保存），运行时就是普通 Sprite2D；只有车辆实时绘制 |
| **角度缓存** | 车辆预渲染 64 个角度存成 SpriteSheet，运行时 `frame = round(angle / TAU * 64) % 64`；同型号车辆共享（SpriteStack2D 的做法） |
| **剔除** | Godot 会自动剔除视口外的 CanvasItem；AI 和物理用 `VisibleOnScreenEnabler2D` / `VisibleOnScreenNotifier2D` 在屏幕外降频或暂停（https://docs.godotengine.org/en/stable/classes/class_visibleonscreenenabler2d.html ） |
| **实体池** | 交通车辆和行人用对象池，在镜头外的环形区域生成、超出半径就回收（GTA 惯例） |
| **TileMapLayer** | `rendering_quadrant_size`（默认 16）控制渲染分块；Godot 4.5 起 TileMapLayer 物理会**把相邻格子的碰撞形状合并成更大的形状**（4.5 发布说明），大幅减少物理体数量 |
| **控制层数** | 车辆 8–16 层、建筑 16–48 层通常就够；层数直接线性影响绘制命令数或片元循环次数 |
| **监控** | Debugger → Monitors 查看 `Draw Calls 2D`；官方 GPU 优化文档：https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html |

---

## 5. LDtk → Godot 4 地图工作流

### 5.1 工具与插件（已核实）

| 名称 | 链接 | 协议 | 版本 / 兼容性 | 备注 |
| --- | --- | --- | --- | --- |
| **LDtk 编辑器** | https://ldtk.io/ ；源码 https://github.com/deepnight/ldtk | **MIT** | 最新 Release **v1.5.3**（2024-01-15） | 5k+ Star，最后推送 2026-11-24 |
| **godot-ldtk-importer**（主流 GDScript 插件） | https://github.com/heygleeson/godot-ldtk-importer ；Asset Library https://godotengine.org/asset-library/asset/2181 ；itch https://gleeson.itch.io/ldtk-importer | 代码 **MIT**（itch 页上示例素材为 CC-BY 4.0） | 最新 Release **2.0.1**（2024-09-19），面向 **Godot 4.3 + LDtk 1.5.3** | 267 Star，main 分支有 2025-02 之后的修复（详见坑点） |
| GKaszewski/godot-ldtk-importer（C#） | https://github.com/GKaszewski/godot-ldtk-importer | WTFPL | 面向 Godot 4.5+ C# | 0 Star，个人项目，只在走 C# 路线时参考 |

### 5.2 godot-ldtk-importer 关键能力（README / Release Notes）
- `.ldtk` 直接作为场景导入（World → Level → Layer）；支持外部关卡文件、按 worldDepth 分组。
- 从 Tiles / IntGrid / AutoLayer 生成 **TileMapLayer**（1.3 起适配 Godot 4.3：“TileMap 已转换为 TileMapLayer”）。
- 由 LDtk Tileset 生成 TileSet 图集，**在 Godot 里对 TileSet 做的修改（物理层、渲染层等）会在重新导入后保留**；TileSet 文件名为 `tileset_{grid_size}px.res`。
- 支持瓦片翻转（2.0 使用 Godot 4.3 新的翻转方式，不再生成 alternative tile）、Tile Custom Data、重叠瓦片（会生成子 TileMapLayer）。
- Entity 层生成 `LDTKEntity` 占位节点，字段会解析成 Godot 类型；**Point 字段解析为 `Vector2i`**。
- 4 个 Post-Import 钩子：Tileset → Entity → Level → World，用来把占位实体替换成真正的场景。
- 导入选项：`Pack_Levels`（默认开）、`Integer_Grid_Tilesets`（默认关）、`Resolve_EntityRefs`（默认关，**作者标注为实验性**）等。

### 5.3 【设计建议】LDtk 图层规划（GTA 城市）

| LDtk 图层 | 类型 | 值 / 字段 | Godot 中的用途 |
| --- | --- | --- | --- |
| `Ground` | **IntGrid** + Auto-Layer 规则 | 1=道路 2=人行道 3=建筑实心 4=水 5=草地 / 公园 6=斑马线 7=小巷 | ① 用 Auto-Layer 规则自动铺路面瓦片；② 3 / 4 生成碰撞；③ 2 / 6 生成行人导航区；④ 1 / 7 生成车辆可行驶区 |
| `RoadMarkings` | Tiles | — | 车道线、停车位等装饰 |
| `Buildings` | Entities | `BuildingStack(stack_id, height, footprint)` | 实例化成预烘焙的 Sprite-Stack 建筑，统一 Y-Sort |
| `Traffic` | Entities | `LaneNode(next: EntityRef[], speed_limit:int, lane_dir)`、`TrafficLight(group:int, phase_offset:float)` | 构建交通路点图和红绿灯 |
| `Spawns` | Entities | `CarSpawn(pool: Enum, heading: Float, chance)`、`PedSpawn(pool, radius)` | 刷车 / 刷人点 |
| `Gameplay` | Entities | `MissionTrigger(mission_id)`、`SavePoint`、`PayNSpray`、`PoliceBribe`、`Pickup(type)`、`ZoneLock(zone_id)` | 任务和功能点 |

LDtk 官方文档：IntGrid https://ldtk.io/docs/general/intgrid-layers/ ，Auto-Layer https://ldtk.io/docs/general/auto-layers/ ，图层 https://ldtk.io/docs/general/editor-components/layers/ ，实体 https://ldtk.io/docs/general/editor-components/entities/

### 5.4 【示例代码】Entity Post-Import：占位实体 → 真实场景

```gdscript
@tool
# 在 .ldtk 的导入面板 → Post Import → Entity Post Import 指定此脚本
const SCENES := {
	"CarSpawn": preload("res://world/spawns/car_spawn.tscn"),
	"PayNSpray": preload("res://world/poi/pay_n_spray.tscn"),
	"MissionTrigger": preload("res://world/poi/mission_trigger.tscn"),
}

func post_import(entity_layer: LDTKEntityLayer) -> LDTKEntityLayer:
	for e in entity_layer.entities:          # 每个元素是包含 identifier / position / fields 等键的字典，需对照插件实际结构确认
		var scene: PackedScene = SCENES.get(e.identifier)
		if scene == null:
			continue
		var n := scene.instantiate()
		n.position = e.position
		if "fields" in e:
			for k in e.fields:
				if k in n:
					n.set(k, e.fields[k])
		entity_layer.add_child(n)
		n.owner = entity_layer.owner if entity_layer.owner else entity_layer
	return entity_layer
```
> 插件仓库自带示例 Post-Import 脚本，接入时先以它的数据结构为准（字典键名可能和上面不同）。

### 5.5 碰撞与导航的两种做法
1. **TileSet 物理层**：在生成的 `tileset_16px.res` 里给“建筑 / 水”瓦片画碰撞多边形（插件会保留这些修改）。配合 Godot 4.5+ 的碰撞块合并，性能很好。
2. **Level Post-Import 生成**：读取 IntGrid 数据，生成 `StaticBody2D` 矩形合并碰撞 + `NavigationRegion2D` 多边形（适合 IntGrid 不挂 tileset 的情况；或者打开 `Integer_Grid_Tilesets` 让插件为 IntGrid 生成 TileMapLayer）。

---

## 6. 俯视角 2D 车辆物理

### 6.1 CharacterBody2D vs RigidBody2D

| 维度 | CharacterBody2D（运动学） | RigidBody2D（刚体） |
| --- | --- | --- |
| 控制感 | 完全可控，参数直观，街机手感好调 | 受物理引擎影响，需要调质量、阻尼、力 |
| 漂移 | 用“速度向车头方向插值 + 牵引力”模拟（KidsCanCode 做法） | 每帧计算侧向速度并施加反向冲量（侧向摩擦模型） |
| 碰撞反应 | `move_and_slide` 贴墙滑动；撞车反弹要自己写 | 车与车碰撞、推挤、旋转都是自动的（GTA 式碰撞更像） |
| 交通 AI | 简单、确定性强 | AI 车容易被撞飞、卡住 |
| 推荐 | **玩家车 MVP 首选**；交通车也可以用 | 想要真实碰撞（警车撞击、PIT）时再升级 |

### 6.2 参考实现（已核实）

| 名称 | 链接 | 协议 | 说明 |
| --- | --- | --- | --- |
| **KidsCanCode · Godot 4 Recipes: Car steering** | https://kidscancode.org/godot_recipes/4.x/2d/car_steering/ | 页面未标注协议（作为学习参考，建议自行重写） | CharacterBody2D 方案，分 5 步：自行车模型转向（前后轮位置）→ 加速 → 摩擦 / 空气阻力 → 倒车 / 刹车 → **漂移**。示例参数：`slip_speed = 400`（超过这个速度牵引力降低）、`traction_fast = 2.5`、`traction_slow = 10`、`braking = -450`、`max_speed_reverse = 250`；示例美术用的是 Kenney Racing Pack |
| **Top-Down Racing Creator Kit for Godot 4**（Gurisitos Games） | https://gurisitosgames.itch.io/top-down-racing-creator-kit | 代码 **MIT**；素材使用 kit 自有协议（itch 页原文 “assets under the kit license”） | 免费开源，Godot 4.7，**RigidBody2D 轮胎模型**，带漂移、AI 对手、小地图。注意页面声明 **AI Assisted（代码、图像、音效）** |
| open-theft-auto | https://github.com/mehulkapadia5/open-theft-auto | MIT | 17 Star，Godot 4.6 纯 GDScript 的 GTA 风格沙盒（程序化城市、驾驶、通缉 / 警察系统、昼夜），可以参考其通缉系统结构（3D/2D 实现细节需自行评估） |
| defy | https://github.com/openfw-game/defy | MIT | 20 Star，GTA 风格开放世界，早期阶段 |

### 6.3 【示例代码】CharacterBody2D 街机车（基于 KidsCanCode 思路扩展手刹）

```gdscript
extends CharacterBody2D
@export var wheel_base := 28.0           # 像素：与车辆精灵尺寸匹配
@export var steering_angle := 18.0       # 度
@export var engine_power := 600.0
@export var braking := -450.0
@export var max_speed_reverse := 200.0
@export var friction := -0.9
@export var drag := -0.0015
@export var slip_speed := 300.0
@export var traction_fast := 2.5
@export var traction_slow := 10.0
@export var handbrake_traction := 0.6    # 手刹时的牵引力：越小越滑
@export var handbrake_steer_mult := 1.6

var acceleration := Vector2.ZERO
var steer_direction := 0.0

func _physics_process(delta: float) -> void:
	acceleration = Vector2.ZERO
	var handbrake := Input.is_action_pressed("handbrake")
	var turn := Input.get_axis("steer_left", "steer_right")
	steer_direction = turn * deg_to_rad(steering_angle) * (handbrake_steer_mult if handbrake else 1.0)
	if Input.is_action_pressed("accelerate"):
		acceleration = transform.x * engine_power
	if Input.is_action_pressed("brake"):
		acceleration = transform.x * braking
	# 摩擦 + 空气阻力
	if velocity.length() < 5.0 and acceleration == Vector2.ZERO:
		velocity = Vector2.ZERO
	acceleration += velocity * friction + velocity * velocity.length() * drag
	_calculate_steering(delta, handbrake)
	velocity += acceleration * delta
	move_and_slide()

func _calculate_steering(delta: float, handbrake: bool) -> void:
	var rear := position - transform.x * wheel_base * 0.5
	var front := position + transform.x * wheel_base * 0.5
	rear += velocity * delta
	front += velocity.rotated(steer_direction) * delta
	var new_heading := rear.direction_to(front)
	var traction := traction_fast if velocity.length() > slip_speed else traction_slow
	if handbrake:
		traction = handbrake_traction
	var d := new_heading.dot(velocity.normalized())
	if d > 0.0:
		velocity = velocity.lerp(new_heading * velocity.length(), clampf(traction * delta, 0.0, 1.0))
	elif d < 0.0:
		velocity = -new_heading * min(velocity.length(), max_speed_reverse)
	rotation = new_heading.angle()
```

### 6.4 【示例代码】RigidBody2D 侧向摩擦模型（核心片段）

```gdscript
extends RigidBody2D
@export var engine_force := 900.0
@export var turn_torque := 9000.0
@export var lateral_grip := 0.85        # 0~1：每个物理帧消除的侧向速度比例
@export var handbrake_grip := 0.15

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var fwd := state.transform.x
	var right := state.transform.y
	var v := state.linear_velocity
	var lateral := right * v.dot(right)
	var grip := handbrake_grip if Input.is_action_pressed("handbrake") else lateral_grip
	state.apply_central_impulse(-lateral * grip * mass)          # 侧向摩擦 → 漂移程度
	var throttle := Input.get_axis("brake", "accelerate")
	state.apply_central_force(fwd * throttle * engine_force)
	var speed_factor := clampf(v.length() / 200.0, 0.0, 1.0)      # 有速度才能转向
	var steer := Input.get_axis("steer_left", "steer_right")
	state.apply_torque(steer * turn_torque * speed_factor * signf(v.dot(fwd)))
```
建议把 `linear_damp`、`angular_damp` 设为 1–3，用来模拟滚动阻力，防止原地陀螺。

### 6.5 【示例代码】GTA 式动态镜头（速度缩放 + 前瞻）

```gdscript
extends Camera2D
@export var target: Node2D
@export var zoom_on_foot := 1.0
@export var zoom_car_slow := 0.85
@export var zoom_car_fast := 0.55        # Godot：zoom 越小，看到的范围越大
@export var max_speed := 600.0
@export var look_ahead_time := 0.35
@export var max_look_ahead := 140.0
@export var smooth := 4.0
var in_vehicle := false

func _physics_process(delta: float) -> void:
	if target == null: return
	var vel := Vector2.ZERO
	if target is CharacterBody2D: vel = target.velocity
	elif target is RigidBody2D: vel = target.linear_velocity
	var t := smoothstep(0.0, max_speed, vel.length())
	var z := lerpf(zoom_car_slow, zoom_car_fast, t) if in_vehicle else zoom_on_foot
	var k := 1.0 - exp(-smooth * delta)
	zoom = zoom.lerp(Vector2(z, z), k)
	var ahead := (vel * look_ahead_time).limit_length(max_look_ahead) if in_vehicle else Vector2.ZERO
	global_position = global_position.lerp(target.global_position + ahead, k)
```
Camera2D 文档：https://docs.godotengine.org/en/stable/classes/class_camera2d.html

---

## 7. 行人与交通 AI

### 7.1 交通车辆（路点图）
- **数据**：在 LDtk `Traffic` 层放 `LaneNode`，用 `next: EntityRef[]` 连成**有向车道图**；交叉口节点挂上所属 `TrafficLight.group`。
  > 插件的 EntityRef 解析是实验性功能（`Resolve_EntityRefs` 默认关），作者建议大项目**自己用 Autoload 存 iid → 节点的字典来解析引用**。
- **行为**：沿路点做 Pure Pursuit 转向；前方用 `RayCast2D` / `ShapeCast2D` 检测车辆或行人，按距离减速（简化版 IDM 跟车模型）；到停止线时查询红绿灯状态，红灯停、绿灯走；无灯路口按“先到先行 + 右侧优先”的预约表处理。
- **生成 / 回收**：只在镜头外 1–1.5 屏距离的环形区域里的车道节点生成，超过 2 屏就回收进对象池。
- **被玩家干扰**：被撞后进入“愤怒 / 逃逸 / 弃车”状态；被抢车时司机被拽出车外变成行人。
- 参考：Godot 论坛《Resources: Building a Traffic System》https://forum.godotengine.org/t/resources-building-a-traffic-system/135695 ；TheDuckCow/godot-road-generator（MIT，1.2k+ Star，**3D** 道路和车道跟随交通插件，可以借鉴车道图设计）https://github.com/TheDuckCow/godot-road-generator
  > 调研结论：**没有找到成熟的 Godot 4 2D 俯视角交通系统开源库**，需要自研（工作量中等，路点图 + 状态机即可满足 Demo）。

### 7.2 行人
- **状态机**：Wander（沿人行道路点 / 随机目标）→ Idle → **Flee**（听到枪声、看到爆炸或被车擦到时，朝远离威胁的方向逃跑）→ Cower / Dead。
- **导航**：
  - 少量行人（< 50）：`NavigationAgent2D` + 由 IntGrid（人行道 / 斑马线）生成的 `NavigationRegion2D`，开启 avoidance。文档：https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationagents.html
  - 大量行人：用路点图或 `AStarGrid2D`（网格寻路，官方 demo `2d/navigation_astar`）+ 简单分离力，比每个人一个 Agent 便宜得多。文档：https://docs.godotengine.org/en/stable/classes/class_astargrid2d.html
  - 底层 API：`NavigationServer2D`（可以直接用 RID 批量查询路径，绕开节点开销）：https://docs.godotengine.org/en/stable/classes/class_navigationserver2d.html
  - 官方 demo（MIT）：`2d/navigation`、`2d/navigation_astar`、`2d/navigation_mesh_chunks`（https://github.com/godotengine/godot-demo-projects ）
- **TileMapLayer 自带导航**：TileSet 可以设置 navigation layer，`TileMapLayer.navigation_enabled` 默认开启，可以直接用人行道瓦片的导航多边形。

### 7.3 警察 AI（对应 01 文档 §6.4）
- 警车：目标点 = 玩家位置 + 玩家速度 × 预测时间；接近后尝试侧面撞击；2★ 开始射击。
- 路障：3★ 时在玩家行驶方向前方 N 个路口的路段生成。
- 视线：`RayCast2D` 检查警察到玩家之间是否被建筑碰撞层遮挡 → 决定是否“被看见”（驱动 HUD 星星闪烁和消星计时）。

---

## 8. 关键坑点清单（务必阅读）

1. **TileMap 已弃用**：Godot 4.3 起使用 `TileMapLayer`（一个节点只有一层；TileMap 节点已标注为 deprecated）。TileMapLayer 序列化坐标限制在 **16 位有符号整数（-32768 ~ 32767）**，超大城市要分块。来源：https://docs.godotengine.org/en/stable/classes/class_tilemaplayer.html
2. **LDtk 插件版本滞后**：godot-ldtk-importer 最新 Release 2.0.1 是 2024-09 发布的（目标 Godot 4.3）。仓库里有未关闭的 issue：
   - #65 “Godot 4.7.1 下导入失败”：原因是 LDtk 开启“关卡存为单独文件”时 `layerInstances` 为 null，**main 分支已由 PR #46（2025-02）修复，但还没发 Release** → 建议**直接用 main 分支代码**，或者关闭外部关卡文件。
   - #63 Godot 4.6 下 `inference_on_variant` 警告被当成错误：只要插件放在 `res://addons/` 下（默认 `exclude_addons = true`）一般不会触发；修复 PR #68 尚未合并。→ **务必安装在 `res://addons/ldtk-importer/`**。
   - EntityRefs 解析是实验性功能，建议自研引用表。
   - 作者提示：重新导入后 TileSet / 场景有时不会强制刷新，需要 Reload Project。
3. **LDtk 版本**：插件目标版本常量 `LDTK_LATEST_VERSION = "1.5.3"`，LDtk 最新 Release 也是 1.5.3 —— 团队统一使用 **LDtk 1.5.3**。
4. **Sprite-Stack 性能瓶颈**：成本 ≈ 物体数 × 层数。屏幕上 200 个 32 层物体 = 6400 条绘制命令或 6400 个节点。**静态物体必须烘焙**，车辆用角度缓存；所有切片放同一图集，保证 4.4+ 2D 合批生效。
5. **旋转继承**：Stack 的视觉节点不能继承车身旋转（层偏移会转歪）。
6. **Y-Sort 原点**：原点必须放在接地点；大建筑要拆成多段或分出屋顶层。
7. **像素抖动**：Camera2D 和精灵都要像素对齐（项目设置 `rendering/2d/snap/snap_2d_transforms_to_pixel` 等），纹理过滤用 Nearest。
8. **MPL-2.0**（Shader-Stacker）：可以商用，但如果修改了它的源文件，需要公开修改后的这些文件。
9. **素材协议**：itch.io 上很多“免费”Sprite-Stack 素材**要求署名或禁止二次分发**（详见 03 文档）。
