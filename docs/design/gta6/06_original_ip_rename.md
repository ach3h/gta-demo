# 06 · 原创 IP 去敏改名方案（公开上线 / 广告版）

> 版本：**v1.0**（2026-12-01，`GTA-设定`）· 读者：`GTA-美术`、`GTA-开发`、QA、用户（拍板）
> 依据：用户已拍板「P0（Batch A→B→C）+ P1 手机触屏提上本轮 + 为公开上线/广告做完整原创 IP 去敏改名」。
> 扫描基线：2026-12-01 对 `game/` 真实文件逐条扫描（`project.godot`、`export_presets.cfg`、`icon.svg`、`data/story_cards.json`、`data/missions/*.json` 9 个、`levels/*.ldtk` 2 个、`assets/manifest.json`、`scripts/**/*.gd` 44 个、`scenes/main.tscn`），清单见 §7.2。
> 本文件**只给方案与替换表，不改任何游戏代码**；落地由 `GTA-开发` / `GTA-美术` 按 §7 执行，验收脚本 `docs/design-notes/ip_rename_scan.sh`。

---

## §0 总原则（开发必读）

1. **只改“玩家看得见”和“随包发布”的文本，不改内部 ID。** 任务 ID（`gta6_m1`…`gta6_m10`、`gta6_m1_vc`）、角色 key（`jason` / `lucia` / `lucia_prison` / `raul` / `felipe` / `cal`）、`giver` 值（`brian` / `raul` / `randy` / `boobie` / `impound` / `waxman`）、地标 / 区域 / 点位 ID（`LM_RAUL`、`LM_FLEECA_1`、`ZN_WAXMAN`、`TRIG_RAUL`…）、阵营 ID（`vcpd` / `vcpd_corrupt` / `gang_salton`）、`building_id`（`sinfrontera_bank`、`jack_of_hearts`、`y_hotel`…）、LDtk 实体类型（`AmmuNation`、`SprayShop`）、脚本类名与常量（`AmmuNation`、`SRC_VICE`、`is_vice_city()`）、地图 key（`vice_city` / `harbor_west`）、失败条件 key（`"wasted"` / `"busted"`）、故事卡 key（`card_ch4_ocean_beach`…）**一律保留**。理由：这些 key 贯穿 44 个脚本、`smoke_test.gd`、LDtk 与存档，改名回归风险远高于收益，且玩家看不到。
2. **玩家可见层（L1，上线前必须 0 残留）**：任务标题 / 简报 / 步骤提示 / 结算台词、剧情卡、角色显示名、HUD 与浮层文字、商店名、大字系统词、应用名与 Web 页标题、应用图标文字。
3. **随包元数据层（L2，上线前也要清，避免拆包 / 截图 / 主播翻包被抓）**：任务 JSON 的 `source` 字段、LDtk 实体 `desc` / `name` / `use` 字段、`manifest.json` 的 `project` / `desc`、导出文件名、存档路径、`config/description`。
4. **内部文件名层（L3，本轮不改）**：`vice_city.ldtk`、`gta6_m*.json`、`gta_ui_font.otf`、`gta_gba_*.hex`、`portrait_jason_48` 等资源 ID、`uid://b6gtaadvmain1`。可在正式商业化前统一做一次“资源重命名 + .import 重建”，本轮不动。
5. **名字的首字母对齐**：`mission_manager.gd:184` 用 `giver` 的首字母当雷达/地面标记字母（`brian→B`、`raul→R`、`randy→R`、`boobie→B`）。新名刻意保持同首字母（Buck / Rocco / Rurik / Bishop），**标记字母不用改代码**。
6. **生成器同步**：`data/missions/*.json` 由 `game/tools/make_missions.py` 生成、`levels/vice_city.ldtk` 由 `game/tools/vice_ascii_to_ldtk.py` 读 `docs/design-notes/vice_city_entities.json`（源头 `gen_vice_city_map.py`）生成。**必须改生成器/源数据再重生成**，否则下次重跑会把旧名写回来。
7. **命名红线**：新名不得含 GTA / Grand Theft Auto / Vice City / Rockstar / Take-Two / Leonida 及任何 GTA 系列角色、地名、帮派、品牌、电台、任务名；也避开了 2026-11 检索到的同类独立游戏已用名（Palmera Bay、Solara Bay、Neon Getaway、Redline Riviera、Coral Crown Hotel、Port Palmera 等），降低撞名风险。上线前建议用户再做一次商标库检索（中国商标网 + USPTO + Steam/itch 搜索），本文件不构成法律意见。

---

## §1 原创游戏标题与品牌定位

### 1.1 标题

| 项 | 中文 | 英文 |
|---|---|---|
| **主标题** | **《粉红警笛》** | **PINK SIREN** |
| 副标题（主菜单 / 商店页） | 米拉索湾之夜 | Mirasol Bay Nights |
| Slogan（主菜单底部 / Web 宣传首屏） | **引擎盖上是霓虹，后视镜里是警笛。** | **Neon on the hood. Sirens in the mirror.** |
| 备用 Slogan（广告短版） | 车要快，钱要热，夜要粉。 | Fast cars. Hot cash. Pink nights. |
| 一句话卖点（Web 描述 / 广告文案） | 一款 GBA 像素风俯视犯罪飞车游戏：在 80 年代霓虹海湾都市米拉索湾抢车、漂移、甩警、干一票大的。 | A GBA-style top-down neon crime-driving game: steal cars, drift, shake the cops and pull the big job in Mirasol Bay. |

命名理由：“Siren”一语双关——警笛（追逐）+ 海妖（迈阿密式危险魅力）；“Pink”直接对应色板 `neon_pink #FF5FA2`，Logo 与城市霓虹同色；两个英文词共 10 个字母，GBA 小字号也能放下；中文四字顺口，无任何 GTA 字样。

### 1.2 工程与发布配置（L1/L2）

| 文件 / 键 | 现值（实查） | 改为 |
|---|---|---|
| `game/project.godot` `config/name`（窗口标题、**Web `<title>`** 都取它；本工程未配置 `html/head_include`，无自定义 HTML 壳） | `"GTA Advance Sprite-Stack Demo"` | `"Pink Siren · 粉红警笛"` |
| `game/project.godot` `config/description` | `"Top-down 2.5D GBA GTA Advance style demo: …"` | `"Top-down GBA-style neon crime-driving game: sprite-stacked cars, drifting, heat stars and police chases in Mirasol Bay."` |
| `game/project.godot` 第 2 行注释 | `; GTA Advance style sprite-stacking demo …` | `; Pink Siren – GBA-style sprite-stacking crime-driving game …`（注释不随包，但顺手改） |
| `game/project.godot` 新增 | — | `config/use_custom_user_dir=true`、`config/custom_user_dir_name="pink_siren"`（桌面端存档目录不再随 `config/name` 暴露旧名；Web 端存在 IndexedDB，对玩家不可见） |
| `game/icon.svg`（**图标里画着白字 “GTA”**，Web favicon / 导出图标都用它） | `<text …>GTA</text>` | 改为 `PS` 两字母（`#FF5FA2` 填充 + `#2CE8F5` 1 px 描边），或由美术按 §1.3 出新 128×128 图标 |
| `game/export_presets.cfg` Linux `export_path` | `export/linux/gta_demo.x86_64` | `export/linux/pink_siren.x86_64` |
| `game/export_presets.cfg` Windows `export_path` | `export/windows/gta_demo.exe` | `export/windows/pink_siren.exe` |
| `game/export_presets.cfg` Web `export_path` | `export/web/index.html` | 不变（文件名无敏感词） |
| 存档 `scripts/mission/mission_vars.gd:11-12` `PATH` / `LEGACY_PATH`（P0 U7 存档 v2 正在并行开发，实查已改为 v2） | `"user://gta6_save_v2.json"`，兼容读旧 `"user://gta6_progress.json"` | `PATH = "user://pink_siren_save.json"`；`LEGACY_PATH` 依次兼容 `gta6_save_v2.json` → `gta6_progress.json`（一次性迁移，只影响内部测试员；公开玩家没有旧档）。若开发不想多一层迁移，**可保留 v2 文件名**（Web 端存于 IndexedDB、桌面端在自定义 user 目录内，玩家不可见），此时把 [C] 检查里的 `user://gta` 去掉即可——两种做法由开发择一 |
| 线上站点 / 广告落地页 | — | 页面 `<title>`：`Pink Siren · 粉红警笛 — 米拉索湾之夜`；域名 / 仓库名建议 `pink-siren` |

### 1.3 主菜单 Logo 视觉建议（给 `GTA-美术`）

