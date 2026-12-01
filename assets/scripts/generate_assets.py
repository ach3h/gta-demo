#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
GTA-美术 · GBA 风格 Sprite-Stacking 资产生成器 (Godot 4)
=========================================================
可复现：所有随机纹理使用固定种子；重复运行得到逐像素一致的结果。
可扩展：新增载具/建筑只需写一个 `build_xxx()` 返回切片列表，并在 VEHICLES / BUILDINGS 中登记。

硬性约束（脚本末尾 verify_all() 自动校验）：
  * 只使用 PALETTE 中的 32 种颜色；alpha 只允许 0 或 255（无半透明、无抗锯齿）。
  * 一切缩放/旋转均使用 Image.NEAREST。
  * 文字使用像素字体 Press Start 2P（fontmode="1" 关闭抗锯齿），仅英文标签。

用法：  python3 generate_assets.py      （在任意目录执行，输出到脚本上级目录 assets/）
"""
import json
import math
import os
import random

from PIL import Image, ImageDraw, ImageFont, ImageFilter

# 原创 IP 去敏（docs/design/gta6/06_original_ip_rename.md §7.1 L2）：manifest 项目名
PROJECT_NAME = "Pink Siren · Art"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
NEAREST = Image.NEAREST

# ---------------------------------------------------------------------------
# 1. 32 色 GBA 复古色板（索引固定，禁止增删；改色需同步文档）
# ---------------------------------------------------------------------------
PALETTE = [
    ("ink", "0f0e17"), ("night", "1b1b2f"), ("slate", "2f2f45"), ("asphalt", "45455a"),
    ("asphalt_l", "5f5f73"), ("concrete", "8b8b9c"), ("silver", "bdbdc8"), ("white", "f2f0e6"),
    ("maroon", "5a1820"), ("red", "a82830"), ("red_l", "e04438"), ("salmon", "ff8c70"),
    ("brown", "5c341c"), ("brick", "9a4e2a"), ("tan", "cc8448"), ("sand", "f0c27a"),
    ("yellow", "f8e04a"), ("ochre", "c0901e"), ("forest", "1c3a28"), ("green", "2e6a3a"),
    ("grass", "5a9e46"), ("lime", "a2d266"), ("navy", "16285a"), ("blue", "2854a8"),
    ("sky", "3c8ce6"), ("cyan", "7ad2f8"), ("ice", "d0f4ff"), ("plum", "3a2848"),
    ("violet", "7a4c8c"), ("orange", "ff9a22"), ("steel", "56658a"), ("steel_l", "8c9cbc"),
]
NAMES = [n for n, _ in PALETTE]
RGB = {n: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for n, h in PALETTE}
PAL_SET = set(RGB.values())
T = (0, 0, 0, 0)  # 透明


def C(name):
    return RGB[name] + (255,)


# 明暗阶梯（同色相内一步），用于切片高度梯度与方向光
DARKER = {
    "ink": "ink", "night": "ink", "slate": "night", "asphalt": "slate", "asphalt_l": "asphalt",
    "concrete": "asphalt_l", "silver": "concrete", "white": "silver",
    "maroon": "plum", "red": "maroon", "red_l": "red", "salmon": "red_l",
    "brown": "night", "brick": "brown", "tan": "brick", "sand": "tan",
    "yellow": "ochre", "ochre": "brown", "forest": "night", "green": "forest",
    "grass": "green", "lime": "grass", "navy": "night", "blue": "navy",
    "sky": "blue", "cyan": "sky", "ice": "cyan", "plum": "ink", "violet": "plum",
    "orange": "tan", "steel": "slate", "steel_l": "steel",
}
LIGHTER = {
    "ink": "night", "night": "slate", "slate": "asphalt", "asphalt": "asphalt_l",
    "asphalt_l": "concrete", "concrete": "silver", "silver": "white", "white": "white",
    "maroon": "red", "red": "red_l", "red_l": "salmon", "salmon": "salmon",
    "brown": "brick", "brick": "tan", "tan": "sand", "sand": "white",
    "yellow": "white", "ochre": "yellow", "forest": "green", "green": "grass",
    "grass": "lime", "lime": "lime", "navy": "blue", "blue": "sky", "sky": "cyan",
    "cyan": "ice", "ice": "white", "plum": "violet", "violet": "violet",
    "orange": "yellow", "steel": "steel_l", "steel_l": "silver",
}
RGB2NAME = {v: k for k, v in RGB.items()}


def shift(img, table, mask_fn=None):
    """按 DARKER/LIGHTER 表整体换色（保持在色板内）。"""
    out = img.copy()
    px = out.load()
    w, h = out.size
    src = img.load()
    for y in range(h):
        for x in range(w):
            p = src[x, y]
            if p[3] == 0:
                continue
            if mask_fn and not mask_fn(src, x, y, w, h):
                continue
            px[x, y] = C(table[RGB2NAME[p[:3]]])
    return out


def _edge_nw(src, x, y, w, h):
    def empty(xx, yy):
        return xx < 0 or yy < 0 or xx >= w or yy >= h or src[xx, yy][3] == 0
    return empty(x - 1, y) or empty(x, y - 1)


def _edge_any(src, x, y, w, h):
    def empty(xx, yy):
        return xx < 0 or yy < 0 or xx >= w or yy >= h or src[xx, yy][3] == 0
    return empty(x - 1, y) or empty(x, y - 1) or empty(x + 1, y) or empty(x, y + 1)


def stack_gradient(layers, ao_ratio=0.2):
    """Sprite-Stacking 高度梯度：底部 ~20% 切片整体压暗一档（AO），顶层西北边缘提亮一档。"""
    n = len(layers)
    ao_count = max(1, round(n * ao_ratio))
    out = []
    for i, L in enumerate(layers):
        if i < ao_count:
            L = shift(L, DARKER)
        if i == n - 1:
            L = shift(L, LIGHTER, _edge_nw)  # 顶层西北边缘提亮一档
        out.append(L)
    return out


# ---------------------------------------------------------------------------
# 2. 基础绘制工具（全部无抗锯齿）
# ---------------------------------------------------------------------------
def new(w, h, fill=T):
    return Image.new("RGBA", (w, h), fill)


def rect(img, x0, y0, x1, y1, col):
    """闭区间矩形。"""
    ImageDraw.Draw(img).rectangle([x0, y0, x1, y1], fill=C(col) if isinstance(col, str) else col)


def put(img, x, y, col):
    if 0 <= x < img.size[0] and 0 <= y < img.size[1]:
        img.putpixel((x, y), C(col) if isinstance(col, str) else col)


def round_rect(img, x0, y0, x1, y1, col, r=1):
    rect(img, x0, y0, x1, y1, col)
    # 切角（像素级圆角）
    for k in range(r):
        for j in range(r - k):
            for (x, y) in ((x0 + j, y0 + k), (x1 - j, y0 + k), (x0 + j, y1 - k), (x1 - j, y1 - k)):
                img.putpixel((x, y), T)


def disc(img, cx, cy, r, col):
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                put(img, x, y, col)


def sheet(frames):
    w, h = frames[0].size
    out = new(w * len(frames), h)
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


def scale(img, k):
    return img.resize((img.size[0] * k, img.size[1] * k), NEAREST)


# ---------------------------------------------------------------------------
# 3. 载具（单层 32x16，车头朝 +X，slice 0 = 底层）
# ---------------------------------------------------------------------------
VW, VH = 32, 16


def wheels(img, col="ink", rows=(1, 2, 3), hub=None, xs=((5, 9), (22, 26))):
    for (a, b) in xs:
        for y in rows:
            rect(img, a, y, b, y, col)
            rect(img, a, VH - 1 - y, b, VH - 1 - y, col)
        if hub:
            put(img, (a + b) // 2, rows[0], hub)
            put(img, (a + b) // 2, VH - 1 - rows[0], hub)


def body_mask(img, col, x0=1, x1=30, y0=2, y1=13, r=1):
    round_rect(img, x0, y0, x1, y1, col, r)


def build_police():
    L = []
    # 0 底盘阴影 + 四轮
    s = new(VW, VH); rect(s, 3, 3, 28, 12, "night"); wheels(s, "ink", rows=(1, 2, 3)); L.append(s)
    # 1 下裙/保险杠底 + 轮胎上沿（轮毂银点）
    s = new(VW, VH); body_mask(s, "slate"); wheels(s, "ink", rows=(1,), hub="concrete")
    rect(s, 1, 4, 1, 11, "concrete"); rect(s, 30, 4, 30, 11, "concrete"); L.append(s)

    def two_tone(s, lights=False, seams=False, mirrors=False):
        body_mask(s, "night")
        rect(s, 10, 2, 21, 13, "white")  # 白色车门
        rect(s, 10, 2, 21, 2, "white"); rect(s, 10, 13, 21, 13, "white")
        if seams:
            for y in (2, 13):
                put(s, 15, y, "silver"); put(s, 16, y, "silver")
                put(s, 13, y, "concrete"); put(s, 19, y, "concrete")  # 门把手
        # 黑色车身侧面高光（模拟漆面反光）
        for x in range(3, 9):
            put(s, x, 2, "slate")
        for x in range(23, 29):
            put(s, x, 2, "slate")
        if lights:
            rect(s, 30, 4, 30, 11, "silver")  # 前保险杠
            rect(s, 1, 4, 1, 11, "silver")
            for y in (3, 4, 11, 12):
                put(s, 30, y, "ice"); put(s, 1, y, "red_l")
            put(s, 29, 3, "yellow"); put(s, 29, 12, "yellow")
        if mirrors:
            put(s, 21, 1, "ink"); put(s, 21, 14, "ink")
        return s

    # 2 下车身黑白撞色 + 灯组 + 保险杠
    s = new(VW, VH); two_tone(s, lights=True); wheels(s, "ink", rows=(1,), xs=((6, 8), (23, 25))); L.append(s)
    # 3 车身中段（门缝/门把手）
    s = new(VW, VH); two_tone(s, lights=True, seams=True); L.append(s)
    # 4 腰线 + 后视镜
    s = new(VW, VH); two_tone(s, seams=True, mirrors=True); L.append(s)
    # 5 引擎盖 / 后备箱顶面 + 座舱底座
    s = new(VW, VH); body_mask(s, "night", x0=2, x1=29)
    rect(s, 9, 2, 22, 13, "white")
    rect(s, 23, 5, 28, 5, "slate"); rect(s, 23, 10, 28, 10, "slate")  # 引擎盖棱线
    rect(s, 3, 4, 3, 11, "slate")  # 后备箱缝
    L.append(s)

    def cabin(s, x0, x1, y0, y1, wf, wr, roof="white"):
        rect(s, x0, y0, x1, y1, roof)
        rect(s, x1 - wf + 1, y0, x1, y1, "navy")  # 前挡风
        rect(s, x0, y0, x0 + wr - 1, y1, "navy")  # 后窗
        rect(s, x0, y0, x1, y0, "navy"); rect(s, x0, y1, x1, y1, "navy")  # 侧窗
        mid = (x0 + x1) // 2
        put(s, mid, y0, roof); put(s, mid, y1, roof)  # B 柱
        # 亮青高光（左上光源 → 斜向条纹）
        for k in range(min(wf, 3)):
            put(s, x1 - k, y0 + 1 + k, "cyan")
        put(s, x1 - 1, y0 + 2, "ice")
        put(s, x0, y0 + 1, "sky"); put(s, x0 + 1, y0 + 1, "cyan")
        for x in range(x0 + 2, mid - 1):
            put(s, x, y0, "blue")

    # 6 座舱下段：挡风玻璃与后窗
    s = new(VW, VH); cabin(s, 9, 22, 3, 12, 4, 3); L.append(s)
    # 7 座舱上段
    s = new(VW, VH); cabin(s, 10, 21, 3, 12, 3, 2); L.append(s)
    # 8 车顶
    s = new(VW, VH); round_rect(s, 11, 3, 19, 12, "white")
    rect(s, 15, 4, 17, 11, "slate")  # 警灯底座
    put(s, 12, 4, "silver"); put(s, 12, 11, "silver")
    L.append(s)
    # 9 红蓝警灯
    s = new(VW, VH)
    rect(s, 15, 3, 17, 6, "red_l"); rect(s, 15, 9, 17, 12, "sky")
    rect(s, 15, 7, 17, 8, "silver")
    put(s, 16, 4, "salmon"); put(s, 16, 5, "salmon"); put(s, 16, 10, "cyan"); put(s, 16, 11, "ice")
    L.append(s)
    return L


def build_sports():
    L = []
    s = new(VW, VH); rect(s, 3, 3, 28, 12, "night")
    wheels(s, "ink", rows=(1, 2, 3), xs=((5, 9), (21, 26))); L.append(s)
    # 1 下车身（深红）
    s = new(VW, VH); body_mask(s, "maroon", r=2); wheels(s, "ink", rows=(1,), hub="silver", xs=((5, 9), (21, 26)))
    L.append(s)

    def red_body(s, lights=False, intake=False, stripes=False, x0=1, x1=30):
        body_mask(s, "red", x0=x0, x1=x1, r=2)
        for x in range(x0 + 3, x1 - 3):
            put(s, x, 2, "red_l")  # 西北高光侧
        if stripes:
            for x in range(x0 + 1, x1):
                put(s, x, 6, "white"); put(s, x, 9, "white")
        if intake:
            for x in (11, 12, 13):
                put(s, x, 2, "ink"); put(s, x, 13, "ink")
        if lights:
            for y in (4, 11):
                put(s, x1, y, "ice"); put(s, x1 - 1, y, "white")
            rect(s, x1, 6, x1, 9, "ink")  # 进气格栅
            for y in (4, 5, 10, 11):
                put(s, x0, y, "orange")
            put(s, x0, 7, "ink"); put(s, x0, 8, "ink")  # 双排气
        return s

    # 2 车身 + 灯组 + 侧进气
    s = new(VW, VH); red_body(s, lights=True, intake=True); L.append(s)
    # 3 引擎盖/尾盖顶面 + 双白赛车条纹
    s = new(VW, VH); red_body(s, stripes=True, x0=2, x1=29)
    rect(s, 10, 3, 19, 12, "red")
    for x in range(2, 29):
        put(s, x, 6, "white"); put(s, x, 9, "white")
    rect(s, 4, 3, 7, 3, "maroon"); rect(s, 4, 12, 7, 12, "maroon")  # 尾部散热
    L.append(s)

    def cockpit(s, x0, x1, y0, y1):
        rect(s, x0, y0, x1, y1, "navy")
        rect(s, x0 + 1, y0 + 1, x1 - 2, y1 - 1, "night")  # 深色座舱
        for k in range(3):
            put(s, x1 - k, y0 + 1 + k, "cyan")
        put(s, x1, y0 + 1, "ice")

    # 4 座舱下段 + 尾翼立柱
    s = new(VW, VH); cockpit(s, 10, 20, 3, 12)
    rect(s, 2, 4, 3, 4, "ink"); rect(s, 2, 11, 3, 11, "ink"); L.append(s)
    # 5 座舱上段 + 立柱
    s = new(VW, VH); cockpit(s, 11, 18, 4, 11)
    rect(s, 2, 4, 3, 4, "ink"); rect(s, 2, 11, 3, 11, "ink"); L.append(s)
    # 6 车顶（带条纹）+ 尾翼板
    s = new(VW, VH); round_rect(s, 12, 4, 16, 11, "red")
    for x in range(12, 17):
        put(s, x, 6, "white"); put(s, x, 9, "white")
    rect(s, 1, 1, 4, 14, "maroon"); L.append(s)
    # 7 尾翼顶面
    s = new(VW, VH); rect(s, 1, 1, 4, 14, "red")
    rect(s, 1, 1, 4, 1, "red_l"); rect(s, 1, 6, 4, 6, "white"); rect(s, 1, 9, 4, 9, "white")
    rect(s, 1, 14, 4, 14, "maroon")
    L.append(s)
    return L


def build_sedan():
    L = []
    s = new(VW, VH); rect(s, 3, 3, 28, 12, "night"); wheels(s, "ink", rows=(1, 2, 3)); L.append(s)
    # 1 下车身 + 镀铬保险杠
    s = new(VW, VH); body_mask(s, "tan", r=2); wheels(s, "ink", rows=(1,), hub="silver")
    rect(s, 1, 4, 1, 11, "silver"); rect(s, 30, 4, 30, 11, "silver"); L.append(s)

    def sand_body(s, lights=False, trim=False, x0=1, x1=30):
        body_mask(s, "sand", x0=x0, x1=x1, r=2)
        for x in range(x0 + 3, x1 - 3):
            put(s, x, 13, "tan")  # 背光侧
        if trim:
            for x in range(x0 + 3, x1 - 2):
                put(s, x, 2, "silver"); put(s, x, 13, "silver")
        if lights:
            rect(s, x1, 6, x1, 9, "silver")  # 镀铬格栅
            put(s, x1, 7, "concrete")
            for y in (3, 4, 11, 12):
                put(s, x1 - (1 if y in (3, 12) else 0), y, "white")
            for y in (3, 4, 11, 12):
                put(s, x0 + (1 if y in (3, 12) else 0), y, "red_l")
        return s

    s = new(VW, VH); sand_body(s, lights=True); L.append(s)            # 2 车身 + 圆灯
    s = new(VW, VH); sand_body(s, trim=True); L.append(s)              # 3 镀铬腰线
    # 4 引擎盖 / 座舱底座 / 后备箱（分缝明显）
    s = new(VW, VH); sand_body(s, x0=2, x1=29)
    rect(s, 22, 3, 22, 12, "tan"); rect(s, 8, 3, 8, 12, "tan")   # 引擎盖缝 / 后备箱缝
    rect(s, 24, 7, 28, 8, "tan"); put(s, 29, 7, "silver"); put(s, 29, 8, "silver")  # 引擎盖中脊 + 立标
    put(s, 21, 1 + 0, "ink"); put(s, 21, 14, "ink")  # 后视镜
    L.append(s)

    def cabin(s, x0, x1, y0, y1, wf, wr):
        round_rect(s, x0, y0, x1, y1, "sand")
        rect(s, x1 - wf + 1, y0, x1, y1, "navy")
        rect(s, x0, y0, x0 + wr - 1, y1, "navy")
        rect(s, x0, y0, x1, y0, "navy"); rect(s, x0, y1, x1, y1, "navy")
        mid = (x0 + x1) // 2
        put(s, mid, y0, "sand"); put(s, mid, y1, "sand")
        for k in range(min(wf, 3)):
            put(s, x1 - k, y0 + 1 + k, "cyan")
        put(s, x0 + 1, y0 + 1, "sky")
        for c in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
            put(s, c[0], c[1], T)

    s = new(VW, VH); cabin(s, 9, 21, 3, 12, 4, 3); L.append(s)        # 5 座舱下段
    s = new(VW, VH); cabin(s, 10, 20, 3, 12, 3, 2); L.append(s)       # 6 座舱上段
    s = new(VW, VH); round_rect(s, 10, 3, 19, 12, "sand", r=2)        # 7 车顶
    rect(s, 11, 3, 18, 3, "tan"); rect(s, 11, 12, 18, 12, "tan")      # 雨槽
    L.append(s)
    s = new(VW, VH); round_rect(s, 11, 4, 18, 11, "sand", r=2)        # 8 车顶穹面
    rect(s, 12, 5, 16, 5, "white")
    L.append(s)
    return L


# ---------------------------------------------------------------------------
# 4. 建筑（单层 48x48，16 层；街角小店，S 面与 E 面为临街店面，SE 切角为入口）
# ---------------------------------------------------------------------------
BW = 48


def in_footprint(x, y, inset=4, chamfer=7):
    lo, hi = inset, BW - 1 - inset
    if not (lo <= x <= hi and lo <= y <= hi):
        return False
    return (x - lo) + (y - lo) <= 2 * (hi - lo) - chamfer  # 东南切角


def face_of(x, y, inset=4):
    """返回周边像素所在立面：N/S/W/E/C(切角) 及沿立面的位置。"""
    lo, hi = inset, BW - 1 - inset
    if y == lo:
        return "N", x
    if x == lo:
        return "W", y
    if y == hi:
        return "S", x
    if x == hi:
        return "E", y
    return "C", x


def perimeter_pixels(inset=4, chamfer=7):
    pts = []
    for y in range(BW):
        for x in range(BW):
            if not in_footprint(x, y, inset, chamfer):
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if not in_footprint(x + dx, y + dy, inset, chamfer):
                    pts.append((x, y))
                    break
    return pts


def fill_footprint(img, col, inset=4, chamfer=7):
    for y in range(BW):
        for x in range(BW):
            if in_footprint(x, y, inset, chamfer):
                put(img, x, y, col)


def build_corner_shop():
    rnd = random.Random(48)
    L = []
    per = perimeter_pixels()
    # 0 深色地基（外扩 1px）
    s = new(BW, BW); fill_footprint(s, "slate", inset=3, chamfer=8); L.append(s)
    # 1 一楼踢脚
    s = new(BW, BW); fill_footprint(s, "silver")
    for (x, y) in per:
        put(s, x, y, "asphalt")
    L.append(s)

    def ground_floor(s, glass=True):
        fill_footprint(s, "silver")
        for (x, y) in per:
            f, p = face_of(x, y)
            if f in ("S", "E"):
                if glass and p % 7 not in (0, 1) and 6 < p < 41:
                    put(s, x, y, "cyan" if (p % 7 == 2) else "sky")  # 临街橱窗
                else:
                    put(s, x, y, "white" if f == "E" else "silver")
            elif f == "C":
                put(s, x, y, "navy")  # 切角入口门
            else:
                if glass and p % 9 in (4, 5) and 6 < p < 41:
                    put(s, x, y, "blue")
                else:
                    put(s, x, y, "concrete" if f == "N" else "silver")

    s = new(BW, BW); ground_floor(s); L.append(s)   # 2 橱窗下段
    s = new(BW, BW); ground_floor(s); L.append(s)   # 3 橱窗上段
    # 4 店招带（绿底黄字点阵）
    s = new(BW, BW); ground_floor(s, glass=False)
    for (x, y) in per:
        f, p = face_of(x, y)
        if f in ("S", "E", "C"):
            put(s, x, y, "yellow" if (p % 3 == 0 and 8 < p < 40) else "green")
    L.append(s)

    # 5/6 红白条纹遮阳棚（S/E 外挑）
    def awning(s, reach):
        fill_footprint(s, "silver")
        for y in range(BW):
            for x in range(BW):
                if in_footprint(x, y):
                    continue
                # 只在 S、E 两面与切角外侧外挑
                if in_footprint(x, y - reach, 4, 7) or in_footprint(x - reach, y, 4, 7) or \
                        in_footprint(x - reach, y - reach, 4, 7):
                    if y < 4 + 1 or x < 4 + 1:
                        continue
                    k = x if y > 40 else y  # 条纹垂直于墙面
                    put(s, x, y, "red_l" if (k // 2) % 2 == 0 else "white")
        for (x, y) in per:
            f, p = face_of(x, y)
            if f in ("S", "E", "C"):
                put(s, x, y, "red" if (p // 2) % 2 == 0 else "silver")

    s = new(BW, BW); awning(s, 3); L.append(s)
    s = new(BW, BW); awning(s, 1); L.append(s)
    # 7 楼层腰线 / 檐口（外挑 1px）
    s = new(BW, BW); fill_footprint(s, "brick", inset=3, chamfer=8)
    for (x, y) in perimeter_pixels(3, 8):
        put(s, x, y, "concrete")
    L.append(s)

    def brick_floor(s, layer, windows):
        fill_footprint(s, "brick")
        for (x, y) in per:
            f, p = face_of(x, y)
            col = "brick" if (layer + p // 4) % 3 else "brown"  # 砖缝错缝
            if windows and p % 8 in (3, 4, 5) and 6 < p < 42 and f != "C":
                col = "ice" if (p % 8 == 3 and layer % 2 == 0) else "navy"
            put(s, x, y, col)

    # 8-10 二楼；11 楼层线；12-13 三楼
    s = new(BW, BW); brick_floor(s, 8, False)
    for (x, y) in per:
        f, p = face_of(x, y)
        if p % 8 in (3, 4, 5) and 6 < p < 42 and f != "C":
            put(s, x, y, "silver")  # 窗台
    L.append(s)
    s = new(BW, BW); brick_floor(s, 9, True); L.append(s)
    s = new(BW, BW); brick_floor(s, 10, True); L.append(s)
    s = new(BW, BW); brick_floor(s, 11, False)
    for (x, y) in per:
        put(s, x, y, "concrete")
    L.append(s)
    s = new(BW, BW); brick_floor(s, 12, True); L.append(s)
    s = new(BW, BW); brick_floor(s, 13, True); L.append(s)

    # 14 屋面（灰水泥）+ 女儿墙 + 设备底部
    s = new(BW, BW); fill_footprint(s, "concrete")
    for y in range(BW):
        for x in range(BW):
            if in_footprint(x, y) and rnd.random() < 0.10:
                put(s, x, y, rnd.choice(["asphalt_l", "silver"]))
    for (x, y) in per:
        put(s, x, y, "brick")
    for (x, y) in perimeter_pixels(5, 9):
        put(s, x, y, "asphalt_l")  # 女儿墙内侧阴影
    rect(s, 10, 10, 17, 15, "asphalt_l")   # 空调外机 A 侧面
    rect(s, 22, 9, 27, 13, "asphalt_l")    # 空调外机 B 侧面
    disc(s, 33, 29, 2.2, "asphalt")        # 通风管道
    rect(s, 10, 27, 17, 34, "slate")       # 屋顶检修口
    rect(s, 18, 10, 21, 11, "slate")       # 管线
    L.append(s)
    # 15 女儿墙压顶 + 设备顶面
    s = new(BW, BW)
    for (x, y) in per:
        put(s, x, y, "silver")
    rect(s, 10, 10, 17, 14, "silver"); disc(s, 13.5, 12, 1.8, "slate"); put(s, 13, 12, "ink"); put(s, 14, 12, "ink")
    rect(s, 10, 10, 17, 10, "white")
    rect(s, 22, 9, 27, 12, "silver"); disc(s, 24.5, 10.5, 1.3, "slate"); rect(s, 22, 9, 27, 9, "white")
    disc(s, 33, 28, 2.2, "silver"); disc(s, 33, 28, 1.0, "ink")
    rect(s, 10, 27, 17, 33, "concrete"); rect(s, 10, 27, 17, 27, "silver"); rect(s, 13, 30, 14, 30, "slate")
    L.append(s)
    assert len(L) == 16
    return L


# ---------------------------------------------------------------------------
# 5. 道路瓦片集（16x16，6 列 x 4 行 = 24 块）
# ---------------------------------------------------------------------------
TS = 16
TILE_NAMES = [
    "asphalt", "asphalt_oil", "asphalt_manhole", "yellow_double_h", "yellow_double_v", "white_dash_h",
    "white_dash_v", "zebra_h", "zebra_v", "stop_line_h", "stop_line_v", "sidewalk",
    "curb_n", "curb_s", "curb_w", "curb_e", "corner_ne", "corner_nw",
    "corner_se", "corner_sw", "grass", "grass_flowers", "hedge", "sidewalk_hydrant",
]
TILE_DESC = {
    "asphalt": "沥青（基础路面，含颗粒噪点）",
    "asphalt_oil": "沥青 + 油渍（随机点缀用）",
    "asphalt_manhole": "沥青 + 井盖（路口中心点缀）",
    "yellow_double_h": "双黄实线·横向道路中线",
    "yellow_double_v": "双黄实线·纵向道路中线",
    "white_dash_h": "白色虚线·横向车道分隔",
    "white_dash_v": "白色虚线·纵向车道分隔",
    "zebra_h": "斑马线·铺在横向道路上（行人纵向通过）",
    "zebra_v": "斑马线·铺在纵向道路上（行人横向通过）",
    "stop_line_h": "停止线·横向道路（白色竖条位于瓦片东侧）",
    "stop_line_v": "停止线·纵向道路（白色横条位于瓦片南侧）",
    "sidewalk": "人行道（8px 方砖，无路缘）",
    "curb_n": "人行道 + 北侧路缘石（道路在北，受光立面）",
    "curb_s": "人行道 + 南侧路缘石（道路在南，背光立面）",
    "curb_w": "人行道 + 西侧路缘石（道路在西，受光立面）",
    "curb_e": "人行道 + 东侧路缘石（道路在东，背光立面）",
    "corner_ne": "路口转角·道路在北和东（东北圆角）",
    "corner_nw": "路口转角·道路在北和西（西北圆角）",
    "corner_se": "路口转角·道路在南和东（东南圆角）",
    "corner_sw": "路口转角·道路在南和西（西南圆角）",
    "grass": "草地",
    "grass_flowers": "草地 + 小花",
    "hedge": "灌木绿篱（不可通行装饰）",
    "sidewalk_hydrant": "人行道 + 红色消防栓",
}


def t_asphalt(seed):
    r = random.Random(seed)
    s = new(TS, TS, C("asphalt"))
    for y in range(TS):
        for x in range(TS):
            v = r.random()
            if v < 0.08:
                put(s, x, y, "asphalt_l")
            elif v < 0.13:
                put(s, x, y, "slate")
    return s


def t_sidewalk(seed):
    r = random.Random(seed)
    s = new(TS, TS, C("concrete"))
    for y in range(TS):
        for x in range(TS):
            if x % 8 == 0 or y % 8 == 0:
                put(s, x, y, "asphalt_l")          # 砖缝
            elif x % 8 == 1 or y % 8 == 1:
                put(s, x, y, "silver")             # 左上受光棱
            elif r.random() < 0.06:
                put(s, x, y, "asphalt_l")
    return s


def t_curb(road, round_corner=None, seed=0):
    """road: 道路所在方向集合，如 {'S','E'}；round_corner: 'SE' 等，转角圆角。"""
    s = t_sidewalk(seed)
    asp = t_asphalt(seed + 100)
    R = 4

    def is_road(x, y):
        if x < 0 and "W" in road: return True
        if x > 15 and "E" in road: return True
        if y < 0 and "N" in road: return True
        if y > 15 and "S" in road: return True
        if round_corner and 0 <= x <= 15 and 0 <= y <= 15:
            cx = 15 - R if "E" in round_corner else R
            cy = 15 - R if "S" in round_corner else R
            inx = x > cx if "E" in round_corner else x < cx
            iny = y > cy if "S" in round_corner else y < cy
            if inx and iny and (x - cx) ** 2 + (y - cy) ** 2 > R * R:
                return True
        return False

    for y in range(TS):
        for x in range(TS):
            if is_road(x, y):
                s.putpixel((x, y), asp.getpixel((x, y)))
                continue
            d1 = [(dx, dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1))
                  if is_road(x + dx, y + dy)]
            if d1:
                # 立面朝向：朝南/东 → 背光；朝北/西 → 受光
                dx = sum(d[0] for d in d1); dy = sum(d[1] for d in d1)
                put(s, x, y, "slate" if (dx + dy) > 0 else "white")
                continue
            near2 = any(is_road(x + dx, y + dy) for dx in range(-2, 3) for dy in range(-2, 3))
            if near2:
                put(s, x, y, "silver")
    return s


def t_grass(seed, flowers=False):
    r = random.Random(seed)
    s = new(TS, TS, C("grass"))
    for y in range(TS):
        for x in range(TS):
            v = r.random()
            if v < 0.10:
                put(s, x, y, "green")
            elif v < 0.16:
                put(s, x, y, "lime")
                put(s, x, y + 1, "green")
    if flowers:
        for (x, y, c) in ((3, 4, "yellow"), (11, 2, "white"), (7, 10, "salmon"), (13, 12, "yellow"), (2, 13, "white")):
            put(s, x, y, c); put(s, x + 1, y + 1, "green")
    return s


def build_tiles():
    tiles = {}
    tiles["asphalt"] = t_asphalt(1)
    s = t_asphalt(2)
    for (x, y) in ((6, 6), (7, 6), (8, 6), (5, 7), (6, 7), (7, 7), (8, 7), (9, 7), (6, 8), (7, 8), (8, 8), (9, 8), (7, 9), (10, 9)):
        put(s, x, y, "night")
    put(s, 7, 7, "steel"); tiles["asphalt_oil"] = s
    s = t_asphalt(3); disc(s, 7.5, 7.5, 5, "slate"); disc(s, 7.5, 7.5, 4, "asphalt_l")
    for k in (5, 7, 9, 11):
        rect(s, 4, k - 1, 11, k - 1, "asphalt"); rect(s, k - 1, 4, k - 1, 11, "asphalt")
    for (x, y) in ((5, 5), (6, 4)):
        put(s, x, y, "concrete")  # 左上高光
    tiles["asphalt_manhole"] = s
    s = t_asphalt(4); rect(s, 0, 6, 15, 6, "yellow"); rect(s, 0, 9, 15, 9, "yellow")
    for x in range(0, 16, 5):
        put(s, x, 6, "ochre"); put(s, x + 2, 9, "ochre")  # 磨损
    tiles["yellow_double_h"] = s
    s = t_asphalt(5); rect(s, 6, 0, 6, 15, "yellow"); rect(s, 9, 0, 9, 15, "yellow")
    for y in range(0, 16, 5):
        put(s, 6, y, "ochre"); put(s, 9, y + 2, "ochre")
    tiles["yellow_double_v"] = s
    s = t_asphalt(6); rect(s, 0, 7, 7, 8, "white"); put(s, 3, 8, "silver"); tiles["white_dash_h"] = s
    s = t_asphalt(7); rect(s, 7, 0, 8, 7, "white"); put(s, 8, 4, "silver"); tiles["white_dash_v"] = s
    s = t_asphalt(8)
    for y0 in (2, 10):
        rect(s, 2, y0, 13, y0 + 3, "white"); rect(s, 2, y0 + 3, 13, y0 + 3, "silver")
    put(s, 6, 3, "silver"); put(s, 10, 12, "silver"); tiles["zebra_h"] = s
    s = t_asphalt(9)
    for x0 in (2, 10):
        rect(s, x0, 2, x0 + 3, 13, "white"); rect(s, x0 + 3, 2, x0 + 3, 13, "silver")
    put(s, 3, 6, "silver"); put(s, 12, 10, "silver"); tiles["zebra_v"] = s
    s = t_asphalt(10); rect(s, 12, 0, 13, 15, "white"); tiles["stop_line_h"] = s
    s = t_asphalt(11); rect(s, 0, 12, 15, 13, "white"); tiles["stop_line_v"] = s
    tiles["sidewalk"] = t_sidewalk(12)
    tiles["curb_n"] = t_curb({"N"}, seed=13)
    tiles["curb_s"] = t_curb({"S"}, seed=14)
    tiles["curb_w"] = t_curb({"W"}, seed=15)
    tiles["curb_e"] = t_curb({"E"}, seed=16)
    tiles["corner_ne"] = t_curb({"N", "E"}, "NE", seed=17)
    tiles["corner_nw"] = t_curb({"N", "W"}, "NW", seed=18)
    tiles["corner_se"] = t_curb({"S", "E"}, "SE", seed=19)
    tiles["corner_sw"] = t_curb({"S", "W"}, "SW", seed=20)
    tiles["grass"] = t_grass(21)
    tiles["grass_flowers"] = t_grass(22, flowers=True)
    s = t_grass(23)
    r = random.Random(23)
    for (cx, cy) in ((4, 4), (11, 5), (6, 11), (12, 12)):
        disc(s, cx + 1, cy + 1, 3.6, "forest")       # 东南阴影
        disc(s, cx, cy, 3.6, "green")
        disc(s, cx - 1, cy - 1, 2, "grass")
        put(s, cx - 2, cy - 2, "lime"); put(s, cx - 1, cy - 2, "lime")
    for _ in range(10):
        put(s, r.randrange(16), r.randrange(16), "forest")
    tiles["hedge"] = s
    s = t_sidewalk(24)
    disc(s, 8.5, 9.5, 3, "ink")              # 阴影（东南）
    disc(s, 7.5, 8.5, 3, "red")
    disc(s, 7.5, 8.5, 2, "red_l")
    put(s, 6, 7, "salmon"); put(s, 7, 7, "salmon")
    rect(s, 4, 8, 4, 9, "silver"); rect(s, 11, 8, 11, 9, "silver")  # 侧接口
    put(s, 7, 8, "maroon"); put(s, 8, 9, "maroon")
    tiles["sidewalk_hydrant"] = s
    cols = 6
    out = new(cols * TS, (len(TILE_NAMES) + cols - 1) // cols * TS)
    for i, n in enumerate(TILE_NAMES):
        out.paste(tiles[n], ((i % cols) * TS, (i // cols) * TS))
    return out, tiles


# ---------------------------------------------------------------------------
# 6. 角色：16x16 x 4 帧顶视步行循环（朝 +X）
# ---------------------------------------------------------------------------
def build_player():
    """顶视角色：白 T 恤 + 牛仔裤 + 深棕短发，朝 +X。实际身宽 10 px（肩宽），前后厚 5 px。"""
    frames = []
    # 步态：(左腿, 右腿, 左臂, 右臂) 正值=向前(+X)；手臂与对侧腿同向摆动
    gait = [(0, 0, 0, 0), (3, -2, -2, 2), (0, 0, 0, 0), (-2, 3, 2, -2)]
    for (ll, rl, la, ra) in gait:
        s = new(16, 16)
        # 腿（左腿在 -Y 侧），前伸用亮蓝，后撤用深蓝，鞋为墨色
        for (leg, y0) in ((ll, 5), (rl, 9)):
            if leg > 0:
                rect(s, 9, y0, 9 + leg, y0 + 1, "blue"); rect(s, 9 + leg, y0, 9 + leg, y0 + 1, "slate")
            elif leg < 0:
                rect(s, 5 + leg, y0, 5, y0 + 1, "navy"); rect(s, 5 + leg, y0, 5 + leg, y0 + 1, "slate")
        # 躯干/肩膀：10 px 宽（Y 向），西北受光
        rect(s, 5, 4, 9, 11, "white"); rect(s, 6, 3, 8, 12, "white")
        rect(s, 9, 4, 9, 11, "silver"); rect(s, 6, 12, 8, 12, "silver"); put(s, 8, 11, "silver")
        # 手臂：袖子 + 手（肤色），随步态前后摆
        for (arm, y) in ((la, 2), (ra, 13)):
            x0, x1 = sorted((7, 7 + arm))
            rect(s, x0, y, x1, y, "tan")
            put(s, 7, y, "white" if y == 2 else "silver")
            put(s, 7 + arm, y, "sand" if y == 2 else "tan")
        # 头：4x4 圆角深棕短发，前额露肤色
        rect(s, 6, 6, 9, 9, "brown")
        put(s, 6, 6, "brick"); put(s, 7, 6, "brick"); put(s, 6, 7, "brick")
        put(s, 10, 7, "tan"); put(s, 10, 8, "tan")
        frames.append(outline(s))  # 平面精灵烘焙 1px 墨色描边（GBA 可读性）
    return frames


# ---------------------------------------------------------------------------
# 7. 特效
# ---------------------------------------------------------------------------
def build_tire_mark():
    s = new(32, 16)
    r = random.Random(77)
    for y0 in (2, 11):
        for x in range(32):
            # 从左（旧）到右（新）由稀疏抖动到连续
            dens = x / 31
            for y in (y0, y0 + 1, y0 + 2):
                if r.random() < 0.15 + dens * 0.85:
                    put(s, x, y, "ink" if (y == y0 + 1 or r.random() < 0.5) else "night")
    return s


def build_explosion():
    frames = []
    r = random.Random(99)
    spec = [  # (半径, 外圈色, 中圈色, 核心色, 烟雾比例)
        (3.0, "orange", "yellow", "white", 0.0),
        (5.0, "red_l", "orange", "yellow", 0.0),
        (6.5, "red", "orange", "yellow", 0.15),
        (7.2, "asphalt", "red", "orange", 0.5),
        (7.5, "concrete", "asphalt_l", "asphalt", 0.85),
        (7.5, "silver", "concrete", "asphalt_l", 1.0),
    ]
    for i, (R, c0, c1, c2, smoke) in enumerate(spec):
        s = new(16, 16)
        blobs = [(7.5, 7.5, R)] + [(7.5 + math.cos(a) * R * 0.45, 7.5 + math.sin(a) * R * 0.45, R * 0.55)
                                    for a in [r.uniform(0, 6.28) for _ in range(5)]]
        for y in range(16):
            for x in range(16):
                d = min(math.hypot(x - bx, y - by) / br for bx, by, br in blobs)
                if d > 1:
                    continue
                if i == 5 and (x + y) % 2 == 0:  # 末帧棋盘抖动消散
                    continue
                if i == 4 and d > 0.8 and (x + y) % 2 == 0:
                    continue
                col = c0 if d > 0.7 else (c1 if d > 0.38 else c2)
                # 西北受光：左上偏亮
                if (x - 7.5) + (y - 7.5) < -R * 0.6 and d > 0.38:
                    col = LIGHTER[col]
                if (x - 7.5) + (y - 7.5) > R * 0.7:
                    col = DARKER[col]
                put(s, x, y, col)
        if i == 0:
            for (x, y) in ((7, 1), (8, 14), (1, 8), (14, 7), (3, 3), (12, 12), (12, 3), (3, 12)):
                put(s, x, y, "yellow")  # 火星
        if i == 1:
            for (x, y) in ((1, 2), (14, 1), (0, 12), (15, 14)):
                put(s, x, y, "orange")
        frames.append(s)
    return frames


# ---------------------------------------------------------------------------
# 8. HUD（128x64 图集）
# ---------------------------------------------------------------------------
HUD_REGIONS = {}


def star(img, ox, oy, lit):
    shape = [
        "....#....",
        "....#....",
        "...###...",
        "#########",
        ".#######.",
        "..#####..",
        "..##.##..",
        ".##...##.",
        ".#.....#.",
    ]
    body, hi, edge = ("yellow", "white", "ochre") if lit else ("asphalt_l", "concrete", "slate")
    for y, row in enumerate(shape):
        for x, ch in enumerate(row):
            if ch != "#":
                continue
            col = body
            if x + y < 7:
                col = hi
            if x + y > 10 or y >= 7:
                col = edge
            put(img, ox + x, oy + y, col)


def bar_frame(img, ox, oy, w, h, icon):
    rect(img, ox, oy, ox + w - 1, oy + h - 1, "ink")
    rect(img, ox + 1, oy + 1, ox + w - 2, oy + h - 2, "silver")
    rect(img, ox + 1, oy + h - 2, ox + w - 2, oy + h - 2, "concrete")
    rect(img, ox + w - 2, oy + 1, ox + w - 2, oy + h - 2, "concrete")
    rect(img, ox + 1, oy + 1, ox + w - 3, oy + 1, "white")
    rect(img, ox + 9, oy + 2, ox + w - 3, oy + h - 3, "night")   # 槽位（透明感暗底）
    # 图标
    if icon == "heart":
        for (x, y) in ((2, 2), (3, 2), (5, 2), (6, 2), (1, 3), (2, 3), (3, 3), (4, 3), (5, 3), (6, 3), (7, 3),
                       (2, 4), (3, 4), (4, 4), (5, 4), (6, 4), (3, 5), (4, 5), (5, 5), (4, 6)):
            if oy + y < oy + h - 1:
                put(img, ox + x, oy + y - 1, "red_l")
        put(img, ox + 2, oy + 1, "salmon")
    else:
        for (x, y) in ((2, 1), (3, 1), (4, 1), (5, 1), (6, 1), (2, 2), (3, 2), (4, 2), (5, 2), (6, 2),
                       (2, 3), (3, 3), (4, 3), (5, 3), (6, 3), (3, 4), (4, 4), (5, 4), (4, 5)):
            put(img, ox + x, oy + y, "sky")
        put(img, ox + 3, oy + 2, "ice"); put(img, ox + 2, oy + 1, "cyan")


def build_hud():
    s = new(128, 64)
    star(s, 0, 0, True); HUD_REGIONS["star_lit"] = [0, 0, 9, 9]
    star(s, 10, 0, False); HUD_REGIONS["star_dim"] = [10, 0, 9, 9]
    bar_frame(s, 0, 12, 56, 8, "heart"); HUD_REGIONS["health_frame"] = [0, 12, 56, 8]
    HUD_REGIONS["health_fill_area"] = [9, 14, 45, 4]
    bar_frame(s, 0, 22, 56, 8, "shield"); HUD_REGIONS["armor_frame"] = [0, 22, 56, 8]
    HUD_REGIONS["armor_fill_area"] = [9, 24, 45, 4]
    # 填充条（Godot 中用 TextureProgressBar 的 progress 贴图，或 NinePatch 横向拉伸）
    rect(s, 0, 32, 44, 35, "red_l"); rect(s, 0, 32, 44, 32, "salmon"); rect(s, 0, 35, 44, 35, "red")
    HUD_REGIONS["health_fill"] = [0, 32, 45, 4]
    rect(s, 0, 38, 44, 41, "sky"); rect(s, 0, 38, 44, 38, "cyan"); rect(s, 0, 41, 44, 41, "blue")
    HUD_REGIONS["armor_fill"] = [0, 38, 45, 4]
    # 武器槽 24x20
    ox, oy = 0, 44
    rect(s, ox, oy, ox + 23, oy + 19, "ink"); rect(s, ox + 1, oy + 1, ox + 22, oy + 18, "steel")
    rect(s, ox + 1, oy + 1, ox + 22, oy + 1, "steel_l"); rect(s, ox + 1, oy + 1, ox + 1, oy + 18, "steel_l")
    rect(s, ox + 3, oy + 3, ox + 20, oy + 16, "navy")
    # 手枪剪影
    rect(s, ox + 6, oy + 7, ox + 17, oy + 9, "silver"); rect(s, ox + 6, oy + 10, ox + 9, oy + 13, "concrete")
    rect(s, ox + 6, oy + 7, ox + 17, oy + 7, "white"); put(s, ox + 17, oy + 9, "concrete")
    HUD_REGIONS["weapon_slot"] = [0, 44, 24, 20]
    # 小地图边框 48x48（内框 40x40 透明）
    ox, oy, M = 64, 0, 48
    rect(s, ox, oy, ox + M - 1, oy + M - 1, "ink")
    rect(s, ox + 1, oy + 1, ox + M - 2, oy + M - 2, "steel")
    rect(s, ox + 1, oy + 1, ox + M - 2, oy + 1, "steel_l"); rect(s, ox + 1, oy + 1, ox + 1, oy + M - 2, "steel_l")
    rect(s, ox + 1, oy + M - 2, ox + M - 2, oy + M - 2, "slate"); rect(s, ox + M - 2, oy + 1, ox + M - 2, oy + M - 2, "slate")
    rect(s, ox + 3, oy + 3, ox + M - 4, oy + M - 4, "ink")
    for y in range(oy + 4, oy + M - 4):
        for x in range(ox + 4, ox + M - 4):
            s.putpixel((x, y), T)
    for (x, y) in ((1, 1), (M - 2, 1), (1, M - 2), (M - 2, M - 2)):  # 铆钉
        put(s, ox + x, oy + y, "white")
    # 北向标记 N
    N = ["#..#", "##.#", "#.##", "#..#", "#..#"]
    rect(s, ox + 19, oy + 0, ox + 26, oy + 6, "ink")
    rect(s, ox + 20, oy + 0, ox + 25, oy + 5, "red")
    rect(s, ox + 20, oy + 0, ox + 25, oy + 0, "red_l")
    for yy, row in enumerate(N):
        for xx, ch in enumerate(row):
            if ch == "#":
                put(s, ox + 21 + xx, oy + 1 + yy, "white")
    HUD_REGIONS["minimap_border"] = [64, 0, 48, 48]
    HUD_REGIONS["minimap_inner"] = [68, 4, 40, 40]
    return s


# ---------------------------------------------------------------------------
# 9. Sprite-Stacking 渲染（预览 & 参考实现，与 Godot 运行时逻辑一致）
# ---------------------------------------------------------------------------
def render_stack(layers, angle_deg, layer_offset_y=-1, pad=4):
    """angle_deg 与 Godot rotation_degrees 同义（y 轴向下，正值顺时针）。
    返回 (图像, 底层中心在图像中的坐标, 阴影遮罩)。逻辑分辨率 1x 渲染，完全保留像素格。"""
    rot = [L.rotate(-angle_deg, resample=NEAREST, expand=True) for L in layers]
    rw, rh = rot[0].size
    n = len(layers)
    W = rw + 2 * pad
    H = rh + 2 * pad + n * abs(layer_offset_y)
    out = new(W, H)
    base = (pad + rw // 2, H - pad - rh + rh // 2)
    for i, r in enumerate(rot):
        out.alpha_composite(r, (pad, H - pad - rh + i * layer_offset_y))
    shadow = new(W, H)
    for r in rot:
        shadow.alpha_composite(r, (pad, H - pad - rh))
    return out, base, shadow.getchannel("A")


def draw_shadow(canvas, mask, at, offset=(2, 2), dither=True):
    """柔和阴影：核心区用背景色压暗两档，边缘一圈棋盘抖动压暗一档（无模糊、无半透明）。"""
    m_core = mask.point(lambda a: 255 if a else 0)
    m_ring = m_core.filter(ImageFilter.MaxFilter(3))
    px = canvas.load()
    cw, ch = canvas.size
    mc = m_core.load(); mr = m_ring.load()
    w, h = mask.size
    for y in range(h):
        for x in range(w):
            X, Y = at[0] + x + offset[0], at[1] + y + offset[1]
            if not (0 <= X < cw and 0 <= Y < ch):
                continue
            p = px[X, Y]
            if p[3] == 0 or p[:3] not in RGB2NAME:
                continue
            nm = RGB2NAME[p[:3]]
            if mc[x, y]:
                px[X, Y] = C(DARKER[DARKER[nm]] if nm not in ("night", "ink") else "ink")
            elif mr[x, y] and (not dither or (X + Y) % 2 == 0):
                px[X, Y] = C(DARKER[nm])


def outline(img, col="ink"):
    """预览用 1px 外描边（对应 Godot 中 SubViewport 后处理描边，可选）。"""
    a = img.getchannel("A").point(lambda v: 255 if v else 0)
    d = a.filter(ImageFilter.MaxFilter(3))
    o = new(*img.size)
    o.paste(Image.new("RGBA", img.size, C(col)), (0, 0), d)
    o.alpha_composite(img)
    return o


def place_stack(canvas, layers, angle, center, shadow=True, out_line=True, offset=(1, 2)):
    img, base, mask = render_stack(layers, angle)
    if out_line:
        img = outline(img)
    at = (center[0] - base[0], center[1] - base[1])
    if shadow:
        draw_shadow(canvas, mask, at, offset)
    canvas.alpha_composite(img, at)


# ---------------------------------------------------------------------------
# 10. 文字（像素字体，无抗锯齿）
# ---------------------------------------------------------------------------
FONT_PATH = os.path.join(ROOT, "fonts", "PressStart2P-Regular.ttf")


def font(px=8):
    try:
        return ImageFont.truetype(FONT_PATH, px)
    except OSError:
        return ImageFont.load_default()


def text(canvas, xy, s, col="white", k=1, px=8, shadow="ink"):
    f = font(px)
    tmp_d = ImageDraw.Draw(new(1, 1))
    tmp_d.fontmode = "1"
    bb = tmp_d.textbbox((0, 0), s, font=f)
    w, h = bb[2] + 2, bb[3] + 2
    t = new(w, h)
    d = ImageDraw.Draw(t)
    d.fontmode = "1"
    if shadow:
        d.text((1, 1), s, font=f, fill=C(shadow))
    d.text((0, 0), s, font=f, fill=C(col))
    t = scale(t, k)
    canvas.alpha_composite(t, xy)
    return t.size


# ---------------------------------------------------------------------------
# 11. 预览图
# ---------------------------------------------------------------------------
def checker_bg(w, h, a="asphalt", b="asphalt"):
    return new(w, h, C(a))


def tile_fill(w, h, tile):
    out = new(w, h)
    for y in range(0, h, TS):
        for x in range(0, w, TS):
            out.paste(tile, (x, y))
    return out


def panel(canvas, x0, y0, x1, y1, title=None):
    rect(canvas, x0, y0, x1, y1, "ink")
    rect(canvas, x0 + 2, y0 + 2, x1 - 2, y1 - 2, "night")
    rect(canvas, x0 + 2, y0 + 2, x1 - 2, y0 + 3, "slate")
    if title:
        text(canvas, (x0 + 12, y0 + 12), title, "yellow", k=2)


def vehicles_preview(vehicles, tiles):
    angles = [0, 35, 125, 225]
    K = 5
    cell = 56            # 逻辑像素
    W = 1120
    rows_h = []
    H = 124 + len(vehicles) * 420 + 20
    cv = new(W, H, C("night"))
    text(cv, (32, 28), "PINK SIREN  SPRITE-STACK VEHICLES", "yellow", k=3)
    text(cv, (32, 70), "slice 32x16 px  layer_offset_y -1  facing +X", "silver", k=2)
    text(cv, (32, 92), "key light NW 315  bottom AO / top highlight  x5 nearest", "concrete", k=1)
    y = 120
    for (key, meta, layers) in vehicles:
        panel(cv, 20, y, W - 20, y + 400)
        text(cv, (40, y + 18), f"{meta['label']}", "white", k=2)
        text(cv, (40 + 16 * (len(meta['label']) + 1) , y + 22), f"{len(layers)} slices  {len(layers)*32}x16", "cyan", k=1)
        # 角度单元：沥青底
        for j, a in enumerate(angles):
            bx = 40 + j * (cell * K + 10) - (0 if j == 0 else 0)
            bx = 40 + j * 265
            by = y + 48
            cw_l, ch_l = 52, 50
            sub = tile_fill(cw_l, ch_l, tiles["asphalt"])
            place_stack(sub, layers, a, (cw_l // 2, ch_l // 2 + 8))
            sub = scale(sub, K)
            cv.alpha_composite(sub.crop((0, 0, 255, 250)), (bx, by))
            rect(cv, bx, by + 250, bx + 254, by + 272, "slate")
            text(cv, (bx + 8, by + 253), f"ROT {a} DEG", "yellow", k=2)
        # 切片条带
        strip = sheet(layers)
        sk = 3
        sy = y + 344
        text(cv, (40, sy - 14), "slices 0 -> N-1  (bottom -> top)", "concrete", k=1)
        for i, L in enumerate(layers):
            sx = 40 + i * (32 * sk + 6)
            rect(cv, sx - 1, sy - 1, sx + 32 * sk, sy + 16 * sk, "slate")
            cv.alpha_composite(scale(L, sk), (sx, sy))
        y += 420
    return cv


def build_gba_scene(tiles, vehicles, shop, player, boom, tire, hud):
    """240x160 GBA 原生分辨率场景：十字路口小街区。"""
    m = [["grass"] * 15 for _ in range(10)]
    for r in range(10):
        for c in range(15):
            if (r + c * 3) % 7 == 0:
                m[r][c] = "grass_flowers"
    # 横向道路 rows 5-7，纵向道路 cols 6-8
    for c in range(15):
        m[5][c] = "asphalt"; m[6][c] = "yellow_double_h"; m[7][c] = "asphalt"
        m[4][c] = "curb_s"; m[8][c] = "curb_n"
    for r in range(10):
        if r in (5, 6, 7):
            continue
        m[r][6] = "asphalt"; m[r][7] = "yellow_double_v"; m[r][8] = "asphalt"
        if r not in (4, 8):
            m[r][5] = "curb_e"; m[r][9] = "curb_w"
    for r in (5, 6, 7):
        for c in (6, 7, 8):
            m[r][c] = "asphalt"
    m[6][7] = "asphalt_manhole"
    for r in (5, 6, 7):
        m[r][4] = "zebra_h"; m[r][10] = "zebra_h"
    for c in (6, 7, 8):
        m[3][c] = "zebra_v"; m[9][c] = "zebra_v"
    m[5][3] = "stop_line_h"; m[7][3] = "asphalt"
    m[2][8] = "stop_line_v"
    m[4][5] = "corner_se"; m[4][9] = "corner_sw"; m[8][5] = "corner_ne"; m[8][9] = "corner_nw"
    for r in (1, 2, 3):
        for c in (2, 3, 4):
            m[r][c] = "sidewalk"
    m[0][2] = m[0][3] = m[0][4] = "hedge"
    m[1][0] = m[2][0] = "hedge"
    m[4][12] = "sidewalk_hydrant"
    m[7][12] = "asphalt_oil"
    m[2][12] = m[2][13] = "hedge"
    scn = new(240, 160)
    for r in range(10):
        for c in range(15):
            scn.paste(tiles[m[r][c]], (c * 16, r * 16))
    # 轮胎印（漂移车后方）
    tm = tire.rotate(-35, resample=NEAREST, expand=True)
    ca, sa = math.cos(math.radians(35)), math.sin(math.radians(35))
    for k in (0,):  # 可按需追加多段首尾相接，最新一段紧贴后轮
        cx = 126 - (14 + 16 + 32 * k) * ca
        cy = 100 - (14 + 16 + 32 * k) * sa
        scn.alpha_composite(tm, (round(cx - tm.size[0] / 2), round(cy - tm.size[1] / 2)))
    # 建筑
    place_stack(scn, shop, 0, (56, 40), offset=(2, 3))
    # 载具
    V = {k: L for (k, _, L) in vehicles}
    place_stack(scn, V["sedan"], 180, (180, 88))
    place_stack(scn, V["police_cruiser"], 0, (44, 120))
    place_stack(scn, V["sports_car"], 35, (126, 100))
    place_stack(scn, V["sedan"], 90, (103, 40))
    # 角色
    pl = outline(player[1].rotate(-90, resample=NEAREST, expand=True))
    scn.alpha_composite(pl, (148, 58))
    # 爆炸
    scn.alpha_composite(boom[2], (196, 44))
    scn.alpha_composite(boom[4], (206, 36))
    # HUD
    def crop(name):
        x, y, w, h = HUD_REGIONS[name]
        return hud.crop((x, y, x + w, y + h))
    scn.alpha_composite(crop("health_frame"), (4, 4))
    scn.alpha_composite(crop("health_fill").crop((0, 0, 34, 4)), (13, 6))
    scn.alpha_composite(crop("armor_frame"), (4, 13))
    scn.alpha_composite(crop("armor_fill").crop((0, 0, 20, 4)), (13, 15))
    for i in range(6):
        scn.alpha_composite(crop("star_lit" if i < 2 else "star_dim"), (176 + i * 10, 4))
    text(scn, (176, 16), "$01250", "lime")
    # 小地图（48x48 原生尺寸，内框 40x40）
    mm = new(40, 40, C("forest"))
    rect(mm, 0, 14, 39, 20, "asphalt"); rect(mm, 17, 0, 23, 39, "asphalt")
    rect(mm, 0, 17, 39, 17, "ochre"); rect(mm, 20, 0, 20, 39, "ochre")
    rect(mm, 5, 4, 12, 11, "brick"); rect(mm, 5, 4, 12, 4, "tan")
    for (x, y) in ((20, 15), (19, 16), (20, 16), (21, 16)):
        put(mm, x, y, "white")                     # 玩家箭头
    put(mm, 31, 6, "red_l"); put(mm, 32, 6, "red_l"); put(mm, 31, 7, "red_l"); put(mm, 32, 7, "red_l")
    mmap = new(48, 48); mmap.paste(mm, (4, 4)); mmap.alpha_composite(crop("minimap_border"))
    scn.alpha_composite(mmap, (240 - 52, 160 - 52))
    return scn


def world_preview(tiles, tileset_img, vehicles, shop, player, boom, tire, hud):
    W, H = 1400, 1560
    cv = new(W, H, C("night"))
    text(cv, (32, 28), "PINK SIREN  WORLD / TILES / UI", "yellow", k=3)
    text(cv, (32, 72), "GBA 240x160 native | tile 16x16 | 32-colour palette | nearest-neighbour only", "silver")
    # --- GBA 场景 x4
    scn = build_gba_scene(tiles, vehicles, shop, player, boom, tire, hud)
    panel(cv, 20, 100, 1000, 800, "GBA SCREEN MOCK 240x160 (x4)")
    rect(cv, 34, 142, 34 + 960 + 3, 142 + 640 + 3, "ink")
    cv.alpha_composite(scale(scn, 4), (36, 144))
    # --- 色板
    panel(cv, 1010, 100, 1380, 800, "PALETTE 32")
    for i, (n, hx) in enumerate(PALETTE):
        cx = 1030 + (i % 4) * 86
        cy = 146 + (i // 4) * 80
        rect(cv, cx - 2, cy - 2, cx + 41, cy + 41, "ink")
        rect(cv, cx, cy, cx + 39, cy + 39, n)
        text(cv, (cx, cy + 46), f"{i:02d}", "white")
        text(cv, (cx, cy + 58), hx.upper(), "concrete")
    # --- 建筑多角度
    panel(cv, 20, 812, 1380, 1160, "CORNER SHOP 48x48x16 STACK (x3)")
    for j, a in enumerate([0, 35, 125, 225]):
        sub = tile_fill(96, 96, tiles["sidewalk"])
        place_stack(sub, shop, a, (48, 56), offset=(2, 3))
        bx = 36 + j * 296
        rect(cv, bx - 2, 852, bx + 288 + 1, 852 + 288 + 1, "ink")
        cv.alpha_composite(scale(sub, 3), (bx, 854))
        rect(cv, bx, 1112, bx + 160, 1140, "ink")
        text(cv, (bx + 8, 1118), f"ROT {a} DEG", "yellow", k=2)
    # 建筑切片（1:1 全尺寸，0-15）
    for i, L in enumerate(shop):
        sx = 1222 + (i % 3) * 52
        sy = 852 + (i // 3) * 50
        rect(cv, sx - 1, sy - 1, sx + 48, sy + 48, "slate")
        cv.alpha_composite(L, (sx, sy))
        text(cv, (sx + 1, sy + 1), f"{i}", "yellow", shadow="ink")
    text(cv, (1326, 1110), "slices", "concrete")
    text(cv, (1326, 1124), "1:1", "concrete")
    # --- 瓦片集
    panel(cv, 20, 1172, 640, 1540, "ROAD TILESET 16x16 (x3)")
    ts = scale(tileset_img, 3)
    rect(cv, 38, 1212, 38 + ts.size[0] + 3, 1212 + ts.size[1] + 3, "ink")
    cv.alpha_composite(ts, (40, 1214))
    for c in range(1, 6):
        rect(cv, 40 + c * 48 - 1, 1214, 40 + c * 48 - 1, 1214 + 192 - 1, "ink")
    for r in range(1, 4):
        rect(cv, 40, 1214 + r * 48 - 1, 40 + 288 - 1, 1214 + r * 48 - 1, "ink")
    for i in range(len(TILE_NAMES)):
        tx = 40 + (i % 6) * 48
        ty = 1214 + (i // 6) * 48
        lw = 8 * len(str(i)) + 3
        rect(cv, tx, ty, tx + lw, ty + 10, "ink")
        text(cv, (tx + 2, ty + 2), f"{i}", "yellow", shadow=None)
    # 瓦片拼装示例：5x5 十字路口（x3）
    mini = [
        ["curb_e", "asphalt", "yellow_double_v", "asphalt", "curb_w"],
        ["corner_se", "zebra_v", "zebra_v", "zebra_v", "corner_sw"],
        ["zebra_h", "asphalt", "asphalt_manhole", "asphalt", "zebra_h"],
        ["corner_ne", "zebra_v", "zebra_v", "zebra_v", "corner_nw"],
        ["curb_e", "asphalt", "yellow_double_v", "asphalt", "curb_w"],
    ]
    mi = new(80, 80)
    for r, row in enumerate(mini):
        for c, n in enumerate(row):
            mi.paste(tiles[n], (c * 16, r * 16))
    rect(cv, 358, 1212, 358 + 160 + 3, 1212 + 160 + 3, "ink")
    cv.alpha_composite(scale(mi, 2), (360, 1214))
    text(cv, (530, 1220), "5x5", "concrete")
    text(cv, (530, 1234), "cross", "concrete")
    text(cv, (530, 1248), "-roads", "concrete")
    text(cv, (530, 1262), "(x2)", "concrete")
    # 索引表（3 列 x 8 行，全名）
    for i, n in enumerate(TILE_NAMES):
        col, row = i // 8, i % 8
        tx = 40 + col * 200
        ty = 1418 + row * 14
        text(cv, (tx, ty), f"{i:>2}", "yellow", shadow=None)
        text(cv, (tx + 24, ty), n, "white" if i % 2 == 0 else "silver", shadow=None)
    # --- 角色 / 特效 / HUD
    panel(cv, 652, 1172, 1380, 1540, "CHARACTER / VFX / HUD")
    for i, f in enumerate(player):
        bx = 672 + i * 72
        rect(cv, bx - 2, 1214 - 2, bx + 64 + 1, 1214 + 64 + 1, "slate")
        sub = tile_fill(16, 16, tiles["sidewalk"]); sub.alpha_composite(f)
        cv.alpha_composite(scale(sub, 4), (bx, 1214))
        text(cv, (bx, 1284), f"walk{i}", "silver")
    for i, f in enumerate(boom):
        bx = 672 + i * 72
        rect(cv, bx - 2, 1310 - 2, bx + 64 + 1, 1310 + 64 + 1, "slate")
        sub = tile_fill(16, 16, tiles["asphalt"]); sub.alpha_composite(f)
        cv.alpha_composite(scale(sub, 4), (bx, 1310))
        text(cv, (bx, 1380), f"fx{i}", "silver")
    sub = tile_fill(32, 16, tiles["asphalt"]); sub.alpha_composite(tire)
    rect(cv, 970, 1212, 970 + 128 + 1, 1214 + 64 + 1, "slate")
    cv.alpha_composite(scale(sub, 4), (972, 1214))
    text(cv, (972, 1284), "tire_mark", "silver")
    hb = new(128, 64, C("slate")); hb.alpha_composite(hud)
    hb_s = scale(hb, 2)
    rect(cv, 1110, 1212, 1110 + 256 + 3, 1212 + 128 + 3, "ink")
    cv.alpha_composite(hb_s, (1112, 1214))
    text(cv, (1112, 1350), "hud_elements x2", "silver")
    sub = new(64, 26, C("slate"))
    for i in range(5):
        x, y, w, h = HUD_REGIONS["star_lit" if i < 3 else "star_dim"]
        sub.alpha_composite(hud.crop((x, y, x + w, y + h)), (2 + i * 11, 2))
    x, y, w, h = HUD_REGIONS["health_frame"]
    sub.alpha_composite(hud.crop((x, y, x + w, y + h)), (2, 14))
    x, y, w, h = HUD_REGIONS["health_fill"]
    sub.alpha_composite(hud.crop((x, y, x + 30, y + h)), (11, 16))
    cv.alpha_composite(scale(sub, 4), (672, 1408))
    text(cv, (940, 1420), "wanted 3/5", "yellow")
    text(cv, (940, 1440), "health 30/45", "red_l")
    return cv


# ---------------------------------------------------------------------------
# 12. 校验与输出
# ---------------------------------------------------------------------------
def verify(img, name):
    bad = 0
    data = img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata()
    for p in data:
        if p[3] not in (0, 255) or (p[3] == 255 and p[:3] not in PAL_SET):
            bad += 1
    assert bad == 0, f"{name}: {bad} 个像素不在 32 色板内或含半透明"
    return True


def save(img, rel):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    verify(img, rel)
    img.save(path, optimize=True)
    return rel


def palette_png():
    cell, gap, cols = 16, 1, 8
    rows = 4
    w = cols * (cell + gap) + gap
    h = rows * (cell + gap) + gap
    img = new(w, h, C("ink"))
    for i, (n, _) in enumerate(PALETTE):
        x = gap + (i % cols) * (cell + gap)
        y = gap + (i // cols) * (cell + gap)
        rect(img, x, y, x + cell - 1, y + cell - 1, n)
    return scale(img, 2)


VEHICLES = [
    # key, 元数据, 构建函数
    ("police_cruiser", {"label": "POLICE CRUISER", "collision": {"type": "rectangle", "size": [28, 14]}}, build_police),
    ("sports_car", {"label": "SPORTS CAR", "collision": {"type": "rectangle", "size": [28, 13]}}, build_sports),
    ("sedan", {"label": "SEDAN", "collision": {"type": "rectangle", "size": [28, 14]}}, build_sedan),
]

IMPORT_2D = {
    "importer": "texture",
    "compress/mode": 0,
    "compress/mode_name": "Lossless",
    "mipmaps/generate": False,
    "process/fix_alpha_border": True,
    "process/premult_alpha": False,
    "detect_3d/compress_to": 0,
    "canvas_texture_filter": "TEXTURE_FILTER_NEAREST",
    "canvas_texture_repeat": "TEXTURE_REPEAT_DISABLED",
}


def main():
    files = []
    manifest = {
        "project": PROJECT_NAME,
        "engine": "Godot 4.x",
        "version": "1.0.0",
        "generator": "assets/scripts/generate_assets.py",
        "coordinate_system": "Godot 2D: +X 向右, +Y 向下; rotation 正值顺时针; 角度 0 = 朝 +X",
        "base_resolution": {"gba": [240, 160], "modern_16_9": [320, 180]},
        "tile_size": 16,
        "pixel_rules": {"filter": "nearest", "antialias": False, "alpha": "binary 0/255",
                        "palette": "palettes/gta_gba_32.hex"},
        "lighting": {"key_light": "northwest", "azimuth_deg": 315,
                     "stack_ao_bottom_ratio": 0.2, "stack_top_rim_highlight": True},
        "godot_import_defaults": IMPORT_2D,
        "project_settings": {
            "display/window/size/viewport_width": 240,
            "display/window/size/viewport_height": 160,
            "display/window/stretch/mode": "viewport",
            "display/window/stretch/aspect": "keep",
            "display/window/stretch/scale_mode": "integer",
            "rendering/textures/canvas_textures/default_texture_filter": 0,
            "rendering/2d/snap/snap_2d_transforms_to_pixel": True,
            "rendering/2d/snap/snap_2d_vertices_to_pixel": True,
        },
        "assets": [],
    }
    # 色板
    files.append(save(palette_png(), "palettes/gta_gba_32.png"))
    with open(os.path.join(ROOT, "palettes/gta_gba_32.hex"), "w") as f:
        f.write("\n".join(h for _, h in PALETTE) + "\n")
    files.append("palettes/gta_gba_32.hex")
    manifest["palette"] = [{"index": i, "name": n, "hex": "#" + h} for i, (n, h) in enumerate(PALETTE)]

    # 载具
    vehicles = []
    for key, meta, fn in VEHICLES:
        layers = stack_gradient(fn())
        vehicles.append((key, meta, layers))
        rel = save(sheet(layers), f"vehicles/{key}_stack.png")
        files.append(rel)
        manifest["assets"].append({
            "id": key, "type": "vehicle_stack", "path": "res://assets/" + rel, "file": rel,
            "slice_size": [VW, VH], "layers": len(layers), "sheet_size": [VW * len(layers), VH],
            "layout": "horizontal_strip", "hframes": len(layers), "vframes": 1,
            "slice_order": "frame 0 = bottom (chassis) -> frame N-1 = top",
            "layer_offset_y": -1, "default_facing": "+X", "default_rotation_deg": 0,
            "pivot": [VW // 2, VH // 2], "centered": True,
            "collision": {"shape": "RectangleShape2D", **meta["collision"], "offset": [0, 0]},
            "z_sort": "y_sort by node position (pivot)",
        })

    # 建筑
    shop = stack_gradient(build_corner_shop())
    files.append(save(sheet(shop), "buildings/corner_shop_stack.png"))
    manifest["assets"].append({
        "id": "corner_shop", "type": "building_stack", "path": "res://assets/buildings/corner_shop_stack.png",
        "file": "buildings/corner_shop_stack.png", "slice_size": [BW, BW], "layers": 16,
        "sheet_size": [BW * 16, BW], "layout": "horizontal_strip", "hframes": 16, "vframes": 1,
        "slice_order": "frame 0 = foundation -> frame 15 = parapet cap / rooftop units",
        "layer_offset_y": -1, "default_facing": "+X (storefronts face S and E, chamfered SE entrance)",
        "default_rotation_deg": 0, "pivot": [24, 24], "centered": True,
        "collision": {"shape": "ConvexPolygonShape2D", "type": "polygon",
                      "points": [[-20, -20], [19, -20], [19, 12], [12, 19], [-20, 19]],
                      "size": [40, 40], "note": "40x40 占地，东南切角入口"},
        "z_sort": "y_sort by node position (pivot)",
    })

    # 瓦片
    tileset_img, tiles = build_tiles()
    files.append(save(tileset_img, "tiles/road_tileset.png"))
    manifest["assets"].append({
        "id": "road_tileset", "type": "tileset", "path": "res://assets/tiles/road_tileset.png",
        "file": "tiles/road_tileset.png", "tile_size": [16, 16], "columns": 6, "rows": 4,
        "sheet_size": list(tileset_img.size), "separation": [0, 0], "margin": [0, 0],
        "pivot": [0, 0],
        "tiles": [{"index": i, "atlas_coords": [i % 6, i // 6], "name": n, "desc": TILE_DESC[n],
                   "collision": ("full" if n == "hedge" else "none"),
                   "terrain": ("road" if n.startswith(("asphalt", "yellow", "white", "zebra", "stop")) else
                               "sidewalk" if n.startswith(("sidewalk", "curb", "corner")) else "grass")}
                  for i, n in enumerate(TILE_NAMES)],
    })

    # 角色
    player = build_player()
    files.append(save(sheet(player), "characters/player_topdown.png"))
    manifest["assets"].append({
        "id": "player_topdown", "type": "animated_sprite", "path": "res://assets/characters/player_topdown.png",
        "file": "characters/player_topdown.png", "frame_size": [16, 16], "frames": 4, "hframes": 4, "vframes": 1,
        "animations": {"walk": {"frames": [0, 1, 2, 3], "fps": 8, "loop": True}, "idle": {"frames": [0], "fps": 1, "loop": True}},
        "default_facing": "+X", "pivot": [8, 8], "centered": True,
        "collision": {"shape": "CircleShape2D", "type": "circle", "radius": 4, "offset": [0, 0],
                      "note": "实际身宽约 8-10 px"},
    })

    # 特效
    tire = build_tire_mark()
    files.append(save(tire, "vfx/tire_mark.png"))
    manifest["assets"].append({
        "id": "tire_mark", "type": "decal", "path": "res://assets/vfx/tire_mark.png", "file": "vfx/tire_mark.png",
        "frame_size": [32, 16], "frames": 1, "default_facing": "+X (左端旧/稀疏 → 右端新/浓)",
        "pivot": [32, 8], "collision": None,
        "usage": "沿后轮轨迹按车身朝向生成，Godot 中以 modulate.a 0.8→0 渐隐 3s（渲染层渐隐，不改像素）",
    })
    boom = build_explosion()
    files.append(save(sheet(boom), "vfx/smoke_explosion_sheet.png"))
    manifest["assets"].append({
        "id": "smoke_explosion", "type": "animated_sprite", "path": "res://assets/vfx/smoke_explosion_sheet.png",
        "file": "vfx/smoke_explosion_sheet.png", "frame_size": [16, 16], "frames": 6, "hframes": 6, "vframes": 1,
        "animations": {"explode": {"frames": [0, 1, 2, 3, 4, 5], "fps": 12, "loop": False}},
        "default_facing": "none (radial)", "pivot": [8, 8], "centered": True,
        "collision": {"shape": "CircleShape2D", "type": "circle", "radius": 7, "active_frames": [1, 2, 3],
                      "note": "伤害判定区"},
    })

    # HUD
    hud = build_hud()
    files.append(save(hud, "ui/hud_elements.png"))
    manifest["assets"].append({
        "id": "hud_elements", "type": "ui_atlas", "path": "res://assets/ui/hud_elements.png",
        "file": "ui/hud_elements.png", "sheet_size": [128, 64],
        "regions": {k: {"x": v[0], "y": v[1], "w": v[2], "h": v[3]} for k, v in HUD_REGIONS.items()},
        "pivot": [0, 0], "collision": None,
        "usage": "AtlasTexture 切区域；血条/护甲条用 TextureProgressBar（under=frame, progress=fill, 偏移 9,2）",
    })

    # 预览
    files.append(save(vehicles_preview(vehicles, tiles), "previews/vehicles_stack_preview.png"))
    files.append(save(world_preview(tiles, tileset_img, vehicles, shop, player, boom, tire, hud),
                      "previews/world_and_ui_preview.png"))

    # 统一字段：每个资产都具备 cell_size / count / sheet_size / layer_offset_y / pivot / collision
    for a in manifest["assets"]:
        img = Image.open(os.path.join(ROOT, a["file"]))
        a["sheet_size"] = list(img.size)
        a["cell_size"] = a.get("slice_size") or a.get("frame_size") or a.get("tile_size") or list(img.size)
        a["count"] = a.get("layers") or a.get("frames") or (len(a["tiles"]) if "tiles" in a else 1)
        a.setdefault("layer_offset_y", 0)
        a.setdefault("default_facing", "n/a")
        a["import"] = {"filter": "nearest", "mipmaps": False, "compress": "lossless"}
    with open(os.path.join(ROOT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    files.append("manifest.json")
    print("OK - 全部像素通过 32 色板 / 二值 alpha 校验")
    for p in files:
        print("  assets/" + p)


if __name__ == "__main__":
    main()
