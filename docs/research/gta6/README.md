# GTA 6 调研总览（截至 2026-11-30）

> 目录：`/workspace/gta-demo/docs/research/gta6/` · 仅本地保存，**不得托管到 Cursor Origin** · 全部中文
> 读者：GTA-设定、GTA-美术、GTA-开发 · 目标：把 GTA 6 的地图、主要人物和**非飞行**主线任务浓缩复刻进现有 Godot 4 Demo（`/workspace/gta-demo/game/`）
> ⚠️ 子文档含完整剧情剧透。

---

## 1. 发售状态与信息边界

**结论：《Grand Theft Auto VI》已于 2026-11-19 在全球发售，平台为 PlayStation 5 与 Xbox Series X|S。**（截至 2026-11-30 已发售 11 天；PC 版未见官方公布。）

| 事实 | 来源 |
|---|---|
| Rockstar 官网“Out Now”页：2026-11-19 起在全球 PS5 / Xbox Series X|S 发售 | [R1] |
| Take-Two 新闻稿（2026-11-19，Business Wire）：“Rockstar Games Announces Grand Theft Auto VI Now Available” | [R2] |
| PlayStation.Blog（2026-11-18）：11 月 19 日上市，附官方主角与六大区域介绍 | [R3] |
| PlayStation 商店页 / Xbox 商店页：发售日 2026-11-19；PS4 不可玩，Xbox One 只能通过云游戏 | [R4][R5] |
| **延期经过**：曾两次延期，2025-11-06 宣布从 2026-05-26 推迟到 2026-11-19，最终如期发售 | [R6][R7][M3] |
| 口碑：IGN 10/10；据 The Guardian 报道，Metacritic 均分 99 | [M1][M3] |
| 官方视频：Trailer 1（2023-12-04）、Trailer 2（2025-05-06）、An Extended Look（2026-08-27）、Launch Trailer（2026-10-15） | [R1] |

**信息边界**
1. 游戏已发售，所以任务清单、流程和角色关系都是**实机内容**，来源是官方资料加上主流媒体和攻略站的实机整理（PC Gamer、GamesRadar、VGC、PowerPyx、GTAWiki 等），**不是推测**。
2. 推测内容会单独标出：地图相对方位【推断】（[01](01-map-leonida.md) §2.3）、角色外貌中公开来源没有可靠描述的部分【待补】（[02](02-characters.md)），都没有编造。
3. 任务数量各家口径不同（91 / 93 / 94 / 100+），原因是可选任务和小步骤算不算。[03](03-missions-ground.md) 以 GamesRadar 的 94 条为主表，并说明了分歧。
4. GTA Wiki（Fandom）是社区可编辑的，页面上能看到明显的恶搞内容，只用于外貌参考，并标为【Wiki】。
5. **知识产权提醒**：GTA 6 的名称、角色、地名和剧情都属于 Rockstar / Take-Two。Demo 若仅作内部学习原型风险较低；**若计划公开发布，建议把专有名词改为致敬式原创命名**（例如 Vice City → 虚构城市名），角色只借鉴原型，不直接复制。

---

## 2. 文档索引

| 文件 | 内容 | 主要读者 |
|---|---|---|
| [01-map-leonida.md](01-map-leonida.md) | 六大区域与五个县；Vice City / Vice Beach 街区与地标；路网；P0~P2 复刻地点；**80×80 “Vice City 浓缩版” LDtk 布局方案**；配色映射（32 色）；需决策的霓虹色问题 | 设定、美术、开发 |
| [02-characters.md](02-characters.md) | 双主角与约 30 位配角的身份、性格、关系网（Mermaid）；**发型/肤色/服装/配饰**与 16×16 俯视、48×48 头像绘制建议；出图优先级 | 美术、设定 |
| [03-missions-ground.md](03-missions-ground.md) | 94 条主线逐条速览（场景/冲突/玩法标签/复刻判定）；**已跳过飞行任务清单**；14 个优先复刻的地面任务规格（区域/角色/载具/机制/新系统）；浓缩任务链；系统缺口清单；92 条逐任务来源链接 | 设定、开发 |

---

## 3. 分角色快速行动清单

