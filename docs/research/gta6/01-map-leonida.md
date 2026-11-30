# 01 · GTA 6 地图：Leonida 州 / Vice City → 2D 俯视角 LDtk 街区映射

> 资料截至 **2026-11-30（UTC+8）**。GTA 6 已于 **2026-11-19** 正式发售（见 [README](README.md)），本文同时使用官方资料与发售后的公开攻略/Wiki。
> 每条信息后用 **[来源编号]** 标注出处，编号见文末 §7。可信度标记：**【官方】** Rockstar/平台方原文；**【媒体/攻略】** 主流媒体或成熟攻略站基于实机的整理；**【推断】** 本文基于迈阿密原型或任务描述做的推断，**落地前需在游戏内地图上核对**。
> 适配目标：现有 Demo（16×16 px 瓦片、单 Level 80×80 tiles、LDtk 1.5.x → `TileMapLayer`、无游泳/船/飞行、MVP 无室内）。见 `docs/design/00_overview_mvp.md`、`docs/design/01_world_and_map.md`。

---

## 1. 州级总览：六大区域 + 五个县

### 1.1 官方公布的六大区域【官方】

| 区域 | 官方定位（原文要点译述） | 对应现实原型【推断】 | 环境关键词（给美术） |
|---|---|---|---|
| **Vice City** | “美国的浮华、喧嚣与贪婪浓缩在一座城市里”；Ocean Beach 的粉彩装饰艺术酒店与白沙、Little Cuba 熙攘的面包房（panaderías）、Tisha-Wocka 跳蚤市场的山寨品牌，以及“世界邮轮之都” VC Port [1][2] | 迈阿密 / 迈阿密海滩 | 粉彩 Art Deco、霓虹、棕榈、高楼天际线、邮轮港、跨海堤道 |
| **Leonida Keys** | 生活不浮华但很轻松的热带群岛，门口就是“全美最美也最危险的水域” [1][2] | 佛罗里达群岛 | 高脚屋、码头、跨海长桥、浅海、酒吧、船坞 |
| **Grassrivers** | 原始湿地，鳄鱼是招牌，红树林里有更致命的掠食者和怪异发现 [1][2] | 大沼泽地 Everglades | 湿地水道、红树林、草泽、木栈道、气垫船 |
| **Port Gellhorn** | 廉价汽车旅馆、关闭的景点、空荡的商业带；靠麦芽酒、止痛药和卡车站能量饮料撑起“新经济” [1][2] | 墨西哥湾沿岸衰败度假小镇 | 褪色汽车旅馆、空置商场、霓虹残招牌、卡车站 |
| **Ambrosia** | Leonida 腹地，美国工业与老派价值观；Allied Crystal 制糖厂提供工作，本地摩托帮提供“其余一切” [1][2] | 佛州中部制糖工业区 | 制糖厂烟囱、甘蔗田、摩托帮酒吧、铁路 |
| **Mount Kalaga** | 州北边界的国家地标，打猎、钓鱼、越野小径；周边林地住着“乡野神秘主义者和偏执激进分子” [1][2] | 佛州北部 / 佐治亚南部 | 林地、峡谷、河流、越野土路、木屋 |

### 1.2 行政县划分【媒体/攻略】

发售后的地图攻略普遍将 Leonida 划为 **5 个县** [5][6]：

| 县 | 方位 | 关键地点（与主线相关） |
|---|---|---|
| **Mariana County** | 南部（群岛 + 沼泽，主线起点） | Key Lento（Jason 高脚屋、Brian 船坞、Rusty Anchor 酒吧）、Southwind、Pelican Valley、Watson Bay、Grassrivers、Mile Zero Air Station、Henry J Edwards Airport |
| **Vice-Dale County** | 东南（Vice City 都会区） | Vice City 本体、Vice Beach、VCIA 国际机场、Hamlet（扣押场、Hamlet Correctional 监狱） |
| **Kelly County** | 西北 | Port Gellhorn（Starlet 汽车旅馆、Delights 脱衣舞俱乐部）、Thrillbilly Mud Club |
| **Leonard County** | 东北沿海 | Waning Sands（Security Expert 任务）、Belville |
| **Lummox County** | 最北 | Mount Kalaga 国家公园、Millport、湖泊与矿区 |

