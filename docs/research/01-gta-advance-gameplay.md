# 01 · GBA 版 GTA（Grand Theft Auto Advance）与经典俯视角 GTA 玩法拆解

> 查证日期：2026-11-30（UTC+8）。本文所有外部链接均已通过 WebFetch / curl 实际访问（HTTP 200）。
> 资料以 Wikipedia、gta.wiki、StrategyWiki、Grand Theft Wiki、igrandtheftauto.com 等公开百科/攻略站为主；
> 涉及原作的具体数值（如喷漆价格、星级梯度）均注明出处。**原作的名称、地图、角色、美术均为 Rockstar Games 版权所有，Demo 只借鉴“玩法结构”，不得复用任何原作素材与专有名词。**
> 标注【设计建议】的段落是基于调研给出的 Demo 落地建议，不是原作事实。

---

## 0. 基础档案（事实速查）

| 项目 | GTA Advance (GBA) | GTA 1 (1997) | GTA 2 (1999) |
| --- | --- | --- | --- |
| 开发 / 发行 | Digital Eclipse / Rockstar Games | DMA Design / BMG Interactive | DMA Design / Rockstar Games |
| 发售 | 北美 2004-10-26，欧洲 2004-10-29 | 1997-11（PC） | 1999-10-22（PS/PC） |
| 视角 | 俯视角（top-down） | 俯视角 | 俯视角 |
| 城市 | Liberty City（GTA III 前传，三岛） | Liberty City / San Andreas / Vice City 三城六关 | Anywhere City（Downtown / Residential / Industrial 三区） |
| 进度结构 | 线性剧情任务 + 支线（载具任务、暴走等） | 积分制：达到目标分数过关 | 积分制 + 三帮派“声望（Respect）”系统 |
| 通缉 | 6 星 | 最高 4 个“警察头像” | 6 个“警察头像” |
| 存档 | 安全屋（Hideout）蓝色圆圈 | — | 教堂付费存档 |

来源：
- Wikipedia – Grand Theft Auto Advance：https://en.wikipedia.org/wiki/Grand_Theft_Auto_Advance
- Wikipedia – Grand Theft Auto (1997)：<https://en.wikipedia.org/wiki/Grand_Theft_Auto_(video_game)>
- Wikipedia – Grand Theft Auto 2：https://en.wikipedia.org/wiki/Grand_Theft_Auto_2

**GBA 版的关键限制与取舍**（Wikipedia）：没有动画过场，剧情全部用“手绘人物头像 + 文字”呈现；没有行人对白，改为撞车时播放 GTA III 的语音片段；犯罪时会播放简短的警用无线电语音，播报玩家位置和车型；没有可切换电台，每辆车有一首固定循环曲。评测里 GameSpot 专门批评过驾驶时镜头“拉得不够远，看不清前方道路”——这是我们做动态镜头时要**反向吸取**的教训。

---

## 1. 核心玩法循环与任务循环

### 1.1 宏观循环

```
自由探索/抢车 ──► 接任务(联系人/电话/传呼) ──► 驾驶导航(雷达标点) ──► 目标执行(送达/追杀/护送/抢夺)
      ▲                                                                     │
      │                                                                     ▼
  存档/补给(安全屋) ◄── 奖励(金钱/解锁新岛/新联系人) ◄── 通缉逃脱(甩掉警察/喷漆/贿赂星)
```

### 1.2 三代作品的“接任务”方式对比

| 作品 | 接任务方式 | 进度驱动 | 失败惩罚 |
| --- | --- | --- | --- |
| GTA 1 | 走到**响铃的电话亭**接任务，任务可任意顺序完成 | 积分（每关从 $1,000,000 起）+ 倍率（Multiplier） | 死亡：掉一条命、丢失装备、倍率清零；被捕：丢装备、倍率减半 |
| GTA 2 | 三个帮派的电话；完成任务提升该帮派声望、降低其敌对帮派声望 | 积分 + 帮派声望，声望够高才能接高难任务 | 声望过低时敌对帮派成员直接攻击玩家 |
| GTA Advance | 地图上联系人标点触发，共 41 个剧情任务，按 Portland → Staunton Island → Shoreside Vale 三岛推进 | 线性剧情，完成关键任务解锁下一座岛 | Busted：任务失败，送到最近警局，没收全部武器并扣 $1,000 |