### GTA-设定
1. 以 [01 §4.1 方案 A](01-map-leonida.md) 作为第一张 GTA 6 关卡（`vice_city_mini`，80×80 tiles），先确定 P0 地点坐标：Raul 规划室（Stockyard）、Sinfrontera 银行（Tequesta）、Jack of Hearts（Crosstown）、Ocean Beach 海滨大道 + Y Hotel、Port VC 码头（复用）、3 家 Fleeca、3 座基站、2 处快喷车坊、2 条堤道。
2. 按 [03 §4 任务链](03-missions-ground.md) 先写第三幕 7 个任务的可执行规格：M5 → M4 → M7 → M3 → M8 → M6 → M10；建议先拿 **M1 扣押场夺车** 给现有《限时黑货递送》换皮，验证流程。
3. 核对 [03 §2](03-missions-ground.md) 的飞行跳过清单：5 条整条跳过，7 条剔除飞行片段，2 条替换敌方直升机。
4. 角色文本以 [02 §3](02-characters.md) 的三条冲突轴为主线：那只包、洗白求生、信任与背叛。

### GTA-美术
1. P0 资产：Jason / Lucia 的 16×16 行走帧和 48×48 头像（区分要点：Jason 反戴帽，Lucia 有马尾和金色圈耳环），外加 Lucia 囚服变体。
2. Ocean Beach 粉彩 Art Deco 建筑模块 3~4 种，再做棕榈、沙滩瓦片、Sinfrontera 银行、Jack of Hearts、Fleeca、基站道具。
3. **决定色板问题**（[01 §5.2](01-map-leonida.md)）：现有 32 色没有洋红霓虹和青绿色，可以用抖动近似，也可以出色板 v1.1。
4. 标【待补】的角色外貌，请对照 Rockstar 官网截图和预告片补全，不要凭想象定稿。

### GTA-开发
1. 关卡管线：新增 IntGrid `SAND(9)`、`BOARDWALK(10)`，实体 `MissionGiver`、`RobberyTarget`、`Roadblock`、`CellTower`；在堤道口实现路障。
2. P0 系统：抢劫读条、帮派敌对阵营（步行 + 追车）、任务间变量（`heist_towers`）。
3. P1 系统：AI 搭档（可代替车内射击）、开局星级 / 包围、`armored`/`ambulance`/`bus`/`catering` 车型（多数可由 `van` 换皮）、逼停判定、波次刷怪。
4. 明确不做：飞行、直升机/飞机 AI、船/游泳、跳伞、无人机。

---

## 4. 整体适配建议：把 GTA 6 浓缩进 2D 俯视 Sprite-Stacking Demo

| GTA 6 核心体验 | 浓缩方式 | 依托的现有 Demo 能力 |
|---|---|---|
| **双主角“雌雄大盗”**（Jason 稳、Lucia 敢） | MVP 先单角色操控，搭档做 AI 司机或枪手；任务按原作分配 J/L，文本里保留两人互动 | 步行/驾驶、任务提示条 |
| **从小打小闹到大劫案**的升级曲线 | 任务链从偷车、抢小店、抢 Fleeca 到银行大劫案，奖励逐级增加（$ 数值可参考原作：大劫案 $100k/$150k） | 任务循环、金钱 HUD |
| **准备任务影响劫案结果**（基站数量决定警察到达时间、拿满现金才有完美结局） | 用 `heist_towers` 等变量影响 M10 的倒计时和结局 | 通缉系统、计时器 |
| **Vice City：霓虹、Art Deco、海滨、跨海堤道** | 80×80 浓缩地图：大陆、海湾、Vice Beach 岛；堤道作为天然追逐瓶颈；P1 夜间模式加霓虹灯光 | Sprite-Stacking 建筑、LDtk、P1 夜间 |
| **甩警与喷漆清星** | GTA 6 仍有 Pay 'n' Spray，和 `LM_SPRAY` 一一对应 | 1~3★、快喷车坊 |
| **腐败警察 Méndez 一路追杀** | 剧情任务开局即给星（M8、M11、M13），警察“只射击不逮捕” | 警察 AI |
| 偷车经济（Moses、Randy 的赃车单） | 可做为 P2 循环：“按清单偷指定车型交给销赃人” | 抢车、交车判定 |
| 飞行、船、潜水、跳伞 | **不做**；相关任务按 03 §2 跳过或改为陆地版本 | — |

**推荐里程碑**
1. **G1（1 周）**：M1 换皮到现有 Harbor West，同时出 Jason/Lucia 像素角色，验证“GTA 6 味道”。
2. **G2**：搭出 `vice_city_mini` 灰盒（堤道、银行、规划室、Fleeca），并加入抢劫读条和帮派阵营，跑通 M2、M3、M4、M5。
3. **G3**：做 M6 到 M10 的劫案链（变量传递、分支结局），加入 Ocean Beach 美术和夜间霓虹。
4. **G4（可选）**：加入 Keys / Port Gellhorn 两张 Level，以及终幕的 M13 和 The End of the Road（地面版）。

