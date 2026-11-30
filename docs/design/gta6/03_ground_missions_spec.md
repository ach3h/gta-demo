# 03 · 地面主线任务可执行规格（M1 + M5 → M4 → M7 → M3 → M8 → M6 → M10）

> GTA 6 改编 v0.1 · ⚠️ 含剧情剧透 · 任务名、原作流程全部对应 `docs/research/gta6/03-missions-ground.md`（§1 主表编号 `#N`、§3 规格 `M1–M14`）；本页新增的只有 Demo 规则（步骤、数值、坐标）。
> **坐标**：vice_city_mini 坐标全部引用 [01_vice_city_map_spec.md](01_vice_city_map_spec.md) §4（写法：`` `ID` ``（坐标））；Harbor West 坐标统一加前缀 **HW**，引用 `docs/design/01_world_and_map.md` §2.5。
> **规则基线**：通缉 1~3★、消星、Busted/Wasted、任务状态机、任务 JSON 全部沿用 `docs/design/03_weapons_wanted_and_mission.md` §3–§4 与 `docs/design/04_state_machines_and_ui.md` §3–§5（状态名 `Idle/Active/ObjectiveComplete/Success/Failed` 不改）。
> **代码现状（已查 `game/scripts/`）**：仓库里**还没有任务脚本/任务数据结构**（无 `MissionManager`、无 `res://data/missions/`）；`tools/ascii_to_ldtk.py` 写出的 `MissionTrigger` 用的是 `hot_delivery` / `street_rampage`，而设计文档是 `delivery_01` / `rampage_01`。本页统一用**设计文档的 JSON 结构**（`docs/design/03` §4.3），任务 ID 前缀 `gta6_`；开发实现 `MissionManager` 时请给旧 ID 做别名映射（见 04 文档 §3.2）。

---

## 0. 通用约定

### 0.1 任务链与里程碑

```text
G1  Harbor West：M1 扣押场夺车（gta6_m1）—— 验证“GTA 6 味道”的换皮任务
G2  vice_city_mini 灰盒：M5 → M4 → M7(lite) → M3            （+ M1 的 vice 版 gta6_m1_vc 可选）
G3  劫案链：M7(完整，AI 枪手) → M8 → M6 → M10（变量 heist_towers、分支结局）
G4  可选：§9 摘要表里的 P2 任务（Keys / Port Gellhorn Level、终幕）
线性前置：M5 → M4 → M7 → M3 → M8 → M6 → M10（每个任务 Success 后解锁下一个；调试菜单可跳过前置）
```

| 任务 | 原任务（03 §1 / §3） | 里程碑 | 前置 | 主控（搭档） | 发布点 |
|---|---|---|---|---|---|
| `gta6_m1` | M1 · #6 Unwanted Attention | G1 | 无 | Jason（Cal 文本） | HW 安全屋门口 |
| `gta6_m5` | M5 · #38 Meet the Heders（后半） | G2 | 无（vice 链第 1 个） | Jason（Lucia 文本 → G3 `Gunner`） | `TRIG_ROOFBAR` (17, 25) |
| `gta6_m4` | M4 · #45 Car Service | G2 | `gta6_m5` | Lucia | `TRIG_AUTOWORLD` (30, 60) |
| `gta6_m7` | M7 · #48 First Impressions | G2 lite / G3 完整 | `gta6_m4` | Lucia（Jason + Raul `Gunner`） | `TRIG_WAXMAN` (49, 16) |
| `gta6_m3` | M3 · #51 Credit Check | G2 | `gta6_m7` | Jason（Lucia 文本/`Follow`） | `TRIG_RAUL` (13, 15) |
| `gta6_m8` | M8 · #60 Bricked Up | G3 | `gta6_m3` | Jason（Lucia 接应后 `Follow`） | `TRIG_JOH` (30, 9) |
| `gta6_m6` | M6 · #61 Hidden Charges | G3 | `gta6_m8` | Lucia（Jason `Gunner`） | `TRIG_RAUL` (13, 15) |
| `gta6_m10` | M10 · #62 The Cartel Heist | G3 | `gta6_m6`（`heist_towers ≥ 1`） | Jason 外部 / 室内两人 | `TRIG_RAUL` (13, 15) |

### 0.2 任务 JSON 扩展（在 `delivery_01` 结构上**只加不改**）

| 新增 `step.type` | 完成条件 | 现有可复用 |
|---|---|---|
| `reach_zone` | 玩家（或指定载具）进入矩形，`stop_speed` 可选 | 同 `reach_target` |
| `interact_hold` | 步行、距交互点 ≤ 16 px、按住 `interact` N 秒（松手进度以 2 倍速回退，同 Busted 进度规则） | 进度圈 UI 复用 `fx_arrest_ring` 换色 |
| `robbery` | `interact_hold` + 淡出 0.3 s 浮层 + 完成时发钱与热度 | `RobberyTarget` 实体 |
| `spray_vehicle` | 指定载具在任一 `SprayShop` 成功喷漆（监听喷漆成功事件） | 现有快喷车坊 |
| `lose_wanted` | `WantedState` 进入 `Escaped` | 现有通缉 |
| `lose_gang` | 所有敌对帮派载具距玩家 > 480 px 或被毁，持续 5 s | 新（帮派追车） |
| `swap_vehicle` | 进入指定任务车，且此刻无警察 LOS | 现有上下车 |
| `qte` / `cash_grab` | 室内 UI 浮层小游戏（M10） | 新 |
| `branch` | 按条件跳到不同 step | 新（很小） |

| 新增 `action` | 参数 | 说明 |
|---|---|---|
| `set_min_wanted` / `force_police_spawn` / `start_timer` | 同现有 | 沿用 |
| `spawn_vehicle` | `point_id`、`vehicle_id`、`tag`、`color_variant` | 读 01 文档 `POINTS` |
| `spawn_npc` | `point_id`、`npc_id`、`faction`、`role(Follow/Gunner/Idle)` | 阵营见 02 文档 §3 |
| `spawn_surround` | `points[]`、`kind`、`faction`、`foot_per_car` | M8 包围生成器 |
| `set_busted_enabled` | `bool` | M8 关闭 Busted |
| `spray_shop_refuse` | `shop_id`、`text_key` | M8 让西快喷拒绝服务 |
| `activate_roadblocks` | `ids[]` | 强制激活指定堤道路障 |
| `set_var` / `add_var` | `key`、`value` | 写 `MissionVars`（`heist_towers` 等） |
| `story_card` | `card_id` | 文本剧情卡（承接跳过的任务，见 §10.3） |

### 0.3 统一奖励公式与经济曲线

```text
reward = base + per_second_left × 剩余秒数(向下取整) + round(任务车HP / 最大HP × hp_bonus_max)
```