> ⚠️ **来源分歧**：Ambrosia、Capri 的归属县在不同攻略站间不一致（Insider Gaming 把 Capri/Ambrosia 列在 Kelly County [5]；Tech4Gamers 与 PowerPyx 任务页把 Capri 列在 Mariana County [6][9]）。Demo 不做跨县，影响很小，但写设定文本时请避免写死“XX 县”。

### 1.3 故事推进的空间路线（主线章节 ↔ 区域）【媒体/攻略】

```text
第 1 章 Leonida Keys（Key Lento / Hamlet / Pelican Valley 沼泽）
   └─ 结尾 Vice City Hospital 突围后“向西逃往 Kelly County”
第 2 章 Port Gellhorn（Kelly County，Starlet 汽车旅馆一带）
   └─ 凑够 $15,000 → 投奔 Vice City
第 3 章 Vice City（Crosstown 起步 → Stockyard 劫案基地 → Tequesta 银行大劫案）
第 4 章 Vice City / Vice Beach（Ocean Beach 的 Y Hotel → VCIA 机场劫案）
第 5 章 Vice City（Tequesta Retreat 顶层公寓 → 终局）
```

来源：GamesRadar 章节说明 [7]、PowerPyx 各任务起点 [9]、Discharge Time 任务描述 [9]。

---

## 2. Vice City 都会区：街区、地标与相对方位

### 2.1 街区清单（Vice-Dale County）【媒体/攻略】

| 街区 | 任务中的用途 / 地标（来源 [9] 任务起点与描述） | 风格关键词 |
|---|---|---|
| **Crosstown** | **Jack of Hearts** 脱衣舞俱乐部（Boobie/Dre'Quan 的大本营与 Only Raw Records 录音棚）；第 3 章多个任务起点 | 夜店、霓虹招牌、街头说唱文化 |
| **Bayside** | Boobie 提供的公寓；屋顶酒吧（Meet the Heders）；Big House Storage 仓储 | 中层公寓、仓储、屋顶酒吧 |
| **Stockyard** | **Raul 的规划室（Planning Room）**——劫案任务的发布点；车友聚会 | 仓库、修车厂、工业棚 |
| **Tequesta** | **Sinfrontera National Bank**（第 3 章大劫案目标）；高层公寓 | 金融区、玻璃幕墙高楼 |
| **Tequesta Retreat** | Giorgio Gallo 的顶层公寓（第 5 章基地） | 顶级豪宅、私人码头 |
| **Downtown** | Abe Gonzalez 的 Lucretia 律所；Sahara Arena | CBD、天际线 |
| **Little Cuba** | Yasmani 的 Vape & Smoke Shop（销赃）；面包房 [1] | 古巴街区、彩色低层店铺 |
| **La Perle** | 流浪者营地（Here, Kitty Kitty 步行追逐） | 加勒比社区、低矮民居 |
| **Salton** | 帮派掩护的拆车厂（Car Service）；Kordell 的据点（Power Play） | 废车场、汽修、工业 |
| **Balsero** | Randy Kozlov 的高端车销赃车行 Leonida Auto World | 车行、展厅 |
| **Rockridge** | Venture Apartments（Bricked Up 警方突袭）；Fleeca Field 球场 | 公寓楼、体育场 |
| **Peacock Bay** | Lucia 母亲 Mia 要卖的破房子、M7 帮派邻居（Mami Knows Best） | 郊区独栋、草坪 |
| **Southside** | Aqua Stadium（Starting From Zero） | 体育场、外围 |
| **Port Vice City** | 集装箱码头（Meet the Heders 偷车）、邮轮（Doggie Bag） | 集装箱、龙门吊、邮轮 |
| **VCIA** | Vice City 国际机场（Too Much Baggage / Fully Catered / VCIA Takedown） | 停机坪、货运站、行李车 |

