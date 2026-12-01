# GTA 6 改编 · 策划文档索引（Vice City 浓缩版）

> 版本：**v0.1**（2026-11-30，`GTA-设定`）· 读者：`GTA-美术`、`GTA-开发`、QA
> 上游调研：[`docs/research/gta6/`](../../research/gta6/README.md)（01 地图、02 角色、03 地面任务）。**本目录只把调研“落成规格”，不新增调研之外的 GTA 6 人物、地标或任务事实**；所有为了 Demo 可玩性而做的取舍都标为【Demo】。
> 原 Harbor West MVP 文档（[`../README.md`](../README.md) 与 00–05）保持不变，本目录是**增量**：未写到的规则一律沿用原文档。

---

## 1. 一句话概览

在现有 Godot 4 Sprite-Stacking 引擎上，用**一张新的 80×80 关卡 `vice_city_mini`**（大陆 + 海湾 + Vice Beach 岛，两条堤道是唯一通道），把 GTA 6 的双主角 Jason / Lucia 与**第 3–4 章的地面劫案主线**（M5 → M4 → M7 → M3 → M8 → M6 → M10）做成可连续通关的任务链；先用 **M1 换皮到 Harbor West** 验证“GTA 6 味道”。飞行任务一律跳过或剔除飞行片段。

## 2. 与里程碑 G1–G4 的对齐

| 里程碑 | 地图 | 任务 | 新系统（详见 04 §3） | 美术（详见 04 §2） |
|---|---|---|---|---|
| **G1**（1 周） | Harbor West（不改地图） | **M1** `gta6_m1`（逐项套用《限时黑货递送》，加“必须喷漆”步骤） | `MissionManager` + JSON、`spray_vehicle` 步骤 | Jason（+ Cal 头像）、红 `muscle`、`neon_pink` 快喷图标 |
| **G2** | `vice_city_mini` 灰盒 → 可玩 | **M5 → M4 → M7(lite) → M3**（+ 可选 `gta6_m1_vc`） | IntGrid 9–11、木栈道碰撞层、堤道路障、帮派阵营、换车清星、抢劫读条 | 沙滩/木栈道/堤道/海湾瓦片；规划室、银行、Fleeca、Jack of Hearts、基站、棕榈 |
| **G3** | 同上 + 夜间霓虹 | **M7(完整) → M8 → M6 → M10** | AI 搭档 `Follow`/`Gunner`、包围生成、关闭 Busted、`MissionVars`（`heist_towers`）、室内 QTE 浮层、分支结局 | Y Hotel、Venture 公寓、Ocean Beach Art Deco、`bus`/`swat_van`、劫案浮层 |
| **G4**（可选） | + `keys_lento` / `port_gellhorn`（调研 01 §4.2 方案 B） | 03 §9 的 P2 任务（M2、M9、M11–M14、#1、#13、#20、#27、#32、#85、#94 地面版） | Level 切换、双主角自由切换、波次刷怪 | 新区块瓦片与建筑 |

> 与调研 README 推荐里程碑的唯一差异：调研把 **M2 Breakfast Run** 放在 G2。本设定按任务指令把 G2 锁定为 M5/M4/M7/M3，M2 移入 03 §9（G4，或在 G2 有余量时用 `shop_a` 模块提前做）。

## 3. 文档导航