- **画布**：主菜单在 480×270 逻辑分辨率下，Logo 区 224×64 px（整数缩放到 1080p = 4×）。
- **字形**：`PINK`（上行，粗体斜切 12°，像素“镀铬”字：顶部 1 px `white` 高光 → `neon_pink #FF5FA2` 主体 → `neon_pink_d #A8326E` 底部 2 px 阴影）；`SIREN`（下行，更宽更扁，`miami_cyan #2CE8F5` 霓虹灯管描边体，内部留空透出背景，外圈 1 px `ink #0F0E17`）。
- **“I” 的点** 换成一颗旋转警灯：左半 `neon_pink`、右半 `miami_cyan`，主菜单待机时 2 帧交替闪烁（呼应“警笛”）。
- **背景**：落日条纹（`deco_peach #FFC8A8` → `neon_pink` → `deco_lilac #C8A8E8` 的 5 条横带，下半被海平线切开）+ 两棵棕榈剪影（`ink`）+ 一辆红色肌肉车尾灯拖出 `neon_pink` 光轨。
- **中文标题**《粉红警笛》放在英文下方 12 px 像素字（Fusion Pixel），`white` + `neon_pink` 1 px 投影；副标题“米拉索湾之夜 · Mirasol Bay Nights”用 `bay_shallow #7FE0D8`。
- **禁止**：不使用 GTA 系列标志性的 Pricedown 类字体、黑底白框分格封面构图、“Vice City”式手写粉色草书 Logo；封面构图改为“单车 + 落日 + 双主角背影”的横幅，而非多格拼贴。
- **交付**：`ui/logo_pink_siren_224x64.png`（2 帧）、`ui/icon_pink_siren_128.png`、`ui/web_banner_1200x630.png`（社媒分享图，非像素缩放 5×）。

---

## §2 城市、区域与全部地标去敏映射表

### 2.1 大区 / 街区 / 自然地理

| 代码 / 地图 ID | 原名 | 新原创中文名 | 新原创英文名 | 美术招牌 / 外观备注 |
|---|---|---|---|---|
| 地图 key `vice_city`（**保留**） | Vice City（中文“罪城”） | **米拉索湾**（昵称“粉城”） | **Mirasol Bay** | 城市名首次出现在第三章剧情卡与加载提示；警车车门印 `MBPD` |
| —（州 / 地区，仅文本） | Leonida | 格尔佛拉州 | Gulfora | 车牌底字 `GULFORA · SUNSHINE COAST` |
| 东侧岛（x 55–77） | Vice Beach | 科奇纳岛 | Isla Coquina | 贝壳石（coquina）色立面，`deco_peach` / `bay_shallow` |
| 岛南段 | Ocean Beach | 粉彩一英里 | Pastel Mile | 粉彩 Art Deco 模块 `a`，霓虹腰线，旅游明信片感 |
| 岛北段 | Washington Beach | 救生塔滩 | Lifeguard Row | 沙滩上 2 座彩色救生塔道具（P1） |
| 大陆西北街区 | Stockyard | 锈铁街区 | Rust Row | 红砖仓库、铁皮屋顶 |
| 大陆中北街区 | Crosstown | 丝绒十字区 | Velvet Cross | 夜店霓虹、紫色街灯 |
| 大陆中部 | Downtown | 米拉索市中心 | Mirasol Downtown | 通用词，仅加城市前缀 |
| 大陆西中街区 | Bayside | 防波堤区 | Breakwater | 屋顶酒吧、旧公寓 |
| 大陆西南中街区 | Salton | 煤渣滩 | Cinder Flats | 拆车厂、灰色碎石地 |
| 大陆金融区 | Tequesta | 金盾区 | Escudo District | 玻璃幕墙、金色招牌 |
| 大陆西南街区 | Rockridge | 页岩坡 | Shale Hill | 灰褐公寓楼 |
| 大陆南中街区 | Balsero | 芒果街区 | Mango Row | 车行、喷漆铺、橙黄店招 |
| 南侧码头（`ZN_PORT_APRON`） | Port Vice City / Port VC | 鹈鹕港 | Pelican Docks | 集装箱、龙门吊、岸桥编号 `PD-01…` |
| 北湾中小岛（`ZN_WAXMAN`） | Waxman Island | 海鸥礁 | Gull Rock | 小停车场 + 灯塔剪影 |
| 南湾中小岛（`ZN_RIALTO`） | Rialto Islands | 苍鹭岛 | Heron Isle | 小停车场 + 红树林 |
| 北堤道 `CW_1` | （北堤道） | 海鸥堤道 | Gull Causeway | 路牌 `GULL CSWY` |
| 南堤道 `CW_2` | （南堤道） | 苍鹭堤道 | Heron Causeway | 路牌 `HERON CSWY` |
| 东 / 南外海 | 大西洋 | 塞壬海 | Siren Sea | 仅地图 / 文本 |
| G1 地图 key `harbor_west`（**保留**） | Harbor West（港湾西区，MVP 原创名，为统一去敏一并改） | 老锚港区 | Old Anchor Yard | 复用现有港口资产；屋顶编号改 `OA-` |
| G4 `keys_lento`（P2，仅文本） | Leonida Keys / Lento | 灯笼群岛 | Lantern Keys | — |
| G4 `port_gellhorn`（P2，仅文本） | Port Gellhorn | 哈利亚德港 | Port Halyard | — |
| P2 销赃点 | Little Cuba | 小马雷贡 | Little Malecón | 雪茄店、咖啡窗口 |

### 2.2 地标（`LM_*` / 基站 / 拆车厂，22 处）

| 代码 / 地图 ID | 原名 | 新原创中文名 | 新原创英文名 | 美术招牌 / 外观备注 |
|---|---|---|---|---|
| `LM_RAUL`（`raul_planning`） | Raul 规划室（Planning Room） | Rocco 的作战室 | Rocco's War Room | 无招牌，铁门 + 卷帘，门口一盏 `neon_pink` 小灯 |
| `LM_JOH`（`jack_of_hearts`） | Jack of Hearts 脱衣舞俱乐部 | 丝绒王牌俱乐部 | The Velvet Ace | **屋顶红心招牌改为霓虹扑克“A”+ 小皇冠**（`neon_pink` 描 `miami_cyan`），去掉“红心”元素；对外统一称“夜店 / 俱乐部” |
| `LM_BANK`（`sinfrontera_bank`） | Sinfrontera National Bank（国民银行） | 金盾国民银行 | Escudo National Bank | 门楣 `ESCUDO` 金色字 + 盾形徽标（`yellow`/`ochre`），地下车库标 `ENB` |
| `LM_YHOTEL`（`y_hotel`） | Y Hotel | 翠鸟酒店 | Hotel Halcyon | 竖排霓虹 `HALCYON`（`miami_cyan`），顶冠翠鸟剪影；**去掉单字母 “Y” 标** |
| `LM_FLEECA_1`（`fleeca`） | Fleeca #1（Crosstown 分行） | 阳光带储蓄 · 丝绒十字分行 | Sunbelt Savings – Velvet Cross | **品牌色从绿色改为珊瑚橙 + 奶油白**（`salmon` / `sand`），招牌带一个半落日图形；避免沿用原作绿色商业外观 |
| `LM_FLEECA_2` | Fleeca #2（Rockridge 分行） | 阳光带储蓄 · 页岩坡分行 | Sunbelt Savings – Shale Hill | 同上 |
| `LM_FLEECA_3` | Fleeca #3（Ocean Beach 分行） | 阳光带储蓄 · 粉彩一英里分行 | Sunbelt Savings – Pastel Mile | 同上 |
| `CELL_W` | 西基站 | 西信号塔 | West Relay | 围栏牌 `WAVECREST TELECOM`（浪尖电信） |
| `CELL_S` | 南基站 | 南信号塔 | South Relay | 同上 |
| `CELL_E` | 东基站（Vice Beach 沙滩） | 东信号塔（科奇纳岛沙滩） | East Relay | 同上 |
| `LM_SPRAY_W`（`spray`） | 快喷车坊·西（大陆 Balsero）/ Pay'n'Spray / Quick Spray | 闪色喷漆铺 · 芒果街店 | Flash Coat – Mango Row | 招牌一把喷枪 + 彩虹喷痕（`neon_pink`→`miami_cyan` 渐变），雷达图标同步改喷枪形 |
| `LM_SPRAY_E` | 快喷车坊·东（Washington Beach） | 闪色喷漆铺 · 救生塔滩店 | Flash Coat – Lifeguard Row | 同上 |
| `LM_ROOFBAR`（`rooftop_bar`） | Bayside 屋顶酒吧 | 顶层甲板酒吧 | Top Deck Bar | 屋顶遮阳伞 + 串灯 |
| `LM_STORAGE`（`storage`） | Big House Storage 仓储 | 保险箱自助仓 | Lockbox Self Storage | 橙色卷帘门，招牌一把挂锁 |
| `LM_SAFEHOUSE`（`safehouse`） | Boobie 提供的公寓（安全屋） | Bishop 的落脚屋（安全屋） | Bishop's Pad | 无招牌，门口存档图标 |
| `LM_POLICE`（`police`） | VCPD 警局 | MBPD 市中心分局 | MBPD Downtown Precinct | 屋顶 `MBPD` + 五角盾形警徽，蓝白配色 |
| `LM_IMPOUND`（`impound_booth`） | VCPD 扣押场岗亭 | MBPD 扣押场岗亭 | MBPD Impound Booth | 道闸 + `IMPOUND` 牌 |
| `LM_HOSPITAL`（`clinic`） | Vice City Hospital | 圣科奇纳医院 | St. Coquina Hospital | 红十字改为**绿色医疗十字**（避免红十字标志的法律问题），`ST. COQUINA` |
| `LM_CHOPSHOP`（院子） | Salton 帮派拆车厂 | 灰狗帮拆车厂 | Ash Dogs Chop Yard | 围栏上喷灰狗涂鸦 |
| `LM_AUTOWORLD`（`auto_world`） | Leonida Auto World（Randy 车行） | 鲁里克车宫（Rurik 的车行） | Rurik's Motor Palace | 金色皇冠 + 车轮招牌，`MOTOR PALACE` |
| `LM_VENTURE`（`venture_apts`） | Venture Apartments | 棕叶公寓 | Palmetto Arms | 门廊棕叶浮雕，`PALMETTO ARMS` |
| `LM_PORT_WH`（`warehouse`） | 港口仓库（复用 Harbor West 老码头仓库） | 鹈鹕港 7 号仓 | Pelican Docks Warehouse 7 | 屋顶编号 `PD-7` |

