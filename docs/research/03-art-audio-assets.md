# 03 · 美术风格参考、像素调色板与开源 / CC0 素材来源

> 查证日期：2026-11-30（UTC+8）。每个链接都已实际访问（HTTP 200）；协议信息摘自素材页面原文（Kenney 资产页的 “License” 字段、OpenGameArt 的 “License(s)” 字段、itch.io 页面的许可说明）。
> **素材协议可能被作者更改，正式使用前请在下载当天再次确认，并把协议截图或文本存档到 `assets/licenses/`。**
>
> 协议速查：
> - **CC0**（https://creativecommons.org/publicdomain/zero/1.0/ ）：放弃版权，**可以商用、修改，不需要署名**（署名是礼貌，不是义务）。
> - **CC-BY 4.0**：可以商用和修改，但**必须署名**。
> - **CC-BY-NC**：**禁止商用**，Demo 若有商业化可能请避免使用。
> - “自定义免费协议”（常见于 itch.io）：通常**禁止把素材本身二次分发或转售**，有的要求署名，需要逐条阅读。

---

## 1. 风格参考案例

### 1.1 Sprite-Stacking 经典案例

| 案例 | 链接 | 参考价值 |
| --- | --- | --- |
| **NIUM**（Ojiro "Moppin" Fumoto 与美术 Nemk，2016） | WIRED 报道：https://www.wired.com/2016/10/nium-preview-fantastic-arcade/ ；技术背景：https://aasprite.com/primer/ | 现代 Sprite-Stacking 风格的开创者：可旋转镜头下的伪 3D 像素房屋和角色；低分辨率、高对比度 |
| Shader-Stacker 演示 | https://x3c.ca/Shader-Stacker/ | Godot 4 下 Sprite-Stack + 等距压扁镜头的实际效果（茶壶 demo） |
| itch.io “sprite-stacking” 免费素材标签 | https://itch.io/game-assets/free/tag-sprite-stacking | 大量 Sprite-Stack 车辆、建筑、道具，可以浏览风格（注意：协议各不相同） |
| Sam DeLaughter 开发日志 | https://samdelaughter.neocities.org/devlogs/sprite-stacking | 列出 Nium、Step、Lisa 等 Sprite-Stack 作品，并配有动图 |

### 1.2 俯视角复古都市参考
- **GTA Advance（GBA）**：评测称它用“很多技巧”营造 3D 感，俯瞰 Liberty City 时有“真实的深度和透视感”（Game Chronicles，经 Wikipedia 转引）；用**更深的路面颜色**暗示高度（gta.wiki）。→ 我们用 Sprite-Stack 建筑实现**真正的层高**，是对原作的“升级”。
- **GTA 1 / GTA 2**：低角度的真 3D 方块城市、高楼透视，以及**昼夜 / 黄昏**氛围（Wikipedia 上的 GTA 2 截图就是 “dusk” 场景）。
- 参考仅限“氛围与构图”，**不要临摹原作贴图**。

### 1.3 【设计建议】Demo 美术规格（初版）

| 项 | 规格 |
| --- | --- |
| 内部分辨率 | 480×270（或 320×180），整数倍放大 |
| 地面瓦片 | 16×16 px（LDtk 网格 = 16） |
| 车辆 Stack | 平面 16×32 px（车长沿 +X），8–12 层，层间距 1 px |
| 行人 | 8×8 ~ 12×12 px 的 8 方向普通精灵（不建议做 Stack，动画成本高）或 6–10 层的简易 Stack |
| 建筑 Stack | 占地 2×2 ~ 6×6 瓦片，16–48 层；**启动时烘焙**为单图 |
| 色彩 | 统一使用一套主调色板（见 §3），夜景通过 `CanvasModulate` + 灯光实现，不另画一套 |
| 描边 | 车辆和行人用 1 px 深色外描边，提高在复杂路面上的辨识度 |

---

## 2. Sprite-Stack 制作管线

### 2.1 工具对比（已核实）

