# 01 · 世界观与地图 / LDtk 关卡规格

> v0.1 MVP · 16×16 px 瓦片 · 地图 80×80 tiles = 1280×1280 px = 160×160 m · 坐标单位默认 **tile（x, y）**，左上角为 (0,0)

---

## 1. 世界观基调

### 1.1 设定

- **城市**：虚构美国东海岸港口城市「湾岸市 Bayport」，**1998 年夏末**。
- **区域**：「港湾西区 Harbor West」——老码头 + 旧商业街混合区。集装箱、生锈龙门吊、红砖仓库、霓虹招牌的小餐馆、投币电话亭、黄色出租车与黑白警车。
- **氛围**：GBA《GTA Advance》式的紧凑街区与黑色幽默。港口贸易萎缩，走私"黑货"在仓库与废车场之间流动；警局就在主街路口，抬头不见低头见。
- **玩家**：无名的码头跑腿人，给仓库老板「老麦 Old Mack」跑活（MVP 只出现在任务提示条文字中）。

### 1.2 视觉基调（交美术）

| 项 | 要求 |
|----|------|
| 色彩 | 高饱和、高对比，GBA 风格；冷色地面（沥青蓝灰、海水蓝）+ 暖色强调（出租车黄、警灯红蓝、霓虹粉、火焰橙） |
| 时间 | 固定"黄昏前"暖光：整体偏暖，阴影偏紫蓝 |
| 轮廓 | 立体物件统一 1 px 深色描边（`#141018`），地面瓦片不描边 |
| 可读性 | 道路、人行道、小巷、停车场、草地 5 种地表在 zoom 0.75 下一眼可辨 |
| 地标辨识 | 每个地标有独特主色 + 屋顶标识（仓库红砖+白色编号、快喷车坊粉色喷枪招牌、加油站绿白顶棚、警局蓝顶白星） |

### 1.3 推荐主调色（32 色调色板中的关键色）

| 用途 | Hex | 用途 | Hex |
|------|-----|------|-----|
| 描边/最暗 | `#141018` | 沥青路面 | `#3B3D4A` |
| 人行道 | `#8A8F9E` | 车道白线 | `#E8E8E0` |
| 中心黄线 | `#E8C040` | 海水深 / 浅 | `#2A5C8A` / `#3F86B8` |
| 草地 | `#4F7A3A` | 红砖仓库 | `#9C4A3A` |
| 出租车黄 | `#F2C230` | 警车深蓝 | `#1D2B53` |
| 肌肉车红 | `#C8323C` | 货车米白 | `#D8D4C8` |
| 霓虹粉 | `#FF5FA2` | 火焰橙 | `#FF8A20` |
| 烟雾灰 | `#A0A0A0` | 警灯红 / 蓝 | `#FF3040` / `#3070FF` |

---

## 2. 街区布局（80×80 tiles）

### 2.1 ASCII 布局图（1 字符 = 1 tile，可直接对照 LDtk 网格涂刷）

> 生成脚本：`docs/design-notes/gen_map.py`。顶部两行是 x 坐标十位/个位，左侧是 y 坐标。