### 2.3 区域（`ZN_*`）与关键点（LDtk `name` / `desc` 随包字段，L2）

| 代码 ID | 原名（LDtk 现值） | 新中文名（直接写回 LDtk / `vice_city_entities.json`） | 新英文名 | 备注 |
|---|---|---|---|---|
| `ZN_PORT_APRON` | Port VC 码头作业区 | 鹈鹕港码头作业区 | Pelican Docks Apron | — |
| `ZN_RIALTO` | Rialto Islands 停车场（南堤道湾中小岛） | 苍鹭岛停车场（南堤道湾中小岛） | Heron Isle Lot | M7 换车点 |
| `ZN_WAXMAN` | Waxman Island 停车场（北堤道湾中小岛） | 海鸥礁停车场（北堤道湾中小岛） | Gull Rock Lot | M7 起点 |
| `ZN_IMPOUND_YARD` | VCPD 扣押场院子 | MBPD 扣押场院子 | MBPD Impound Yard | — |
| `ZN_POLICE_LOT` | VCPD 警局门前停车场 | MBPD 分局门前停车场 | MBPD Precinct Lot | — |
| `ZN_VENTURE_LOT` | Venture 停车场 | 棕叶公寓停车场 | Palmetto Arms Lot | M8 |
| `ZN_SPRAY_W_PAD` / `ZN_SPRAY_E_PAD` | 快喷·西停车坪 / 快喷·东停车坪 | 闪色·西停车坪 / 闪色·东停车坪 | Flash Coat West / East Pad | — |
| `ZN_STORAGE_D`、`ZN_CHOP_YARD`、`ZN_AUTOWORLD_D`、`ZN_RAUL_YARD`、`ZN_BANK_PLAZA`、`ZN_BANK_GARAGE`、`ZN_RAMP_E1/E2` | 仓储交车区 / 拆车厂院子 / 车行交车区 / 规划室院子 / 银行前庭 / 银行地下车库出入口 / 木栈道下滩坡道 | 不变（无专有名词） | — | — |
| 点位 `desc`：`Raul 规划室（Planning Room） 入口` | 同左 | `Rocco 的作战室 入口` | — | 其余点位见 §7.2-③ 全表 |

---

## §3 双主角与全部配角去敏映射表

| 代码 ID（**保留**） | 原名 | 新原创中文名 | 新原创英文名 | 保留人设与外貌特征 |
|---|---|---|---|---|
| `jason`（`chr_jason`） | Jason Duval | **科尔·莱德** | **Cole Ryder** | 退伍兵、在骗子堆里长大、替 Buck 跑活；冷静寡言务实。**反戴深蓝棒球帽** + 白背心 + 裸臂纹身点 + 卡其短裤；头像：棕短寸、胡茬、银链。代表台词改写：“出了事，我就在你身后。” |
| `lucia` | Lucia Caminos | **妮娜·索利斯** | **Nina Solís** | 从小被父亲教打架、为家人出头入狱后出狱，想让母亲过好日子；坚定自信、敢冒险。**深棕高马尾** + 小金圈耳环 + 白背心 + 浅蓝牛仔；代表台词改写：“在这城里，重要的只有你认识谁、手里有什么。” |
| `lucia_prison` | Lucia（序章囚服） | 妮娜（囚服） | Nina (Inmate) | 橙色囚服 + 右脚踝电子脚镣；HUD 提示“Nina：囚服 / 便装” |
| `raul`（`npc_raul`） | Raul Bautista | **罗科·萨尔瓦特** | **Rocco Salvat** | 老练银行劫匪、大劫案主谋，自信精算渐趋鲁莽；及肩棕发别耳后、修剪胡须、敞领白亚麻衬衫。首字母 R 与 `giver: raul` 标记一致 |
| `brian`（`npc_brian`） | Brian Heder | **巴克·哈兰** | **Buck Harlan** | 群岛老牌走私贩、科尔的老板，把 Rocco 引荐给两人；晒黑、渔夫帽、夏威夷衫（新增外观，原作外貌【待补】处由我们原创定稿）。首字母 B 与 `giver: brian` 一致 |
| `cal`（`npc_cal`） | Cal Hampton | **达斯蒂·派克** | **Dusty Pike** | 科尔最好的朋友、Buck 手下，胆小但忠诚，遇枪战就蹲；敦实、邋遢胡子、海滨休闲装 |
| `boobie`（`npc_boobie`） | Boobie Ike | **毕肖普·罗伊斯** | **Bishop Royce** | 米拉索湾街头传奇、丝绒王牌俱乐部老板、重潮唱片合伙人；光头、络腮胡、花衬衫、粗金链。首字母 B 与 `giver: boobie` 一致 |
| `drequan`（`npc_drequan`） | Dre'Quan Priest | **泰瑞尔“泰”·门罗** | **Tyrell "Ty" Monroe** | 科尔高中好友、重潮唱片合伙人；（外貌原【待补】，原创定稿：短脏辫、金框墨镜、运动夹克） |
| `randy`（`npc_randy`） | Randy Kozlov | **鲁里克·沃尔科夫** | **Rurik Volkov** | 俄裔高端赃车商、鲁里克车宫老板；金项链、白西装。首字母 R 与 `giver: randy` 一致 |
| `karim`（`npc_karim`） | Karim | **基普·纳瓦罗**（外号“静电”） | **Kip "Static" Navarro** | 团伙黑客/技术员；深色短发、白 T + 黑连帽衫 |
| `felipe`（`npc_felipe`） | Felipe | **蒂托·雷耶斯** | **Tito Reyes** | 团伙车手，大劫案临阵脱逃；（原创外观：飞行员夹克、后梳油头） |
| `nicole`（`npc_nicole`） | Nicole Park | **徐荷娜** | **Hana Seo** | 金盾银行金库设计者/安全专家，被卡特尔监控，被“请”入伙；（原创外观：齐耳短发、黑框眼镜、灰色职业套装） |
| `andrea`（`npc_andrea`） | Andrea | **吉吉·拉克** | **Gigi Lark** | 团伙通讯与伪装（发面具、无线电署名）；（原创外观：紫色波波头、耳麦） |
| `valentina`（`npc_valentina`） | Valentina | **塞莱斯特·莫罗** | **Celeste Moreau** | 团伙“银行家”（洗钱），安排两人入住翠鸟酒店，第四章后背叛；后梳银金色头发、金项链 |
| `yasmani`（`npc_yasmani`，P2） | Yasmani Cabrera | **奥斯瓦尔多·克鲁斯** | **Osvaldo Cruz** | 小马雷贡雪茄店老板、销赃人 |
| `mendez`（`npc_mendez`） | Capt. Aldo Méndez | **多里安·克罗尔警监** | **Capt. Dorian Kroll** | 腐败警察、主要反派之一，追杀两人抢“那只包”；手下“只开枪不逮捕”；复用警察模板换色（深色制服、无帽） |
| —（文本） | Tomás “Tommy” | 米洛 | Milo | 两人的儿子（动机，仅文本） |
| —（文本） | Giorgio Gallo | 洛伦佐·布兰特 | Lorenzo Brandt | “那只包”的主人、最终反派（仅文本） |
| —（文本，M9 P2） | Kordell 团伙 | 六街帮 | Sixth Street Crew | — |
| 通用 NPC | VCPD 巡警 / 腐败警察 / SWAT / 卡特尔保安 / 帮派打手 / 港口保安 | MBPD 巡警 / Kroll 特遣队 / MBPD 特警（SWAT）/ 黑兰卡特尔保安 / 灰狗帮打手 / 港口保安 | MBPD Officer / Kroll's Detail / MBPD SWAT / Black Orchid Guard / Ash Dog / Dock Guard | 外观沿用 02 §4 |