| 任务 | base | per_second_left | hp_bonus_max | 典型到手 | 曲线意图 |
|---|---|---|---|---|---|
| M1 | 1000 | 5 | 300 | ≈ $1,400 | 与《限时黑货递送》一致（直接套用） |
| M5 | 1200 | 5 | 300 | ≈ $1,700 | — |
| M4 | 1500 | 5 | 500 | ≈ $2,300 | 豪车：车况更值钱 |
| M7 | 3000 | 0 | 0 | $3,000 | 固定酬劳（诱饵） |
| M3 | 4500（3 × $1,500 现金袋）+ 1500 完成奖 | 5 | 0 | ≈ $6,500 | 第一次“抢银行” |
| M8 | 4000 | 0 | 0 | $4,000 | — |
| M6 | 1000 × `heist_towers` +（满 3 座 +500） | 0 | 0 | $1,000–3,500 | 准备任务 |
| M10 | 完美 150,000 / 紧急 100,000 | 0 | 0 | — | 原作数额（调研 03 §3 M10） |

---

## 1. M1 · 扣押场夺车 `gta6_m1`（**优先落地**，原型 #6 Unwanted Attention）

> 原作：和 Cal 开车到 Hamlet 警察扣押场 → 搜出红色 Phoenix → 甩掉警察 → 开去 Pay 'n' Spray 喷漆 → 交到 Brian 的车库（调研 03 §3 M1）。
> 套用方式：**逐项对位《限时黑货递送》`delivery_01`**，只多一个“必须喷漆”步骤（原作就有喷漆环节）。

### 1.1 字段对位表

| 《限时黑货递送》`delivery_01` | M1 `gta6_m1`（G1 · Harbor West） | M1 `gta6_m1_vc`（G2 · vice_city_mini，可选） |
|---|---|---|
| 委托人：老麦（文本） | Brian（文本）；Cal 同行（文本） | 同左 |
| 触发点：仓库侧门 HW (20,68)，半径 24 px | 安全屋门口人行道 HW (24,60)，半径 24 px，`requires_on_foot=true`，`requires_wanted_clear=true` | `TRIG_IMPOUND` (35, 32) |
| 任务车：`van` HW (22,68) | **红色 `muscle`**（`color_variant=0`，Phoenix 替身）停在**警局停车场 = 扣押场** HW (28,28)，`angle_deg=180`，`mission_only=true`，`tag=mission_car` | `CAR_IMPOUND_TARGET` (34, 29)，在 `ZN_IMPOUND_YARD`（x 33–36, y 27–30） |
| 扣押场 | HW 警局停车场 x 12–33, y 22–29（已有 2 辆停放 `cruiser` HW (14,24)、(18,24)） | `ZN_IMPOUND_YARD`（x 33–36, y 27–30），岗亭 `LM_IMPOUND`（x 35–36, y 26–26，入口 (35, 27)） |
| 中途事件：上车强制 2★ | 上车强制 **2★**（`heat=max(heat,60)`），停放的 2 辆 `cruiser` 立即激活 + 再刷 1 辆（距 400 px、镜头外） | 同左（警局 `LM_POLICE` 就在隔壁） |
| — | **新步骤：喷漆**——开进任一快喷车坊并成功喷漆（任务内 `cost_override=0`，仍要求“无警察看到”） | 快喷·西 `ZN_SPRAY_W_PAD`（x 33–36, y 57–59）或快喷·东 `ZN_SPRAY_E_PAD`（x 61–64, y 13–15） |
| 目标点：北岸废车场交货区 HW x 50–52, y 13–15 | 同一交货区，文本改为“Brian 的车库”（`MissionTarget(gta6_m1, step 3)`） | `ZN_STORAGE_D`（x 15–17, y 29–31） |
| 限时 120 s（坐进货车起） | **120 s**（坐进 `muscle` 起） | 120 s |
| 交货条件：车速 < 20 px/s 且通缉 `Clear` | 同左 + `flag_sprayed=true` | 同左 |
| 失败：Wasted / Busted / 超时 / 车毁 / 弃车 15 s | 同左 | 同左 |
| 奖励：1000 + 5×剩余秒 + 车况×300 | **完全相同** | 同左 |

**节奏校验（G1）**：扣押场 → 快喷车坊 HW (64–67,10–12) 约 70 tiles（`muscle` 理想 4.3 s，实测按 ×3 ≈ 13 s）；喷漆 2 s；快喷 → 交货区约 15 tiles。2★ 追逐 + 脱离视线冷却 10 s ≈ 30–60 s。**目标总耗时 50–80 s，120 s 限时留 40 s 余量**（首次成功率目标 ≈ 70%，与 `delivery_01` 相同）。G2 版：扣押场 → 快喷·西 41 tiles、扣押场 → 仓储交车区 21 tiles（01 文档 §1.1 实测）。

### 1.2 流程（`MissionState` 与 04 文档完全一致）

| 步骤 | `MissionState` | 提示条文本（12 px，≤ 30 字） | 完成条件 | `on_complete` |
|---|---|---|---|---|
| 0 | `Idle` | — | 步行进入触发圈、0★ | 开场文本：“Cal：Brian 的红色肌肉车被扣在警局停车场，咱去捞出来。” |
| 1 | `Active` step 1 | “潜进扣押场，偷走那辆红色肌肉车” | 玩家坐进 `mission_car` | `set_min_wanted 2`；`force_police_spawn Cruiser×1 @400px`；`start_timer 120` |
| — | `ObjectiveComplete` 1.5 s | “警报响了！去快喷车坊把车喷掉！” | — | 雷达两处快喷图标闪 3 s |
| 2 | `Active` step 2 | “把车开进快喷车坊（甩开视线才能喷）” | `spray_vehicle(mission_car)` 成功 | 置 `flag_sprayed=true`；喷漆照常清星 |
| — | `ObjectiveComplete` 1.5 s | “车换了个颜色，条子认不出了。” | — | — |
| 3 | `Active` step 3 | “把车交到 Brian 的车库” | 车在交货区、车速 < 20、0★ | — |
| — | `ObjectiveComplete` 1.5 s | “Cal：Brian 会满意的……大概。” | — | — |
| 4 | `Success` | “任务完成 +$X” | — | 结算；车保留给玩家；60 s 后可重玩 |

- step 2 期间若已经甩掉警察（0★）也**必须喷漆**（原作要求）；若带星进快喷但被警察看着 → 现有提示“警察看着呢！”。
- step 3 期间重新惹到警察（≥1★）→ 交货区变红，提示“条子还跟着呢！先甩掉他们”（与 `delivery_01` 相同）。

### 1.3 完整数据（`res://data/missions/gta6_m1.json`）