```text
    00000000001111111111222222222233333333334444444444555555555566666666667777777777
    01234567890123456789012345678901234567890123456789012345678901234567890123456789
00  ################################################################################
01  ################################################################################
02  ################################################################################
03  ################################################################################
04  ####,....,,,,,,,,,,,,,,,,,,,,,,,,,,,........,,,,,,,,,,,,,,,,,,,,,,,,,,,....,####
05  ####........................................................................####
06  ####........................................................................####
07  ####........................................................................####
08  ####........................................................................####
09  ####,....,,,,,,,,,,,,,,,,,,,,,,,,,,,........,,,,,,,,,,,,,,,,,,,,,,,,,,,....,####
10  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,ffffffffffBBBBBBBBssssBB,....,####
11  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,fXXXXXXXXfBBBBBBBBssssBB,....,####
12  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,XXXXXXXXXfBBBBBBBBssssBB,....,####
13  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,XXXXDDDXXfBBBBBBBBSSSSBB,....,####
14  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,fXXXDDDXXfBBBBBBBBSSSSBB,....,####
15  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,fXXXDDDXXfBBBBBBBBSSSSBB,....,####
16  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,fXXXXXXXXfBBBBBBBBBBBBBB,....,####
17  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,ffffXXffffBBBBBBBBBBBBBB,....,####
18  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,::::::::::::::::::::::::,....,####
19  ####,....,BBBBBBBB::BBBBBBBBBBBBBB,,........,,::::::::::::::::::::::::,....,####
20  ####,....,BBBBBBBB::BBBBPPPPPPPP%%,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
21  ####,....,BBBBBBBB::BBBBPPPPPPPP%%,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
22  ####,....,%%LLLLLLLLLLLLPPPPPPPP%%,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
23  ####,....,%%LLLLLLLLLLLLPPPPPPPP%%,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
24  ####,....,%%LLLLLLLLLLLLPPPPPPPP%%,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
25  ####,....,%%LLLLLLLLLLLLPPPPPPPP%%,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
26  ####,....,%%LLLLLLLLLLLLLLLLLLLLLL,,........,,BBBB%%CCCC%%BBBBBBBBBBBB,....,####
27  ####,....,%%LLLLLLLLLLLLLLLLLLLLLL,,........,,BBBB%%CCCC%%BBBBBBBBBBBB,....,####
28  ####,....,%%LLLLLLLLLLLLLLLLLLLLLL,,........,,BBBB%%CCCC%%BBBBBBBBBBBB,....,####
29  ####,....,%%LLLLLLLLLLLLLLLLLLLLLL,,........,,BBBB%%%%%%%%BBBBBBBBBBBB,....,####
30  ####,....,,,,,,,,,,,,,,,,,,,,,,,,,,,........,,,,,,,,,,,,,,,,,,,,,,,,,,,....,####
31  ####,....,,,,,,,,,,,,,,,,,,,,,,,,,,,........,,,,,,,,,,,,,,,,,,,,,,,,,,,....,####
32  ####........................................................................####
33  ####........................................................................####
34  ####..................................oooo..................................####
35  ####..................................oooo..................................####
36  ####..................................oooo..................................####
37  ####..................................oooo..................................####
38  ####........................................................................####
39  ####........................................................................####
40  ####,....,,,,,,,,,,,,,,,,,,,,,,,,,,,........,,,,,,,,,,,,,,,,,,,,,,,,,,,....,####
41  ####,....,,,,,,,,,,,,,,,,,,,,,,,,,,,........,,,,,,,,,,,,,,,,,,,,,,,,,,,....,####
42  ####,....,LLLLLLLLLLLLLLLL%%BB::BB,,........,,BBBBBBBBBBBBggggggggGGGg,....,####
43  ####,....,LLLLLLLLLLLLLLLLT%BB::BB,,........,,BBBBBBBBBBBBggggggggGGGg,....,####
44  ####,....,LLLLLLLLLLkkkkkk%%BB::BB,,........,,BBBBBBBBBBBBggnnnngggggg,....,####
45  ####,....,LLLcccLLLLLLLLLL%%BB::BB,,........,,BBBBBBBBBBBBggnnnngggggg,....,####
46  ####,....,LLLcccLLLLLLLLLL%%BB::BB,,........,,BBBBBBBBBBBBggnnnngggggg,....,####
47  ####,....,LLLLLLLLLLLLLLLL%%BB::BB,,........,,BBBBBBBBBBBBgggggggggggg,....,####
48  ####,....,LLLLLLLLLLcccLLL%%BB::BB,,........,,BBBBBBBBBBBBbbgggggggggg,....,####
49  ####,....,LLLLLLLLLLcccLLL%%BB::BB,,........,,BBBBBBBBBBBBbbgggggggggg,....,####
50  ####,....,LLkkkkkkLLLLLLLL%%BB::BB,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
51  ####,....,LLLLLLLLLLLLLLLL%%BB::BB,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
52  ####,....,BBBBBBBBBBBBBBBBBBBB::BB,,........,,::::::::dd::::::::::::::,....,####
53  ####,....,BBBBBBBBBBBBBBBBBBBB::BB,,........,,::::::::::::::::dd::::::,....,####
54  ####,....,BBBBBBBBBBBBBBBBBBBB::BB,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
55  ####,....,BBBBBBBBBBBBBBBBBBBB::BB,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
56  ####,....,BBBBBBBBBBBBBBBBHHH%::BB,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
57  ####,....,BBBBBBBBBBBBBBBBHHH%::BB,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
58  ####,....,BBBBBBBBBBBBBBBBHHH%::BB,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
59  ####,....,BBBBBBBBBBBBBBBB%%%%::BB,,........,,BBBBBBBBBBBBBBBBBBBBBBBB,....,####
60  ####,....,,,,,,,,,,,,,,,,,,@,,,,,,,,........,,,,,,,,,,,,,,,,,,,,,,,,,,,....,####
61  ####........................................................................####
62  ####........................................................................####
63  ####........................................................................####
64  ####........................................................................####
65  ####,....,,,,,,,,,,,,,,,,,,,,,,,,,,,........,,,,,,,,,,,,,,,,,,,,,,,,,,,....,####
66  ####________WWWWWWWW________________________________________________________####
67  ####________WWWWWWWW________________cccccc__________________________________####
68  ####________WWWWWWWWM_vv____________cccccc__________________________________####
69  ####________WWWWWWWW__________cccccc________________________________________####
70  ####________WWWWWWWW__________cccccc________________________________________####
71  ####eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee####
72  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~====~~~~~~~~====~~~~~~~~~~~~~~
73  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~====~~~~~~~~====~~~~~~~~~~~~~~
74  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~====~~~~~~~~====~~~~~~~~~~~~~~
75  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~====~~~~~~~~====~~~~~~~~~~~~~~
76  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~====~~~~~~~~====~~~~~~~~~~~~~~
77  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~====~~~~~~~~====~~~~~~~~~~~~~~
78  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
79  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
```