> 代码显示名（L1）只有 3 处函数：`player_controller.gd:105-106`、`partner_ai.gd:71-75`、`game.gd:325`，见 §7.2-②。`partner_ai.gd:76` 兜底 `character_id.capitalize()` 会把 `karim` / `nicole` 等 key 直接显示成原名，**必须补全 match 分支**（新增 `karim→Kip`、`nicole→Hana`、`boobie→Bishop`、`brian→Buck`、`randy→Rurik`、`drequan→Ty`、`valentina→Celeste`、`andrea→Gigi`、`mendez→Kroll`），兜底改为返回 `"同伙"`。

---

## §4 组织、警局、帮派、品牌、载具与系统提示词去敏映射表

### 4.1 组织 / 阵营 / 品牌

| 代码 ID（保留） | 原名 | 新原创中文名 | 新原创英文名 | 落地位置 / 外观 |
|---|---|---|---|---|
| `vcpd` | VCPD（Vice City Police Dept.） | 米拉索湾警察局 | **MBPD**（Mirasol Bay Police Department） | 警车车门 `MBPD`、HUD“通缉”文案不含机构名；警徽五角盾 |
| `vcpd_corrupt` | Méndez 特遣队 | Kroll 特遣队 | Kroll's Detail | M8 文本 |
| `swat` | SWAT | MBPD 特警 | MBPD SWAT | “SWAT 突入！”为通用词，**保留** |
| `cartel` | La Polilla Negra（卡特尔） | 黑兰卡特尔 | Black Orchid Cartel | M10 简报；银行保安臂章黑兰花 |
| `gang_salton` | Salton 帮派 | 灰狗帮 | Ash Dogs | M4 文本、围栏涂鸦 |
| `crew` | Raul 团伙 | 萨尔瓦特班底 | The Salvat Crew | 剧情卡（可选） |
| `ally` 唱片公司 | Only Raw Records | 重潮唱片 | Heavy Tide Records | 剧情卡、P1 电台广告 |
| 银行（小） | Fleeca | 阳光带储蓄 | Sunbelt Savings | `LM_FLEECA_*`，珊瑚橙配色 |
| 银行（大） | Sinfrontera National Bank | 金盾国民银行 | Escudo National Bank (ENB) | `LM_BANK`、劫案浮层标题 |
| 枪店（`ammu_nation.gd`，实体类型 `AmmuNation` 保留） | Ammu-Nation 武器店 | **热铅枪械** | **Hot Lead Guns** | 招牌一颗发红光的子弹 + `HOT LEAD`；菜单标题“热铅枪械”、交互提示“[E] 热铅枪械” |
| 喷漆铺（`spray_shop.gd`，实体 `SprayShop` 保留） | Pay'n'Spray / Quick Spray / 快喷车坊 | **闪色喷漆铺** | **Flash Coat** | 见 §2.2 |
| 集装箱品牌（`container_scoop` 道具 ID 保留） | Scoop（冰淇淋筒 logo） | **海鸥翼航运** | **Gullwing Freight** | `procedural_slices.gd:563` 屋顶白色冰淇淋筒标 → 白色海鸥翼标（2 条 V 形折线） |
| 仓储 | Big House Storage | 保险箱自助仓 | Lockbox Self Storage | — |
| 车行 | Leonida Auto World | 鲁里克车宫 | Rurik's Motor Palace | — |
| 公寓 | Venture Apartments | 棕叶公寓 | Palmetto Arms | — |
| 酒店 | Y Hotel | 翠鸟酒店 | Hotel Halcyon | — |
| 俱乐部 | Jack of Hearts | 丝绒王牌俱乐部 | The Velvet Ace | — |
| 电信 | （无） | 浪尖电信 | Wavecrest Telecom | 信号塔围栏 |
| 联邦机构（剧情文本，P2） | VCIA | 湾区联合调查局 | Bay Joint Task Force (BJTF) | — |

### 4.2 载具展示名

| 代码 ID（保留） | 现代码显示名（`vehicle_factory.gd:8-36`） | 结论 | 可选原创车型名（P1，上线前再做一次检索） |
|---|---|---|---|
| `compact` | 街车 Compact | 通用词，**保留** | 口袋 Pocket |
| `taxi` | 出租车 Taxi | 保留（车顶灯牌写 `MB TAXI`） | — |
| `muscle` | 肌肉跑车 Muscle | 保留 | 余烬 GT（Ember GT） |
| `cruiser` | 警车 Cruiser | 保留（车门 `MBPD`） | — |
| `van` | 厢式货车 Van | 保留 | — |
| `bus` | 公交车 Bus | 保留（车身 `MIRASOL TRANSIT`） | — |
| `swat_van` | SWAT 装甲车 | 保留 | — |
| `armored` | 运钞车 Armored | 保留（车身 `ESCUDO SECURE`） | — |
| `ambulance` | 救护车 Ambulance | 保留（车身 `ST. COQUINA`） | — |
| `catering` | 餐饮车 Catering | 保留 | — |
| 设计文档中的 Phoenix（原作车型） | 代码无 | 不得使用 | → 余烬 GT（Ember GT） |
| LDtk `desc` 中的 Schafter（原作车型） | `M4 目标车 muscle（Schafter 替身）` | 改为 `M4 目标车 muscle（黑色豪华轿车替身）` | — |

### 4.3 P1 车载电台（05 §2 A5）核查

| 台名（05 暂定） | 核查结论 |
|---|---|
| Neon 88 FM | 原创，未与 GTA 系列任何电台重名，**保留** |
| Calle 305 | 原创（305 为迈阿密区号，属公共信息），**保留** |
| Beach Static | 原创，**保留** |

### 4.4 系统提示词（明确建议）

| 位置 | 现值 | 判定 | 新值（中 / 英） |
|---|---|---|---|
| `game.gd:236` 死亡大字 `hud.show_message("WASTED")` | WASTED | **必须改**：GTA 系列标志性死亡字卡，属于强识别商业外观，广告截图风险最高 | **`LIGHTS OUT`**（下方小字“你倒下了”） |
| `game.gd:427` 被捕大字 `hud.show_message("BUSTED")` | BUSTED | **必须改**：同上 | **`CUFFED`**（下方小字“你被铐上了”） |
| `mission_manager.gd:657` `fail("WASTED")` / `:662` `fail("BUSTED")`（结算卡失败原因，`story_panel.gd:69` 显示） | WASTED / BUSTED | 必须改 | `"你倒下了"` / `"你被铐上了"`（**`fail_conditions` 里的 `"wasted"`/`"busted"` key 不改**） |
| `hud.gd:115/117`、`story_panel.gd:6/53`、`mission_manager.gd:609` | 任务完成 / 任务失败 | 通用词，可保留；P0“结算演出”里的大字建议用原创风格 | 大字 **`JOB DONE!`** / **`JOB BLOWN`**，结算卡标题保留“任务完成 / 任务失败” |
| （未来 P0 演出）MISSION PASSED / RESPECT + | 代码无 | 不得使用 | 同上 `JOB DONE!` |
| `game.gd:413/415` | 通缉等级 %d 星! / 已摆脱警察 | 通用，保留 | — |
| `heist_overlay.gd:10/154/156`、M10 `notify` | SWAT 突入！ | 通用，保留 | — |
| `traffic_ai.gd:13/26` | 嘀! | 通用，保留 | — |

---

## §5 全部主线任务标题与目标提示重写表

> 覆盖代码里**全部 9 个任务文件**：`gta6_m1`、`gta6_m1_vc`、`gta6_m5`、`gta6_m4`、`gta6_m7`、`gta6_m3`、`gta6_m8`、`gta6_m6`、`gta6_m10`（链序 M1 → M5 → M4 → M7 → M3 → M8 → M6 → M10）。
> 表中“字段路径”与 `data/missions/<id>.json` 完全一致；**未列出的字段（含所有 ID、坐标、数值、`{towers}` / `{count}` 占位符）一律不动**。标“不变”的文本无专有名词，保留原文。
> 每个任务的 `source` 字段（L2，原值形如 `GTA VI #6 Unwanted Attention…`）统一改为 `"设计 06 · <任务ID>"`。改动请落在 `game/tools/make_missions.py` 后重新生成。

### 5.0 任务名总表