### 2.2 Vice Beach（东侧堡礁岛）与海湾群岛【媒体/攻略】

| 地点 | 用途 / 地标 | 风格关键词 |
|---|---|---|
| **Ocean Beach**（岛南端） | 粉彩 Art Deco 酒店与白沙滩 [1]；**Y Hotel**（第 4 章住所）；Clonin' Keys 偷车点 | **迈阿密霓虹风核心**：粉彩立面、霓虹灯管、棕榈、海滨大道 |
| **Washington Beach**（岛北段） | Ajax Gym（Oldby Island）、VYB 夜店（Headliners）、Status Auto Imports | 健身房、夜店、豪车行 |
| **Starfish Island** | The Vault 夜店、Dante Fresh 豪宅 | 海湾豪宅岛 |
| **Waxman Island / Rialto Islands** | First Impressions 的接头与逃跑路线 | 堤道小岛、停车场 |

> 方位依据：攻略站描述 Vice Beach 为城市东侧的堡礁岛，Ocean Beach 在南端、Washington Beach 在北段 [5][6]；Fandom Wiki 描述海湾中的 Rialto Islands 与 Starfish Island 把大陆与 Vice Beach 隔开 [12]。

### 2.3 Vice City 相对方位草图【推断，需游戏内校正】

以迈阿密真实布局为蓝本 + 上述攻略描述，供关卡策划做“抽象拓扑”，**不是精确地图**：

```text
                 北
        La Perle      Washington Beach ─┐
   Stockyard   Crosstown                │ Vice Beach
 VCIA(西)  Little Cuba  Downtown ══堤道══ Starfish Is.  (堡礁岛)
        Salton/Balsero  Tequesta   ≈海湾≈ Rialto Is.    │
            Peacock Bay   Port VC(湾中岛) ══堤道══ Ocean Beach ┘ → 大西洋
                 南  →  Hamlet / Leonida Keys（更南）
```

要点：① 大陆（西）与 Vice Beach（东）被海湾隔开，**靠堤道/桥连接**；② 机场在城市西侧外围；③ 港口在海湾里；④ 南下通往 Hamlet 与 Keys，西去是 Grassrivers 沼泽。

### 2.4 路网与交通特征

| 特征 | 来源 / 说明 | Demo 映射 |
|---|---|---|
| 州际高速 I-97 / I-397 / I-404 等 | Fandom Wiki [12]（可编辑来源，仅作风格参考） | 用“高架主干道”表现，地图边缘高架桥墙（现有 `#` 高墙语义可复用） |
| 跨海堤道 / 桥 | 官方提到的海湾 + 群岛结构 [1][12] | **堤道 = 两侧护栏 + 水域**，正好契合 Demo“水域不可进入、护边阻挡”的规则 |
| 地铁 / Metro | Crosstown Traffic 任务“上地铁” [9] | MVP 不做；可做装饰性高架轨道 |
| 车流密集、真实交通 | IGN 评测称“真实密集车流” [8] | Demo 车流 ≤ 8 辆，可在 Ocean Beach 海滨大道局部提高密度 |
| 河道 Vice River | Crosstown Traffic 的船队劫案 [9] | 水域装饰 + 河岸道路 |

---

## 3. 适合复刻进 Demo 的关键地点（优先级）

按“**主线任务出现频率 × 俯视角可读性 × 复用现有资产**”排序：

