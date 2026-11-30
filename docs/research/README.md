# GTA-like Demo 首批调研总览

> 项目定位：参考 GBA 版 **Grand Theft Auto Advance** 及经典俯视角 GTA 1/2 的玩法结构，使用 **Sprite-Stacking（伪 3D 像素层叠）+ Godot 4 + LDtk** 制作一个可玩 Demo。
> 调研日期：2026-11-30（UTC+8）。所有外部链接均已通过 WebSearch / WebFetch / curl 实际验证（HTTP 200），协议信息摘自原始页面；GitHub Star 数为当日 API 读数，会随时间变化。
> 版权声明：原作名称、地图、角色、音乐、美术均为 Rockstar Games 所有。本 Demo 只借鉴**玩法结构**，所有内容需要原创或使用合规的开源素材。

---

## 1. 文档导航

| 文档 | 内容 | 体量 |
| --- | --- | --- |
| [01-gta-advance-gameplay.md](./01-gta-advance-gameplay.md) | GTA Advance / GTA 1 / GTA 2 玩法拆解：循环、操控、镜头、城市、HUD、通缉 | 约 2.1 万字节 |
| [02-godot4-sprite-stacking-tech.md](./02-godot4-sprite-stacking-tech.md) | Godot 4 Sprite-Stack 插件和渲染方案对比、性能、LDtk 工作流、车辆物理、AI、坑点 | 约 3.2 万字节，含已过语法检查的示例代码 |
| [03-art-audio-assets.md](./03-art-audio-assets.md) | 风格参考、制作管线、Lospec 调色板、Kenney / OGA / Freesound / itch 素材与协议 | 约 1.6 万字节 |

### 1.1 按角色的重点阅读章节

| 角色 | 必读 | 选读 |
| --- | --- | --- |
| **策划** | 01 §1 核心循环与任务循环；01 §2 操控手感；01 §6 通缉系统（含 §6.4 数据模型）；01 §5 HUD | 01 §3 镜头；01 §4 城市结构；02 §7 AI 行为 |
| **美术** | 03 §1 风格参考与 §1.3 美术规格；03 §2 Sprite-Stack 管线与约定；03 §3 调色板 | 02 §3.3–3.6 Y-Sort、阴影、光照对美术的约束；01 §5.3 HUD 布局；03 §4 素材来源 |
| **Godot 开发** | 02 §2 插件选型；02 §3 渲染方案对比与示例；02 §4 性能；02 §6 车辆物理与镜头；02 §8 坑点清单 | 02 §7 行人 / 交通 AI；01 §3.2 镜头参数；01 §6.4 通缉数据模型 |
| **LDtk 关卡** | 02 §5 LDtk → Godot 工作流（§5.3 图层规划、§5.5 碰撞与导航）；01 §4 城市结构与 §4.3 街区样板 | 02 §8 第 2–3 条（插件兼容性）；03 §4.1 Kenney Roguelike Modern City 瓦片 |

---

## 2. 核心结论速览

1. **玩法**：原作循环为“接任务 → 驾驶导航 → 执行 → 通缉逃脱 → 奖励 / 存档”。GTA Advance 的特色：6 星通缉**按解锁岛屿限制上限**（4/5/6 星）、完成任务清空通缉、Pay 'n' Spray $1,000 消星、Busted 时没收武器并扣 $1,000、HUD 上车后把时间换成车速、文字 + 头像式剧情。
2. **镜头**：GTA 1/2 镜头随车速升高；GBA 版因“拉得不够远”被 GameSpot 批评 → Demo 要做**更激进的速度缩放 + 行驶方向前瞻**，镜头不旋转。
3. **渲染**：镜头不旋转 → **静态建筑烘焙成单图，只有车辆实时 Stack（或用 64 方向缓存）** 是性价比最高的路线。可参考插件：Shader-Stacker（MPL-2.0，Godot 4）、SpriteStack2D（MIT，带角度缓存）。
4. **地图**：LDtk 1.5.3 + heygleeson/godot-ldtk-importer（MIT，生成 TileMapLayer）；IntGrid 描述道路、人行道、建筑、水，Entity 描述刷车点、车道节点、红绿灯、任务点、喷漆店。
5. **物理**：玩家车用 CharacterBody2D 街机模型（KidsCanCode 的牵引力 / 漂移思路 + 手刹降低牵引力）；需要真实碰撞时再考虑 RigidBody2D 侧向摩擦模型（参考 Gurisitos 的 MIT 开源赛车 Kit）。
6. **AI**：没有找到成熟的 Godot 4 2D 交通开源库 → 自研“车道路点图 + 红绿灯状态机 + 前向射线跟车”；行人少时用 NavigationAgent2D，多时用路点图或 AStarGrid2D。
7. **素材**：Kenney（全部 CC0）可以覆盖道路瓦片、车辆、UI、撞击和 UI 音效；OGA CC0 补齐引擎循环、警笛、枪声；调色板推荐 Endesga 32（白天）+ Cyberpunk/Neon City（夜景，CC0）。

---

## 3. 最小可玩 Demo（MVP）核心要素建议

### 3.1 范围（建议 4–6 周的垂直切片）