| 任务 ID | 原任务名 | 新中文名 | 新英文名 | 主控 | 新发布人 |
|---|---|---|---|---|---|
| `gta6_m1` / `gta6_m1_vc` | 扣押场夺车 | **扣押场夜袭** | **Impound Lift** | Cole | Dusty（替 Buck） |
| `gta6_m5` | 集装箱里的车 | **海鸥翼惊喜** | **Gullwing Surprise** | Cole | Rocco |
| `gta6_m4` | 拆车厂偷车 | **灰狗窝提车** | **Ash Dog Pickup** | Nina | Rurik |
| `gta6_m7` | 诱饵车 | **热货诱饵** | **Hot Decoy** | Nina | Rocco |
| `gta6_m3` | 三连 Fleeca | **阳光带三连取** | **Triple Sunbelt** | Cole | Rocco |
| `gta6_m8` | 公寓突袭 | **棕叶公寓围城** | **Palmetto Lockdown** | Cole | Bishop |
| `gta6_m6` | 三座基站 | **静默信号** | **Dead Air** | Nina | Kip |
| `gta6_m10` | 卡特尔银行大劫案 | **金盾之夜** | **Escudo Night** | Cole（室内两人） | Rocco |

> 游戏内 `title` 字段只放中文名（现 UI 只显示一行标题）；英文名供商店页 / 字幕 / 未来英文本地化使用。

### 5.1 `gta6_m1.json` 与 `gta6_m1_vc.json`（两文件文本完全相同，逐条替换）

| 字段路径 | 原文 | 新文本 |
|---|---|---|
| `title` | 扣押场夺车 | 扣押场夜袭 |
| `source` | GTA VI #6 Unwanted Attention（调研 03 §3 M1） | 设计 06 · gta6_m1（`_vc` 版写 `设计 06 · gta6_m1_vc`） |
| `giver_name` | Cal | Dusty |
| `briefing.speaker` | Cal | Dusty |
| `briefing.text` | Cal：Brian 的红色肌肉车被扣在警局停车场，咱去捞出来。 | Dusty：Buck 那辆红色肌肉车被 MBPD 扣在警局停车场，咱去捞出来。 |
| `steps[0].text` | 潜进扣押场，偷走那辆红色肌肉车 | 不变 |
| `steps[0].complete_text` | 警报响了！去快喷车坊把车喷掉！ | 警报响了！去闪色喷漆铺把车喷掉！ |
| `steps[1].text` | 把车开进快喷车坊（甩开视线才能喷） | 把车开进闪色喷漆铺（甩开视线才能喷） |
| `steps[1].complete_text` | 车换了个颜色，条子认不出了。 | 不变 |
| `steps[2].flags_hint` | 先去喷漆！ | 不变 |
| `steps[2].text` | 把车交到 Brian 的车库 | 把车交到 Buck 的车库 |
| `steps[2].complete_text` | Cal：Brian 会满意的……大概。 | Dusty：Buck 会满意的……大概。 |
| `success_text` | Brian：车不错。钱拿去。 | Buck：车不错。钱拿去。 |

### 5.2 `gta6_m5.json` · 海鸥翼惊喜

| 字段路径 | 原文 | 新文本 |
|---|---|---|
| `title` | 集装箱里的车 | 海鸥翼惊喜 |
| `source` | GTA VI #38 Meet the Heders（后半） | 设计 06 · gta6_m5 |
| `giver_name` / `briefing.speaker` | Raul | Rocco |
| `briefing.text` | Raul：港口有个 Scoop 集装箱，里面的车归你们了。开过去，撬开，送到 Big House Storage。 | Rocco：鹈鹕港有个海鸥翼航运的集装箱，里面的车归你们了。开过去，撬开，送到保险箱自助仓。 |
| `steps[0].text` | 开车去港口码头 | 开车去鹈鹕港码头 |
| `steps[0].complete_text` | 找带 Scoop 标志的集装箱 | 找带海鸥翼标志的集装箱 |
| `steps[1].hold_label` | 撬开集装箱 | 不变 |
| `steps[1].text` | 找到带 Scoop 标志的集装箱并撬开 | 找到带海鸥翼标志的集装箱并撬开 |
| `steps[1].decoy_text` | 空的 | 不变 |
| `steps[1].decoys[0..4].text`（5 条） | 不是 Scoop 的箱子 | 不是海鸥翼的箱子 |
| `steps[1].complete_text` | 箱子里真有辆车！ | 不变 |
| `steps[2].text` / `complete_text` | 开走箱子里的车 / 港口保安报警了！ | 不变 |
| `steps[3].text` | 甩掉警察，把车送到 Big House Storage | 甩掉警察，把车送到保险箱自助仓 |
| `steps[3].complete_text` | Lucia：……后备箱里那是颗人头吗？ | Nina：……后备箱里那是颗人头吗？ |
| `success_text` | Raul：考试通过。 | Rocco：考试通过。 |
| 开场剧情卡 `card_ch3_open`、结算后 `card_38_44` | — | 见 §6 |

### 5.3 `gta6_m4.json` · 灰狗窝提车

| 字段路径 | 原文 | 新文本 |
|---|---|---|
| `title` | 拆车厂偷车 | 灰狗窝提车 |
| `source` | GTA VI #45 Car Service | 设计 06 · gta6_m4 |
| `giver_name` / `briefing.speaker` | Randy | Rurik |
| `briefing.text` | Randy：Salton 拆车厂里有辆黑色豪车，弄来。院子里有人看着，小心点。 | Rurik：煤渣滩灰狗帮的拆车厂里有辆黑色豪车，弄来。院子里有人看着，小心点。 |
| `steps[0].text` | Randy：Salton 拆车厂里有辆黑色豪车，弄来 | Rurik：灰狗帮拆车厂里有辆黑色豪车，弄来 |
| `steps[0].on_complete[0].text` | 打手在巡逻……别被看见 | 不变 |
| `steps[1].text` | 偷走那辆黑色豪车 | 不变 |
| `steps[1].complete_text` | Salton 的人追来了！ | 灰狗帮的人追来了！ |
| `steps[2].text` / `complete_text` | 甩掉帮派的追车 / 甩掉了！ | 不变 |
| `steps[3].text` | 把车开进 Randy 的车行 | 把车开进 Rurik 的车宫 |
| `steps[3].complete_text` | Randy：车况不错，钱照付。 | Rurik：车况不错，钱照付。 |
| `success_text` | Randy：车况不错，钱照付。 | Rurik：车况不错，钱照付。 |
| `setup[1].faction` / `steps[1].on_complete[0].faction` | `gang_salton` | **不变（内部 ID）** |
| 结算后 `card_46_47` | — | 见 §6 |

### 5.4 `gta6_m7.json` · 热货诱饵

| 字段路径 | 原文 | 新文本 |
|---|---|---|
| `title` | 诱饵车 | 热货诱饵 |
| `source` | GTA VI #48 First Impressions | 设计 06 · gta6_m7 |
| `giver_name` / `briefing.speaker` | Raul | Rocco |
| `briefing.text` | Raul：开车到 Waxman 停车场接我。我手上有点“热”的东西。 | Rocco：开车到海鸥礁停车场接我。我手上有点“热”的东西。 |
| `steps[0].text` | 开车到 Waxman 停车场接人 | 开车到海鸥礁停车场接人 |
| `steps[0].complete_text` | Raul 冲上车——条子来了！ | Rocco 冲上车——条子来了！ |
| `steps[1].text` | 甩开尾巴，开到 Rialto 停车场换车 | 甩开尾巴，开到苍鹭岛停车场换车 |
| `steps[2].text` | 趁没人看见，换上那辆面包车 | 不变 |
| `steps[2].seen_text` / `complete_text` | 被看见了，先甩开！ / 换车成功，条子跟丢了。 | 不变 |
| `steps[3].text` | 把 Raul 送回 Stockyard | 把 Rocco 送回锈铁街区 |
| `success_text` | Raul：真正的活儿在别处——你们只是诱饵。 | Rocco：真正的活儿在别处——你们只是诱饵。 |

### 5.5 `gta6_m3.json` · 阳光带三连取

| 字段路径 | 原文 | 新文本 |
|---|---|---|
| `title` | 三连 Fleeca | 阳光带三连取 |
| `source` | GTA VI #51 Credit Check | 设计 06 · gta6_m3 |
| `giver_name` / `briefing.speaker` | Raul | Rocco |
| `briefing.text` | Raul：三家 Fleeca，一家都不能漏。车停门口，进去，出来，走人。 | Rocco：三家阳光带储蓄，一家都不能漏。车停门口，进去，出来，走人。 |
| `steps[0].text` | 坐进低调车，驶出院子 | 不变 |
| `steps[1].text` | 抢劫 Fleeca（{count}/3） | 抢劫阳光带储蓄（{count}/3） |
| `steps[1].on_count.3[1].text` | 堤道被封了！冲卡或者先去快喷 | 堤道被封了！冲卡或者先去喷漆 |
| `steps[1].complete_text` | 三家到手！ | 不变 |
| `steps[2].text` | 甩掉警察，回公寓 | 不变 |
| `success_text` | Andrea：干净利落。下次玩大的。 | Gigi：干净利落。下次玩大的。 |
| **代码** `mission_manager.gd:1045` | `"+$%d  Fleeca %d/%d"` | `"+$%d  阳光带 %d/%d"` |
| 结算后 `card_52_59` | — | 见 §6 |