来源：Wikipedia（GTA 1/2）；GTA Advance 任务列表见 StrategyWiki：<https://strategywiki.org/wiki/Grand_Theft_Auto_(Game_Boy_Advance)/Gameplay> ；Busted 惩罚见 gta.wiki：https://gta.wiki/w/Wanted_Level_in_GTA_Advance

### 1.3 GTA Advance 的任务类型样本（来自 StrategyWiki 任务列表 + 剧情）
- **抢车 / 送车**：如 *Hot Wheels*（偷 Banshee 后直接获得 2 星通缉）。
- **爆破 / 暗杀**：如 *Grand Opening*（汽车炸弹炸 Diamond Sky 后 3 星）。
- **追逐 / 撞击**：如 *Political Will*（撞击议员座驾后 3 星）。
- **据点防守 / 大逃亡**：如 *Smackdown*（4 星）、*Freedom Flies*（开局即 6 星）。
- **载具支线**：按 L+R 启动/取消（警察 Vigilante、救护车 Paramedic 等）。StrategyWiki 记载：Paramedic 打到第 12 关可解锁**无限冲刺**。

> 注意：任务链里把“通缉等级”当作**任务难度旋钮**——剧本事件直接给玩家上星（2→3→4→6），这是低成本制造高潮的手法。

### 1.4 存档与补给
- GTA Advance：安全屋在地图上是**粉色点**，站到门口**蓝色圆圈**里可补充弹药并存档；有车库但**不能存车**。三处安全屋分别在 Portland 的 Hepburn Heights（完成 *Jump Start* 后解锁）、Staunton Island 的 Belleville Park（*Show the Money* 后）、Shoreside Vale 的 Pike Creek（*Bad Pimpin'* 后）。
  来源：https://gta.wiki/w/Safehouses_in_GTA_Advance 、https://www.igrandtheftauto.com/gtagba/controls （官方说明书原文：任务间到安全屋走进蓝色圆圈存档；任务中暂停→Quit Game 时也可以存档）。
- GTA 2：在起点教堂存档，但要扣积分。

【设计建议 · MVP 循环】
1. 1 个联系人 → 3 个任务（送车 / 撞毁目标车 / 甩掉 2 星警察）；
2. 1 个安全屋存档点（蓝圈）；
3. 1 个喷漆店；
4. 完成任务时清空通缉星（原作规则），给金钱奖励。

---

## 2. 载具驾驶与步行操控手感

### 2.1 GTA Advance 原始按键（GBA）

| 场景 | 动作 | 按键 |
| --- | --- | --- |
| 步行 | 移动 | 十字键（上 = 北，**绝对方向**） |
| 步行 | 锁定朝向平移（Strafe） | 移动时按住 R |
| 步行 | 上车 | L |
| 步行 | 攻击 / 开枪 | A（按住连发） |
| 步行 | 冲刺 | B（有耐力限制） |
| 步行 | 跳跃 / 翻墙 | A + B |
| 载具 | 油门 / 刹车倒车 | A / B（↓ 也是刹车） |
| 载具 | 转向 | ← / → |
| 载具 | **手刹** | R |
| 载具 | 喇叭 / 警笛 | 按住 R + ↑ |
| 载具 | 炮塔开火 / 装车炸弹 | A + B |
| 载具 | 下车 | L |
| 载具 | 开始 / 取消载具支线 | L + R |
| 通用 | 切武器 / 暂停 | Select / Start |

来源：https://www.igrandtheftauto.com/gtagba/controls （附官方说明书截图）

### 2.2 操控模型对比：方向控制 vs 坦克操控

