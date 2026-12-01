# 04 · GTA 6 Vice City Demo：功能、体验与细节查漏 + 对标分析（供 GTA-设定 评审）

> 核查日期：2026-12-01（UTC+8）。核查对象：`/workspace/gta-demo/game/`（仓库 `ach3h/gta-demo`，最新提交 `48067b8`，2026-11-30 18:03 UTC+8）、网页试玩版（`https://ach3h.github.io/gta-demo/`，`gh-pages` 提交 `c3bea9a`，Godot **v4.3.stable** Web 导出，`index.wasm` 经 gzip 后传输约 8.1 MB，原始 35 MB；`index.pck` 1.3 MB）、设计文档 `/workspace/gta-demo/docs/design/gta6/`。
> 方法：逐个阅读 `game/scripts/` 下 44 个 GDScript（共 10,284 行）中的关键文件，并对每项能力用 `rg` 全仓检索确认“有/无”。本文所说的“未实现”都经过全仓检索确认；需要运行时实测才能下结论的项标为【需实测】。
> 边界：本文只做调研和方案对齐，**不改代码，也不通知美术和开发**；优先级只是初判，最终由 GTA-设定 评审定案。

---

## §1 现状盘点（基于代码实查）

### 1.1 已经实现的能力（做到什么程度）

| 模块 | 关键脚本 | 实现程度（实查结论） |
|---|---|---|
| 渲染 / 分辨率 | `project.godot`、`core/sprite_stack_2d.gd` | 480×270、`canvas_items` + 整数缩放、Nearest、`gl_compatibility`（Web 友好）；Sprite-Stacking 伪透视，带离屏剔除（`cull_margin`）和独立阴影节点。 |
| 地图 | `world/city_map.gd`、`world/ldtk_loader.gd`、`levels/vice_city.ldtk` | 自研 LDtk 解析器，读取 IntGrid 12 类地格（含 SAND / BOARDWALK / CAUSEWAY）；水面只是**静态瓦片**（`deep_wave` 等瓦片，没有动画或 Shader）。 |
| 车辆 | `vehicles/vehicle_controller.gd`、`vehicle_factory.gd`、`skid_marks.gd` | 街机物理（纵向加减速、随速度变化的转向、指数衰减横向抓地、手刹漂移），质量伤害公式，伤害阶段 INTACT→SCRATCHED（变灰）→白烟→黑烟→**起火**（橙色粒子，最后 1.5 s 闪白）→爆炸（范围伤害、冲击）；胎痕池（400 段，30 s 淡出）；警灯红蓝闪。**没有**车灯、刹车灯、倒车灯、喇叭（玩家）或氮气。 |
| 镜头 | `camera/gta_camera.gd` | 平滑跟随，0.35 s 速度前瞻（上限 96 px），车速缩放 1.0→0.75，撞击震屏（>80 px/s）和爆炸震屏（`game.gd:404`）。**射击、受击、碾压时没有震屏。** |
| 步行 / 上下车 | `player/player_controller.gd` | 走路（`walk_speed` 72，**没有奔跑和耐力**；设计 02 §1.2 写的是 64/96），双侧车门检测，高速下车会先自动刹车，护甲先吸收伤害。 |
| 战斗 | `core/combat.gd`、`player/weapon_inventory.gd`、`vfx/grenade.gd` | 5 种武器（拳 / 手枪 / 冲锋枪 / 霰弹 / 手雷）。命中判定是 Hitscan，60° 锥形内**自动瞄准**；车内可以 Drive-by（手枪或冲锋枪）。视觉反馈只有一条 **1 px 黄色曳光线，显示 0.06 s**（`combat.gd:69-83`）。 |
| 通缉 | `core/wanted_manager.gd`、`ai/police_ai.gd`、`ai/population_manager.gd`、`world/roadblock_manager.gd` | 热度模型 0–5★，按视线逃脱、逐星衰减，任务可设星级下限或锁星；警车数 = 星数，追捕用 A*；3★ 起出现堤道路障；BUSTED 判定。**警察只开车撞人，没有徒步警察，也不开枪**（只有帮派车和 SWAT 配了 `shooter_weapon`）。 |
| 城市生机 | `ai/traffic_manager.gd`、`traffic_ai.gd`、`pedestrian_ai.gd` | 民用车流最多 7 辆（Web 单线程优化：管理器每秒 2 次，感知每秒 10 次）；沿路点靠右行驶，有跟车、停车、超车和死锁让行；玩家挡路时头顶显示文字“嘀!”。行人（22 人）在人行道游走，**只躲避车辆**。 |
| 任务 | `mission/mission_manager.gd`（1,489 行）、`data/missions/*.json` | 数据驱动的状态机：14 种步骤（抢劫读条、换车清星、甩帮派、劫案浮层等），奖励公式，失败后按 Enter 重试，冷却时间，剧情卡。Vice City 地图有 8 个任务（另有 `gta6_m1` 属于 Harbor West）。 |
| 双主角 | `game.gd:244-296`、`ai/partner_ai.gd` | 按 C 切换（0.5 s 冷却，步行时互换位置，镜头跟随速度临时调到 6），搭档有 FOLLOW / GUNNER / IDLE 三种模式，搭档不会死（倒地 8 s 后起身）。**两人数值完全一致**（设计 02 §1.2 的决议）。 |
| 商店 | `world/spray_shop.gd`、`world/ammu_nation.gd`、`world/pickup.gd` | 喷漆店：停车 2 s，换色 + 修满 + 清星，警察看得见时拒绝服务，$100。武器店：护甲 $150、买枪和弹药。拾取物：60 s 后重生。 |
| HUD | `ui/hud.gd`、`ui/minimap.gd`、`ui/story_panel.gd` | 血条、车况、护甲、5 星、8 位金钱、武器框、64×64 雷达（警车、商店、任务点、敌人光点，任务点贴边显示）、**目标离屏时屏幕中心外 64 px 处显示方向箭头（不显示距离）**、计时器、目标条、读条圈、简报卡、剧情卡、结算卡（“任务完成”+奖励明细 / “任务失败”+Enter 重试）。 |
| 存档 | `mission/mission_vars.gd` | `user://gta6_progress.json`（Web 端由 Godot 映射到 IndexedDB）：已完成任务、任务变量、金钱、Lucia 服装。 |
| 重生 | `game.gd:231-238, 368-383, 426-430` | WASTED 后 1.5 s 在 `hospital` 重生，BUSTED 后**当帧**在 `police` 重生；回满血、清星、清车流。 |
| Web 导出 | `export_presets.cfg` [preset.2] | 关闭线程（因此不需要 COOP/COEP，能部署在 GitHub Pages）、`canvas_resize_policy=2`、启动时聚焦画布、关闭 PWA；用的是默认 HTML 外壳。 |
| 测试 | `tests/smoke_test.gd`（253 处断言 / 测试点）、`capture_previews.gd` | 有无头冒烟测试和 18 张实机预览截图。 |