### 2.2 图例 → IntGrid 映射

| 字符 | 含义 | `Collision` IntGrid 值 | 备注 |
|------|------|------------------------|------|
| `#` | 地图边界高墙 / 高架桥墙 | 1 `SOLID` | 北侧为高架桥墙，东西为围墙 |
| `~` | 海水 | 2 `WATER` | 不可进入（不做游泳） |
| `=` | 栈桥（装饰） | 2 `WATER` | 仅视觉，被护边挡住不可到达 |
| `e` | 码头护边（矮墩+铁链） | 3 `BARRIER_LOW` | 挡车挡人，不挡视线 |
| `.` | 车道（沥青） | 4 `ROAD` | NPC 交通只走这里 |
| `,` | 人行道 | 5 `SIDEWALK` | 车可开上（无路沿碰撞），行人主要活动区 |
| `:` | 小巷 | 6 `ALLEY` | 宽 2 tiles = 32 px，NPC 交通不走；可抄近道 |
| `L` | 停车场 / 警局停车场 | 7 `LOT` | 可驾驶，无交通 |
| `_` | 码头作业区水泥地 | 7 `LOT` | — |
| `g` | 加油站场地 | 7 `LOT` | — |
| `n` | 加油站顶棚（下方可通行） | 7 `LOT` | 顶棚属于 Overhead 层，绘制在车辆之上，玩家在下方时顶棚半透明 60% |
| `X` | 废车场院子 | 7 `LOT` | — |
| `D` | 交货区（3×3） | 7 `LOT` | 叠加 `MissionTarget` 实体 |
| `s` | 快喷车坊停车坪（4×3） | 7 `LOT` | 叠加 `SprayShop` 实体 |
| `%` | 草地 / 空地 | 8 `GRASS` | 车辆抓地 ×0.7、极速 ×0.8 |
| `o` | 喷泉环岛中心岛 | 1 `SOLID` | 上放 `prop_fountain` |
| `B` | 通用建筑 | 1 `SOLID` | 用通用建筑模块拼满，见 §3.3 |
| `P` | 港湾西区警局 | 1 `SOLID` | `LM_POLICE` |
| `W` | 老码头仓库 | 1 `SOLID` | `LM_WAREHOUSE` |
| `S` | 快喷车坊建筑 | 1 `SOLID` | `LM_SPRAY` |
| `G` | 加油站便利店 | 1 `SOLID` | `LM_GAS` |
| `C` | 港湾诊所 | 1 `SOLID` | Wasted 复活点 |
| `H` | 安全屋 | 1 `SOLID` | — |
| `f` | 废车场铁丝网围栏 | 1 `SOLID` | 视觉用 `prop_fence_seg` 堆叠道具 |
| `c` | 集装箱（每 3×1 tile 一个） | 下层 7 `LOT` | 碰撞由道具场景自带，IntGrid 不重复涂 |
| `k` | 混凝土隔离墩（每 2×1 tile 一个） | 下层 7 `LOT` | 掩体，道具自带碰撞 |
| `b` | 红色爆炸油桶（2×2 tile 内 4 个） | 下层 7 `LOT` | 可破坏，道具自带碰撞 |
| `d` | 垃圾箱（2×1 tile） | 下层 6 `ALLEY` | 故意卡住半条小巷 |
| `T` | 投币电话亭（《街头狂欢》触发） | 下层 8 `GRASS` | `MissionTrigger` |
| `M` | 仓库侧门（《限时黑货递送》触发） | 下层 7 `LOT` | `MissionTrigger` |
| `v` | 任务货车出生位 | 下层 7 `LOT` | `CarSpawn(van, mission_only)` |
| `@` | 玩家出生点（安全屋门口） | 下层 5 `SIDEWALK` | `PlayerSpawn` |

