# 03 · GTA 6 主线任务：地面玩法提炼与 Demo 复刻规格（跳过飞行）

> 资料截至 **2026-11-30（UTC+8）**。GTA 6 已于 2026-11-19 发售，以下为**已发售游戏的真实主线任务**（不是推测）。**⚠️ 全文剧透**。
> 任务名、顺序、起点、目标步骤来自：PC Gamer 任务表（发售前评测解禁时公布，91 个）[1]、GamesRadar 任务表 [2]、PowerPyx 逐任务攻略（起点/发布人/目标列表/任务描述）[3]、GTAWiki 实机任务总表 [4]、VGC 攻略 [5]。逐任务链接见**附录 A**。
> ⚠️ **任务数量口径不一**：PC Gamer 计 91，GamesRadar 计 94（含 2 个第 2 章可选任务、第 3 章 Kitty Litter Labs 与 Caught Slipping），PowerPyx 把银行存款、电话等步骤也算主线，可达 100+。本文以 GamesRadar 的 94 条为主表，部分任务可乱序解锁（尤其第 3、4 章）[1][2][6]。
> Demo 能力边界（`docs/design/00_overview_mvp.md`）：俯视角步行、驾驶/漂移、1~3★ 通缉追逐、地面交火（fist/pistol/smg）、短任务循环；**无飞行、无船/游泳、无室内、无车内射击（P1）、无摩托（P1）**。

**图例**：操控 J = Jason、L = Lucia、J+L = 双人可切换。玩法标签：🚶步行 · 🚗驾驶 · 🏁竞速 · 🚨追逐/甩警 · 🔫交火 · 💰抢劫 · 🕶潜行/侦察 · 👊近战 · 🎬剧情/生活 · 🚤水上 · ✈️飞行。
**复刻判定**：✅ 直接复刻 · 🟡 改造后复刻（剔除/替换不支持的段落）· 📝 文本/过场化 · ⛔ 跳过（飞行为核心）· ⚓ 不适配（以水上为核心，非飞行，暂缓）。

---

## 1. 主线全流程速览（94 条，按 Story Recap 顺序）

### 第 1 章 Just Like Paradise（Leonida Keys）

| # | 任务 | 操控 | 场景 | 目标与冲突（[3][4]） | 标签 | 判定 |
|---|---|---|---|---|---|---|
| 1 | Prologue | L | Hamlet 监狱 / 闪回 | Lucia 与狱中辅导员面谈；闪回中**威胁柜员抢钱 → 甩掉警察** | 💰🚨 | ✅ |
| 2 | Gone Fishing | J | Pelican Valley 沼泽 | 驾船跟随飞机收集空投包 → 搜 Kingfishers 营地救出 Donnie（枪战）→ **驾水上飞机飞回船坞** | 🚤🔫✈️ | 🟡 剔除飞行与船段 |
| 3 | Gear Up | J | Key Lento Ammu-Nation | 买长枪；GTAWiki 记载停车场遭 Kingfishers 伏击 | 🔫 | ✅ 短 |
| 4 | Just a Scratch | J | Coastal Auto Care | 修车 + 喷漆（改装系统教学） | 🎬 | 📝 |
| 5 | Lab Fees | J | 礼品店（迷幻药实验室掩护） | 收租未果，拿走货 → 藏进 Brian 的储物间 | 🚶🚗 | ✅ |
| 6 | Unwanted Attention | J | Hamlet 警察扣押场 | 和 Cal 潜入扣押场找红色 Phoenix → **甩警 → Pay 'n' Spray 喷漆 → 交车** | 🚗🚨 | ✅⭐ |
| 7 | Pipework | J | Key Lento | 向租客 Mandy 收租，帮修水槽 | 🎬 | 📝 |
| 8 | Hey Arnold! | J | 酒类店 → 旧雷达站 | 追踪失联中间人 Arnold 到旧雷达站，**越过未完工大桥追逐**，选择杀/放 | 🚗🚶🚨 | ✅ |
| 9 | Island Dreams | J | 礁石沉船 | 潜水寻宝、救人、躲鲨鱼 | 🚤 | ⚓ |
| 10 | Feng Shui | J | Jason 高脚屋 | 和 Cal 搬家具、打游戏 | 🎬 | 📝 |
| 11 | Coming Home | J | Hamlet Correctional → Rusty Anchor | 接 Lucia 出狱，酒吧欢迎夜，**处理闹事者 D-Man（酒吧斗殴）** | 🚗👊 | ✅ 短 |
| 12 | Buck Me | J | Key Lento Fleeca | 开银行账户被拒，改用 BuckMe | 🎬 | 📝 |
| 13 | Clean Up After Donnie | J | Hamlet 钓鱼点 / 棚屋 | 寻找 Donnie 掉落的货，从 Kingfishers 手里夺回 → 送到拖车 | 🚶🔫🚗 | ✅ |
| 14 | Down to Earth | J | Brian 船坞 → Bobcat Bay | **驾水上飞机**取货、空中/水面处理敌人、降落 | ✈️ | ⛔ |
| 15 | Clear Skies | J | Southwind | **驾水上飞机护航** Pilot Pete → 机场交易遭 Final Chapter 摩托帮伏击 → 骑摩托追 Donnie | ✈️🔫 | ⛔（地面段可提炼） |
| 16 | Day Release | J+L | Rusty Anchor → Vice City | 快艇、水上摩托竞速到游艇派对，夜店 | 🚤🎬 | ⚓ |
| 17 | Swamped | J | 沼泽养猪场 | 与 Kingfishers 会面是陷阱 → **枪战突围** → 直升机营救 Lori | 🔫✈️ | 🟡 剔除直升机 |
| 18 | Don Gone | J | Donnie 拖车 | 伪造 Donnie 搬走：搜拖车打包、**击退武装分子**、把车沉进沼泽 | 🚶🔫🚗 | ✅ |
| 19 | Recalibration | J | Cal 家 | 陪悲伤的 Cal 钓鱼烤鱼 | 🎬🚤 | 📝 |
| 20 | Tourist Trap | J+L | 游客中心 17 号储物柜 | 取包 → Jason 被捕审讯 → 腐败警察 Méndez 介入 → **救 Jason、枪战逃脱** → 驾船出海 | 🔫🚨 | 🟡 船段改驾车 |
| 21 | Home Sweet Home | L | Jason 高脚屋 | 房子被纵火，**冲进火场取 Jason 的钱 → 抢皮卡逃离** | 🚶🚗🚨 | ✅ |
| 22 | Discharge Time | L | Vice City Hospital | 医院里腐败警察与蒙面人围攻 → **救出受伤的 Jason → 守住救护车 → 警车追逐** | 🔫🚨 | ✅⭐ |

### 第 2 章 Paradise Lost（Port Gellhorn）