### 1.2 实查发现的代码 / 体验短板（关键 12 条）

| # | 短板 | 代码证据 | 影响 |
|---|---|---|---|
| S1 | **完全没有音频**：没有任何 `.ogg/.wav/.mp3` 文件，全仓检索不到 `AudioStream`、`AudioStreamPlayer` 或总线配置 | `rg -i 'AudioStream\|audio\|sfx\|bgm\|radio' scripts` 结果为 0；`find -iname '*.ogg' -o '*.wav'` 结果为 0 | 爽感最大的缺口：枪、车、警笛、爆炸全都无声，喇叭只是一个文字标签（`traffic_ai.gd:389-402`） |
| S2 | **没有日夜循环和夜景**：没有 `CanvasModulate`、`PointLight2D` 或任何 Shader；色板里有霓虹色，但只用于静态贴图 | `rg 'CanvasModulate\|Light2D\|night'` 只命中色板常量 | 缺少“迈阿密霓虹夜”这一 GTA 6 / Hotline Miami 的核心视觉记忆点；设计 04 §3.4 G3 的“夜间霓虹层”还没打勾 |
| S3 | **没有主菜单、暂停菜单或设置**：`run/main_scene` 直接进游戏；全仓没有 `get_tree().paused`（只有任务浮层内部用的 `_set_world_paused`），也没有 `ui_cancel`/Esc 处理 | `project.godot`、`rg 'paused\|ui_cancel'` | Web 试玩首屏没有“点击开始”（也就没有音频解锁时机），切出标签页后不能暂停，没有音量或画质选项 |
| S4 | **调试键在公开 Web 版里可以直接用**：`_handle_debug_keys()` 没有 `OS.is_debug_build()` 守卫；F1 任务菜单、F2 跳过目标、F3 传送、F5 **重置进度** | `game.gd:300-314`；`rg 'is_debug_build'` 结果为 0；HUD 帮助里还写着“F1 任务” | 玩家误按 F5 会清空存档；F2/F3 让主线可以被一键跳过 |
| S5 | **重生闭环没有惩罚，也没有演出**：WASTED / BUSTED 只回满血、清星，**不扣钱、不收武器**；BUSTED 当帧就传送，没有淡入淡出、慢动作或去色 | `game.gd:368-383、426-430` | “被抓/被杀”毫无代价，追逐的紧张感打折；和 GTA 系列“医院扣钱 / 警局没收武器”的经典闭环不一致 |
| S6 | **存档粒度太粗**：只有任务成功（`mission_manager.gd:619`）和调试键时写盘；武器、弹药、护甲**完全不存**；买东西、喷漆花的钱不落盘，按 R 重载场景后金钱会**回到上次存档值** | `mission_vars.gd:45`（`to_dict` 不含武器）；`game.gd:169` | 能刷钱（买完按 R 钱回来，但枪也没了）；刷新网页后武器全部丢失 |
| S7 | **射击打击感薄弱**：没有枪口火光、弹壳、命中闪白、顿帧、击退（只有拳头有 `push`）、血迹，也没有受击屏幕红边；`HostileNPC.apply_damage` 只扣 HP | `combat.gd:69-83`、`hostile_npc.gd:154-163`、`player_controller.gd:537-545` | 枪战“打在棉花上”，与 Hotline Miami / Shakedown 的手感差距最大 |
| S8 | **平民不能射击，开枪也不涨星**：自动瞄准只找 `HostileNPC` 和带阵营的 AI 车（`player_controller.gd:345-370`），平民和民用车打不到；`WantedManager` 定义了 `shots_fired` 罪行，但全仓**没有任何地方上报** | `rg 'shots_fired'` 只命中 `wanted_manager.gd:33` 的定义 | 自由模式下“混乱度”很低；行人也不会因为枪声逃跑（`start_flee` 只接收 `VehicleController` 作为威胁） |
| S9 | **没有红绿灯和路口通行规则**：路口只靠“实例 ID 小的先走”打破死锁 | `traffic_ai.gd:332` | 城市秩序感弱，也少了闯红灯这种玩家可利用的元素 |
| S10 | **任务引导偏弱**：离屏时只有一个固定在屏幕中心外 64 px 的箭头，不显示距离；雷达上没有 GPS 路线（`CityMap.find_road_path` 的 A* 已经存在，但只给警车用） | `hud.gd:318-333`、`minimap.gd:96-99`、`police_ai.gd` | 80×80 地图加上堤道和水域，新玩家容易绕路 |
| S11 | **不支持触屏**：没有 `InputEventScreenTouch` 或 `TouchScreenButton`；Web 预设 `html/experimental_virtual_keyboard=false` | `rg -i 'touch\|ScreenTouch'` 结果为 0 | 手机打开试玩链接后完全无法操作 |
| S12 | **警察 AI 层级单薄**：1–5★ 只是警车数量递增（3★ 加路障，M10 有 SWAT 车）；没有徒步警察、警察开枪、PIT 逼停或钉刺带；没有“搜索阶段”的可视化（例如雷达上的搜索圈） | `police_ai.gd:1-24`、`population_manager.gd` | 4–5★ 的体验和 2★ 区别不大 |

