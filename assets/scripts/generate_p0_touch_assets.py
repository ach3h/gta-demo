#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
GTA-美术 · 《粉红警笛》PINK SIREN · P0 增量：视觉反馈 VFX + 结算横幅 + 手机触屏 UI（色板 v1.1 / 40 色，逻辑分辨率 480x270）
==============================================================================
* 复用 generate_gta6_assets.py（导入即把 G 的色板就地扩展为 v1.1 40 色）的绘制工具与校验风格。
* 自检（任一失败直接抛错，不写 manifest）：
  1. 色板：所有 alpha>0 像素 RGB ∈ v1.1 40 色；alpha=0 像素 RGB 统一清零。
  2. Alpha：VFX / 箭头 / 横幅 / 弹壳 = 二值 0/255；暗角与触屏 UI 仅允许各自声明的离散 alpha 级（无模糊、无抗锯齿）。
  3. 确定性：全部资产构建两次逐字节比较（固定随机种子 + Bayer 有序抖动）。
* manifest 合并：按 id 替换/追加新增条目，不动旧条目；version → 1.2.0。
* 用法：python3 assets/scripts/generate_p0_touch_assets.py
  （若重跑了 generate_assets.py / generate_gta6_assets.py，manifest 会回到 1.0/1.1，之后再运行本脚本即可幂等合并回 1.2.0。）
