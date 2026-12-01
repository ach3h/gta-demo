#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
GTA-美术 · 《粉红警笛》PINK SIREN · 米拉索湾 / 粉彩一英里（Pastel Mile）资产生成器（色板 v1.1，逻辑分辨率 480x270）
==============================================================================
* 复用 generate_assets.py 的绘制/堆叠/描边/文字工具，并把色板就地扩展为 v1.1（40 色）：
  索引 0–31 与 gta_gba_32.hex 完全一致（向后兼容），新增 32–39 共 8 色（迈阿密洋红霓虹 / 青绿 / 粉彩）。
* 自检（任一失败直接抛错，不写 manifest）：
  1. 色板校验：每个像素必须 ∈ v1.1 40 色；alpha 只允许 0/255（二值透明，零抗锯齿）。
  2. 向后兼容：v1.1 前 32 色逐行等于 gta_gba_32.hex。
  3. 确定性：所有资产构建两次，逐字节比较（固定随机种子）。
* 用法：python3 assets/scripts/generate_gta6_assets.py
  （如重新运行了 generate_assets.py，它会把 manifest 写回 v1.0；之后再运行本脚本即可合并回 v1.1 条目，幂等。）
* 仅本地保存，严禁托管到 Cursor Origin。
"""
import hashlib
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_assets as G  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = G.ROOT
# 原创 IP 去敏（06_original_ip_rename.md §7.1 L2）：manifest project 名
PROJECT_NAME = getattr(G, "PROJECT_NAME", "Pink Siren · Art")
NEAREST = Image.NEAREST

# ---------------------------------------------------------------------------
# 1. 色板 v1.1：在 32 色之后追加 8 色（就地扩展 G 的全局表，使 G 的工具函数全部识别新色）
# ---------------------------------------------------------------------------
PALETTE_V11_EXT = [
    ("magenta_d", "9e1f63"),  # 32 洋红霓虹·暗（灯管暗部 / 光晕抖动 / 夜间招牌底）
    ("magenta", "ff5fa2"),    # 33 洋红霓虹·主（对齐 docs/design/01 §1.3 霓虹粉 #FF5FA2）
    ("pink_l", "ffb8d6"),     # 34 洋红霓虹·亮 / 粉彩粉墙（Art Deco 立面、灯管高光）
    ("teal_d", "146c6a"),     # 35 青绿·暗（浅海暗部 / 霓虹光晕 / 玻璃暗部）
    ("teal", "2fb8a8"),       # 36 青绿·主（迈阿密青绿霓虹 / 浅海主色）
    ("mint", "9eebd2"),       # 37 青绿·亮 / 粉彩薄荷墙（浅海波光、薄荷立面）
    ("peach", "ffd0b0"),      # 38 粉彩珊瑚·亮（珊瑚粉立面亮面 / 肤色高光 / 落日）
    ("sand_l", "fbe8b8"),     # 39 沙滩高光 / 奶油白（干沙亮部、奶油黄立面、白沫过渡）
]
V11_DARKER = {"magenta_d": "plum", "magenta": "magenta_d", "pink_l": "magenta",
              "teal_d": "forest", "teal": "teal_d", "mint": "teal",
              "peach": "sand", "sand_l": "sand"}
V11_LIGHTER = {"magenta_d": "magenta", "magenta": "pink_l", "pink_l": "white",
               "teal_d": "teal", "teal": "mint", "mint": "white",
               "peach": "white", "sand_l": "white"}

for n, h in PALETTE_V11_EXT:
    if n not in G.RGB:
        G.PALETTE.append((n, h))
        G.NAMES.append(n)
        rgb = tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
        G.RGB[n] = rgb
        G.PAL_SET.add(rgb)
        G.RGB2NAME[rgb] = n
G.DARKER.update(V11_DARKER)
G.LIGHTER.update(V11_LIGHTER)
PALETTE = G.PALETTE
assert len(PALETTE) == 40 and len(G.PAL_SET) == 40, "v1.1 必须是 40 个互不相同的颜色"

C, new, rect, put, disc, sheet, scale = G.C, G.new, G.rect, G.put, G.disc, G.sheet, G.scale
outline, text, panel, tile_fill = G.outline, G.text, G.panel, G.tile_fill
DARKER, LIGHTER = G.DARKER, G.LIGHTER


def verify(img, name):
    bad_a = bad_c = 0
    data = img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata()
    for p in data:
        if p[3] not in (0, 255):
            bad_a += 1
        elif p[3] == 255 and p[:3] not in G.PAL_SET:
            bad_c += 1
    assert bad_a == 0, f"{name}: {bad_a} 个半透明像素（违反二值 Alpha）"
    assert bad_c == 0, f"{name}: {bad_c} 个像素不在 v1.1 40 色板内"
    return True


FILES = []


def save(img, rel):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    verify(img, rel)
    img.save(path, optimize=True)
    FILES.append(rel)
    return rel


def ellipse_pts(cx, cy, rx, ry):
    pts = set()
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                pts.add((x, y))
    return pts


def paint(img, pts, col):
    for (x, y) in pts:
        put(img, x, y, col)


# ---------------------------------------------------------------------------
# 2. 16x16 顶视角色（朝 +X，4 帧：0 并步 → 1 左腿前 → 2 并步 → 3 右腿前）
#    躯干 = 肩宽 10 px（Y 向 3..12）、前后厚 5 px（X 向 5..9）；头 4x4（6..9）；脸朝 +X（x=10）。
# ---------------------------------------------------------------------------
GAIT = [(1, 1, 0, 0), (3, -2, -2, 2), (1, 1, 0, 0), (-2, 3, 2, -2)]  # 左腿, 右腿, 左臂, 右臂


def _legs(s, ll, rl, legcols):
    """legcols(side, idx_from_body, length) -> 颜色；side 0=左腿(y5-6) 1=右腿(y9-10)。"""
    for side, (leg, y0) in enumerate(((ll, 5), (rl, 9))):
        n = abs(leg)
        for k in range(n):
            x = 10 + k if leg > 0 else 4 - k
            col = legcols(side, k, n)
            if isinstance(col, tuple):
                put(s, x, y0, col[0]); put(s, x, y0 + 1, col[1])
            else:
                rect(s, x, y0, x, y0 + 1, col)


def _torso(s, main, shade, shoulder=None, strap=None):
    rect(s, 5, 4, 9, 11, main); rect(s, 6, 3, 8, 12, main)
    rect(s, 9, 4, 9, 11, shade); rect(s, 6, 12, 8, 12, shade); put(s, 8, 11, shade)
    put(s, 5, 4, LIGHTER[main] if main != "white" else "white")
    if shoulder:  # 背心：肩外沿露肤，中间 1px 肩带
        put(s, 6, 3, shoulder); put(s, 8, 3, shoulder)
        put(s, 6, 12, DARKER[shoulder]); put(s, 8, 12, DARKER[shoulder])
        put(s, 7, 3, strap or main); put(s, 7, 12, shade)


def _arms(s, la, ra, sleeve, skin, tattoo=None):
    for (arm, y) in ((la, 2), (ra, 13)):
        x0, x1 = sorted((7, 7 + arm))
        rect(s, x0, y, x1, y, skin if y == 2 else DARKER[skin])
        put(s, 7, y, sleeve if y == 2 else DARKER[sleeve])
        put(s, 7 + arm, y, LIGHTER[skin] if y == 2 else skin)
    if tattoo:  # 手臂纹身点（左臂靠肩 1 px、右臂前臂 1 px）
        put(s, 6 if la >= 0 else 7, 2, tattoo)
        put(s, 7 + (1 if ra > 0 else 0), 13, tattoo)


def build_jason():
    frames = []
    for (ll, rl, la, ra) in GAIT:
        s = new(16, 16)
        _legs(s, ll, rl, lambda side, k, n: ("slate" if k == n - 1 and n > 1 else
                                             "ochre" if k == 0 else ("tan", "brick")))
        _torso(s, "white", "silver", shoulder="tan")
        _arms(s, la, ra, "tan", "tan", tattoo="teal_d")
        # 反戴棒球帽：帽顶 4x4 深蓝（西北受光），帽檐朝后（-X）伸出 2 px
        rect(s, 6, 6, 9, 9, "navy")
        put(s, 6, 6, "blue"); put(s, 7, 6, "sky"); put(s, 6, 7, "blue"); put(s, 7, 7, "blue")
        put(s, 9, 9, "night"); put(s, 8, 9, "night")
        rect(s, 4, 6, 5, 9, "navy"); put(s, 4, 6, (0, 0, 0, 0)); put(s, 4, 9, (0, 0, 0, 0))  # 后檐（朝 -X）
        put(s, 4, 7, "night"); put(s, 4, 8, "night"); put(s, 5, 9, "night")
        put(s, 8, 7, "silver")                                        # 后扣金属扣（反戴标志）
        # 帽下露出的棕色短发 + 前额/脸
        put(s, 9, 6, "brown"); put(s, 9, 9, "brown")
        put(s, 10, 7, "tan"); put(s, 10, 8, "brick")
        frames.append(outline(s))
    return frames


def _lucia_head(s, earrings=True):
    rect(s, 6, 6, 9, 9, "brown")
    put(s, 7, 6, "brick"); put(s, 6, 7, "brick"); put(s, 8, 7, "brick")   # 发丝高光（西北）
    put(s, 9, 9, "night")
    # 马尾：后脑向 -X 拖出 3 px（2px 粗 → 1px 尾尖），与 Cole 帽檐区分
    rect(s, 4, 7, 5, 8, "brown"); put(s, 5, 7, "brick"); put(s, 3, 8, "brown"); put(s, 3, 7, "night")
    put(s, 4, 8, "night")
    put(s, 10, 7, "tan"); put(s, 10, 8, "brick")
    if earrings:  # 金色圈耳环：头两侧各 1 px
        put(s, 8, 5, "yellow"); put(s, 8, 10, "ochre")


def build_lucia():
    frames = []
    for (ll, rl, la, ra) in GAIT:
        s = new(16, 16)
        _legs(s, ll, rl, lambda side, k, n: ("white" if k == n - 1 and n > 1 else
                                             ("cyan", "sky") if k == 0 else ("cyan", "sky")))
        _torso(s, "white", "silver", shoulder="tan")
        _arms(s, la, ra, "tan", "tan")
        _lucia_head(s)
        frames.append(outline(s))
    return frames


def build_lucia_prison():
    frames = []
    for (ll, rl, la, ra) in GAIT:
        s = new(16, 16)

        def legcol(side, k, n):
            if side == 1 and k == n - 1:
                return ("red_l", "asphalt")       # 右脚踝电子脚镣：黑灰环 + 红灯
            if k == n - 1 and n > 1:
                return "silver"                    # 左脚：灰色便鞋
            return ("orange", "tan")
        _legs(s, ll, rl, legcol)
        # 并步帧右腿只露 1px，该像素即脚镣，因此 4 帧都能看到红灯
        _torso(s, "orange", "tan")
        put(s, 6, 3, "orange"); put(s, 8, 3, "orange")
        rect(s, 6, 4, 6, 4, "yellow")             # 西北受光
        _arms(s, la, ra, "orange", "tan")
        _lucia_head(s, earrings=False)
        frames.append(outline(s))
    return frames


# ---------------------------------------------------------------------------
# 3. 48x48 对话头像（半身肖像，1px ink 外轮廓，西北 315° 光源，零抗锯齿）
# ---------------------------------------------------------------------------
PW = 48


def dither_band(img, y0, y1, a, b, ratio):
    """在 [y0,y1] 行内用有序抖动混合 a/b（ratio=b 的占比，0..1）。"""
    bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    for y in range(y0, y1 + 1):
        for x in range(PW):
            put(img, x, y, b if bayer[y % 4][x % 4] < ratio * 16 else a)


def sky_gradient(img, stops):
    """stops: [(y, color), ...] 纵向渐变，每段之间 4 行抖动过渡。"""
    for i, (y, col) in enumerate(stops):
        y_end = stops[i + 1][0] - 1 if i + 1 < len(stops) else PW - 1
        rect(img, 0, y, PW - 1, y_end, col)
        if i + 1 < len(stops):
            nxt = stops[i + 1][1]
            for j, r in enumerate((0.25, 0.5)):
                dither_band(img, y_end - 1 + j, y_end - 1 + j, col, nxt, r)


def head_shape(cx=23.5, cy=21.0, rx=8.6, ry=11.2):
    pts = ellipse_pts(cx, cy, rx, ry)
    # 下颌收窄：底部 4 行左右各内收
    out = set()
    for (x, y) in pts:
        if y >= cy + ry - 4 and abs(x - cx) > rx - 1.5 - (y - (cy + ry - 4)) * 0.9:
            continue
        out.add((x, y))
    return out


def shade_face(img, pts, cx, cy, rx, ry, base="tan", hi="sand", lo="brick"):
    for (x, y) in pts:
        nx, ny = (x - cx) / rx, (y - cy) / ry
        c = base
        if -nx * 0.75 - ny * 0.55 > 0.55:
            c = hi
        elif nx * 0.85 + ny * 0.35 > 0.62:
            c = lo
        put(img, x, y, c)


def torso(img, skin, top="white", top_shade="silver", neck_lo=36, scoop=38, straps=((14, 18), (29, 33))):
    for y in range(33, PW):
        hw = min(21, 6 + max(0, (y - 33)) * 3)
        for x in range(int(24 - hw), int(24 + hw)):
            put(img, x, y, skin if x < 35 else DARKER[skin])
    # 颈部
    rect(img, 19, 28, 28, 37, skin)
    rect(img, 26, 28, 28, 37, DARKER[skin])
    rect(img, 19, 30, 27, 31, DARKER[skin])           # 下巴投影
    put(img, 19, 32, LIGHTER[skin])
    # 锁骨/肩部受光
    for x in range(8, 18):
        put(img, x, 37 + (18 - x) // 4, LIGHTER[skin]) if x % 2 == 0 else None
    if top is None:
        return
    for y in range(neck_lo, PW):
        for x in range(straps[0][0], straps[1][1] + 1):
            in_strap = straps[0][0] <= x <= straps[0][1] or straps[1][0] <= x <= straps[1][1]
            d = abs(x - 23.5)
            dip = scoop + round(4.5 * max(0.0, 1 - (d / 10.0) ** 2))
            if in_strap or y >= dip:
                put(img, x, y, top if x < 31 else top_shade)
    # 背心布料褶皱
    for y in range(43, PW, 2):
        put(img, 21, y, top_shade)


def eyes(img, y, iris, lash="ink", brow="brown", brow_thick=2, female=False):
    """y = 上眼睑行；4px 宽的眼睛：眼白 / 虹膜 / 瞳孔 / 眼白（瞳孔靠鼻侧），眉毛在 y-3。"""
    for (x0, mirror) in ((18, False), (26, True)):
        xs = [x0, x0 + 1, x0 + 2, x0 + 3]
        for x in xs:
            put(img, x, y, lash)
        row = ["white", iris, "ink", "white"] if not mirror else ["white", "ink", iris, "white"]
        for x, c in zip(xs, row):
            put(img, x, y + 1, c)
        if female:  # 外眼角上挑的睫毛
            put(img, x0 - 1 if not mirror else x0 + 4, y - 1, lash)
        for x in xs:
            put(img, x, y - 3, brow)
        if brow_thick > 1:
            for x in (xs[:-1] if not mirror else xs[1:]):
                put(img, x, y - 2, brow)
        put(img, x0 - 1 if not mirror else x0 + 4, y - 2, brow)


def nose_mouth(img, lip_top="brick", lip_bot=None, mouth_y=29):
    # 鼻梁受光 + 右侧阴影（光源西北）
    for y in range(21, 26):
        put(img, 23, y, "sand")
    for y in range(22, 27):
        put(img, 25, y, "brick")
    put(img, 22, 26, "brick"); put(img, 24, 26, "brick"); put(img, 23, 25, "peach")
    for x in range(21, 27):
        put(img, x, mouth_y, lip_top)
    put(img, 20, mouth_y - 1, "brick") if lip_bot is None else None
    if lip_bot:
        for x in range(22, 26):
            put(img, x, mouth_y + 1, lip_bot)
        put(img, 22, mouth_y + 1, LIGHTER[lip_bot])


def ears(img, skin="tan"):
    rect(img, 14, 19, 15, 25, skin); put(img, 15, 21, DARKER[skin]); put(img, 15, 22, DARKER[skin])
    put(img, 14, 19, LIGHTER[skin])
    rect(img, 32, 19, 33, 25, DARKER[skin]); put(img, 32, 21, DARKER[DARKER[skin]])


def finish_portrait(bg, ch):
    """角色层烘焙 1px ink 外轮廓 → 合成背景 → 1px ink 画框。"""
    out = bg.copy()
    out.alpha_composite(outline(ch))
    for i in range(PW):
        put(out, i, 0, "ink"); put(out, i, PW - 1, "ink"); put(out, 0, i, "ink"); put(out, PW - 1, i, "ink")
    return out


def portrait_jason():
    bg = new(PW, PW)
    sky_gradient(bg, [(0, "magenta_d"), (8, "magenta"), (17, "salmon"), (26, "orange"), (33, "yellow")])
    # 落日（右侧，被海平线截断）
    for (x, y) in ellipse_pts(38, 35, 8, 8):
        if y < 38:
            put(bg, x, y, "sand_l" if (x - 38) ** 2 + (y - 35) ** 2 < 30 else "yellow")
    rect(bg, 0, 38, PW - 1, PW - 1, "teal_d")
    for y in (40, 43, 46):
        for x in range(30, 46, 3):
            put(bg, x + (y % 2), y, "orange")                 # 海面落日倒影
    # 左侧棕榈剪影
    for y in range(14, 38):
        put(bg, 4 + (38 - y) // 8, y, "plum"); put(bg, 5 + (38 - y) // 8, y, "plum")
    for (dx, dy) in ((-5, 2), (-3, 1), (-1, 0), (1, 0), (3, 1), (5, 2), (7, 4), (-6, 4), (0, -2), (2, -1), (-2, -1)):
        put(bg, 7 + dx, 13 + dy, "plum"); put(bg, 7 + dx, 14 + dy, "plum")
    ch = new(PW, PW)
    torso(ch, "tan")
    # 肩部纹身（左肩“降落伞+骷髅”简化为深青/墨点阵，位于画面右侧肩头）
    for (x, y) in ((36, 39), (37, 39), (38, 40), (36, 41), (38, 41), (37, 42), (39, 42), (38, 43), (40, 41)):
        put(ch, x, y, "teal_d")
    put(ch, 37, 40, "ink"); put(ch, 39, 43, "navy")
    for (x, y) in ((9, 41), (10, 42), (8, 43), (10, 44)):
        put(ch, x, y, "teal_d")                                  # 右肩花卉袖纹边缘
    # 银链
    for x in range(19, 29):
        put(ch, x, 37 + (1 if 21 <= x <= 26 else 0), "silver" if x % 2 else "concrete")
    hp = head_shape()
    shade_face(ch, hp, 23.5, 21.0, 8.6, 11.2)
    ears(ch)
    # 浅胡茬：下颌与上唇棋盘点阵
    for (x, y) in hp:
        if y >= 27 and (x + 2 * y) % 3 == 0 and not (21 <= x <= 26 and y == 29):
            put(ch, x, y, "brick")
        if y >= 31 and (x + y) % 2 == 0:
            put(ch, x, y, "brick")
        if y == 27 and 21 <= x <= 26 and x % 2 == 0:
            put(ch, x, y, "brick")
    eyes(ch, 20, "sky", lash="ink", brow="brown", brow_thick=2)
    nose_mouth(ch, lip_top="maroon", mouth_y=29)
    put(ch, 22, 30, "brick"); put(ch, 25, 30, "brick")
    # 棕色短寸：两鬓
    for y in range(14, 20):
        put(ch, 15, y, "brown"); put(ch, 32, y, "night" if y > 16 else "brown")
        put(ch, 16, y, "brown" if y < 17 else ch.getpixel((16, y)))
    # 反戴棒球帽：帽冠（深蓝，西北高光），前额是帽子后部的半圆开口 + 调节扣带
    cap = {(x, y) for (x, y) in ellipse_pts(23.5, 15.0, 10.2, 8.6) if y <= 16}
    for (x, y) in cap:
        nx, ny = (x - 23.5) / 10.2, (y - 15) / 8.6
        c = "navy"
        if -nx * 0.7 - ny * 0.7 > 0.55:
            c = "sky"
        elif -nx * 0.7 - ny * 0.7 > 0.15:
            c = "blue"
        elif nx > 0.6:
            c = "night"
        put(ch, x, y, c)
    for x in range(14, 34):
        put(ch, x, 16, "night" if x > 27 else "navy")           # 帽口沿
    for (x, y) in ellipse_pts(23.5, 16.5, 4.2, 4.8):
        if y <= 15:
            put(ch, x, y, "brown" if (x + y) % 3 else "brick")  # 开口里露出的头发
    for x in range(20, 28):
        put(ch, x, 15, "slate")                                  # 后扣调节带
    put(ch, 22, 15, "silver"); put(ch, 25, 15, "silver")
    # 帽檐朝后：从帽冠右上方（头后）探出的一截深色帽檐
    for x in range(31, 38):
        put(ch, x, 9 + (x - 31) // 3, "night")
        put(ch, x, 10 + (x - 31) // 3, "ink" if x > 33 else "navy")
    put(ch, 23, 6, "blue")                                       # 帽顶纽扣
    return finish_portrait(bg, ch)


def lucia_hair(ch, bun=True):
    hair = {(x, y) for (x, y) in ellipse_pts(23.5, 17.5, 9.8, 10.5) if y <= 15}
    for (x, y) in ellipse_pts(23.5, 17.5, 9.8, 10.5):
        if y > 15 and (x <= 16 or x >= 31) and y <= 21:
            hair.add((x, y))
    for (x, y) in hair:
        nx, ny = (x - 23.5) / 9.8, (y - 17.5) / 10.5
        c = "brown"
        if -nx * 0.7 - ny * 0.7 > 0.62 and (x + y) % 2 == 0:
            c = "brick"                                          # 西北受光：只做点状高光，保持深棕
        elif nx > 0.5 or ny > 0.2 and nx > 0.3:
            c = "night"
        put(ch, x, y, c)
    # 向后梳的发丝线
    for x in (18, 22, 26, 29):
        for y in range(9, 14):
            if (x, y) in hair and (x + y) % 2 == 0:
                put(ch, x, y, "night" if x > 25 else "brown")
    # 发际线（光洁额头，头发全部束起）
    for x in range(17, 31):
        put(ch, x, 14 + (1 if 19 <= x <= 28 else 0), "brown")
    if bun:
        # 高马尾：后脑右上方发束 + 沿右侧颈后垂下的马尾
        for (x, y) in ellipse_pts(31.5, 9.5, 3.2, 3.0):
            put(ch, x, y, "brown" if x < 32 else "night")
        put(ch, 30, 8, "brick"); put(ch, 31, 7, "brick")
        put(ch, 29, 11, "magenta_d"); put(ch, 30, 12, "magenta_d")   # 发圈
        for y in range(11, 37):
            x = 34 + int(1.6 * math.sin((y - 11) / 9.0))
            put(ch, x, y, "brown"); put(ch, x + 1, y, "night")
            if y < 30:
                put(ch, x - 1, y, "brick" if y % 3 == 0 else "brown")


def hoop(ch, cx, top):
    for (x, y) in ((cx - 1, top + 1), (cx - 1, top + 2), (cx, top + 3), (cx + 1, top + 2), (cx + 1, top + 1), (cx, top)):
        put(ch, x, y, "yellow")
    put(ch, cx - 1, top + 1, "sand_l"); put(ch, cx + 1, top + 2, "ochre")


def portrait_lucia():
    bg = new(PW, PW, C("plum"))
    sky_gradient(bg, [(0, "night"), (14, "plum"), (34, "magenta_d")])
    # 背景霓虹：左上洋红横管 + 右侧青绿竖管（光晕用暗阶抖动）
    for x in range(1, 22):
        for y in (6, 11):
            if (x + y) % 2 == 0:
                put(bg, x, y, "magenta_d")
        put(bg, x, 7, "magenta"); put(bg, x, 8, "pink_l"); put(bg, x, 9, "pink_l"); put(bg, x, 10, "magenta")
    for y in range(2, 40):
        for x in (38, 45):
            if (x + y) % 2 == 0:
                put(bg, x, y, "teal_d")
        put(bg, 39, y, "teal"); put(bg, 40, y, "mint"); put(bg, 41, y, "mint"); put(bg, 42, y, "teal")
        put(bg, 43, y, "teal_d") if y % 2 else None
    for (x, y) in ((6, 22), (12, 28), (3, 33), (44, 44)):
        put(bg, x, y, "pink_l")
    ch = new(PW, PW)
    torso(ch, "tan", scoop=39, straps=((15, 18), (29, 32)))
    # 金链（V 形，下坠一颗小吊坠）
    for i, x in enumerate(range(18, 30)):
        y = 36 + min(x - 18, 29 - x) // 2
        put(ch, x, y, "yellow" if i % 2 == 0 else "ochre")
    put(ch, 23, 40, "yellow"); put(ch, 24, 40, "yellow"); put(ch, 23, 41, "ochre")
    hp = head_shape(23.5, 21.5, 8.2, 10.8)
    shade_face(ch, hp, 23.5, 21.5, 8.2, 10.8)
    ears(ch)
    eyes(ch, 20, "brown", lash="ink", brow="brown", brow_thick=1, female=True)
    nose_mouth(ch, lip_top="red", lip_bot="red_l", mouth_y=28)
    put(ch, 20, 28, "maroon"); put(ch, 27, 28, "maroon")
    put(ch, 18, 25, "salmon"); put(ch, 29, 25, "red_l")         # 腮红
    lucia_hair(ch)
    hoop(ch, 14, 26)
    hoop(ch, 33, 26)
    return finish_portrait(bg, ch)


def portrait_lucia_prison():
    bg = new(PW, PW, C("concrete"))
    sky_gradient(bg, [(0, "asphalt_l"), (20, "concrete"), (40, "asphalt_l")])
    for y in (8, 16, 24):                                        # 身高刻度线（嫌犯照）
        for x in range(1, PW - 1):
            put(bg, x, y, "silver" if x % 6 else "steel_l")
    for x0 in (3, 11, 37, 44):                                   # 牢房铁栏
        rect(bg, x0, 0, x0 + 1, PW - 1, "slate"); put(bg, x0, 0, "steel")
        for y in range(0, PW, 2):
            put(bg, x0, y, "steel")
    ch = new(PW, PW)
    torso(ch, "tan", top=None)
    # 橙色囚服：覆盖肩与胸，V 领口
    for y in range(35, PW):
        hw = min(21, 6 + max(0, (y - 33)) * 3)
        for x in range(int(24 - hw), int(24 + hw)):
            v_open = abs(x - 23.5) < (42 - y) * 0.9 and y < 42
            if v_open:
                continue
            c = "orange" if x < 30 else "tan"
            if y == 35 + max(0, (12 - x)) // 3 and x < 16:
                c = "yellow"                                     # 西北受光肩头（单像素棱线）
            put(ch, x, y, c)
    for y in range(35, 43):                                      # 领口翻边
        d = int((42 - y) * 0.9)
        put(ch, int(23.5 - d) - 1, y, "brick"); put(ch, int(23.5 + d) + 1, y, "brick")
    for y in range(43, PW):
        put(ch, 23, y, "brick")                                  # 门襟
    rect(ch, 12, 42, 17, 44, "white"); rect(ch, 13, 43, 16, 43, "ink")  # 胸前编号牌
    put(ch, 14, 43, "white")
    hp = head_shape(23.5, 21.5, 8.2, 10.8)
    shade_face(ch, hp, 23.5, 21.5, 8.2, 10.8)
    ears(ch)
    eyes(ch, 20, "brown", lash="ink", brow="brown", brow_thick=1, female=True)
    nose_mouth(ch, lip_top="brick", lip_bot="tan", mouth_y=28)
    put(ch, 20, 29, "brick"); put(ch, 27, 29, "brick")          # 嘴角微垂（冷峻）
    rect(ch, 18, 22, 21, 22, "tan"); rect(ch, 26, 22, 29, 22, "brick")  # 眼下阴影
    lucia_hair(ch)
    for (x, y) in ((16, 15), (16, 16), (17, 17), (31, 15), (31, 16)):
        put(ch, x, y, "brown")                                   # 散落碎发
    return finish_portrait(bg, ch)


# ---------------------------------------------------------------------------
# 4. Sprite-Stacking 建筑通用工具（水平条状切片，frame 0 = 最底层；layer_offset_y = -1）
#    每层：占地内部填“屋面色”（只有最上层可见），外圈像素按立面（S/E/N/W）着色。
#    西北光：N/W 立面提亮一档、E 立面压暗一档、S 立面保持固有色（0° 时主要可见南立面）。
# ---------------------------------------------------------------------------
def R(x0, y0, x1, y1):
    return {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}


def chamfer(m, k, corners="NW,NE,SW,SE"):
    xs = [p[0] for p in m]; ys = [p[1] for p in m]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    cs = {"NW": (x0, y0), "NE": (x1, y0), "SW": (x0, y1), "SE": (x1, y1)}
    out = set(m)
    for c in corners.split(","):
        cx, cy = cs[c]
        out = {p for p in out if abs(p[0] - cx) + abs(p[1] - cy) >= k}
    return out


def grow(m, d=1):
    out = set(m)
    for (x, y) in m:
        for dx in range(-d, d + 1):
            for dy in range(-d, d + 1):
                out.add((x + dx, y + dy))
    return out


def perim(m):
    res = {}
    for (x, y) in m:
        for f, (dx, dy) in (("S", (0, 1)), ("E", (1, 0)), ("N", (0, -1)), ("W", (-1, 0))):
            if (x + dx, y + dy) not in m:
                res[(x, y)] = f
                break
    return res


def lit(col, face):
    if face in ("N", "W"):
        return LIGHTER[col]
    if face == "E":
        return DARKER[col]
    return col


def slab(img, m, roof, wall, light=True, ring_only=False):
    """在 img 上画一层：m=占地像素集；roof=内部色；wall=色名或 fn(face, t, x, y)->色名/None。"""
    pm = perim(m)
    if not ring_only:
        for (x, y) in m:
            if (x, y) not in pm and roof:
                put(img, x, y, roof)
    for (x, y), f in pm.items():
        t = x if f in "NS" else y
        c = wall(f, t, x, y) if callable(wall) else wall
        if c is None:
            c = roof
        if c is None:
            continue
        put(img, x, y, lit(c, f) if light else c)
    return img


def windows(base, glass, period, on, door=None):
    def fn(f, t, x, y):
        if door and f == "S" and door[0] <= t <= door[1]:
            return door[2]
        return glass if (t % period) in on else base
    return fn


def heart_pts(cx, cy, s):
    pts = set()
    for y in range(int(cy - s), int(cy + s) + 1):
        for x in range(int(cx - s) - 1, int(cx + s) + 2):
            u = (x - cx) / s * 1.25
            v = -(y - cy) / s * 1.25 + 0.25
            if (u * u + v * v - 1) ** 3 - u * u * v ** 3 <= 0:
                pts.add((x, y))
    return pts


def build_art_deco_pink():
    W = H = 48
    m = chamfer(R(5, 6, 42, 41), 3)
    fin = R(22, 42, 25, 42)                    # 南立面中央 Art Deco 竖向装饰鳍（外挑 1px）
    m2 = chamfer(R(11, 11, 36, 35), 2)         # 阶梯顶第二级
    m3 = chamfer(R(17, 16, 30, 29), 2)         # 阶梯顶第三级（灯塔）
    L = []
    s = new(W, H); slab(s, grow(m), "slate", "asphalt"); L.append(s)                  # 0 地基
    for i in (1, 2):                                                                      # 1-2 一楼橱窗
        s = new(W, H)
        slab(s, m, "silver", windows("pink_l", "navy" if i == 1 else "cyan", 5, (1, 2, 3),
                                     door=(21, 26, "teal_d" if i == 1 else "teal")))
        L.append(s)
    s = new(W, H); slab(s, m | R(9, 42, 38, 42), "silver",                               # 3 洋红霓虹招牌条
                        lambda f, t, x, y: "pink_l" if (t % 3 == 0) else "magenta", light=False); L.append(s)
    for i in range(4, 13):                                                                 # 4-12 三层客房
        sub = (i - 4) % 3
        s = new(W, H)
        if sub == 0:
            slab(s, m | fin, "silver", "white")                                           # 眉檐遮阳板
        else:
            gl = "navy" if sub == 1 else "blue"
            def fn(f, t, x, y, gl=gl, sub=sub):
                if f == "S" and 22 <= t <= 25:
                    return "white"
                if t % 6 in (2, 3):
                    return "cyan" if (sub == 2 and t % 6 == 2) else gl
                return "pink_l"
            slab(s, m | fin, "silver", fn)
        L.append(s)
    # 12 层屋面细节：通风口
    for (x, y) in ((8, 9), (9, 9), (37, 37), (38, 37), (8, 37)):
        put(L[12], x, y, "concrete")
    s = new(W, H); slab(s, m, None, "white", ring_only=True)                              # 13 女儿墙（2px：白压顶 + 粉内圈）
    inner = {p for p in m if p not in perim(m)}
    slab(s, inner, None, "pink_l", ring_only=True, light=False)
    slab(s, m2, None, lambda f, t, x, y: "pink_l", ring_only=False); L.append(s)
    s = new(W, H); slab(s, m2, "silver", "magenta", light=False); L.append(s)            # 14 霓虹腰线
    s = new(W, H); slab(s, m2, "pink_l", "pink_l")                                       # 15 二级屋面（粉）
    for (x, y) in perim({p for p in m2 if p not in perim(m2)}):
        put(s, x, y, "white")
    slab(s, m3, None, "pink_l"); L.append(s)
    s = new(W, H); slab(s, m3, "pink_l", lambda f, t, x, y: "white" if t % 3 == 0 else "pink_l"); L.append(s)  # 16
    s = new(W, H); slab(s, m3, "white", "white")                                          # 17 顶冠 + 洋红灯
    rect(s, 23, 22, 24, 23, "magenta"); put(s, 23, 22, "pink_l"); L.append(s)
    return L


def build_art_deco_mint():
    W = H = 48
    m = chamfer(chamfer(R(6, 5, 41, 42), 6, "SE"), 3, "NW,NE,SW")
    blade = R(9, 43, 11, 43)                   # 南立面竖向霓虹灯箱（外挑 1px）
    tower = R(30, 27, 37, 35)
    L = []
    s = new(W, H); slab(s, grow(m), "slate", "asphalt"); L.append(s)                     # 0
    for i in (1, 2):                                                                        # 1-2 奶油白首层
        s = new(W, H)
        slab(s, m, "sand_l", windows("sand_l", "teal_d" if i == 1 else "mint", 4, (1, 2),
                                     door=(22, 26, "navy" if i == 1 else "teal")))
        L.append(s)
    s = new(W, H); slab(s, m, "sand_l", lambda f, t, x, y: "mint" if t % 3 == 0 else "teal", light=False)
    L.append(s)                                                                             # 3 青绿霓虹带
    for i in range(4, 12):                                                                 # 4-11 薄荷 / 奶油条纹
        sub = (i - 4) % 4
        s = new(W, H)
        if sub == 0:
            slab(s, m, "sand_l", "white")
        elif sub in (1, 2):
            gl = "navy" if sub == 1 else "blue"
            slab(s, m, "sand_l", lambda f, t, x, y, gl=gl: gl if t % 5 in (1, 2) else "mint")
        else:
            slab(s, m, "sand_l", "sand_l")
        if i <= 11:
            slab(s, blade, None, lambda f, t, x, y, i=i: "mint" if i % 2 else "teal", light=False)
        L.append(s)
    # 11 层屋顶：木甲板 + 泳池
    roof = L[11]
    for (x, y) in R(10, 9, 27, 22):
        put(roof, x, y, "white")
    for (x, y) in R(11, 10, 26, 21):
        put(roof, x, y, "teal")
    for (x, y) in R(11, 10, 26, 10) | R(11, 10, 11, 21):
        put(roof, x, y, "teal_d")                                                         # 池壁内阴影（西北）
    for (x, y) in ((15, 14), (16, 14), (21, 17), (22, 17), (19, 12), (24, 19), (13, 19), (14, 19)):
        put(roof, x, y, "mint")                                                           # 波光
    put(roof, 26, 15, "silver"); put(roof, 26, 16, "silver")                              # 扶梯
    for y in range(25, 40, 3):
        for x in range(9, 29):
            put(roof, x, y, "sand")                                                       # 甲板缝
    s = new(W, H); slab(s, m, None, "mint", ring_only=True)                               # 12 薄荷女儿墙 + 躺椅
    for x0 in (30, 34):
        for (x, y) in R(x0, 10, x0 + 2, 15):
            put(s, x, y, "pink_l" if (y % 2 == 0) else "white")
        rect(s, x0, 10, x0 + 2, 10, "magenta")                                            # 靠背
    slab(s, tower, "mint", "mint"); L.append(s)
    for i in (13, 14):                                                                     # 13-14 楼梯间
        s = new(W, H); slab(s, tower, "mint", "mint" if i == 13 else "white"); L.append(s)
    s = new(W, H); slab(s, tower, "sand_l", "teal", light=False)                          # 15 顶 + 青绿霓虹
    rect(s, 32, 29, 35, 29, "teal"); rect(s, 32, 30, 35, 30, "mint"); L.append(s)
    return L


def build_art_deco_cream():
    W, H = 48, 32
    m = chamfer(R(3, 4, 44, 26), 2)
    awn3 = R(4, 27, 43, 29)
    awn1 = R(4, 27, 43, 27)
    crest = R(18, 23, 29, 26)
    L = []
    s = new(W, H); slab(s, grow(m), "slate", "asphalt"); L.append(s)                     # 0
    for i in (1, 2, 3):                                                                    # 1-3 临街商铺
        gl = {1: "navy", 2: "blue", 3: "cyan"}[i]
        def fn(f, t, x, y, gl=gl, i=i):
            if f == "S" and 22 <= t <= 25:
                return "brick" if i < 3 else "salmon"
            if t in (3, 4, 43, 44) or (f in "EW"):
                return "salmon"                                                           # 珊瑚红边柱
            return gl if t % 7 in (1, 2, 3, 4) else "sand_l"
        s = new(W, H); slab(s, m, "silver", fn); L.append(s)
    for i, awn in ((4, awn3), (5, awn1)):                                                  # 4-5 遮阳棚（外挑 3px → 1px）
        s = new(W, H); slab(s, m, "silver", "sand_l")
        for (x, y) in awn:
            put(s, x, y, "salmon" if (x // 2) % 2 == 0 else "white")
            if y == max(p[1] for p in awn):
                put(s, x, y, "red_l" if (x // 2) % 2 == 0 else "silver")
        L.append(s)
    s = new(W, H); slab(s, m, "silver", "salmon", light=False); L.append(s)              # 6 珊瑚腰线
    for i in range(7, 11):                                                                 # 7-10 二楼
        s = new(W, H)
        gl = "navy" if i in (8,) else "blue" if i == 9 else None
        slab(s, m, "silver", (lambda f, t, x, y, gl=gl: gl if gl and t % 6 in (2, 3) else "sand_l"))
        L.append(s)
    s = new(W, H); slab(s, grow(m), "silver", "salmon", light=False)                      # 11 檐口（外挑 1px）
    for (x, y) in R(8, 8, 13, 11) | R(32, 9, 36, 12):
        put(s, x, y, "concrete")                                                          # 空调底座
    L.append(s)
    s = new(W, H); slab(s, m, None, "sand_l", ring_only=True)                             # 12 女儿墙 + 空调 + 山花
    for (x0, y0) in ((8, 8), (32, 9)):
        rect(s, x0, y0, x0 + 4, y0 + 2, "silver"); rect(s, x0 + 1, y0 + 1, x0 + 3, y0 + 1, "asphalt")
    slab(s, crest, "sand_l", "sand_l"); L.append(s)
    s = new(W, H); slab(s, m, None, "salmon", ring_only=True, light=False)                # 13 压顶 + 山花顶
    slab(s, crest, "salmon", "salmon", light=False)
    rect(s, 22, 24, 25, 24, "sand_l"); L.append(s)
    return L


# ---- 原创 IP 去敏（06_original_ip_rename.md §2.2 / §7.1）：招牌图形工具 ----
MINI_FONT = {  # 3x5 像素字（招牌 / 门楣用），'#' = 笔画
    "A": ["###", "#.#", "###", "#.#", "#.#"], "B": ["##.", "#.#", "##.", "#.#", "##."],
    "C": ["###", "#..", "#..", "#..", "###"], "D": ["##.", "#.#", "#.#", "#.#", "##."],
    "E": ["###", "#..", "##.", "#..", "###"], "F": ["###", "#..", "##.", "#..", "#.."],
    "G": ["###", "#..", "#.#", "#.#", "###"], "H": ["#.#", "#.#", "###", "#.#", "#.#"],
    "I": ["###", ".#.", ".#.", ".#.", "###"], "K": ["#.#", "#.#", "##.", "#.#", "#.#"],
    "L": ["#..", "#..", "#..", "#..", "###"], "M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"],
    "N": ["#..#", "##.#", "#.##", "#..#", "#..#"], "O": ["###", "#.#", "#.#", "#.#", "###"],
    "P": ["###", "#.#", "###", "#..", "#.."], "R": ["##.", "#.#", "##.", "#.#", "#.#"],
    "S": ["###", "#..", "###", "..#", "###"], "T": ["###", ".#.", ".#.", ".#.", ".#."],
    "U": ["#.#", "#.#", "#.#", "#.#", "###"], "V": ["#.#", "#.#", "#.#", "#.#", ".#."],
    "W": ["#...#", "#...#", "#.#.#", "##.##", "#...#"], "Y": ["#.#", "#.#", ".#.", ".#.", ".#."],
    "X": ["#.#", "#.#", ".#.", "#.#", "#.#"], "Z": ["###", "..#", ".#.", "#..", "###"],
    ".": ["...", "...", "...", "...", ".#."], "-": ["...", "...", "###", "...", "..."],
    " ": ["...", "...", "...", "...", "..."], "'": [".#.", ".#.", "...", "...", "..."],
    "7": ["###", "..#", ".#.", ".#.", ".#."], "Q": ["###", "#.#", "#.#", "###", "..#"],
    "J": ["..#", "..#", "..#", "#.#", "###"],
}


def mini_text_pts(s, x0, y0, gap=1):
    """返回 3x5 像素字（M/N/W 为 4~5 宽）的像素集合（左上角 x0,y0）。"""
    pts = set()
    x = x0
    for ch in s.upper():
        g = MINI_FONT[ch]
        for yy, row in enumerate(g):
            for xx, c in enumerate(row):
                if c == "#":
                    pts.add((x + xx, y0 + yy))
        x += len(g[0]) + gap
    return pts


def mini_text_w(s, gap=1):
    return sum(len(MINI_FONT[ch][0]) for ch in s.upper()) + gap * (len(s) - 1)


def bitmap_pts(rows, x0, y0, ch="#"):
    return {(x0 + x, y0 + y) for y, r in enumerate(rows) for x, c in enumerate(r) if c in ch}


ESCUDO_SHIELD = [  # O = ochre 描边，Y = yellow 金面，W = white 十字星
    "OOOOOOO",
    "OYYYYYO",
    "OYYWYYO",
    "OYWWWYO",
    "OYYWYYO",
    ".OYYYO.",
    "..OYO..",
    "...O...",
]
ACE_GLYPH = [  # 扑克 “A”（2px 粗笔画，9x11）
    "...###...",
    "..##.##..",
    "..##.##..",
    ".##...##.",
    ".##...##.",
    ".##...##.",
    "#########",
    "##.....##",
    "##.....##",
    "##.....##",
    "##.....##",
]
ACE_CROWN = [  # 小皇冠（9x5），R = 红宝石
    "#...#...#",
    "##.###.##",
    "#########",
    "#R##R##R#",
    "#########",
]


def build_sinfrontera_bank():
    """Escudo National Bank（金盾国民银行）· 内部 ID sinfrontera_bank 保留（06 §0 L3）。
    门楣：柱廊前悬挑 5 层石匾，南立面逐层写出 3x5 金字 `ESCUDO`；屋顶：直升机坪旁金色盾徽。"""
    W, H = 64, 48
    m = R(4, 6, 59, 41)
    body = R(7, 9, 56, 37)
    cols_x = [x for x in range(8, 56, 6)]
    colS = set().union(*[R(x, 38, x + 1, 40) for x in cols_x])
    colN = set().union(*[R(x, 7, x + 1, 8) for x in cols_x])
    up = R(13, 13, 50, 34)
    word = "ESCUDO"
    tw_ = mini_text_w(word)                     # 23
    px0 = 32 - (tw_ + 4) // 2                  # 石匾左缘
    plaque = R(px0, 40, px0 + tw_ + 3, 41)      # 与额枋南缘齐平（y=41）
    tx0 = px0 + 2
    glyph = mini_text_pts(word, tx0, 0)
    L = []
    s = new(W, H); slab(s, grow(m, 2), "concrete", "asphalt_l"); L.append(s)             # 0 台阶 1
    s = new(W, H); slab(s, grow(m, 1), "silver", "concrete"); L.append(s)                # 1 台阶 2
    for i in range(2, 13):                                                                 # 2-12 柱廊 + 深蓝玻璃
        s = new(W, H)
        slab(s, body, "steel", lambda f, t, x, y, i=i: ("sky" if (t + i) % 7 == 0 else "navy") if f in "SN" else
             ("blue" if t % 4 == 0 else "navy"))
        if i <= 7:                                                                         # 中央大门（金框）
            for x in range(28, 36):
                put(s, x, 37, "ink" if i < 7 else "yellow")
            put(s, 27, 37, "yellow"); put(s, 36, 37, "yellow")
        cap = i in (2, 12)
        for (x, y) in colS | colN:
            c = "silver" if cap else ("white" if x % 6 == 2 else "silver")
            put(s, x, y, c)
        if i == 7:                                                                         # 石匾底沿（赭金）
            slab(s, plaque, "ochre", "ochre", light=False)
        if 8 <= i <= 12:                                                                   # ESCUDO 金字石匾
            row = 12 - i                                                                   # 第 12 层 = 字顶行
            def face(f, t, x, y, row=row):
                if f != "S":
                    return "ochre"
                if x in (px0, px0 + tw_ + 3):
                    return "ochre"
                return "yellow" if (x, row) in glyph else "navy"
            slab(s, plaque, "navy" if i < 12 else "ochre", face, light=False)
        L.append(s)
    s = new(W, H); slab(s, m, "silver", "white"); L.append(s)                            # 13 额枋
    s = new(W, H); slab(s, m, "silver", lambda f, t, x, y: "yellow" if t % 4 else "ochre", light=False)
    L.append(s)                                                                             # 14 金色檐口
    for i in range(15, 19):                                                                # 15-18 退台玻璃上层
        s = new(W, H)
        slab(s, up, "steel", lambda f, t, x, y, i=i: "sky" if t % 5 == 0 else ("blue" if i == 17 else "navy"))
        L.append(s)
    s = new(W, H); slab(s, up, "steel", "steel_l")                                       # 19 屋顶直升机坪 + 盾徽
    for (x, y) in ellipse_pts(31.5, 23.5, 8.5, 8.5):
        put(s, x, y, "ochre")
    for (x, y) in ellipse_pts(31.5, 23.5, 7.2, 7.2):
        put(s, x, y, "asphalt")
    for (x, y) in R(28, 19, 29, 28) | R(34, 19, 35, 28) | R(30, 23, 33, 24):
        put(s, x, y, "white")
    for ch, col in (("O", "ochre"), ("Y", "yellow"), ("W", "white")):
        for (x, y) in bitmap_pts(ESCUDO_SHIELD, 42, 15, ch):
            put(s, x, y, col)
    for (x, y) in ((15, 15), (16, 15), (47, 32), (48, 32), (15, 32)):
        put(s, x, y, "red_l")                                                             # 屋顶航空障碍灯
    L.append(s)
    return L


def build_jack_of_hearts():
    """The Velvet Ace（丝绒王牌俱乐部）· 内部 ID jack_of_hearts 保留（06 §0 L3）。
    屋顶招牌 = 霓虹扑克牌：洋红 “A”（描青色灯管）+ 金色小皇冠，青白跑马灯边框；无红心、无文字。"""
    W = H = 48
    m = chamfer(R(5, 5, 42, 42), 3)
    marquee = R(15, 43, 32, 45)
    card = chamfer(R(14, 11, 33, 36), 2)
    cp = perim(card)
    ace = bitmap_pts(ACE_GLYPH, 19, 21)
    ace_ring = {p for p in grow(ace) if p not in ace}
    crown = bitmap_pts(ACE_CROWN, 19, 14)
    jewels = bitmap_pts(ACE_CROWN, 19, 14, "R")
    L = []
    s = new(W, H); slab(s, grow(m), "night", "slate"); L.append(s)                       # 0
    for i in (1, 2):                                                                        # 1-2 入口
        s = new(W, H)
        slab(s, m, "slate", windows("plum", "magenta_d", 6, (2,), door=(19, 28, "ink" if i == 1 else "magenta_d")))
        L.append(s)
    s = new(W, H); slab(s, m, "slate", lambda f, t, x, y: "pink_l" if t % 4 == 0 else "magenta", light=False)
    for (x, y) in marquee:                                                                 # 3 霓虹带 + 入口雨棚灯箱
        put(s, x, y, "pink_l" if (x + y) % 2 == 0 else "magenta")
    for x in range(15, 33):
        put(s, x, 45, "magenta_d")
    L.append(s)
    for i in range(4, 10):                                                                 # 4-9 深紫外墙 + 竖肋
        s = new(W, H)
        slab(s, m, "slate", lambda f, t, x, y: "plum" if t % 4 == 1 else "violet")
        L.append(s)
    s = new(W, H); slab(s, m, "slate", lambda f, t, x, y: "pink_l" if t % 5 == 0 else "magenta", light=False)
    L.append(s)                                                                             # 10 顶部霓虹带
    s = new(W, H); slab(s, m, None, "plum", ring_only=True)                               # 11 女儿墙 + 牌座
    slab(s, card, "ink", "night", light=False); L.append(s)
    s = new(W, H); slab(s, card, "magenta_d", lambda f, t, x, y: "cyan" if t % 3 == 0 else "magenta_d", light=False)
    L.append(s)                                                                             # 12 扑克牌招牌侧面（青色灯点）
    s = new(W, H)                                                                           # 13 扑克牌顶面：A + 皇冠
    for (x, y) in card:
        if (x, y) in cp:
            c = "cyan" if (x + y) % 2 == 0 else "white"                                   # 跑马灯边框
        else:
            c = "night"
        put(s, x, y, c)
    for (x, y) in ace_ring:
        if (x, y) in card and (x, y) not in cp:
            put(s, x, y, "cyan")                                                          # 青色灯管描边
    for (x, y) in ace:
        put(s, x, y, "pink_l" if y <= 22 else "magenta")                                  # 洋红 A（顶端高光）
    for (x, y) in crown:
        put(s, x, y, "ochre" if y == 18 else "yellow")
    for (x, y) in jewels:
        put(s, x, y, "red_l")
    L.append(s)
    return L


def build_fleeca_bank():
    """Sunbelt Savings（阳光带储蓄）· 内部 ID fleeca_bank 保留（06 §0 L3）。
    品牌色：珊瑚橙 salmon + 奶油白 sand_l；招牌带珊瑚/奶油条纹 + 落日圆点；屋顶奶油色招牌面板 + 半落日条纹图形。
    不再使用任何绿色（玻璃改冷蓝）。"""
    W, H = 48, 32
    m = R(4, 4, 43, 25)
    portico = R(14, 26, 33, 29)
    pr = perim(portico)
    sun = {(x, y) for (x, y) in ellipse_pts(23.5, 17.0, 8.0, 7.6) if y <= 16}
    L = []
    s = new(W, H); slab(s, grow(m), "slate", "asphalt"); slab(s, portico, "silver", "concrete"); L.append(s)  # 0
    for i in range(1, 5):                                                                   # 1-4 首层 + 玻璃门廊
        s = new(W, H)
        slab(s, m, "sand_l", windows("white", "navy" if i < 3 else "cyan", 5, (1, 2, 3)))
        for (x, y) in pr:
            if y == 26:
                continue
            post = x in (14, 15, 32, 33) and y == 29
            put(s, x, y, "salmon" if post else ("sky" if i < 4 else "cyan"))
        L.append(s)
    s = new(W, H); slab(s, m, "sand_l", "white"); slab(s, grow(portico, 0) | R(13, 26, 34, 30), "sand_l", "salmon")
    L.append(s)                                                                             # 5 门廊顶（珊瑚边）
    s = new(W, H); slab(s, m, "sand_l", lambda f, t, x, y: ("sand_l" if t % 6 == 0 else "salmon"), light=False)
    rect(s, 18, 25, 29, 25, "orange"); rect(s, 22, 25, 25, 25, "yellow"); L.append(s)   # 6 珊瑚招牌带 + 落日点
    for i in range(7, 10):                                                                  # 7-9 二层
        s = new(W, H)
        slab(s, m, "sand_l", windows("white", "navy" if i == 8 else "sky", 5, (2, 3)) if i in (8, 9)
             else "white")
        L.append(s)
    for (x, y) in R(7, 13, 40, 16):
        put(L[9], x, y, "salmon")
    s = new(W, H); slab(s, m, None, "sand_l", ring_only=True)                             # 10 女儿墙 + 屋顶半落日招牌
    for (x, y) in R(6, 8, 41, 18):
        edge = x in (6, 41) or y in (8, 18)
        put(s, x, y, "salmon" if edge else "sand_l")
    for (x, y) in sun:
        if y in (13, 15):
            continue                                                                       # 80 年代落日切条
        put(s, x, y, "yellow" if y <= 11 else ("orange" if y <= 14 else "red_l"))
    for x in range(8, 40):
        put(s, x, 17, "salmon")                                                          # 海平线
    L.append(s)
    s = new(W, H)                                                                           # 11 空调 + 天线
    for (x0, y0) in ((8, 4), (34, 20)):
        rect(s, x0, y0, x0 + 4, y0 + 3, "silver"); put(s, x0 + 2, y0 + 1, "asphalt"); put(s, x0 + 2, y0 + 2, "asphalt")
    put(s, 39, 6, "white"); put(s, 39, 7, "red_l")
    L.append(s)
    return L


def build_palm():
    W = H = 32
    L = []
    pos = []
    for i in range(11):
        cx = 14 + round(4 * (i / 10) ** 1.6)
        cy = 15 + round(1.5 * (i / 10) ** 2)
        pos.append((cx, cy))
    for i, (cx, cy) in enumerate(pos):
        s = new(W, H)
        if i == 0:
            rect(s, cx - 1, cy - 1, cx + 2, cy + 2, "brown")                               # 根部
        band = i % 3 == 0
        rect(s, cx, cy, cx + 1, cy + 1, "brown" if band else "brick")
        put(s, cx, cy, "tan" if not band else "brick")                                    # 西北受光
        L.append(s)
    tx, ty = pos[-1][0] + 0.5, pos[-1][1] + 0.5
    angles = [i * (360 / 7) + 12 for i in range(7)]
    for li, (r0, r1) in enumerate(((7, 13), (3, 9), (0, 5))):
        s = new(W, H)
        for a in angles:
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            r = r0
            while r <= r1:
                x, y = tx + ca * r, ty + sa * r
                put(s, int(math.floor(x)), int(math.floor(y)), "grass")
                if r < r1 - 0.5 and r > 1:
                    px, py = -sa, ca
                    for side in (-1, 1):
                        xx, yy = int(math.floor(x + px * side)), int(math.floor(y + py * side))
                        nw = (px * side + py * side) < 0
                        put(s, xx, yy, "lime" if nw else "green")
                r += 0.5
            if li == 0:
                put(s, int(math.floor(tx + ca * (r1 + 0.6))), int(math.floor(ty + sa * (r1 + 0.6))), "forest")
        if li == 2:
            for (dx, dy) in ((-1, 1), (1, 1), (0, -1)):
                put(s, int(tx) + dx, int(ty) + dy, "brown")                                # 椰子
            put(s, int(tx), int(ty), "lime")
        L.append(s)
    return L


def build_cell_tower():
    W = H = 24
    L = []
    s = new(W, H); slab(s, R(2, 2, 21, 21), "concrete", "asphalt_l")                     # 0 水泥基座 + 机柜
    rect(s, 16, 4, 19, 6, "silver"); put(s, 17, 5, "lime")
    L.append(s)
    for i in range(1, 18):
        s = new(W, H)
        h = max(2, round(8 - i * 0.34))
        lo, hi = 12 - h, 11 + h
        band = "red_l" if ((i - 1) // 3) % 2 == 0 else "white"
        legs = R(lo, lo, lo + 1, lo + 1) | R(hi - 1, lo, hi, lo + 1) | R(lo, hi - 1, lo + 1, hi) | R(hi - 1, hi - 1, hi, hi)
        if i % 3 == 0:
            ring = perim(R(lo, lo, hi, hi))
            for (x, y), f in ring.items():
                put(s, x, y, lit("red" if band == "red_l" else "silver", f))
            for k in range(0, hi - lo + 1):                                                 # X 形斜撑
                put(s, lo + k, lo + k, "concrete"); put(s, hi - k, lo + k, "concrete")
        for (x, y) in legs:
            f = "W" if x <= lo + 1 and y <= lo + 1 else ("E" if x >= hi - 1 else "S")
            put(s, x, y, lit(band, f) if band != "white" else ("white" if f != "E" else "silver"))
        if i in (14, 15, 16):                                                               # 面板天线
            for (x0, y0, x1, y1) in ((10, 6, 13, 7), (16, 10, 17, 13), (6, 15, 7, 16), (10, 16, 13, 17)):
                rect(s, x0, y0, x1, y1, "silver" if i < 16 else "white")
        L.append(s)
    s = new(W, H); rect(s, 11, 11, 12, 12, "silver"); L.append(s)                        # 18 桅杆
    s = new(W, H); rect(s, 11, 11, 12, 12, "red_l"); put(s, 11, 11, "salmon"); L.append(s)  # 19 顶部红灯
    return L


BUILDINGS = [
    # key, 构建函数, 单层尺寸, 碰撞, 标签, 切片说明
    ("art_deco_pink", build_art_deco_pink, (48, 48), {"type": "polygon_chamfer", "rect": [38, 36], "chamfer": 3},
     "ART DECO PINK", "0 地基 → 1-2 橱窗/青绿门 → 3 洋红霓虹招牌条 → 4-12 三层客房(眉檐+竖鳍) → 13 女儿墙/二级 → 14 霓虹腰线 → 15-16 三级塔 → 17 顶冠洋红灯"),
    ("art_deco_mint", build_art_deco_mint, (48, 48), {"type": "polygon_chamfer", "rect": [36, 38], "chamfer": 6},
     "ART DECO MINT", "0 地基 → 1-2 奶油首层 → 3 青绿霓虹带 → 4-11 薄荷/奶油条纹+竖霓虹灯箱 → 11 屋顶泳池甲板 → 12 女儿墙+躺椅 → 13-15 楼梯间+青绿霓虹"),
    ("art_deco_cream", build_art_deco_cream, (48, 32), {"type": "rectangle", "size": [42, 23]},
     "ART DECO CREAM", "0 地基 → 1-3 临街橱窗/珊瑚边柱 → 4-5 珊瑚白条纹遮阳棚(外挑3→1px) → 6 珊瑚腰线 → 7-10 二楼 → 11 檐口 → 12-13 女儿墙/空调/山花"),
    ("sinfrontera_bank", build_sinfrontera_bank, (64, 48), {"type": "rectangle", "size": [56, 36]},
     "ESCUDO NATL BANK", "Escudo National Bank 金盾国民银行：0-1 石材台阶 → 2-12 石柱廊+深蓝玻璃+金框大门 → 7-12 柱廊前悬挑石匾（南立面 3x5 金字 ESCUDO）→ 13 额枋 → 14 金色檐口 → 15-18 退台玻璃 → 19 直升机坪 H + 金色盾徽"),
    ("jack_of_hearts", build_jack_of_hearts, (48, 48), {"type": "polygon_chamfer", "rect": [38, 38], "chamfer": 3},
     "THE VELVET ACE", "The Velvet Ace 丝绒王牌俱乐部：0 地基 → 1-2 入口 → 3 洋红霓虹带+雨棚灯箱 → 4-9 深紫外墙竖肋 → 10 顶部霓虹 → 11-13 屋顶霓虹扑克牌招牌（洋红 A 描青色灯管 + 金色小皇冠 + 青白跑马灯边框）"),
    ("fleeca_bank", build_fleeca_bank, (48, 32), {"type": "rectangle", "size": [40, 22]},
     "SUNBELT SAVINGS", "Sunbelt Savings 阳光带储蓄：0 地基 → 1-4 奶油白首层+冷蓝玻璃门廊（珊瑚门柱）→ 5 门廊顶 → 6 珊瑚橙/奶油白招牌带+落日点 → 7-9 二层 → 10 屋顶奶油招牌面板+半落日条纹 → 11 空调/天线"),
]
PROPS = [
    ("palm_tree", build_palm, (32, 32), {"type": "circle", "radius": 2}, "PALM TREE",
     "0-10 微弯树干(朝东南弯，每 3 层一圈深色节) → 11-13 星形树冠(外圈下垂叶尖 → 中圈 → 内圈+椰子)"),
    ("cell_tower", build_cell_tower, (24, 24), {"type": "rectangle", "size": [16, 16]}, "CELL TOWER",
     "0 水泥基座+机柜 → 1-17 收分红白铁塔(每 3 层 X 斜撑) → 14-16 面板天线 → 18 桅杆 → 19 红色障碍灯"),
]


def collision_for(key, size, col):
    w, h = size
    if col["type"] == "circle":
        return {"shape": "CircleShape2D", "type": "circle", "radius": col["radius"], "offset": [0, 0]}
    if col["type"] == "rectangle":
        return {"shape": "RectangleShape2D", "type": "rectangle", "size": col["size"], "offset": [0, 0]}
    rw, rh = col["rect"]; k = col["chamfer"]
    x0, y0, x1, y1 = -rw // 2, -rh // 2, rw // 2, rh // 2
    pts = [[x0 + k, y0], [x1 - k, y0], [x1, y0 + k], [x1, y1 - k], [x1 - k, y1], [x0 + k, y1], [x0, y1 - k], [x0, y0 + k]]
    return {"shape": "ConvexPolygonShape2D", "type": "polygon", "points": pts, "size": [rw, rh],
            "note": f"{rw}x{rh} 占地，四角切角 {k}px"}


# ---------------------------------------------------------------------------
# 5. 科奇纳岛海滩瓦片集（16x16，8 列 x 3 行 = 24 块）
# ---------------------------------------------------------------------------
TS = 16
BEACH_TILES = [
    "sand_dry", "sand_shells", "sand_footprints", "sand_towel", "sand_wet", "sand_dry_wet_e", "foam_e", "foam_w",
    "foam_n", "foam_s", "shallow", "shallow_ripple", "shallow_deep_e", "deep", "deep_wave", "promenade",
    "boardwalk_h", "boardwalk_v", "boardwalk_cross", "boardwalk_corner_ne", "boardwalk_corner_nw",
    "boardwalk_corner_se", "boardwalk_corner_sw", "promenade_palm",
]
BEACH_DESC = {
    "sand_dry": ("干沙滩（基础，颗粒噪点）", "SAND", 9),
    "sand_shells": ("干沙滩 + 贝壳/海星点缀", "SAND", 9),
    "sand_footprints": ("干沙滩 + 脚印（随机点缀）", "SAND", 9),
    "sand_towel": ("干沙滩 + 洋红/青绿条纹沙滩巾（装饰）", "SAND", 9),
    "sand_wet": ("湿沙滩（基础）", "SAND", 9),
    "sand_dry_wet_e": ("干→湿沙过渡（湿沙在东）", "SAND", 9),
    "foam_e": ("海岸白沫·海在东（西侧湿沙）", "SAND", 9),
    "foam_w": ("海岸白沫·海在西（东侧湿沙）", "SAND", 9),
    "foam_n": ("海岸白沫·海在北（南侧湿沙）", "SAND", 9),
    "foam_s": ("海岸白沫·海在南（北侧湿沙）", "SAND", 9),
    "shallow": ("青绿浅海（基础）", "WATER", 2),
    "shallow_ripple": ("青绿浅海 + 波光", "WATER", 2),
    "shallow_deep_e": ("浅海→深海过渡（深海在东）", "WATER", 2),
    "deep": ("深海（基础）", "WATER", 2),
    "deep_wave": ("深海 + 白浪", "WATER", 2),
    "promenade": ("海滨大道粉彩方砖（奶油/珊瑚）", "SIDEWALK", 5),
    "boardwalk_h": ("木栈道·横向（东西走向，南北侧护木）", "BOARDWALK", 10),
    "boardwalk_v": ("木栈道·纵向（南北走向，东西侧护木）", "BOARDWALK", 10),
    "boardwalk_cross": ("木栈道·十字/平台（四角立柱）", "BOARDWALK", 10),
    "boardwalk_corner_ne": ("木栈道·转角，连通北与东（西/南侧护木）", "BOARDWALK", 10),
    "boardwalk_corner_nw": ("木栈道·转角，连通北与西（东/南侧护木）", "BOARDWALK", 10),
    "boardwalk_corner_se": ("木栈道·转角，连通南与东（西/北侧护木）", "BOARDWALK", 10),
    "boardwalk_corner_sw": ("木栈道·转角，连通南与西（东/北侧护木）", "BOARDWALK", 10),
    "promenade_palm": ("粉彩方砖 + 棕榈马赛克装饰地砖", "SIDEWALK", 5),
}


def noise_tile(seed, base, specks):
    r = random.Random(seed)
    s = new(TS, TS, C(base))
    for y in range(TS):
        for x in range(TS):
            v = r.random()
            acc = 0
            for col, p in specks:
                acc += p
                if v < acc:
                    put(s, x, y, col)
                    break
    return s


def t_sand(seed):
    return noise_tile(seed, "sand", (("sand_l", 0.10), ("tan", 0.05)))


def t_wet(seed):
    s = noise_tile(seed, "sand", (("sand_l", 0.04), ("brick", 0.03)))
    px = s.load()
    for y in range(TS):
        for x in range(TS):
            if (x + y) % 2 == 0 and px[x, y][:3] == G.RGB["sand"]:
                px[x, y] = C("tan")                               # 50% 棋盘抖动 = 湿沙中间调
    return s


def t_shallow(seed):
    s = noise_tile(seed, "teal", (("mint", 0.03), ("teal_d", 0.03)))
    return s


def t_deep(seed):
    return noise_tile(seed, "blue", (("sky", 0.05), ("navy", 0.06)))


def wave_x(y, base, amp=1.5, ph=0.0):
    return base + amp * math.sin((y / 16.0) * 2 * math.pi + ph)   # 16 px 周期：纵向四方连续


def t_foam_e(seed):
    wet, sh = t_wet(seed), t_shallow(seed + 1)
    s = new(TS, TS)
    for y in range(TS):
        edge = wave_x(y, 7)
        for x in range(TS):
            if x < edge - 1:
                s.putpixel((x, y), wet.getpixel((x, y)))
            elif x < edge + 1:
                s.putpixel((x, y), C("white" if (x + y) % 3 else "ice"))
            elif x < edge + 2:
                s.putpixel((x, y), C("mint"))
            else:
                s.putpixel((x, y), sh.getpixel((x, y)))
        put(s, int(edge) - 2, y, "brick")                         # 湿沙水线
        if y % 4 == 1:
            put(s, int(edge) + 3, y, "white")                     # 回卷泡沫
    return s


def plank_tile(seed, beams=("N", "S"), posts=()):
    """纵向木板（每块 4px 宽、缝 1px），护木画在 beams 方向，posts=角柱。"""
    r = random.Random(seed)
    s = new(TS, TS, C("tan"))
    for x in range(TS):
        if x % 4 == 3:
            rect(s, x, 0, x, TS - 1, "brown")
        elif x % 4 == 0:
            rect(s, x, 0, x, TS - 1, "sand")                       # 西北受光棱
    for _ in range(6):
        x, y = r.randrange(TS), r.randrange(TS)
        if x % 4 in (1, 2):
            put(s, x, y, "brick")                                   # 木纹
    for y in (3, 12):
        for x in range(1, TS, 4):
            put(s, x, y, "brown")                                   # 钉
    if "N" in beams:
        rect(s, 0, 0, 15, 1, "brick"); rect(s, 0, 0, 15, 0, "sand")
    if "S" in beams:
        rect(s, 0, 14, 15, 15, "brown"); rect(s, 0, 15, 15, 15, "night")
    if "W" in beams:
        rect(s, 0, 0, 1, 15, "brick"); rect(s, 0, 0, 0, 15, "sand")
    if "E" in beams:
        rect(s, 14, 0, 15, 15, "brown"); rect(s, 15, 0, 15, 15, "night")
    for p in posts:
        x0 = 0 if "W" in p else 13
        y0 = 0 if "N" in p else 13
        rect(s, x0, y0, x0 + 2, y0 + 2, "brown"); put(s, x0, y0, "tan")
    return s


def t_promenade(seed, palm=False):
    r = random.Random(seed)
    s = new(TS, TS)
    for y in range(TS):
        for x in range(TS):
            c = "sand_l" if ((x // 8) + (y // 8)) % 2 == 0 else "peach"
            if x % 8 == 7 or y % 8 == 7:
                c = "sand"                                          # 砖缝（东南暗棱，1px）
            put(s, x, y, c)
    for _ in range(3):
        put(s, r.randrange(1, 7), r.randrange(1, 7), "white")
    if palm:
        for (x, y) in ellipse_pts(7.5, 7.5, 6.5, 6.5):
            put(s, x, y, "teal_d")
        for (x, y) in ellipse_pts(7.5, 7.5, 5.5, 5.5):
            put(s, x, y, "sand_l")
        for a in range(0, 360, 60):                                 # 棕榈叶马赛克（6 片）
            ca, sa = math.cos(math.radians(a + 15)), math.sin(math.radians(a + 15))
            for k in range(1, 6):
                put(s, int(7.5 + ca * k), int(7.5 + sa * k), "green" if k > 2 else "grass")
        rect(s, 7, 7, 8, 8, "brick"); put(s, 7, 7, "tan")
    return s


def build_beach_tiles():
    t = {}
    t["sand_dry"] = t_sand(101)
    s = t_sand(102)
    for (x, y, c) in ((3, 4, "white"), (4, 4, "silver"), (11, 9, "peach"), (12, 10, "salmon"), (6, 12, "pink_l")):
        put(s, x, y, c)
    for (dx, dy) in ((0, -1), (-1, 0), (1, 0), (0, 1)):          # 海星
        put(s, 12 + dx * 1, 3 + dy * 1, "orange")
    put(s, 12, 3, "salmon")
    t["sand_shells"] = s
    s = t_sand(103)
    for (x, y) in ((3, 2), (6, 6), (3, 10), (6, 14)):
        rect(s, x, y, x + 1, y + 1, "tan"); put(s, x, y + 2, "tan")
    t["sand_footprints"] = s
    s = t_sand(104)
    for y in range(3, 13):
        for x in range(2, 14):
            band = (x - 2) // 3
            put(s, x, y, ("magenta", "white", "teal", "white")[band % 4])
    rect(s, 3, 13, 14, 13, "tan"); rect(s, 14, 4, 14, 13, "tan")  # 东南投影
    t["sand_towel"] = s
    t["sand_wet"] = t_wet(105)
    dry, wet = t_sand(106), t_wet(107)
    s = new(TS, TS)
    for y in range(TS):
        e = wave_x(y, 8, 2.0, 1.0)
        for x in range(TS):
            src = dry if x < e else wet
            s.putpixel((x, y), src.getpixel((x, y)))
        if int(e) % 2 == 0:
            put(s, int(e), y, "sand")
    t["sand_dry_wet_e"] = s
    fe = t_foam_e(108)
    t["foam_e"] = fe
    t["foam_w"] = fe.rotate(180)
    t["foam_n"] = fe.rotate(90)
    t["foam_s"] = fe.rotate(-90)
    t["shallow"] = t_shallow(109)
    s = t_shallow(110)
    for (x0, y0) in ((2, 3), (9, 8), (4, 12)):
        rect(s, x0, y0, x0 + 3, y0, "mint"); put(s, x0 + 1, y0 + 1, "teal_d"); put(s, x0 + 2, y0 + 1, "teal_d")
    t["shallow_ripple"] = s
    sh, dp = t_shallow(111), t_deep(112)
    s = new(TS, TS)
    bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    for y in range(TS):
        for x in range(TS):
            a = (x - 3) / 10.0
            src = dp if bayer[y % 4][x % 4] < a * 16 else sh
            p = src.getpixel((x, y))
            if src is sh and 4 <= x <= 12 and bayer[y % 4][x % 4] < 4:
                p = C("teal_d")
            s.putpixel((x, y), p)
    t["shallow_deep_e"] = s
    t["deep"] = t_deep(113)
    s = t_deep(114)
    for (x0, y0) in ((2, 4), (10, 11)):
        rect(s, x0, y0, x0 + 3, y0, "white"); rect(s, x0 + 1, y0 + 1, x0 + 4, y0 + 1, "sky")
    t["deep_wave"] = s
    t["promenade"] = t_promenade(115)
    t["boardwalk_h"] = plank_tile(116, beams=("N", "S"))
    t["boardwalk_v"] = plank_tile(117, beams=("N", "S")).rotate(90)
    t["boardwalk_cross"] = plank_tile(118, beams=(), posts=("NW", "NE", "SW", "SE"))
    # 转角：护木在不连通的两侧，内角立柱
    t["boardwalk_corner_ne"] = plank_tile(119, beams=("W", "S"), posts=("NE",))
    t["boardwalk_corner_nw"] = plank_tile(120, beams=("E", "S"), posts=("NW",))
    t["boardwalk_corner_se"] = plank_tile(121, beams=("W", "N"), posts=("SE",))
    t["boardwalk_corner_sw"] = plank_tile(122, beams=("E", "N"), posts=("SW",))
    t["promenade_palm"] = t_promenade(123, palm=True)
    cols = 8
    out = new(cols * TS, 3 * TS)
    for i, n in enumerate(BEACH_TILES):
        out.paste(t[n], ((i % cols) * TS, (i // cols) * TS))
    return out, t


# ---------------------------------------------------------------------------
# 6. 预览图（最近邻整数放大；英文像素字体 Press Start 2P；fontmode=1 无抗锯齿）
# ---------------------------------------------------------------------------
def tw(s, k):
    return len(s) * 8 * k


def frame_box(cv, x0, y0, w, h, col="slate"):
    rect(cv, x0 - 2, y0 - 2, x0 + w + 1, y0 + h + 1, col)


def characters_preview(chars, portraits, beach):
    W = 1280
    H = 1540
    cv = new(W, H, C("night"))
    text(cv, (32, 26), "PINK SIREN  CHARACTERS", "magenta", k=3)
    text(cv, (32, 66), "palette v1.1 (40)  logical 480x270  1px ink outline  NW key light", "silver", k=1)
    text(cv, (32, 80), "topdown 16x16 x4 frames facing +X  |  dialog portraits 48x48  |  nearest only", "concrete", k=1)
    # A. 顶视行走帧
    y = 104
    panel(cv, 20, y, W - 20, y + 520, "TOPDOWN 16x16 WALK  (x6)")
    rows = [("COLE", "reverse cap / tank / cargo", chars["jason"]),
            ("NINA", "ponytail / gold hoops / jeans", chars["lucia"]),
            ("NINA INMATE", "orange jumpsuit / ankle tag", chars["lucia_prison"])]
    K = 6
    for r, (name, desc, frames) in enumerate(rows):
        ry = y + 52 + r * 150
        text(cv, (40, ry + 6), name, "yellow", k=2)
        text(cv, (40, ry + 32), desc, "silver", k=1)
        for i, f in enumerate(frames):
            cell = tile_fill(18, 18, beach["sand_dry"])
            cell.alpha_composite(f, (1, 1))
            bx = 330 + i * 124
            frame_box(cv, bx, ry, 18 * K, 18 * K)
            cv.alpha_composite(scale(cell, K), (bx, ry))
            text(cv, (bx + 22, ry + 18 * K + 8), f"walk{i}", "concrete", k=1)
        # 1:1 与 x2 实际尺寸
        bx = 330 + 4 * 124 + 10
        cell = tile_fill(36, 18, beach["promenade"])
        cell.alpha_composite(frames[0], (1, 1)); cell.alpha_composite(frames[1], (19, 1))
        frame_box(cv, bx, ry + 20, 36 * 2, 18 * 2)
        cv.alpha_composite(scale(cell, 2), (bx, ry + 20))
        text(cv, (bx, ry + 66), "x2", "concrete", k=1)
        frame_box(cv, bx + 90, ry + 29, 36, 18)
        cv.alpha_composite(cell, (bx + 90, ry + 29))
        text(cv, (bx + 90, ry + 66), "x1", "concrete", k=1)
    # 同屏辨识测试
    tx = 1010
    text(cv, (tx, y + 52), "SIDE BY SIDE", "yellow", k=1)
    test = tile_fill(36, 54, beach["sand_dry"])
    for j, (key, ang) in enumerate((("jason", 0), ("lucia", 0), ("lucia_prison", 0))):
        test.alpha_composite(chars[key][1], (1, 1 + j * 17))
        test.alpha_composite(chars[key][3].rotate(-90), (19, 1 + j * 17))
    frame_box(cv, tx, y + 72, 36 * 6, 54 * 6)
    cv.alpha_composite(scale(test, 6), (tx, y + 72))
    text(cv, (tx, y + 72 + 54 * 6 + 10), "+X and +Y facing", "concrete", k=1)
    # B. 对话头像
    y2 = y + 540
    panel(cv, 20, y2, W - 20, y2 + 330, "DIALOG PORTRAITS 48x48  (x4)")
    plist = [("COLE", "jason_48"), ("NINA", "lucia_48"), ("NINA INMATE", "lucia_prison_48")]
    for i, (name, key) in enumerate(plist):
        bx = 40 + i * 300
        frame_box(cv, bx, y2 + 56, 192, 192)
        cv.alpha_composite(scale(portraits[key], 4), (bx, y2 + 56))
        text(cv, (bx, y2 + 262), name, "yellow", k=2)
        text(cv, (bx, y2 + 288), key + ".png", "concrete", k=1)
        cv.alpha_composite(portraits[key], (bx + 204, y2 + 56))
        text(cv, (bx + 204, y2 + 110), "x1", "concrete", k=1)
    # 对话框示例
    bx = 940
    box = new(96, 56, C("night"))
    rect(box, 0, 0, 95, 55, "steel"); rect(box, 1, 1, 94, 54, "ink"); rect(box, 2, 2, 93, 53, "plum")
    box.alpha_composite(portraits["lucia_48"], (4, 4))
    for j in range(4):
        rect(box, 56, 8 + j * 9, 56 + (30 if j < 3 else 18), 10 + j * 9, "pink_l" if j == 0 else "silver")
    frame_box(cv, bx, y2 + 56, 96 * 3, 56 * 3)
    cv.alpha_composite(scale(box, 3), (bx, y2 + 56))
    text(cv, (bx, y2 + 240), "DIALOG BOX MOCK x3", "concrete", k=1)
    # C. 色板
    y3 = y2 + 350
    panel(cv, 20, y3, W - 20, y3 + 520, "PALETTE V1.1  40 COLOURS")
    text(cv, (560, y3 + 18), "0-31 = v1.0 unchanged   32-39 = NEW", "magenta", k=1)
    for i, (n, h) in enumerate(PALETTE):
        cx = 44 + (i % 8) * 150
        cy = y3 + 52 + (i // 8) * 92
        isnew = i >= 32
        rect(cv, cx - 3, cy - 3, cx + 60, cy + 42, "magenta" if isnew else "slate")
        rect(cv, cx - 1, cy - 1, cx + 58, cy + 40, "ink")
        rect(cv, cx, cy, cx + 57, cy + 39, n)
        text(cv, (cx + 66, cy + 2), f"{i:02d}", "yellow" if isnew else "white", k=1)
        text(cv, (cx + 66, cy + 16), h.upper(), "silver", k=1)
        lbl = n if len(n) <= 9 else n[:9]
        text(cv, (cx, cy + 50), lbl, "magenta" if isnew else "concrete", k=1)
        if isnew:
            text(cv, (cx + 66, cy + 30), "NEW", "magenta", k=1)
    return cv


def stack_cell(layers, angle, bg_tile, size, k, offset=(2, 3)):
    w, h = size
    sub = tile_fill(w, h, bg_tile)
    G.place_stack(sub, layers, angle, (w // 2, h // 2 + 8), offset=offset)
    return scale(sub, k)


def build_scene(beach, road, stacks, chars, vehicles):
    """480x270 粉彩一英里海滨大道整屏合景。"""
    W, H = 480, 270
    cv = new(W, H)
    cols = {}
    for tx in range(0, 7):
        cols[tx] = ("road", "sidewalk")
    cols[7] = ("road", "curb_e"); cols[8] = ("road", "asphalt"); cols[9] = ("road", "yellow_double_v")
    cols[10] = ("road", "asphalt"); cols[11] = ("road", "curb_w")
    cols[12] = "promenade"; cols[13] = "promenade"; cols[14] = "boardwalk_v"
    for tx in range(15, 20):
        cols[tx] = "sand_dry"
    cols[20] = "sand_dry_wet_e"; cols[21] = "sand_wet"; cols[22] = "foam_e"
    cols[23] = "shallow"; cols[24] = "shallow_ripple"; cols[25] = "shallow"; cols[26] = "shallow_deep_e"
    cols[27] = "deep"; cols[28] = "deep_wave"; cols[29] = "deep"
    r = random.Random(480270)
    for ty in range(0, 17):
        for tx in range(0, 30):
            c = cols[tx]
            if isinstance(c, tuple):
                name = c[1]
                if ty == 9 and 8 <= tx <= 10:
                    name = "zebra_v"
                img = road[name]
            else:
                name = c
                if name == "sand_dry":
                    v = r.random()
                    name = "sand_shells" if v < 0.12 else "sand_footprints" if v < 0.2 else "sand_dry"
                    if (tx, ty) in ((16, 4), (18, 11), (17, 14)):
                        name = "sand_towel"
                if name == "shallow" and r.random() < 0.3:
                    name = "shallow_ripple"
                if name == "deep" and r.random() < 0.25:
                    name = "deep_wave"
                if name == "promenade" and tx == 12 and ty % 3 == 2:
                    name = "promenade_palm"
                img = beach[name]
            cv.paste(img, (tx * TS, ty * TS))
    objs = []
    for (key, x, y) in (("art_deco_pink", 28, 46), ("art_deco_mint", 28, 132), ("art_deco_cream", 28, 206),
                        ("art_deco_cream", 84, 30), ("jack_of_hearts", 84, 92), ("art_deco_pink", 84, 166),
                        ("fleeca_bank", 84, 238), ("art_deco_mint", 28, 284)):
        objs.append((y, "stack", stacks[key], 0, (x, y), (2, 3)))
    for y in range(18, 290, 50):
        objs.append((y, "stack", stacks["palm_tree"], 0, (208, y), (1, 2)))
    for (x, y) in ((262, 60), (300, 196), (250, 250), (276, 130)):
        objs.append((y, "stack", stacks["palm_tree"], 0, (x, y), (1, 2)))
    objs.append((40, "stack", vehicles["sedan"], 270, (141, 40), (1, 2)))
    objs.append((206, "stack", vehicles["police_cruiser"], 270, (141, 206), (1, 2)))
    objs.append((112, "stack", vehicles["sports_car"], 90, (163, 112), (1, 2)))
    objs.append((146, "sprite", chars["jason"][1], 0, (256, 146), None))
    objs.append((160, "sprite", chars["lucia"][3], 0, (262, 162), None))
    objs.sort(key=lambda o: o[0])
    for (_, kind, obj, ang, pos, off) in objs:
        if kind == "stack":
            G.place_stack(cv, obj, ang, pos, offset=off)
        else:
            spr = obj.rotate(-ang, resample=NEAREST, expand=True)
            at = (pos[0] - spr.size[0] // 2, pos[1] - spr.size[1] // 2)
            G.draw_shadow(cv, spr.getchannel("A"), at, (1, 1))
            cv.alpha_composite(spr, at)
    return cv


def ocean_beach_preview(stacks, beach, scene):
    W, H = 1280, 1920
    cv = new(W, H, C("night"))
    text(cv, (32, 26), "PINK SIREN  PASTEL MILE STACKS", "teal", k=3)
    text(cv, (32, 66), "palette v1.1  layer_offset_y -1  horizontal strips  frame0 = bottom  NW key light", "silver", k=1)
    text(cv, (32, 80), "rot 0 / 35 / 225 deg  |  buildings x2  props x3  |  scene 480x270 x2", "concrete", k=1)
    items = BUILDINGS + PROPS
    y0 = 104
    for idx, (key, fn, size, col, label, _) in enumerate(items):
        layers = stacks[key]
        cx = 20 + (idx % 2) * 630
        cy = y0 + (idx // 2) * 300
        panel(cv, cx, cy, cx + 610, cy + 290)
        text(cv, (cx + 14, cy + 14), label, "yellow", k=2)
        info = f"{size[0]}x{size[1]} x {len(layers)}L"
        text(cv, (cx + 596 - tw(info, 1), cy + 20), info, "cyan", k=1)
        isprop = key in ("palm_tree", "cell_tower")
        k = 3 if isprop else 2
        lw, lh = (65, 75) if isprop else (97, 112)
        bg = beach["sand_dry"] if key == "palm_tree" else beach["promenade"]
        for j, a in enumerate((0, 35, 225)):
            img = stack_cell(layers, a, bg, (lw, lh), k, offset=(1, 2) if isprop else (2, 3))
            bx, by = cx + 14 + j * 198, cy + 42
            cv.alpha_composite(img, (bx, by))
            rect(cv, bx, by + 224 - 18, bx + 193, by + 223, "ink")
            text(cv, (bx + 6, by + 211), f"ROT {a}", "white", k=1)
    ys = y0 + 4 * 300 + 4
    panel(cv, 20, ys, W - 20, ys + 600, "PASTEL MILE  480x270 SCREEN  (x2)")
    frame_box(cv, 40, ys + 44, 960, 540, "magenta")
    cv.alpha_composite(scale(scene, 2), (40, ys + 44))
    lx = 1024
    legend = [("W -> E", "yellow"), ("art deco row", "pink_l"), ("shore drive", "silver"),
              ("promenade+palms", "sand_l"), ("boardwalk", "tan"), ("dry / wet sand", "sand"),
              ("surf foam", "white"), ("teal shallows", "teal"), ("deep sea", "sky"),
              ("", "white"), ("ON SCREEN", "yellow"), ("cole + nina", "white"), ("police / sports", "red_l"),
              ("sedan", "sand"), ("neon magenta", "magenta"), ("neon teal", "teal"),
              ("", "white"), ("30x16.9 tiles", "concrete"), ("x4 = 1920x1080", "concrete")]
    for i, (s, c) in enumerate(legend):
        if s:
            text(cv, (lx, ys + 52 + i * 26), s, c, k=1)
    return cv


# ---------------------------------------------------------------------------
# 7. 构建 / 校验 / 写文件
# ---------------------------------------------------------------------------
def build_all():
    out = {}
    out["chars"] = {"jason": build_jason(), "lucia": build_lucia(), "lucia_prison": build_lucia_prison()}
    out["portraits"] = {"jason_48": portrait_jason(), "lucia_48": portrait_lucia(),
                        "lucia_prison_48": portrait_lucia_prison()}
    out["stacks"] = {key: G.stack_gradient(fn()) for key, fn, *_ in BUILDINGS + PROPS}
    out["beach_img"], out["beach"] = build_beach_tiles()
    _, out["road"] = G.build_tiles()
    out["vehicles"] = {k: G.stack_gradient(fn()) for k, _, fn in G.VEHICLES}
    out["scene"] = build_scene(out["beach"], out["road"], out["stacks"], out["chars"], out["vehicles"])
    out["pv_chars"] = characters_preview(out["chars"], out["portraits"], out["beach"])
    out["pv_beach"] = ocean_beach_preview(out["stacks"], out["beach"], out["scene"])
    return out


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


def palette_png_v11():
    cell, gap, cols, rows = 16, 1, 8, 5
    img = new(cols * (cell + gap) + gap, rows * (cell + gap) + gap, C("ink"))
    for i, (n, _) in enumerate(PALETTE):
        x = gap + (i % cols) * (cell + gap)
        y = gap + (i // cols) * (cell + gap)
        rect(img, x, y, x + cell - 1, y + cell - 1, n)
    return scale(img, 2)


def res(rel):
    return "res://assets/" + rel


def main():
    # 向后兼容校验：前 32 色 == gta_gba_32.hex
    with open(os.path.join(ROOT, "palettes/gta_gba_32.hex")) as f:
        legacy = [l.strip().lower() for l in f if l.strip()]
    assert legacy == [h for _, h in PALETTE[:32]], "v1.1 前 32 色必须与 gta_gba_32.hex 逐行一致"

    A = build_all()
    B = build_all()
    d1, d2 = digest(A), digest(B)
    assert d1 == d2, "确定性检查失败：两次构建结果不一致"

    with open(os.path.join(ROOT, "palettes/gta_gba_v1_1.hex"), "w") as f:
        f.write("\n".join(h for _, h in PALETTE) + "\n")
    FILES.append("palettes/gta_gba_v1_1.hex")
    save(palette_png_v11(), "palettes/gta_gba_v1_1.png")

    assets = []
    for key, desc in (("jason", "Cole Ryder（科尔·莱德）：棕短发 + 反戴深蓝棒球帽（帽檐朝 -X）、白背心、裸臂纹身点、卡其工装短裤"),
                      ("lucia", "Nina Solís（妮娜·索利斯）：深棕高马尾（向 -X 拖尾）、金色耳环点、白背心、浅蓝牛仔、白球鞋"),
                      ("lucia_prison", "Nina（囚服 / Inmate）：深棕马尾、橙色囚服连体衣、右脚踝电子脚镣（黑灰环 + 红灯）")):
        rel = save(sheet(A["chars"][key]), f"characters/{key}_topdown.png")
        assets.append({
            "id": f"{key}_topdown", "type": "animated_sprite", "set": "gta6", "path": res(rel), "file": rel,
            "frame_size": [16, 16], "frames": 4, "hframes": 4, "vframes": 1, "desc": desc,
            "animations": {"walk": {"frames": [0, 1, 2, 3], "fps": 8, "loop": True},
                           "idle": {"frames": [0], "fps": 1, "loop": True}},
            "default_facing": "+X", "pivot": [8, 8], "centered": True,
            "collision": {"shape": "CircleShape2D", "type": "circle", "radius": 4, "offset": [0, 0]},
        })
    for key, desc in (("jason_48", "Cole Ryder 对话头像：反戴棒球帽、棕短寸、浅胡茬、白背心+银链、肩部纹身，迈阿密落日背景"),
                      ("lucia_48", "Nina Solís 对话头像：深棕束发高马尾、小号金色圈耳环、白背心+金链，洋红/青绿霓虹夜景背景"),
                      ("lucia_prison_48", "Nina 囚服头像：深棕束发、橙色囚服 V 领 + 编号牌，冷灰监狱铁栏背景")):
        rel = save(A["portraits"][key], f"portraits/{key}.png")
        assets.append({
            "id": f"portrait_{key}", "type": "portrait", "set": "gta6", "path": res(rel), "file": rel,
            "frame_size": [48, 48], "frames": 1, "pivot": [0, 0], "centered": False, "collision": None,
            "desc": desc, "usage": "对话框 TextureRect，stretch_mode = KEEP，整数倍缩放；含 1px ink 画框",
        })
    for group, typ in ((BUILDINGS, "building_stack"), (PROPS, "prop_stack")):
        for key, fn, size, col, label, slices in group:
            folder = "buildings" if typ == "building_stack" else "props"
            layers = A["stacks"][key]
            rel = save(sheet(layers), f"{folder}/{key}_stack.png")
            assets.append({
                "id": key, "type": typ, "set": "gta6", "path": res(rel), "file": rel,
                "slice_size": list(size), "layers": len(layers), "layout": "horizontal_strip",
                "hframes": len(layers), "vframes": 1, "slice_order": "frame 0 = bottom -> frame N-1 = top",
                "slices": slices, "layer_offset_y": -1, "default_facing": "+X (主立面朝南 S)",
                "default_rotation_deg": 0, "pivot": [size[0] // 2, size[1] // 2], "centered": True,
                "collision": collision_for(key, size, col), "z_sort": "y_sort by node position (pivot)",
            })
    rel = save(A["beach_img"], "tiles/vice_beach_tileset.png")
    assets.append({
        "id": "vice_beach_tileset", "type": "tileset", "set": "gta6", "path": res(rel), "file": rel,
        "tile_size": [16, 16], "columns": 8, "rows": 3, "separation": [0, 0], "margin": [0, 0], "pivot": [0, 0],
        "intgrid_values": {"SIDEWALK": 5, "WATER": 2, "SAND": 9, "BOARDWALK": 10},
        "tiles": [{"index": i, "atlas_coords": [i % 8, i // 8], "name": n, "desc": BEACH_DESC[n][0],
                   "intgrid": BEACH_DESC[n][1], "intgrid_value": BEACH_DESC[n][2],
                   "collision": "full" if BEACH_DESC[n][1] == "WATER" else "none"}
                  for i, n in enumerate(BEACH_TILES)],
    })
    save(A["pv_chars"], "previews/gta6_characters_preview.png")
    save(A["pv_beach"], "previews/gta6_ocean_beach_preview.png")
    save(A["scene"], "previews/gta6_ocean_beach_scene_480x270.png")
    assert A["scene"].size == (480, 270)

    # 瓦片索引文档
    lines = ["# 科奇纳岛海滩（Isla Coquina）瓦片集索引（`tiles/vice_beach_tileset.png`，文件名为内部 ID）", "",
             "> 由 `scripts/generate_gta6_assets.py` 生成 · 色板 v1.1 · 128×48 px，16×16 瓦片，**8 列 × 3 行 = 24 块**，无边距无间隔。",
             "> Godot：TileSet → Atlas，Texture Region Size 16×16；IntGrid 对齐开发侧 `Collision`：`SAND(9)` / `BOARDWALK(10)` / `WATER(2)` / `SIDEWALK(5)`。", "",
             "| 索引 | 图集坐标 | 名称 | 说明 | IntGrid | 碰撞 |", "|---|---|---|---|---|---|"]
    for i, n in enumerate(BEACH_TILES):
        d, g, v = BEACH_DESC[n]
        lines.append(f"| {i} | ({i % 8},{i // 8}) | `{n}` | {d} | `{g}({v})` | {'full' if g == 'WATER' else 'none'} |")
    lines += ["", "拼装规则（自西向东的标准海滨断面）：",
              "", "`promenade(_palm)` → `boardwalk_v` → `sand_dry`/`sand_shells`/`sand_footprints`/`sand_towel` → `sand_dry_wet_e` → `sand_wet` → `foam_e` → `shallow`/`shallow_ripple` → `shallow_deep_e` → `deep`/`deep_wave`。",
              "", "- 海岸线朝向：`foam_<dir>` 的 `<dir>` = 海所在方向；`foam_w/n/s` 由 `foam_e` 旋转得到，波形周期 16px，纵向四方连续。",
              "- 木栈道：`boardwalk_h` 东西走向、`boardwalk_v` 南北走向；`boardwalk_corner_<两个连通方向>`，护木画在不连通的两侧；`boardwalk_cross` 为平台/十字口。木栈道外沿用 `BARRIER_LOW` 包边（见地图设计文档 §4.3）。",
              "- 随机点缀：`sand_shells` ≤ 12%、`sand_footprints` ≤ 8%、`shallow_ripple` ≈ 30%、`deep_wave` ≈ 25%；`sand_towel` 手工摆放。",
              "- 与道路瓦片集（`road_tileset.png`）衔接：海滨大道（Shore Drive）东侧人行道用 `curb_w`，再接 `promenade`。", ""]
    with open(os.path.join(ROOT, "tiles/vice_beach_tileset_index.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    FILES.append("tiles/vice_beach_tileset_index.md")

    # manifest 合并（保留旧条目，幂等）
    mpath = os.path.join(ROOT, "manifest.json")
    with open(mpath, encoding="utf-8") as f:
        man = json.load(f)
    new_ids = {a["id"] for a in assets}
    man["assets"] = [a for a in man.get("assets", []) if a.get("id") not in new_ids]
    for a in man["assets"]:
        a.setdefault("set", "gba_v1")
    for a in assets:
        img = Image.open(os.path.join(ROOT, a["file"]))
        a["sheet_size"] = list(img.size)
        a["cell_size"] = a.get("slice_size") or a.get("frame_size") or a.get("tile_size") or list(img.size)
        a["count"] = a.get("layers") or a.get("frames") or (len(a["tiles"]) if "tiles" in a else 1)
        a.setdefault("layer_offset_y", 0)
        a.setdefault("default_facing", "n/a")
        a["import"] = {"filter": "nearest", "mipmaps": False, "compress": "lossless"}
        man["assets"].append(a)
    man["version"] = "1.1.0"
    man["project"] = PROJECT_NAME
    man["generator"] = ["assets/scripts/generate_assets.py", "assets/scripts/generate_gta6_assets.py"]
    man["logical_resolution"] = "480x270"
    man["base_resolution"] = {"logical": [480, 270], "scale_x2": [960, 540], "scale_x4": [1920, 1080],
                              "legacy_gba_reference": [240, 160], "legacy_16_9": [320, 180]}
    man["pixel_rules"] = {"filter": "nearest", "antialias": False, "alpha": "binary 0/255",
                          "palette": "palettes/gta_gba_v1_1.hex", "palette_version": "v1.1",
                          "palette_size": 40, "palette_legacy": "palettes/gta_gba_32.hex"}
    man["palette_version"] = "v1.1"
    man["palette"] = [{"index": i, "name": n, "hex": "#" + h, "added_in": "v1.1" if i >= 32 else "v1.0",
                       "darker": DARKER[n], "lighter": LIGHTER[n]} for i, (n, h) in enumerate(PALETTE)]
    ps = man.setdefault("project_settings", {})
    ps["display/window/size/viewport_width"] = 480
    ps["display/window/size/viewport_height"] = 270
    ps["display/window/size/window_width_override"] = 1920
    ps["display/window/size/window_height_override"] = 1080
    man["previews"] = ["previews/gta6_characters_preview.png", "previews/gta6_ocean_beach_preview.png",
                       "previews/gta6_ocean_beach_scene_480x270.png",
                       "previews/vehicles_stack_preview.png", "previews/world_and_ui_preview.png"]
    with open(mpath, "w", encoding="utf-8") as f:
        json.dump(man, f, ensure_ascii=False, indent=2)
    FILES.append("manifest.json")

    # 落盘后复核：重新读回所有 PNG 再校验一次
    for rel in FILES:
        if rel.endswith(".png"):
            verify(Image.open(os.path.join(ROOT, rel)).convert("RGBA"), rel)
    print(f"OK - v1.1 40 色板 / 二值 Alpha / 确定性 (sha256 {d1[:12]}) 全部通过")
    for p in FILES:
        print("  assets/" + p)


if __name__ == "__main__":
    main()