| 优先级 | 地点 | 出现的主线任务（[9]） | 俯视角表现建议 | 复用现有资产 |
|---|---|---|---|---|
| **P0** | Stockyard · Raul 规划室 | Credit Check、Hidden Charges、The Cartel Heist、VCIA Takedown 等劫案发布点 | 工业棚 + 院子（类似废车场），作为“任务发布点/安全屋” | 复用废车场围栏 `f`、红砖仓库 |
| **P0** | Tequesta · Sinfrontera National Bank | Sinfrontera National Bank、The Cartel Heist | 大占地高层（Sprite-Stacking 24~32 层），正门台阶、地下车库出入口 | 新建 `LM_BANK` |
| **P0** | Crosstown · Jack of Hearts | Welcome to Vice City、Top Billing、Bricked Up 收尾 | 粉紫霓虹招牌屋顶 + 后巷 | 新建 `LM_CLUB` |
| **P0** | Ocean Beach · 海滨大道 + Y Hotel | Ocean Beach、Clonin' Keys、Cash Injections | **一条南北向海滨大道**：西侧 Art Deco 酒店立面、东侧棕榈 + 沙滩 + 海 | 新建粉彩建筑模块；沙滩瓦片 |
| **P0** | Port Vice City 集装箱码头 | Meet the Heders（集装箱里偷车）、Doggie Bag（邮轮） | 集装箱阵 + 龙门吊 + 护边 | **直接复用 Harbor West 码头作业区**（集装箱 `c`、护边 `e`） |
| **P1** | Salton · 帮派拆车厂 | Car Service | 铁丝网院子 + 车棚 | 复用废车场 |
| **P1** | Little Cuba · Yasmani 烟店 | Boobie Time（销赃人登场） | 彩色低层店面街 | 通用建筑换色 |
| **P1** | Rockridge · Venture Apartments | Bricked Up（警察突袭） | 公寓楼 + 停车场 | 通用建筑 |
| **P1** | Fleeca 小银行 ×3 | Credit Check（连抢三家）、First Impressions | 小型银行模块，可在不同街区复制 | 新建 `LM_FLEECA` 小模块 |
| **P1** | 3 座通信基站（东/南/西） | Hidden Charges | 小型铁塔道具 + 围栏 | 新道具 `prop_cell_tower` |
| **P2** | La Perle 营地 | Here, Kitty Kitty | 帐篷/纸箱道具群 | 道具 |
| **P2** | Downtown 警局 | Protective Custody（警局突围） | 可复用现有警局 `LM_POLICE` 换皮 | 复用 |
| **P2** | VCIA 机场货运区 | Too Much Baggage、Fully Catered、VCIA Takedown | 停机坪地面 + 行李车 + 静态飞机道具（**不可驾驶**） | 新地表 + 道具 |

**第 1/2 章地点（可选第二、第三个 Level）**：

| 地点 | 任务 | 表现 |
|---|---|---|
| Key Lento：Jason 高脚屋、Brian 船坞、Rusty Anchor 酒吧、Fleeca(Key Lento)、Coastal Auto Care、Ammu-Nation | 第 1 章大部分任务 | 群岛小镇：一条跨海主路 + 码头 + 高脚屋（水上，只做外观） |
| Hamlet：警察扣押场、Hamlet Correctional 监狱 | Unwanted Attention、Coming Home、Prologue | 扣押场 = 铁丝网停车场 + 警车 |
| Vice City Hospital | Discharge Time | 医院 + 救护车出入口 |
| Port Gellhorn：Starlet 汽车旅馆、Hank's Waffles 餐馆、酒类店、二手店、Delights 俱乐部、Moses 汽修 | 第 2 章（Breakfast Run 连环抢劫等） | 衰败商业带：一条主路串起多个可抢店铺，非常适合 Demo 的“短平快抢劫” |

---

## 4. 推荐 LDtk 落地方案

### 4.1 方案 A（推荐）：“Vice City 浓缩版”单 Level 80×80 tiles

沿用现有网格规格（16 px、80×80 tiles、1 m = 8 px、镜头正北朝上），新建 `levels/vice_city_mini.ldtk` 或在现有 `.ldtk` 中新增 Level。**一张图覆盖第 3~4 章主体任务**。