| # | 任务 | 操控 | 场景 | 目标与冲突 | 标签 | 判定 |
|---|---|---|---|---|---|---|
| 23 | What's in the Bag? | L | Starlet 汽车旅馆 | 新闻里 Méndez 嫁祸二人；包里是**雕像 + 硬盘** | 🎬 | 📝（关键剧情） |
| 24 | Ambulance Chaser | L | 旅馆附近 | **步行 + 四轮摩托追逃跑的救护车并销毁** | 🚶🚗🚨 | ✅ |
| 25 | Just Moved In | L | Alpha 便利店 | 买补给 | 🎬 | 📝 |
| 26 | Girls' Trip | L | 旅馆 → Delights → 洗车场 | 为 Jason 找止痛药，结识 Vicki、Dunk，**在洗车场对峙 Kolts 帮** | 🚗🔫 | ✅ |
| 27 | Moses | L | Moses 汽修 | **扫描车辆、撬锁偷“低调车”**（偷车系统教学） | 🚗 | ✅ |
| 28 | Daily Driver | L | 旧 Trader's Union 大楼 | 偷 ’82 Crawler 交给 Moses | 🚗 | ✅ |
| 29 | Slam Dunk | L | 码头 → 办公室 | 拿药被 Kolts 发现 → **逃出据点 → 甩掉 Kolts → 交易点枪战** | 🚗🚨🔫 | ✅ |
| 30 | Breakfast Run | L | Hank's Waffles 等 | **限时连环抢劫：餐馆 → 酒类店 → 二手店 → 甩警** | 💰🚨 | ✅⭐ |
| 31 | Coffee Break | J+L | 旅馆 | 决定干票大的、去 Vice City 投奔 Dre'Quan | 🎬 | 📝 |
| 32 | Afternoon Delight | J+L | Delights 俱乐部 | 混进后台 → 抢老板保险箱 → **甩掉摩托帮 Feral Crafters** | 💰🚨 | ✅ |
| 33 | Thrillbillies（可选） | J/L | Thrillbilly Mud Club | 泥地越野赛 | 🏁 | 🟡 可做竞速 |
| 34 | Twist Wrist, Smash, Grab（可选） | J/L | Port Gellhorn | 骑越野摩托**拦截运钞车**、炸后门 | 💰🚨 | 🟡 摩托为 P1，可改汽车 |
| 35 | Checking Out | J+L | 旅馆 | 遭袭 → 防守 → 跳上车逃离，前往 Vice City | 🔫🚨 | ✅ |

### 第 3 章 Tits Ass Drug Money（Vice City）

| # | 任务 | 操控 | 场景 | 目标与冲突 | 标签 | 判定 |
|---|---|---|---|---|---|---|
| 36 | Welcome to Vice City | J+L | Crosstown · Jack of Hearts | 见 Dre'Quan 与 Boobie，入住 Boobie 的公寓 | 🎬🚗 | 📝 |
| 37 | Dealer's Choice | J | Crosstown | 从 Tyrone 处取货 → 开车到交易点 → **处理冲突** → 送 Dre'Quan | 🚗🔫 | ✅ |
| 38 | Meet the Heders | J+L | Bayside 屋顶酒吧 → Port VC | Brian 引荐 Raul；Raul 的考验：**在港口集装箱里偷车 → 甩警 → 送到仓库** | 🚗🚨 | ✅⭐ |
| 39 | Dubious Provenance | J+L | 古董店（Capri） | 打听雕像来历 | 🎬 | 📝 |
| 40 | Mami Knows Best | L | Peacock Bay | 帮母亲清理待售房 → M7 帮派威胁 → **开挖掘机砸 M7 的房子** | 🚶🚗 | 🟡 挖掘机→重型货车 |
| 41 | South Leonida Real Estate | L | Hamlet | 母亲被 M7 绑架 → 跟车 → 被俘 → 帮 M7 头目选新据点 → **对抗叛变的 Viper** | 🚗🔫 | ✅ |
| 42 | Tyrone | J | — | 找 Tyrone 要活干 | 🎬 | 📝 |
| 43 | Here, Kitty Kitty | J | La Perle 营地 | 寻找 Charles → **步行追逐** | 🚶🚨 | ✅ |
| 44 | Kitty Litter Labs（可选） | J | 全城 | 烧毁合成毒品实验室 | 🔫 | ✅ 可选 |
| 45 | Car Service | L | Salton 帮派拆车厂 | 潜入找 Schafter V12 → **偷车 → 逃离 → 交给 Randy 的车行** | 🚗🚨 | ✅⭐ |
| 46 | Top Billing | J+L | Jack of Hearts → 家庭派对 | Dimez 演出被 DWNPLY 搅局，追去派对、**切断电源** | 🚶🕶 | 📝/🟡 |
| 47 | Boobie Time | J | Crosstown → Little Cuba | **给 Boobie 当司机**收账，结识销赃人 Yasmani | 🚗 | ✅ |
| 48 | First Impressions | J+L | Waxman Island → Rialto Islands | Raul 刚抢完 Fleeca 上车 → **Lucia 开车、Jason 和 Raul 压制警察** → 换车送 Raul（原来是诱饵） | 🚗🚨🔫 | ✅⭐（需车内射击/AI 枪手） |
| 49 | Caught Slipping | J+L | Bayside | 撞见入室盗窃 → **步行追小偷** ×2 → 把包存进仓储 | 🚶🚨 | ✅ |
| 50 | Crosstown Traffic | J+L | Vice River / 地铁 | 劫 Guardia Brothers 的船队货物：跟踪、上地铁、劫船、守船 | 🚤🚶🔫 | 🟡 船队→货车车队 |
| 51 | Credit Check | J+L | Stockyard 规划室 → 3 家 Fleeca | 认识 Raul 团伙 → **连抢三家 Fleeca 小银行 → 甩警** | 💰🚨 | ✅⭐ |
| 52 | Clonin' Keys, Makin' Gs | J+L | Ocean Beach | 装钥匙复制器，**偷高端车 Zorrusso** 交给 Randy | 🚗 | ✅ |
| 53 | Sinfrontera National Bank | J+L | Tequesta | 进银行**踩点**：摄像头、保安、电梯安保面板 | 🕶 | ✅ 短 |
| 54 | Security Expert | J+L | Waning Sands | 从卡特尔保护下**劫走 Nicole → 逃离** | 🕶🚗🚨 | ✅ |
| 55 | Ride or Die | J | Eris 旗舰店 | 假扮粉丝骗 DWNPLY 车钥匙 → **偷车 → 甩掉保镖与 Cash City 帮** | 🚗🚨 | ✅ |
| 56 | Company Property | J+L | Hamlet 机场 | 装运武器箱 → IAA 与警察突袭 → **护送货物逃离** → 结尾降落飞机 | 🚗🚨🔫✈️ | 🟡 剔除降落 |
| 57 | The Missing Link | L | Watson Bay 斗鸡场 | 接近卡特尔打手 Monty → **枪战杀出** → 审讯（吊在鳄鱼池上） | 🔫 | ✅ |
| 58 | Safe Word | J+L | Gil 的豪宅 | 混入派对 → 拳赛 → **用绞盘把保险箱拖出豪宅、拖过街道** | 👊🚗 | ✅（特殊拖拽） |
| 59 | Cooties | J+L | Crosstown | 拍 MV 时砸 DWNPLY 的车 → 驾车逃离 | 🚗 | ✅ 短 |
| 60 | Bricked Up | J+L | Rockridge · Venture Apartments | 替 Boobie 取货遭 **Méndez 腐败警察突袭** → 逃出公寓 → 接应 → 甩警 | 🔫🚨 | ✅⭐ |
| 61 | Hidden Charges | J+L | 东/南/西三座基站 | 为大劫案**在 3 座通信基站安放炸药** | 🚗🚶 | ✅⭐ |
| 62 | The Cartel Heist | J+L | Tequesta · Sinfrontera 银行 | **起爆基站 → 控制大厅 → 金库破解 → 抢 10 捆现金 → SWAT 突入 → 巴士突围 → 高速追逐**（两种结局） | 💰🔫🚨 | ✅⭐（直升机敌人替换） |