| 模型 | 说明 | 出现在 | 优点 | 缺点 |
| --- | --- | --- | --- | --- |
| **绝对方向（屏幕方向）** | 按哪个方向就往屏幕哪个方向走 | GTA Advance 步行（十字键上 = 北） | 上手快，适合手柄 / 摇杆 | 车辆用这种控制会很“飘”、没有惯性 |
| **坦克操控（相对方向）** | 左右 = 原地旋转，上下 = 前进后退 | GTA 1/2 的步行和驾驶 | 车辆物理感强 | 步行瞄准难；gta.wiki 明确指出“坦克操控 + 镜头不能旋转”让导航和瞄准都很困难 |
| **车辆：左右 = 转方向盘** | 左右只控制前轮转角，必须有速度才会转向 | GTA Advance / GTA 1/2 驾驶 | 真实，可以做漂移 | 车头朝下时左右键与屏幕方向相反，需要适应 |

来源：俯视角镜头与坦克操控评论见 https://gta.wiki/w/Top-Down_Perspective

【设计建议】
- **步行**：默认绝对方向（WASD / 左摇杆），**鼠标或右摇杆独立瞄准**（双摇杆射击）；另提供“按住锁定朝向平移”，对应原作的 R 键 Strafe。
- **驾驶**：方向盘式（左右 = 转向），必须有速度才能转；提供“经典坦克模式”开关给怀旧玩家。
- **手刹**：在手刹期间大幅降低后轮侧向摩擦（可以甩尾、原地 donut）。StrategyWiki 的描述是：手刹锁死后轮，便于过急弯，也能甩尾、烧胎、原地转圈。
- **跳车**：原作允许**高速行驶中直接下车**（不用停车），弃车后车辆会继续滑行——这是很有 GTA 味道的细节。
- **自动翻越**：原作步行时撞到汽车会自动翻过去，不需要按跳跃键（StrategyWiki）。
- 冲刺有耐力条，可作为成长项（原作通过 Paramedic 支线解锁无限冲刺）。

### 2.3 射击
- 原作：朝人物面朝方向射击，按住 A 连发；配合 Strafe 平移躲子弹。
- 载具内：特定载具可以用炮塔（A+B）；车炸弹通过 Select 切换后引爆。
- 【设计建议】MVP 只做 拳头 + 手枪 + 冲锋枪 三档，弹药、伤害数据驱动（Resource）。

---

## 3. 动态镜头机制

### 3.1 原作事实
- GTA 1/2（说明书中叫 “OG Cam”）：镜头在玩家正上方，**高度随移动状态和速度变化**——步行时镜头拉近、视野小；上车后镜头升高，**车速越快升得越高**（gta.wiki）。
- 缺点：俯视角前方视野有限，高速时很难提前看到路况（gta.wiki 原文）。在 GTA 1/2 中这是固定的自动行为。
- GTA Advance：GameSpot 评测批评驾驶时镜头“拉得不够远”（Wikipedia 转引）。
- 镜头**不旋转**，始终北朝上。

来源：https://gta.wiki/w/Top-Down_Perspective 、https://en.wikipedia.org/wiki/Grand_Theft_Auto_Advance

### 3.2 【设计建议】现代复刻版镜头参数

| 机制 | 实现要点 | 建议初值 |
| --- | --- | --- |
| **速度缩放 Zoom** | `zoom = lerp(zoom_slow, zoom_fast, smoothstep(0, max_speed, speed))`，再用指数平滑 `zoom = zoom.lerp(target, 1 - exp(-k*dt))` | 步行 zoom 1.0；车辆静止 0.85；极速 0.55（Godot 中 zoom 越小视野越大） |
| **行驶方向前瞻 Look-ahead** | 镜头目标 = 角色位置 + `velocity * look_ahead_time`，并用 `limit_length(max_offset)` 限制最大偏移 | 0.3–0.4 s，最大偏移约屏幕高度的 30% |
| **步行 / 车内切换** | 上下车时不要瞬切，用 0.4–0.6 s 的 Tween 过渡 zoom 和偏移 | — |
| **瞄准偏移** | 步行时镜头朝鼠标方向偏移 20–30% | — |
| **冲击抖动** | 撞车、爆炸时按冲量大小做 trauma 抖动 | — |
| **不旋转** | 保持北朝上：小地图、Sprite-Stack 渲染和 Y-Sort 都会简单很多 | — |

> 吸取 GBA 版的教训：**高速时前瞻 + 缩放必须够大**，保证车头前方至少能看到 1.5–2 个街区。Godot 实现见 `02-godot4-sprite-stacking-tech.md` §6.4。