其他细节：
- 镜头高速时缩放到 0.75，在开启 `snap_2d_transforms_to_pixel` 的整数缩放画面里属于非整数缩放，可能出现像素闪烁【需实测】。
- 行人被撞后只是变粉、压平，8 s 后消失；不掉钱，也没有血迹贴花（`pedestrian_ai.gd:166-190`）。
- 爆炸只有 6 帧序列图加 24 个橙色粒子，没有残骸和烧焦贴花（`explosion_fx.gd`）。

---

## §2 对标缺口与高性价比优化候选池

> 对标来源缩写：**GBA** = GTA Advance（见调研 `01-gta-advance-gameplay.md`）；**G1/G2** = GTA 1 / GTA 2；**G6** = GTA 6 地面玩法（见 `gta6/` 调研）；**SH** = Shakedown: Hawaii；**RCR** = Retro City Rampage；**HM** = Hotline Miami；**AF** = American Fugitive。SH / RCR / HM / AF 的要点来自公开评测的普遍共识（本轮没有逐条附链接）；GBA / G1 / G2 / G6 的要点以本仓库已核实的调研文档为准。
> 成本：**低**（≤1 人日）/ **中**（2–4 人日）/ **高**（≥5 人日），按 程序 / 美术 / 音频 分开估。优先级只是初判。

### 2.1 音频与氛围