### 第 4 章 Vice City, Baby（Vice City / Vice Beach）

| # | 任务 | 操控 | 场景 | 目标与冲突 | 标签 | 判定 |
|---|---|---|---|---|---|---|
| 63 | Ocean Beach | J+L | Y Hotel | 入住 Valentina 安排的套房 | 🎬 | 📝 |
| 64 | Another Life | J+L | Washington Beach | Lucia 回忆与儿子 Tomás 的最后一个早晨 | 🎬 | 📝 |
| 65 | Company Cars | J+L | Status Auto Imports | 挑新车 → **追 Lucia → 竞速回 Y Hotel** | 🏁 | ✅ |
| 66 | Lawyer Up | J+L | Downtown 律所 | 见律师 Abe Gonzalez | 🎬 | 📝 |
| 67 | Party Hard | J+L | Megamundo 总部 | 给明星 Andrés 当保镖 → FAP 劫持人质 → **楼梯间消灭枪手、救人** → 直升机撤离 | 🔫✈️ | 🟡 剔除直升机 |
| 68 | Heavy Lifting | J+L | Ajax Gym | 潜入健身房搜包、困住 Nate → **跟踪健美团伙** | 🕶🚗 | ✅ |
| 69 | Photo/Shoot | J+L | Tequesta 摩天楼 | 拍宣传照 → Dre'Quan 被 Cash City 绑走 → **追车 → 营救** | 🚨🔫 | ✅ |
| 70 | Making Gainz | L | Ajax Gym | 与 Nate 健身拉近关系 | 🎬 | 📝 |
| 71 | Watch It | J | Washington Island | 见名表贩子 → **逃离** | 🚗🚨 | ✅ |
| 72 | Cash Injections | L | Ocean Beach | 帮 Nate 卖药遭伏击 → **保护 Nate → 追回被抢的车 → 甩警** | 🔫🚨 | ✅ |
| 73 | Amateur Hour | L | Washington Beach | **拦截“Coochie Camper”**帮 Cisco 讨债 | 🚗🚨 | ✅ |
| 74 | Dirty Work | J+L | Velvet Palm 汽车旅馆 | 偷拍 Raina 离间团伙 | 🕶 | 📝 |
| 75 | Too Much Baggage | J | VCIA 机场 | 当行李搬运工，**开行李拖车**、安放窃听设备 | 🚗🕶 | ✅（地面） |
| 76 | Adventures in Babysitting | J | Starfish Island · The Vault 夜店 | 保护 Andrés → FAP 绑架 → **护送到直升机坪并防守** | 🔫 | ✅（直升机仅作撤离道具） |
| 77 | Fresh Evidence | J | Starfish Island 豪宅 | 潜入 Dante Fresh 豪宅偷勒索材料 → 快艇逃离 → 甩警 | 🕶🚤🚨 | 🟡 快艇→跑车 |
| 78 | Power Play | L | Salton | 随 Kordell 团伙**抢运钞车**（摆锥桶拦路 → 掩护 → 抢车 → 甩警），Jason 趁机偷看计划 | 💰🔫🚨 | ✅⭐ |
| 79 | Child's Play | J+L | 采石场 / 水泥厂 | **救出被 FAP 绑架的 Rafa → 追击叛徒 Gustavo** | 🔫🚨 | ✅⭐ |
| 80 | Headliners | J+L | VYB 夜店 | 布置演出 → DWNPLY 来砸场 → **打退打手、救出被扣的 Dimez** | 👊🔫 | ✅ |
| 81 | Close Surveillance | J | Ocean Beach | **操控无人机**跟踪健美团伙、进公寓装摄像头 | ✈️🕶 | ⛔（无人机） |
| 82 | Delivery Method | J | TSS 安检公司 | 潜入办公楼黑电脑、**制造疏散** | 🕶 | ✅ 短 |
| 83 | Team Building | L | 地下格斗场 | **地下拳赛** → 与 Raul 对峙 | 👊 | ✅ |
| 84 | Fully Catered | J/L | VCIA | **偷机场餐车 → 送到 Rockridge**（被发现则先甩警） | 🚗🚨 | ✅⭐ |
| 85 | VCIA Takedown | J+L | VCIA 机场 | 截胡健美团伙的机场金库劫案：餐车潜入、天台限时潜行、停机坪枪战、**开卡车追飞机/追货车**；Lucia 在机舱内搏斗、最终客机迫降海湾 | 💰🔫🚨✈️ | 🟡 剔除机舱/迫降段 |
| 86 | Sunset | J+L | Raul 的船屋 | 发现被折磨濒死的 Raul（Valentina 出卖）→ **逃离警察** → 守船 | 🔫🚨🚤 | 🟡 船段改车 |
| 87 | Starting From Zero | J+L | Aqua Stadium / 仓储 | 取回硬盘与雕像，见到 Giorgio Gallo | 🎬 | 📝（关键剧情） |

### 第 5 章 Top of the World, Ma

| # | 任务 | 操控 | 场景 | 目标与冲突 | 标签 | 判定 |
|---|---|---|---|---|---|---|
| 88 | Bird in the Hand | J+L | 海岸警卫队基地 / 军事基地 | **驾直升机侦察、跳伞、潜入机库、抢直升机、火箭筒击落战机** | ✈️🕶🔫 | ⛔ |
| 89 | Taking Liberties | J+L | Giorgio 的 SPA | Giorgio 许诺总统特赦；阿尔巴尼亚杀手的最后通牒 | 🎬 | 📝 |
| 90 | VC Baby | J+L | Tequesta Retreat | Kat 临产 → 偷钥匙遥控器 → **限时开车送 Mattia/Kat 去医院** | 🚗 | ✅ |
| 91 | Doggie Bag | L | 港口邮轮 | **潜入邮轮**，用加料饼干迷晕缉毒犬 Rocco 抱走 → 直升机撤离 | 🕶 | 🟡 直升机→车/码头撤离 |
| 92 | Operation Savage Glory | J+L | 大桥 / 货轮 / 海岸警卫队基地 | 桥墩装炸药、**直升机狙击**、潜水、潜入基地、**吊网上防守** | ✈️🚤🔫 | ⛔（地面段可提炼） |
| 93 | Protective Custody | J+L | Downtown 警局 | 遭 Giorgio 背叛被捕 → **牢房伏击 → 警局突围（堵门、军械库、守警局）→ 顶住 NOOSE 突击 → 击败 Méndez 特遣队** | 🔫🚶 | ✅⭐ |
| 94 | The End of the Road | J+L | Giorgio 顶层公寓 → Cal 家 → Fleming Key | **强攻顶层公寓**夺回硬盘、对抗武装直升机、救 Lucia、驾车撤离 | 🔫🚗 | 🟡 直升机敌人替换 |

---

## 2. 已跳过的飞行类任务 / 桥段清单（供设定与开发核对）

> 原则：**飞行为核心玩法的任务整条跳过（⛔）**；飞行只是片段的任务**剔除该片段**、保留地面部分（🟡）。Demo 无飞行模式，也没有直升机/飞机 AI 与渲染层。

### 2.1 整条跳过（⛔）