### 5.6 `gta6_m8.json` · 棕叶公寓围城

| 字段路径 | 原文 | 新文本 |
|---|---|---|
| `title` | 公寓突袭 | 棕叶公寓围城 |
| `source` | GTA VI #60 Bricked Up | 设计 06 · gta6_m8 |
| `giver_name` / `briefing.speaker` | Boobie | Bishop |
| `briefing.text` | Boobie：去 Venture 公寓把货取回来。Lucia 在停车场等你。 | Bishop：去棕叶公寓把货取回来。Nina 在停车场等你。 |
| `steps[0].hold_label` | 进门取货 | 不变 |
| `steps[0].text` | Boobie：去 Venture 公寓把货取回来 | Bishop：去棕叶公寓把货取回来 |
| `steps[0].complete_text` | 货到手——门被撞开了！Méndez 的人！ | 货到手——门被撞开了！Kroll 的人！ |
| `steps[0].on_complete[5].text`（喷漆铺拒接） | Méndez 的人刚来过，今天不接！ | Kroll 的人刚来过，今天不接！ |
| `steps[0].on_complete[2/3].faction` | `vcpd_corrupt` | **不变（内部 ID）** |
| `steps[1].text` | 冲出包围，找到 Lucia！ | 冲出包围，找到 Nina！ |
| `steps[1].complete_text` | Lucia：走！ | Nina：走！ |
| `steps[2].timeout_text` | 被 Méndez 堵死了 | 被 Kroll 堵死了 |
| `steps[2].text` | 抢辆车，甩掉 Méndez 的人 | 抢辆车，甩掉 Kroll 的人 |
| `steps[3].text` | 回 Jack of Hearts 交货 | 回丝绒王牌交货 |
| `success_text` | Dre'Quan：你们俩还活着就好。 | Ty：你们俩还活着就好。 |

### 5.7 `gta6_m6.json` · 静默信号

| 字段路径 | 原文 | 新文本 |
|---|---|---|
| `title` | 三座基站 | 静默信号 |
| `source` | GTA VI #61 Hidden Charges | 设计 06 · gta6_m6 |
| `giver_name` / `briefing.speaker` | Karim | Kip |
| `briefing.text` | Karim：三座基站，炸药装好，劫案时就能拖住警察。每少一座，警察就早到一分钟。 | Kip：三座基站，炸药装好，劫案时就能拖住警察。每少一座，警察就早到一分钟。 |
| `steps[0].text` | 坐进 Karim 的 van | 坐进 Kip 的 van |
| `steps[1].hold_label` / `text` | 安放炸药 / 安放炸药（{count}/3） | 不变 |
| `steps[1].each_text` | Karim：{count} 座装好了。 | Kip：{count} 座装好了。 |
| `steps[1].complete_text` | 炸药就位。 | 不变 |
| `steps[2].text` | 把 van 开回规划室 | 把 van 开回作战室 |
| `steps[2].on_start[0].text` | 一座基站都没装上 | 不变 |
| `success_text` | Raul：{towers} 座。够用了。 | Rocco：{towers} 座。够用了。 |

> “基站”是通用词，游戏内文本保留（地图名称用“信号塔”只在招牌/美术层体现，不强制改文本，减少改动）。

### 5.8 `gta6_m10.json` · 金盾之夜

| 字段路径 | 原文 | 新文本 |
|---|---|---|
| `title` | 卡特尔银行大劫案 | 金盾之夜 |
| `source` | GTA VI #62 The Cartel Heist | 设计 06 · gta6_m10 |
| `locked_text` | 先装好基站 | 不变 |
| `giver_name` / `briefing.speaker` | Raul | Rocco |
| `briefing.text` | Raul：Sinfrontera 国民银行。Nicole 搞定安保，Felipe 开车。基站 {towers} 座——警察会慢 {towers} 分钟。 | Rocco：金盾国民银行，黑兰卡特尔的钱都在里面。Hana 搞定安保，Tito 开车。基站 {towers} 座——警察会慢 {towers} 分钟。 |
| `steps[0].text` | Karim：基站已起爆——{towers} 座，警察会慢 {towers} 分钟 | Kip：基站已起爆——{towers} 座，警察会慢 {towers} 分钟 |
| `steps[1].text` | 把车停到 Sinfrontera 银行门口 | 把车停到金盾银行门口 |
| `steps[1].fail_if_wanted` | 你把条子带来了，Raul 取消行动 | 你把条子带来了，Rocco 取消行动 |
| `steps[2].hold_label` / `text` | 进银行 / 进银行 | 不变 |
| `steps[3].text` | 金库 | 不变 |
| `steps[5].text`（`s5a` 完美撤离） | 上逃跑车，去 Y Hotel 找 Valentina | 上逃跑车，去翠鸟酒店找 Celeste |
| `steps[6].text`（`s5b` 紧急撤离） | Felipe 跑了！抢巴士冲出去！ | Tito 跑了！抢巴士冲出去！ |
| `steps[6].on_start[8].text` | SWAT 突入！ | 不变 |
| `success_text` | Raul：完美。 | Rocco：完美。 |
| `success_text_by_var.values.perfect` | Raul：完美。 | Rocco：完美。 |
| `success_text_by_var.values.emergency` | Raul：钱还在，人也在——走。 | Rocco：钱还在，人也在——走。 |
| **代码** `heist_overlay.gd:179` | `"Sinfrontera 国民银行 · "` | `"金盾国民银行 · "` |
| **代码** `heist_overlay.gd:203` | `"Nicole：照这个顺序拨"` | `"Hana：照这个顺序拨"` |
| `heist_overlay.gd:17/98-216` 其余 QTE 文本（控制大厅 / 钻孔 / 线缆摄像头 …） | — | 不变（通用词） |
| 剧情卡 `heist_go`、结算后 `card_ch4_ocean_beach` | — | 见 §6 |

### 5.9 代码内通用任务 / 系统文本（核对结论）

| 文件:行 | 原文 | 结论 |
|---|---|---|
| `mission_manager.gd:157/159/609/727/730/734/771/816/827/830/837/889/894/900/904/907/910/955/970/1028/1031/1073/1128/1218/1309` | 先完成「%s」/ 还不能接这个任务 / 步行进入任务点 / 先甩掉警察再接任务 / 超时 / 任务车被毁 / 弃车太久 / 回到车上！(%d) / 撤离车被毁 / 开着任务车过来！/ 步行进去 / 得开车进来 / 条子还跟着呢！先甩掉他们 / 还差一步 / 帮派的人还跟着！/ 停稳车 / 空的 / 按住 E / 抢劫中 / 把车停近一点（64 px 内）/ 没能甩掉警察 / 被看见了，先甩开！/ 今天不接！/ 条件不足 | 无专有名词，**不变**（`%s` 会自动带出 §5.0 新任务名） |
| `mission_manager.gd:657 / 662` | `fail("WASTED")` / `fail("BUSTED")` | 改为 `fail("你倒下了")` / `fail("你被铐上了")`（§4.4） |
| `mission_manager.gd:1045` | `+$%d  Fleeca %d/%d` | `+$%d  阳光带 %d/%d` |
| `ammu_nation.gd:17 / 18` | `Ammu-Nation 武器店` / `[E] Ammu-Nation 武器店` | `热铅枪械` / `[E] 热铅枪械` |
| `ammu_nation.gd:14-16/76/80`、`spray_shop.gd:7-16`、`weapon_inventory.gd:14-22/138`、`player_controller.gd:25-28/182/214`、`hud.gd:8/22-34/407/461`、`story_panel.gd:6-70`、`vehicle_factory.gd`、`vehicle_controller.gd:32`、`traffic_ai.gd:13/26`、`game.gd:202/292/314/413/415/428` | 钱不够 / 弹药已满 / 喷漆中…… / 拳头 / 手枪 / 上车下车 / 按键帮助 / 车况 / 你被逮捕了 等 | 通用词，**不变** |
| `debug_menu.gd:3/69-78` | 调试菜单文字 | 不变（P0 Batch A 已在线上屏蔽调试键） |

---

## §6 `story_cards.json` 全量剧情卡去敏重写

仓库实查：`game/data/story_cards.json`（6 张卡，`story_panel.gd:9` 读取；触发：M5 开场 `card_ch3_open`、M5 结算后 `card_38_44`、M4 结算后 `card_46_47`、M3 结算后 `card_52_59`、M10 s1 `heist_go`、M10 结算后 `card_ch4_ocean_beach`）。**key、`portrait` 值、`{towers}` 占位符全部保留**，只换 `title` 与 `lines`。以下为**完整可替换文件**：

