# 02 · 角色与阵营规格（Jason / Lucia / 配角 / 敌对阵营）

> GTA 6 改编 v0.1 · ⚠️ 含剧情剧透 · 事实全部来自 `docs/research/gta6/02-characters.md`（标注沿用：【官方】【攻略】【Wiki】【待补】），**不新增任何原作人物事实**；本页新增的只有 Demo 规则（操控、数值、AI 行为、资产规格），均标为【Demo】。
> 坐标引用 [01_vice_city_map_spec.md](01_vice_city_map_spec.md) §4（ID 后括号内为 tile 坐标）。像素规格以 `assets/docs/ART_STYLE_GUIDE.md`（16×16 角色画布、朝 +X、32 色）为准，见 [04](04_art_and_dev_alignment.md) §1.3。

---

## 1. 双主角

### 1.1 设定摘要（调研原文浓缩）

| 项 | Jason Duval（`chr_jason`） | Lucia Caminos（`chr_lucia`） |
|---|---|---|
| 身份 | 在骗子和混混堆里长大，参军后退伍，在 Keys 为 Brian 干活【官方】 | 从小被父亲教打架，为家人出头入狱后出狱，想让母亲过上好日子【官方】 |
| 性格 | 冷静、寡言、务实，偏低调稳妥【攻略/媒体】 | 坚定、自信、更主动敢冒险【媒体】 |
| 官方台词（可原文用于标题卡 / 加载提示） | “If anything happens, I'm right behind you.” / “Another day in paradise, right?”【官方】 | “The only thing that matters is who you know and what you got.”【官方】 |
| 俯视识别点 | **反戴帽**（帽檐向后 2 px 凸起）+ 白背心 + 裸臂 `tan` + 1~2 px 纹身点 | **后脑 2~3 px 马尾** + 白背心 + 浅蓝牛仔下装 + 耳侧 1 px 金点（圈耳环） |
| 色板（现有 32 色） | 帽 `navy`/`slate`、背心 `white`、皮肤 `tan`、短裤 `ochre`/`brown`、墨镜 `ink` | 发 `brown`、背心 `white`、皮肤 `tan`/`sand`、牛仔 `sky`/`cyan`、金饰 `yellow`/`ochre` |
| 变体 | — | 囚服 + 电子脚镣（Prologue 用，配色【待补】，需对照 Trailer 1） |

> 同屏可辨规则【Demo】：两人默认都是白背心，16×16 下**只靠“帽 vs 马尾”轮廓 + 下装色（深/浅蓝）**区分；美术验收时把两人并排放在 zoom 0.75 下截图，3 名非美术同事 2 秒内能分辨即通过。

### 1.2 属性与手感【Demo】——**两人数值完全一致，只区分视觉/台词/任务绑定**

| 参数 | Jason | Lucia | 说明 |
|---|---|---|---|
| HP / 护甲上限 | 100 / 100 | 100 / 100 | 同 `docs/design/03` §1 |
| 步行 / 奔跑 | 64 / 96 px/s | 64 / 96 px/s | 同上 |
| 武器、伤害、驾驶手感 | 相同 | 相同 | 不做角色专属技能，避免数值双倍调参 |
| 碰撞 | `CircleShape2D r=4`（同 `player_topdown.png`） | 同左 | — |
| 差异 | 台词、头像、任务提示条署名、HUD 角落 16×16 头像框 | 同左 | 唯一允许的“玩法差异”是**任务脚本绑定**（谁开车 / 谁进门） |

理由：调研只给出性格差异，没有可验证的“能力差异”；Demo 体量下保持一致可直接复用现有 `player_controller.gd`，切换角色 = 换 `SpriteFrames` + 换台词表。

### 1.3 操控与切换规则（按里程碑）

