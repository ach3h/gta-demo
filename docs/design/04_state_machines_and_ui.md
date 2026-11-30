# 04 · 核心状态机与 UI 信息架构

> v0.1 MVP · 状态名即代码枚举名（README §3.4），**区分大小写，禁止改名** · UI 坐标基于 480×270 逻辑分辨率，原点左上

---

## 1. 玩家状态机 `PlayerState`

### 1.1 状态图

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Move: 有移动输入
    Move --> Idle: 无移动输入
    Idle --> Attack: 攻击键 且 武器就绪
    Move --> Attack: 攻击键 且 武器就绪
    Attack --> Idle: 松开且冷却结束(无移动)
    Attack --> Move: 松开且冷却结束(有移动)
    Idle --> EnterVehicle: F/Y 且 24px 内有车 且 车速≤40
    Move --> EnterVehicle: F/Y 且 24px 内有车 且 车速≤40
    EnterVehicle --> Driving: 上车序列完成
    EnterVehicle --> Idle: 被打断
    Driving --> ExitVehicle: F/Y 且 车速≤30 且 有下车位
    ExitVehicle --> Idle: 下车动画 0.4s 结束
    Idle --> Wasted: HP≤0
    Move --> Wasted: HP≤0
    Attack --> Wasted: HP≤0
    EnterVehicle --> Wasted: HP≤0
    Driving --> Wasted: HP≤0 或 所在车辆 Exploded
    ExitVehicle --> Wasted: HP≤0
    Idle --> Busted: 抓捕进度满
    Move --> Busted: 抓捕进度满
    EnterVehicle --> Busted: 抓捕进度满
    Driving --> Busted: 抓捕进度满
    Wasted --> Idle: 结算序列 5.0s 后在诊所复活
    Busted --> Idle: 结算序列 5.0s 后在警局复活
```

> 注：步行抓捕条件要求"玩家不处于 `Attack`"（03 §3.4），因此 `Attack` 不直接转入 `Busted`；玩家停止攻击回到 `Idle`/`Move` 后才会累计抓捕进度。每帧先判定 `Wasted`/`Busted`，再处理输入。

### 1.2 状态转换表

| 当前状态 | 事件 / 条件 | 下一状态 | 进入动作 |
|----------|------------|----------|----------|
| `Idle` | 移动输入 ≠ 0 | `Move` | 播放 walk / run 动画 |
| `Move` | 移动输入 = 0 | `Idle` | 播放 idle |
| `Idle`/`Move` | 攻击键 且 当前武器冷却完成 且 有弹药（`fist` 无限） | `Attack` | 开火/出拳；`fist` 锁定移动 0.2 s，枪械可边走边打（移速 ×0.7） |
| `Attack` | 松开攻击键 且 冷却结束 | `Idle`/`Move` | — |
| `Idle`/`Move` | `F`/`Y` 且 最近车门点 ≤ 24 px 且 车速 ≤ 40 px/s | `EnterVehicle` | 锁定目标车，自动走向车门 |
| `EnterVehicle` | 序列完成（≤ 1.8 s） | `Driving` | 隐藏角色、挂到车内、相机切驾驶参数、HUD 弹出车名 |
| `EnterVehicle` | 累计受伤 ≥ 10 / 车速 > 40 / 车 `Exploded` / 再次按键取消 | `Idle` | — |
| `Driving` | `F`/`Y`：车速 ≤ 30 立即；> 30 先自动刹车（≤ 1.0 s） | `ExitVehicle` | 计算下车点（驾驶门→副驾门→取消） |
| `ExitVehicle` | 动画 0.4 s 结束 | `Idle` | 显示角色，车辆 → `Parked` |
| 任意非终态 | HP ≤ 0 / 所在车辆 `Exploded` | `Wasted` | Wasted 结算序列（§5.6） |
| `Idle`/`Move`/`EnterVehicle`/`Driving` | 抓捕进度 ≥ 阈值（步行 1.0 s / 驾驶 1.5 s） | `Busted` | Busted 结算序列 |
| `Wasted` | 序列结束 5.0 s | `Idle` | 在 `RespawnPoint(Hospital)` 复活，执行惩罚 |
| `Busted` | 序列结束 5.0 s | `Idle` | 在 `RespawnPoint(PoliceStation)` 复活，执行惩罚 |

- 换弹、换武器、冲刺不是独立状态，是 `Idle`/`Move` 的参数（换弹期间不能进入 `Attack`）。
- `Wasted`/`Busted` 期间忽略所有输入（暂停除外）。

---

## 2. 载具状态机 `VehicleState`（两个正交区域）

载具同时处于 **占用区** 的一个状态与 **损毁区** 的一个状态。`Intact` 为损毁区的默认状态（完好/刮擦两个视觉阶段都属于 `Intact`）。

```mermaid
stateDiagram-v2
    state "VehicleState" as VS {
        state "占用区 Occupancy" as Occupancy {
            [*] --> Parked
            Parked --> DrivenByPlayer: 玩家上车完成
            Parked --> DrivenByNPC: NPC/警察上车 或 交通生成
            DrivenByNPC --> DrivenByPlayer: 抢车完成
            DrivenByNPC --> Parked: 司机弃车/被杀/着火逃离
            DrivenByPlayer --> Parked: 玩家下车/Wasted/Busted
        }
        --
        state "损毁区 Damage" as Damage {
            [*] --> Intact
            Intact --> DamagedSmoke: HP≤50%
            DamagedSmoke --> Burning: HP≤10%
            Intact --> Burning: 单次伤害致 HP≤10%
            Burning --> Exploded: 倒计时 burn_time 结束
            DamagedSmoke --> Intact: 快喷车坊修复
            Burning --> Intact: 快喷车坊修复
            Exploded --> [*]
        }
    }