| ID | 优化项 | 对标来源 | 当前现状 | 体感提升 | 成本（程/美/音） | 初判 |
|---|---|---|---|---|---|---|
| A1 | **音频底座**：`AudioManager` 自动加载单例 + Master/Music/SFX/UI 四条总线 + 音量设置 + 2D 位置音效池（限制同时发声数） | 所有对标作品 | 完全没有（S1） | ★★★★★ 从默剧变成游戏 | 中 / — / — | **P0** |
| A2 | **核心 SFX 首批约 15 个**：手枪、冲锋枪、霰弹、拳头命中、手雷爆炸、车辆碰撞（轻/重）、玻璃碎裂、警笛循环、喇叭、捡钱/拾取、UI 确认/取消、任务完成/失败乐句 | GBA / HM / SH | 无 | ★★★★★ | 低 / — / 低（CC0 现成素材，见 §4） | **P0** |
| A3 | **引擎声随车速变调**（1–2 条循环 + `pitch_scale`）+ 漂移胎噪（横向速度 > `DRIFT_LATERAL` 时淡入） | GBA / G2 / SH | 无 | ★★★★ 驾驶手感的一半来自声音 | 中 / — / 低 | **P0** |
| A4 | **Web 音频解锁**：浏览器要求用户先交互，AudioContext 才能播放。Godot Web 会在第一次输入时自动恢复，但在此之前触发的 BGM 和音效会丢失或延迟。做法是给首屏加“点击开始”（和主菜单 U1 合并）；另外 Godot 4.3 非线程 Web 构建默认用 Sample 播放模式（`audio/general/default_playback_type.web`），总线效果器受限，`pitch_scale` 变调要实测 | Web 平台约束 | 没有首屏交互 | ★★★ 保证 Web 上有声音 | 低 / — / — | **P0**（随 A1） |
| A5 | **车载电台**：3 个原创或 CC0 风格台（合成波 / 拉丁 / 说唱 Lo-fi），上车时随机选台，按键切台，HUD 弹出台名；**不使用原作曲目** | G1/G2 电台；GBA 是“每车一首固定曲”；G6 | 无 | ★★★★ 氛围担当 | 中 / 低（台标）/ 中–高（曲目来源，Web 包体） | **P1** |
| A6 | **环境层**：城市底噪 / 海浪循环（在沙滩、堤道按区域淡入淡出）、警用无线电语音“报位置” | GBA（犯罪时播警用无线电） | 无 | ★★★ | 低 / — / 中 | P2 |

### 2.2 视觉与城市生机

| ID | 优化项 | 对标来源 | 当前现状 | 体感提升 | 成本（程/美/音） | 初判 |
|---|---|---|---|---|---|---|
| V1 | **日夜循环（简版）**：`CanvasModulate` 按游戏时间插值 4 段色调（日 / 黄昏粉紫 / 夜深蓝 / 黎明），1 个游戏日约 8–12 分钟；HUD 加时钟 | G6 / HM 的色调 / GBA 车内显示时间 | 无（S2） | ★★★★ Vice City 观感跃升 | 低 / 低（调色）/ — | **P1**（WebGL 开销见 §3 Q2） |
| V2 | **霓虹夜景发光**：夜间给霓虹招牌、路灯、车灯叠加**加法混合的发光贴图**（`CanvasItemMaterial` 的 `blend_mode=ADD` 精灵），优先于 `PointLight2D`（gl_compatibility 下每个 2D 灯都要额外绘制，数量多时 Web 端开销大） | G6 / HM | 无 | ★★★★ | 中 / 中（霓虹招牌、光晕贴图）/ — | **P1** |
| V3 | **车灯、刹车灯、倒车灯**：车尾 2 px 红点随刹车变亮，倒车时变白，夜间车头加光锥 | SH / G2 | 无 | ★★★ 细节质感 | 低 / 低 / — | P1 |
| V4 | **红绿灯与路口通行**：路口节点带相位，车流 AI 在停止线前停车；玩家闯红灯在警察视线内 +少量热度 | G6 / AF | 没有（S9） | ★★★ 城市秩序 + 可利用元素 | 中 / 低（信号灯道具切片）/ — | P2 |
| V5 | **水面动画**：水瓦片 2–3 帧循环（TileSet 动画瓦片，零脚本开销），沙滩边缘浪花 | GBA / SH | 静态瓦片 | ★★ | 低 / 低 / — | P1 |
| V6 | **车辆损坏可视化**：现有的烟和火保留；加爆炸后**焦黑残骸贴图**（目前只是调暗 `modulate`）、车门或保险杠碎片粒子、轮胎爆裂 | G2 / SH | 有阶段，但视觉简单 | ★★★ | 低 / 低–中 / — | P1 |
| V7 | **持久贴花**：血迹、弹孔、烧焦痕迹，用一个 `_draw()` 池（复用 `skid_marks.gd` 的 FIFO 写法） | HM / G2 | 只有胎痕 | ★★★ 混乱感 | 低 / 低 / — | P1 |

### 2.3 核心手感与打击感（Juice）