| # | 任务 | 飞行内容（来源 [3]） | 跳过原因 | 可选提炼的地面片段 |
|---|---|---|---|---|
| 14 | Down to Earth | 驾驶 Brian 的水上飞机飞往 Bobcat Bay、空投点降落、空中/水面交战 | 飞行驾驶贯穿全程 | 无（仅剧情：Lucia 首次参与走私、假释官上门） |
| 15 | Clear Skies | 滑行起飞、拦截并护航 Pilot Pete 的飞机、飞往下一跑道 | 前半段为飞行驾驶 | ✅ 可提炼：Henry J Edwards 机场**地面交易遭 Final Chapter 摩托帮伏击 → 救 Donnie → 抢车追上** |
| 81 | Close Surveillance | 操控间谍无人机飞往 The Calique 屋顶、空中跟踪 | 无人机 = 飞行操控 | 🟡 可提炼：**驾车跟踪健美团伙 → 潜入公寓安放摄像头 → 撤离** |
| 88 | Bird in the Hand | 驾直升机侦察海警基地、飞往大桥、跳伞降落到船上、抢军用直升机、火箭筒击落战机 | 飞行 + 跳伞 + 空战 | 🟡 可提炼：**下水道潜入军事基地 → 打开机库门 → 防守**（需替换为“抢装甲车”收尾） |
| 92 | Operation Savage Glory | Jason 在直升机上狙击货轮与海警基地、Lucia 潜水装炸药、吊网空中防守 | 空中狙击 + 水下 + 吊网 | 🟡 可提炼：**潜入海警办公楼 → 打开卷帘门 → 防守货物被拖出**（地面守点） |

### 2.2 剔除飞行片段、保留地面主体（🟡）

| # | 任务 | 被剔除的飞行片段 | 替换建议 |
|---|---|---|---|
| 2 | Gone Fishing | 结尾驾驶水上飞机穿越风暴飞回船坞（另含驾船收包） | 营地救人后**抢一辆皮卡沿沼泽土路逃回** |
| 17 | Swamped | 乘直升机营救 Lori | 改为**驾车冲进养猪场接 Lori** |
| 56 | Company Property | 结尾“Land the plane”（降落飞机） | 以**护送武器货车抵达规划室**为结束 |
| 67 | Party Hard | 登上直升机并降落到直升机坪 | 改为**护送 Navarro 一家冲到地下车库上车撤离** |
| 76 | Adventures in Babysitting | 把 Andrés 送上直升机（玩家不驾驶） | 直升机仅作背景道具；或改为**防守到防弹车抵达** |
| 85 | VCIA Takedown | Lucia 在客机机舱内战斗、拉杆稳定飞机迫降海湾 | 保留地面：餐车潜入 → 天台限时潜行 → 停机坪枪战 → **开卡车追滑行的飞机 / 追逃跑货车**；结尾以过场文字交代迫降 |
| 91 | Doggie Bag | 抱着 Rocco 登直升机撤离 | 改为**抱狗冲下舷梯 → 码头上车撤离** |

### 2.3 地面任务中出现“敌方直升机”的处理

| # | 任务 | 原内容 | Demo 替换 |
|---|---|---|---|
| 62 | The Cartel Heist | 巴士防守时“击退警用直升机” | 替换为 **3★ 警车 + 装甲 SWAT 车** 追击 |
| 94 | The End of the Road | 分散直升机注意、躲避直升机 | 替换为 **屋顶狙击手 / 装甲车** |

### 2.4 非飞行但以水上为核心、暂缓（⚓，供参考，不属于“飞行跳过”）

Island Dreams（潜水）、Day Release（快艇/水上摩托）、Recalibration（钓鱼）；Crosstown Traffic / Fresh Evidence / Sunset 的船段已在上表改造为陆地版本。Demo 规则：水域不可进入、无船（`00_overview_mvp.md` §2.2）。

---

## 3. 优先复刻的地面任务规格（14 个）

> 每个任务标注：**地图区域**（对应 [01 文档](01-map-leonida.md) 方案 A 的区块）、**出场角色**、**载具类型**（映射到 Demo 现有 5 款：`compact`/`taxi`/`muscle`/`cruiser`/`van`）、**玩法机制**、**需要的新系统**。时长按 Demo“3~5 分钟短任务”压缩。

### 3.1 P0 —— 现有系统即可落地（换皮 + 新数据）

#### M1 · 扣押场夺车（原型：#6 Unwanted Attention）
- **原作流程**：和 Cal 开车到 Hamlet 警察扣押场 → 搜出红色 Phoenix → 甩掉警察 → 开去 Pay 'n' Spray 喷漆 → 交到 Brian 的车库 [3][4]。
- **Demo 区域**：大陆 Salton/Rockridge 一侧新增“警察扣押场”（复用废车场围栏 + 警局配色）→ 快喷车坊 → 交车点。
- **角色**：Jason（玩家）、Cal（AI 跟随，可只做文本）。
- **载具**：`muscle`（红色，对应 Phoenix 肌肉车）；追兵 `cruiser`。
- **机制**：步行潜入 → 偷车即触发 2★ → 甩警或喷漆清星 → 带星不能交车（**与现有《限时黑货递送》规则完全一致**）。
- **新系统**：无。**建议作为第一个 GTA 6 换皮任务。**

#### M2 · 早餐连环劫（原型：#30 Breakfast Run）
- **原作**：Lucia 依次抢 Hank's Waffles 餐馆 → 酒类店 → 二手店 → 上车甩警，限时完成 [3][4]。
- **Demo 区域**：一条商业街上 3 个 `RobberyTarget(store)`（Little Cuba 店面街）。
- **角色**：Lucia（玩家）、Jason（AI 司机或文本）。
- **载具**：`compact`。
- **机制**：进店触发圈 → 举枪威胁倒计时（按住开火键 3 s 代替“威胁柜员”）→ 拾取 `cash` → 热度累加（第 1 家 1★、第 3 家 2★）→ 总计时器 → 甩警结算。
- **新系统**：`RobberyTarget` 实体 + “威胁读条”交互（小）。

#### M3 · 三连 Fleeca（原型：#51 Credit Check）
- **原作**：在 Stockyard 规划室见 Raul 团伙（Andrea、Karim、Felipe），选面具、拿染色包干扰器 → 连抢三家 Fleeca 小银行 → 甩警 → 回公寓 [3]。
- **Demo 区域**：Stockyard 规划室（任务发布）→ Fleeca#1/#2/#3（三个街区）。
- **角色**：Jason + Lucia（玩家可选一人，另一人做 AI 司机）、Raul（发布）。
- **载具**：`compact` 或 `taxi`（低调车）。
- **机制**：“停在银行外 → 进门 → 抢劫读条 → 出门”×3，热度逐家升到 3★，最后一家出门即遇路障。
- **新系统**：同 M2；3★ 路障复用现有。

#### M4 · 拆车厂偷车（原型：#45 Car Service）
- **原作**：Lucia 潜入 Salton 帮派拆车厂找 Schafter V12 → 偷车 → 逃离 → 交给 Randy 的车行 [3]。
- **Demo 区域**：Salton 拆车厂（复用废车场）→ Balsero 车行（交车点）。
- **角色**：Lucia；敌对帮派 NPC（步行，持 pistol）。
- **载具**：`muscle`（豪车替身）；帮派追车 `compact`。
- **机制**：步行进入 → 帮派敌对区（被发现即交火）→ 上车 → **帮派车追击（非警察）** → 交车。
- **新系统**：**帮派敌对阵营**（MVP 只有警察；需加最小“帮派 NPC + 追车”）。