```text
    x: 0         20        40   48 52   58        70   79
y 0  ########################################################  ← 北：高架墙
  4  # La Perle 营地 | Crosstown(Jack of Hearts) ~~~ | Washington Beach #
 12  #  Stockyard     |                         ~水~ | (Ajax Gym/VYB)   #
     #  (Raul规划室)   |  Little Cuba(烟店)       ~~~ |                  #
 22  #================ 东西主干道 =========堤道1=====|== 海滨大道(南北) ==#
     #  Salton拆车厂  |  Downtown | Tequesta     ~~~ | Starfish 豪宅区   #
 36  #  Fleeca#1     |  (警局)    | (Sinfrontera)~~~ |  Y Hotel         #
     #  Rockridge公寓 |  Fleeca#2  | 基站S        ~~~ | Ocean Beach      #
 54  #================ 东西主干道 =========堤道2=====|== Art Deco 酒店带 ==#
     #  Peacock Bay   |  Port VC 集装箱码头(湾中)~~~ | 沙滩/棕榈 ~~~海~~ #
 70  #  基站W         |  码头作业区(复用)          ~~~ | Fleeca#3         #
 79  ~~~~~~~~~~~~~~~~~~~~~~~~ 南：海（不可进入）~~~~~~~~~~~~~~~~~~~~~~
```

| 区块 | 建议范围（tile） | 内容 |
|---|---|---|
| 大陆西区 | x 4–47 | Stockyard、Little Cuba、Crosstown、Salton、Rockridge、Downtown、Tequesta、Peacock Bay |
| 海湾水域 | x 48–55 | `WATER`（不可进入），两条堤道 y 20–23、y 52–55 为 `ROAD` + 两侧 `BARRIER_LOW` 护栏 |
| Vice Beach 岛 | x 56–75 | 南北向海滨大道（主干道 12 宽截面复用）、Art Deco 酒店带、Y Hotel、Starfish 豪宅（可放在岛西侧小岛） |
| 沙滩 + 海 | x 72–79 | 新增 `SAND` 地表（建议 IntGrid 值 9：车辆抓地 ×0.6、极速 ×0.7），再往东是 `WATER` |
| Port VC | x 20–47，y 60–71 | **复用 Harbor West 码头作业区**（集装箱阵、龙门吊、护边） |

**设计要点**
1. **堤道 = 天然追逐瓶颈**：两条堤道是大陆 ↔ Vice Beach 的唯一通道，3 星时在堤道口放路障，复刻 GTA 6 “跨海逃亡”的张力，同时控制寻路复杂度。
2. **快喷车坊（Pay 'n' Spray）**：GTA 6 中仍有 Pay 'n' Spray（Unwanted Attention 任务即用它清通缉）[9][10]，与 Demo 现有 `LM_SPRAY` 完全对应；建议大陆、岛上各一处。
3. **Fleeca 小银行 ×3** 分布在三个不同街区，供 Credit Check 式“连抢三家”任务串联路线。
4. **单 Level 内不做室内**：银行/俱乐部/医院内部用“淡出 → 室内结算浮层 → 淡入”表现（与 MVP 快喷车坊做法一致）；若要做室内交火，见 [03 任务文档](03-missions-ground.md) 的系统缺口。

### 4.2 方案 B（扩展）：三章三 Level

| Level | 尺寸建议 | 覆盖章节 |
|---|---|---|
| `keys_lento`（Key Lento + Hamlet） | 80×48（群岛狭长） | 第 1 章 |
| `port_gellhorn` | 64×64 | 第 2 章 |
| `vice_city_mini` | 80×80 | 第 3~5 章 |

MVP 明确“单 Level、不做跨关卡加载”，所以方案 B 需要 GTA-开发 先实现 Level 切换（LDtk World `Free` 布局下按 Level 加载 + 淡入淡出）。

### 4.3 IntGrid / 实体增量建议（在现有 `Collision` IntGrid 基础上）