```json
{
  "id": "gta6_m1",
  "title": "扣押场夺车",
  "source": "GTA VI #6 Unwanted Attention（调研 03 §3 M1）",
  "milestone": "G1",
  "level": "HarborWest",
  "protagonist": "jason",
  "partner": { "npc_id": "npc_cal", "role": "TextOnly" },
  "trigger": { "tile": [24, 60], "radius_px": 24, "requires_on_foot": true, "requires_wanted_clear": true, "marker": "Ring" },
  "setup": [
    { "action": "spawn_vehicle", "tile": [28, 28], "vehicle_id": "muscle", "color_variant": 0, "angle_deg": 180, "tag": "mission_car", "mission_only": true }
  ],
  "steps": [
    { "step": 1, "type": "enter_vehicle", "vehicle_tag": "mission_car", "text_key": "gta6_m1_s1",
      "on_complete": [ { "action": "set_min_wanted", "stars": 2 },
                       { "action": "force_police_spawn", "kind": "Cruiser", "count": 1, "distance": 400 },
                       { "action": "start_timer", "seconds": 120 } ] },
    { "step": 2, "type": "spray_vehicle", "vehicle_tag": "mission_car", "shop": "any", "cost_override": 0, "text_key": "gta6_m1_s2",
      "on_complete": [ { "action": "set_flag", "key": "flag_sprayed", "value": true } ] },
    { "step": 3, "type": "reach_target", "target": { "rect": [50, 13, 52, 15] }, "require_vehicle_tag": "mission_car",
      "require_wanted_clear": true, "require_flags": ["flag_sprayed"], "stop_speed": 20, "text_key": "gta6_m1_s3" }
  ],
  "fail_conditions": ["wasted", "busted", "timer_zero", "vehicle_destroyed:mission_car", "vehicle_abandoned:mission_car:15"],
  "reward": { "base": 1000, "per_second_left": 5, "vehicle_hp_bonus_max": 300 },
  "replay_cooldown_sec": 60,
  "fail_retry_cooldown_sec": 10
}
```

`gta6_m1_vc` 只改 `level="ViceCityMini"`、`trigger.point_id="TRIG_IMPOUND"`、`setup[0].point_id="CAR_IMPOUND_TARGET"`、`steps[2].target.zone_id="ZN_STORAGE_D"`。

### 1.4 M1 验收标准（QA）

- [ ] 从 HW 安全屋出生到触发 M1 ≤ 10 s；触发后提示条显示 step 1 文本，雷达在警局停车场显示目标方块。
- [ ] 坐进红色 `muscle` 的同一帧：星级 = 2，计时器出现 `02:00`，停放的 2 辆警车开始追击。
- [ ] 未喷漆直接开进交货区（即使 0★）不会完成；提示条保持 step 2。
- [ ] 被警察看着时进快喷 → 拒绝并提示；甩开视线后喷漆成功 → 本任务不扣钱、星级清零、车 HP 回满。
- [ ] 喷漆后 0★ 交车 → `Success`，奖励 = 1000 + 5×剩余秒 + round(HP比×300)（例：剩 52 s、满血 → $1,560）。
- [ ] 5 种失败条件逐一触发均进入 `Failed`，失败后 `mission_car`（玩家不在车上时）被移除、10 s 后触发圈重新出现。
- [ ] 与 `delivery_01` 同时只能有 1 个任务非 `Idle`。

---

## 2. M5 · 集装箱里的车 `gta6_m5`（原型 #38 Meet the Heders 后半）

| 项 | 内容 |
|---|---|
| 里程碑 / 前置 | G2 / 无（vice 链第 1 个） |
| 主控 / 搭档 | Jason / Lucia（G2 文本，G3 `Gunner`） |
| 发布 | Bayside 屋顶酒吧：Brian 引荐 Raul，Raul 出考题（剧情为原作）。`TRIG_ROOFBAR` (17, 25) |
| 载具 | 出发 `van`：`CAR_ROOFBAR_VAN` (19, 25)；目标 `muscle`（藏在集装箱里） |
| 关键坐标 | 码头 `ZN_PORT_APRON`（x 4–43, y 66–70）；集装箱 C1–C8（01 文档 §3）；交车 `ZN_STORAGE_D`（x 15–17, y 29–31）仓储 `LM_STORAGE`（x 11–14, y 29–31，入口 (15, 30)） |
| 限时 | 150 s（坐进 `muscle` 起） |
| 新系统 | 集装箱交互（复用 `MissionTrigger` + `interact_hold`） |

**专属机制：找 Scoop 集装箱**（原作：搜 Scoop 集装箱撬开取车）
- 8 个集装箱中 3 个带 Scoop 标志：**C4、C6、C7**（集装箱遮罩变体 `container_scoop`）。每次开始任务随机其中 1 个为正确箱（种子 = 任务开始时间）。
- 交互：步行到箱门端 1 tile 内按住 `interact` 2.0 s。非 Scoop 箱：提示“不是 Scoop 的箱子”（不耗时）；错误的 Scoop 箱：“空的”。
- 出箱方向（保证车能开出来）：C4 → 东（门外 (42, 68) 空地）；C6 → 东（门外 (30, 69)）；C7 → 西（门外 (23, 70)）。打开后集装箱换为 `container_open` 道具，`muscle` 在箱内生成、车头朝出口。

| 步骤 | 状态 | 提示条 | 完成条件 | on_complete |
|---|---|---|---|---|
| 1 | `Active` | “Raul：港口有个 Scoop 集装箱，里面的车归你们了” | 坐进 `van`（或任意车）进入 `ZN_PORT_APRON` | — |
| 2 | `Active` | “找到带 Scoop 标志的集装箱并撬开” | 正确箱 `interact_hold 2.0` | 生成 `muscle`（`tag=mission_car`） |
| 3 | `Active` | “开走箱子里的车” | 坐进 `mission_car` | `set_min_wanted 2`；`force_police_spawn Cruiser×2`（码头路两端，距 400 px）；`start_timer 150` |
| 4 | `Active` | “甩掉警察，把车送到 Big House Storage” | 车在 `ZN_STORAGE_D` 内、车速 < 20、0★ | — |
| 5 | `Success` | “Lucia：……后备箱里那是颗人头吗？” | — | 彩蛋文本（原作：后备箱里有人头）；结算 |

| 敌人 / 警力 | 2★ 标准配置（`docs/design/03` §3.3）；港口内无额外敌人 |
|---|---|
| 消星路线 | 快喷·西 `ZN_SPRAY_W_PAD`（x 33–36, y 57–59）离码头仅约 7 tiles，是新手路线 |
| 失败 | Wasted / Busted / 超时 / `mission_car` 被毁 / 弃车 15 s |
| 奖励 | 1200 + 5×剩余秒 + round(HP比×300) |

**QA**
- [ ] C4/C6/C7 三个箱子都能作为正确箱生成，且车都能直接开出（不卡集装箱、不卡基站 `CELL_S`）。
- [ ] 非 Scoop 箱、错误 Scoop 箱提示正确；交互进度松手回退。
- [ ] 码头 → 仓储交车区实测 ≤ 25 s（无警察时）；150 s 内含甩警首次通关率 ≥ 70%。
- [ ] 交车成功后显示后备箱彩蛋文本 2 s，再弹结算。

---

## 3. M4 · 拆车厂偷车 `gta6_m4`（原型 #45 Car Service）

| 项 | 内容 |
|---|---|
| 里程碑 / 前置 | G2 / `gta6_m5` |
| 主控 | Lucia（原作 L） |
| 发布 | Randy 车行门口（Demo 指定 Randy 发布；原作写明交车到 Randy 的车行）。`TRIG_AUTOWORLD` (30, 60) |
| 关键坐标 | 拆车厂 `LM_CHOPSHOP`（x 15–19, y 39–44，入口 (17, 45)）；目标车 `CAR_CHOP_TARGET` (17, 41)；交车 `ZN_AUTOWORLD_D`（x 28–31, y 56–59）；车行 `LM_AUTOWORLD`（x 28–31, y 52–55，入口 (29, 56)） |
| 院子出入口 | 南门 x 16–18, y 45（接二号干道）；北门 x 16–17, y 38（接中线路） |
| 载具 | 目标 `muscle`（Schafter V12 替身，`color_variant=1` 黑）；帮派追车 `compact` |
| 限时 | 180 s（坐进目标车起） |
| 新系统 | **帮派敌对阵营 `gang_salton`**（步行 + 追车，不加警星） |