#### M5 · 集装箱里的车（原型：#38 Meet the Heders 后半）
- **原作**：Raul 的考验——在 Port VC 码头搜 Scoop 集装箱、撬开取出车辆 → 甩警 → 送仓库；后备箱里竟有一颗人头 [3]。
- **Demo 区域**：Port VC 集装箱码头（**直接复用 Harbor West 码头作业区**）。
- **载具**：`van`（开去码头）→ `muscle`（集装箱里的车）。
- **机制**：在 8 个集装箱中搜索正确编号（交互键）→ 撞开出箱 → 2★ → 交车；交车后弹出“后备箱人头”文本彩蛋。
- **新系统**：集装箱交互（复用 `MissionTrigger`）。

#### M6 · 三座基站（原型：#61 Hidden Charges）
- **原作**：为大劫案在东/南/西三座通信基站安放炸药，每少一个，劫案中警察响应时间越短（满 3 个约 11 分钟）[3][5]。
- **Demo 区域**：`CellTower(E/S/W)` 三点分布在地图三边。
- **载具**：`van`（Karim 的车）。
- **机制**：限时多点驾驶 + 下车安放读条；**安放数量写入存档变量 `heist_towers`，影响 M10 的警察到达延迟**。
- **新系统**：任务间变量传递（小）。

### 3.2 P1 —— 需要少量新系统

#### M7 · 诱饵车（原型：#48 First Impressions）
- **原作**：Raul 刚抢完 Fleeca 坐进 Lucia 的车，Lucia 驾驶、Jason 与 Raul 压制警察 → 到 Rialto Islands 停车场换面包车 → 送走 Raul；原来他们只是另一起劫案的诱饵 [3]。
- **Demo 区域**：Waxman/Rialto（堤道 → Vice Beach 岛西侧停车场）。
- **载具**：`compact` → `van`。
- **机制**：开局即 2★ → 玩家驾驶，**AI 搭档自动向追兵开火**（替代车内射击）→ 到换车点下车换车 → 星数清零结算。
- **新系统**：**AI 乘客射击**（或把 P1 车内射击提前）。

#### M8 · 公寓突袭（原型：#60 Bricked Up）
- **原作**：去 Rockridge 的 Venture Apartments 替 Boobie 取货，遭 Méndez 腐败警察突袭 → 逃出公寓 → 接应搭档 → 甩警 → 回 Jack of Hearts [3]。
- **Demo 区域**：Rockridge 公寓楼（外部停车场 + 楼门）。
- **载具**：任意抢来的车。
- **机制**：进门 → “淡出”室内过场 → 出门即 3★ + 警察包围停车场 → 突围抢车 → 甩警。
- **新系统**：开局即 3★ 包围生成器（复用路障/警察出生）。

#### M9 · 运钞车（原型：#78 Power Play）
- **原作**：Lucia 随 Kordell 团伙抢运钞车：摆锥桶拦路 → 跟随 → 掩护团伙 → 抢车甩警 [3]。
- **Demo 区域**：大陆东西主干道。
- **载具**：运钞车（新车型 `armored`，可用 `van` 换皮 + 高耐久）。
- **机制**：在路线上放置 3 个锥桶道具 → 运钞车 AI 停下 → 守点 30 s（保安交火）→ 夺车 → 3★ 甩警。
- **新系统**：可放置道具、`armored` 车型。

#### M10 · 卡特尔银行大劫案（原型：#62 The Cartel Heist，Demo 终章）
- **原作**：起爆基站 → 进银行等信号 → 打晕保安、控制大厅人质 → Lucia 带经理下金库关安保 → Jason 清楼层与天台备用终端 → 破解金库（钻孔 / 线缆摄像头 / 稳住门）→ 抢 10 捆现金 → 全拿到则 Felipe 开逃跑车完美撤离，否则 SWAT 突入 → 巴士突围 → 高速追逐。完美结局 $150,000、紧急撤离 $100,000 [5][3]。
- **Demo 区域**：Tequesta · Sinfrontera 银行（外部）→ 堤道 → 高架主干道。
- **角色**：Jason、Lucia、Raul、Nicole、Felipe（司机）。
- **载具**：`van`（逃跑车）/ 巴士（新车型 `bus` 或 `van` 放大）；追兵 `cruiser` + SWAT 车。
- **Demo 化流程**：①开车到银行（`heist_towers` 决定 3★ 来临前的倒计时 0/60/120/180 s）→ ②“淡出”室内阶段：**金库小游戏**（3 段 QTE 代替钻孔）+ 现金拾取计时（10 个 `cash`，室内用单屏 2D 小场景或 UI 浮层）→ ③结局分支：全拿 = 直接上逃跑车、仅 1★；未全拿 = 出门即 3★ + 路障，护送巴士冲过堤道。
- **新系统**：分支结局、QTE、可选的“室内单屏小场景”。

#### M11 · 医院突围（原型：#22 Discharge Time）
- **原作**：Lucia 赶到 Vice City Hospital，腐败警察与蒙面人围攻 → 找到受伤的 Jason → 自卫 → 爬向手枪 → 守住救护车撤离 [3]。
- **Demo 区域**：医院（可放在大陆 Downtown；复用诊所 `C` 地标放大）。
- **载具**：救护车（`van` 换皮，白红配色）。
- **机制**：外部交火守点 → 背起 Jason（移动减速）→ 上救护车 → 2★ 追逐。

#### M12 · 采石场救人（原型：#79 Child's Play）
- **原作**：去采石场交易 → 望远镜找 Rafa → 救人、保护 Andrés → 叛徒 Gustavo 带走 Rafa → 追车 → 解决 Gustavo [3]。
- **Demo 区域**：地图边缘工业区（Salton / 码头作业区复用为水泥厂）。
- **载具**：`muscle` 追 `van`。
- **机制**：步行交火 → 目标 NPC 跟随 → 追车（逼停目标车辆）。
- **新系统**：**逼停/撞停目标车**判定（现有损毁系统可支撑）。

#### M13 · 警局越狱（原型：#93 Protective Custody）
- **原作**：被 Giorgio 出卖后被捕 → 牢房遭伏击 → 堵门、上楼、翻栏杆 → 进军械库 → 守警局 → 打通去仓库的路 → 顶住 NOOSE 突击 → 与 Jason 会合 → 击败 Méndez 特遣队 [3]。
- **Demo 区域**：**复用港湾西区警局 `LM_POLICE`** 外部 + 停车场。
- **机制**：从警局门口出生（无武器，fist）→ 军械库拾取点（pistol/smg/armor）→ 波次守点 → 冲出停车场。
- **新系统**：波次刷怪器、敌对警察不会“逮捕”只会射击（Busted 规则在此任务关闭）。

#### M14 · 机场餐车（原型：#84 Fully Catered）
- **原作**：绕到餐饮公司停车场右侧爬上屋顶、跳到中间那辆 Plane & Simple 餐车旁撬锁 → 开到 Rockridge 交车，被发现就先甩警 [3]。
- **Demo 区域**：机场外围（VCIA 货运区 → Rockridge）。
- **载具**：餐车（`van` 换皮，升降车厢装饰层）。
- **机制**：潜行接近（被看到 → 1★）→ 偷车 → 交车。