```json
{
  "card_ch3_open": {"title": "第三章 · 欢迎来到米拉索湾", "portrait": "jason", "lines": ["Cole 和 Nina 抵达米拉索湾，见了 Ty 和 Bishop。", "Bishop 给两人安排了一间公寓落脚。", "想在这座城市站稳脚跟，得先替人跑几趟活。"]},
  "card_38_44": {"title": "幕间 · 来路不明", "portrait": "lucia", "lines": ["两人四处打听那尊雕像的来历。", "线索一条条断掉，钱却越欠越多。", "Rurik 那边有活儿：他想要一辆好车。"]},
  "card_46_47": {"title": "幕间 · Bishop 的时间", "portrait": "jason", "lines": ["丝绒王牌的新节目上了头条。", "Bishop 介绍两人认识了 Osvaldo。", "Rocco 托人带话：有个“诱饵”的活。"]},
  "card_52_59": {"title": "幕间 · 踩点", "portrait": "lucia", "lines": ["复制钥匙、踩点金盾国民银行。", "金库专家 Hana 被“请”进了团队——大劫案少不了她。", "Bishop 那边出事了：棕叶公寓里还有一批货。"]},
  "heist_go": {"title": "行动开始", "portrait": "jason", "lines": ["Kip：基站已起爆——{towers} 座。", "警察会慢 {towers} 分钟。别浪费。"]},
  "card_ch4_ocean_beach": {"title": "第四章 · 粉彩一英里", "portrait": "lucia", "lines": ["Celeste 在翠鸟酒店给两人订好了套房。", "海风、霓虹、还有一大袋现金。", "米拉索湾的夜，才刚刚开始。"]}
}
```

逐条对照（便于 QA）：

| key | 原 `title` | 新 `title` | 原 `lines` 中的专有名词 → 新名 |
|---|---|---|---|
| `card_ch3_open` | 第三章 · 欢迎来到罪城 | 第三章 · 欢迎来到米拉索湾 | Jason→Cole、Lucia→Nina、罪城→米拉索湾、Dre'Quan→Ty、Boobie→Bishop |
| `card_38_44` | 幕间 · 来路不明 | 不变 | Randy→Rurik |
| `card_46_47` | 幕间 · Boobie 的时间 | 幕间 · Bishop 的时间 | Jack of Hearts→丝绒王牌、Boobie→Bishop、Yasmani→Osvaldo、Raul→Rocco |
| `card_52_59` | 幕间 · 踩点 | 不变 | Sinfrontera 国民银行→金盾国民银行、“安保专家 Nicole”→“金库专家 Hana”、Boobie→Bishop、Venture 公寓→棕叶公寓 |
| `heist_go` | 行动开始 | 不变 | Karim→Kip |
| `card_ch4_ocean_beach` | 第四章 · Ocean Beach | 第四章 · 粉彩一英里 | Valentina→Celeste、Y Hotel→翠鸟酒店、罪城→米拉索湾 |

> `.gd` 内没有其他硬编码剧情卡；`story_panel.gd:43` 的兜底会把未知 `card_id` 原样当标题显示，key 名（如 `card_ch4_ocean_beach`）只在卡片缺失时才露出——上线前 QA 确认 6 个 key 全部命中即可，key 本身不改。

---

## §7 美术与开发落地核对清单 + 敏感词清零验收

### 7.1 `GTA-美术` 改字 / 改外观清单

| 优先级 | 资产 | 现状（实查） | 改动 |
|---|---|---|---|
| P0 | `game/icon.svg`（Web favicon / 导出图标） | 白字 **“GTA”** | 按 §1.3 出 `icon_pink_siren_128.png` 或把文字改 `PS` |
| **P0（最急）** | `assets/ui/banner_wasted.png`、`assets/ui/banner_busted.png`（及 `game/assets/ui/` 副本；`manifest.json` `assets[30/31].text`） | **本轮 P0 演出刚出的横幅，像素大字就是 “WASTED” / “BUSTED”** | 按 §4.4 重画为 **`LIGHTS OUT`**（死亡，保留红色大字 + 洋红边）/ **`CUFFED`**（被捕，保留警蓝大字 + 青绿边）；文件可改名 `banner_lights_out.png` / `banner_cuffed.png`，或保留文件名只换图（L3）；`manifest` 的 `text` 字段同步 |
| P0 | 主菜单 Logo（新） | 无 | `ui/logo_pink_siren_224x64.png`（2 帧警灯闪），§1.3 规格 |
| P0 | `assets/buildings/jack_of_hearts_stack.png`（11–13 层屋顶红心招牌） | 红心霓虹 | 改为扑克“A”+ 皇冠（The Velvet Ace），不出现文字或只出现 `VELVET ACE` |
| P0 | `assets/buildings/fleeca_bank_stack.png`（6 层绿色招牌带、10 层绿色屋顶条带） | 原作式绿色品牌外观 | 改珊瑚橙 + 奶油白 + 半落日图形（Sunbelt Savings） |
| P0 | `assets/buildings/sinfrontera_bank_stack.png` | 银行大楼 | 门楣加 `ESCUDO` 金字 / 盾徽；文件名 L3 不改 |
| P0 | Y Hotel（`building_catalog.gd:26` 程序化 + v1.1 美术） | 若有 “Y” 字标 | 改竖排 `HALCYON` 霓虹 |
| P0 | 喷漆铺招牌 + 雷达图标（`neon_pink`） | 快喷 | 喷枪 + 彩虹喷痕（Flash Coat） |
| P0 | 警局 / 警车 / 扣押场 | 若有 `VCPD` 字样 | `MBPD`，五角盾徽 |
| P0 | 集装箱 `container_scoop`（`procedural_slices.gd:563` 程序化冰淇淋筒标，开发改） | Scoop 冰淇淋筒 | 海鸥翼 V 形标（Gullwing Freight），美术给 16×16 参考 |
| P1 | 枪店招牌 | Ammu-Nation | `HOT LEAD` + 发光子弹 |
| P1 | 医院 `clinic` | — | `ST. COQUINA` + 绿色医疗十字 |
| P1 | 车行 / 公寓 / 仓储 / 酒吧招牌 | — | `MOTOR PALACE` / `PALMETTO ARMS` / `LOCKBOX` / `TOP DECK` |
| P1 | 新配角头像（Rocco / Bishop / Dusty / Kip 等） | 【待补】 | 外貌按 §3 原创定稿，**不再对照原作截图** |
| L2 | `game/assets/manifest.json`（与根目录 `assets/manifest.json` 同步） | `"project": "GTA-ART GBA Sprite-Stacking Demo"`；6 条 `desc` 含 Jason Duval / Lucia Caminos 等；2 条 `text` = WASTED / BUSTED | `project` → `"Pink Siren · Art"`；`desc` 里人名改 Cole Ryder / Nina Solís（外貌描述保留）；`set: "gta6"`、资源 ID 属 L3 不改 |
| L2 | `assets/docs/ART_STYLE_GUIDE.md`、`generate_gta6_assets.py` 注释 | 含 GTA 字样 | 不随包，可下轮改；对外分享前清理 |

### 7.2 `GTA-开发` 替换文件清单（精确到真实路径）

**① 数据（L1，玩家可见）**
- `game/data/story_cards.json` — 整文件替换为 §6 JSON（6 卡 / 15 处命中）。
- `game/tools/make_missions.py` — 按 §5.1–§5.8 改全部文本与 `source` 后运行，重新生成以下 9 个文件（禁止只手改 JSON）：
  `game/data/missions/gta6_m1.json`、`gta6_m1_vc.json`、`gta6_m5.json`、`gta6_m4.json`、`gta6_m7.json`、`gta6_m3.json`、`gta6_m8.json`、`gta6_m6.json`、`gta6_m10.json`。

**② 脚本字符串（L1）**（行号为 2026-12-01 上午快照；P0 Batch A 正在并行改 `game.gd` 等文件，行号漂移时用 §7.3 的 [B] 输出定位）
| 文件:行 | 原 | 新 |
|---|---|---|
| `game/scripts/player/player_controller.gd:105-106` | `"Jason"` / `"Lucia"` | `"Cole"` / `"Nina"` |
| `game/scripts/ai/partner_ai.gd:71-76` | `"Jason"` / `"Lucia"` / `"Raul"` / `"Felipe"` / `"Cal"`，兜底 `capitalize()` | `"Cole"` / `"Nina"` / `"Rocco"` / `"Tito"` / `"Dusty"`，补 §3 末尾 9 个分支，兜底 `"同伙"` |
| `game/scripts/game.gd:325` | `"Lucia：%s"` | `"Nina：%s"` |
| `game/scripts/game.gd:236` | `"WASTED"` | `"LIGHTS OUT"` |
| `game/scripts/game.gd:427` | `"BUSTED"` | `"CUFFED"` |
| `game/scripts/mission/mission_manager.gd:657 / 662` | `fail("WASTED")` / `fail("BUSTED")` | `fail("你倒下了")` / `fail("你被铐上了")` |
| `game/scripts/mission/mission_manager.gd:1045` | `Fleeca` | `阳光带` |
| `game/scripts/ui/heist_overlay.gd:179 / 203` | `Sinfrontera 国民银行 · ` / `Nicole：…` | `金盾国民银行 · ` / `Hana：…` |
| `game/scripts/world/ammu_nation.gd:17 / 18` | `Ammu-Nation 武器店` | `热铅枪械` |
| `game/scripts/core/procedural_slices.gd:558-574` | Scoop 冰淇淋筒屋顶标 | 海鸥翼 V 形标（像素图形，仅改绘制） |