| 里程碑 | 规则 | 搭档表现 | 需要的系统 |
|---|---|---|---|
| **G1**（Harbor West） | 固定单人：M1 = Jason（原作 #6 操控 J） | Cal 只出现在任务提示条文本 | 无 |
| **G2**（vice_city_mini 灰盒） | **任务绑定单人**：原作 J/L 单人任务按原作；原作 J+L 任务由本表 §1.4 指定“主控”，另一人只做文本（提示条署名 + 结算台词） | 文本 | `MissionDef.protagonist` 字段（切 SpriteFrames） |
| **G3**（劫案链） | 主控 + **AI 搭档**：搭档上车坐副驾，按任务角色执行 `Follow`（步行跟随）/`Gunner`（乘客射击，代替车内射击）/`Driver`（AI 开车，玩家射击为 P1） | 搭档 HP 不显示；**不会死亡**：受伤累计 60 后“倒地 8 s”自动起身，期间不跟随（避免护送挫败）；不计入 Wasted | AI 搭档、乘客射击 |
| **G4**（可选） | **自由切换**：J+L 任务中按 `switch_character`（键盘 `C` / 手柄十字键下）切换主控；仅当两人都处于步行、或同车时允许；切换耗时 0.5 s（屏幕两人头像翻转），镜头平移 0.4 s；带星时也可切换，通缉属于“团伙”共享 | 被切走的一方转为 AI 搭档 | 双主角切换（调研 03 §5：P2） |

### 1.4 核心任务主控表（G2/G3 起生效）

| 任务 | 原作操控（03 §1） | Demo 主控 | 搭档（G3 起 AI） | 理由 |
|---|---|---|---|---|
| M1 扣押场夺车（#6 Unwanted Attention） | J | Jason | Cal（文本 / G3 起 `Follow`） | 原作 |
| M5 集装箱里的车（#38 Meet the Heders） | J+L | Jason | Lucia（文本 / `Gunner`） | Raul 考验两人，Jason 先开车更贴“稳” |
| M4 拆车厂偷车（#45 Car Service） | L | Lucia | — | 原作 |
| M7 诱饵车（#48 First Impressions） | J+L | **Lucia**（驾驶） | Jason + Raul（`Gunner`×2） | 原作“Lucia 开车、Jason 和 Raul 压制警察” |
| M3 三连 Fleeca（#51 Credit Check） | J+L | Jason | Lucia（`Driver` 不启用，`Follow` 进门） | 原作可选一人；Jason 进门抢，Lucia 门口望风（文本） |
| M8 公寓突袭（#60 Bricked Up） | J+L | Jason | Lucia（任务中途“接应”后 `Follow`） | 公寓内被冲散后在停车场会合 |
| M6 三座基站（#61 Hidden Charges） | J+L | Lucia | Jason（`Gunner`） | 两人分工：Lucia 开 Karim 的 van 安放 |
| M10 卡特尔银行大劫案（#62 The Cartel Heist） | J+L | 外部 Jason；室内阶段两人轮换（UI 浮层里 Lucia 带经理下金库、Jason 守大厅，原作分工） | Raul、Nicole（室内文本）、Felipe（逃跑车司机） | 原作分工 |

---

## 2. 核心配角清单（覆盖 M1 / M5 / M4 / M7 / M3 / M8 / M6 / M10）

> “常驻点 / 触发点”全部引用 01 文档坐标。“功能定位”为【Demo】。