---

## 4. 地图与城市场景结构

### 4.1 GTA Advance 的 Liberty City
- **三岛结构**：Portland（工业 / 红灯区 / 唐人街，起始岛）→ Staunton Island（商业中心）→ Shoreside Vale（机场 / 住宅 / 水坝）。剧情推进时逐岛解锁（StrategyWiki 任务表按三岛分组）。
- **道路网格**：街道布局与 GTA III 基本一致，但**没有弯道**（2D GTA 惯例），没有高架轻轨和地铁；Portland 比 GTA III 版更大，Shoreside 街区更密集（gta.wiki）。
- **高度简化**：GBA 版“没有高度差”——Porter 隧道直接接到上方停车场，Cochrane 水坝改成普通桥，自然拱桥改成平地；用“**颜色更深的路面**”来暗示高度（gta.wiki）。
- **地标替换**：大量 GTA III 地标被换成通用建筑或空地（例如 Kenji 赌场 → Pachinko World），为了让俯视角能看清，墓地等区域的尺寸被重新调整（gta.wiki）。
- **功能建筑**：每座岛 1 个 Pay 'n' Spray；岛内有 Ammu-Nation、医院、警局、消防站（会刷出对应的特种车辆，例如消防车）。
- **桥梁**：Callahan Bridge 是唯一做了细节的桥（gta.wiki）。

来源：<https://gta.wiki/w/Liberty_City_(3D_Universe)/Liberty_City_in_GTA_Advance>

### 4.2 GTA 1 的世界构造（技术启发）
原始设计文档提到：编辑器是“在网格上放方块”的网格编辑器，每关一张网格，世界规模可能达到 **256×256×6 个方块**（Wikipedia 转引设计文档）。这与 **LDtk IntGrid + Sprite-Stack 建筑块** 的思路高度吻合：平面用网格描述，高度用层叠来表现。

### 4.3 【设计建议】Demo 城市“一个街区样板”

```
 ┌─────────── 河 / 海（边界）───────────┐
 │ [码头仓库区]   │ 主干道(双向4车道)  │ [商业区·高楼]   │
 │  小巷 ─┐      │ ══════╬══════      │   停车场         │
 │  刷车点 │      │  十字路口+红绿灯    │  喷漆店(消星)    │
 │ [住宅区]       │ 次干道(双向2车道)  │ [安全屋·存档]   │
 └──── 桥（解锁第二区）─────────────────────┘
```

- **网格单位**：建议 16 px 瓦片，一个车道宽 = 2 瓦片（32 px），人行道 1 瓦片；街区边长 12–16 瓦片。
- **道路层级**：主干道（4 车道，交通密集，警车巡逻）/ 次干道（2 车道）/ 小巷（单车道，无交通，适合甩警察）。
- **十字路口**：主干道交叉口放红绿灯；次干道用让行规则。
- **刷车 / 刷人区域**：按区域类型配置“车辆池”和“行人池”（商业区跑车多、工业区货车多、住宅区行人多），只在**镜头外的环形区域**生成、远离后回收（GTA 惯例；GTA Advance 攻略也提到：弃车后车辆在视野外不会停止，车炸弹车辆离太远会被“清出内存”——说明原作按距离回收实体）。
- **地标**：每个区至少 1 个高辨识度 Sprite-Stack 地标（塔楼、霓虹招牌、桥），方便玩家认路。

---

## 5. UI / HUD 设计

### 5.1 GTA Advance HUD 元素（事实）
- **雷达（小地图）**：GTA III 时代起取代 GTA 1/2 的方位指针；GTA Advance 中安全屋在地图上以**粉色点**标示（gta.wiki Safehouses 条目），任务目标同样以标点呈现。
- **通缉等级**：6 星。GTA SA 之后的作品只有被通缉时才显示星，但 GTA Advance **一直显示**（gta.wiki HUD 条目）。
- **血量、护甲、当前武器 / 弹药、金钱**。
- **时间 / 车速**：步行时显示 24 小时制时间；**上车后时间位置改为显示车速（mph）**——这是 GTA Advance 独有的设计（gta.wiki HUD 条目）。
- **传呼机（Pager）**：角色传达信息时在 HUD 显示传呼机图标，文字显示在图标右侧（Grand Theft Wiki）。
- **剧情文本**：手绘头像 + 文字对话框（Wikipedia）。
- GTA 1/2 用的是指向关键地点的**方位指针（Location Compass）**，GTA III 起才改为雷达（gta.wiki HUD 条目）。GTA 2 的 HUD 还会显示帮派声望。
- GTA 2 的通缉“头像”在**警察知道你位置时会抖动**，相当于可见性指示（gta.wiki）。