```

| 区域 | 当前 | 事件 / 条件 | 下一状态 | 动作 |
|------|------|------------|----------|------|
| 占用 | `Parked` | 玩家 `EnterVehicle` 完成 | `DrivenByPlayer` | 输入接管；警车则热度 +30 |
| 占用 | `Parked` | 交通生成 / 警察上车 | `DrivenByNPC` | 挂 AI 控制器 |
| 占用 | `DrivenByNPC` | 抢车完成 | `DrivenByPlayer` | NPC 司机按 02 §4.3 反应 |
| 占用 | `DrivenByNPC` | 司机死亡 / 逃离 / 车进入 `Burning`（司机弃车） | `Parked` | 无输入，滑行停下 |
| 占用 | `DrivenByPlayer` | 玩家下车 / Wasted / Busted | `Parked` | — |
| 占用 | 任意 | 损毁区进入 `Exploded` | `Parked`（锁定为残骸，不可再上车） | 车内角色受爆炸伤害（玩家直接 Wasted） |
| 损毁 | `Intact` | HP ≤ 50% | `DamagedSmoke` | 白烟；≤ 25% 切黑烟并 ×0.85 性能 |
| 损毁 | `DamagedSmoke` / `Intact` | HP ≤ 10% | `Burning` | 着火，开始 `burn_time` 倒计时（爆炸伤害导致的 HP ≤ 0 → 倒计时改为 1.0 s，形成连锁） |
| 损毁 | `Burning` | 倒计时结束 | `Exploded` | 爆炸（02 §5.4），残骸 30 s 后离屏移除 |
| 损毁 | `DamagedSmoke` / `Burning` | 快喷车坊 | `Intact` | HP 满 |

---

## 3. 通缉状态机 `WantedState`

```mermaid
stateDiagram-v2
    [*] --> Clear
    Clear --> ActiveChase: 热度≥20 (≥1★)
    ActiveChase --> SearchingCooldown: 连续 1.0s 无警察看到玩家
    SearchingCooldown --> ActiveChase: 被看到 或 新犯罪
    SearchingCooldown --> Escaped: 冷却计时结束(1★6s/2★10s/3★15s)
    ActiveChase --> Escaped: 快喷车坊
    SearchingCooldown --> Escaped: 快喷车坊
    Escaped --> Clear: 1.0s 提示结束
    ActiveChase --> Clear: Wasted/Busted
    SearchingCooldown --> Clear: Wasted/Busted