**碰撞来源规则**：静态不可破坏环境（建筑、围墙、围栏、水、护边、环岛）碰撞来自 IntGrid；可交互/可破坏/会移动的道具（油桶、集装箱、垃圾箱、隔离墩、路灯、电话亭、加油机）碰撞来自道具场景自带 `CollisionShape2D`，**IntGrid 不重复涂 SOLID**。

### 2.3 道路系统

| 道路 | 范围（tile） | 截面 | 车道 | 限速（NPC） |
|------|-------------|------|------|-------------|
| 码头大道 Pier Ave（南北主干道） | x 34–45，y 4–65 | 人行道 2 + 车道 8 + 人行道 2 = 12 | 双向 4 车道（每向 2 条，车道宽 2 tiles） | 140 px/s |
| 港湾街 Harbor St（东西主干道） | y 30–41，x 4–75 | 同上 12 | 双向 4 车道 | 140 px/s |
| 北环路 | y 4–9 | 人行道 1 + 车道 4 + 人行道 1 = 6 | 双向 2 车道 | 120 px/s |
| 西环路 / 东环路 | x 4–9 / x 70–75 | 同上 6 | 双向 2 车道 | 120 px/s |
| 码头路（南） | y 60–65 | 同上 6 | 双向 2 车道 | 120 px/s |
| 喷泉环岛 Fountain Circle | 主干道交汇 x 34–45，y 30–41，中心岛 x 38–41，y 34–37 | — | 逆时针单向环行（靠右行驶） | 80 px/s |
| 小巷 ×4 | 见下表 | 2 tiles | 无交通 | — |

- **靠右行驶**：南行车道在道路西半侧，北行在东半侧；东行在南半侧，西行在北半侧。
- 车道宽 2 tiles（32 px）：`cruiser`（宽 16 px）并排两辆可占满一向车道。

| 小巷 | 范围（tile） | 连接 | 设计意图 |
|------|-------------|------|----------|
| 警局后巷 | x 18–19，y 10–21 | 北环路 ↔ 警局停车场 | 风险捷径：穿过警局停车场 |
| 废车场横巷 | y 18–19，x 46–69 | 码头大道 ↔ 东环路，北侧开口进废车场 | 交货点后门 |
| 停车场纵巷 | x 30–31，y 42–59 | 港湾街 ↔ 码头路 | 从集装箱停车场直通安全屋 |
| 加油站后巷 | y 52–53，x 46–69 | 码头大道 ↔ 东环路 | 两个垃圾箱交错卡住半条巷，剩余通道宽 1 tile（16 px）：`compact` 可顺畅通过，`taxi`/`muscle`/`cruiser` 需对准，`van` **必然卡住**；甩警车利器 |

### 2.4 街区功能分区

| 区块 | 范围（tile） | 内容 |
|------|-------------|------|
| 西北区（警局区） | x 10–33，y 10–29 | 警局 `P`、警局停车场 `L`（停 2 辆 `cruiser`）、警局后巷、通用建筑 |
| 东北区（废车场区） | x 46–69，y 10–29 | 北岸废车场（交货点）、快喷车坊、港湾诊所、废车场横巷 |
| 西南区（集装箱停车场） | x 10–33，y 42–59 | 掩体区：集装箱 ×4、隔离墩 ×6；电话亭；纵巷；安全屋 |
| 东南区（加油站区） | x 46–69，y 42–59 | 海风加油站（顶棚、便利店、4 台加油机、4 个爆炸油桶）、加油站后巷 |
| 码头作业区 | x 4–75，y 66–71 | 老码头仓库、集装箱 ×8、栈桥（装饰）、护边 |
| 中心 | x 34–45，y 30–41 | 喷泉环岛 |