| 新值 / 实体 | 用途 |
|---|---|
| IntGrid `9 SAND` | 沙滩（降速、降抓地，行人密度高） |
| IntGrid `10 BOARDWALK` | 海滨木栈道（仅步行，车辆不可入，用 `BARRIER_LOW` 包边） |
| 实体 `MissionGiver(id)` | 任务发布点：Raul 规划室、Jack of Hearts、Yasmani 烟店 等 |
| 实体 `RobberyTarget(type=fleeca/store/armored_van)` | 可抢目标（店铺、Fleeca、运钞车出生点） |
| 实体 `Roadblock(star=3)` | 堤道口路障 |
| 实体 `CellTower(id=E/S/W)` | Hidden Charges 式限时安放点 |
| 实体 `SprayShop` | 复用现有 |

---

## 5. 美术地貌与配色参考

> **红线提醒**：`assets/docs/ART_STYLE_GUIDE.md` 规定只能使用 `palettes/gta_gba_32.hex` 32 色。下表优先给出 **现有色板索引**；真正的“霓虹洋红”在现有色板中缺失，需 GTA-美术 决策（见 §5.2）。

### 5.1 区域配色映射（使用现有 32 色）

| 区域 / 元素 | GTA 6 观感（来源 [1][2] 文字描述 + 预告片印象） | 建议色板索引 |
|---|---|---|
| Ocean Beach Art Deco 立面 | 粉彩：桃粉、薄荷、天蓝、奶白 | `salmon #FF8C70`、`cyan #7AD2F8`、`ice #D0F4FF`、`sand #F0C27A`、`white #F2F0E6` |
| 霓虹灯管（夜景） | 粉/紫/青 | `violet #7A4C8C`（底）+ `salmon`（亮）+ `cyan`/`sky #3C8CE6`；描边 `ink` |
| 沙滩 / 海 | 白沙、青绿浅海 | `sand`、`white`；浅海 `cyan`→`sky`→深海 `blue #2854A8` |
| 棕榈 | 深绿叶 + 褐色树干 | `green #2E6A3A`、`grass #5A9E46`、`brown #5C341C` |
| 金融区高楼（Tequesta/Downtown） | 玻璃幕墙、冷色 | `steel #56658A`、`steel_l #8C9CBC`、`sky` 反光 |
| Little Cuba / La Perle 低层店铺 | 高饱和彩色墙面 | `yellow #F8E04A`、`orange #FF9A22`、`red_l #E04438`、`lime #A2D266` |
| Stockyard / Salton 工业 | 锈红、混凝土 | `brick #9A4E2A`、`concrete #8B8B9C`、`asphalt` |
| Port VC / 集装箱 | 彩色集装箱 | 复用 Harbor West 现有配色 |
| Grassrivers 湿地（若做） | 暗绿水草、泥褐水面 | `forest #1C3A28`、`green`、`ochre #C0901E`、`brown` |
| Port Gellhorn（若做） | 褪色霓虹、灰暗汽车旅馆 | `concrete`、`slate`、`plum #3A2848`、褪色 `salmon` |
| 夜间整体色调 | “When the sun fades and the neon glows” [3] | 地面压暗到 `night #1B1B2F`/`slate`，霓虹用 `salmon`/`cyan` 提亮 |

### 5.2 需美术决策：是否扩充“迈阿密霓虹”色

- 现有色板没有真正的 **洋红/热粉（magenta/hot pink）** 与 **青绿（teal）**，而这是 GTA 6 / Vice City 视觉识别的核心。
- `docs/design/01_world_and_map.md` §1.3 曾列出 `霓虹粉 #FF5FA2`，但它**不在** `gta_gba_32.hex` 中（两份文档存在不一致）。
- 建议二选一：① 坚持 32 色，用 `salmon + violet` 抖动近似霓虹粉；② 发布色板 v1.1，用 2 个低使用率颜色位替换为 `#FF5FA2`（霓虹粉）与 `#2FB8A8`（青绿）——**需同步改 `generate_assets.py` 的 `verify()` 与明暗阶梯表**。

### 5.3 标志性地标的俯视角“屋顶识别符”（沿用 Demo 地标规则）