| # | 文件 | 内容 | 主要读者 |
|---|---|---|---|
| — | `README.md` | 本页：概览、里程碑、原则、历史差异结论、校验方法 | 全员 |
| 1 | [`01_vice_city_map_spec.md`](01_vice_city_map_spec.md) | 空间拓扑、**80×80 ASCII**、图例 → IntGrid、港口复用 Harbor West、**地标/区域/关键点/道路坐标总表**、自动校验结论、LDtk 图层 / IntGrid 9–11 / 实体规格 | 关卡、开发、美术 |
| 2 | [`02_characters_and_factions.md`](02_characters_and_factions.md) | Jason / Lucia 设定与（相同的）手感数值、按里程碑的操控与切换规则、核心配角表（含坐标）、阵营与关系矩阵、角色像素资产清单 | 开发、美术 |
| 3 | [`03_ground_missions_spec.md`](03_ground_missions_spec.md) | 任务链/JSON 扩展/经济；**M1**（对位《限时黑货递送》）；**M5 → M4 → M7 → M3 → M8 → M6 → M10** 完整规格；P2 摘要；**飞行任务核对表（5 + 7）** | 开发、QA |
| 4 | [`04_art_and_dev_alignment.md`](04_art_and_dev_alignment.md) | **分辨率与 `#FF5FA2` 色板决议**；GTA 6 美术增量清单（G1–G4）；开发增量；G1–G4 验收 Checklist | 美术、开发、QA |
| 5 | [`05_optimization_roadmap.md`](05_optimization_roadmap.md) | **优化路线图（待用户拍板）**：基于代码实查审计的 43 项候选池评审定档（P0 18 / P1 18 / P2 7）、5 个拍板问题与数值定稿（音频/电台、夜景、触屏、平民受击、死亡与被捕惩罚、开枪热度、换弹、双主角被动）、P0 分批排期与 DoD | 用户、开发、美术、QA |
| 6 | [`06_original_ip_rename.md`](06_original_ip_rename.md) | **原创 IP 去敏改名（公开上线 / 广告版，用户已拍板）**：新标题《粉红警笛》PINK SIREN、城市米拉索湾 Mirasol Bay；城市/区域/22 处地标、双主角与全部配角、警局/银行/帮派/品牌/系统词映射表；9 个任务文件逐字段重写表；`story_cards.json` 完整替换文案；美术改图与开发改文件清单；**“只改显示名、不改内部 ID”原则**；敏感词清零验收 | 美术、开发、QA、用户 |

**辅助文件（`docs/design-notes/`）**

| 文件 | 用途 |
|---|---|
| [`gen_vice_city_map.py`](../../design-notes/gen_vice_city_map.py) | **唯一数据源**：路网、地标、区域、关键点、集装箱；生成 ASCII + JSON 并做拓扑校验（`--check` 只校验，`--routes` 打印任务路线长度） |
| [`vice_city_ascii.txt`](../../design-notes/vice_city_ascii.txt) | 生成的 80×80 地图（与 Harbor West `map_ascii.txt` 同格式） |
| [`vice_city_entities.json`](../../design-notes/vice_city_entities.json) | 生成的坐标数据（给转换器 / 校验脚本） |
| [`gta6_01_template.md`](../../design-notes/gta6_01_template.md) + [`render_gta6_01.py`](../../design-notes/render_gta6_01.py) | 01 文档模板与渲染器（坐标表、ASCII、校验结果都从 JSON 渲染，**不要手改 01 里的表格**） |
| [`check_gta6_design.py`](../../design-notes/check_gta6_design.py) | 01–04 文档坐标 ↔ JSON、任务坐标溯源、飞行表 ↔ 调研、任务顺序的自动检查 |
| [`ip_rename_scan.sh`](../../design-notes/ip_rename_scan.sh) | 06 §7.3：游戏内玩家可见 / 随包文本敏感词清零验收（退出码 0 = PASS；含 LDtk `\uXXXX` 解码检查） |
| [`check_ip_rename_doc.py`](../../design-notes/check_ip_rename_doc.py) | 06 自检：所有“新名”列与新剧情卡不含原敏感词、`story_cards` key / 占位符一致 |

**冲突裁决顺序**：坐标以 `gen_vice_city_map.py` 为准；数值以 03 为准（死亡/被捕惩罚、开枪热度、换弹档位以 05 §2 为准，拍板后回写原 MVP-03）；角色规则以 02 为准；分辨率、色板以 04 §1 为准；本目录未覆盖的，以原 Harbor West 文档为准。

## 4. 设计原则

1. **地面优先**：无飞行、无船、无潜水、无跳伞。飞行为核心的任务整条跳过，用剧情卡补叙事；飞行只是片段的任务剔除片段、保留地面主体（03 §10）。
2. **复用现有系统，只加不改**：
   - 状态机：玩家 / 载具 / 通缉 / 任务的状态名与转移沿用 `docs/design/04`（`MissionState` = `Idle/Active/ObjectiveComplete/Success/Failed`）。
   - 载具物理：沿用 `docs/design/02` 的 5 款车与手感数值；新车 `bus` / `swat_van` 只是新数值行。
   - 关卡管线：LDtk 1.5 + `ascii_to_ldtk.py` 的 ASCII → LDtk 流程；IntGrid 只**追加** 9–11（并给出旧版兼容值），实体只**追加**字段。
   - 任务 JSON：在 `delivery_01` 结构上追加步骤类型与动作，不改旧字段。