**帮派配置**
| 项 | 值 |
|---|---|
| 院内打手 | 4 名 `gang_salton`（`pistol`，HP 60）站位 (16, 40)、(19, 40)、(15, 43)、(19, 43)，巡逻半径 2 tiles |
| 发现判定 | 视锥 90°、半径 160 px、射线不被 `SOLID` 挡；**车辆进入院子 = 立即发现** |
| 未被发现就上车 | 帮派追车 1 辆（从南门生成） |
| 被发现后上车 | 帮派追车 2 辆（南门 + 北门）+ 院内打手开火（命中率 55%，间隔 0.8 s，伤害同警察） |
| 追车 AI | 复用警车追击 AI（RoadGraph 寻路 + 近距离直追 + PIT），**不下车抓捕**；极速 190 px/s |
| 帮派热度 HUD | 右上角星级下方红色骷髅 + 追车数量；`lose_gang` 完成后淡出 |

| 步骤 | 状态 | 提示条 | 完成条件 | on_complete |
|---|---|---|---|---|
| 1 | `Active` | “Randy：Salton 拆车厂里有辆黑色豪车，弄来” | 步行或驾车进入 `ZN_CHOP_YARD`（x 15–19, y 39–44） | 打手进入警戒 |
| 2 | `Active` | “偷走那辆黑色豪车” | 坐进 `CAR_CHOP_TARGET` (17, 41) | 按是否被发现生成 1 或 2 辆帮派追车；`start_timer 180` |
| 3 | `Active` | “甩掉帮派的追车” | `lose_gang` | — |
| 4 | `Active` | “把车开进 Randy 的车行” | 车在 `ZN_AUTOWORLD_D` 内、车速 < 20、0★、无帮派车 480 px 内 | — |
| 5 | `Success` | “Randy：车况不错，钱照付。” | — | 结算 |

- 本任务内**撞/打帮派不加警星**；但撞行人、打警察照常加热度（现有规则）。
- 失败：Wasted / Busted / 超时 / 目标车被毁 / 弃车 15 s。
- 奖励：1500 + 5×剩余秒 + round(HP比×500)。

**QA**
- [ ] 步行潜入、背后上车 → 只来 1 辆追车；开车冲进院子 → 2 辆追车 + 打手开火。
- [ ] 帮派车不触发 Busted、不显示警星；骷髅图标正确计数。
- [ ] 车行 → 拆车厂 28 tiles、拆车厂 → 交车区 31 tiles（01 §1.1），全程无警察时 ≤ 30 s。
- [ ] 帮派与警察互不交火（02 文档 §3.2）。

---

## 4. M7 · 诱饵车 `gta6_m7`（原型 #48 First Impressions）

| 项 | 内容 |
|---|---|
| 里程碑 / 前置 | G2 lite（无 AI 枪手）/ G3 完整；前置 `gta6_m4` |
| 主控 / 搭档 | Lucia 驾驶；Jason + Raul `Gunner`（原作：Lucia 开车、Jason 和 Raul 压制警察） |
| 发布 | 北堤道湾中小岛 Waxman Island 停车场：Raul 刚抢完一家 Fleeca（画外）冲上车。`TRIG_WAXMAN` (49, 16) 位于 `ZN_WAXMAN`（x 47–51, y 14–18） |
| 关键坐标 | 换车点 `ZN_RIALTO`（x 47–51, y 52–56）、换乘车 `CAR_RIALTO_VAN` (49, 54)；送达 `ZN_RAUL_YARD`（x 11–19, y 15–17） |
| 动线 | Waxman（北堤道中段）→ 任一侧上岸 → 绕到南堤道 → Rialto（46 tiles）→ 换 van → 回 Stockyard（70 tiles） |
| 载具 | 玩家自带任意车（建议 `compact`）→ `van` |
| 限时 | step 2 限时 120 s |
| 新系统 | **AI 乘客射击 `Gunner`**（或把 P1 车内射击提前） |

**`Gunner` AI（G3）**
| 参数 | 值 |
|---|---|
| 目标 | 半径 176 px 内、有 LOS 的最近警车/警察（有通缉时优先警车） |
| 武器 | Jason `smg`、Raul `pistol`（弹药无限，不占玩家弹药） |
| 射速 / 命中 | smg 点射 3 发/0.6 s，命中率 40%；pistol 0.8 s 1 发，命中率 55%；伤害同武器表 |
| 热度 | 计入玩家（攻击警察 +40，保底 1★）；本任务已强制 2★，不额外保底到 3★ 除非打爆警车 |
| 表现 | 车窗侧闪 1 帧曳光；提示条左侧显示开火者头像 |

| 步骤 | 状态 | 提示条 | 完成条件 | on_complete |
|---|---|---|---|---|
| 1 | `Active` | “开车到 Waxman 停车场接人” | 驾车进入 `ZN_WAXMAN`、车速 < 20、0★ | Raul 跑上车（2 s 脚本）；`set_min_wanted 2`；`force_police_spawn Cruiser×2`（北堤道两端）；`start_timer 120` |
| 2 | `Active` | “甩开尾巴，开到 Rialto 停车场换车” | 进入 `ZN_RIALTO`（星级可 > 0） | — |
| 3 | `Active` | “趁没人看见，换上那辆面包车” | `swap_vehicle(CAR_RIALTO_VAN)`：上车瞬间**无警察 LOS** | 通缉直接 → `Escaped`（原作“换车甩警”）；停止计时 |
| 4 | `Active` | “把 Raul 送回 Stockyard” | `van` 进入 `ZN_RAUL_YARD`、车速 < 20、0★ | — |
| 5 | `Success` | “Raul：真正的活儿在别处——你们只是诱饵。” | — | 结算 $3,000（原作反转：他们是诱饵） |

- **G2 lite**：跳过 `Gunner`，搭档开火改为提示条文本；其余完全相同。
- 3★ 时堤道口路障（`RB_CW2_W` (43, 48)、`RB_CW2_E` (55, 48)）会封住去 Rialto 的引桥：**本任务不触发 3★ 除非玩家自己打爆警车**，这是给高手的风险。
- 失败：Wasted / Busted / step 2 超时 / 载具被毁 / 弃车 15 s（Raul 在车上）。

**QA**
- [ ] 进 Waxman 光圈同一帧 2★；Raul 上车后 `Gunner` 开始对 176 px 内警车开火（G3）。
- [ ] 在 Rialto 被警察看着时换车被拒（提示“被看见了，先甩开！”）；无 LOS 时换车立即清星。
- [ ] Waxman → Rialto 实测 46 tiles，必须过至少 1 段堤道桥面。
- [ ] lite 版与完整版共用同一 JSON，`partner.role` 一个字段切换。