### 2.5 地标与关键点坐标

| ID / 名称 | 字符 | 建筑占地（tile） | 像素占地 | 关键点 |
|-----------|------|------------------|----------|--------|
| `LM_WAREHOUSE` 老码头仓库 | `W` | x 12–19，y 66–70（8×5） | 128×80 | 侧门触发点 `M`(20,68)；任务货车 `v`(22–23,68) |
| `LM_SPRAY` 快喷车坊 | `S` | x 64–67，y 13–15（4×3） | 64×48 | 停车坪 `s` x 64–67，y 10–12（朝北接北环路） |
| `LM_GAS` 海风加油站 | `G` `n` `g` `b` | 便利店 x 66–68，y 42–43（3×2）；顶棚 x 60–63，y 44–46（4×3）；场地 x 58–69，y 42–49 | 店 48×32 / 棚 64×48 | 油桶 x 58–59，y 48–49；加油机 4 台位于顶棚下 |
| `LM_POLICE` 港湾西区警局 | `P` | x 24–31，y 20–25（8×6） | 128×96 | 门前停车场 y 26–29；`cruiser` 停车位 (14,24)、(18,24) |
| `LM_FOUNTAIN` 喷泉环岛 | `o` | x 38–41，y 34–37（4×4） | 64×64 | 中心地标，路口辨识 |
| 北岸废车场 | `X` `D` | 院子 x 46–55，y 10–17；入口 x 46 y 12–13（西）与 x 50–51 y 17（南） | — | 交货区 `D` x 50–52，y 13–15，中心 (51,14) |
| 港湾诊所 | `C` | x 52–55，y 26–28（4×3） | 64×48 | Wasted 复活点 (53,29) |
| 安全屋 | `H` | x 26–28，y 56–58（3×3） | 48×48 | 玩家出生点 `@`(27,60) |
| 投币电话亭 | `T` | (26,43) | 12×12 道具 | 《街头狂欢》触发 |

**关键路线长度（供任务/数值校验）**：

| 路线 | 曼哈顿近似 | 像素 | `van` 极速 160 px/s 理想耗时 |
|------|-----------|------|------------------------------|
| 仓库侧门 M → 交货区 D（码头路→码头大道→西入口） | ≈ 87 tiles | ≈ 1390 px | ≈ 9 s（含转弯实测约 15 s） |
| 仓库 → 快喷车坊停车坪 | ≈ 100 tiles | ≈ 1600 px | ≈ 10 s（实测约 17 s） |
| 警局停车场 → 码头大道/港湾街路口 | ≈ 10 tiles | ≈ 160 px | 警车出警极快 |

> 路线天然短，所以示例任务通过"带星不能交货"+ 2★ 追逐来拉长体验（见 03 文档）。

---

## 3. LDtk 关卡制作规格

### 3.1 项目设置

| 项 | 值 |
|----|----|
| LDtk 版本 | 1.5.x |
| 项目文件 | `levels/harbor_west.ldtk`（与 Godot 工程同仓，路径 `res://levels/harbor_west.ldtk`） |
| 默认网格 | 16 px |
| World 布局 | `Free`（MVP 只有 1 个 Level） |
| Level | `HarborWest`，1280×1280 px（80×80） |
| 外部文件 | 关闭 "Save levels to separate files"（单 Level 无需拆分） |
| Godot 导入 | 推荐社区插件 *godot-ldtk-importer*（Godot 4 版，导入为场景）；若插件与团队 Godot 版本不兼容，则自研 JSON 解析器读取同一套图层/字段约定（约定不变） |

### 3.2 Tileset

| Tileset | 文件 | 尺寸 | 内容 |
|---------|------|------|------|
| `TS_Ground` | `assets/tilesets/ts_harbor_ground_16.png` | 256×256（16×16 个瓦片） | 沥青、人行道（含 16 向 Blob 路沿过渡）、小巷污渍地、停车场水泥、码头水泥、草地、海水（4 帧动画排在同一行）、护边、栈桥木板、井盖 |
| `TS_Markings` | `assets/tilesets/ts_harbor_markings_16.png` | 128×128（8×8 个瓦片，透明底） | 白色虚线、实线、黄色双实线、斑马线、停车位线、停止线、箭头、环岛导流线 |