---

## 4. 将 GTA 6 主线浓缩成 Demo 任务链（建议）

```text
序章  Prologue（抢柜员 → 甩警，教学）
  ↓
第一幕 · Keys 精简（可选 Level）
  M1 扣押场夺车 → Clean Up After Donnie（夺货）→ Tourist Trap（取包遇伏，地面版）→ M11 医院突围
  ↓
第二幕 · Port Gellhorn 精简（可选 Level）
  Moses（偷车教学）→ M2 早餐连环劫 → Afternoon Delight（抢保险箱 + 甩摩托帮）
  ↓
第三幕 · Vice City（主 Level，P0）
  M5 集装箱里的车 → M4 拆车厂偷车 → M7 诱饵车 → M3 三连 Fleeca → M8 公寓突袭
  → M6 三座基站 → M10 卡特尔银行大劫案（Demo 主线高潮）
  ↓
终幕（P1/P2）
  M9 运钞车 → M14 机场餐车 → VCIA Takedown（地面版）→ M13 警局越狱 → The End of the Road（地面版）
```

---

## 5. 给开发的系统缺口清单

| 缺口 | 需要的任务 | 优先级 | 备注 |
|---|---|---|---|
| `RobberyTarget` + 威胁读条 | M2、M3、Prologue | P0 | 小 |
| 帮派敌对阵营（步行 + 追车） | M4、Slam Dunk、Ride or Die | P0 | MVP 只有警察 |
| 任务间变量（如 `heist_towers`） | M6 → M10 | P0 | 小 |
| AI 搭档（跟随 / 乘客射击） | M7、M10、多数 J+L 任务 | P1 | 可替代车内射击 |
| 双主角切换 | 第 3 章起大部分任务 | P2 | Demo 可先固定单角色 |
| 开局星级 / 包围生成器 | M8、M11 | P1 | 复用路障 |
| 新车型：`armored`、`ambulance`、`bus`、`catering` | M9、M11、M10、M14 | P1 | 多数可由 `van` 换皮 |
| 逼停目标车判定 | M12、VCIA Takedown 追货车 | P1 | 复用损毁 |
| 波次刷怪 + 关闭 Busted | M13、M10 紧急撤离 | P1 | — |
| 室内（单屏小场景或 UI 浮层） | M10 金库、M8、M11 | P2 | MVP 不做室内，先用淡出浮层 |
| 4~5 星 / NOOSE / SWAT | M10、M13 | P2 | MVP 封顶 3★ |
| Level 切换 | 第一、二幕 | P2 | 见 01 文档方案 B |

---

## 附录 A：逐任务来源链接（PowerPyx）

> 下表由脚本根据 PowerPyx 任务页抓取生成，并于 2026-11-30 用 curl 逐一复测（全部 HTTP 200）。“起点”为 PowerPyx 标注的 Starting Location 原文。#42 Tyrone 与 #44 Kitty Litter Labs 未匹配到 PowerPyx 独立任务页（名称见 PC Gamer / GamesRadar [1][2]），其余 92 条均附链接。