---

## 5. M3 · 三连 Fleeca `gta6_m3`（原型 #51 Credit Check）

| 项 | 内容 |
|---|---|
| 里程碑 / 前置 | G2 / `gta6_m7` |
| 主控 | Jason（Lucia 门口望风，文本 / G3 `Follow`） |
| 发布 | Stockyard 规划室：认识 Raul 团伙 Andrea、Karim、Felipe，选面具、拿染色包干扰器（原作）。`TRIG_RAUL` (13, 15)，规划室 `LM_RAUL`（x 11–16, y 11–14，入口 (13, 15)） |
| 目标 | `LM_FLEECA_1`（x 34–37, y 10–12，入口 (35, 9)）、`LM_FLEECA_2`（x 11–14, y 52–54，入口 (12, 51)）、`LM_FLEECA_3`（x 62–65, y 53–55，入口 (66, 54)） |
| 收尾 | 回 Boobie 的公寓 `LM_SAFEHOUSE`（x 11–13, y 26–28，入口 (12, 25)）（原作：甩警 → 回公寓） |
| 载具 | 低调车 `compact`：`CAR_RAUL_COMPACT` (13, 16) |
| 限时 | 240 s（驶出规划室院子起） |
| 新系统 | `RobberyTarget` + 抢劫读条（P0） |

**抢劫读条（`robbery`）**
| 参数 | 值 |
|---|---|
| 开始条件 | 步行、距 Fleeca 入口 ≤ 16 px；**任务车须停在入口 64 px 内**（否则提示“车停近点，跑路要快”） |
| 读条 | 按住 `interact` 4.0 s；淡出 0.3 s 显示“柜员把钱装袋”浮层；松手回退 |
| 读条中被警察看到 | 每次 +10 热度（不中断） |
| 完成 | +$1,500 现金袋；热度保底：第 1 家 **1★**（20）、第 2 家 **2★**（60）、第 3 家 **3★**（120）——按“已抢家数”计，顺序自由 |
| 染色包干扰器 | 文本道具；若未完成 M3 开场对话就离开（不可能，强制对话）—— 仅叙事 |

推荐路线（雷达按此顺序显示，玩家可改）：规划室 → #1 Crosstown（36 tiles）→ #2 Rockridge（65 tiles）→ #3 Ocean Beach（59 tiles，必须过堤道）。第 3 家在岛上：出门即 3★，**堤道口路障 4 个点全部可用**（`activate_roadblocks [RB_CW1_W, RB_CW1_E, RB_CW2_W, RB_CW2_E]`），离岛要么冲卡、要么先去快喷·东 `ZN_SPRAY_E_PAD`（x 61–64, y 13–15）（46 tiles）——对应调研“最后一家出门即遇路障”。

| 步骤 | 状态 | 提示条 | 完成条件 | on_complete |
|---|---|---|---|---|
| 1 | `Active` | “Raul：三家 Fleeca，一家都不能漏” | 坐进 `CAR_RAUL_COMPACT` 驶出 `ZN_RAUL_YARD` | `start_timer 240` |
| 2 | `Active` | “抢劫 Fleeca（0/3）” | `robbery` ×3（任意顺序） | 每家：发钱 + 热度保底；第 3 家完成：`activate_roadblocks` 4 个堤道点 |
| 3 | `Active` | “甩掉警察，回公寓” | 0★ 后到达安全屋入口 3×3 区域 | — |
| 4 | `Success` | “Andrea：干净利落。下次玩大的。” | — | 结算：现金 4500 + 完成奖 1500 + 5×剩余秒 |

- 中途车被毁不失败（抢来的车也行），但 `vehicle_abandoned` 不适用；失败：Wasted / Busted / 超时。
- 现金袋在 Wasted/Busted 时丢失（任务失败即不结算）。

**QA**
- [ ] 任意顺序抢 3 家，星级严格按 1→2→3 递增；单家重复抢无效（入口光圈消失）。
- [ ] 第 3 家完成后 3★，堤道两端路障可见；从岛上任一堤道出岛都会遇到路障。
- [ ] 240 s 内含甩 3★（15 s 冷却）首次成功率 ≥ 60%；全程理想驾驶约 20 s（243 tiles @ `compact` 190 px/s）。
- [ ] 车停在入口 64 px 外时无法开始读条，提示正确。

---

## 6. M8 · 公寓突袭 `gta6_m8`（原型 #60 Bricked Up）

| 项 | 内容 |
|---|---|
| 里程碑 / 前置 | G3 / `gta6_m3` |
| 主控 / 搭档 | Jason / Lucia（被冲散，停车场“接应”后 `Follow`/`Gunner`） |
| 发布 | Jack of Hearts：替 Boobie 去取货。`TRIG_JOH` (30, 9)，俱乐部 `LM_JOH`（x 28–33, y 10–14，入口 (30, 9)） |
| 关键坐标 | 公寓 `LM_VENTURE`（x 16–20, y 52–56，入口 (18, 57)）、楼门 `VENTURE_DOOR` (18, 57)、停车场 `ZN_VENTURE_LOT`（x 10–20, y 57–59）、Lucia `NPC_LUCIA_M8` (10, 59)、可抢车 `CAR_VENTURE_1` (12, 58) / `CAR_VENTURE_2` (15, 58)、包围警车 `M8_COP_1` (11, 57)、`M8_COP_2` (20, 59)、`M8_COP_3` (12, 62)、`M8_COP_4` (18, 63) |
| 载具 | 任意（去程自备；回程抢停车场车或包围警车） |
| 新系统 | **开局 3★ 包围生成器**、关闭 Busted、快喷拒绝服务 |

**敌人配置（Méndez 特遣队 `vcpd_corrupt`）**
| 项 | 值 |
|---|---|
| 包围 | 4 辆 `cruiser`（换色）停在 `M8_COP_1..4`，车头对准楼门；每车 1 名徒步（共 4 名），持 `pistol`，命中率 70%，间隔 0.6 s |
| 后续 | 星级强制 3★ 并锁定 20 s（锁定期间不进入 `SearchingCooldown`）；之后按标准 3★ 补员（警车上限 3） |
| 规则 | `set_busted_enabled false`（只射击不逮捕，调研 README §4）；击杀不额外加星 |
| 快喷 | `spray_shop_refuse LM_SPRAY_W`（“Méndez 的人刚来过，今天不接！”）；快喷·东可用（离公寓 85 tiles，要过堤道） |
| 路障 | 3★ 正常：玩家前方 320–640 px 选点 + 堤道口优先 |

| 步骤 | 状态 | 提示条 | 完成条件 | on_complete |
|---|---|---|---|---|
| 1 | `Active` | “Boobie：去 Venture 公寓把货取回来” | 步行到 `VENTURE_DOOR` (18, 57) 按 `interact` | 淡出 3 s 室内过场：“货到手——门被撞开了！Méndez 的人！” |
| 2 | `Active` | “冲出包围，找到 Lucia！” | 出门后到 `NPC_LUCIA_M8` (10, 59) 24 px 内 | `spawn_surround` 在出门瞬间执行；`set_min_wanted 3`；Lucia 入队 |
| 3 | `Active` | “抢辆车，甩掉 Méndez 的人” | `lose_wanted`（3★ 冷却 15 s，或去快喷·东） | — |
| 4 | `Active` | “回 Jack of Hearts 交货” | 0★ 到达 `LM_JOH` 入口 3×3 | — |
| 5 | `Success` | “Dre'Quan：你们俩还活着就好。” | — | 结算 $4,000；`set_busted_enabled true` 恢复 |