| 工具 | 链接 | 价格 / 授权 | 用途 |
| --- | --- | --- | --- |
| **MagicaVoxel** | https://ephtracy.github.io/ | 免费（Sam DeLaughter 文中称其为 “free multi-platform software”）；官网版权 © ephtracy | 体素建模；在 Export 菜单选择 **slice**，导出一张包含所有水平切片的 PNG（每层一帧，帧数 = 模型 Z 高度）。建议 X/Y 尺寸取奇数，旋转中心更准；尺寸不宜过大（作者建议约 20×20×20） |
| **SpriteStack**（rezoner） | https://spritestack.io/ ；itch：https://rezoner.itch.io/spritestack | 付费工具（itch 标价 **$30.00 USD**，查证日） | 专为 Sprite-Stack 设计的“逐片绘制”体素编辑器；导出 spritesheet、slices、.vox；**可以导出带动画的切片**（每行一片、每列一帧）；可导入 MagicaVoxel / Qubicle 模型；导出时附带法线贴图 |
| **SpritePile 2.0**（Fern Nigro） | https://freshwaterfern.itch.io/spritepile-2 | 付费（**$19.99 USD 起**），Windows | 逐层绘制的 Sprite-Stack / 体素工具，支持 2D/3D 预览、切片导入导出、OBJ/glTF/MagicaVoxel 导出 |
| **Aseprite** | https://www.aseprite.org/ ；源码 https://github.com/aseprite/aseprite | 专有 **EULA**（源码公开，但官方二进制需要购买；部分子库为 MIT） | 像素画主力工具：逐层绘制切片、管理调色板、导出水平切片条 |
| **LDtk** | https://ldtk.io/ | MIT，免费 | 关卡编辑（见 02 文档） |

### 2.2 推荐管线

```
[MagicaVoxel / SpriteStack 建模]  ──export slice──►  slices.png（一列或一行 N 层）
            │                                              │
            └─(可选) 导入 Aseprite 逐层修色、加描边、套调色板 ◄─┘
                                                           │
           ┌───────────────────────────────────────────────┘
           ▼
 Godot：res://art/stacks/<name>_slices.png   (+ <name>.stack.tres 记录 layer_count / spacing / 朝向)
           │
           ├─ 车辆：运行时 StackSprite(_draw) 或启动时烘焙 64 方向 SpriteSheet
           └─ 建筑：导入或启动时用 SubViewport 烘焙成单图 → Sprite2D（Y-Sort）
```

**关键约定（避免返工）**
1. **切片顺序**：统一“第 0 帧 = 最底层”。MagicaVoxel 导出后可能需要反转（Sam DeLaughter 文中在 GameMaker 里需要 *Reverse Frames*）。
2. **朝向**：车辆模型统一**车头朝 +X（右）**，与 Godot `transform.x` 一致（Sam DeLaughter 也建议建模时朝右）。
3. **排列**：自研节点用**水平**切片条；用 Shader-Stacker 则需要**单列**（底层在最下面一行）。在导入脚本里统一转换。
4. **调色板锁定**：所有切片使用同一调色板（`.gpl` / `.hex` 从 Lospec 下载），保证白天和夜景调色一致。
5. 纹理导入：关闭 Mipmaps，过滤方式设为 Nearest。

---

## 3. 像素调色板推荐（Lospec，已核实）

> Lospec 调色板页面可以下载 PNG / GPL / HEX / ASE / PAL 等格式，可直接导入 Aseprite 和 LDtk。调色板本质上是颜色值列表；Lospec 大多数页面**没有单独标注协议**，只有 Cyberpunk / Neon City 明确写了 CC0。作者署名属于礼貌，可以写进 credits。

| # | 调色板 | 链接 | 作者 | 色数 | 色彩特点 | 适用场景 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | **Endesga 32** | https://lospec.com/palette-list/endesga-32 | ENDESGA | 32 | 暖色砖红、橙黄 + 冷色蓝灰，饱和适中，灰阶完整（`#c0cbdc`→`#181425`） | **白天都市主调色板首选**：砖楼、沥青路面、绿化、天空都能覆盖 |
| 2 | **Resurrect 64** | https://lospec.com/palette-list/resurrect-64 | Kerrie Lake | 64 | 色相覆盖很全，暖灰和冷灰过渡细腻，色阶线性 | 需要更多材质层次（多种车漆、招牌、玻璃幕墙）时使用；Lospec 上下载量很高 |
| 3 | **Sweetie 16** | https://lospec.com/palette-list/sweetie-16 | GrafxKid | 16 | 16 色、对比鲜明、色彩活泼（`#1a1c2c` 深蓝黑 → `#f4f4f4`） | **最接近 GBA 掌机观感**的精简方案；适合 HUD、图标、原型阶段 |
| 4 | **Apollo** | https://lospec.com/palette-list/apollo | AdamCYounis | 46 | 按色相分成多条线性色带，蓝、绿、棕、红、紫各 6 阶，另有 6 阶冷灰（`#090a14`→`#ebede9`） | 白天和黄昏都适用；分组清晰，便于定“车漆色组”和“建筑色组” |
| 5 | **CYBERPUNK / NEON CITY** | https://lospec.com/palette-list/cyberpunk-neon-city | Paleto | 16 | 深蓝阴影（`#0a0a14` `#12101e` `#1c1830`）+ 洋红霓虹 `#ff0090`/`#ff44cc` + 青色 `#00ffff`/`#00ccff` + 酸性绿 `#ccff00` + 橙 `#ff6600` | **霓虹夜景专用**；页面说明属于 “Paleto Vol. 02 — **CC0** pixel art color palettes” |