| 角色 ID | 角色 | 原作身份（调研） | 阵营 | 常驻地标 / 触发点 | 在 Demo 任务中的功能 | 出图优先级 |
|---|---|---|---|---|---|---|
| `npc_raul` | Raul Bautista | 老练银行劫匪、第 3 章大劫案主谋；自信、精于算计但越来越鲁莽【官方】 | 主角团（劫案团伙） | `LM_RAUL`（x 11–16, y 11–14，入口 (13, 15)） | **M3/M6/M10 任务发布人**；M5 考验出题人（Brian 引荐）；M7 乘客 + AI 枪手 | P1（俯视 + 头像） |
| `npc_brian` | Brian Heder | Keys 老牌毒品走私贩，Jason 的老板；把 Raul 引荐给两人【官方/攻略】 | 主角团（外围） | `LM_ROOFBAR`（x 15–19, y 26–28，入口 (17, 25)） | M5 发布人（屋顶酒吧引荐 Raul）；M1 委托人（文本：车交到他的车库） | P2（文本 + 头像【待补】） |
| `npc_cal` | Cal Hampton | Jason 最好的朋友，Brian 手下；胆小但忠诚【官方/Wiki】 | 主角团 | M1 随行（G1 Harbor West 安全屋门口） | M1 同行：G1 文本，G3 起 `Follow`（不开枪，遇枪战蹲下 = 原作“遇枪战就怂”） | P1 |
| `npc_andrea` | Andrea | Raul 团伙的通讯与伪装【攻略】 | 主角团（劫案团伙） | `LM_RAUL` 室内（文本） | M3 开场：发面具（外观选择 UI）；M10 无线电提示条署名 | P2（外貌【待补】，仅文本） |
| `npc_karim` | Karim | Raul 团伙黑客/技术员；VCIA Takedown 中身亡【攻略】 | 主角团（劫案团伙） | `CAR_RAUL_VAN` (17, 16)（他的 van） | M3：给染色包干扰器；**M6：提供 van、无线电报基站安放数**；M10：远程关安保（文本） | P1（白 T + 黑连帽衫【Wiki】，易做） |
| `npc_felipe` | Felipe | Raul 团伙车手，大劫案中临阵脱逃【攻略】 | 主角团 → 叛逃 | `CAR_BANK_ESCAPE` (37, 41) | M3 介绍；**M10 分支关键**：完美撤离时开逃跑车接人；紧急撤离时“临阵脱逃”（车开走，玩家改乘巴士） | P2（外貌【待补】，可用通用司机剪影） |
| `npc_nicole` | Nicole Park | Sinfrontera 银行保险库设计者/安全专家，被卡特尔监控，被两人劫走后入伙【攻略】 | 主角团（劫案团伙） | M10 室内（文本） | M10 金库 QTE 的“提示者”（QTE 每段开始前一句提示）；前置剧情 #54 Security Expert 以文本卡交代 | P2（外貌【待补】） |
| `npc_boobie` | Boobie Ike | Vice City 街头传奇，Jack of Hearts 老板，与 Dre'Quan 合伙 Only Raw Records【官方】 | 盟友（Only Raw Records） | `LM_JOH`（x 28–33, y 10–14，入口 (30, 9)）；提供公寓 `LM_SAFEHOUSE`（x 11–13, y 26–28） | **M8 发布人**（替他取货）；提供玩家出生点（Boobie 的公寓） | P1（光头、络腮胡、花衬衫、粗金链【Wiki】） |
| `npc_drequan` | Dre'Quan Priest | Jason 高中好友，Only Raw Records 合伙人【官方/攻略】 | 盟友 | `LM_JOH` | M8 结算台词；第 3 章剧情串场（文本） | P1（外貌【待补】） |
| `npc_randy` | Randy Kozlov | 俄裔高端赃车商，Leonida Auto World【攻略】 | 盟友（销赃） | `LM_AUTOWORLD`（x 28–31, y 52–55，入口 (29, 56)）；触发点 `TRIG_AUTOWORLD` (30, 60) | **M4 发布 + 收车**【Demo：原作写明“交给 Randy 的车行”，发布人由 Demo 指定为 Randy】 | P2（金项链【攻略】） |
| `npc_mendez` | Capt. Aldo Méndez | 腐败警察，主要反派之一，追杀两人抢“那只包”【攻略】 | 腐败警察（敌对） | 不常驻；M8 以“特遣队”形式出现 | **M8 敌方**：其手下“只射击不逮捕”（调研 README §4） | P2（复用警察模板换色） |
| `npc_valentina` | Valentina | Raul 团伙“银行家”（洗钱），安排两人入住 Y Hotel；后出卖 Raul【攻略】 | 主角团 → 背叛（第 4 章后） | `LM_YHOTEL`（x 61–65, y 38–43，入口 (66, 40)） | M10 结算：在 Y Hotel 门口交接（Demo 结算点），引出第 4 章 #63 Ocean Beach | P2（后梳银金色头发、金项链【Wiki】） |
| `npc_yasmani` | Yasmani Cabrera | Little Cuba 烟店老板、销赃人【攻略】 | 盟友（销赃） | 本版地图未放 Little Cuba（P2） | P2：现金洗白 / 销赃商店 | P2 |