- 失败：Wasted / step 3 超过 180 s 仍有星（“被 Méndez 堵死了”）。**无 Busted 失败**。
- 安全阀：出门时玩家 HP < 50 → 自动给 `armor 50`（避免出门即死）。

**QA**
- [ ] 出门同一帧：4 辆警车 + 4 名徒步到位，星级 3 且 20 s 内不闪“搜索中”。
- [ ] 被警察贴身 > 2 s 不触发 Busted；只有射击伤害。
- [ ] 快喷·西拒绝并显示专属文本；快喷·东正常清星。
- [ ] Lucia 入队后跟随上车，任务结束后离队。

---

## 7. M6 · 三座基站 `gta6_m6`（原型 #61 Hidden Charges）

| 项 | 内容 |
|---|---|
| 里程碑 / 前置 | G3 / `gta6_m8` |
| 主控 / 搭档 | Lucia 驾驶并安放 / Jason `Gunner` |
| 发布 | 规划室（劫案准备）。`TRIG_RAUL` (13, 15) |
| 载具 | Karim 的 `van`：`CAR_RAUL_VAN` (17, 16) |
| 关键坐标 | `CELL_W`（x 11–12, y 39–40，入口 (11, 41)）、`CELL_S`（x 42–43, y 66–67，入口 (41, 66)）、`CELL_E`（x 75–76, y 28–29，入口 (74, 28)）；收尾 `ZN_RAUL_YARD`（x 11–19, y 15–17） |
| 路线 | 规划室 → 西 35 → 南 59 → 东 71 → 回规划室 69 tiles（顺序自由）；东基站在沙滩，`van` 沙地极速 112 px/s，从木栈道下滩坡道 `ZN_RAMP_E1`（x 72–73, y 27–30）下滩 |
| 限时 | 安放阶段 180 s（坐进 van 起） |
| 新系统 | 任务间变量 `heist_towers`（P0，小） |

| 步骤 | 状态 | 提示条 | 完成条件 | on_complete |
|---|---|---|---|---|
| 1 | `Active` | “Karim：三座基站，炸药装好劫案时就能拖住警察” | 坐进 `CAR_RAUL_VAN` | `start_timer 180` |
| 2 | `Active` | “安放炸药（0/3）” | 每座：步行到交互点 `interact_hold 3.0`；全部 3 座或计时归零 | 每座 `add_var heist_towers +1`；Karim 无线电报数 |
| 3 | `Active` | “把 van 开回规划室” | `van` 进入 `ZN_RAUL_YARD`、0★ | 若 `heist_towers == 0` → `Failed` |
| 4 | `Success` | “Raul：n 座。够用了。”（n = `heist_towers`） | — | 结算 $1,000×n（满 3 座 +$500）；写 `MissionVars.heist_towers` |

- 安放时被警察看到：+40 热度并保底 1★（“有人看见你在铁塔上装东西”）。
- 计时归零：停止计数，直接进入 step 3（**部分完成也算成功**，原作“每少一个，警察响应越短”）。
- 失败：Wasted / Busted / van 被毁 / `heist_towers == 0`。
- 重玩：成功后可重玩以刷新 `heist_towers`（取最大值）。

**QA**
- [ ] 3 座基站任意顺序可安放；同一座不能重复计数。
- [ ] `heist_towers` 在 M6 结束时写入并在 M10 开场提示条显示“基站：n/3 → 警察延迟 n×60 s”。
- [ ] 东基站：`van` 能从坡道开下沙滩到交互点，沙地降速生效。
- [ ] 180 s 内理想全收集（实测路线 234 tiles）≈ 50–70 s，首次满 3 座率 ≥ 70%。

---

## 8. M10 · 卡特尔银行大劫案 `gta6_m10`（原型 #62 The Cartel Heist，Demo 终章）

| 项 | 内容 |
|---|---|
| 里程碑 / 前置 | G3 / `gta6_m6`，且 `heist_towers ≥ 1` |
| 角色 | Jason、Lucia、Raul、Nicole、Felipe（司机） |
| 发布 | `TRIG_RAUL` (13, 15)；出发车 `CAR_RAUL_VAN` (17, 16) |
| 关键坐标 | 银行 `LM_BANK`（x 28–35, y 38–43，入口 (31, 44)）、前庭 `ZN_BANK_PLAZA`（x 27–35, y 44–45）、正门 `BANK_DOOR` (31, 44)、车库出入口 `ZN_BANK_GARAGE`（x 36–37, y 38–45）、逃跑车 `CAR_BANK_ESCAPE` (37, 41)、巴士 `CAR_BANK_BUS` (32, 45)、终点 `LM_YHOTEL`（x 61–65, y 38–43，入口 (66, 40)） |
| 逃亡动线 | 银行 → 东滨路 → 南堤道 `CW_2`（x 43–55, y 46–51）→ 岛 → Y Hotel（42 tiles）；路障点 `RB_CW2_W` (43, 48)、`RB_CW2_E` (55, 48)、`RB_CW1_W` (43, 21)、`RB_CW1_E` (55, 21) |
| 新系统 | 分支结局、QTE、`cash_grab`、室内 UI 浮层、`bus` / `swat_van` 车型 |

**警察延迟（读 `heist_towers`）**：进入银行正门起倒计时 `T_police = 60 × heist_towers` 秒（1 座 60 s / 2 座 120 s / 3 座 180 s，调研建议值 0/60/120/180；因前置要求 ≥1 座，实际为 60/120/180）。倒计时在室内浮层顶部显示；归零 = “SWAT 突入”。

**室内阶段（UI 浮层，480×270 全屏，不切 Level）**

| 子阶段 | 原作内容 | Demo 交互 | 估时 |
|---|---|---|---|
| a. 控制大厅 | 打晕保安、控制大厅人质 | 按住 `interact` 2.0 s（喝止人质计数 6→0） | 3 s |
| b1. 钻孔 | Lucia 带经理下金库关安保后钻孔 | 节奏 QTE：指针扫过 3 个窗口时按 `interact`（每窗口 0.25 s） | 6 s |
| b2. 线缆摄像头 | 线缆摄像头看锁芯 | 方向键 4 步序列（Nicole 提示条给出），输错重来 | 6 s |
| b3. 稳住门 | 稳住金库门 | 按住 `interact` 让指针停在中区 3.0 s | 5 s |
| c. 抢现金 | 抢 10 捆现金 | 每按一次 `interact` 装 1 捆（每捆 1.5 s 动画，期间不能再按）；随时按 `handbrake`（空格）撤离 | 15 s |

每个 QTE 失败 +5 s 罚时并重试；理想室内总耗时 ≈ 35–40 s → **1 座基站勉强、2 座稳妥、3 座宽裕**。