备选：AAP-64（https://lospec.com/palette-list/aap-64 ，Adigun A. Polack，64 色）、SLSO8（https://lospec.com/palette-list/slso8 ，Luis Miguel Maldonado，8 色暖夕阳）。

【设计建议】采用 **“Endesga 32 作为世界主调色板 + Cyberpunk/Neon City 的霓虹色作为夜间发光色”**。夜景不重画贴图，而是 `CanvasModulate`（压暗偏蓝）+ 霓虹招牌、车灯使用 Neon City 的高亮色 + `PointLight2D`。

---

## 4. 开源 / CC0 视觉与音效素材

### 4.1 Kenney.nl（全部 CC0，可商用，无需署名）

| 资源包 | 链接 | 类型 / 文件数 | 内容与用途 | 协议 |
| --- | --- | --- | --- | --- |
| **Racing Pack** | https://kenney.nl/assets/racing-pack | 2D，420 个 | 俯视角道路、赛车、摩托、护栏、树木等（KidsCanCode 车辆教程使用的就是它） | CC0 |
| **Pixel Vehicle Pack** | https://kenney.nl/assets/pixel-vehicle-pack | 2D 像素，50 个 | 像素风车辆，可作为 Stack 顶层参考或远景车辆 | CC0 |
| **Roguelike Modern City** | https://kenney.nl/assets/roguelike-modern-city | 2D 像素瓦片，1036 个 | 现代都市瓦片：道路、停车场、建筑、城市细节 → **LDtk 地面瓦片原型首选** | CC0 |
| **Top-down Shooter** | https://kenney.nl/assets/top-down-shooter | 2D，580 个 | 俯视角角色、家具、瓦片 → 行人和步行射击原型 | CC0 |
| UI Pack | https://kenney.nl/assets/ui-pack | 2D UI，430 个（2.0 重制版） | 按钮、面板、滑条 | CC0 |
| Pixel UI Pack | https://kenney.nl/assets/pixel-ui-pack | 2D 像素 UI，750 个 | 像素风 HUD 面板、按钮 | CC0 |
| Car Kit | https://kenney.nl/assets/car-kit | **3D**，45 个 | 低多边形车辆（v3.0 起包含卡丁车）→ 可以渲染或体素化后切片 | CC0 |
| City Kit (Roads) | https://kenney.nl/assets/city-kit-roads | **3D**，90 个 | 3D 道路模块，可作为布局参考或渲染源 | CC0 |
| Voxel Pack | https://kenney.nl/assets/voxel-pack | 2D（体素风格贴图，128×128），190 个 | 体素风方块和物品贴图 | CC0 |
| **Impact Sounds** | https://kenney.nl/assets/impact-sounds | 音效，130 个 | 撞击、拟音（车辆碰撞、拳击、物体落地） | CC0 |
| **Interface Sounds** | https://kenney.nl/assets/interface-sounds | 音效，100 个 | UI 点击、确认、传呼提示音 | CC0 |
| Digital Audio | https://kenney.nl/assets/digital-audio | 音效，60 个 | 电子音、激光（可做传呼机、拾取音） | CC0 |
| Music Jingles | https://kenney.nl/assets/music-jingles | 音乐，85 个 | 任务完成、失败（Wasted / Busted）短乐句 | CC0 |

> 每个资产页的 “License” 字段都显示 **Creative Commons CC0**（查证日读取）。Kenney 提供付费的 All-in-1 合集，但单包都可以免费下载。

### 4.2 OpenGameArt.org（逐项协议不同，以下均为 CC0）