| 模块 | MVP 必做 | 暂缓（V2） |
| --- | --- | --- |
| 城市 | 1 个区（约 4×4 个街区，LDtk 单 Level），主干道 + 次干道 + 小巷，2 个红绿灯路口；1 个喷漆店、1 个安全屋、1 个任务联系人 | 多区解锁、桥梁、水域载具 |
| 渲染 | 自研 StackSprite（车辆实时绘制）+ 建筑启动时烘焙；Y-Sort；底层切片阴影；白天 / 夜景两种 CanvasModulate 预设 | 法线贴图光照、动态阴影、天气 |
| 玩家 | 步行（绝对方向 + 鼠标瞄准、冲刺、Strafe）、上下车（含高速跳车）、驾驶（加速、刹车倒车、手刹漂移） | 炮塔、车炸弹 |
| 战斗 | 拳头 / 手枪 / 冲锋枪，血量 / 护甲，Wasted 重生 | 更多武器、爆炸物 |
| 镜头 | 速度缩放 + 前瞻 + 上下车过渡 + 撞击抖动 | 电影化任务镜头 |
| 交通 / 行人 | 车道图交通（10–20 辆，环形生成回收），行人漫游 + 受惊逃跑（20–40 人），可抢车 | 交通事故连锁、帮派 |
| 通缉 | 热度→星级（1–3★ 可玩，4★+ 预留数据）；警察步行 / 警车追击 / 3★ 路障；被看见指示；喷漆店消星、贿赂星 -1★、完成任务清零；Busted 惩罚 | SWAT / FBI / 军队 |
| 任务 | 3 个任务：送车（限时）、撞毁目标车、甩掉 2★ 通缉回到安全屋 | 剧情链、支线任务 |
| HUD | 圆形雷达（北朝上 + 边缘任务箭头）、通缉星（常驻）、血 / 甲、武器 / 弹药、金钱、车内车速、传呼机文字条 | 全屏地图 |
| 存档 | 安全屋蓝圈存档（金钱、任务进度） | 多存档位 |
| 音频 | 引擎循环（随速度变调）、碰撞、枪声、警笛、UI、任务结算乐句（全部 CC0） | 车载电台 |

### 3.2 技术基线
- **Godot 4.7.x**（当前稳定版 4.7.2），GDScript；渲染器选 Forward+ 或 Compatibility 都可以（4.4 起 2D 合批在所有渲染器可用）。
- 内部分辨率 480×270，`stretch mode = viewport`、整数缩放，纹理过滤 Nearest。
- **LDtk 1.5.3** + godot-ldtk-importer（**使用 main 分支代码，安装到 `res://addons/ldtk-importer/`**）。
- 地面 16 px 网格；车辆 Stack 16×32×10 层；建筑 Stack 16–48 层。
- 调色板：Endesga 32 + Neon City 霓虹色。

### 3.3 里程碑建议
1. **M1 手感原型（第 1–2 周）**：灰盒道路 + 车辆物理 + 动态镜头 + StackSprite 车辆 → 先把“开车好玩”验证下来。
2. **M2 城市管线（第 2–3 周）**：LDtk 街区 → 导入 → 碰撞 / 导航 → 建筑烘焙 → Y-Sort 验证。
3. **M3 系统（第 3–5 周）**：步行和上下车、射击、交通 / 行人 AI、通缉、喷漆店、HUD。
4. **M4 任务与打磨（第 5–6 周）**：3 个任务、存档、音效、夜景、性能（目标：同屏 30 辆车 + 40 个行人，60 FPS）。

---

## 4. 关键风险与注意事项（摘要，详见 02 §8）
- Godot 4.3+ 改用 **TileMapLayer**（TileMap 已弃用）；坐标限制为 16 位。Godot 4.5 起 TileMapLayer 物理会合并碰撞块，性能更好。
- **LDtk 插件 Release 滞后**（2.0.1 发布于 2024-09）：Godot 4.7.1 下“外部关卡文件”导入失败（#65，main 已修复但没发版）；Godot 4.6 在插件不在 `addons/` 时会出现解析错误（#63）；EntityRef 解析是实验性功能。
- **Sprite-Stack 开销 = 物体数 × 层数**：静态物体必须烘焙；所有切片放进同一图集保证合批；视觉节点不能继承车身旋转；Y-Sort 原点必须是接地点；大建筑要分段处理。
- **素材协议**：只把 CC0（Kenney / OGA 精选）作为默认来源；itch 上的“免费”Stack 素材大多要求署名或禁止二次分发。

---

## 5. 主要来源索引
- 原作资料：Wikipedia（GTA Advance / GTA / GTA 2 / Game Boy Advance）、gta.wiki（通缉、HUD、俯视角、Liberty City in GTA Advance、安全屋、Pay 'n' Spray）、StrategyWiki、igrandtheftauto.com（按键）、Grand Theft Wiki（贿赂、传呼机）、gbadoc（OAM）。
- 技术：Godot 官方文档与发布说明（4.4 / 4.5）、godot-demo-projects（MIT）、Shader-Stacker、SpriteStack2D、godot-ldtk-importer、LDtk 文档、KidsCanCode Godot Recipes、Gurisitos Top-Down Racing Kit。
- 素材：Kenney.nl、OpenGameArt、Freesound、itch.io、Lospec。
- 具体 URL 见各分文档。