**不出场但文本会提到**：Tomás“Tommy”（两人的儿子，动机）、Giorgio Gallo（“那只包”的主人，最终反派）、Kordell 团伙（M9 用，P2）。

---

## 3. 阵营与敌对关系

### 3.1 阵营定义【Demo】

| 阵营 ID | 包含 | 生成方式 | 武器 | 对玩家默认态度 | 会逮捕？ | 计入通缉 |
|---|---|---|---|---|---|---|
| `crew` 主角团 | Jason、Lucia、Raul 团伙、Cal、Brian | 任务脚本 | 搭档 AI：`pistol`（`Gunner` 用 `smg`） | 友好 | — | 搭档开火 = 玩家开火（热度算玩家的） |
| `ally` 盟友 | Boobie、Dre'Quan、Randy、Yasmani | 任务点站桩 NPC | 无 | 友好（被打 3 次变中立并关闭其任务 60 s） | — | — |
| `vcpd` 警方 | 普通 VCPD 徒步警察 + `cruiser` | 现有通缉系统 | 同 `docs/design/03` §3.3 | 0★ 中立；≥1★ 敌对 | ✓ | — |
| `vcpd_corrupt` Méndez 特遣队 | M8 包围警察（换色：深色制服 + 无警帽） | 任务脚本包围生成器 | `pistol` / `smg` | 任务内始终敌对 | **✗（只射击）**，本任务关闭 Busted | 生成时强制 3★ 显示（复用星级 HUD）；击杀不额外加星 |
| `swat` | M10 紧急撤离 SWAT 车（`van` 换皮）+ 2 名徒步 | M10 脚本 / 未来 4★ | `smg` | 敌对 | ✓ | 3★ 专属生成 |
| `cartel` 卡特尔 | Sinfrontera 银行保安（调研 02 §4：La Polilla Negra） | M10 室内浮层（不在街面生成） | — | 敌对（室内 QTE 文本） | — | — |
| `gang_salton` Salton 帮派 | 拆车厂打手（调研未写帮派名，Demo 只用中性 ID） | M4 区域生成 | `pistol`；追车 `compact` | 进入 `LM_CHOPSHOP` 院子 x 15–19, y 39–44 被看到即敌对 | ✗ | **不加警星**（“帮派热度”单独计） |
| `civilian` 平民 | 行人、交通司机 | 现有人口管理 | — | 中立 / 受惊逃跑 | — | 同现有规则 |

### 3.2 关系矩阵（行 = 攻击方的态度，对列）

| | crew | ally | vcpd | vcpd_corrupt | swat | gang_salton | civilian |
|---|---|---|---|---|---|---|---|
| **crew** | 友 | 友 | 有星时敌 | 敌 | 敌 | M4 内敌 | 中立 |
| **vcpd** | 有星时敌 | 中立 | 友 | 友（不互射） | 友 | 中立（不管帮派） | 保护 |
| **vcpd_corrupt** | 敌 | 中立 | 友 | 友 | 友 | 中立 | 无视 |
| **gang_salton** | 被发现后敌 | 中立 | 中立 | 中立 | 中立 | 友 | 中立 |

> 帮派与警察**互不交火**（Demo 简化，避免三方混战难调）；“帮派热度”只用于 M4 的帮派追车，不显示星级，HUD 用右上角红色骷髅图标 + 数字 1~2 代替（见 04 文档 UI 资产）。

---

## 4. 面向 `GTA-美术` 的角色像素资产增量清单