**分支**

| 结局 | 条件 | 流程 | 奖励 |
|---|---|---|---|
| **完美撤离** | 拿满 10 捆 且 `T_police > 0` 时撤离 | 从车库出：玩家坐进逃跑车 `CAR_BANK_ESCAPE`，Felipe 坐副驾指路（Demo 改：原作 Felipe 开车，Demo 不做 AI 司机主线化）；`set_min_wanted 1` → 0★ 到 Y Hotel 入口 | **$150,000** |
| **紧急撤离** | 任一不满足（倒计时归零时自动触发，或未满 10 捆就撤） | 浮层“SWAT 突入！”→ 回到街面；Felipe 开着逃跑车独自跑了（原作：Felipe 临阵脱逃）；`set_min_wanted 3`；`activate_roadblocks` 4 个堤道点；生成 `swat_van`×1（3★ 专属，替代原作警用直升机）；全员上巴士 `CAR_BANK_BUS`；0★ 到 Y Hotel 入口 | **$100,000** |

| 步骤 | 状态 | 提示条 | 完成条件 | on_complete |
|---|---|---|---|---|
| 1 | `Active` | “Karim：基站已起爆——n 座，警察会慢 n 分钟” | 坐进 `CAR_RAUL_VAN` | `story_card heist_go`；显示 `heist_towers` |
| 2 | `Active` | “把车停到 Sinfrontera 银行门口” | `van` 进入 `ZN_BANK_PLAZA`、车速 < 20、0★ | — |
| 3 | `Active` | “进银行” | 步行到 `BANK_DOOR` (31, 44) 按 `interact` | 淡出 → 室内浮层；`start_timer T_police` |
| 4 | `Active` | 浮层内 | a → b1 → b2 → b3 → c | `branch`：完美 → 5A；紧急 → 5B |
| 5A | `Active` | “上逃跑车，去 Y Hotel 找 Valentina” | 坐进逃跑车，0★ 到 Y Hotel 入口 3×3、车速 < 20 | — |
| 5B | `Active` | “Felipe 跑了！抢巴士冲出去！” | 坐进巴士，0★ 到 Y Hotel 入口 3×3、车速 < 20 | 快喷·东允许巴士进入 |
| 6 | `Success` | 完美：“Raul：完美。” / 紧急：“Raul：钱还在，人也在——走。” | — | 写 `MissionVars.heist_outcome = perfect/emergency`；`story_card ch4_ocean_beach`（引出 #63 Ocean Beach：入住 Valentina 安排的 Y Hotel） |

**新车型**（多数由 `van` 换皮，调研 03 §5）
| ID | 尺寸（长×宽 px） | 层数 | 极速 | HP | 说明 |
|---|---|---|---|---|---|
| `bus` | 48×20 | 16 | 150 px/s | 2400 | 转向 110°/s，抓地 8.5；能挤开 `compact` |
| `swat_van` | 36×18 | 14 | 200 px/s | 2200 | `van` 换色（黑 + `slate`），2 名 SWAT 下车用 `smg` |

- 失败：Wasted / Busted / 逃跑车或巴士被毁 / 弃车 15 s / 步骤 2 带星到达银行（“你把条子带来了，Raul 取消行动”）。
- MVP 封顶 3★ 不变；`game/scripts/core/wanted_manager.gd` 已支持 0–5★，**G4 可选**把紧急撤离改为 4★（SWAT 正式化）。

**QA**
- [ ] `heist_towers` = 1/2/3 时倒计时分别为 60/120/180 s；= 0 时任务不可接（触发圈提示“先装好基站”）。
- [ ] 3 座基站、QTE 不失误、拿满 10 捆可稳定完美撤离；1 座基站需 QTE 零失误才可能完美。
- [ ] 紧急撤离：逃跑车自行开走消失；巴士可被驾驶过堤道路障（撞开 `cruiser` 横停车）；SWAT 车出现且只在 3★。
- [ ] 两种结局奖励分别为 $150,000 / $100,000，HUD 8 位金钱正确滚动。
- [ ] 浮层期间街面暂停 AI（玩家不会在浮层里被街面警察击中）。

---

## 9. 其余优先地面任务摘要（P2 排期索引）

> 覆盖调研 03 §3 其余规格任务（M2、M9、M11–M14）与 §4 浓缩任务链中的其余地面任务。坐标为 vice_city_mini 时引用 01 文档；其他 Level 待方案 B（调研 01 §4.2）。

| ID | 原任务（#） | 推荐里程碑 | 地图 / 区域 | 核心机制 | 依赖新系统 | 排期 |
|---|---|---|---|---|---|---|
| `gta6_m2` | M2 · #30 Breakfast Run | G4（或 G2 提前） | `port_gellhorn` Level；提前做则借 vice_city_mini 任意 3 个 `shop_a` 模块放 `RobberyTarget(store)` | 按住开火 3 s 威胁柜员 ×3，1★→2★，总计时 | `RobberyTarget`（M3 已做） | P2 |
| `gta6_m9` | M9 · #78 Power Play | G4 | 二号干道 `RD_A2`（x 4–43, y 46–51） | 放 3 个锥桶拦运钞车 → 守点 30 s → 夺车 3★ | 可放置道具、`armored` | P2 |
| `gta6_m11` | M11 · #22 Discharge Time | G4 | 医院 `LM_HOSPITAL`（x 61–64, y 25–27，入口 (60, 26)） | 外部守点 → 背 Jason（减速）→ 救护车 2★ | `ambulance`（`van` 换皮）、背人移动 | P2 |
| `gta6_m12` | M12 · #79 Child's Play | G4 | 码头作业区 `ZN_PORT_APRON`（x 4–43, y 66–70）换皮为水泥厂 | 步行交火 → 目标跟随 → 逼停目标车 | 逼停判定 | P2 |
| `gta6_m13` | M13 · #93 Protective Custody | G4 | 警局 `LM_POLICE`（x 27–31, y 25–28，入口 (29, 29)）外部 + 门前停车场 `ZN_POLICE_LOT`（x 27–31, y 29–31） | 无武器出生 → 军械库拾取 → 波次守点 → 冲出 | 波次刷怪、关闭 Busted（M8 已做） | P2 |
| `gta6_m14` | M14 · #84 Fully Catered | G4 | VCIA 货运区（需新 Level）→ Rockridge `ZN_VENTURE_LOT`（x 10–20, y 57–59） | 潜行接近（被看到 1★）→ 偷餐车 → 交车 | `catering`（`van` 换皮） | P2 |
| `gta6_prologue` | #1 Prologue | G4 | 任一 Fleeca（推荐 `LM_FLEECA_2`（x 11–14, y 52–54，入口 (12, 51)）） | 威胁柜员抢钱 → 甩警（教学） | `RobberyTarget` | P2 |
| `gta6_donnie` | #13 Clean Up After Donnie | G4 | `keys_lento` Level | 从 Kingfishers 手里夺货 → 送拖车 | 帮派阵营（M4 已做） | P2 |
| `gta6_tourist_trap` | #20 Tourist Trap（地面版） | G4 | `keys_lento` Level | 取包 → 枪战逃脱；船段改驾车 | — | P2 |
| `gta6_moses` | #27 Moses | G4 | `port_gellhorn` Level | 扫描 / 撬锁偷低调车（偷车教学） | 偷车扫描 UI | P2 |
| `gta6_afternoon` | #32 Afternoon Delight | G4 | `port_gellhorn` Level | 抢保险箱 → 甩摩托帮 Feral Crafters | 帮派追车（摩托为 P1 → 先用 `compact`） | P2 |
| `gta6_vcia` | #85 VCIA Takedown（地面版） | G4 | VCIA（新 Level） | 餐车潜入 → 天台限时潜行 → 停机坪枪战 → 开卡车追滑行飞机/货车；迫降用过场文字 | 逼停、波次 | P2 |
| `gta6_end_road` | #94 The End of the Road（地面版） | G4 | Tequesta Retreat（新区块） | 强攻顶层公寓 → 救 Lucia → 驾车撤离；直升机换屋顶狙击手/装甲车 | 波次、`armored` | P2 |