| # | 任务 | 起点（PowerPyx 原文） | 发布人 | 链接 | 复测 |
|---|---|---|---|---|---|
| 1 | Prologue | Hamlet Prison | Lucia | https://www.powerpyx.com/gta-6-prologue-walkthrough/ | 200 |
| 2 | Gone Fishing | Mariana County | Cal | https://www.powerpyx.com/gta-6-gone-fishing-walkthrough/ | 200 |
| 3 | Gear Up | Mariana County > Key Lento | Jason | https://www.powerpyx.com/gta-6-gear-up-pick-up-another-gun-walkthrough/ | 200 |
| 4 | Just A Scratch | Mariana County > Key Lento | Jason | https://www.powerpyx.com/gta-6-just-a-scratch-fix-your-car-walkthrough/ | 200 |
| 5 | Lab Fees | Mariana County > Key Lento | Jason | https://www.powerpyx.com/gta-6-lab-fees-collect-brians-rent-walkthrough/ | 200 |
| 6 | Unwanted Attention | Mariana County > Key Lento | Cal | https://www.powerpyx.com/gta-6-unwanted-attention-go-see-cal-walkthrough/ | 200 |
| 7 | Pipework | Mariana County > Key Lento | Brian, Mandy | https://www.powerpyx.com/gta-6-pipework-collect-mandys-rent-walkthrough/ | 200 |
| 8 | Hey Arnold! | Mariana County > Key Lento | Brian | https://www.powerpyx.com/gta-6-hey-arnold-meet-brian-walkthrough/ | 200 |
| 9 | Island Dreams | Mariana County > Key Lento | Kenton Rees | https://www.powerpyx.com/gta-6-island-dreams-work-for-kenton-walkthrough/ | 200 |
| 10 | Feng Shui | Mariana County > Key Lento > Jason’s House | Cal (via phone message) | https://www.powerpyx.com/gta-6-feng-shui-meet-cal-walkthrough/ | 200 |
| 11 | Coming Home | Vice Dale County > Hamlet | Lucia | https://www.powerpyx.com/gta-6-coming-home-lucias-release-walkthrough/ | 200 |
| 12 | Buck Me | Mariana County > Key Lento | Lucia (via phone call) | https://www.powerpyx.com/gta-6-buck-me-set-up-bank-account-walkthrough/ | 200 |
| 13 | Clean Up After Donnie | Vice Dale County > Hamlet | Donnie (via phone call) | https://www.powerpyx.com/gta-6-clean-up-after-donnie-donnies-drop-walkthrough/ | 200 |
| 14 | Down To Earth | Mariana County > Key Lento | Brian | https://www.powerpyx.com/gta-6-down-to-earth-walkthrough/ | 200 |
| 15 | Clear Skies | Mariana County > Southwind | Brian (via phone call), then Donnie in person | https://www.powerpyx.com/gta-6-clear-skies-join-donnie-on-a-job-walkthrough/ | 200 |
| 16 | Day Release | Mariana County > Key Lento | Mattia | https://www.powerpyx.com/gta-6-day-release-meet-mattia-kat-walkthrough/ | 200 |
| 17 | Swamped | Mariana County > Key Lento | Brian | https://www.powerpyx.com/gta-6-swamped-walkthrough/ | 200 |
| 18 | Don Gone | Mariana County > Key Lento | Brian | https://www.powerpyx.com/gta-6-don-gone-head-to-donnies-trailer-walkthrough/ | 200 |
| 19 | Recalibration | Mariana County > Key Lento > Jason’s House | Lucia | https://www.powerpyx.com/gta-6-recalibration-talk-to-lucia-walkthrough/ | 200 |
| 20 | Tourist Trap | Mariana County > Key Lento | Lucia, Mattia | https://www.powerpyx.com/gta-6-tourist-trap-take-up-mattias-offer-walkthrough/ | 200 |
| 21 | Home Sweet Home | Mariana County > Key Lento > Jason’s House | Lucia | https://www.powerpyx.com/gta-6-home-sweet-home-walkthrough/ | 200 |
| 22 | Discharge Time | Vice City Hospital | Lucia | https://www.powerpyx.com/gta-6-discharge-time-walkthrough/ | 200 |
| 23 | What's in the Bag? | Kelly County > Starlet Motel | Lucia | https://www.powerpyx.com/gta-6-whats-in-the-bag-walkthrough/ | 200 |
| 24 | Ambulance Chaser | Kelly County > Starlet Motel | Lucia | https://www.powerpyx.com/gta-6-ambulance-chaser-move-the-ambulance-walkthrough/ | 200 |
| 25 | Just Moved In | Kelly County > Starlet Motel | Lucia/Jason | https://www.powerpyx.com/gta-6-just-moved-in-walkthrough/ | 200 |
| 26 | Girls' Trip | Kelly County > Starlet Motel | Vicki | https://www.powerpyx.com/gta-6-girls-trip-find-painkillers-walkthrough/ | 200 |
| 27 | Moses | Kelly County > Port Gellhorn | Moses | https://www.powerpyx.com/gta-6-moses-take-a-vehicle-to-moses-walkthrough/ | 200 |
| 28 | Daily Driver | Kelly County > Port Gellhorn | Moses | https://www.powerpyx.com/gta-6-daily-driver-steal-the-crawler-for-moses-walkthrough/ | 200 |
| 29 | Slam Dunk | Kelly County > Port Gellhorn > Dunk’s Trailer | Dunk | https://www.powerpyx.com/gta-6-slam-dunk-walkthrough/ | 200 |
| 30 | Breakfast Run | Kelly County > Starlet Motel | Jason/Lucia | https://www.powerpyx.com/gta-6-breakfast-run-check-on-jason-walkthrough/ | 200 |
| 31 | Coffee Break | Kelly County > Starlet Motel | Jason/Lucia | https://www.powerpyx.com/gta-6-coffee-break-walkthrough/ | 200 |
| 32 | Afternoon Delight | Kelly County > Port Gellhorn | Vicki | https://www.powerpyx.com/gta-6-afternoon-delight-rob-vickis-boss-walkthrough/ | 200 |
| 33 | Thrillbillies | Kelly County > Thrillbilly Mud Club | Billy via Wyman | https://www.powerpyx.com/gta-6-thrillbillies-check-out-the-mud-club-walkthrough/ | 200 |
| 34 | Twist Wrist, Smash, Grab | Kelly County > Port Gellhorn | Billy | https://www.powerpyx.com/gta-6-twist-wrist-smash-grab-join-billy-on-a-job-walkthrough/ | 200 |
| 35 | Checking Out | Kelly County > Scarlet Motel | Lucia & Jason | https://www.powerpyx.com/gta-6-checking-out-move-to-vice-city-walkthrough/ | 200 |
| 36 | Welcome To Vice City | Automatically started after previous mission | Automatically started after previous mission | https://www.powerpyx.com/gta-6-welcome-to-vice-city-walkthrough/ | 200 |
| 37 | Dealer's Choice | Vice City > Crosstown | Dre’Quen | https://www.powerpyx.com/gta-6-dealers-choice-go-see-drequan-walkthrough/ | 200 |
| 38 | Meet The Heders | Vice City > Bayside | Brian | https://www.powerpyx.com/gta-6-meet-the-heders-walkthrough/ | 200 |
| 39 | Dubious Provenance | Vice City > Bayside (Part 1), Mariana County > Capri (Parts 2 & 3) | Jason/Lucia | https://www.powerpyx.com/gta-6-dubious-provenance-visit-the-antique-store-walkthrough/ | 200 |
| 40 | Mami Knows Best | Vice City > Peacock Bay | Mia Caminos | https://www.powerpyx.com/gta-6-mami-knows-best-catch-up-with-mia-walkthrough/ | 200 |
| 41 | South Leonida Real Estate | Mariana County > Hamlet | Mia | https://www.powerpyx.com/gta-6-south-leonida-real-estate-meet-mia-walkthrough/ | 200 |
| 42 | Tyrone | — | — | 未匹配到 PowerPyx 任务页 | — |
| 43 | Here, Kitty Kitty | Vice City > La Perle | Tyrone | https://www.powerpyx.com/gta-6-here-kitty-kitty-speak-with-tyrone-walkthrough/ | 200 |
| 44 | Kitty Litter Labs | — | — | 未匹配到 PowerPyx 任务页 | — |
| 45 | Car Service | Vice City > Salton | Raul | https://www.powerpyx.com/gta-6-car-service-steal-the-car-for-raul-walkthrough/ | 200 |
| 46 | Top Billing | Vice City > Crosstown | Dre’Quan | https://www.powerpyx.com/gta-6-top-billing-watch-the-real-dimez-walkthrough/ | 200 |
| 47 | Boobie Time | Vice City > Crosstown | Boobie | https://www.powerpyx.com/gta-6-boobie-time-talk-to-boobie-walkthrough/ | 200 |
| 48 | First Impressions | Vice Beach > Waxman Island | Raul | https://www.powerpyx.com/gta-6-first-impressions-meeting-with-raul-walkthrough/ | 200 |
| 49 | Caught Slipping | Vice City > Bayside | Jason/Lucia | https://www.powerpyx.com/gta-6-caught-slipping-walkthrough/ | 200 |
| 50 | Crosstown Traffic | Lucia – Vice City > Stockyard / Jason – Vice City > La Perle | Raul | https://www.powerpyx.com/gta-6-crosstown-traffic-meet-raul-walkthrough/ | 200 |
| 51 | Credit Check | Vice City > Crosstown | Raul | https://www.powerpyx.com/gta-6-credit-check-meet-rauls-crew-walkthrough/ | 200 |
| 52 | Clonin' Keys, Makin' Gs | Vice Beach > Ocean Beach | Randy | https://www.powerpyx.com/gta-6-clonin-keys-makin-gs-steal-the-zorrusso-for-randy-walkthrough/ | 200 |
| 53 | Sinfrontera National Bank | Vice City > Tequesta | Raul | https://www.powerpyx.com/gta-6-sinfrontera-national-bank-scope-out-the-bank-walkthrough/ | 200 |
| 54 | Security Expert | Leonard County > Waning Sands | Raul | https://www.powerpyx.com/gta-6-security-expert-walkthrough/ | 200 |
| 55 | Ride Or Die | Vice City > Crosstown | Dre’Quan | https://www.powerpyx.com/gta-6-ride-or-die-meet-drequan-walkthrough/ | 200 |
| 56 | Company Property | Vice-Dale County > Hamlet | Brian | https://www.powerpyx.com/gta-6-company-property-walkthrough/ | 200 |
| 57 | The Missing Link | Mariana County > Watson Bay | Andrea | https://www.powerpyx.com/gta-6-the-missing-link-meet-andrea-walkthrough/ | 200 |
| 58 | Safe Word | Vice City > Stockyard | Nicole | https://www.powerpyx.com/gta-6-safe-word-steal-the-practice-safe-walkthrough/ | 200 |
| 59 | Cooties | Vice City > Crosstown | Dre’Quan | https://www.powerpyx.com/gta-6-cooties-shoot-the-music-video-walkthrough/ | 200 |
| 60 | Bricked Up | Vice City > Bayside | Boobie | https://www.powerpyx.com/gta-6-bricked-up-return-to-the-apartment-walkthrough/ | 200 |
| 61 | Hidden Charges | Vice City > Stockyard | Karim | https://www.powerpyx.com/gta-6-hidden-charges-walkthrough/ | 200 |
| 62 | The Cartel Heist | Vice City > Stockyard | Raul | https://www.powerpyx.com/gta-6-the-cartel-heist-walkthrough/ | 200 |
| 63 | Ocean Beach | Vice City > Bayside | Jason/Lucia | https://www.powerpyx.com/gta-6-ocean-beach-walkthrough/ | 200 |
| 64 | Another Life | Vice Beach > Washington Beach | Lucia | https://www.powerpyx.com/gta-6-another-life-walkthrough/ | 200 |
| 65 | Company Cars | Vice Beach > Washington Beach | Santino | https://www.powerpyx.com/gta-6-company-cars-speak-to-the-concierge-walkthrough/ | 200 |
| 66 | Lawyer Up | Vice City > Downtown | Valentina | https://www.powerpyx.com/gta-6-lawyer-up-meet-abe-gonzalez-walkthrough/ | 200 |
| 67 | Party Hard | Vice-Dale County > VCIA | Valentina | https://www.powerpyx.com/gta-6-party-hard-work-personal-security-walkthrough/ | 200 |
| 68 | Heavy Lifting | Vice City > Crosstown | Raul | https://www.powerpyx.com/gta-6-heavy-lifting-bring-raul-the-hard-drive-walkthrough/ | 200 |
| 69 | Photo/Shoot | Vice City > Tequesta | Dre’Quan | https://www.powerpyx.com/gta-6-photoshoot-shoot-a-promo-walkthrough/ | 200 |
| 70 | Making Gainz | Vice City > Stockyard | Raul | https://www.powerpyx.com/gta-6-making-gainz-walkthrough/ | 200 |
| 71 | Watch It | Vice Beach > Washington Beach (Washington Island) | Dre’Quan | https://www.powerpyx.com/gta-6-watch-it-walkthrough/ | 200 |
| 72 | Cash Injections | Vice Beach > Ocean Beach | Nate | https://www.powerpyx.com/gta-6-cash-injections-hang-out-with-nate-walkthrough/ | 200 |
| 73 | Amateur Hour | Vice Beach > Washington Beach (Oldby Island) | Francisco | https://www.powerpyx.com/gta-6-amateur-hour-walkthrough/ | 200 |
| 74 | Dirty Work | Vice City > Stockyard | Andrea | https://www.powerpyx.com/gta-6-dirty-work-deal-with-raina-walkthrough/ | 200 |
| 75 | Too Much Baggage | Vice-Dale County > VCIA | Andrea | https://www.powerpyx.com/gta-6-too-much-baggage-scope-out-the-airport-walkthrough/ | 200 |
| 76 | Adventures In Babysitting | Vice Beach > Starfish Island | Andrés | https://www.powerpyx.com/gta-6-adventures-in-babysitting-work-security-for-andres-walkthrough/ | 200 |
| 77 | Fresh Evidence | Vice City > Crosstown | Dre’Quan | https://www.powerpyx.com/gta-6-fresh-evidence-walkthrough/ | 200 |
| 78 | Power Play | Vice City > Salton | Kordell | https://www.powerpyx.com/gta-6-power-play-help-kordells-crew-walkthrough/ | 200 |
| 79 | Child's Play | Vice City > Downtown | Andrés | https://www.powerpyx.com/gta-6-childs-play-rescue-rafa-from-kidnappers-walkthrough/ | 200 |
| 80 | Headliners | Vice Beach > Washington Beach | Dre’Quan | https://www.powerpyx.com/gta-6-headliners-help-with-the-launch-party-walkthrough/ | 200 |
| 81 | Close Surveillance | Vice Beach > Ocean Beach | Karim | https://www.powerpyx.com/gta-6-close-surveillance-spy-on-the-bodybuilders-walkthrough/ | 200 |
| 82 | Delivery Method | Vice City > Crosstown | Andrea | https://www.powerpyx.com/gta-6-delivery-method-help-andrea-walkthrough/ | 200 |
| 83 | Team Building | Vice Beach > Washington Beach (Oldby Island) | Kordell | https://www.powerpyx.com/gta-6-team-building-meet-kordell-walkthrough/ | 200 |
| 84 | Fully Catered | Vice-Dale County > VCIA | Raul | https://www.powerpyx.com/gta-6-fully-catered-steal-a-catering-truck-walkthrough/ | 200 |
| 85 | VCIA Takedown | Vice City > Stockyard | Raul | https://www.powerpyx.com/gta-6-vcia-takedown-walkthrough/ | 200 |
| 86 | Sunset | Vice Beach > Washington Beach | Jason/Lucia | https://www.powerpyx.com/gta-6-sunset-stop-by-the-front-desk-walkthrough/ | 200 |
| 87 | Starting From Zero | Vice City > Southside | Jason/Lucia | https://www.powerpyx.com/gta-6-starting-from-zero-walkthrough/ | 200 |
| 88 | Bird In The Hand | Vice City > Tequesta Retreat | Giorgio | https://www.powerpyx.com/gta-6-bird-in-the-hand-walkthrough/ | 200 |
| 89 | Taking Liberties | Vice City > Tequesta Retreat | Giorgio | https://www.powerpyx.com/gta-6-taking-liberties-walkthrough/ | 200 |
| 90 | VC Baby | Vice City > Tequesta Retreat | Mattia | https://www.powerpyx.com/gta-6-vc-baby-talk-to-mattia-walkthrough/ | 200 |
| 91 | Doggie Bag | Vice City > Tequesta Retreat | Vinny | https://www.powerpyx.com/gta-6-doggie-bag-meet-vinny-walkthrough/ | 200 |
| 92 | Operation Savage Glory | Vice City > Tequesta Retreat | Vinny | https://www.powerpyx.com/gta-6-operation-savage-glory-walkthrough/ | 200 |
| 93 | Protective Custody | Vice City > Downtown | Abe | https://www.powerpyx.com/gta-6-protective-custody-walkthrough/ | 200 |
| 94 | The End Of The Road | Mariana County > Key Lento | Jason/Lucia | https://www.powerpyx.com/gta-6-the-end-of-the-road-walkthrough/ | 200 |