**规格（沿用现有实现，`player_topdown.png`）**：俯视 16×16 px/帧、朝 +X、横向条带、pivot (8,8)、1 px `ink` 描边、32 色（+ 04 文档决议的扩展色只能用于霓虹/招牌，**角色不用扩展色**）；程序旋转角色，不画多方向。头像 48×48 px（3×3 tiles），用于任务提示条左侧与结算浮层。

| 优先级 | 资产 ID / 文件 | 尺寸 | 帧 | 里程碑 | 说明 |
|---|---|---|---|---|---|
| P0 | `characters/jason_topdown.png` | 64×16 | 行走 4 | G1 | 反戴帽 + 白背心 + 纹身点；替换 `player_topdown.png` 的默认主角 |
| P0 | `characters/jason_topdown_shoot.png` | 32×16 | 举枪 1 + 开火 1 | G1 | 枪口在 +X 侧 2 px |
| P0 | `characters/jason_topdown_down.png` | 32×16 | 倒地 2 | G1 | Wasted |
| P0 | `ui/portraits/jason_48.png` | 96×48 | 常态 1 + 紧张 1 | G1 | 棕短寸、胡茬（`brick` 点阵）、墨镜可选 |
| P0 | `characters/lucia_topdown.png` | 64×16 | 行走 4 | G2 | 马尾拖尾 + 浅蓝下装 + 耳侧金点 |
| P0 | `characters/lucia_topdown_shoot.png` / `_down.png` | 32×16 ×2 | 2 / 2 | G2 | 同 Jason 规格 |
| P0 | `ui/portraits/lucia_48.png` | 96×48 | 常态 1 + 紧张 1 | G2 | 金圈耳环、金链、长发 |
| P1 | `characters/lucia_prison_topdown.png` + 头像 | 64×16 / 48×48 | 4 / 1 | G4 | 囚服 + 脚镣；**配色【待补】对照 Trailer 1** |
| P1 | `characters/raul_topdown.png` + `ui/portraits/raul_48.png` | 64×16 / 48×48 | 4 / 1 | G2 | 及肩棕发别耳后、修剪胡须、敞领白亚麻衬衫【Wiki】 |
| P1 | `characters/boobie_topdown.png` + 头像 | 64×16 / 48×48 | 2（站桩呼吸）/ 1 | G3 | 光头、络腮胡、花衬衫、粗金链【Wiki】 |
| P1 | `characters/cal_topdown.png` + 头像 | 64×16 / 48×48 | 4 / 1 | G3 | 敦实、邋遢胡子、海滨休闲装【Wiki】 |
| P1 | `characters/karim_topdown.png` + 头像 | 64×16 / 48×48 | 4 / 1 | G3 | 深色短发、白 T + 黑连帽衫【Wiki】 |
| P1 | `characters/cop_corrupt_topdown.png` | 64×16 + 32×16 射击 | 4 + 2 | G3 | 现有警察模板换色（深色制服、无帽），M8 用 |
| P1 | `characters/swat_topdown.png` | 64×16 + 32×16 | 4 + 2 | G3 | 头盔 + 深灰防弹衣，`slate`/`asphalt` |
| P1 | `characters/gang_salton_topdown.png` | 64×16 + 32×16 | 4 + 2 | G2 | 通用帮派打手（背心 + 头巾），换色模板 ×2 |
| P2 | `ui/portraits/{brian,drequan,randy,valentina,nicole,andrea,felipe}_48.png` | 48×48 | 1 | G3–G4 | 【待补】外貌须对照官方截图/预告片后再画；未到图前用通用剪影头像 `portrait_unknown_48.png` |
| P2 | `characters/cartel_guard_topdown.png` | 64×16 | 4 | G4 | La Polilla Negra 银行保安（若 M10 做室内单屏） |

**交付验收**：① 色板校验 `generate_assets.py verify()` 通过（角色只用原 32 色）；② 与 `player_topdown.png` 同 pivot/碰撞；③ Jason/Lucia 同屏 2 秒可辨（§1.1）；④ 【待补】项不得凭想象定稿。