> 现有文档的不一致需要先统一：设计文档的逻辑分辨率是 **480×270**（`docs/design/00_overview_mvp.md`），美术规范是 **240×160 / 320×180**（`assets/docs/ART_STYLE_GUIDE.md`）；`01_world_and_map.md` 里的 `霓虹粉 #FF5FA2` 不在 32 色色板中。

---

## 5. 核心来源（2026-11-30 复测）

| 编号 | 来源 | 类型 | 复测 |
|---|---|---|---|
| R1 | Rockstar《Grand Theft Auto VI: Out Now》https://www.rockstargames.com/VI/out-now | 官方 | WebFetch 成功 / curl 200 |
| R2 | Take-Two 新闻稿 https://taketwointeractivesoftwareinc.gcs-web.com/news-releases/news-release-details/rockstar-games-announces-grand-theft-auto-vi-now-available/ （Business Wire 原文 https://www.businesswire.com/news/home/20261119830927/en/ ） | 官方（发行商） | Take-Two 页 WebFetch 成功（curl 被反爬 403）；Business Wire 链接为新闻稿内引用，curl 403 未能单独复测 |
| R3 | PlayStation.Blog https://blog.playstation.com/2026/11/18/grand-theft-auto-vi-launches-tomorrow-november-19/ | 平台方 | WebFetch 成功 / curl 200 |
| R4 | PlayStation 商店页 https://www.playstation.com/en-us/games/grand-theft-auto-vi/ | 平台方 | curl 200 |
| R5 | Xbox 商店页 https://www.xbox.com/en-US/games/grand-theft-auto-vi | 平台方 | curl 200 |
| R6 | Rockstar Newswire《Grand Theft Auto VI is Now Set to Launch November 19, 2026》https://www.rockstargames.com/newswire/article/ak3ak31a49a221/grand-theft-auto-vi-is-now-set-to-launch-november-19-2026 | 官方 | curl 200 |
| R7 | BBC《GTA 6 release delayed to November 2026》https://www.bbc.com/news/articles/cwypgvd9j8qo | 主流媒体 | curl 200 |
| R8 | Rockstar “Only in Leonida” 角色页 https://www.rockstargames.com/VI/only-in-leonida | 官方 | WebFetch 成功 / curl 200 |
| M1 | IGN 评测 https://in.ign.com/grand-theft-auto-vi/277358/grand-theft-auto-6-review | 主流媒体 | WebFetch 成功 / curl 200 |
| M2 | PC Gamer 任务表 https://www.pcgamer.com/games/grand-theft-auto/gta-6-mission-list/ | 主流媒体 | WebFetch 成功 / curl 200 |
| M3 | The Guardian 评测汇总 https://www.theguardian.com/games/2026/nov/19/grand-theft-auto-vi-critics-response-masterpiece | 主流媒体 | WebFetch 成功（curl 403 反爬） |
| M4 | GamesRadar+ 任务表 https://www.gamesradar.com/games/grand-theft-auto/gta-6-mission-list/ | 主流媒体 | WebFetch 成功 / curl 200 |
| M5 | VGC 攻略总站 https://www.videogameschronicle.com/guide/grand-theft-auto-6-complete-walkthrough-hub/ | 主流媒体 | WebFetch 成功（curl 403 反爬） |
| G1 | PowerPyx 逐任务 / 角色攻略（共 128 页，链接见 02、03 文档） | 攻略 | 全部 curl 200 |
| G2 | GTAWiki 任务总表 https://grandtheftautowiki.com/missions | 攻略 Wiki | WebFetch 成功 / curl 200 |
| G3 | Insider Gaming 地图 POI https://insider-gaming.com/gta-6-map-location-poi/ ；Tech4Gamers 地图 https://gta.tech4gamers.com/gta-6/guides/full-world-map/ | 媒体 / 攻略 | WebFetch 成功 / curl 200 |
| W1 | GTA Wiki（Fandom）https://gta.fandom.com/wiki/Lucia_Caminos 等 | 社区 Wiki（仅作参考） | 网页 403；经 MediaWiki API 读取成功 |

> 复测方法：2026-11-30 用 `curl -L` 逐一请求（全部 157 个 URL 中，148 个返回 200）。返回 403/401 的属于反爬拦截，其中 Take-Two、The Guardian、VGC 已用 WebFetch 成功读取正文；Fandom 已通过官方 MediaWiki API 读取；唯一 404 的 PowerPyx Jason 角色页已从引用中删除。