```

| 当前 | 事件 / 条件 | 下一状态 | 动作 |
|------|------------|----------|------|
| `Clear` | 热度 ≥ 20 | `ActiveChase` | 星级 HUD 亮起并闪 1.5 s；开始刷警力；警笛 |
| `ActiveChase` | 热度跨阈值 | `ActiveChase`（星级变化） | 新星闪烁；警力上限切换 |
| `ActiveChase` | 连续 1.0 s 无任何警察 LOS | `SearchingCooldown` | 计时 = 6 / 10 / 15 s（按当前星）；停止补员；警察前往最后已知位置 |
| `SearchingCooldown` | 任一警察 LOS / 新犯罪 | `ActiveChase` | 计时重置；恢复补员 |
| `SearchingCooldown` | 计时结束 | `Escaped` | 热度 = 0 |
| `ActiveChase`/`SearchingCooldown` | 快喷车坊成功 | `Escaped` | 热度 = 0 |
| `Escaped` | 1.0 s 后 | `Clear` | 提示"已甩掉条子"；警察停止追击，自然离场 |
| `ActiveChase`/`SearchingCooldown` | 玩家 Wasted / Busted | `Clear` | 热度 = 0，清场所有追击单位 |

> 任务脚本 `set_min_wanted` 可在 `Clear` 时直接把热度设为目标阈值并进入 `ActiveChase`。

---

## 4. 任务状态机 `MissionState`

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Active: 进入触发圈 且 满足触发条件
    Active --> ObjectiveComplete: 当前步骤完成
    ObjectiveComplete --> Active: 1.5s 后进入下一步
    ObjectiveComplete --> Success: 已是最后一步
    Active --> Failed: 任一失败条件
    ObjectiveComplete --> Failed: 横幅期间 Wasted/Busted
    Success --> Idle: 结算 3s + 重玩冷却
    Failed --> Idle: 失败提示 3s + 重试冷却
```

| 当前 | 事件 / 条件 | 下一状态 | 动作 |
|------|------------|----------|------|
| `Idle` | 进入 `MissionTrigger` 且 条件满足（如通缉 `Clear`、步行） | `Active` | 隐藏其他触发点；显示开场文本；step = 1 |
| `Active` | 步骤完成条件 | `ObjectiveComplete` | 横幅 1.5 s；执行 `on_complete` 动作（强制星级、启动计时等） |
| `ObjectiveComplete` | 还有下一步 | `Active` | step += 1，更新雷达目标与提示条 |
| `ObjectiveComplete` | 最后一步 | `Success` | 计算奖励、加钱、成功浮层 3 s |
| `Active`/`ObjectiveComplete` | 失败条件（Wasted / Busted / 超时 / 任务车被毁 / 弃车 15 s） | `Failed` | 失败浮层 3 s；清理任务实体 |
| `Success` / `Failed` | 浮层结束 | `Idle` | 进入冷却（成功 60 s / 失败 10 s；`rampage_01` 均为 30 s），冷却结束后触发点重新出现 |

- 同一时刻只允许 1 个任务处于非 `Idle`。
- 计时器暂停规则：暂停菜单打开时暂停；`ObjectiveComplete` 横幅期间**不**暂停。

---

## 5. 事件总线（建议 `EventBus` 自动加载单例）

| 信号 | 参数 | 主要订阅者 |
|------|------|-----------|
| `player_state_changed` | `old, new: PlayerState` | HUD、镜头、音频 |
| `player_hp_changed` | `hp, armor` | HUD |
| `money_changed` | `amount, delta` | HUD（delta 飘字） |
| `weapon_changed` | `weapon_id, mag, reserve` | HUD |
| `heat_changed` | `heat, stars` | HUD、警力管理器 |
| `wanted_state_changed` | `old, new: WantedState, stars` | HUD、警力管理器、音频（警笛） |
| `vehicle_state_changed` | `vehicle, region, old, new` | 特效、HUD（车名） |
| `mission_state_changed` | `mission_id, old, new: MissionState, step` | HUD、雷达、任务管理器 |
| `mission_timer_tick` | `seconds_left` | HUD |
| `bust_progress_changed` | `ratio 0..1` | HUD（抓捕圈） |
| `notify` | `text_key, duration` | HUD 通知 |

---

## 6. UI 信息架构与 HUD

### 6.1 信息层级

| 层级 | 元素 | 显示规则 |
|------|------|----------|
| 常驻 | 生命条、金钱、当前武器 + 弹药、雷达 | 始终显示（`Wasted`/`Busted` 序列中淡出） |
| 条件显示 | 护甲条 | 护甲 > 0 |
| 条件显示 | 警星 | 星级 > 0（或 `Escaped` 淡出过程中） |
| 条件显示 | 任务计时器 | 有计时任务时 |
| 条件显示 | 任务提示条 | 新目标出现后显示 6 s 后淡出；`Tab` / 手柄 `View` 键重新显示 |
| 条件显示 | 车名弹窗 | 上车后 2 s |
| 条件显示 | 通知（飘字） | 1.5 s |
| 条件显示 | 抓捕进度圈、弃车倒计时 | 触发时 |
| 模态浮层 | Wasted / Busted 结算、任务成功/失败、暂停菜单 | 覆盖 HUD |

### 6.2 HUD 线框图（480×270，1 字符 ≈ 6×10 px，坐标以 §6.3 表格为准）