| 资源 | 链接 | 作者 | 内容 | 协议 |
| --- | --- | --- | --- | --- |
| racing car engine sound loops | https://opengameart.org/content/racing-car-engine-sound-loops | domasx2 | 6 段不同音高的引擎循环（loop_0–loop_5），可以按车速交叉淡入淡出或调音高 | **CC0** |
| Motor Sound Effect | https://opengameart.org/content/motor-sound-effect | EZduzziteh | 可循环的马达声，作者称调音高后很适合表现加速 | **CC0** |
| Car engine start 01 | https://opengameart.org/content/car-engine-start-01 | looneybits | 发动机点火音（上车） | **CC0** |
| Sirens and Alarm Noise | https://opengameart.org/content/sirens-and-alarm-noise | aquinn | 警笛、警报合集 → 警车、车辆防盗警报 | **CC0** |
| Gunshot Sounds | https://opengameart.org/content/gunshot-sounds | Tabasco | 实录枪声（含 CZ-52 手枪等）；作者说明录音设备对高音量处理一般 | **CC0** |
| The Free Firearm Sound Library | https://opengameart.org/content/the-free-firearm-sound-library | Ben Jaszczak 等（bart 提交） | 大型枪械音效库 | **CC0** |
| Racing Pack（Kenney 镜像） | https://opengameart.org/content/racing-pack | Kenney | 同 Kenney Racing Pack | **CC0** |
| Roguelike Modern City pack（Kenney 镜像） | https://opengameart.org/content/roguelike-modern-city-pack | Kenney | 同 Kenney 版 | **CC0** |

> OpenGameArt 上同时存在 CC-BY、CC-BY-SA、GPL 等协议，**搜索时请用 License 过滤**，并核对每个页面的 “License(s)” 字段。

### 4.3 Freesound.org
- CC0 过滤搜索示例（已验证可访问）：https://freesound.org/search/?q=car+engine&f=license%3A%22Creative+Commons+0%22
- 每个声音**单独标注协议**（CC0 / CC-BY / CC-BY-NC 等），只有 CC0 可以免署名商用；CC-BY 需要署名；**CC-BY-NC 禁止商用**。
- 推荐搜索词：`car engine loop`、`tire screech`、`car horn`、`police siren`、`city ambience`、`crowd scream`、`pager beep`。
- FAQ：https://freesound.org/help/faq/

### 4.4 itch.io
- CC0 素材总览：https://itch.io/game-assets/assets-cc0 （查证时显示 2,952 个结果）
- Sprite-Stack 免费素材标签：https://itch.io/game-assets/free/tag-sprite-stacking

| itch 素材 | 链接 | 协议（页面原文要点） | 能否直接用 |
| --- | --- | --- | --- |
| **Sprite Stack Cars**（edu） | https://edusilvart.itch.io/sprite-stack-cars | 页面只写了 “Feel free to use in any project”，**没有给出正式协议名称** | 可用于学习和原型；正式发布前建议联系作者确认，并署名致谢 |
| **3D CARS Stacked – Top Down Pack**（Vinchy007） | https://vinchy007.itch.io/3d-pixelart-cars | 免费版：可用于个人或商业项目，但**必须署名**，**禁止**二次分发、再授权或转售；完整版：署名不是必须 | 可以商用，必须署名 |
| Pixel Vehicles – Top Down（MinZinn） | https://minzinn.itch.io/pixelvehicles | **CC-BY 4.0**（页面 Asset license 字段） | 可以商用，必须署名 |

> 以上 itch 素材都**不是 CC0**。如果要求“完全无署名负担”，请优先使用 Kenney / OpenGameArt CC0。

### 4.5 【设计建议】MVP 音效清单与来源映射

| 类别 | 需求 | 首选来源 |
| --- | --- | --- |
| 引擎 | 怠速 / 加速循环（按速度调音高） | OGA racing car engine sound loops（CC0） |
| 上车 / 点火 | 点火 | OGA Car engine start 01（CC0） |
| 碰撞 | 车 vs 墙 / 车、玻璃碎裂 | Kenney Impact Sounds（CC0） |
| 武器 | 手枪、冲锋枪 | OGA Gunshot Sounds / Free Firearm Sound Library（CC0） |
| 警察 | 警笛循环 | OGA Sirens and Alarm Noise（CC0） |
| UI / 传呼机 | 提示音、菜单 | Kenney Interface Sounds / Digital Audio（CC0） |
| 结算 | 任务完成、Wasted、Busted | Kenney Music Jingles（CC0） |
| 环境 | 城市底噪、人群 | Freesound（筛选 CC0） |
| 车载音乐 | 致敬 GBA 版“每车一首固定曲” | 自制 chiptune 或 CC0 音乐，**不使用任何原作曲目** |

---

## 5. 合规清单
1. 建立 `assets/licenses/CREDITS.md`：逐条记录素材名称、作者、链接、协议、下载日期。
2. CC0 素材也建议写进 credits（礼貌，非强制）。
3. 禁止使用原作（GTA 系列）的任何贴图、音效、音乐、Logo、角色名、地名；城市、帮派、车型全部原创命名。
4. itch 自定义协议素材：禁止把原始素材打包进开源仓库再分发（例如“禁止 redistribute”条款）→ 如果仓库公开，这类素材要放在忽略列表里，或者只在打包时引入。