* 全部为原创像素图形（CC0 / 原创可商用），字体 Press Start 2P（SIL OFL 1.1）。仅本地保存，严禁托管到 Cursor Origin。
"""
import hashlib
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_gta6_assets as M  # noqa: E402  （导入时完成 v1.1 色板扩展）
from PIL import Image, ImageDraw  # noqa: E402

G = M.G
ROOT = G.ROOT
PALETTE = M.PALETTE
assert len(PALETTE) == 40 and len(G.PAL_SET) == 40
C, new, rect, put, sheet, scale = G.C, G.new, G.rect, G.put, G.sheet, G.scale
text = G.text

BINARY = (0, 255)
PROJECT_NAME = getattr(M, "PROJECT_NAME", "Pink Siren · Art")
# 触屏 UI 离散 alpha 级：底框 155 / 外环 170 / 图标 220 / 按下高亮 245 / 实心 255
TOUCH_ALPHA = (0, 120, 155, 170, 190, 220, 245, 255)
VIGNETTE_ALPHA = (0, 48, 88, 128, 168)

BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def bayer(x, y):
    return (BAYER4[y % 4][x % 4] + 0.5) / 16.0


def CA(name, a=255):
    r, g, b = G.RGB[name]
    return (r, g, b, a)


def P(img, x, y, name, a=255):
    if 0 <= x < img.size[0] and 0 <= y < img.size[1]:
        img.putpixel((x, y), CA(name, a))


def clean(img):
    """alpha=0 的像素 RGB 清零（避免导入时边缘色溢出），返回自身。"""
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                px[x, y] = (0, 0, 0, 0)
    return img


def verify(img, name, alphas=BINARY):
    bad_a = bad_c = 0
    for p in (img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata()):
        if p[3] not in alphas:
            bad_a += 1
        elif p[3] > 0 and p[:3] not in G.PAL_SET:
            bad_c += 1
    assert bad_a == 0, f"{name}: {bad_a} 个像素 alpha 不在允许级 {alphas}"
    assert bad_c == 0, f"{name}: {bad_c} 个像素不在 v1.1 40 色板内"
    return True


FILES = []


def save(img, rel, alphas=BINARY, check=True):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if check:
        clean(img)
        verify(img, rel, alphas)
    img.save(path, optimize=True)
    FILES.append((rel, alphas if check else None))
    return rel


def draw_map(img, rows, cmap, ox=0, oy=0):
    """ASCII 像素图：cmap[ch] = (色名, alpha) 或 色名；'.' / ' ' 透明。"""
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in ". ":
                continue
            v = cmap[ch]
            n, a = (v, 255) if isinstance(v, str) else v
            P(img, ox + x, oy + y, n, a)


def ink_outline(img, col="ink", a=255, diag=False):
    """1px 外描边（4 邻域或 8 邻域），只描在透明像素上。"""
    w, h = img.size
    src = img.copy().load()
    nb = [(1, 0), (-1, 0), (0, 1), (0, -1)] + ([(1, 1), (1, -1), (-1, 1), (-1, -1)] if diag else [])
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            for dx, dy in nb:
                X, Y = x + dx, y + dy
                if 0 <= X < w and 0 <= Y < h and src[X, Y][3]:
                    P(img, x, y, col, a)
                    break
    return img


# ---------------------------------------------------------------------------
# 1. VFX
# ---------------------------------------------------------------------------
def build_drift_smoke():
    """6 帧 16x16：浓白小团 → 膨胀 → 有序抖动消散。中心随帧向 -X 微漂（胎烟拖尾）。"""
    rng = random.Random(4201)
    frames = []
    # (半径, 保留密度, 中心 x, 中心 y)
    spec = [(2.6, 1.00, 9.0, 8.5), (3.8, 1.00, 8.6, 8.2), (5.0, 0.92, 8.2, 7.9),
            (6.0, 0.70, 7.8, 7.6), (6.8, 0.45, 7.4, 7.3), (7.3, 0.22, 7.0, 7.0)]
    lobes_all = [[(rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), rng.uniform(0.55, 0.8)) for _ in range(3)]
                 for _ in spec]
    for i, (r, dens, cx, cy) in enumerate(spec):
        f = new(16, 16)
        lobes = [(cx, cy, r)] + [(cx + dx * r, cy + dy * r, r * s) for dx, dy, s in lobes_all[i]]
        for y in range(16):
            for x in range(16):
                best = 9.0
                for lx, ly, lr in lobes:
                    d = math.hypot(x + 0.5 - lx, y + 0.5 - ly) / lr
                    best = min(best, d)
                if best > 1.0:
                    continue
                # 外圈更早消散：边缘密度低
                local = dens * (1.15 - 0.5 * best)
                if bayer(x, y) > local:
                    continue
                # 西北受光：左上偏亮
                lit = (x + 0.5 - cx) + (y + 0.5 - cy)
                if best < 0.45 and i < 4:
                    col = "white"
                elif lit < -1.0:
                    col = "white" if i < 3 else "silver"
                elif best < 0.8:
                    col = "silver" if i < 4 else "concrete"
                else:
                    col = "concrete" if i < 5 else "asphalt_l"
                P(f, x, y, col)
        frames.append(f)
    return frames


def build_muzzle_flash():
    """4 帧 16x16，朝 +X，喷口在 (2,8)。"""
    W = "white"; Y = "yellow"; S = "sand_l"; O = "orange"; R = "red_l"
    maps = [
        # f0 点火：小核心 + 短尖刺
        ["................",
         "................",
         "................",
         "................",
         "................",
         "................",
         "......o.........",
         "...yyyyoo.......",
         "..wwwwwyyoo.....",
         "...yyyyoo.......",
         "......o.........",
         "................",
         "................",
         "................",
         "................",
         "................"],
        # f1 全开：白黄核心 + 前向长刺 + 上下斜刺
        ["................",
         "................",
         ".........r......",
         "........o.......",
         "....r..oy.......",
         ".....oyy...o.r..",
         "...yyyyyyooo....",
         "..wwwwwwyyyyoorr",
         "..wwwwwwwyyyyoor",
         "...yyyyyyooo....",
         ".....oyy...o.r..",
         "....r..oy.......",
         "........o.......",
         ".........r......",
         "................",
         "................"],
        # f2 收缩：核心变黄，尖刺断开
        ["................",
         "................",
         "................",
         ".........r......",
         "........o.......",
         "......oy........",
         "...ooyyyo.......",
         "..ysyyyyyoo..r..",
         "..ysssyyyyoo.r..",
         "...ooyyyo.......",
         "......oy........",
         "........o.......",
         ".........r......",
         "................",
         "................",
         "................"],
        # f3 余烬：零星火点 + 淡灰硝烟
        ["................",
         "................",
         "................",
         "................",
         "..........r.....",
         "................",
         "....cc..o.......",
         "...csccr.....r..",
         "...cccc..o......",
         "....cc..........",
         "................",
         "..........r.....",
         "................",
         "................",
         "................",
         "................"],
    ]
    cmap = {"w": W, "y": Y, "s": S, "o": O, "r": R, "c": "concrete"}
    out = []
    for m in maps:
        f = new(16, 16)
        draw_map(f, m, cmap)
        out.append(f)
    return out


def build_hit_spark():
    cmap = {"w": "white", "y": "yellow", "o": "orange", "r": "red_l", "s": "sand_l"}
    maps = [
        ["................",
         "................",
         "................",
         "................",
         "................",
         "......y.y.......",
         ".......y........",
         ".....ywwwy......",
         "......www.......",
         ".....ywwwy......",
         ".......y........",
         "......y.y.......",
         "................",
         "................",
         "................",
         "................"],
        ["................",
         "................",
         "...o....o....o..",
         "....y...y...y...",
         ".....y..y..y....",
         "......yswsy.....",
         "..oyyyswwwsyyyo.",
         ".......wwww.....",
         "......swwws.....",
         ".....y.ysy.y....",
         "....y...y...y...",
         "...o....y....o..",
         "........o.......",
         "................",
         "................",
         "................"],
        ["................",
         "..r.....r.....r.",
         "................",
         "...o....o....o..",
         "................",
         ".....o..y..o....",
         ".r.o...yyy...o.r",
         ".......ysy......",
         ".......yyy......",
         ".....o.....o....",
         "................",
         "...o....o....o..",
         "................",
         "..r.....r.....r.",
         "................",
         "................"],
        ["................",
         ".r..............",
         "..............r.",
         "................",
         "...r............",
         "................",
         "r..........o....",
         "................",
         "........o.......",
         "....o...........",
         "...............r",
         "................",
         "..r.........r...",
         "................",
         "........r.......",
         "................"],
    ]
    out = []
    for m in maps:
        f = new(16, 16)
        draw_map(f, m, cmap)
        out.append(f)
    return out


def build_shell_casing():
    f = new(4, 4)
    draw_map(f, [".kkk",
                 "kssk",
                 "kyok",
                 "kkk."], {"k": "brown", "s": "sand_l", "y": "yellow", "o": "ochre"})
    return f


def build_objective_arrow():
    """16x16，朝 +X，尖端 x=14；暖黄 + 白高光 + 1px ink 外描边。"""
    f = new(16, 16)
    body = [
        "................",
        "................",
        "......w.........",
        "......ww........",
        "......wyw.......",
        "......wyyw......",
        ".wwwwwwyyyw.....",
        ".wyyyyyyyyyw....",
        ".yyyyyyyyyooo...",
        ".ooooooyyooo....",
        "......oyooo.....",
        "......oooo......",
        "......ooo.......",
        "......oo........",
        "................",
        "................",
    ]
    draw_map(f, body, {"w": "white", "y": "yellow", "o": "orange"})
    return ink_outline(f, "ink", diag=True)


def build_damage_vignette(W=480, H=270):
    f = new(W, H)
    px = f.load()
    hw, hh = W / 2.0, H / 2.0
    # 等级：(阈值, 色名, alpha)
    levels = [(0.985, "maroon", 168), (0.95, "maroon", 128), (0.90, "red", 88), (0.83, "red", 48)]
    for y in range(H):
        for x in range(W):
            nx = abs(x + 0.5 - hw) / hw
            ny = abs(y + 0.5 - hh) / hh
            t = (nx ** 4 + ny ** 4) ** 0.25 + (bayer(x, y) - 0.5) * 0.03
            for th, n, a in levels:
                if t >= th:
                    px[x, y] = CA(n, a)
                    break
    return f


# ---------------------------------------------------------------------------
# 2. 结算横幅（160x40，二值 Alpha）
# ---------------------------------------------------------------------------
def glyphs(s, px=16, spacing=4, space=None, tight=False):
    """PressStart2P 关闭抗锯齿逐字渲染为 1-bit mask，返回 L 模式 mask。
    tight=True：每个字按实际墨迹右边界裁切（保留左侧字距），用于 10 字符的 `LIGHTS OUT` 塞进 160px 横幅；
    space：空格宽度（px），默认与字宽相同。"""
    f = G.font(px)
    cells = []
    for ch in s:
        t = Image.new("L", (px + 4, px + 4), 0)
        d = ImageDraw.Draw(t)
        d.fontmode = "1"
        d.text((0, 0), ch, font=f, fill=255)
        bb = t.getbbox()
        if ch == " ":
            w = space if space is not None else px
        elif tight and bb:
            w = min(px, bb[2])
        else:
            w = px
        cells.append((t.crop((0, 0, w, px)), w))
    total = sum(w for _, w in cells) + spacing * (len(cells) - 1)
    out = Image.new("L", (total, px), 0)
    x = 0
    for t, w in cells:
        out.paste(t, (x, 0))
        x += w + spacing
    return out.point(lambda v: 255 if v >= 128 else 0)


def build_banner(word, scheme, spacing=4, space=None, tight=False):
    W, H = 160, 40
    f = new(W, H)
    bg, bg2, neon_d, neon, neon_l, txt_hi, txt, txt_lo, drop = scheme
    # 底条：y 4..35 不透明深色，左右 10px 用棋盘格抖动淡出到透明
    for y in range(4, 36):
        for x in range(W):
            edge = min(x, W - 1 - x)
            if edge < 10 and bayer(x, y) > (edge + 1) / 11.0:
                continue
            col = bg2 if (y % 3 == 0) else bg  # 复古扫描线
            P(f, x, y, col)
    # 霓虹上下细边：亮线 + 暗光晕 + 白色高光点
    for x in range(W):
        edge = min(x, W - 1 - x)
        if edge < 10 and bayer(x, 1) > (edge + 1) / 11.0:
            continue
        for y, c in ((2, neon_d), (3, neon), (4, neon_l if x % 16 in (5, 6) else neon), (5, neon_d),
                     (34, neon_d), (35, neon if x % 16 not in (11, 12) else neon_l), (36, neon), (37, neon_d)):
            P(f, x, y, c)
    # 文字
    m = glyphs(word, 16, spacing, space=space, tight=tight)
    assert m.size[0] + 3 <= W, f"横幅文字 {word!r} 过宽：{m.size[0]}px"
    tw, th = m.size
    ox, oy = (W - tw) // 2, (H - th) // 2
    mp = m.load()
    on = lambda x, y: 0 <= x < tw and 0 <= y < th and mp[x, y] > 0  # noqa: E731
    # 2px 投影（右下）+ 1px ink 粗边
    for y in range(-2, th + 3):
        for x in range(-2, tw + 3):
            if on(x, y):
                continue
            if on(x - 2, y - 2) or on(x - 1, y - 2) or on(x - 2, y - 1):
                P(f, ox + x, oy + y, drop)
    for y in range(-1, th + 1):
        for x in range(-1, tw + 1):
            if on(x, y):
                continue
            if any(on(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                P(f, ox + x, oy + y, "ink")
    # 字身三段：上 4 行高光、中段主色、下 4 行暗部；每笔画左上角 1px 白点
    for y in range(th):
        for x in range(tw):
            if not on(x, y):
                continue
            col = txt_hi if y < 4 else (txt_lo if y >= th - 4 else txt)
            P(f, ox + x, oy + y, col)
    return f


# 原创 IP 去敏（06_original_ip_rename.md §4.4 / §7.1）：死亡大字 = LIGHTS OUT，被捕大字 = CUFFED。
# 文件名 banner_wasted.png / banner_busted.png 与 manifest id 属 L3 内部 ID，按 §0 保留；只换画面与 text。
LIGHTS_OUT_TEXT, LIGHTS_OUT_SUB = "LIGHTS OUT", "你倒下了"
CUFFED_TEXT, CUFFED_SUB = "CUFFED", "你被铐上了"
DEATH_SCHEME = ("night", "plum", "magenta_d", "magenta", "pink_l", "salmon", "red_l", "red", "maroon")
ARREST_SCHEME = ("night", "navy", "teal_d", "teal", "mint", "ice", "sky", "blue", "navy")


# ---------------------------------------------------------------------------
# 3. 手机触屏 UI（离散半透明 alpha）
# ---------------------------------------------------------------------------
A_BASE, A_RING, A_ICON, A_HI = 155, 170, 220, 245


def circle_layers(S, c, R):
    """像素圆：返回 {(x,y): layer}，layer 0 = 最外 1px 轮廓（4 邻域接触外部），1 = 次外圈 ……（干净无毛刺）。"""
    inside = {(x, y) for y in range(S) for x in range(S) if math.hypot(x + 0.5 - c, y + 0.5 - c) <= R}
    layer = {}
    frontier = {p for p in inside if any((p[0] + dx, p[1] + dy) not in inside
                                         for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
    k = 0
    rest = set(inside)
    while frontier:
        for p in frontier:
            layer[p] = k
        rest -= frontier
        frontier = {p for p in rest if any((p[0] + dx, p[1] + dy) in layer
                                           for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
        k += 1
    return layer


def circle_fill(img, cx, cy, r, fn):
    """fn(x, y, d, layer) -> (色名, alpha) 或 None。"""
    for (x, y), L in sorted(circle_layers(img.size[0], cx, r).items()):
        d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
        v = fn(x, y, d, L)
        if v:
            P(img, x, y, *v)


def build_joystick_base():
    S = 48
    f = new(S, S)
    c = S / 2.0
    R = 23.6

    def fn(x, y, d, L):
        dx, dy = x + 0.5 - c, y + 0.5 - c
        if L == 0:
            return ("ink", A_RING)
        if L == 1:  # 柔和亮边：左上亮，右下暗
            return ("steel_l", A_RING) if dx + dy < 0 else ("steel", A_RING)
        if 8.0 < d <= 9.2:
            return ("steel", A_BASE)  # 内圈导轨
        return ("night", A_BASE) if d > 9.2 else ("slate", A_BASE)
    circle_fill(f, c, c, R, fn)
    # 四向方向小三角刻度（指向外），朝 +X 的模板旋转 4 次
    tri = [(0, -2), (0, -1), (0, 0), (0, 1), (0, 2), (1, -1), (1, 0), (1, 1), (2, 0)]
    for k in range(4):
        for tx, ty in tri:
            x, y = 17 + tx, ty  # 距中心 17..19 px
            for _ in range(k):
                x, y = -y, x
            col = "white" if (tx, ty) in ((0, -2), (0, -1), (1, -1)) or k == 3 else "silver"
            P(f, int(c + x), int(c + y), col, A_ICON)
    return f


def build_joystick_knob():
    S = 24
    f = new(S, S)
    c = S / 2.0
    R = 11.6

    def fn(x, y, d, L):
        dx, dy = x + 0.5 - c, y + 0.5 - c
        if L == 0:
            return ("ink", A_ICON)
        hx, hy = dx + 3.2, dy + 3.2
        if math.hypot(hx, hy) < 2.2:
            return ("white", A_ICON)
        if dx + dy < -9:
            return ("silver", A_ICON)
        if dx + dy > 8:
            return ("steel", A_ICON)
        if d > 6.5 and d < 7.6:
            return ("steel_l", A_ICON)
        return ("concrete", A_ICON)
    circle_fill(f, c, c, R, fn)
    return f


# 5 个动作按钮：(id, 中文, 建议绑定 action, 按下态高亮色, 图标 16x16 ASCII, cmap)
ICONS = {
    "fire": (
        ["................",
         ".......rr.......",
         ".....wwrrww.....",
         "....w..rr..w....",
         "...w...rr...w...",
         "..w....rr....w..",
         "..w..........w..",
         ".rrrrr.ww.rrrrr.",
         ".rrrrr.ww.rrrrr.",
         "..w..........w..",
         "..w....rr....w..",
         "...w...rr...w...",
         "....w..rr..w....",
         ".....wwrrww.....",
         ".......rr.......",
         "................"],
        {"w": "white", "r": "red_l"}),
    "vehicle": (
        ["................",
         "....kkkkkk......",
         "...kiiwiiik.....",
         "..kiiiwiiiik....",
         ".kwwwwwwwwwwkk..",
         ".kwwwwwwwwwwwwk.",
         ".kwwwwwwwwwwwwk.",
         ".kkokkkkkkkokkk.",
         "..kook....kook..",
         "...kk......kk...",
         "................",
         "...t........t...",
         "..tt........tt..",
         ".tttttttttttttt.",
         "..tt........tt..",
         "...t........t..."],
        {"k": "ink", "w": "white", "i": "cyan", "o": "silver", "t": "mint"}),
    "handbrake": (
        ["................",
         ".........yyyy...",
         "........yyyy....",
         ".......yyyy.....",
         "......yyyy......",
         ".....yyyy.......",
         "....yyyyyyyyy...",
         "...yyyyyyyyy....",
         "......wwww......",
         ".....wwww.......",
         "....wwww........",
         "...www..........",
         "..ww............",
         ".w..............",
         "................",
         "................"],
        {"y": "yellow", "w": "white"}),
    "weapon": (
        ["................",
         "................",
         "..wwwwwwwwwwww..",
         "..wwwwwwwwwwwk..",
         "..wwwwwwwwwwww..",
         "..ww.k..........",
         "..wwwk...oooo...",
         "..www...o....o..",
         "..www..o...oooo.",
         ".......o....oo..",
         ".......o........",
         "........o....o..",
         ".........oooo...",
         "................",
         "................",
         "................"],
        {"w": "white", "k": "silver", "o": "orange"}),
    "interact": (
        ["................",
         "...ww......mm...",
         "..wwww....mmmm..",
         "..wwww....mmmm..",
         "...ww......mm...",
         "..wwww....mmmm..",
         ".wwwwww..mmmmmm.",
         ".wwwwww..mmmmmm.",
         "................",
         "...ssssssss.....",
         "..ssssssssss....",
         "...ssssssss.....",
         ".....ssssssss...",
         "....ssssssssss..",
         ".....ssssssss...",
         "................"],
        {"w": "white", "m": "mint", "s": "silver"}),
}
# 图标修正：箭头细化（用简洁箭头替代粗条）
ICONS["interact"] = (
    ["................",
     "...ww......mm...",
     "..wwww....mmmm..",
     "..wwww....mmmm..",
     "...ww......mm...",
     "..wwww....mmmm..",
     ".wwwwww..mmmmmm.",
     ".wwwwww..mmmmmm.",
     "................",
     "....s...........",
     "...sssssssss....",
     "....s.......s...",
     "...s.......s....",
     "....sssssssss...",
     "...........s....",
     "................"],
    {"w": "white", "m": "mint", "s": "sand_l"})

BUTTONS = [
    ("fire", "开火", "fire", "magenta"),
    ("vehicle", "上下车", "interact", "teal"),
    ("handbrake", "手刹/加速", "handbrake", "yellow"),
    ("weapon", "切枪", "weapon_next", "orange"),
    ("interact", "换人/互动", "switch_character", "mint"),
]


def button_frame(pressed, accent):
    """24x24 像素圆形底框：1px ink 外环 + 深色半透明底；按下态 = 2px 霓虹高亮边 + 提亮底。"""
    S = 24
    f = new(S, S)
    c = S / 2.0
    R = 11.7

    def fn(x, y, d, L):
        dx, dy = x + 0.5 - c, y + 0.5 - c
        if L == 0:
            return (accent, A_HI) if pressed else ("ink", A_RING)
        if L == 1:
            if pressed:
                return (G.DARKER[accent] if dx + dy > 0 else G.LIGHTER[accent], A_HI)
            return ("steel_l", A_RING) if dx + dy < -2 else ("slate", A_RING)
        return ("slate", 190) if pressed else ("night", A_BASE)
    circle_fill(f, c, c, R, fn)
    return f


def build_button(bid, pressed, accent):
    f = button_frame(pressed, accent)
    rows, cmap = ICONS[bid]
    a = A_HI if pressed else A_ICON
    icon = new(16, 16)
    draw_map(icon, rows, {k: (v, a) for k, v in cmap.items()})
    # 图标 1px ink 投影提升辨识度（同 alpha）
    sh = new(16, 16)
    ip = icon.load()
    for y in range(16):
        for x in range(16):
            if ip[x, y][3]:
                P(sh, x + 1, y + 1, "ink", a)
    off = (4, 5) if pressed else (4, 4)  # 按下态图标下沉 1px
    for layer in (sh, icon):
        lp = layer.load()
        for y in range(16):
            for x in range(16):
                p = lp[x, y]
                if p[3]:
                    f.putpixel((off[0] + x, off[1] + y), p)
    return f


# ---------------------------------------------------------------------------
# 4. 构建 + 预览
# ---------------------------------------------------------------------------
def build_all():
    o = {}
    o["drift"] = build_drift_smoke()
    o["muzzle"] = build_muzzle_flash()
    o["spark"] = build_hit_spark()
    o["shell"] = build_shell_casing()
    o["arrow"] = build_objective_arrow()
    o["vignette"] = build_damage_vignette()
    o["wasted"] = build_banner(LIGHTS_OUT_TEXT, DEATH_SCHEME, spacing=2, space=6, tight=True)
    o["busted"] = build_banner(CUFFED_TEXT, ARREST_SCHEME)
    o["jbase"] = build_joystick_base()
    o["jknob"] = build_joystick_knob()
    o["btn"] = {b: (build_button(b, False, acc), build_button(b, True, acc)) for b, _, _, acc in BUTTONS}
    atlas = new(120, 48)
    for i, (b, _, _, _) in enumerate(BUTTONS):
        atlas.paste(o["btn"][b][0], (i * 24, 0))
        atlas.paste(o["btn"][b][1], (i * 24, 24))
    o["atlas"] = atlas
    for v in list(o.values()):
        for im in (v if isinstance(v, list) else [v]):
            if isinstance(im, Image.Image):
                clean(im)
    for a, b in o["btn"].values():
        clean(a); clean(b)
    return o


def label(cv, xy, s, col="yellow", k=1):
    text(cv, xy, s, col, k=k)


def blend_alpha(img, mul):
    """预览用：整体 alpha 乘系数（模拟 Godot modulate.a）。"""
    r, g, b, a = img.split()
    a = a.point(lambda v: int(v * mul))
    return Image.merge("RGBA", (r, g, b, a))


# 480x270 实机布局（中心坐标）
LAYOUT = {
    "joystick": (52, 214),
    "fire": (448, 228), "handbrake": (418, 248), "vehicle": (448, 196),
    "weapon": (418, 216), "interact": (388, 248),
}


def mobile_sim(A):
    scene = Image.open(os.path.join(ROOT, "previews/gta6_ocean_beach_scene_480x270.png")).convert("RGBA")
    cv = scene.copy()
    # 漂移胎烟 + 枪口火光点缀（游戏内效果示意）
    for i, (x, y) in enumerate(((132, 216), (128, 226), (124, 238))):
        cv.alpha_composite(A["drift"][min(5, i * 2 + 1)], (x, y))
    cv.alpha_composite(A["muzzle"][1], (268, 140))
    cv.alpha_composite(A["spark"][1], (300, 132))
    cv.alpha_composite(A["shell"], (262, 150))
    cv.alpha_composite(blend_alpha(A["vignette"], 0.7), (0, 0))
    # 目标箭头：右边缘（0°）+ 上边缘（-90°）
    cv.alpha_composite(A["arrow"], (460, 112))
    cv.alpha_composite(A["arrow"].rotate(90, expand=False), (300, 4))
    jb = A["jbase"]
    cx, cy = LAYOUT["joystick"]
    cv.alpha_composite(jb, (cx - 24, cy - 24))
    cv.alpha_composite(A["jknob"], (cx - 12 + 7, cy - 12 - 5))  # 摇杆偏右上（推动中）
    for b, _, _, _ in BUTTONS:
        x, y = LAYOUT[b]
        img = A["btn"][b][1 if b == "fire" else 0]  # 开火键演示按下态
        cv.alpha_composite(img, (x - 12, y - 12))
    return cv


def build_preview(A):
    K = 4
    W = 1000
    sim = mobile_sim(A)
    H = 1400
    cv = new(W, H, C("night"))
    # ---- 上半区 VFX ----
    G.panel(cv, 0, 0, W - 1, 430, "P0 VFX / ARROW / BANNERS")
    y0 = 44
    x = 16
    for key, name in (("drift", "DRIFT SMOKE 6F"), ("muzzle", "MUZZLE 4F +X"), ("spark", "HIT SPARK 4F")):
        strip = sheet(A[key])
        label(cv, (x, y0), name, "silver")
        bg = new(strip.size[0] * K + 8, strip.size[1] * K + 8, C("asphalt"))
        for i in range(len(A[key])):  # 帧格子
            rect(bg, 4 + i * 16 * K, 4, 4 + i * 16 * K + 16 * K - 1, 4 + 16 * K - 1, "asphalt" if i % 2 else "slate")
        bg.alpha_composite(scale(strip, K), (4, 4))
        cv.alpha_composite(bg, (x, y0 + 14))
        x += bg.size[0] + 16
        if key == "drift":
            x = 16; y0 += 100
    # shell + arrow
    label(cv, (x, y0), "SHELL 4x4", "silver")
    bg = new(4 * 8 + 8, 4 * 8 + 8, C("asphalt")); bg.alpha_composite(scale(A["shell"], 8), (4, 4))
    cv.alpha_composite(bg, (x, y0 + 14))
    label(cv, (x + 90, y0), "ARROW +X", "silver")
    bg = new(16 * K + 8, 16 * K + 8, C("sand")); bg.alpha_composite(scale(A["arrow"], K), (4, 4))
    cv.alpha_composite(bg, (x + 90, y0 + 14))
    yb = 264
    label(cv, (16, yb - 16), "LIGHTS OUT / CUFFED 160x40 (x2)", "silver")
    beach = Image.open(os.path.join(ROOT, "previews/gta6_ocean_beach_scene_480x270.png")).convert("RGBA")
    for i, k in enumerate(("wasted", "busted")):
        bgc = beach.crop((236, 150, 236 + 168, 150 + 48))
        bgc.alpha_composite(A[k], (4, 4))
        cv.alpha_composite(scale(bgc, 2), (16 + i * 350, yb))
    # ---- 中间区 Touch UI ----
    ym = 440
    G.panel(cv, 0, ym, W - 1, ym + 300, "TOUCH UI  (normal / pressed, x3)")
    strip_bg = beach.crop((150, 10, 150 + 320, 10 + 82))
    sb = scale(strip_bg, 3)
    cv.alpha_composite(sb.crop((0, 0, 960, 240)), (20, ym + 44))
    # 左：摇杆底盘 + 头；右：5 按钮 2 行
    cv.alpha_composite(scale(A["jbase"], 3), (36, ym + 56))
    cv.alpha_composite(scale(A["jknob"], 3), (36 + 36, ym + 56 + 36))
    cv.alpha_composite(scale(A["jknob"], 3), (220, ym + 92))
    for i, (b, zh, _, _) in enumerate(BUTTONS):
        nx = 450 + i * 104
        cv.alpha_composite(scale(A["btn"][b][0], 3), (nx, ym + 60))
        cv.alpha_composite(scale(A["btn"][b][1], 3), (nx, ym + 160))
        rect(cv, nx - 2, ym + 140, nx + 86, ym + 154, "ink")
        label(cv, (nx, ym + 144), b.upper()[:9], "yellow")
    rect(cv, 34, ym + 260, 420, ym + 276, "ink")
    label(cv, (36, ym + 264), "BASE 48 + KNOB 24 / ROW0 NORMAL ROW1 PRESSED", "silver")
    # ---- 下半区 实机模拟 ----
    ys = ym + 310
    G.panel(cv, 0, ys, W - 1, H - 1, "MOBILE 480x270 LAYOUT SIM (x2)")
    cv.alpha_composite(scale(sim, 2), (20, ys + 36))
    return cv, sim


def digest(o):
    h = hashlib.sha256()

    def walk(v):
        if isinstance(v, Image.Image):
            h.update(v.tobytes())
        elif isinstance(v, dict):
            for k in sorted(v):
                h.update(k.encode()); walk(v[k])
        elif isinstance(v, (list, tuple)):
            for x in v:
                walk(x)
    walk(o)
    return h.hexdigest()


def res(rel):
    return "res://assets/" + rel


def main():
    with open(os.path.join(ROOT, "palettes/gta_gba_v1_1.hex")) as f:
        hexes = [l.strip().lower() for l in f if l.strip()]
    assert hexes == [h for _, h in PALETTE], "gta_gba_v1_1.hex 与脚本 40 色常量不一致"

    A = build_all()
    B = build_all()
    d1, d2 = digest(A), digest(B)
    assert d1 == d2, "确定性检查失败"

    def anim(fid, rel, frames, fps, loop, desc, pivot, extra=None):
        e = {"id": fid, "type": "animated_sprite", "set": "p0", "path": res(rel), "file": rel,
             "frame_size": [16, 16], "frames": frames, "hframes": frames, "vframes": 1,
             "animations": {"default": {"frames": list(range(frames)), "fps": fps, "loop": loop}},
             "pivot": pivot, "centered": pivot == [8, 8], "collision": None, "desc": desc,
             "alpha_mode": "binary"}
        e.update(extra or {})
        return e

    assets = []
    rel = save(sheet(A["drift"]), "vfx/drift_smoke_sheet.png")
    assets.append(anim("drift_smoke", rel, 6, 16, False,
                       "漂移烟尘/胎烟：浓白小团→膨胀→Bayer 抖动消散，中心逐帧向 -X 漂移", [8, 8],
                       {"usage": "GPUParticles2D/CPUParticles2D 用 CanvasItemMaterial particles_animation(h_frames=6)；或手刹漂移时每 0.05s 在后轮位置生成一次 AnimatedSprite2D（播完 queue_free）",
                        "z_index_hint": "低于车辆（-1）"}))
    rel = save(sheet(A["muzzle"]), "vfx/muzzle_flash_sheet.png")
    assets.append(anim("muzzle_flash", rel, 4, 30, False,
                       "枪口火光：白/黄核心 + 橙红尖刺，朝 +X；喷口 = 帧内 (2,8)", [2, 8],
                       {"default_facing": "+X", "emitter_px": [2, 8],
                        "usage": "Sprite2D centered=false, offset=(-2,-8)，挂在枪口 Marker2D；rotation 跟随武器朝向；4 帧 @30fps ≈ 0.13s"}))
    rel = save(sheet(A["spark"]), "vfx/hit_spark_sheet.png")
    assets.append(anim("hit_spark", rel, 4, 24, False, "受击火花：星状迸溅→碎点→消散（白+黄+橙+红）", [8, 8],
                       {"usage": "命中点生成；可随机 rotation 0/90/180/270 防重复"}))
    rel = save(A["shell"], "vfx/shell_casing.png")
    assets.append({"id": "shell_casing", "type": "sprite", "set": "p0", "path": res(rel), "file": rel,
                   "frame_size": [4, 4], "frames": 1, "pivot": [2, 2], "centered": True, "collision": None,
                   "alpha_mode": "binary", "desc": "像素弹壳（黄铜高光 + 棕色轮廓）",
                   "usage": "开火时从枪侧 ±90° 抛出，随机旋转 + 0.3s 弹跳后留地 3s 淡出"})
    rel = save(A["arrow"], "ui/objective_arrow.png")
    assets.append({"id": "objective_arrow", "type": "ui_texture", "set": "p0", "path": res(rel), "file": rel,
                   "frame_size": [16, 16], "frames": 1, "pivot": [8, 8], "centered": True, "collision": None,
                   "default_facing": "+X", "tip_px": [14, 8], "alpha_mode": "binary",
                   "desc": "屏幕边缘目标指引箭头：暖黄 + 白高光 + 橙暗部 + 1px ink 外描边",
                   "usage": "CanvasLayer 内 Sprite2D；位置 = 目标方向射线与屏幕内缩 12px 矩形的交点；rotation = (target - player).angle()；目标在屏内时隐藏"})
    rel = save(A["vignette"], "ui/damage_vignette_480x270.png", VIGNETTE_ALPHA)
    assets.append({"id": "damage_vignette", "type": "ui_overlay", "set": "p0", "path": res(rel), "file": rel,
                   "frame_size": [480, 270], "frames": 1, "pivot": [0, 0], "centered": False, "collision": None,
                   "alpha_mode": "stepped", "alpha_levels": list(VIGNETTE_ALPHA[1:]),
                   "colors": ["red", "maroon"],
                   "desc": "受伤/低血量暗角：四边→角落 4 级阶梯 alpha（红 48/88，深红 128/168），Bayer 抖动过渡，中间 ~83% 视野全透明",
                   "usage": "CanvasLayer 顶层 TextureRect 全屏（mouse_filter=IGNORE）；受击 modulate.a 0→1→0（0.35s），血量<25% 时 0.4~0.7 呼吸循环"})
    for k, word, sub, desc in (("wasted", LIGHTS_OUT_TEXT, LIGHTS_OUT_SUB, "死亡横幅（LIGHTS OUT）：深夜蓝底 + 李子紫扫描线 + 洋红霓虹上下细边，红色像素大字（三段高光 + 1px ink 粗边 + 深红 2px 投影），紧凑字距"),
                               ("busted", CUFFED_TEXT, CUFFED_SUB, "被捕横幅（CUFFED）：深夜蓝底 + 海军蓝扫描线 + 青绿霓虹上下细边，警蓝像素大字（冰白高光 + 1px ink 粗边 + 深蓝 2px 投影）")):
        rel = save(A[k], f"ui/banner_{k}.png")
        assets.append({"id": f"banner_{k}", "type": "ui_texture", "set": "p0", "path": res(rel), "file": rel,
                       "frame_size": [160, 40], "frames": 1, "pivot": [80, 20], "centered": True, "collision": None,
                       "alpha_mode": "binary", "text": word, "subtitle_zh": sub,
                       "font": "fonts/PressStart2P-Regular.ttf (16px, 非抗锯齿, OFL)",
                       "id_note": "文件名 / id 为内部 ID（06 §0 L3 保留），画面文字已按原创 IP 方案替换",
                       "desc": desc,
                       "usage": "U3 结算演出：屏幕中心 (240,135)，scale 2 = 320×80（占屏宽 2/3）；入场 0.15s 从 scale 2.6 缩到 2 + 轻微抖动",
                       "screen_anchor": [240, 135], "recommended_scale": 2})
    rel = save(A["jbase"], "ui/touch_joystick_base.png", TOUCH_ALPHA)
    jb_entry = {"id": "touch_joystick_base", "type": "ui_touch", "set": "p0_touch", "path": res(rel), "file": rel,
                "frame_size": [48, 48], "frames": 1, "pivot": [24, 24], "centered": True, "collision": None,
                "alpha_mode": "stepped", "alpha_levels": {"base": A_BASE, "ring": A_RING, "ticks": A_ICON},
                "desc": "虚拟摇杆底盘：1px ink 外环 + 左上亮边 + 内圈导轨 + 四向小三角刻度",
                "screen_center": list(LAYOUT["joystick"]), "radius_px": 24, "knob_max_travel_px": 14,
                "usage": "左下角，中心 (52,214)（480×270 逻辑坐标）；建议动态摇杆：按下位置作为中心，限制在左半屏"}
    assets.append(jb_entry)
    rel = save(A["jknob"], "ui/touch_joystick_knob.png", TOUCH_ALPHA)
    assets.append({"id": "touch_joystick_knob", "type": "ui_touch", "set": "p0_touch", "path": res(rel), "file": rel,
                   "frame_size": [24, 24], "frames": 1, "pivot": [12, 12], "centered": True, "collision": None,
                   "alpha_mode": "stepped", "alpha_levels": {"body": A_ICON},
                   "desc": "摇杆头：浅灰圆钮 + 左上白高光 + 右下暗部 + 1px ink 轮廓",
                   "usage": "跟随触点，距底盘中心 ≤ knob_max_travel_px(14)；松手回中"})
    rel = save(A["atlas"], "ui/touch_buttons_sheet.png", TOUCH_ALPHA)
    regions = {}
    btn_entries = []
    for i, (b, zh, action, acc) in enumerate(BUTTONS):
        rn = save(A["btn"][b][0], f"ui/touch/btn_{b}_normal.png", TOUCH_ALPHA)
        rp = save(A["btn"][b][1], f"ui/touch/btn_{b}_pressed.png", TOUCH_ALPHA)
        regions[b] = {"normal": [i * 24, 0, 24, 24], "pressed": [i * 24, 24, 24, 24]}
        btn_entries.append({"id": f"touch_btn_{b}", "type": "ui_touch_button", "set": "p0_touch",
                            "path": res(rn), "file": rn,
                            "texture_normal": res(rn), "texture_pressed": res(rp), "file_pressed": rp,
                            "frame_size": [24, 24], "frames": 1, "pivot": [12, 12], "centered": False,
                            "collision": None, "label_zh": zh, "suggested_action": action,
                            "pressed_accent": acc, "screen_center": list(LAYOUT[b]),
                            "position_topleft": [LAYOUT[b][0] - 12, LAYOUT[b][1] - 12],
                            "shape": {"type": "CircleShape2D", "radius": 12, "offset": [12, 12]},
                            "alpha_mode": "stepped",
                            "alpha_levels": {"base": A_BASE, "ring": A_RING, "icon": A_ICON,
                                             "pressed_highlight": A_HI, "pressed_base": 190},
                            "atlas": "ui/touch_buttons_sheet.png", "atlas_region": regions[b],
                            "usage": "TouchScreenButton：texture_normal/texture_pressed 直接引用；shape=Circle r12（可放大到 r16 提升命中）；action=suggested_action；visibility_mode=TOUCHSCREEN_ONLY"})
    assets.append({"id": "touch_buttons_sheet", "type": "ui_atlas", "set": "p0_touch", "path": res("ui/touch_buttons_sheet.png"),
                   "file": "ui/touch_buttons_sheet.png", "frame_size": [24, 24], "hframes": 5, "vframes": 2,
                   "frames": 10, "pivot": [0, 0], "centered": False, "collision": None,
                   "layout": "row 0 = normal, row 1 = pressed; col = fire, vehicle, handbrake, weapon, interact",
                   "regions": regions, "alpha_mode": "stepped",
                   "desc": "5 个动作按钮合并图集（AtlasTexture 区域见 regions，[x, y, w, h]）"})
    assets += btn_entries

    pv, sim = build_preview(A)
    save(pv, "previews/p0_vfx_and_touch_ui_preview.png", check=False)
    save(sim.convert("RGB").convert("RGBA"), "previews/p0_mobile_layout_sim_480x270.png", check=False)
    assert sim.size == (480, 270)

    mpath = os.path.join(ROOT, "manifest.json")
    with open(mpath, encoding="utf-8") as f:
        man = json.load(f)
    new_ids = {a["id"] for a in assets}
    man["assets"] = [a for a in man.get("assets", []) if a.get("id") not in new_ids]
    for a in assets:
        img = Image.open(os.path.join(ROOT, a["file"]))
        a["sheet_size"] = list(img.size)
        a["cell_size"] = a.get("frame_size") or list(img.size)
        a["count"] = a.get("frames") or 1
        a.setdefault("layer_offset_y", 0)
        a.setdefault("default_facing", "n/a")
        a["import"] = {"filter": "nearest", "mipmaps": False, "compress": "lossless"}
        man["assets"].append(a)
    man["version"] = "1.2.0"
    gens = man.get("generator", [])
    if "assets/scripts/generate_p0_touch_assets.py" not in gens:
        gens.append("assets/scripts/generate_p0_touch_assets.py")
    man["generator"] = gens
    man["project"] = PROJECT_NAME
    pr = man.setdefault("pixel_rules", {})
    pr["alpha"] = "binary 0/255（world/VFX/横幅）；ui_touch / ui_overlay 为离散阶梯 alpha，见各条目 alpha_levels"
    pr["alpha_exceptions"] = {"ui_touch": list(TOUCH_ALPHA), "ui_overlay": list(VIGNETTE_ALPHA)}
    man["touch_ui"] = {
        "logical_resolution": [480, 270],
        "layout": {k: list(v) for k, v in LAYOUT.items()},
        "joystick": {"base": "ui/touch_joystick_base.png", "knob": "ui/touch_joystick_knob.png",
                     "center": list(LAYOUT["joystick"]), "max_travel_px": 14},
        "buttons": [{"id": b, "label_zh": zh, "suggested_action": act,
                     "texture_normal": f"res://assets/ui/touch/btn_{b}_normal.png",
                     "texture_pressed": f"res://assets/ui/touch/btn_{b}_pressed.png",
                     "center": list(LAYOUT[b])} for b, zh, act, _ in BUTTONS],
        "notes": "vehicle 按钮建议绑定 interact（当前工程上下车复用 E）；interact 按钮绑定 switch_character，靠近 NPC/任务点时可改发 interact。visibility_mode=TOUCHSCREEN_ONLY。",
    }
    prevs = man.get("previews", [])
    for p in ("previews/p0_vfx_and_touch_ui_preview.png", "previews/p0_mobile_layout_sim_480x270.png"):
        if p not in prevs:
            prevs.append(p)
    man["previews"] = prevs
    with open(mpath, "w", encoding="utf-8") as f:
        json.dump(man, f, ensure_ascii=False, indent=2)

    for rel, alphas in FILES:
        if alphas is not None:
            verify(Image.open(os.path.join(ROOT, rel)).convert("RGBA"), rel, alphas)
    print(f"OK - v1.1 40 色板 / Alpha 规则 / 确定性 (sha256 {d1[:12]}) 全部通过")
    for rel, _ in FILES:
        print("  assets/" + rel)
    print("  assets/manifest.json (v1.2.0)")


if __name__ == "__main__":
    main()