### 3.3 图层结构（LDtk 图层面板自上而下 = 渲染自上而下）

| # | 图层名 | 类型 | 运行时用途 | Godot 节点 / z_index |
|---|--------|------|-----------|----------------------|
| 1 | `Entities` | Entity | 玩法实体（出生点、触发器、拾取物、刷怪点） | 实例化为对应场景 |
| 2 | `RoadGraph` | Entity | `RoadWaypoint` 有向图（编辑器可见，运行时不渲染） | 构建 `RoadGraph` 资源 |
| 3 | `Props` | Entity | Sprite-Stacking 道具（路灯、油桶、集装箱等） | `World/YSort`，z 0 |
| 4 | `BuildingFootprint` | Entity | `Building` 实体（可缩放矩形，对齐网格） | `World/YSort`（或烘焙），z 0；`Overhead` 型建筑 z 5 |
| 5 | `Collision` | IntGrid | 碰撞 + 地表类型 | `TileMapLayer` 隐藏 + 生成静态碰撞体；地表查询表 |
| 6 | `RoadMarkings` | Tiles（`TS_Markings`） | 道路标线 | z −19 |
| 7 | `Ground` | Tiles（`TS_Ground`），可用 Auto-layer 规则由 `Collision` 自动生成 | 地面 | z −20 |

运行时额外层（非 LDtk）：胎痕/弹孔/焦痕贴花 z −18；特效 z 10；HUD 为 `CanvasLayer`。

### 3.4 `Collision` IntGrid 值定义

| 值 | 标识 | 编辑器颜色 | 角色可走 | 车辆可开 | 挡子弹 | 挡视线（警察 LOS） | 地表修正 |
|----|------|-----------|----------|----------|--------|-------------------|----------|
| 0 | （未涂） | — | — | — | — | — | **不允许出现**，导出校验报错 |
| 1 | `SOLID` | `#141018` | ✗ | ✗ | ✓ | ✓ | — |
| 2 | `WATER` | `#2A5C8A` | ✗ | ✗ | ✗ | ✗ | — |
| 3 | `BARRIER_LOW` | `#C0A040` | ✗ | ✗ | ✓ | ✗ | — |
| 4 | `ROAD` | `#3B3D4A` | ✓ | ✓ | ✗ | ✗ | 无 |
| 5 | `SIDEWALK` | `#8A8F9E` | ✓ | ✓ | ✗ | ✗ | 无 |
| 6 | `ALLEY` | `#5A4E46` | ✓ | ✓ | ✗ | ✗ | 无 |
| 7 | `LOT` | `#9A9890` | ✓ | ✓ | ✗ | ✗ | 无 |
| 8 | `GRASS` | `#4F7A3A` | ✓ | ✓ | ✗ | ✗ | 车辆抓地 ×0.7、极速 ×0.8 |

- 所有 80×80 格必须涂值（地图边界外圈为 `SOLID`/`WATER`）。
- 行人游走只选 `SIDEWALK`/`LOT`/`GRASS`；横穿 `ROAD` 只在斑马线附近（P1）。
- 动态刷新警察：警车选 `RoadWaypoint`，徒步警察选 `SIDEWALK` 格。

### 3.5 Entity 定义

> 命名：实体 `PascalCase`，字段 `snake_case`。角度字段 `angle_deg`：0 = 东，90 = 南，180 = 西，270 = 北（顺时针）。所有实体 pivot = 中心（0.5, 0.5），除 `Building`/区域型为左上（0, 0）。

#### 3.5.1 `Entities` 图层