| ID | 优化项 | 对标来源 | 当前现状 | 体感提升 | 成本（程/美/音） | 初判 |
|---|---|---|---|---|---|---|
| J1 | **射击 Juice 套装**：枪口火光（2 帧精灵）、曳光线加粗加亮且延长到约 0.08 s、弹壳粒子、命中目标闪白 0.05 s、轻微击退、开枪微震屏（0.5–1 px） | HM / SH | 只有 1 px 曳光线（S7） | ★★★★★ | 低–中 / 低 / — | **P0** |
| J2 | **顿帧 Hit-stop**：击杀、重撞或爆炸时 `Engine.time_scale` 降到 0.05–0.1，持续 40–80 ms（任务计时用真实时间补偿，或者排除顿帧时间） | HM / SH | 无 | ★★★★ | 低 / — / — | **P0** |
| J3 | **玩家受击反馈**：屏幕边缘红色暗角（随 HP 变化）、受击方向指示、低血量心跳（配合 A2） | G6 / 通用 | `apply_damage` 只扣数值 | ★★★★ 被打能感知到，减少“莫名 WASTED” | 低 / 低 / 低 | **P0** |
| J4 | **驾驶 Juice**：漂移烟尘粒子（目前只有胎痕）、碾压或撞飞行人时轻微震屏加顿帧、高速风线；玩家喇叭（复用 `siren` 键，非警车时按喇叭） | SH / RCR / G2 | 只有胎痕和撞击震屏 | ★★★★ | 低 / 低 / 低 | **P0**（烟尘 + 碾压反馈）/ P1（喇叭、风线） |
| J5 | **换弹与弹匣**：给枪加弹匣容量和换弹时间，HUD 显示换弹进度；或者明确保留“无换弹”的街机设定 | G2 / AF | 只有总弹药数，没有换弹 | ★★ 节奏感（有取舍） | 低 / 低 / 低 | P2（请设定拍板） |
| J6 | **Drive-by 体验**：自动瞄准在车内不受锥形限制（`player_controller.gd:366`），要加一个 HUD 目标锁定框，并在车身侧面显示火光 | GBA / G6 | 能用，但看不出打谁 | ★★★ | 低 / 低 / — | P1 |
| J7 | **奔跑与耐力**：按住 Shift 奔跑（设计 02 §1.2 写的是 96 px/s，代码里没有），加耐力条 | GBA（冲刺耐力，可在 Paramedic 支线解锁无限冲刺） | 只能走（72 px/s） | ★★★ 步行段不拖沓 | 低 / — / — | **P0**（设计已定，属于欠账） |
| J8 | **鼠标自由瞄准**（PC/Web）：鼠标方向优先于锥形自动瞄准；键盘玩家保留自动瞄准 | HM / RCR | 鼠标左键只能开火，不参与瞄准 | ★★★ PC 试玩体验 | 低–中 / — / — | P1 |

### 2.4 引导、UI 与流程闭环

| ID | 优化项 | 对标来源 | 当前现状 | 体感提升 | 成本（程/美/音） | 初判 |
|---|---|---|---|---|---|---|
| U1 | **主菜单 / 标题页**：继续游戏 / 新游戏 / 自由模式 / 按键说明 / 设置；兼作 Web 首次点击（音频解锁） | 所有作品 | 没有（S3） | ★★★★ 试玩第一印象 | 中 / 中（标题 Logo、背景）/ 低 | **P0** |
| U2 | **暂停菜单（Esc / P）**：`get_tree().paused`，UI 用 `PROCESS_MODE_ALWAYS`；包括继续、重开任务、放弃任务、音量、画质（关闭夜景发光或震屏）、按键图；**浏览器失焦时自动暂停**（`NOTIFICATION_APPLICATION_FOCUS_OUT`） | 通用 | 没有 | ★★★★ | 低–中 / 低 / — | **P0** |
| U3 | **经典结算演出**：`MISSION PASSED` / `WASTED` / `BUSTED` 用大字 + 慢动作 + 去色（WASTED 时 `CanvasModulate` 变灰、`time_scale` 0.3）+ 乐句；“任务完成”结算卡加评分（用时、车况、现金） | G1/G2/GBA/G6 | 只有居中大字，BUSTED 当帧传送（S5） | ★★★★ | 低 / 低 / 低 | **P0** |
| U4 | **重生惩罚闭环**：医院重生扣钱（如 $100 或 10%），警局重生**没收武器**，并加淡入淡出 | G1/G2/GBA 系列惯例 | 不扣钱、不收武器（S5） | ★★★ 追逐有代价 | 低 / — / — | **P0**（数值请设定定） |
| U5 | **离屏目标指示加距离**：箭头贴屏幕边缘（不再固定在中心外 64 px），显示“120m”；雷达上目标贴边显示的保留 | GBA（箭头贴雷达边）/ G6 | 有箭头，没有距离（S10） | ★★★ | 低 / — / — | **P0** |
| U6 | **雷达 GPS 路线**：用现成的 `CityMap.find_road_path`（警车已经在用的 A*）每 0.5 s 算一次，在小地图上画 1 px 黄线（只画 64×64 视野内的部分） | G6 / GTA III 以后 | 没有 | ★★★★ 引导完整度 | 低–中 / — / — | **P1**（成本低，可提到 P0） |
| U7 | **存档完善**：同一个 JSON 增加 weapons / ammo / armor / money，在买东西、喷漆、重生、拾取后防抖写盘（约 1 s）；版本号升到 2 并兼容 v1；Web 端写盘后 IndexedDB 同步【需实测刷新后是否保留】 | G2（教堂存档）/ GBA（安全屋） | 只在任务成功时存，不存武器（S6） | ★★★ 防丢档、防刷钱 | 低 / — / — | **P0** |
| U8 | **任务重玩 / 自由模式**：主菜单里的“任务列表”（复用 `DebugMenu` 逻辑，但只列已完成的任务），结算卡显示最佳成绩（`mission_vars.gd` 的注释写了 “best results”，但 `to_dict` 实际没有存这个字段） | RCR / HM（关卡重玩） | 只有调试菜单 | ★★★ | 低–中 / 低 / — | P1 |
| U9 | **关闭发布版调试键**：`_handle_debug_keys()` 加 `OS.is_debug_build()`，或用 URL 参数 `?debug=1` 打开；HUD 帮助里去掉“F1 任务” | 发布规范 | 公开 Web 版可以用 F1–F5（S4） | ★★★ 防误删档 | **极低** / — / — | **P0** |
| U10 | **任务中途检查点**：长任务（M10 / M8）失败后从最近的检查点重试 | G6 / HM 的快速重试 | 每次都从头开始 | ★★★ | 中 / — / — | P1 |