```text
x:0                                                                             480
 ┌──────────────────────────────────────────────────────────────────────────────┐
 │ ♥[██████████░░]              ┌──────┐                         $00001250      │ y≈8
 │ ◆[███████░░░░░]              │ 01:45│                          ★ ★ ☆         │ y≈22
 │                              └──────┘                         ┌────────┐     │ y≈38
 │                                                               │ ═╦═ SMG│     │
 │                         ┌──────────────────┐                  │  24|90 │     │
 │                         │  已甩掉条子  +$500│                  └────────┘     │ y≈64
 │                         └──────────────────┘                                 │
 │                                                                              │
 │                                  ( ◎ )                                       │  ← 玩家（抓捕圈）
 │                                                                              │
 │                                                                              │
 │                                                                              │
 │                                                                              │
 │                                                                              │
 │ ┌──────────┐                                                                 │ y≈190
 │ │ ·  ▪ ▪  ·│                                                                 │
 │ │ ── ▲ ──  │                                                  ┌──────────┐   │
 │ │ ● M   ●  │                                                  │出租车 Taxi│   │ y≈226
 │ │  ·  ▸    │ ┌───────────────────────────────────────────────────────────┐   │
 │ └──────────┘ │  把货车开到北岸废车场（先甩掉警察）                         │   │ y≈244
 │              └───────────────────────────────────────────────────────────┘   │
 └──────────────────────────────────────────────────────────────────────────────┘ 270
   雷达：▲玩家  M任务  ▸目标方向箭头  ●红蓝交替警车/警察  ▪建筑块
```

### 6.3 元素规格表

| 元素 | 位置 (x, y) | 尺寸 (w×h) | 内容 / 样式 | 动态规则 |
|------|------------|-----------|-------------|----------|
| 生命图标 | (8, 8) | 12×12 | `ui_icon_heart` | HP ≤ 25 时 2 Hz 闪烁 |
| 生命条 | (22, 11) | 64×6 | 红 `#FF3040`，1 px 黑框，背景 `#141018` | 掉血时白色残影 0.3 s 回落 |
| 护甲图标 | (8, 22) | 12×12 | `ui_icon_armor` | 护甲 = 0 隐藏整行 |
| 护甲条 | (22, 25) | 64×6 | 蓝 `#3070FF` | — |
| 任务计时器 | (216, 6) | 48×16 | 12 px 字体 `MM:SS`，白字黑描边 | < 15 s 变红并 2 Hz 闪烁；无计时任务隐藏 |
| 金钱 | 右对齐 x = 472，y = 6 | ≈ 63×12 | `$` + 8 位补零，绿 `#6CE06C`，1 px 黑描边 | 变化时数字滚动 0.5 s；飘字 `+$X` / `−$X` |
| 警星 | 右对齐 x = 472，y = 22 | 3 × 12×12，间距 2（共 40×12） | `ui_icon_star_on`（金 `#F2C230`）/ `ui_icon_star_off`（暗描边） | 新得星 4 Hz 闪 1.5 s；`SearchingCooldown` 亮星 2 Hz 闪；`Escaped` 0.5 s 淡出；0★ 隐藏 |
| 武器框 | (424, 38) | 48×28 | 半透明黑底 60%；图标 `ui_icon_fist/pistol/smg`（32×16）于 (432, 40) | 切换时图标横向滑入 0.15 s |
| 弹药 | (424, 56) | 48×8 | 8 px 数字字体 `弹匣\|备弹`，如 `24\|90` | 弹匣 = 0 变红；换弹时显示 `RELOAD` 闪烁；`fist` 隐藏 |
| 雷达外框 | (8, 190) | 72×72 | `ui_radar_frame`（4 px 边框，GBA 方形） | — |
| 雷达内容 | (12, 194) | 64×64 | 北朝上；比例 1 雷达 px = 8 世界 px（覆盖 512×512 px）；底图由 `Collision` IntGrid 自动生成（每 tile 2×2 雷达 px） | 驾驶时比例不变 |
| 任务提示条 | (88, 244) | 384×20 | 黑底 70%，12 px 字体居中，单行 ≤ 30 个汉字 | 新目标显示 6 s 后淡出；`Tab`/`View` 重显 |
| 通知 | 中心 (240, 72) | ≤ 200×16 | 12 px 字体，白字黑描边 | 1.5 s，上浮 8 px 并淡出；多条依次排队 |
| 车名弹窗 | 右对齐 x = 472，y = 226 | ≤ 112×14 | `中文名 英文名` | 上车后 2 s 淡出 |
| 抓捕进度圈 | 玩家脚下 | 24×24 | `fx_arrest_ring`，按比例填充 | 进度 > 0 时显示 |
| 弃车倒计时 | 中心 (240, 120) | 24 px 字体（12 px 2× 缩放） | "回到货车 15" | 任务车被离开时 |