| 实体 | 尺寸 | 字段（类型 = 默认值） | 说明 |
|------|------|----------------------|------|
| `PlayerSpawn` | 16×16 | `angle_deg: Int = 90`；`is_default: Bool = true` | 新游戏出生点，唯一 default |
| `RespawnPoint` | 16×16 | `kind: Enum(Hospital, PoliceStation, Safehouse)`；`angle_deg: Int = 90` | Wasted → Hospital；Busted → PoliceStation |
| `CarSpawn` | 32×16 | `vehicle_id: Enum(compact, taxi, muscle, cruiser, van)`；`angle_deg: Int = 0`；`parked: Bool = true`；`color_variant: Int = -1`（-1 随机）；`respawn_sec: Float = 60`；`locked: Bool = false`；`mission_only: Bool = false`；`mission_id: String = ""` | `mission_only` 的车只由任务生成 |
| `MissionTrigger` | 16×16 | `mission_id: String`；`trigger_radius: Int = 24`（px）；`requires_on_foot: Bool = false`；`requires_wanted_clear: Bool = true`；`marker: Enum(Ring, Phone) = Ring`；`title_key: String` | 黄色光圈（Ring）或电话亭闪光（Phone） |
| `MissionTarget` | 可缩放（网格对齐） | `mission_id: String`；`step: Int`；`require_vehicle_id: Enum(any, compact, taxi, muscle, cruiser, van) = any`；`require_wanted_clear: Bool = false`；`stop_speed: Int = 20`（px/s） | 区域内且车速 < `stop_speed` 判定到达 |
| `SprayShop` | 可缩放（64×48） | `cost: Int = 100`；`cooldown_sec: Float = 0`；`door_angle_deg: Int = 270` | 车辆在区域内且车速 < 20 px/s → 淡出修车清星 |
| `Pickup` | 16×16 | `type: Enum(cash, medkit, armor, pistol, smg)`；`amount: Int`；`respawn_sec: Float = 60` | `cash` 的 amount = 金额；武器的 amount = 弹药 |
| `PoliceSpawn` | 16×16 | `kind: Enum(Foot, Cruiser)`；`min_wanted: Int = 1`；`angle_deg: Int = 0` | 优先刷新点（主要刷新仍为动态） |
| `RoadblockPoint` | 32×32 | `angle_deg: Int`（车头朝向，路障横跨道路）；`min_wanted: Int = 3` | 3★ 时在玩家前方 320–640 px 范围选一个激活 |

#### 3.5.2 `Props` 图层

| 实体 | 字段 | 说明 |
|------|------|------|
| `Prop` | `prop_id: Enum(lamp, barrel_red, barrier_concrete, container, dumpster, gas_pump, phonebooth, fountain, fence_seg, hydrant, bollard, crate, palm)`；`angle_deg: Int = 0`（建议 0/90/180/270）；`destructible: Bool`（由 prop_id 决定默认） | 对应场景 `res://props/prop_<id>.tscn`；P1 道具可先放置，资源未到时显示占位 |

#### 3.5.3 `BuildingFootprint` 图层

| 实体 | 字段 | 说明 |
|------|------|------|
| `Building` | `building_id: Enum(warehouse, police, spray, gas_shop, gas_canopy, clinic, safehouse, shop_a, apt_a, apt_b, office_a)`；`angle_deg: Int = 0`（仅 0/90/180/270）；`overhead: Bool = false`（顶棚类 = true）；`bake: Bool = true` | 实体矩形必须与资产占地完全一致（见 05 文档），编辑器中尺寸被资产占地锁定 |

通用建筑模块（填 `B` 区）：`shop_a` 3×3、`apt_a` 4×4、`apt_b` 3×4、`office_a` 4×4 tiles；模块间缝隙 ≤ 1 tile，缝隙在 `Collision` 中仍涂 `SOLID`，`Ground` 用屋顶暗色瓦片。

#### 3.5.4 `RoadGraph` 图层

| 实体 | 尺寸 | 字段 | 说明 |
|------|------|------|------|
| `RoadWaypoint` | 8×8 | `next: Array<EntityRef>`（必填，≥1）；`speed_limit: Int = 140`；`lane: Int = 0`（0 = 内侧，1 = 外侧）；`is_intersection: Bool = false`；`allow_traffic_spawn: Bool = true`；`allow_police_spawn: Bool = true` | 放在车道中心线上（车道 2 tiles 宽，中心在两 tile 交界处） |

RoadGraph 规则：

1. **每条车道一串单向路点**，直道间距 8 tiles（128 px）；路口进入点与驶出点各 1 个，`is_intersection = true`，进入点的 `next` 包含直行/右转/左转的驶出点（环岛内按逆时针串联）。
2. 速度：主干道 140、环路 120、路口与环岛 80（px/s）。
3. 小巷、停车场、加油站、废车场**不放**交通路点；警车追击进入这些区域时切换为直接转向追踪（见 03 文档）。
4. 导出校验：每个路点 `next` 非空、无孤立点、所有路点位于 `ROAD` 格内。
5. 预计路点数 160~220 个。

### 3.6 关卡实体放置清单（MVP）