## 附录 B：其他来源（2026-11-30 复测）

| 编号 | 来源 | 复测 |
|---|---|---|
| [1] | PC Gamer《Here's every GTA 6 mission and chapter》（2026-11-18）https://www.pcgamer.com/games/grand-theft-auto/gta-6-mission-list/ | WebFetch 成功 / curl 200 |
| [2] | GamesRadar+《Every GTA 6 mission and chapter》（2026-11-24 更新）https://www.gamesradar.com/games/grand-theft-auto/gta-6-mission-list/ | WebFetch 成功 / curl 200 |
| [3] | PowerPyx 逐任务攻略（见附录 A） | 全部 curl 200 |
| [4] | GTAWiki 任务总表（PS5 实机通关整理）https://grandtheftautowiki.com/missions | WebFetch 成功 / curl 200 |
| [5] | VGC《GTA 6 The Cartel Heist walkthrough》https://www.videogameschronicle.com/guide/gta-6-the-cartel-heist-walkthrough-save-nicole-perfect-ending/ ；VGC 攻略总站 https://www.videogameschronicle.com/guide/grand-theft-auto-6-complete-walkthrough-hub/ | WebFetch 成功（curl 被反爬 403） |
| [6] | Vice Atlas 任务表（多来源交叉比对，聚合站）https://www.vice-atlas.com/briefings/gta6-mission-list/ | WebFetch 成功 / curl 200 |
