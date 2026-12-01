#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
GTA-美术 · 《粉红警笛》PINK SIREN · P1 夜景 ADD 发光贴图包 + P2 轻 UI 补充图标
（docs/design/gta6/05_optimization_roadmap.md Q2 / V1–V3、Q5-4 J5 换弹、Q5-5 D7 被动）
==============================================================================
P1 夜景（全部用于 CanvasItemMaterial.blend_mode = BLEND_MODE_ADD，明确禁用 Light2D / PointLight2D）：
* vfx/night/headlight_cone.png      64x32  车头光锥，朝 +X，光源点 (2,16)
* vfx/night/taillight_glow.png      16x16  尾灯红色光晕（车尾左右各 1）
* vfx/night/siren_glow_red.png      32x32  警灯红（警红 + 洋红）光晕
* vfx/night/siren_glow_blue.png     32x32  警灯蓝（迈阿密青 + 警蓝）光晕
* vfx/night/siren_glow_sheet.png    64x32  2 帧条：0 红 / 1 蓝（AnimatedSprite2D）
* vfx/night/streetlight_glow.png    48x48  路灯暖黄地面光晕
* vfx/night/window_warm_glow.png    16x16  通用窗格暖光（程序生成街区复用）
* buildings/glow/*_glow.png         与对应建筑单层切片同尺寸的霓虹发光层（挂在 manifest 指定 layer_index，随栈旋转）
P2 轻 UI（二值 Alpha、1px ink 描边）：ui/icon_reload.png、ui/badge_passive_cole.png、ui/badge_passive_nina.png
像素规则：
  1. 颜色：alpha>0 的像素 RGB 必须 ∈ v1.1 40 色板；
  2. 发光 Alpha：只允许 NIGHT_ALPHA 离散级（零高斯模糊、零抗锯齿；级与级之间用 2x2 棋盘有序抖动过渡）；
     UI 图标：二值 0/255；
  3. 确定性：两次构建逐字节一致；manifest 全部字符串值通过 ip_rename_scan.sh 同款敏感词正则。
用法（顺序）：generate_gta6_assets.py → generate_p0_touch_assets.py → generate_rebrand_assets.py → 本脚本（幂等）；
之后运行 game/tools/sync_art_assets.sh 同步到 game/assets/。
全部为原创像素图形（CC0 / 原创可商用）。仅本地保存，严禁托管到 Cursor Origin。
"""
import hashlib
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_gta6_assets as M  # noqa: E402  （导入即完成 v1.1 色板扩展）
import generate_rebrand_assets as RB  # noqa: E402  （SCAN / manifest_scan）
from PIL import Image  # noqa: E402

G = M.G
ROOT = G.ROOT
PALETTE = M.PALETTE
assert len(PALETTE) == 40 and len(G.PAL_SET) == 40, "必须是 v1.1 40 色板"
C, new, rect, put, scale, text = G.C, G.new, G.rect, G.put, G.scale, G.text
SCAN, manifest_scan = RB.SCAN, RB.manifest_scan
VERSION = "1.3.0"

BINARY = (0, 255)
# 夜景 ADD 发光离散 alpha 级（index 0..7）：ADD 混合下 alpha = 亮度权重（Godot: dst + src.rgb * src.a）
NIGHT_ALPHA = (0, 32, 64, 96, 136, 176, 216, 255)
LV = len(NIGHT_ALPHA) - 1

FILES = []


# ---------------------------------------------------------------------------
# 基础工具
# ---------------------------------------------------------------------------
def CA(name, a=255):
    r, g, b = G.RGB[name]
    return (r, g, b, a)


def glow_put(img, x, y, name, lv):
    """写入发光像素：同一像素只保留更高的级（贴图内不做加法，避免越出离散级）。"""
    if lv <= 0 or not (0 <= x < img.size[0] and 0 <= y < img.size[1]):
        return
    lv = min(LV, int(lv))
    a = NIGHT_ALPHA[lv]
    if img.getpixel((x, y))[3] < a:
        img.putpixel((x, y), CA(name, a))


def dither_level(v, x, y):
    """连续亮度 v（0..LV）→ 离散级；小数部分用 2x2 棋盘格过渡（0.25–0.75 区间交错取上 / 下级）。"""
    if v <= 0:
        return 0
    base = int(math.floor(v))
    f = v - base
    bias = 0.25 if (x + y) % 2 == 0 else 0.75
    return min(LV, base + (1 if f >= bias else 0))


def radial(img, cx, cy, r, ramp, peak=LV, gamma=1.0, ys=1.0):
    """同心圆阶梯光晕。ramp：[(最低级, 色名), ...] 按级从高到低，级 ≥ 最低级时用该色。"""
    for y in range(img.size[1]):
        for x in range(img.size[0]):
            d = math.hypot(x + 0.5 - cx, (y + 0.5 - cy) * ys) / r
            if d >= 1:
                continue
            lv = dither_level(peak * (1 - d) ** gamma, x, y)
            if lv:
                glow_put(img, x, y, pick(ramp, lv), lv)


def pick(ramp, lv):
    for lo, name in ramp:
        if lv >= lo:
            return name
    return ramp[-1][1]


def tube(img, pts, core, halo, core_lv=7, halo_lv=3, halo2_lv=1):
    """霓虹灯管：核心 1px 实亮 + 4 邻域 1 圈光晕 + 外圈棋盘稀疏光。"""
    pts = set(pts)
    ring1, ring2 = set(), set()
    for (x, y) in pts:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            q = (x + dx, y + dy)
            if q not in pts:
                ring1.add(q)
    for (x, y) in ring1:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in pts and q not in ring1 and (q[0] + q[1]) % 2 == 0:
                ring2.add(q)
    for (x, y) in ring2:
        glow_put(img, x, y, halo, halo2_lv)
    for (x, y) in ring1:
        glow_put(img, x, y, halo, halo_lv)
    for (x, y) in pts:
        glow_put(img, x, y, core, core_lv)


def rect_edge(x0, y0, x1, y1):
    pts = set()
    for x in range(x0, x1 + 1):
        pts.add((x, y0)); pts.add((x, y1))
    for y in range(y0, y1 + 1):
        pts.add((x0, y)); pts.add((x1, y))
    return pts


def fill_pts(x0, y0, x1, y1):
    return {(x, y) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)}


def window_row(img, y, xs, w=2, core="sand_l", lv=5, halo="ochre", spill_rows=3):
    """沿街窗格暖光：一排 w×1 窗 + 向下（南）棋盘阶梯漫射到人行道。"""
    for x0 in xs:
        for x in range(x0, x0 + w):
            glow_put(img, x, y, core, lv)
            glow_put(img, x, y - 1, halo, 2)
            for k in range(1, spill_rows + 1):
                v = max(0.0, lv - 1.6 * k - 0.4)
                glow_put(img, x, y + k, "yellow" if k == 1 else halo, dither_level(v, x, y + k))
        glow_put(img, x0 - 1, y, halo, 2)
        glow_put(img, x0 + w, y, halo, 2)


def clean(img):
    px = img.load()
    for y in range(img.size[1]):
        for x in range(img.size[0]):
            if px[x, y][3] == 0:
                px[x, y] = (0, 0, 0, 0)
    return img


def verify(img, name, alphas):
    bad_a = bad_c = 0
    for p in (img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata()):
        if p[3] not in alphas:
            bad_a += 1
        elif p[3] > 0 and p[:3] not in G.PAL_SET:
            bad_c += 1
    assert bad_a == 0, f"{name}: {bad_a} 个像素 alpha 不在允许级 {alphas}"
    assert bad_c == 0, f"{name}: {bad_c} 个像素不在 v1.1 40 色板内"


def save(img, rel, alphas=NIGHT_ALPHA, check=True):
    clean(img)
    if check:
        verify(img, rel, alphas)
    p = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    img.save(p, optimize=True)
    FILES.append((rel, alphas if check else None))
    return rel


def res(rel):
    return "res://assets/" + rel


# 建筑栈读取（只读，用来让发光层与现有切片的招牌 / 灯位逐像素对齐）
def stack_layers(key, w, h):
    im = Image.open(os.path.join(ROOT, f"buildings/{key}_stack.png")).convert("RGBA")
    return [im.crop((i * w, 0, i * w + w, h)) for i in range(im.size[0] // w)]


def layer_pts(layer, names, j, mount):
    """取第 j 层中颜色 ∈ names 的像素，并换算到挂载层 mount 的坐标（屏幕上第 j 层比第 mount 层低 j-mount... 即 y + (mount - j)）。"""
    want = {G.RGB[n] for n in names}
    dy = mount - j  # 第 j 层画在 y - j；发光层画在 y - mount → 发光层内坐标 = y_j - j + mount
    out = set()
    for y in range(layer.size[1]):
        for x in range(layer.size[0]):
            p = layer.getpixel((x, y))
            if p[3] and p[:3] in want:
                out.add((x, y + dy))
    return out


# ---------------------------------------------------------------------------
# 1. 车辆与道路灯光
# ---------------------------------------------------------------------------
HEAD_RAMP = [(7, "white"), (5, "sand_l"), (3, "peach"), (1, "sand")]


def build_headlight_cone():
    """64x32，光源 (2,16)，朝 +X；半角 ~13°，近亮远暗 + 中轴偏亮，3–4 级阶梯 + 棋盘格过渡。"""
    W, H, ox, oy = 64, 32, 2, 16
    img = new(W, H)
    half = math.radians(16.5)
    for y in range(H):
        for x in range(W):
            dx, dy = x + 0.5 - ox, y + 0.5 - (oy)
            if dx <= 0:
                continue
            width = 1.6 + dx * math.tan(half)
            a = abs(dy) / width
            if a >= 1:
                continue
            r = dx / (W - ox)
            v = 5.2 * (1 - r) ** 0.8 * (1 - a ** 1.8) + 0.2
            lv = dither_level(min(v, 5.0), x, y)
            if lv:
                glow_put(img, x, y, pick(HEAD_RAMP, lv), lv)
    # 灯头热点
    for (x, y) in ((2, 15), (2, 16), (3, 15), (3, 16), (4, 15), (4, 16), (3, 14), (3, 17)):
        glow_put(img, x, y, "white", 7)
    return img


def build_taillight():
    img = new(16, 16)
    radial(img, 8, 8, 7.6, [(6, "salmon"), (4, "red_l"), (2, "red"), (1, "maroon")], peak=6.4, gamma=1.25)
    for (x, y) in ((7, 7), (8, 7), (7, 8), (8, 8)):
        glow_put(img, x, y, "salmon", 7)
    return img


def build_siren(color):
    img = new(32, 32)
    if color == "red":
        ramp = [(7, "pink_l"), (5, "red_l"), (3, "magenta"), (1, "magenta_d")]
        ray = "red_l"
    else:
        ramp = [(7, "ice"), (5, "cyan"), (3, "sky"), (1, "blue")]
        ray = "cyan"
    radial(img, 16, 16, 15.5, ramp, peak=7.2, gamma=1.6)
    # 十字星芒（闪烁感），离散两级
    for k in range(4, 15):
        lv = 3 if k < 9 else (2 if k < 12 else 1)
        for (x, y) in ((16 + k, 16), (15 - k, 16), (16, 16 + k), (16, 15 - k),
                       (16 + k, 15), (15 - k, 15), (15, 16 + k), (15, 15 - k)):
            if (k < 12) or (x + y) % 2 == 0:
                glow_put(img, x, y, ray, lv)
    for x in range(14, 18):
        for y in range(14, 18):
            glow_put(img, x, y, ramp[0][1], 7)
    return img


def build_streetlight():
    img = new(48, 48)
    radial(img, 24, 24, 23.5, [(6, "sand_l"), (4, "sand"), (2, "yellow"), (1, "ochre")], peak=4.6, gamma=1.25)
    return img


def build_window_warm():
    """16x16：2x2 窗格（3x4，十字窗棂留暗）+ 外圈暖光 + 窗台 1px 洋红霓虹点缀。"""
    img = new(16, 16)
    radial(img, 8, 7.5, 8.2, [(3, "sand"), (2, "ochre"), (1, "ochre")], peak=2.6, gamma=1.0)
    for (x0, y0) in ((4, 3), (9, 3), (4, 8), (9, 8)):
        for y in range(y0, y0 + 4):
            for x in range(x0, x0 + 3):
                top = y == y0
                glow_put(img, x, y, "sand_l" if top else "yellow", 6 if top else 5)
    for x in range(4, 12):
        glow_put(img, x, 13, "magenta", 5)
        glow_put(img, x, 14, "magenta_d", 2 if x % 2 else 1)
    return img


# ---------------------------------------------------------------------------
# 2. 建筑霓虹发光层（坐标系 = 挂载层 mount 的切片坐标）
# ---------------------------------------------------------------------------
GLOW_SPECS = {
    # key: (尺寸, 挂载层, 说明)
    "art_deco_pink": ((48, 48), 13, "洋红 #FF5FA2 屋顶霓虹框 + 塔楼粉框 + 顶冠洋红灯 + 竖鳍招牌光晕 + 南立面两排暖窗"),
    "art_deco_mint": ((48, 48), 12, "迈阿密青绿屋顶霓虹边 + 屋顶泳池水光（teal/mint 波纹）+ 洋红小招牌 + 楼梯间暖窗 + 南立面暖窗"),
    "art_deco_cream": ((48, 32), 13, "珊瑚 salmon + 暖黄双线霓虹檐口 + 南立面整排橱窗暖光（向人行道漫射）"),
    "jack_of_hearts": ((48, 48), 11, "The Velvet Ace：洋红扑克 A + 青绿灯管框 + 金色皇冠顶光 + 屋顶洋红跑马灯 + 入口雨棚洋红光带（无红心）"),
    "fleeca_bank": ((48, 32), 10, "Sunbelt Savings：珊瑚橙霓虹招牌带 + 落日徽暖光 + 南侧玻璃门廊暖光（无绿色）"),
    "sinfrontera_bank": ((64, 48), 14, "Escudo National Bank：金色檐口洗墙光 + 顶层金盾徽 + 停机坪红色航空灯 + ESCUDO 金字门匾洗墙 + 大厅玻璃冷蓝微光"),
}


def glow_art_deco_pink(L):
    img = new(48, 48)
    tube(img, rect_edge(6, 7, 41, 41), "magenta", "magenta_d", 6, 3, 1)             # 屋顶霓虹框
    tube(img, rect_edge(12, 10, 35, 33), "pink_l", "magenta", 5, 2, 1)               # 塔楼（14-15 层上移 1-2px）粉框
    fin = layer_pts(L[13], ["magenta"], 13, 13)                                       # 竖鳍招牌
    tube(img, fin, "pink_l", "magenta", 7, 4, 2)
    radial_blob(img, 23.5, 18.5, 5.0, [(6, "white"), (4, "pink_l"), (2, "magenta"), (1, "magenta_d")], 7)  # 顶冠灯（17 层上移 4）
    window_row(img, 44, range(8, 41, 4), w=2, core="sand_l", lv=5)
    window_row(img, 46, range(10, 39, 4), w=1, core="yellow", lv=4, spill_rows=1)
    return img


def radial_blob(img, cx, cy, r, ramp, peak, gamma=1.2):
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy) / r
            if d < 1:
                lv = dither_level(peak * (1 - d) ** gamma, x, y)
                glow_put(img, x, y, pick(ramp, lv), lv)


def glow_art_deco_mint(L):
    img = new(48, 48)
    tube(img, rect_edge(6, 5, 41, 43), "teal", "teal_d", 6, 3, 1)                     # 屋顶青绿霓虹边
    for (x, y) in ((6, 5), (41, 5), (6, 43), (41, 43)):
        glow_put(img, x, y, "mint", 7)
    # 屋顶泳池水光：11 层泳池（12..26, 11..21）→ 挂载 12 层 y+1
    pool = layer_pts(L[11], ["teal", "teal_d"], 11, 12)
    xs = [p[0] for p in pool]; ys = [p[1] for p in pool]
    px0, px1, py0, py1 = min(xs), max(xs), min(ys), max(ys)
    for (x, y) in pool:
        wave = math.sin((x - px0) * 0.9 + (y - py0) * 1.7)
        if wave > 0.82:
            glow_put(img, x, y, "mint", 6)
        elif wave > 0.25:
            glow_put(img, x, y, "teal", 4)
        else:
            glow_put(img, x, y, "teal_d" if (x + y) % 2 else "teal", 3 if (x + y) % 2 else 2)
    for (x, y) in rect_edge(px0 - 1, py0 - 1, px1 + 1, py1 + 1):
        glow_put(img, x, y, "cyan", 2 if (x + y) % 2 else 1)
    sign = layer_pts(L[12], ["magenta", "pink_l"], 12, 12)                             # 洋红小招牌
    tube(img, sign, "magenta", "magenta_d", 6, 3, 1)
    # 楼梯间（13-15 层，上移 1-3）暖窗
    for (x, y) in ((32, 27), (33, 27), (35, 27), (36, 27), (32, 30), (33, 30), (35, 30), (36, 30)):
        glow_put(img, x, y, "sand_l", 5)
        glow_put(img, x, y + 1, "ochre", 2)
    window_row(img, 45, range(9, 40, 5), w=3, core="sand_l", lv=5, spill_rows=2)
    return img


def glow_art_deco_cream(L):
    img = new(48, 32)
    tube(img, rect_edge(3, 4, 44, 26), "salmon", "red_l", 6, 3, 1)                   # 珊瑚霓虹檐口
    tube(img, rect_edge(6, 7, 41, 23), "yellow", "ochre", 4, 1, 0)                    # 内侧暖黄灯带
    # 南立面橱窗：27..31（屋顶下方 1–5 px），整排大玻璃 + 窗棂
    for x in range(5, 43):
        if x % 7 == 4:
            continue
        glow_put(img, x, 27, "sand_l", 6)
        glow_put(img, x, 28, "sand_l", 5)
        glow_put(img, x, 29, "yellow", dither_level(3.5, x, 29))
        glow_put(img, x, 30, "sand", dither_level(2.4, x, 30))
        glow_put(img, x, 31, "ochre", dither_level(1.3, x, 31))
    return img


def glow_jack_of_hearts(L):
    img = new(48, 48)
    # 屋顶洋红跑马灯（每 3px 一颗）
    for (x, y) in sorted(rect_edge(5, 5, 42, 42)):
        if (x + y) % 3 == 0:
            glow_put(img, x, y, "magenta", 6)
        else:
            glow_put(img, x, y, "magenta_d", 2)
    top = L[13]                                                                        # 13 层招牌 → 挂载 11 层 y-2
    card = layer_pts(top, ["cyan", "ice", "white"], 13, 11)
    tube(img, card, "cyan", "teal", 6, 3, 1)                                            # 青绿灯管框
    ace = layer_pts(top, ["magenta", "pink_l"], 13, 11)
    tube(img, ace, "magenta", "magenta_d", 7, 4, 2)                                     # 洋红扑克 A
    for (x, y) in layer_pts(top, ["pink_l"], 13, 11):
        glow_put(img, x, y, "pink_l", 7)
    crown = layer_pts(top, ["yellow", "ochre", "red_l"], 13, 11)
    cx = sum(p[0] for p in crown) / len(crown) + 0.5
    cy = sum(p[1] for p in crown) / len(crown) + 0.5
    radial_blob(img, cx, cy - 1, 7.5, [(4, "sand_l"), (2, "yellow"), (1, "ochre")], 4.2, 1.0)  # 皇冠顶光
    for (x, y) in crown:
        glow_put(img, x, y, "yellow", 7)
    # 入口雨棚洋红光带（3 层南缘 → 挂载 11 层 y+8 超出切片，改为屋顶南缘下 2–4px 漫射）
    for x in range(15, 33):
        glow_put(img, x, 44, "magenta", 5)
        glow_put(img, x, 45, "magenta_d", dither_level(3.3, x, 45))
        glow_put(img, x, 46, "magenta_d", dither_level(1.6, x, 46))
    return img


def glow_fleeca_bank(L):
    img = new(48, 32)
    sign = layer_pts(L[10], ["salmon"], 10, 10)
    xs = [p[0] for p in sign]; ys = [p[1] for p in sign]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    for (x, y) in sign:
        glow_put(img, x, y, "salmon", 3 if (x + y) % 2 else 2)
    tube(img, rect_edge(x0, y0, x1, y1), "orange", "salmon", 6, 3, 1)                # 珊瑚橙招牌灯管
    sun = layer_pts(L[10], ["yellow", "orange", "red_l"], 10, 10)
    for (x, y) in sun:
        glow_put(img, x, y, "yellow" if y < 12 else "orange", 7 if y < 12 else 6)
    tube(img, rect_edge(4, 4, 44, 26), "peach", "salmon", 3, 1, 0)                     # 檐口暖边
    # 南侧玻璃门廊（x 13..34）暖光：屋顶下 1–5px
    for x in range(12, 36):
        for k, (lv, col) in enumerate(((6, "sand_l"), (5, "peach"), (3.6, "sand"), (2.4, "sand"), (1.3, "ochre"))):
            if x in (12, 35) and k > 2:
                continue
            glow_put(img, x, 27 + k, col, dither_level(lv, x, 27 + k))
    return img


def glow_sinfrontera_bank(L):
    img = new(64, 48)
    gold = layer_pts(L[14], ["yellow", "ochre"], 14, 14)                               # 金色檐口洗墙
    tube(img, gold, "yellow", "ochre", 4, 2, 1)
    # 顶层（15-19，上移 1-5）玻璃退台冷蓝微光
    for (x, y) in rect_edge(13, 9, 50, 30):
        glow_put(img, x, y, "sky", 2 if (x + y) % 2 else 1)
    # 金盾徽（19 层 → y-5）
    shield = layer_pts(L[19], ["yellow", "ochre"], 19, 14)
    shield = {p for p in shield if p[0] >= 42}
    cx = sum(p[0] for p in shield) / len(shield) + 0.5
    cy = sum(p[1] for p in shield) / len(shield) + 0.5
    radial_blob(img, cx, cy, 6.5, [(5, "sand_l"), (3, "yellow"), (1, "ochre")], 5.5, 1.0)
    for (x, y) in shield:
        glow_put(img, x, y, "yellow", 7)
    # 停机坪航空红灯（19 层红点）
    for (x, y) in layer_pts(L[19], ["red_l"], 19, 14):
        radial_blob(img, x + 0.5, y + 0.5, 2.6, [(5, "red_l"), (1, "red")], 6, 1.0)
    # ESCUDO 金字门匾：10 层南缘 ochre 带 → 挂载 14 层 y+4（=44..45），金字 + 上下洗墙
    word = "ESCUDO"
    w = M.mini_text_w(word)
    tx = 32 - w // 2
    letters = M.mini_text_pts(word, tx, 42)
    for x in range(tx - 3, tx + w + 3):
        for y, lv in ((41, 2.4), (42, 3.2), (43, 3.2), (44, 3.2), (45, 3.2), (46, 3.2), (47, 2.0)):
            glow_put(img, x, y, "ochre", dither_level(lv, x, y))
    for (x, y) in letters:
        glow_put(img, x, y, "sand_l", 7)
    # 大厅玻璃冷蓝微光（门匾两侧）
    for x in list(range(7, tx - 4)) + list(range(tx + w + 4, 57)):
        if x % 4 == 2:
            continue
        glow_put(img, x, 44, "cyan", 3)
        glow_put(img, x, 45, "sky", 2)
        glow_put(img, x, 46, "blue", 1 + (x % 2))
    return img


GLOW_FN = {
    "art_deco_pink": glow_art_deco_pink, "art_deco_mint": glow_art_deco_mint, "art_deco_cream": glow_art_deco_cream,
    "jack_of_hearts": glow_jack_of_hearts, "fleeca_bank": glow_fleeca_bank, "sinfrontera_bank": glow_sinfrontera_bank,
}


# ---------------------------------------------------------------------------
# 3. P2 轻 UI 图标（16x16，二值 Alpha，1px ink 描边）
# ---------------------------------------------------------------------------
def _unused_draw_rows(img, rows, cmap):
    assert len(rows) == 16 and all(len(r) == 16 for r in rows), rows
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                img.putpixel((x, y), CA(cmap[ch]))
    return img


def outline8(img, col="ink", diag=True, inside=None):
    """1px 外描边：只描在透明像素（或 inside 集合内的像素）上。"""
    w, h = img.size
    src = img.copy()
    sp = src.load()
    nb = [(1, 0), (-1, 0), (0, 1), (0, -1)] + ([(1, 1), (1, -1), (-1, 1), (-1, -1)] if diag else [])
    for y in range(h):
        for x in range(w):
            if sp[x, y][3]:
                continue
            for dx, dy in nb:
                X, Y = x + dx, y + dy
                if 0 <= X < w and 0 <= Y < h and sp[X, Y][3]:
                    img.putpixel((x, y), CA(col))
                    break
    return img


def build_icon_reload():
    """银灰弹匣（黄弹头）+ 顺时针环形刷新箭头：上半亮黄 → 下半青绿，箭头在顶部指向 +X。"""
    img = new(16, 16)
    cx, cy = 8.0, 8.0
    for y in range(16):
        for x in range(16):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            if 5.0 <= d <= 6.7:
                ang = math.degrees(math.atan2(y + 0.5 - cy, x + 0.5 - cx))   # y 向下：-90 = 正上
                if -88 <= ang <= -38:      # 缺口（右上）
                    continue
                col = "yellow" if ang < -150 or ang > 120 or ang < 0 else "teal"
                if 0 <= ang <= 120:
                    col = "teal"
                img.putpixel((x, y), CA(col))
    # 箭头：在缺口起点（正上方偏左）指向右
    for (x, y) in ((8, 0), (8, 1), (8, 2), (8, 3), (8, 4), (9, 1), (9, 2), (9, 3), (10, 2)):
        img.putpixel((x, y), CA("yellow"))
    img.putpixel((8, 2), CA("white"))
    # 弹匣：顶部 2 发黄弹头 + 银灰匣体（左白高光 / 右暗部）+ 底座
    for y in range(6, 12):
        for x in range(6, 10):
            img.putpixel((x, y), CA("white" if x == 6 else "concrete" if x == 9 else "silver"))
    for x in range(6, 10):
        img.putpixel((x, 11), CA("steel"))
    for (x, y, c) in ((7, 4, "yellow"), (7, 5, "ochre"), (8, 4, "yellow"), (8, 5, "ochre"), (6, 5, "ochre"), (9, 5, "ochre")):
        img.putpixel((x, y), CA(c))
    outline8(img)
    return img


def build_icon_cole():
    """青绿护盾 + 银白三辐方向盘。"""
    img = new(16, 16)
    rows = {1: (2, 13), 2: (1, 14)}
    for y in range(3, 10):
        rows[y] = (1, 14)
    rows.update({10: (2, 13), 11: (3, 12), 12: (4, 11), 13: (5, 10), 14: (6, 9)})
    shield = set()
    for y, (a, b) in rows.items():
        for x in range(a, b + 1):
            shield.add((x, y))
    for (x, y) in shield:
        edge_l = (x - 1, y) not in shield or (x, y - 1) not in shield
        edge_r = (x + 1, y) not in shield or (x, y + 1) not in shield
        img.putpixel((x, y), CA("mint" if edge_l and not edge_r else "teal_d" if edge_r else "teal"))
    cx, cy = 8.0, 7.5
    wheel = {}
    for (x, y) in shield:
        d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
        if 2.7 <= d <= 3.9:
            wheel[(x, y)] = "white" if y + 0.5 < cy - 1.5 else "silver"
        elif d <= 1.2:
            wheel[(x, y)] = "white"
    for x in range(5, 11):
        if (x, 7) not in wheel:
            wheel[(x, 7)] = "silver"
    for y in range(8, 11):
        for x in (7, 8):
            if (x, y) not in wheel:
                wheel[(x, y)] = "silver"
    # 方向盘与护盾之间 1px ink 分隔（4 邻域）
    for (x, y) in list(shield):
        if (x, y) in wheel:
            continue
        if any((x + dx, y + dy) in wheel for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            img.putpixel((x, y), CA("ink"))
    for (x, y), c in wheel.items():
        img.putpixel((x, y), CA(c))
    img.putpixel((7, 7), CA("concrete")); img.putpixel((8, 7), CA("white"))
    outline8(img)
    return img


GLOVE = [
    "..rrrrrr..",
    ".rssrrrrr.",
    "rsrrrrrrrr",
    "rrdddrrrrd",
    "rrrrrdrrrd",
    "drrrrrrrdd",
    ".drrrrrdd.",
    "..wwwwww..",
    "..wwwwww..",
    "..cccccc..",
]


def build_icon_nina():
    """红拳套 + 白护腕，洋红电光轮廓（右上锯齿电弧）+ 左侧速度线（疾跑）。"""
    img = new(16, 16)
    gx, gy = 5, 3
    cmap = {"r": "red_l", "s": "salmon", "d": "red", "w": "white", "c": "concrete"}
    glove = {}
    for y, row in enumerate(GLOVE):
        for x, ch in enumerate(row):
            if ch != ".":
                glove[(gx + x, gy + y)] = cmap[ch]
    # 电光：拳套外 2px 处的洋红锯齿弧（上 / 右侧）
    arc = [(6, 1), (7, 0), (8, 1), (9, 1), (10, 0), (11, 1), (12, 1), (13, 2), (14, 3), (15, 4), (14, 5), (15, 6),
           (14, 7), (15, 8)]
    for (x, y) in arc:
        img.putpixel((x, y), CA("magenta"))
    img.putpixel((10, 0), CA("pink_l")); img.putpixel((15, 6), CA("pink_l"))
    # 速度线
    for (y, x0, x1) in ((5, 0, 3), (8, 1, 3), (11, 0, 3)):
        for x in range(x0, x1 + 1):
            img.putpixel((x, y), CA("magenta" if x > x0 else "pink_l"))
    for (x, y), c in glove.items():
        img.putpixel((x, y), CA(c))
    outline8(img, diag=False)
    return img


def build_icons():
    return {"icon_reload": build_icon_reload(), "badge_passive_cole": build_icon_cole(),
            "badge_passive_nina": build_icon_nina()}


# ---------------------------------------------------------------------------
# 构建 / 预览
# ---------------------------------------------------------------------------
NIGHT_FILES = {
    "headlight_cone": "vfx/night/headlight_cone.png", "taillight_glow": "vfx/night/taillight_glow.png",
    "siren_glow_red": "vfx/night/siren_glow_red.png", "siren_glow_blue": "vfx/night/siren_glow_blue.png",
    "siren_glow_sheet": "vfx/night/siren_glow_sheet.png", "streetlight_glow": "vfx/night/streetlight_glow.png",
    "window_warm_glow": "vfx/night/window_warm_glow.png",
}


def build_all():
    A = {}
    A["headlight_cone"] = build_headlight_cone()
    A["taillight_glow"] = build_taillight()
    A["siren_glow_red"] = build_siren("red")
    A["siren_glow_blue"] = build_siren("blue")
    sh = new(64, 32)
    sh.alpha_composite(A["siren_glow_red"], (0, 0)); sh.alpha_composite(A["siren_glow_blue"], (32, 0))
    A["siren_glow_sheet"] = sh
    A["streetlight_glow"] = build_streetlight()
    A["window_warm_glow"] = build_window_warm()
    A["glow"] = {}
    for key, ((w, h), mount, _) in GLOW_SPECS.items():
        L = stack_layers(key, w, h)
        assert 0 <= mount < len(L)
        img = GLOW_FN[key](L)
        assert img.size == (w, h) == L[0].size
        A["glow"][key] = img
    A["icons"] = build_icons()
    return A


def digest(A):
    h = hashlib.sha256()

    def walk(v):
        if isinstance(v, Image.Image):
            h.update(clean(v.copy()).tobytes())
        elif isinstance(v, dict):
            for k in sorted(v):
                h.update(k.encode()); walk(v[k])
    walk(A)
    return h.hexdigest()


def add_blend(dst, src, at):
    """Godot BLEND_MODE_ADD：dst.rgb += src.rgb * src.a（截断 255）。dst 为 RGB/RGBA 不透明画布。"""
    sx, sy = at
    W, H = dst.size
    dp = dst.load(); sp = src.load()
    for y in range(src.size[1]):
        for x in range(src.size[0]):
            r, g, b, a = sp[x, y]
            if not a:
                continue
            X, Y = sx + x, sy + y
            if 0 <= X < W and 0 <= Y < H:
                d = dp[X, Y]
                k = a / 255.0
                dp[X, Y] = (min(255, d[0] + int(r * k)), min(255, d[1] + int(g * k)), min(255, d[2] + int(b * k)), 255)


def modulate(img, hexcol):
    m = tuple(int(hexcol[i:i + 2], 16) for i in (1, 3, 5))
    px = img.load()
    out = Image.new("RGBA", img.size)
    op = out.load()
    for y in range(img.size[1]):
        for x in range(img.size[0]):
            r, g, b, a = px[x, y]
            op[x, y] = (r * m[0] // 255, g * m[1] // 255, b * m[2] // 255, 255)
    return out


def rot(img, ang):
    return img.rotate(-ang, resample=Image.NEAREST, expand=True)


def place_center(dst, img, center, pivot, ang):
    """按 pivot 绕 Godot rotation（顺时针为正）放置：返回旋转后左上角。"""
    w, h = img.size
    big = new(max(w, h) * 2 + 4, max(w, h) * 2 + 4)
    bc = (big.size[0] // 2, big.size[1] // 2)
    big.alpha_composite(img, (bc[0] - pivot[0], bc[1] - pivot[1]))
    r = big.rotate(-ang, resample=Image.NEAREST, center=bc)
    add_blend(dst, r, (center[0] - bc[0], center[1] - bc[1]))


SCENE_BUILDINGS = (("art_deco_pink", 28, 46), ("art_deco_mint", 28, 132), ("art_deco_cream", 28, 206),
                   ("art_deco_cream", 84, 30), ("jack_of_hearts", 84, 92), ("art_deco_pink", 84, 166),
                   ("fleeca_bank", 84, 238), ("art_deco_mint", 28, 284))
# (车型, 中心, Godot rotation_deg, 半长)  ← generate_gta6_assets.build_scene
SCENE_CARS = (("sedan", (141, 40), 270, 16), ("police_cruiser", (141, 206), 270, 16), ("sports_car", (163, 112), 90, 16))
STREETLIGHTS = [(116, y) for y in (20, 84, 148, 212)] + [(188, y) for y in (52, 116, 180, 244)] + \
               [(204, y) for y in (100,)]
NIGHT_MOD = "#384470"


def night_scene(A):
    base = Image.open(os.path.join(ROOT, "previews/gta6_ocean_beach_scene_480x270.png")).convert("RGBA")
    cv = modulate(base, NIGHT_MOD)
    n = 0
    for (x, y) in STREETLIGHTS:
        add_blend(cv, A["streetlight_glow"], (x - 24, y - 24)); n += 1
    for key, x, y in SCENE_BUILDINGS:
        (w, h), mount, _ = GLOW_SPECS[key]
        add_blend(cv, A["glow"][key], (x - w // 2, y - h // 2 - mount)); n += 1
    for (key, c, ang, half) in SCENE_CARS:
        rad = math.radians(ang)
        fx, fy = math.cos(rad), math.sin(rad)          # 车头方向（y 向下，顺时针为正）
        px_, py_ = -fy, fx                             # 车身横向
        front = (round(c[0] + fx * (half - 1)), round(c[1] + fy * (half - 1)))
        place_center(cv, A["headlight_cone"], front, (2, 16), ang); n += 1
        for s in (-4, 4):
            tl = (round(c[0] - fx * (half - 1) + px_ * s), round(c[1] - fy * (half - 1) + py_ * s))
            add_blend(cv, A["taillight_glow"], (tl[0] - 8, tl[1] - 8)); n += 1
        if key == "police_cruiser":                     # 车顶警灯（顶层约上移 9px），红左 / 蓝右（同帧双色演示）
            add_blend(cv, A["siren_glow_red"], (c[0] - 4 - 16, c[1] - 9 - 16))
            add_blend(cv, A["siren_glow_blue"], (c[0] + 4 - 16, c[1] - 9 - 16)); n += 2
    return cv, n


def build_preview(A):
    W = 1280
    H = 1126
    cv = new(W, H, C("night"))
    text(cv, (32, 24), "PINK SIREN  P1 NIGHT ADD GLOW + P2 UI", "magenta", k=3)
    text(cv, (32, 62), "palette v1.1 / 40  |  BLEND_MODE_ADD sprites, no Light2D  |  discrete alpha 0/32/64/96/136/176/216/255  |  zero blur",
         "silver", k=1)
    G.panel(cv, 20, 84, W - 20, 480, "ADD GLOW SPRITES  (on black, x3 / x4)")
    # 黑底展示区
    blk = Image.new("RGBA", (W - 60, 350), (0, 0, 0, 255))
    cv.alpha_composite(blk, (30, 120))

    def show(img, xy, k, lbl, sub=""):
        s = scale(img, k)
        bg = Image.new("RGBA", s.size, (0, 0, 0, 255))
        add_blend(bg, s, (0, 0))
        cv.alpha_composite(bg, xy)
        text(cv, (xy[0], xy[1] + s.size[1] + 6), lbl, "yellow", k=1)
        if sub:
            text(cv, (xy[0], xy[1] + s.size[1] + 18), sub, "concrete", k=1)

    show(A["headlight_cone"], (44, 134), 4, "HEADLIGHT CONE 64x32", "src (2,16) -> +X")
    show(A["taillight_glow"], (320, 134), 4, "TAIL 16x16")
    show(A["siren_glow_sheet"], (420, 134), 4, "SIREN SHEET 64x32", "frame0 red / frame1 blue")
    show(A["streetlight_glow"], (700, 134), 3, "STREETLIGHT 48x48")
    show(A["window_warm_glow"], (880, 134), 4, "WINDOW 16x16")
    # 6 栋地标
    x = 44
    labels = {"art_deco_pink": "DECO PINK", "art_deco_mint": "DECO MINT", "art_deco_cream": "DECO CREAM",
              "jack_of_hearts": "VELVET ACE", "fleeca_bank": "SUNBELT SAV", "sinfrontera_bank": "ESCUDO BANK"}
    for key in GLOW_SPECS:
        (w, h), mount, _ = GLOW_SPECS[key]
        show(A["glow"][key], (x, 300), 3, labels[key], f"{w}x{h} L{mount}")
        x += w * 3 + 14
    # P2 图标
    text(cv, (1000, 134), "P2 UI 16x16 x4", "yellow", k=1)
    names = (("icon_reload", "RELOAD"), ("badge_passive_cole", "COLE"), ("badge_passive_nina", "NINA"))
    for i, (key, lbl) in enumerate(names):
        y = 152 + i * 84
        hud = Image.new("RGBA", (64, 64), C("slate"))
        hud.alpha_composite(scale(A["icons"][key], 4))
        cv.alpha_composite(hud, (1000, y))
        cv.alpha_composite(A["icons"][key], (1076, y + 24))      # 1x 实际大小
        cv.alpha_composite(scale(A["icons"][key], 2), (1100, y + 16))
        text(cv, (1140, y + 26), lbl, "white", k=1)
    # 下半区：夜景
    scene, n = night_scene(A)
    ys = 492
    G.panel(cv, 20, ys, W - 20, ys + 620, "NIGHT 480x270 x2  CanvasModulate #384470 + ADD")
    M.frame_box(cv, 40, ys + 44, 960, 540, "magenta")
    cv.alpha_composite(scale(scene, 2), (40, ys + 44))
    lx = 1024
    legend = [("ADD sprites", "yellow"), (f"on screen: {n}", "white"), ("budget <= 40", "concrete"), ("", "white"),
              ("streetlight", "sand"), ("headlight cone", "sand_l"), ("tail lights", "red_l"), ("siren red/blue", "cyan"),
              ("deco neon", "magenta"), ("pool + teal", "teal"), ("velvet ace", "pink_l"), ("sunbelt coral", "orange"),
              ("", "white"), ("glow on its own", "concrete"), ("CanvasLayer", "concrete"), ("(no modulate)", "concrete")]
    for i, (s, c) in enumerate(legend):
        if s:
            text(cv, (lx, ys + 52 + i * 26), s, c, k=1)
    # 实际 1x 夜景小图也落盘，方便对比
    return cv, scene, n


# ---------------------------------------------------------------------------
# manifest
# ---------------------------------------------------------------------------
IMPORT = {"filter": "nearest", "mipmaps": False, "compress": "lossless", "premult_alpha": False}
MAT = {"class": "CanvasItemMaterial", "blend_mode": "BLEND_MODE_ADD", "light_mode": "LIGHT_MODE_UNSHADED"}


def glow_entry(id_, rel, size, desc, usage, **kw):
    e = {"id": id_, "type": "add_glow", "set": "p1_night", "path": res(rel), "file": rel, "frame_size": list(size),
         "frames": kw.pop("frames", 1), "blend_mode": "add", "material": MAT, "alpha_mode": "night_add_glow",
         "alpha_levels": list(NIGHT_ALPHA), "collision": None, "desc": desc, "usage": usage,
         "night_only": True, "fade": {"in": "19:00 淡入（1 游戏小时）", "out": "05:00 起淡出，06:00 前归零"},
         "sheet_size": list(kw.pop("sheet_size", size)), "cell_size": list(size), "count": kw.pop("count", 1),
         "layer_offset_y": 0, "import": IMPORT}
    e.update(kw)
    return e


def manifest_entries():
    E = []
    E.append(glow_entry("headlight_cone", NIGHT_FILES["headlight_cone"], (64, 32),
                        "车头 ADD 光锥：暖白核心 → sand_l → peach → sand，半角约 16.5°，近亮远暗，阶梯间棋盘格过渡",
                        "车辆 stack 根节点的子 Sprite2D（不在切片里），position = 车头 (+half_len-1, 0)，offset/pivot 使光源点对齐，随车身 rotation；镜头内车辆 ≤10 个；夜间 + 车灯开启时显示",
                        pivot=[2, 16], centered=False, offset=[-2, -16], default_facing="+X", source_px=[2, 16],
                        attach={"node": "vehicle_root", "local_position": "(+15, 0) for 32x16 cars", "z_index": 1, "rotate_with_vehicle": True},
                        budget_group="vehicle_headlight"))
    E.append(glow_entry("taillight_glow", NIGHT_FILES["taillight_glow"], (16, 16),
                        "尾灯红色光晕：salmon 2x2 高光核心 + red_l / red / maroon 离散衰减",
                        "车尾左右各 1：local (-15, ±4)；刹车时 modulate.a 1.0，常态 0.55；倒车时 modulate = Color(#F2F0E6) 变白（roadmap V3）",
                        pivot=[8, 8], centered=True,
                        attach={"node": "vehicle_root", "local_position": ["(-15, -4)", "(-15, 4)"], "z_index": 1, "rotate_with_vehicle": True},
                        states={"tail": 0.55, "brake": 1.0, "reverse_modulate": "#F2F0E6"}, budget_group="vehicle_tail"))
    E.append(glow_entry("siren_glow_red", NIGHT_FILES["siren_glow_red"], (32, 32),
                        "警灯红：pink_l 核心 → red_l → magenta → magenta_d + 十字星芒",
                        "警车车顶（顶层 y-9）左侧；与 siren_glow_blue 交替 4Hz；白天也可 0.35 alpha 显示",
                        pivot=[16, 16], centered=True, budget_group="siren"))
    E.append(glow_entry("siren_glow_blue", NIGHT_FILES["siren_glow_blue"], (32, 32),
                        "警灯蓝：ice 核心 → cyan（迈阿密青）→ sky → blue + 十字星芒",
                        "警车车顶右侧；与红灯交替", pivot=[16, 16], centered=True, budget_group="siren"))
    E.append(glow_entry("siren_glow_sheet", NIGHT_FILES["siren_glow_sheet"], (32, 32),
                        "警灯 2 帧条：frame 0 红 / frame 1 蓝",
                        "AnimatedSprite2D（hframes 2），material = ADD；挂在警车车顶中心，animation 'flash' 4 fps 循环",
                        frames=2, sheet_size=(64, 32), count=2, hframes=2, vframes=1, pivot=[16, 16], centered=True,
                        animations={"flash": {"frames": [0, 1], "fps": 4, "loop": True}}, budget_group="siren"))
    E.append(glow_entry("streetlight_glow", NIGHT_FILES["streetlight_glow"], (48, 48),
                        "路灯暖黄地面光晕：sand_l → sand → yellow → ochre 同心圆阶梯 + 棋盘抖动外缘",
                        "按路灯 prop 坐标放在地面层（z 高于路面瓦片、低于车辆）；建议人行道每 64px 一盏、交错排布",
                        pivot=[24, 24], centered=True, budget_group="streetlight"))
    E.append(glow_entry("window_warm_glow", NIGHT_FILES["window_warm_glow"], (16, 16),
                        "通用窗格暖光：2x2 窗格（十字窗棂留暗）+ 暖光外晕 + 窗台 1px 洋红霓虹点缀",
                        "程序生成的普通街区建筑：在顶层 / 指定层沿立面边缘每 16px 放 1 张；可用 modulate 微调色相（只降不升，避免过曝）",
                        pivot=[8, 8], centered=True, budget_group="building_glow"))
    names = {"art_deco_pink": "粉彩 Art Deco 粉楼", "art_deco_mint": "粉彩 Art Deco 薄荷楼", "art_deco_cream": "粉彩 Art Deco 奶油楼",
             "jack_of_hearts": "The Velvet Ace 丝绒王牌俱乐部", "fleeca_bank": "Sunbelt Savings 阳光带储蓄",
             "sinfrontera_bank": "Escudo National Bank 金盾国民银行"}
    for key, ((w, h), mount, desc) in GLOW_SPECS.items():
        rel = f"buildings/glow/{key}_glow.png"
        E.append(glow_entry(f"{key}_glow", rel, (w, h), f"{names[key]}夜间霓虹发光层：{desc}",
                            f"作为 {key} stack 的同尺寸、同旋转额外 Sprite2D（material = ADD），position 与第 {mount} 层切片完全相同（y = -{mount} * layer_offset），z 高于整栋 stack；南缘 1–5px 为沿街窗 / 门廊暖光，落在立面上沿",
                            type="building_glow", building_id=key, slice_size=[w, h], layer_index=mount,
                            mount="same_size_overlay_at_layer_index", rotate_with_stack=True, z_index_offset=1,
                            pivot=[w // 2, h // 2], centered=True, budget_group="building_glow"))
    return E


def ui_entries():
    E = []
    for id_, desc, usage in (
            ("icon_reload", "弹匣换弹图标：银灰弹匣 + 黄弹头，外圈亮黄 → 青绿环形刷新箭头（mint 箭头），1px ink 描边",
             "HUD 武器框旁；换弹期间显示并 0.5s 闪烁，下方 1px 进度条（roadmap J5：手枪 12/1.1s、冲锋枪 30/1.6s、霰弹枪 6/每发 0.4s，车内 ×1.5）"),
            ("badge_passive_cole", "Cole 被动徽章：青绿护盾 + 银白三辐方向盘（驾驶稳控 / 车盾：碰撞伤害 −10%、漂移回正 +10%）",
             "HUD 头像角标 / 切换角色提示；驾驶时常亮，步行时 modulate.a 0.5"),
            ("badge_passive_nina", "Nina 被动徽章：红色拳套 + 白护腕，洋红电光轮廓与速度线（疾跑 +8%、拳头击倒率 35%）",
             "HUD 头像角标 / 切换角色提示；奔跑或近战命中时闪 1 次")):
        rel = f"ui/{id_}.png"
        E.append({"id": id_, "type": "ui_texture", "set": "p2", "path": res(rel), "file": rel, "frame_size": [16, 16],
                  "frames": 1, "pivot": [8, 8], "centered": True, "collision": None, "alpha_mode": "binary",
                  "desc": desc, "usage": usage, "sheet_size": [16, 16], "cell_size": [16, 16], "count": 1,
                  "layer_offset_y": 0, "import": {"filter": "nearest", "mipmaps": False, "compress": "lossless"}})
    return E


NIGHT_LIGHTING = {
    "spec": "docs/design/gta6/05_optimization_roadmap.md Q2 / V1–V3",
    "method": "CanvasModulate 全局调色 + BLEND_MODE_ADD 发光精灵；禁用 Light2D / PointLight2D",
    "canvas_modulate": {
        "day": {"time": "07:00–17:00", "color": "#FFFFFF"},
        "dusk": {"time": "17:00–20:00", "color": "#F2B8C6", "warm_alt": "#D88A78"},
        "night": {"time": "20:00–05:00", "color": "#5A6AA8", "note": "roadmap 定稿下限：不低于此亮度，保证道路可读"},
        "midnight_deep": {"time": "23:00–03:00（可选峰值 / 任务锁定 night 特写）", "color": "#384470",
                          "note": "预览用此值；若 Web 端道路可读性不足，回退 #5A6AA8"},
        "dawn": {"time": "05:00–07:00", "color": "#C8C0E0"},
        "effects_off_night": "#8090C0",
    },
    "interpolation": "时段之间 1 游戏小时线性插值；1 游戏小时 = 35s，一昼夜 14 分钟",
    "glow_fade": {"in": "19:00 起 1 游戏小时 0→1", "out": "05:00 起 1 游戏小时 1→0"},
    "glow_layer": "发光精灵放在独立 CanvasLayer（follow_viewport_enabled = true，无 CanvasModulate），否则 ADD 光会被夜色一起压暗；或同层时把 glow 的 modulate 设为 1/夜色补偿",
    "material": MAT,
    "budget": {"add_sprites_on_screen_max": 40, "headlight_cones_max": 10},
    "alpha_levels": list(NIGHT_ALPHA),
    "preview": "previews/p1_night_and_p2_ui_preview.png",
}


def main():
    A = build_all()
    B = build_all()
    d1, d2 = digest(A), digest(B)
    assert d1 == d2, "确定性检查失败"

    for key, rel in NIGHT_FILES.items():
        save(A[key], rel)
    for key, img in A["glow"].items():
        save(img, f"buildings/glow/{key}_glow.png")
    for key, img in A["icons"].items():
        save(img, f"ui/{key}.png", alphas=BINARY)

    pv, scene, n = build_preview(A)
    assert n <= 40, f"同屏 ADD 精灵 {n} 超预算"
    save(pv, "previews/p1_night_and_p2_ui_preview.png", check=False)
    save(scene, "previews/p1_night_scene_480x270.png", check=False)

    mpath = os.path.join(ROOT, "manifest.json")
    with open(mpath, encoding="utf-8") as f:
        man = json.load(f)
    new_assets = manifest_entries() + ui_entries()
    ids = {a["id"] for a in new_assets}
    man["assets"] = [a for a in man["assets"] if a.get("id") not in ids] + new_assets
    man["version"] = VERSION
    pr = man.setdefault("pixel_rules", {})
    pr.setdefault("alpha_exceptions", {})["night_add_glow"] = list(NIGHT_ALPHA)
    pr["alpha"] = ("binary 0/255（world/VFX/横幅/UI 图标）；ui_touch / ui_overlay / night_add_glow 为离散阶梯 alpha，"
                   "见 alpha_exceptions 与各条目 alpha_levels")
    man["night_lighting"] = NIGHT_LIGHTING
    gens = man.get("generator", [])
    gens = gens if isinstance(gens, list) else [gens]
    if "assets/scripts/generate_p1_p2_assets.py" not in gens:
        gens.append("assets/scripts/generate_p1_p2_assets.py")
    man["generator"] = gens
    prevs = man.get("previews", [])
    for p in ("previews/p1_night_and_p2_ui_preview.png", "previews/p1_night_scene_480x270.png"):
        if p not in prevs:
            prevs.append(p)
    man["previews"] = prevs
    bad = manifest_scan(man)
    assert not bad, "manifest 仍有原 IP 残留：\n" + "\n".join(bad)
    with open(mpath, "w", encoding="utf-8") as f:
        json.dump(man, f, ensure_ascii=False, indent=2)

    for rel, alphas in FILES:
        if alphas:
            verify(Image.open(os.path.join(ROOT, rel)).convert("RGBA"), rel, alphas)
    print(f"OK - v1.1 40 色板 / 离散 Alpha / 确定性 (sha256 {d1[:12]}) / manifest {VERSION} 去敏扫描 全部通过；夜景同屏 ADD {n}")
    for rel, _ in FILES:
        print("  assets/" + rel)


if __name__ == "__main__":
    main()