### 6.4 雷达图例

| 图标 | 尺寸 | 颜色 | 规则 |
|------|------|------|------|
| 玩家箭头 | 5×5 | 白 | 居中，指向角色/车头朝向 |
| 任务触发点 `M` | 5×5 | 黄 `#F2C230` | 任务 `Idle` 且未冷却时显示 |
| 任务目标 | 4×4 方块 | 黄 | 超出雷达范围时变为贴边箭头 5×5，指向目标方向；带星时交货目标变红 |
| 警车 | 3×3 | 红 `#FF3040` / 蓝 `#3070FF` 4 Hz 交替 | 每个单位相位错开 |
| 徒步警察 | 2×2 | 同上 | — |
| 快喷车坊 | 5×5 `S` | 霓虹粉 `#FF5FA2` | 常驻；示例任务提示时闪烁 3 s |
| 港湾诊所 | 5×5 `+` | 绿 | 常驻 |
| 警局 | 5×5 星 | 蓝 | 常驻 |
| 底图配色 | — | `ROAD` `#3B3D4A`、`SIDEWALK` `#8A8F9E`、`SOLID` `#141018`、`WATER` `#2A5C8A`、`LOT` `#9A9890`、`GRASS` `#4F7A3A`、`ALLEY` `#5A4E46`、`BARRIER_LOW` `#C0A040` | 与 IntGrid 编辑器颜色一致 |

### 6.5 字体

| 用途 | 字体 | 尺寸 |
|------|------|------|
| 中文/英文正文 | Fusion Pixel Font（OFL 开源，含 CJK） | 12 px |
| 大标题（WASTED / BUSTED / 任务完成） | 同上 2× 整数放大（P0）；P1 换美术字图 `ui_title_wasted.png` 等 | 24 px |
| 弹药数字 | 自制位图数字字体 `ui_font_digits_8.png` | 8 px |

### 6.6 Wasted / Busted 结算浮层（总时长 5.0 s）

```text
 ┌──────────────────────────────────────────────┐
 │            （画面去饱和 + 暗角）              │
 │                                              │
 │               W A S T E D                    │   ← Busted：B U S T E D（红蓝 4 Hz 交替）
 │                 完 蛋 了                      │   ← Busted：被 捕 了
 │                                              │
 │        ┌──────────────────────────────┐      │
 │        │  医疗费          −$100        │      │   ← Busted：保释金 −$200
 │        │  武器已没收                    │      │
 │        └──────────────────────────────┘      │
 └──────────────────────────────────────────────┘
```

| 时间点 | 事件 |
|--------|------|
| 0.0 s | `Engine.time_scale = 0.5`；去饱和着色器 0.5 s 渐入；镜头 0.5 s 拉近到 zoom 1.25；HUD 淡出；任务 → `Failed`；通缉 → `Clear` |
| 0.3 s | 大标题出现（缩放 1.5 → 1.0 弹入） |
| 2.5 s | 惩罚信息框出现 |
| 3.5 s | 黑屏淡出 0.5 s；`time_scale = 1.0` |
| 4.0 s | 在复活点生成玩家，执行惩罚，清场警力；淡入 1.0 s |
| 5.0 s | 恢复操作，`PlayerState → Idle` |

### 6.7 任务结果浮层

| 类型 | 内容 | 时长 | 是否锁操作 |
|------|------|------|-----------|
| 成功 | "任务完成 MISSION PASSED" + 金色 `+$1,435` | 3 s | 否 |
| 失败 | 红色 "任务失败：<原因>" | 3 s | 否 |

### 6.8 暂停菜单（`Esc` / `Start`）

| 项 | 说明 |
|----|------|
| 继续游戏 | — |
| 操作说明 | 步行/驾驶两张键位图（键盘、手柄切换） |
| 设置 | `drive_control_mode`、`auto_reverse`、`aim_assist`、`camera_dynamic_zoom`、`camera_shake`、`vibration`、主音量/音效/音乐（00 文档 §4.4） |
| 重新开始 Demo | 回到 `PlayerSpawn`，金钱 $500，所有状态重置 |
| 退出 | 二次确认 |

暂停时 `get_tree().paused = true`，任务计时暂停；菜单为 12 px 字体，选中项前显示 `▶`。