---

## 10. 飞行任务核对表（严格对照调研 03 §2）

> 原则（调研 03 §2）：飞行为核心的任务**整条跳过（⛔）**；飞行只是片段的任务**剔除该片段**、保留地面部分（🟡）。Demo 无飞行模式、无直升机/飞机 AI 与渲染层。核对结果：**整条跳过 5 条、剔除飞行片段 7 条，编号与名称与调研 §2.1 / §2.2 完全一致**（`check_gta6_design.py` 自动比对）。

### 10.1 整条跳过（⛔ ×5）

| # | 任务 | 章节 | 飞行内容（调研） | Demo 处理 | 主线衔接（无断层） |
|---|---|---|---|---|---|
| 14 | Down to Earth | 第 1 章 | 驾驶 Brian 的水上飞机飞往 Bobcat Bay、空投点降落、空中/水面交战 | 跳过；无可提炼地面段 | 剧情卡 `card_14`：“Lucia 首次参与走私，假释官上门”（调研原文要点） |
| 15 | Clear Skies | 第 1 章 | 滑行起飞、拦截并护航 Pilot Pete 的飞机、飞往下一跑道 | 跳过飞行；P2 可提炼地面段：机场地面交易遭 Final Chapter 摩托帮伏击 → 救 Donnie → 抢车追上 | 剧情卡 `card_15`；若做提炼版则作为 `keys_lento` Level 的 G4 支线 |
| 81 | Close Surveillance | 第 4 章 | 操控间谍无人机飞往 The Calique 屋顶、空中跟踪 | 跳过无人机；P2 可提炼：驾车跟踪健美团伙 → 潜入公寓安放摄像头 → 撤离 | 剧情卡 `card_81`（交代“装好了摄像头”），保证后续 #82–#85 劫案线信息完整 |
| 88 | Bird in the Hand | 第 5 章 | 驾直升机侦察海警基地、飞往大桥、跳伞降落到船上、抢军用直升机、火箭筒击落战机 | 跳过；P2 可提炼：下水道潜入军事基地 → 打开机库门 → 防守，收尾改“抢装甲车” | 剧情卡 `card_88` |
| 92 | Operation Savage Glory | 第 5 章 | Jason 在直升机上狙击货轮与海警基地、Lucia 潜水装炸药、吊网空中防守 | 跳过；P2 可提炼：潜入海警办公楼 → 打开卷帘门 → 防守货物被拖出 | 剧情卡 `card_92`，衔接 #93 Protective Custody（M13） |

### 10.2 剔除飞行片段、保留地面主体（🟡 ×7）

| # | 任务 | 章节 | 裁切点（被剔除的飞行片段） | 地面替代 / 衔接方式 | Demo 归属 |
|---|---|---|---|---|---|
| 2 | Gone Fishing | 第 1 章 | 结尾驾驶水上飞机穿越风暴飞回船坞（另含驾船收包） | 营地救人后**抢一辆皮卡沿沼泽土路逃回**；船段同时剔除 | G4 `keys_lento` |
| 17 | Swamped | 第 1 章 | 乘直升机营救 Lori | 改为**驾车冲进养猪场接 Lori** | G4 `keys_lento` |
| 56 | Company Property | 第 3 章 | 结尾“Land the plane”（降落飞机） | 以**护送武器货车抵达规划室**为结束：终点 `ZN_RAUL_YARD`（x 11–19, y 15–17） | G4（vice_city_mini 可直接做） |
| 67 | Party Hard | 第 4 章 | 登上直升机并降落到直升机坪 | 改为**护送 Navarro 一家冲到地下车库上车撤离** | G4 |
| 76 | Adventures in Babysitting | 第 4 章 | 把 Andrés 送上直升机（玩家不驾驶） | 直升机仅作背景道具；或改为**防守到防弹车抵达** | G4 |
| 85 | VCIA Takedown | 第 4 章 | Lucia 在客机机舱内战斗、拉杆稳定飞机迫降海湾 | 保留：餐车潜入 → 天台限时潜行 → 停机坪枪战 → **开卡车追滑行的飞机 / 追逃跑货车**；结尾以过场文字交代迫降 | G4 `gta6_vcia` |
| 91 | Doggie Bag | 第 5 章 | 抱着 Rocco 登直升机撤离 | 改为**抱狗冲下舷梯 → 码头上车撤离**（码头可用 `ZN_PORT_APRON`（x 4–43, y 66–70）） | G4 |

### 10.3 补充：地面任务里的“敌方直升机”（调研 §2.3，不计入上面 12 条）

| # | 任务 | 原内容 | Demo 替换 |
|---|---|---|---|
| 62 | The Cartel Heist（M10） | 巴士防守时“击退警用直升机” | 3★ 警车 + 装甲 SWAT 车（本页 §8 `swat_van`） |
| 94 | The End of the Road | 分散直升机注意、躲避直升机 | 屋顶狙击手 / 装甲车（§9 `gta6_end_road`） |

### 10.4 主线无断层：剧情卡（`story_card`）插入点

核心链只覆盖第 3 章 7 个任务（#38、#45、#48、#51、#60、#61、#62），中间未做的原作任务用 3~5 行文本剧情卡承接（全部为调研 03 §1 原文要点的转述，不加新剧情）：

| 插入位置 | 剧情卡 | 承接的原作任务 |
|---|---|---|
| M5 之前 | `card_ch3_open` | #36 Welcome to Vice City（见 Dre'Quan 与 Boobie，入住 Boobie 的公寓）、#37 Dealer's Choice |
| M5 → M4 | `card_38_44` | #39 Dubious Provenance（打听雕像来历）、#40–#43 |
| M4 → M7 | `card_46_47` | #46 Top Billing、#47 Boobie Time（结识 Yasmani） |
| M3 → M8 | `card_52_59` | #52 Clonin' Keys、#53 Sinfrontera National Bank（踩点）、**#54 Security Expert（劫走 Nicole，入伙——M10 需要）**、#55–#59（含 #56 Company Property 的地面版可选） |
| M10 之后 | `card_ch4_ocean_beach` | #63 Ocean Beach（入住 Valentina 安排的 Y Hotel 套房） |