### 2.5 平台与试玩体验（Web 优先）

| ID | 优化项 | 对标来源 | 当前现状 | 体感提升 | 成本（程/美/音） | 初判 |
|---|---|---|---|---|---|---|
| W1 | **触屏适配**：左侧虚拟摇杆（步行 / 方向）、右侧 4–6 个按钮（油门或刹车、手刹、射击、上下车、换人、切枪），只在 `DisplayServer.is_touchscreen_available()` 时显示；按钮直接注入 `Input.action_press`，零改动接入现有输入映射 | RCR 移动版 / Web 链接常在手机上打开 | 没有（S11） | ★★★★（手机用户从“0 → 可玩”） | 中 / 低（按钮图标）/ — | **P1**（见 §3 Q3） |
| W2 | **加载与聚焦体验**：自定义 HTML 外壳（`html/custom_html_shell`）加像素风加载进度条、“点击进入并全屏”按钮；canvas 失焦时显示“点击继续”遮罩 | Web 试玩惯例 | 默认外壳（它自带进度条，但风格不统一，也没有失焦提示） | ★★★ | 低 / 低 / — | P1 |
| W3 | **包体与首屏时间**：wasm 经 gzip 后约 8.1 MB（GitHub Pages 已自动 gzip）；音频建议用 Ogg Vorbis 单声道 22–32 kHz，SFX 总量 ≤1.5 MB，电台曲目 ≤3 首 × 1–2 MB；以后考虑自定义导出模板裁掉 3D 模块，让 wasm 变小【需实测】 | Web 平台 | pck 只有 1.3 MB | ★★ | 低–中 / — / 中 | P1 |
| W4 | **WebGL 性能排查清单**：①全部 `SpriteStack2D` 在 `_draw()` 里逐层绘制，静态建筑先烘焙（调研 02 已建议）；②每个 `CPUParticles2D` 的 CPU 开销（车辆烟雾 16 粒子 × N）；③HUD 和雷达每帧 `queue_redraw()`（`minimap.gd:33` 每帧遍历车辆和任务组）；④夜景发光只用 ADD 精灵；⑤用 `?perf=1` 打开 FPS 和绘制调用数的悬浮面板 | 设计 04 §3.4 G2 的“60 FPS”验收 | 有优化（车流降频），但没有 Web 实测数据【需实测】 | ★★★ | 低–中 / — / — | P1 |

### 2.6 玩法深度与世界互动