**③ 关卡元数据（L2，随包）** — 改 `docs/design-notes/gen_vice_city_map.py`（源头）→ 重新生成 `vice_city_entities.json` → `python3 game/tools/vice_ascii_to_ldtk.py` 重生成 `game/levels/vice_city.ldtk`（含 `\u` 转义中文，**rg 直接搜不到，必须用 §7.3 的 [D] 解码检查**）。32 处命中字段的新值：

| 原 `desc` / `name` | 新值 |
|---|---|
| Raul 规划室（Planning Room） 入口 | Rocco 的作战室 入口 |
| Jack of Hearts 脱衣舞俱乐部 入口 | 丝绒王牌俱乐部 入口 |
| Sinfrontera National Bank 入口 | 金盾国民银行 入口 |
| Y Hotel 入口 | 翠鸟酒店 入口 |
| Fleeca #1（Crosstown 分行） 入口 / #2（Rockridge）/ #3（Ocean Beach） | 阳光带储蓄 #1（丝绒十字分行）/ #2（页岩坡分行）/ #3（粉彩一英里分行） 入口 |
| 快喷车坊·西（大陆 Balsero） 入口 / ·东（Washington Beach） 入口 | 闪色喷漆铺·西（芒果街区） 入口 / ·东（救生塔滩） 入口 |
| 快喷·西停车坪 / 快喷·东停车坪 | 闪色·西停车坪 / 闪色·东停车坪 |
| Bayside 屋顶酒吧 入口 | 顶层甲板酒吧 入口 |
| Big House Storage 仓储 入口 | 保险箱自助仓 入口 |
| Boobie 提供的公寓（安全屋） 入口 | Bishop 的落脚屋（安全屋） 入口 |
| VCPD 警局 入口 / VCPD 扣押场岗亭 入口 / VCPD 扣押场院子 / VCPD 警局门前停车场 | MBPD 分局 入口 / MBPD 扣押场岗亭 入口 / MBPD 扣押场院子 / MBPD 分局门前停车场 |
| Vice City Hospital 入口 | 圣科奇纳医院 入口 |
| Leonida Auto World（Randy 车行） 入口 | 鲁里克车宫（Rurik 的车行） 入口 |
| Venture Apartments 入口 / Venture 停车场 | 棕叶公寓 入口 / 棕叶公寓停车场 |
| 港口仓库（复用 Harbor West 老码头仓库） 入口 | 鹈鹕港 7 号仓 入口 |
| Waxman Island 停车场（…） / Rialto Islands 停车场（…） | 海鸥礁停车场（北堤道湾中小岛） / 苍鹭岛停车场（南堤道湾中小岛） |
| Port VC 码头作业区 | 鹈鹕港码头作业区 |
| M6/M10 出车（Karim 的 van） / Karim 的 van（M6），angle 0 | M6/M10 出车（Kip 的 van） / Kip 的 van（M6），angle 0 |
| M10 Felipe 逃跑车 van，angle 90 | M10 Tito 逃跑车 van，angle 90 |
| M4 目标车 muscle（Schafter 替身），angle 90 | M4 目标车 muscle（黑色豪华轿车替身），angle 90 |
| M8 被压制的 Lucia（接应点） | M8 被压制的 Nina（接应点） |
| MissionTrigger：M4（Randy 车行门前人行道） / MissionTrigger：M8（Boobie / Dre'Quan 线） | MissionTrigger：M4（Rurik 车宫门前人行道） / MissionTrigger：M8（Bishop / Ty 线） |

**④ 配置（L1/L2）** — `game/project.godot`（`config/name`、`config/description`、注释、`use_custom_user_dir`）、`game/export_presets.cfg`（2 个 `export_path`）、`game/icon.svg`、`game/scripts/mission/mission_vars.gd:11-12`（存档路径 + 一次性迁移，或按 §1.2 保留 v2 文件名），见 §1.2。

**⑤ 测试同步** — `game/tests/smoke_test.gd`（`:9/:584/:649/:665/:666/:671/:785/:800/:1133/:1157/:1158/:1487/:1642-1648` 的打印描述含旧名，断言只比内部 ID 与 `AmmuNation.PROMPT` 常量，**改完常量后断言自动跟随**；打印文字顺手改）；`game/tests/capture_previews.gd:115`（`show_briefing("Raul", …, "三连 Fleeca", …)` → `("Rocco", …, "阳光带三连取", "Rocco：三家阳光带储蓄…")`）。测试目录已在导出 `exclude_filter`，不影响随包。

**⑥ 不改（L3，按 §0）** — 所有 ID / 文件名 / 类名 / 常量 / `uid`；`game/README.md`、`docs/` 文档不随包（`export_filter` 只打资源 + `include_filter` 的 json/ldtk/hex）。

### 7.3 敏感词清零验收命令

已提供可执行脚本（不改游戏代码，仅读取）：

```bash
bash /workspace/gta-demo/docs/design-notes/ip_rename_scan.sh    # 退出码 0 = PASS（玩家可见 / 随包文本 0 残留）
```

脚本做四段检查：**[A]** `project.godot` / `export_presets.cfg` / `icon.svg` 全文；**[B]** `scripts/`、`scenes/` 中非注释行的字符串字面量；**[C]** 应用名 / 导出文件名 / `user://` 存档路径 / 字体与色板文件引用（大小写不敏感）；**[D]** 全部随包 `.json` / `.ldtk` 的**解码后**字符串值（LDtk 把中文存成 `\uXXXX`，普通 rg 搜不到“快喷”“罪城”）。正则大小写敏感、刻意避开内部 ID（`jason`、`gta6_m1`、`vice_city`、`SRC_VICE`、实体类型 `AmmuNation`）。

等价的单行 rg（只覆盖 [A][B]，供 CI 快速用）：

```bash
cd /workspace/gta-demo/game && rg -n --pcre2 '^(?!\s*#).*"[^"]*(GTA|Grand Theft|Rockstar|Take-Two|\bVice\b|Leonida|Jason|Lucia|Raul|M[ée]ndez|VCPD|Fleeca|Ammu-|Sinfrontera|Jack of Hearts|Ocean Beach|Y Hotel|Waxman|Rialto|Venture|Auto World|Scoop|Salton|Harbor West|Stockyard|Boobie|Dre.?Quan|Brian|Randy|Karim|Nicole|Felipe|Valentina|Andrea|Yasmani|罪城|快喷|WASTED|BUSTED)[^"]*"' scripts scenes data project.godot export_presets.cfg icon.svg ; echo "exit=$? (1 = 无命中 = PASS)"
```

**2026-12-01 09:20（UTC+8）基线**（改名前实跑 `ip_rename_scan.sh`，P0 并行开发中，数字会随提交变化，以脚本实时输出为准）：**FAIL，共 170 处**——[A] 4（`config/name`、`config/description`、首行注释、`icon.svg` 的 “GTA”）、[B] 16（§7.2-② 全部）、[C] 7（`config/name`、`config/description`、字体引用、2 个导出名、存档 `PATH` / `LEGACY_PATH`）、[D] 143（`story_cards.json` 15、9 个任务 JSON 86、`vice_city.ldtk` 33、`manifest.json` 9 —— 含新横幅的 `text: WASTED/BUSTED`）。其中字体文件引用 `gta_ui_font.otf` 属 L3、存档文件名可按 §1.2 保留，若本轮不改，请在脚本 [C] 中去掉 `gta_ui_font` / `user://gta` 两项后再判 PASS。

### 7.4 上线前 QA 抽查（补充人工项）

1. 从主菜单通关 M1 → M10，截取每张简报 / 剧情卡 / 结算卡，逐张对照 §5/§6。
2. 故意死亡、被捕各一次，确认大字为 `LIGHTS OUT` / `CUFFED`。
3. Web 版：浏览器标签页标题、favicon、加载页文字无旧名。
4. 角色切换（`C`）提示“切换到 Cole / Nina”；F4（调试，线上已屏蔽）不计。
5. 雷达 / 地面标记字母仍为 B / R（首字母对齐，§0-5）。
6. 美术招牌截图：银行、俱乐部、酒店、喷漆铺、警局、集装箱，确认无原作标志性图形。