来源：https://gta.wiki/w/Heads-Up_Display 、https://www.grandtheftwiki.com/Pager 、https://www.grandtheftwiki.com/Category:Features_in_GTA_Advance

### 5.2 GBA 240×160 屏幕限制
- GBA 屏幕为 **240×160 像素反射式 TFT**（3:2）（Wikipedia – Game Boy Advance：https://en.wikipedia.org/wiki/Game_Boy_Advance ）。
- 硬件精灵（OAM）最多 **128 个**、单个最大 64×64，支持 16 色×16 组 或 256 色调色板，带仿射旋转 / 缩放（gbadoc：https://gbadev.net/gbadoc/sprites.html ）。这也解释了原作为什么能做“车辆任意角度旋转”，同时 HUD 必须非常精简。

### 5.3 【设计建议】现代分辨率适配

| 项 | 建议 |
| --- | --- |
| 基础渲染分辨率 | **480×270**（16:9，约为 GBA 宽度 2 倍）或 **320×180**；Godot 设置 `display/window/stretch/mode = viewport`、`scale_mode = integer`，整数倍放大到 1080p / 1440p / 4K |
| 复古滤镜模式 | 可选 “GBA 模式”：内部 240×160 加黑边，给怀旧玩家 |
| HUD 布局 | 左下：雷达（圆形，约 64–72 px，北朝上，任务箭头贴在雷达边缘）；右上：武器图标 + 弹药、金钱、血 / 甲条、通缉星；中下：传呼机 / 字幕条；车内把时间换成车速（致敬原作） |
| 任务箭头 | 目标在雷达范围外时，在雷达**边缘**显示方向箭头；任务点在世界中用脉冲圆圈 |
| 通缉星 | 常驻显示（致敬 GTA Advance）；“被目击”时星星闪烁或抖动（借鉴 GTA 2） |
| 字体 | 像素字体需要支持中文（例如 Fusion Pixel / 方正像素系列，注意授权，另行查证） |
| UI 层 | 独立 `CanvasLayer`，不受 Camera2D 缩放影响 |

---

## 6. 警星通缉系统

### 6.1 GTA Advance 6 星梯度（gta.wiki）

| 星级 | 警方反应 |
| --- | --- |
| ★1 | 警察徒步追捕、用拳头攻击；附近警察会加入。**一段时间后会自动消星** |
| ★2 | 警察主动搜索玩家；此后刷出的警察**会开枪**；警车积极追击（瞄准或击杀执法人员直接 2 星） |
| ★3 | 警车更激进、全速追击，主干道偶尔**设路障** |
| ★4 | SWAT 坐 SWAT Van 出动（Uzi） |
| ★5 | FBI 坐 FBI 车支援（突击步枪） |
| ★6 | 军队出动（突击步枪 + 手雷；Barracks OL 军卡和坦克） |

**上星条件**：公共场所开枪 / 爆炸；在警察附近触发车辆警报、抢车、开火；当着警察的面攻击平民；攻击警察；撞警车。
**消星方式**：拾取警察贿赂（Police Bribe）、Pay 'n' Spray 喷漆、完成任务。
**被捕（Busted）**：任务失败 → 送到最近警局 → 没收全部武器并扣 $1,000。
**按岛设星级上限**：只解锁 Portland 时最多 4 星；解锁 Staunton Island（*Show the Money* 后）可到 5 星；解锁 Shoreside Vale（*Bad Pimpin'* 后）才会出现 6 星。

来源：https://gta.wiki/w/Wanted_Level_in_GTA_Advance