| ID | 优化项 | 对标来源 | 当前现状 | 体感提升 | 成本（程/美/音） | 初判 |
|---|---|---|---|---|---|---|
| D1 | **混乱度基础补齐**：开枪上报 `shots_fired`（罪行已定义，只差调用）；平民和民用车能被射击；行人听到枪声或爆炸后**恐慌逃跑**；行人死亡后掉落少量现金 | G1/G2/GBA / RCR | 都没有（S8） | ★★★★ 自由模式“GTA 味” | 低 / — / 低 | **P0** |
| D2 | **警察分级**：2★ 起警察开枪（复用 `shooter_weapon: cop_pistol`，`Combat.WEAPONS` 里已有）；警车停下后下来徒步警察（复用 `HostileNPC`）；4★ SWAT 车常驻；雷达显示“搜索区域”圆圈 | GBA / G2 / G6 / AF | 只有撞人的警车（S12） | ★★★★ | 中 / 低（警察步行切片已有阵营色）/ 低 | **P1** |
| D3 | **消星手段补齐**：警察贿赂拾取物（绿色星星）；换衣服消星（AF 的招牌机制，可以复用 Lucia 换装系统 `toggle_lucia_outfit`） | G1/G2（Bribe）/ AF | 只有喷漆和逃脱计时 | ★★★ | 低 / 低 / — | P1 |
| D4 | **随机街头事件**（每 2–3 分钟随机触发一个）：运钞车经过（劫车）、街头飙车邀请、警察追逃犯、被抢路人求助 | G6 / RCR | 没有 | ★★★★ 自由模式有事可做 | 中 / 低 / 低 | P1 |
| D5 | **载具支线**：出租车、救护车（Paramedic）、警车 Vigilante，上对应车辆后按键开始，按关卡递增 | GBA（L+R 开始载具支线）/ G2 | 没有（`ambulance` 车型只在设计 04 §2.4 列为 G4 可选） | ★★★ 复玩 | 中 / 低（换皮）/ — | P2 |
| D6 | **收集品与特技跳台**：隐藏包裹 ×20（雷达不显示）、特技跳台（加速板 + 慢动作 + 奖金）、Rampage（限时击杀） | G2（Kill Frenzy）/ GBA / RCR | 没有 | ★★★ | 低–中 / 低 / 低 | P2 |
| D7 | **双主角差异化（轻量）**：在不改变数值平衡的前提下给一个被动，例如 Jason 驾驶时车辆受伤 −15%、Lucia 步行射击命中 +10%；切换时加 0.4 s 头像翻转过渡（设计 02 §1.3 G4 原本就写了“头像翻转”） | G6（双主角）/ GTA V（三主角各有技能） | 数值一致（设计决议） | ★★ | 低 / 低 / — | P2（与设计 02 §1.2 的决议冲突，需设定拍板） |
| D8 | **剩余地面主线**：设计 03 §9 的 P2 任务（M2 连环抢店、M9 拦运钞车、M13 警局波次等） | G6 | 未做 | ★★★ 内容量 | 高 / 中 / 低 | P2 |

---

## §3 供 GTA-设定 重点评审的关键取舍问题

**Q1 · 音频范围与来源：只做 SFX（P0），还是连电台一起做？**
- 建议：P0 只做 A1–A4（音频底座 + 约 15 个 CC0 SFX + 引擎变调 + Web 解锁），包体增加 ≤1.5 MB。电台（A5）放在 P1，曲目来源有三种：①自制 chiptune；②Kenney Music Jingles 只能做短乐句，不够当整首曲子；③另找 CC0 整曲，每一首都要实测许可页。
- 要拍板：电台要不要有？做几个台？曲目谁来负责（美术？还是另起一个音频角色）？

**Q2 · 日夜循环与夜景在 WebGL 的开销怎么取舍？**
- 方案 A（推荐）：用 `CanvasModulate` 调色，霓虹和车灯用 ADD 混合精灵，基本没有额外光照开销，夜景约等于“调色 + 发光贴图”。
- 方案 B：用 `PointLight2D` 做真实 2D 光照。gl_compatibility 下每个灯会给它照到的物体增加绘制次数，Sprite-Stacking 本来就是多层绘制，叠加后 Web 端风险高【需实测】。
- 要拍板：选 A 还是 B？日夜要实时循环，还是由任务指定时段（例如 M10 固定在夜里）？设置里要不要“关闭夜景特效”开关？

**Q3 · 手机触屏要不要进 P0？**
- 现状：试玩链接在手机上打开后完全无法操作。虚拟摇杆约需 2–4 人日，同时要处理 480×270 横屏比例和按钮遮挡 HUD 的问题。
- 建议：P1。P0 先在 Web 外壳里检测触屏设备，给出“请用电脑键盘游玩”的提示（成本极低）。如果用户的主要传播渠道是手机，就提到 P0。

**Q4 · 打磨主线 vs 扩展自由模式内容，下一阶段的核心是什么？**
- 建议顺序：①**手感与反馈**（J1–J4、J7，加上音频）→ ②**流程闭环**（U1–U5、U7、U9）→ ③**混乱度与警察分级**（D1、D2）→ ④支线、收集品和剩余主线（D4–D8）。理由：现在 8 个主线任务的内容量已经够试玩，玩家最直接感受到的短板是“无声、没有打击感、没有菜单”。
- 要拍板：是否同意“先手感、后内容”？D1（平民能被射击和恐慌）会不会和剧情基调冲突？