3. **规格可执行**：每个坐标都来自生成脚本，每条路线都有实测长度与预期耗时，每个任务都有失败条件与 QA 条目。
4. **忠于调研**：人物关系、任务流程、奖励金额只取调研原文；Demo 取舍（如 M4 发布人设为 Randy、医院放在岛上、M10 完美结局由玩家驾车）都标【Demo】。
5. **通缉 1~3★ 体系不变**：GTA 6 任务全部按 3★ 设计；帮派不加警星、不与警察交战。

## 5. 两处历史文档差异：结论摘要（详见 [04 §1](04_art_and_dev_alignment.md#1-两处历史文档差异实查与统一决议)）

| 差异 | 实查 | 结论 |
|---|---|---|
| **逻辑分辨率** | 设计文档与**实际工程 `game/project.godot`** 都是 **480×270**、`canvas_items`、`keep`、`integer`；只有 `assets/docs/ART_STYLE_GUIDE.md` §2 与 `assets/manifest.json` 写 240×160 / 320×180、`stretch=viewport`（调研 `03-art-audio-assets.md` 本身写的是“480×270（或 320×180）”） | **统一 480×270**，不改代码；美术规范与 manifest 改为 480×270；240×160 降级为“GBA 致敬取景框”（仅自检）；320×180 废弃；资产无需重画 |
| **霓虹粉 `#FF5FA2`** | 不在 `gta_gba_32.hex`（离最近的 `salmon` 距离 67，是所有历史色中最远的）；色板也缺饱和青/青绿/海湾蓝；另发现 01 §1.3、04 §6.3/§6.4 等处的 22 个历史色值**全部**不在色板内；05 A1 引用的 `harbor_32.gpl` 不存在 | **色板 v1.1 =「Harbor West 32 色（0–31 不动）+ Vice City 霓虹扩展槽 8 色（32–39）」**：`neon_pink #FF5FA2`、`neon_pink_d #A8326E`、`miami_cyan #2CE8F5`、`teal #2FB8A8`、`bay_blue #1F7FB0`、`bay_shallow #7FE0D8`、`deco_peach #FFC8A8`、`deco_lilac #C8A8E8`；扩展色只用于 Vice City 的霓虹/招牌/立面/水体/新 UI；**不替换现有槽位**（使用量最低的槽位恰好是 GTA 6 要用的 `forest`/`ice`/`ochre`） |

## 6. 校验（改任何坐标或任务后必跑）

```bash
cd /workspace/gta-demo
python3 docs/design-notes/gen_vice_city_map.py --check --routes   # 地图拓扑 7 项 + 路线长度
python3 docs/design-notes/render_gta6_01.py                       # 改了脚本数据才需要：重渲染 01
python3 docs/design-notes/check_gta6_design.py                    # 文档一致性（坐标、任务坐标溯源、飞行表、任务顺序）
```

2026-11-30 运行结果：全部通过——ASCII 80×80；地图 7 项 [OK]；01–04 中 202 处 `ID` 绑定坐标与 JSON 一致；03 Vice City 任务 105 处坐标可溯源；M1 的 8 处 Harbor West 坐标都落在可通行格；飞行表 5 + 7 条与调研 §2.1 / §2.2 编号、名称完全一致；任务顺序 M1 → M5 → M4 → M7 → M3 → M8 → M6 → M10。

## 7. 待办与交接

- `GTA-美术`：按 04 §1.1 / §1.2 修订 `ART_STYLE_GUIDE.md`、`manifest.json`、`generate_assets.py`，出 `gta_vice_40.hex`；按 04 §2 出 G1 / G2 资产。
- `GTA-开发`：按 04 §3.1 / §3.2 排期；G1 先做 E1、E2；`check_gta6_design.py` 接入 `game/tests/run_tests.sh`。
- `GTA-设定`（下一轮）：修订原 Harbor West 文档中的历史色值与 05 A1 / A6（04 §3.3）；对照游戏内地图校正调研 01 §2.3 的【推断】方位。
- 公开发布前：专有名词替换表已落为 [`06_original_ip_rename.md`](06_original_ip_rename.md)，上线前跑 `bash docs/design-notes/ip_rename_scan.sh` 须 PASS。