### 6.2 GTA 2 的 6 头像梯度（对照，gta.wiki）
- 1 头：派 1 辆警车去最后已知位置查看，找不到玩家就撤走并消星；**只有 1 头时躲起来就能消星**。
- 2 头：不会自动消失；最多 2 辆警车。
- 3 头：路障 + 装甲警察；警车会把玩家逼出马路。
- 4 头：SWAT 装甲车（每车 4 人）。
- 5 头：特工（Special Agents）的黑色车辆 + 路障。
- 6 头：军队接管（坦克路障、装甲车），平民车辆几乎消失；军车无法喷漆。
- GTA 2 消星：Max Paynt 喷漆店（**$5,000**；公共服务车辆和帮派车不能喷）、Cop Bribe（绿色美元图标，**一次清空全部通缉**，非常稀有）、完成任务或 Kill Frenzy。

来源：https://gta.wiki/w/Wanted_Level_in_GTA_2

### 6.3 喷漆与贿赂星的历代差异
| 作品 | 喷漆价格 | 贿赂星效果 |
| --- | --- | --- |
| GTA 1 | — | 旋转金币，**清空**全部通缉（最高 4 头） |
| GTA 2 | Max Paynt $5,000 | 绿色美元图标，**清空**全部通缉 |
| GTA III / **GTA Advance** | Pay 'n' Spray **$1,000** | GTA III 起为警徽星形状，每个**减 1 星**；已经在场的高级警力（SWAT / FBI）会继续追，但不再增援 |

来源：Pay 'n' Spray 价格表 https://gta.wiki/w/Pay_%27n%27_Spray （列出 GTA Advance: $1,000）；贿赂 https://www.grandtheftwiki.com/Police_Bribe ；GTA 1 通缉 https://www.grandtheftwiki.com/Wanted_Level_in_GTA_1
> 注：Grand Theft Wiki 关于贿赂“减 1 星”的描述覆盖 GTA III 到 VCS，GTA Advance 属同一时期的 3D 宇宙作品，但页面没有单独点名 GBA 版，Demo 可以自行决定数值。

### 6.4 【设计建议】Demo 通缉系统数据模型

```text
heat（热度值 0–600）→ stars = floor(heat / 100)，上限受“区域解锁”约束（借鉴按岛设上限）
犯罪事件 → heat += 权重 × 目击系数（附近有警察视线：×1.0；无人目击：×0~0.3）
“被看见”状态：任一警察视线内 → HUD 星星闪烁；离开视线 N 秒 → 进入“搜索”状态
★1 且未被看见 X 秒 → 自动消星（GTA Advance / GTA 2 都有）
消星：喷漆店（花钱，警车 / 特种车不能喷）/ 贿赂星（-1★）/ 完成任务（清零）
```

| 星级 | 刷出单位 | AI 行为（MVP 可实现） |
| --- | --- | --- |
| 1 | 徒步警察 | 追上后近战 / 逮捕；短时间内看不到玩家就放弃 |
| 2 | +警车 ×2 | 追击：预测玩家位置并转向；会开枪 |
| 3 | +路障 | 在玩家前方路口生成路障（警车横停 + 警察） |
| 4+ | SWAT 车 | Demo 可以先不做，留数据接口 |

**逮捕判定**：玩家步行且被警察近身 N 秒，或车辆速度约等于 0 且被警车包夹 → Busted。

---

## 7. 对 Demo 的关键启示（小结）
1. **结构**：任务 → 驾驶 → 执行 → 通缉 → 消星 → 奖励 / 存档；“完成任务清空通缉”让循环收尾干净。
2. **手感**：方向盘式驾驶 + 手刹漂移 + 高速跳车；步行用绝对方向 + 独立瞄准。
3. **镜头**：速度缩放 + 前瞻偏移要比 GBA 原版更激进；镜头不旋转。
4. **城市**：网格化道路（无弯道）、三区逐步解锁、每区配功能建筑（喷漆店 / 安全屋 / 武器店）。
5. **HUD**：雷达 + 边缘任务箭头 + 常驻通缉星 + 车内显示车速 + 传呼机式文字。
6. **通缉**：分级 AI + 区域上限 + 三种消星手段，数据驱动便于调参。