**Q5 · 惩罚与难度参数**
- WASTED 扣多少钱？BUSTED 是否没收全部武器（G1/G2 惯例）？“开枪即涨星”的热度值（`shots_fired` 是 4/10）是否沿用？要不要加入弹匣换弹（J5）？
- 双主角是否打破设计 02 §1.2 的“数值一致”决议，加上轻量被动（D7）？

---

## §4 可直接复用的 CC0 音频 / 素材快速索引

> 全部引用自 `docs/research/03-art-audio-assets.md` §4（该文档的查证日期是 2026-11-30，每个链接都确认过 HTTP 200，许可证以页面上的 License 字段为准）。**本轮没有爬取新站点。** 下载前请再确认一次各页面的 License 字段；禁止使用原作（GTA 系列）的任何音效或音乐。

| 用途（对应 §2 ID） | 资源 | 链接 | 许可 |
|---|---|---|---|
| 车辆碰撞、拳头命中、物体落地（A2） | Kenney Impact Sounds（130 个） | https://kenney.nl/assets/impact-sounds | CC0 |
| UI 确认 / 取消、传呼提示（A2、U1） | Kenney Interface Sounds（100 个） | https://kenney.nl/assets/interface-sounds | CC0 |
| 拾取、电子提示音（A2） | Kenney Digital Audio（60 个） | https://kenney.nl/assets/digital-audio | CC0 |
| MISSION PASSED / WASTED / BUSTED 乐句（U3） | Kenney Music Jingles（85 个） | https://kenney.nl/assets/music-jingles | CC0 |
| 引擎循环变调（A3） | racing car engine sound loops（domasx2，loop_0–5） | https://opengameart.org/content/racing-car-engine-sound-loops | CC0 |
| 引擎马达循环（A3 备选） | Motor Sound Effect（EZduzziteh） | https://opengameart.org/content/motor-sound-effect | CC0 |
| 上车点火（A2） | Car engine start 01（looneybits） | https://opengameart.org/content/car-engine-start-01 | CC0 |
| 警笛、防盗警报（A2） | Sirens and Alarm Noise（aquinn） | https://opengameart.org/content/sirens-and-alarm-noise | CC0 |
| 枪声（A2） | Gunshot Sounds（Tabasco） | https://opengameart.org/content/gunshot-sounds | CC0 |
| 枪声大库（A2 备选） | The Free Firearm Sound Library | https://opengameart.org/content/the-free-firearm-sound-library | CC0 |
| 环境底噪、海浪（A6） | Freesound（必须用 CC0 过滤，逐条核对） | https://freesound.org/search/?q=car+engine&f=license%3A%22Creative+Commons+0%22 | 逐条确认（只用 CC0） |
| 触屏按钮、菜单面板（W1、U1、U2） | Kenney UI Pack / Pixel UI Pack | https://kenney.nl/assets/ui-pack ・ https://kenney.nl/assets/pixel-ui-pack | CC0 |
| 车辆碎片、道路细节参考（V6） | Kenney Racing Pack | https://kenney.nl/assets/racing-pack | CC0 |

**Web 音频落地规格建议**：Ogg Vorbis；SFX 用单声道 22.05 kHz，引擎循环和电台用 32–44.1 kHz；导入时引擎和警笛开启 loop；SFX 总量 ≤1.5 MB；电台单曲 ≤2 MB；`AudioStreamPlayer2D` 池上限 12 个同时发声。

---

## 附：初判优先级汇总（供设定合并成 `05_optimization_roadmap.md`）

- **P0（试玩必备，约 10–14 人日，程序为主，几乎不需要新美术）**：U9 关闭调试键 · A1+A2+A3+A4 音频底座 / SFX / 引擎变调 / Web 解锁 · J1 射击 Juice · J2 顿帧 · J3 受击反馈 · J4 漂移烟尘 + 碾压反馈 · J7 奔跑 · U1 主菜单 · U2 暂停与失焦暂停 · U3 结算演出 · U4 重生惩罚 · U5 箭头加距离 · U7 存档完善 · D1 混乱度补齐
- **P1（观感与深度）**：A5 电台 · V1 日夜 · V2 霓虹发光 · V3 车灯 · V5 水面动画 · V6 残骸 · V7 贴花 · J4 喇叭和风线 · J6 Drive-by 锁定框 · J8 鼠标瞄准 · U6 GPS 路线 · U8 任务重玩 · U10 检查点 · W1 触屏 · W2 HTML 外壳 · W3 包体 · W4 性能面板 · D2 警察分级 · D3 贿赂 / 换装消星 · D4 随机事件
- **P2（内容扩展）**：A6 环境层 · V4 红绿灯 · J5 换弹 · D5 载具支线 · D6 收集品 / 跳台 / Rampage · D7 双主角被动 · D8 剩余地面主线