| 地标 | 主色 | 屋顶识别符建议 |
|---|---|---|
| Sinfrontera National Bank | `steel` + `white` | 屋顶直升机坪 “H” + 金色边（`ochre`） |
| Jack of Hearts | `violet` + `salmon` | 红心形霓虹招牌 |
| Y Hotel（Ocean Beach） | `ice` + `cyan` | 弧形 Art Deco 塔楼 + “Y” 招牌 |
| Raul 规划室（Stockyard） | `brick` | 卷帘门 + 院内厢式货车 |
| Fleeca 小银行 | `green` + `white` | 绿色条带屋顶 |
| Port VC | 集装箱彩色 | 龙门吊（复用） |

---

## 6. 交给各角色的要点

- **GTA-设定**：以方案 A 的 80×80 “Vice City 浓缩版”为第一张 GTA 6 关卡；先锁定 6 个 P0 地点 + 3 家 Fleeca + 3 座基站的坐标，再据 [03 文档](03-missions-ground.md) 排任务。§2.3 的方位是【推断】，有条件时请对照游戏内地图微调。
- **GTA-美术**：优先做 Ocean Beach 粉彩 Art Deco 建筑模块（3~4 种立面）、棕榈、沙滩瓦片、Sinfrontera 银行、Jack of Hearts、Fleeca；决定 §5.2 的色板问题。
- **GTA-开发**：新增 IntGrid `SAND`/`BOARDWALK`、实体 `MissionGiver`/`RobberyTarget`/`Roadblock`/`CellTower`；堤道路障逻辑；（方案 B）Level 切换。

---

## 7. 来源（2026-11-30 复测）

| 编号 | 来源 | 类型 | 复测结果 |
|---|---|---|---|
| [1] | PlayStation.Blog《Grand Theft Auto VI launches tomorrow, November 19》 https://blog.playstation.com/2026/11/18/grand-theft-auto-vi-launches-tomorrow-november-19/ | 官方平台方（含 Rockstar 区域介绍原文） | WebFetch 成功 / curl 200 |
| [2] | Rockstar Games《Grand Theft Auto VI》官网 https://www.rockstargames.com/VI | 官方 | curl 200 |
| [3] | Rockstar “Only in Leonida” 角色/地区页 https://www.rockstargames.com/VI/only-in-leonida | 官方 | WebFetch 成功 / curl 200 |
| [5] | Insider Gaming《Complete GTA 6 Map: Every Location and POI》 https://insider-gaming.com/gta-6-map-location-poi/ | 媒体 | WebFetch 成功 / curl 200 |
| [6] | Tech4Gamers《GTA 6 Full World Map Explained》 https://gta.tech4gamers.com/gta-6/guides/full-world-map/ | 攻略 | WebFetch 成功 / curl 200 |
| [7] | GamesRadar+《Every GTA 6 mission and chapter》 https://www.gamesradar.com/games/grand-theft-auto/gta-6-mission-list/ | 主流媒体 | WebFetch 成功 / curl 200 |
| [8] | IGN《Grand Theft Auto VI - Review》 https://in.ign.com/grand-theft-auto-vi/277358/grand-theft-auto-6-review | 主流媒体 | WebFetch 成功 / curl 200 |
| [9] | PowerPyx GTA 6 各任务攻略页（起点、发布人、目标列表；逐页链接见 [03 文档附录](03-missions-ground.md)） | 攻略 | 全部 curl 200 |
| [10] | GTAWiki（grandtheftautowiki.com）任务总表 https://grandtheftautowiki.com/missions | 攻略 Wiki（实机通关整理） | WebFetch 成功 / curl 200 |
| [12] | GTA Wiki（Fandom）Vice City (HD Universe) https://gta.fandom.com/wiki/Vice_City_(HD_Universe) 、State of Leonida https://gta.fandom.com/wiki/State_of_Leonida | 社区可编辑 Wiki（**仅作参考**，页面上能看到明显的恶搞/未经核实内容） | 网页对机器访问返回 403；经 MediaWiki API（`gta.fandom.com/api.php?action=parse&page=…`）读取成功 |