| 实体 | 位置（tile） | 关键字段 |
|------|-------------|----------|
| `PlayerSpawn` | (27,60) | `angle_deg=90` |
| `RespawnPoint` Hospital | (53,29) | — |
| `RespawnPoint` PoliceStation | (28,27) | — |
| `RespawnPoint` Safehouse | (27,60) | 备用 |
| `CarSpawn` compact | (22,60) | `angle_deg=0`，安全屋门口第一辆车 |
| `CarSpawn` compact | (22,43) | 集装箱停车场 |
| `CarSpawn` taxi | (47,40) | `angle_deg=180`，港湾街路边 |
| `CarSpawn` muscle | (64,48) | `angle_deg=90`，加油站（探索奖励） |
| `CarSpawn` cruiser ×2 | (14,24)、(18,24) | `angle_deg=270`，警局停车场，抢夺 +30 热度 |
| `CarSpawn` van | (53,11) | `angle_deg=180`，废车场 |
| `CarSpawn` van（任务车） | (22,68) | `mission_only=true`，`mission_id="delivery_01"` |
| `MissionTrigger` | (20,68) | `mission_id="delivery_01"`，`requires_on_foot=false`，`marker=Ring` |
| `MissionTrigger` | (26,43) | `mission_id="rampage_01"`，`requires_on_foot=true`，`marker=Phone` |
| `MissionTarget` | x 50–52，y 13–15 | `mission_id="delivery_01"`，`step=2`，`require_vehicle_id=van`，`require_wanted_clear=true` |
| `SprayShop` | x 64–67，y 10–12 | `cost=100` |
| `Pickup` pistol | (19,15) 警局后巷 | `amount=36` |
| `Pickup` smg | (11,47) 集装箱停车场 | `amount=90` |
| `Pickup` medkit | (54,30)、(44,70) | `amount=50` |
| `Pickup` armor | (48,11) 废车场、(33,22) 警局侧 | `amount=50` |
| `Pickup` cash ×6 | (4,20)、(31,50)、(60,19)、(66,52)、(26,69)、(70,50) | `amount=50/100/200` 混合 |
| `PoliceSpawn` Foot ×2 | (26,27)、(30,27) | 警局门口 |
| `PoliceSpawn` Cruiser ×1 | (22,28) | 警局停车场出口 |
| `RoadblockPoint` ×4 | Pier Ave 北 (40,14)，`angle_deg=0`；Pier Ave 南 (40,56)，`angle_deg=0`；Harbor St 西 (16,36)，`angle_deg=90`；Harbor St 东 (64,36)，`angle_deg=90` | `min_wanted=3`（车头朝向与道路垂直，横向封路） |
| `Prop` lamp | 两条主干道两侧人行道每 8 tiles 一盏，约 32 盏 | — |
| `Prop` barrel_red ×4 | x 58–59，y 48–49 | 连锁爆炸点 |
| `Prop` gas_pump ×4 | 顶棚下 (60,45)、(61,45)、(62,45)、(63,45) | 可破坏（同油桶，爆炸半径更小） |
| `Prop` container ×8 | 集装箱停车场 2 组（x 13–15，y 45–46；x 20–22，y 48–49）；码头 2 组（x 36–41，y 67–68；x 30–35，y 69–70） | — |
| `Prop` barrier_concrete ×6 | x 12–17，y 50；x 20–25，y 44 | 掩体 |
| `Prop` dumpster ×2 | (54–55,52)、(62–63,53) | 卡巷 |
| `Prop` phonebooth | (26,43) | — |
| `Prop` fountain | x 38–41，y 34–37 | — |
| `Prop` fence_seg | 废车场围栏 `f`，每 tile 一段 | — |

### 3.7 导出校验清单（关卡提交前必须全部通过）

- [ ] `Collision` 无值 0 的格子。
- [ ] 所有 `Building` 实体矩形下方 `Collision` = `SOLID`（`overhead=true` 的除外，其下为 `LOT`）。
- [ ] `PlayerSpawn` 有且仅有 1 个 `is_default=true`；三种 `RespawnPoint` 各至少 1 个。
- [ ] 所有 `RoadWaypoint.next` 非空且位于 `ROAD` 格；RoadGraph 强连通（从任意路点可达任意路点）。
- [ ] 每个 `MissionTrigger.mission_id` 在任务表中存在；每个任务至少 1 个 `MissionTarget`。
- [ ] `CarSpawn`、`Pickup`、`PlayerSpawn` 不与 `SOLID` 重叠。
