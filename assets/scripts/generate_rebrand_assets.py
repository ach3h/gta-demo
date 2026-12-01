#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
GTA-美术 · 《粉红警笛》PINK SIREN 原创 IP 去敏美术包（docs/design/gta6/06_original_ip_rename.md §1.3 / §2.2 / §4.1 / §7.1）
==============================================================================
产出（全部原创像素图形，色板 v1.1 / 40 色，二值 Alpha，零抗锯齿）：
* ui/title_logo_pink_siren.png        主菜单像素标题 Logo（静帧，256x84）
* ui/title_logo_pink_siren_anim.png   同上 2 帧横条（警灯左洋红 / 右青色交替闪烁）
* ui/icon_pink_siren_128.png          应用图标像素版（与 game/icon.svg 同一 32x32 像素网格 x4）
* props/signs/*.png                   §7.1 招牌 / 标识贴图（MBPD 警徽与车门字、扣押场、海鸥翼航运、闪色喷漆铺+雷达图标、
                                      翠鸟酒店竖排霓虹、金盾 / 阳光带 / 丝绒王牌 / 热铅 / 圣科奇纳 / 车宫 / 棕叶 / 保险箱 / 顶层甲板 / 浪尖电信）
* ../game/icon.svg                    应用图标矢量版（深海夜空 + #FF5FA2 / #2CE8F5 警灯 + 落日 + 棕榈 + "PS"）
* previews/pink_siren_rebrand_preview.png  去敏改造总览（Logo / 横幅 / 图标 / 建筑改造前后对比 / 招牌）
自检：色板 ∈ v1.1、Alpha ∈ {0,255}、两次构建逐字节一致、manifest 全部字符串值通过 ip_rename_scan.sh 同款敏感词正则。
用法（顺序）：generate_gta6_assets.py → generate_p0_touch_assets.py → generate_rebrand_assets.py（幂等）。
字体：Press Start 2P（OFL）、Fusion Pixel 12px（OFL，assets/fonts/）。仅本地保存，严禁托管到 Cursor Origin。
"""
import hashlib
import io
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_gta6_assets as M  # noqa: E402  （导入即完成 v1.1 色板扩展）
from PIL import Image, ImageDraw, ImageFont  # noqa: E402

G = M.G
ROOT = G.ROOT
GAME = os.path.abspath(os.path.join(ROOT, "..", "game"))
PALETTE = M.PALETTE
assert len(PALETTE) == 40
C, new, rect, put, sheet, scale = G.C, G.new, G.rect, G.put, G.sheet, G.scale
PROJECT_NAME = M.PROJECT_NAME
mini_text_pts, mini_text_w, bitmap_pts = M.mini_text_pts, M.mini_text_w, M.bitmap_pts
ZH_FONT = os.path.join(ROOT, "fonts", "fusion-pixel-12px-proportional-zh_hans.otf")

# ip_rename_scan.sh 同款敏感词（大小写敏感）
SCAN = re.compile(r"GTA|Grand Theft|Rockstar|Take-Two|\bVice\b|Leonida|Jason|Lucia|Raul|M[ée]ndez|VCPD|VCIA|Fleeca|Ammu-|"
                  r"Sinfrontera|Jack of Hearts|Ocean Beach|Y Hotel|Waxman|Rialto|Venture|Auto World|Quick Spray|Pay.?n.?Spray|"
                  r"Phoenix|Scoop|Salton|Harbor West|Stockyard|Crosstown|Tequesta|Rockridge|Balsero|Washington Beach|Bayside|"
                  r"Little Cuba|Port VC|Big House|Boobie|Dre.?Quan|Brian|Randy|Karim|Nicole|Felipe|Valentina|Andrea|Yasmani|"
                  r"Kozlov|Heder|Hampton|Bautista|Caminos|Duval|Polilla|Only Raw|Schafter|罪城|快喷|WASTED|BUSTED")

# §1.3 色名 → v1.1 40 色映射（Logo PNG 严守 40 色板；icon.svg 为矢量，直接使用 §1.3 的 #FF5FA2 / #2CE8F5）
NEON_PINK, NEON_PINK_D, MIAMI_CYAN, MIAMI_CYAN_D = "magenta", "magenta_d", "cyan", "teal"
SVG_PINK, SVG_CYAN = "#FF5FA2", "#2CE8F5"

FILES = []


def verify(img, name):
    bad_a = bad_c = 0
    for p in (img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata()):
        if p[3] not in (0, 255):
            bad_a += 1
        elif p[3] == 255 and p[:3] not in G.PAL_SET:
            bad_c += 1
    assert bad_a == 0, f"{name}: {bad_a} 个半透明像素"
    assert bad_c == 0, f"{name}: {bad_c} 个像素不在 v1.1 40 色板内"


def clean(img):
    px = img.load()
    for y in range(img.size[1]):
        for x in range(img.size[0]):
            if px[x, y][3] == 0:
                px[x, y] = (0, 0, 0, 0)
    return img


def save(img, rel, check=True):
    clean(img)
    if check:
        verify(img, rel)
    p = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    img.save(p, optimize=True)
    FILES.append(rel)
    return rel


def mask_of(img):
    return {(x, y) for y in range(img.size[1]) for x in range(img.size[0]) if img.getpixel((x, y))[3]}


def ring(pts, d=1, diag=True):
    out = set()
    for (x, y) in pts:
        for dx in range(-d, d + 1):
            for dy in range(-d, d + 1):
                if not diag and dx and dy:
                    continue
                q = (x + dx, y + dy)
                if q not in pts:
                    out.add(q)
    return out


def font_mask(s, path, px, xscale=1, tight=False, spacing=0):
    """1-bit 字形 → 像素集合（左上 0,0）。xscale 为整数横向放大（SIREN 宽扁体）。"""
    f = ImageFont.truetype(path, px)
    pts, x = set(), 0
    for ch in s:
        t = Image.new("L", (px * 2 + 4, px * 2 + 4), 0)
        d = ImageDraw.Draw(t)
        d.fontmode = "1"
        d.text((0, 0), ch, font=f, fill=255)
        bb = t.getbbox()
        w = (bb[2] if (tight and bb) else px) if ch != " " else px // 2
        for yy in range(t.size[1]):
            for xx in range(w):
                if t.getpixel((xx, yy)) >= 128:
                    for k in range(xscale):
                        pts.add((x + xx * xscale + k, yy))
        x += w * xscale + spacing
    return pts


def norm(pts):
    xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
    x0, y0 = min(xs), min(ys)
    return {(x - x0, y - y0) for x, y in pts}, max(xs) - x0 + 1, max(ys) - y0 + 1


def shift(pts, dx, dy):
    return {(x + dx, y + dy) for x, y in pts}


def paint(img, pts, col):
    for (x, y) in pts:
        put(img, x, y, col)


# ---------------------------------------------------------------------------
# 1. 主菜单像素标题 Logo（§1.3）
# ---------------------------------------------------------------------------
LW, LH = 256, 84


def palm(img, base_x, base_y, h, lean, col="ink", flip=False):
    """棕榈剪影：微弯树干 + 6 片下垂叶。"""
    s = -1 if flip else 1
    top = None
    for i in range(h):
        x = base_x + s * int(round(lean * (i / h) ** 2))
        y = base_y - i
        w = 2 if i < h * 0.7 else 1
        for k in range(w + (1 if i < 3 else 0)):
            put(img, x + k, y, col)
        top = (x, y)
    tx, ty = top
    fronds = [(-9, 3), (-7, 6), (-3, 7), (4, 7), (8, 5), (10, 2), (-1, -3), (5, -2)]
    for (fx, fy) in fronds:
        fx *= s
        n = max(abs(fx), abs(fy))
        for t in range(n + 1):
            x = tx + round(fx * t / n)
            sag = round(0.08 * t * t) if fy >= 0 else 0
            y = ty + round(fy * t / n * 0.45) + sag
            put(img, x, y, col)
            put(img, x, y + 1, col) if t < n - 1 else None
    for (cx, cy) in ((0, 1), (1, 1), (0, 2)):
        put(img, tx + cx * s, ty + cy, col)


def beacon(img, cx, top, frame):
    """旋转警灯：左半洋红 / 右半青色；frame 0 = 左亮右暗，frame 1 = 右亮左暗；含 1px ink 描边 + 光芒。"""
    dome = set()
    for y in range(7):
        half = (2, 4, 5, 5, 6, 6, 6)[y]
        for x in range(-half, half):
            dome.add((cx + x, top + y))
    base = {(x, top + 7 + y) for x in range(cx - 7, cx + 7) for y in range(2)}
    for p in ring(dome | base):
        put(img, *p, "ink")
    lpink = NEON_PINK if frame == 0 else NEON_PINK_D
    rcyan = MIAMI_CYAN if frame == 1 else MIAMI_CYAN_D
    for (x, y) in dome:
        c = lpink if x < cx else rcyan
        put(img, x, y, c)
    hi = "pink_l" if frame == 0 else "ice"
    for (x, y) in ((cx - 3, top + 1), (cx - 4, top + 2), (cx - 4, top + 3), (cx + 2, top + 1), (cx + 3, top + 2)):
        put(img, x, y, hi if (x < cx) == (frame == 0) else ("white" if y == top + 1 else hi))
    for (x, y) in base:
        put(img, x, y, "silver" if y == top + 7 else "concrete")
    # 光芒：亮的一侧放射 3 条
    if frame == 0:
        rays = [((-9, 1), (-13, -1)), ((-9, 4), (-14, 4)), ((-8, 7), (-12, 10))]
        col = NEON_PINK
    else:
        rays = [((8, 1), (12, -1)), ((8, 4), (13, 4)), ((7, 7), (11, 10))]
        col = MIAMI_CYAN
    for (a, b) in rays:
        n = max(abs(b[0] - a[0]), abs(b[1] - a[1]))
        for t in range(n + 1):
            x = cx + a[0] + round((b[0] - a[0]) * t / n)
            y = top + a[1] + round((b[1] - a[1]) * t / n)
            put(img, x, y, col if t < n else "white")


def build_logo(frame):
    img = new(LW, LH)
    cx = LW // 2
    # --- 落日：5 条横带（peach → salmon → magenta → magenta_d → violet），下半被海平线切开 ---
    horizon = 41
    sun_c, srx, sry = (cx, 41), 62, 35            # 宽椭圆落日：两侧露出 PINK 之外
    bands = [("peach", 9), ("salmon", 16), ("magenta", 23), ("magenta_d", 29), ("violet", 36)]
    for y in range(sun_c[1] - sry, horizon):
        for x in range(cx - srx - 1, cx + srx + 2):
            if ((x - sun_c[0]) / srx) ** 2 + ((y - sun_c[1]) / sry) ** 2 <= 1.0:
                yy = y - (sun_c[1] - sry)
                col = next(c for c, lim in bands if yy < lim)
                gap = (yy >= 14 and (yy - 14) % 5 == 0) or (yy >= 28 and (yy - 28) % 3 == 0)
                if not gap:
                    put(img, x, y, col)
    # --- 海面：海平线下 navy 带 + 青色倒影（SIREN 写在这上面以保证对比度） ---
    sea_top, sea_bot = horizon, 63
    for y in range(sea_top, sea_bot + 1):
        half = 92 - (y - sea_top) * 1
        for x in range(cx - half, cx + half):
            edge = min(x - (cx - half), cx + half - 1 - x)
            if edge < 4 and (x + y) % 2:
                continue
            put(img, x, y, "night" if y > sea_top + 1 else "slate")
    for y in range(sea_top + 2, sea_bot, 3):
        w = max(3, 24 - (y - sea_top))
        for x in range(cx - w, cx + w):
            if (x // 3 + y) % 4:
                put(img, x, y, "magenta_d" if y < sea_top + 9 else "teal_d")
    rect(img, cx - 92, horizon, cx + 91, horizon, "pink_l")
    # --- 棕榈剪影 ---
    pl = new(LW, LH)
    palm(pl, 24, 72, 50, 9, "ink")
    palm(pl, 44, 72, 32, 5, "ink")
    palm(pl, LW - 26, 72, 52, 10, "ink", flip=True)
    palm(pl, LW - 47, 72, 30, 4, "ink", flip=True)
    pm = mask_of(pl)
    for (x, y) in pm:                      # 朝落日一侧 1px 洋红逆光描边
        toward = 1 if x < cx else -1
        put(img, x + toward, y, "magenta_d") if (x + toward, y) not in pm else None
    paint(img, pm, "ink")
    # --- PINK：粗体斜切 12°“镀铬”字（顶 1px 白 → 洋红主体 → 底 2px 暗洋红），1px ink 描边 + 2px 投影 ---
    # 逐字渲染以便定位字母 I（斜切后列投影会粘连）
    letters, x = [], 0
    for ch in "PINK":
        m_, w_, h_ = norm(font_mask(ch, G.FONT_PATH, 24, tight=True))
        letters.append(shift(m_, x, 0))
        x += w_ + 5
    ph = max(y for L_ in letters for _, y in L_) + 1
    sh = lambda pts: {(x_ + int((ph - 1 - y_) * 0.2126), y_) for (x_, y_) in pts}  # noqa: E731  tan(12°)
    letters = [sh(L_) for L_ in letters]
    allp = set().union(*letters)
    pw = max(x_ for x_, _ in allp) + 1
    ox, oy = cx - pw // 2, 9
    letters = [shift(L_, ox, oy) for L_ in letters]
    ipts = letters[1]
    i0, i1 = min(x_ for x_, _ in ipts), max(x_ for x_, _ in ipts)
    itop = {(x_, y_) for (x_, y_) in ipts if y_ < oy + 6}
    ix = sorted(x_ for x_, y_ in ipts if y_ == oy + 8)
    ic = (ix[0] + ix[-1]) // 2 if ix else (i0 + i1) // 2
    pk = set().union(*letters) - itop
    drop = shift(pk, 2, 2)
    r1 = {p for p in ring(pk) if p not in pk}
    r2 = {p for p in ring(pk | r1, 1, diag=False) if p not in pk and p not in r1}
    paint(img, r2, "ink")                  # 2px 深色外描边，保证粉字压在粉色落日上仍清晰
    paint(img, {p for p in drop if p not in pk}, "maroon")
    paint(img, r1, "ink")
    for (x, y) in pk:                      # 镀铬：每笔画顶 1px 白 → 洋红主体 → 底 2px 暗洋红 + 中段亮线
        yy = y - oy
        if (x, y - 1) not in pk:
            col = "white"
        elif yy >= ph - 2 or (x, y + 1) not in pk:
            col = NEON_PINK_D
        elif yy in (ph // 2 - 2,):
            col = "pink_l"
        else:
            col = NEON_PINK
        put(img, x, y, col)
    beacon(img, ic + 1, oy - 7, frame)
    # --- SIREN：更宽更扁的青色霓虹灯管描边体（内部镂空透出海面），外圈 1px ink ---
    sr = font_mask("SIREN", G.FONT_PATH, 16, xscale=2, tight=True, spacing=4)
    sr, sw, sh = norm(sr)
    sx, sy = cx - sw // 2, 44
    sr = shift(sr, sx, sy)
    tube = {p for p in ring(sr, 1, diag=False)}
    outer = {p for p in ring(sr | tube, 1) if p not in sr}
    paint(img, outer, "ink")
    paint(img, tube, MIAMI_CYAN)
    for (x, y) in tube:
        if (x - 1, y) not in tube and (x, y - 1) not in tube:
            put(img, x, y, "ice")
    # 字身内部：镂空，露出海面（保持海面原色）；顶行加 1px 暗青光晕
    for (x, y) in sr:
        if (x, y - 1) not in sr and (x, y - 1) in tube:
            put(img, x, y, "teal_d")
    # --- 中文标题《粉红警笛》（Fusion Pixel 12px，white + 洋红 1px 投影） ---
    zh = font_mask("《粉红警笛》", ZH_FONT, 12, tight=True, spacing=1)
    zh, zw, zhh = norm(zh)
    zx, zy = cx - zw // 2, 67
    zh = shift(zh, zx, zy)
    paint(img, {p for p in shift(zh, 1, 1) if p not in zh}, NEON_PINK)
    paint(img, zh, "white")
    # --- 肌肉车尾灯光轨：左侧一辆红色车尾拖出洋红光轨 ---
    ty = 76
    for x in range(14, zx - 6):
        if (x // 2) % 5 != 4:
            put(img, x, ty, NEON_PINK)
            if x % 3:
                put(img, x, ty + 2, "magenta_d")
    car = [(zx - 6 + dx, ty - 2 + dy) for dx in range(6) for dy in range(5)]
    for (x, y) in car:
        put(img, x, y, "red")
    rect(img, zx - 6, ty - 2, zx - 1, ty - 2, "maroon")
    put(img, zx - 6, ty, "salmon"); put(img, zx - 1, ty, "salmon"); put(img, zx - 6, ty + 1, "red_l"); put(img, zx - 1, ty + 1, "red_l")
    for x in range(zx + zw + 5, LW - 14):
        if (x // 2) % 5 != 0:
            put(img, x, ty, MIAMI_CYAN_D if (x // 2) % 5 == 2 else NEON_PINK)
    return img


# ---------------------------------------------------------------------------
# 2. 应用图标：32x32 像素网格（PNG x4 + SVG 矢量 rect）
# ---------------------------------------------------------------------------
ICON_N = 32
SVG_COL = {  # 图标调色：palette 名 → SVG 颜色（洋红 / 青绿用 §1.3 指定值）
    "night": "#1B1B2F", "ink": "#0F0E17", "navy": "#16285A", "slate": "#2F2F45", "peach": "#FFD0B0",
    "salmon": "#FF8C70", "magenta": SVG_PINK, "magenta_d": "#9E1F63", "cyan": SVG_CYAN, "teal": "#2FB8A8",
    "teal_d": "#146C6A", "white": "#F2F0E6", "silver": "#BDBDC8", "pink_l": "#FFB8D6", "ice": "#D0F4FF",
    "violet": "#7A4C8C", "yellow": "#F8E04A",
}


def build_icon_grid():
    g = [[None] * ICON_N for _ in range(ICON_N)]

    def P(x, y, c):
        if 0 <= x < ICON_N and 0 <= y < ICON_N:
            g[y][x] = c
    for y in range(ICON_N):
        for x in range(ICON_N):
            P(x, y, "night" if y < 10 else ("slate" if y < 19 else "navy"))
    for (x, y) in ((3, 3), (27, 2), (22, 5), (8, 7), (29, 9)):
        P(x, y, "white")
    # 落日半圆（海平线 y=19 切开）+ 横切条
    for y in range(9, 19):
        for x in range(4, 28):
            if (x - 15.5) ** 2 + (y - 19) ** 2 <= 10.5 ** 2:
                if y in (14, 16):
                    continue
                P(x, y, "peach" if y < 12 else ("salmon" if y < 15 else "magenta"))
    for x in range(ICON_N):
        P(x, 19, "pink_l")
    for y in range(21, 31, 2):
        for x in range(6 + (y - 21), 26 - (y - 21)):
            if (x + y // 2) % 3:
                P(x, y, "teal_d" if y > 24 else "magenta_d")
    # 棕榈剪影（左右）
    for y in range(9, 32):
        P(2 + (1 if y < 15 else 0), y, "ink"); P(3 + (1 if y < 15 else 0), y, "ink") if y > 20 else None
        P(29 - (1 if y < 15 else 0), y, "ink")
    for (dx, dy) in ((-3, 1), (-2, 0), (-1, -1), (1, -1), (2, 0), (3, 1), (4, 2), (-4, 2), (0, -2)):
        P(3 + dx, 9 + dy, "ink"); P(28 + dx, 9 + dy, "ink")
    for (dx, dy) in ((-4, 3), (5, 3), (-1, 0), (1, 0)):
        P(3 + dx, 9 + dy, "ink"); P(28 + dx, 9 + dy, "ink")
    # 警灯（中心，左洋红右青绿）+ 光芒
    dome = [(6, 9), (9, 22), (8, 23), (7, 24), (7, 24), (7, 24)]
    rows = {7: (13, 18), 8: (12, 19), 9: (11, 20), 10: (11, 20), 11: (10, 21), 12: (10, 21), 13: (10, 21)}
    for y, (a, b) in rows.items():
        P(a - 1, y, "ink"); P(b + 1, y, "ink")
        for x in range(a, b + 1):
            P(x, y, "magenta" if x <= 15 else "cyan")
    for x in range(12, 20):
        P(x, 6, "ink")
    P(12, 9, "pink_l"); P(12, 10, "pink_l"); P(13, 8, "white"); P(17, 8, "ice")
    for x in range(8, 24):
        P(x, 14, "silver"); P(x, 15, "ink")
    P(8, 14, "ink"); P(23, 14, "ink")
    for (x, y) in ((7, 9), (6, 8), (5, 7), (6, 11), (5, 11), (4, 11), (7, 13), (6, 14)):
        P(x, y, "magenta")
    for (x, y) in ((24, 9), (25, 8), (26, 7), (25, 11), (26, 11), (27, 11), (24, 13), (25, 14)):
        P(x, y, "cyan")
    # “PS” 3x5 字（洋红填充 + 青绿描边）
    ps = mini_text_pts("PS", 12, 22, gap=2)
    for (x, y) in ring(ps):
        P(x, y, "cyan")
    for (x, y) in ps:
        P(x, y, "magenta")
    return g


def icon_png(grid, k=4):
    img = new(ICON_N, ICON_N)
    for y, row in enumerate(grid):
        for x, c in enumerate(row):
            if c:
                put(img, x, y, c if c != "cyan" else "cyan")
    return scale(img, k)


def icon_svg(grid, k=4):
    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128" shape-rendering="crispEdges">',
           '<title>Pink Siren</title>']
    for y, row in enumerate(grid):
        x = 0
        while x < ICON_N:
            c = row[x]
            x1 = x
            while x1 + 1 < ICON_N and row[x1 + 1] == c:
                x1 += 1
            if c:
                out.append(f'<rect x="{x * k}" y="{y * k}" width="{(x1 - x + 1) * k}" height="{k}" fill="{SVG_COL[c]}"/>')
            x = x1 + 1
    out.append("</svg>")
    return "".join(out) + "\n"


# ---------------------------------------------------------------------------
# 3. §7.1 招牌 / 标识贴图（props/signs/）
# ---------------------------------------------------------------------------
def plate(text, bg, border, fg, icon=None, icon_w=0, pad=2, h=9):
    tw = mini_text_w(text)
    w = 2 + pad + (icon_w + 2 if icon else 0) + tw + pad + 2
    img = new(w, h)
    rect(img, 0, 0, w - 1, h - 1, "ink")
    rect(img, 1, 1, w - 2, h - 2, border)
    rect(img, 2, 2, w - 3, h - 3, bg)
    x = 2 + pad
    if icon:
        icon(img, x, (h - 5) // 2)
        x += icon_w + 2
    paint(img, mini_text_pts(text, x, (h - 5) // 2), fg)
    return img


def ic_bitmap(rows, cmap):
    def f(img, x, y):
        yo = y - (len(rows) - 5) // 2
        for yy, r in enumerate(rows):
            for xx, ch in enumerate(r):
                if ch in cmap:
                    put(img, x + xx, yo + yy, cmap[ch])
    return f


SHIELD5 = ["#####", "#B#B#", "#BYB#", ".#B#.", "..#.."]
BULLET = ["..oo...", ".oYYr..", "oYYYrr.", ".oYYr..", "..oo..."]
GREEN_CROSS = [".###.", "#####", "#####", "#####", ".###."]
GREEN_CROSS_IN = ["..W..", ".WWW.", "WWWWW", ".WWW.", "..W.."]
CROWN5 = ["Y.Y.Y", "YYYYY", "YRYRY", "YYYYY", "....."]
FROND = ["..g..", ".ggg.", "g.g.g", "..g..", "..b.."]
LOCK = [".sss.", ".s.s.", "ooooo", "oo.oo", "ooooo"]
UMBRELLA = [".mmm.", "mmmmm", "..s..", "..s..", ".sss."]
WAVE = [".cc..", "c..c.", "...cc", "cc..c", "..cc."]
SUN5 = [".yyy.", "yyyyy", ".....", "ooooo", "....."]
SPADE_A = ["..#..", ".#.#.", ".###.", "#...#", "#...#"]


def sign_mbpd_badge():
    """16x16 MBPD 五角盾形警徽（蓝白 + 金星），用于警局屋顶 / 警车车门 / 扣押场。"""
    rows = [
        "......kk........",
        "....kkWWkk......",
        "..kkWWWWWWkk....",
        "kkWWBBBBBBWWkk..",
        "kWBBBBBBBBBBWk..",
        "kWBBBBYYBBBBWk..",
        "kWBBBYYYYBBBWk..",
        "kWBBYYYYYYBBWk..",
        "kWBBBYYYYBBBWk..",
        "kWBBBYBBYBBBWk..",
        ".kWBBBBBBBBWk...",
        "..kWBBBBBBWk....",
        "...kWBBBBWk.....",
        "....kWBBWk......",
        ".....kWWk.......",
        "......kk........",
    ]
    img = new(16, 16)
    cmap = {"k": "ink", "W": "white", "B": "blue", "Y": "yellow"}
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in cmap:
                put(img, x + 1, y, cmap[ch])
    return img


def sign_gullwing():
    """16x16 海鸥翼航运 V 形翼标参考（2 条 V 形折线，白色 + ink 描边），集装箱屋顶 / 侧面喷涂。"""
    img = new(16, 16)
    pts = set()
    for t in range(7):   # 左翼：两段折线（上扬 → 下压）
        pts |= {(1 + t, 5 + t // 2), (1 + t, 6 + t // 2)}
    for t in range(7):
        pts |= {(14 - t, 5 + t // 2), (14 - t, 6 + t // 2)}
    pts |= {(7, 8), (8, 8), (7, 9), (8, 9), (7, 10), (8, 10)}
    for t in range(4):   # 第二条 V（尾翼）
        pts |= {(4 + t, 11 + t // 2), (11 - t, 11 + t // 2)}
    pts = {p for p in pts if 0 <= p[0] < 16 and 0 <= p[1] < 16}
    paint(img, ring(pts), "ink")
    paint(img, pts, "white")
    return img


def sign_flash_coat():
    """24x16 闪色喷漆铺招牌：喷枪剪影 + 彩虹喷痕（洋红 → 粉 → 青 → 青绿）。"""
    img = new(24, 16)
    gun = bitmap_pts([
        ".sss........",
        "sssssssss...",
        "sSSSSSSSsk..",
        "sssssssss...",
        "...ss.......",
        "...ss.......",
        "..sss.......",
        "..ss........",
    ], 12, 4, "sSk")
    paint(img, ring(gun), "ink")
    paint(img, gun, "silver")
    paint(img, bitmap_pts(["", "", "..SSSSSSS"], 12, 4, "S"), "concrete")
    cols = ["magenta", "pink_l", "cyan", "teal"]
    for i, c in enumerate(cols):
        for x in range(1, 12):
            y = 3 + i * 2 + (x % 3 == 0) - (x < 4)
            if (x + i) % 4 != 3:
                put(img, x, y, c)
                put(img, x, y + 1, c) if x > 6 else None
    return img


def sign_flash_coat_radar():
    """8x8 雷达图标：喷枪形（洋红），替代旧喷漆店图标。"""
    img = new(8, 8)
    pts = bitmap_pts(["......", "#####.", "######", "#####.", ".##...", ".##..."], 1, 1)
    paint(img, ring(pts), "ink")
    paint(img, pts, "magenta")
    put(img, 0, 2, "cyan"); put(img, 0, 4, "cyan")
    return img


def sign_hotel_halcyon():
    """11x52 翠鸟酒店竖排霓虹 HALCYON（青色灯管）+ 顶冠翠鸟剪影；无单字母标。"""
    W, H = 11, 52
    img = new(W, H)
    rect(img, 0, 8, W - 1, H - 1, "ink")
    rect(img, 1, 9, W - 2, H - 2, "teal_d")
    rect(img, 2, 10, W - 3, H - 3, "night")
    bird = ["....bb.....", "...bbbk....", "oobbbbbbb..", "..oobbbbbbb", "....oobb...", ".....kk....", "...........", "..........."]
    cmap = {"b": "sky", "o": "orange", "k": "ink"}
    for y, r in enumerate(bird):
        for x, ch in enumerate(r):
            if ch in cmap:
                put(img, x, y, cmap[ch])
    for i, ch in enumerate("HALCYON"):
        paint(img, mini_text_pts(ch, 4, 11 + i * 6), "cyan")
        put(img, 4, 11 + i * 6, "ice")
    return img


def sign_plates():
    out = {}
    out["sign_mbpd_plate"] = plate("MBPD", "white", "blue", "blue", ic_bitmap(SHIELD5, {"#": "navy", "B": "blue", "Y": "yellow"}), 5)
    out["sign_impound"] = plate("IMPOUND", "yellow", "ink", "ink")
    out["sign_escudo"] = plate("ESCUDO", "navy", "ochre", "yellow", ic_bitmap(["OOOOO", "OYWYO", "OWWWO", ".OYO.", "..O.."], {"O": "ochre", "Y": "yellow", "W": "white"}), 5)
    out["sign_enb_garage"] = plate("ENB", "navy", "ochre", "yellow")
    out["sign_sunbelt"] = plate("SUNBELT SAVINGS", "sand_l", "salmon", "red_l", ic_bitmap(SUN5, {"y": "yellow", "o": "orange"}), 5)
    out["sign_velvet_ace"] = plate("VELVET ACE", "night", "magenta", "cyan", ic_bitmap(CROWN5, {"Y": "yellow", "R": "red_l"}), 5)
    out["sign_hot_lead"] = plate("HOT LEAD", "ink", "red", "orange", ic_bitmap(BULLET, {"o": "red", "Y": "yellow", "r": "red_l"}), 7)
    out["sign_st_coquina"] = plate("ST.COQUINA", "white", "green", "green", ic_bitmap(GREEN_CROSS, {"#": "grass"}), 5)
    out["sign_motor_palace"] = plate("MOTOR PALACE", "ink", "ochre", "yellow", ic_bitmap(CROWN5, {"Y": "yellow", "R": "silver"}), 5)
    out["sign_palmetto_arms"] = plate("PALMETTO ARMS", "sand_l", "teal", "teal_d", ic_bitmap(FROND, {"g": "grass", "b": "brick"}), 5)
    out["sign_lockbox"] = plate("LOCKBOX", "orange", "ink", "ink", ic_bitmap(LOCK, {"s": "silver", "o": "ink"}), 5)
    out["sign_top_deck"] = plate("TOP DECK", "navy", "sand", "sand_l", ic_bitmap(UMBRELLA, {"m": "magenta", "s": "silver"}), 5)
    out["sign_wavecrest"] = plate("WAVECREST", "white", "sky", "blue", ic_bitmap(WAVE, {"c": "teal"}), 5)
    out["sign_gullwing_freight"] = plate("GULLWING", "blue", "white", "white")
    out["sign_flash_coat_plate"] = plate("FLASH COAT", "night", "magenta", "pink_l")
    return out


SIGN_META = {
    "sign_mbpd_badge": ("MBPD 五角盾形警徽（蓝白 + 金星）", "警局屋顶 / 警车车门 / 扣押场岗亭", "MBPD 市中心分局 MBPD Downtown Precinct"),
    "sign_mbpd_plate": ("MBPD 门牌 / 车门字（白底警蓝字 + 小盾徽）", "警局门楣、警车车门贴花、HUD 标识", "MBPD"),
    "sign_impound": ("IMPOUND 扣押场道闸牌（黄底黑字）", "扣押场岗亭道闸", "MBPD 扣押场岗亭 MBPD Impound Booth"),
    "sign_gullwing": ("海鸥翼航运 V 形翼标 16x16 参考（白 + ink 描边）", "集装箱 container_scoop 屋顶 / 侧面；procedural_slices.gd 程序化绘制参考", "海鸥翼航运 Gullwing Freight"),
    "sign_gullwing_freight": ("GULLWING 集装箱侧面字（蓝底白字）", "集装箱侧面", "海鸥翼航运 Gullwing Freight"),
    "sign_flash_coat": ("闪色喷漆铺招牌：喷枪 + 彩虹喷痕", "喷漆铺门头", "闪色喷漆铺 Flash Coat"),
    "sign_flash_coat_radar": ("闪色喷漆铺雷达图标 8x8（洋红喷枪）", "小地图 / 雷达图标", "闪色喷漆铺 Flash Coat"),
    "sign_flash_coat_plate": ("FLASH COAT 字牌", "喷漆铺门头副牌", "闪色喷漆铺 Flash Coat"),
    "sign_hotel_halcyon": ("竖排霓虹 HALCYON（青色灯管）+ 顶冠翠鸟剪影", "酒店立面竖牌（building_catalog 程序化酒店贴图）", "翠鸟酒店 Hotel Halcyon"),
    "sign_escudo": ("ESCUDO 金字 + 盾徽门楣牌", "银行门楣 / 劫案浮层标题图标", "金盾国民银行 Escudo National Bank"),
    "sign_enb_garage": ("ENB 地下车库标", "银行地下车库出入口", "金盾国民银行 Escudo National Bank"),
    "sign_sunbelt": ("SUNBELT SAVINGS 珊瑚橙 + 奶油白 + 半落日", "小银行门头 / 小地图标签", "阳光带储蓄 Sunbelt Savings"),
    "sign_velvet_ace": ("VELVET ACE 字牌 + 金色小皇冠（无红心）", "俱乐部入口雨棚", "丝绒王牌俱乐部 The Velvet Ace"),
    "sign_hot_lead": ("HOT LEAD + 发光子弹（P1）", "枪店门头", "热铅枪械 Hot Lead Guns"),
    "sign_st_coquina": ("ST.COQUINA + 绿色医疗十字（P1，非红十字）", "医院门头", "圣科奇纳医院 St. Coquina Hospital"),
    "sign_motor_palace": ("MOTOR PALACE + 金色皇冠（P1）", "车行门头", "鲁里克车宫 Rurik's Motor Palace"),
    "sign_palmetto_arms": ("PALMETTO ARMS + 棕叶（P1）", "公寓门廊", "棕叶公寓 Palmetto Arms"),
    "sign_lockbox": ("LOCKBOX + 挂锁（P1，橙色）", "自助仓卷帘门", "保险箱自助仓 Lockbox Self Storage"),
    "sign_top_deck": ("TOP DECK + 遮阳伞（P1）", "屋顶酒吧", "顶层甲板酒吧 Top Deck Bar"),
    "sign_wavecrest": ("WAVECREST + 浪花（P1）", "信号塔围栏牌", "浪尖电信 Wavecrest Telecom"),
}


def build_signs():
    s = {"sign_mbpd_badge": sign_mbpd_badge(), "sign_gullwing": sign_gullwing(), "sign_flash_coat": sign_flash_coat(),
         "sign_flash_coat_radar": sign_flash_coat_radar(), "sign_hotel_halcyon": sign_hotel_halcyon()}
    s.update(sign_plates())
    return s


# ---------------------------------------------------------------------------
# 4. 构建 / 预览
# ---------------------------------------------------------------------------
def build_all():
    o = {"logo": [build_logo(0), build_logo(1)], "signs": build_signs()}
    o["icon_grid"] = build_icon_grid()
    o["icon_png"] = icon_png(o["icon_grid"])
    for im in o["logo"] + list(o["signs"].values()) + [o["icon_png"]]:
        clean(im)
    return o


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
        elif isinstance(v, str):
            h.update(v.encode())
    walk(o)
    return h.hexdigest()


def render_svg(path, size):
    try:
        import cairosvg
        png = cairosvg.svg2png(url=path, output_width=size, output_height=size)
        return Image.open(io.BytesIO(png)).convert("RGBA")
    except Exception:  # 无 cairosvg 时用像素网格自绘（与 SVG 同源）
        return None


def label(cv, xy, s, col="yellow", k=1):
    G.text(cv, xy, s, col, k=k)


def build_preview(A, before):
    W, H = 1720, 2180
    cv = new(W, H, C("night"))
    G.text(cv, (24, 18), "PINK SIREN  ORIGINAL-IP REBRAND", "magenta", k=3)
    label(cv, (24, 56), "palette v1.1 (40)  binary alpha  nearest only  |  internal file names / ids kept (06 s0 L3)", "silver")
    beach = Image.open(os.path.join(ROOT, "previews/gta6_ocean_beach_scene_480x270.png")).convert("RGBA")
    # 1) Logo 2 帧 x3
    y0 = 78
    G.panel(cv, 10, y0, W - 10, y0 + 340, "TITLE LOGO 256x84 (x3)   frame 0 / frame 1 beacon blink")
    for i, lg in enumerate(A["logo"]):
        bg = new(LW + 8, LH + 8, C("ink"))
        bg.alpha_composite(lg, (4, 4))
        cv.alpha_composite(scale(bg, 3), (24 + i * 832, y0 + 50))
    # 2) 主菜单模拟 x2 + 横幅 + 图标
    y1 = y0 + 350
    G.panel(cv, 10, y1, 1000, y1 + 610, "MAIN MENU MOCK 480x270 (x2)")
    menu = beach.copy()
    dim = new(480, 270)
    for y in range(270):
        for x in range(480):
            if (x + y) % 2 == 0:
                dim.putpixel((x, y), C("ink"))
    menu.alpha_composite(dim)
    menu.alpha_composite(A["logo"][0], (240 - LW // 2, 34))
    G.text(menu, (240 - 11 * 4, 176), "PRESS START", "white")
    G.text(menu, (240 - 18 * 4, 196), "MIRASOL BAY NIGHTS", "mint")
    cv.alpha_composite(scale(menu, 2), (24, y1 + 50))
    G.panel(cv, 1010, y1, W - 10, y1 + 300, "BANNERS 160x40 (x2)")
    label(cv, (1024, y1 + 40), "banner_wasted.png = LIGHTS OUT   banner_busted.png = CUFFED", "silver")
    for i, k in enumerate(("banner_wasted", "banner_busted")):
        b = Image.open(os.path.join(ROOT, f"ui/{k}.png")).convert("RGBA")
        bgc = beach.crop((236, 150, 236 + 168, 150 + 48))
        bgc.alpha_composite(b, (4, 4))
        cv.alpha_composite(scale(bgc, 2), (1024, y1 + 60 + i * 112))
        bgd = new(168, 48, C("ink")); bgd.alpha_composite(b, (4, 4))
        cv.alpha_composite(scale(bgd, 2), (1024 + 340, y1 + 60 + i * 112))
    G.panel(cv, 1010, y1 + 310, W - 10, y1 + 610, "game/icon.svg  (cairosvg render)")
    svgp = os.path.join(GAME, "icon.svg")
    x = 1024
    for sz, k in ((128, 1), (64, 1), (32, 2), (16, 3)):
        r = render_svg(svgp, sz)
        if r is None:
            r = icon_png(A["icon_grid"], 4).resize((sz, sz), Image.NEAREST)
        bg = new(sz + 8, sz + 8, C("slate")); bg.alpha_composite(r, (4, 4))
        label(cv, (x, y1 + 350), f"{sz}px" + (f" x{k}" if k > 1 else ""), "silver")
        cv.alpha_composite(scale(bg, k), (x, y1 + 366))
        x += (sz + 8) * k + 24
    big = render_svg(svgp, 256)
    if big is not None:
        label(cv, (x, y1 + 350), "256px", "silver")
        cv.alpha_composite(big.resize((200, 200), Image.NEAREST) if big.size != (200, 200) else big, (x, y1 + 366))
    # 3) 建筑改造前后
    y2 = y1 + 620
    G.panel(cv, 10, y2, W - 10, y2 + 600, "STACKS  OLD (backup, rot 0) -> NEW rot 0 / 35 / 225  +  sign layer x4")
    _, tiles = M.build_beach_tiles()
    items = [("jack_of_hearts", "THE VELVET ACE  (jack_of_hearts_stack.png)", (48, 48), 13),
             ("fleeca_bank", "SUNBELT SAVINGS  (fleeca_bank_stack.png)", (48, 32), 10),
             ("sinfrontera_bank", "ESCUDO NATIONAL BANK  (sinfrontera_bank_stack.png)", (64, 48), 19)]
    for r, (key, name, size, top_i) in enumerate(items):
        y = y2 + 44 + r * 184
        label(cv, (24, y), name, "yellow", k=2)
        after = Image.open(os.path.join(ROOT, f"buildings/{key}_stack.png")).convert("RGBA")
        n = after.size[0] // size[0]
        layers = [after.crop((i * size[0], 0, (i + 1) * size[0], size[1])) for i in range(n)]
        cells = []
        if before.get(key) is not None:
            bimg = before[key]
            bn = bimg.size[0] // size[0]
            bl = [bimg.crop((i * size[0], 0, (i + 1) * size[0], size[1])) for i in range(bn)]
            cells.append(("OLD", M.stack_cell(bl, 0, tiles["promenade"], (100, 76), 2)))
        for a in (0, 35, 225):
            cells.append((f"NEW {a}", M.stack_cell(layers, a, tiles["promenade"], (100, 76), 2)))
        for j, (lb, im) in enumerate(cells):
            cx = 24 + j * 214
            cv.alpha_composite(im, (cx, y + 24))
            rect(cv, cx, y + 24, cx + 8 * len(lb) + 6, y + 36, "ink")
            label(cv, (cx + 3, y + 26), lb, "white" if lb.startswith("NEW") else "red_l")
        top = layers[top_i]
        tb = new(top.size[0] + 4, top.size[1] + 4, C("ink")); tb.alpha_composite(top, (2, 2))
        cv.alpha_composite(scale(tb, 3), (24 + 4 * 214 + 20, y + 24))
        label(cv, (24 + 4 * 214 + 20 + tb.size[0] * 3 + 12, y + 30), f"layer {top_i} (x3)", "silver")
    # 4) 招牌
    y3 = y2 + 610
    G.panel(cv, 10, y3, W - 10, H - 10, "SIGNS  props/signs/*.png  (x4)")
    x, y, rowh = 24, y3 + 46, 0
    for k, im in A["signs"].items():
        sc = 4
        w, h = (im.size[0] + 2) * sc, (im.size[1] + 2) * sc
        if x + max(w, 170) > W - 24:
            x, y = 24, y + rowh + 30
            rowh = 0
        bg = new(im.size[0] + 2, im.size[1] + 2, C("asphalt")); bg.alpha_composite(im, (1, 1))
        label(cv, (x, y), k.replace("sign_", ""), "silver")
        cv.alpha_composite(scale(bg, sc), (x, y + 14))
        x += max(w, 170) + 18
        rowh = max(rowh, h + 14)
    assert y + rowh < H - 10, f"预览画布不够高：{y + rowh}"
    return cv


def res(rel):
    return "res://assets/" + rel


def manifest_scan(man):
    bad = []

    def walk(o, p):
        if isinstance(o, dict):
            for k, v in o.items():
                walk(v, f"{p}.{k}")
        elif isinstance(o, list):
            for i, v in enumerate(o):
                walk(v, f"{p}[{i}]")
        elif isinstance(o, str) and SCAN.search(o):
            bad.append(f"{p} = {o}")
    walk(man, "")
    return bad


def main():
    A = build_all()
    B = build_all()
    d1 = digest(A)
    assert d1 == digest(B), "确定性检查失败"
    backup = os.environ.get("REBRAND_BEFORE_DIR", "")
    before = {}
    for key in ("jack_of_hearts", "fleeca_bank", "sinfrontera_bank"):
        p = os.path.join(backup, f"buildings/{key}_stack.png") if backup else ""
        before[key] = Image.open(p).convert("RGBA") if p and os.path.exists(p) else None

    assets = []
    rel = save(A["logo"][0], "ui/title_logo_pink_siren.png")
    assets.append({"id": "title_logo_pink_siren", "type": "ui_texture", "set": "rebrand", "path": res(rel), "file": rel,
                   "frame_size": [LW, LH], "frames": 1, "pivot": [LW // 2, 0], "centered": False, "collision": None,
                   "alpha_mode": "binary", "text": "PINK SIREN / 《粉红警笛》",
                   "desc": "主菜单像素标题 Logo：上行 PINK 斜切 12° 镀铬洋红字（白顶光 → 洋红 → 暗洋红底），I 的点 = 洋红/青色旋转警灯；下行 SIREN 宽扁青色霓虹灯管描边体（镂空透出海面）；落日 5 色横带 + 海平线 + 棕榈剪影 + 红色肌肉车尾灯洋红光轨；中文《粉红警笛》Fusion Pixel 12px",
                   "palette_mapping": {"neon_pink #FF5FA2": "magenta", "neon_pink_d": "magenta_d", "miami_cyan #2CE8F5": "cyan / teal（v1.1 最近色）",
                                       "deco_peach": "peach", "deco_lilac": "violet", "bay_shallow": "mint"},
                   "screen_anchor": [240, 34], "anchor_note": "480x270 主菜单：Logo 顶边居中，左上角放在 (112, 34)；4x 整数缩放到 1080p",
                   "recommended_scale": 1, "fonts": ["fonts/PressStart2P-Regular.ttf (OFL)", "fonts/fusion-pixel-12px-proportional-zh_hans.otf (OFL)"]})
    rel = save(sheet(A["logo"]), "ui/title_logo_pink_siren_anim.png")
    assets.append({"id": "title_logo_pink_siren_anim", "type": "animated_sprite", "set": "rebrand", "path": res(rel), "file": rel,
                   "frame_size": [LW, LH], "frames": 2, "hframes": 2, "vframes": 1, "pivot": [LW // 2, 0], "centered": False,
                   "collision": None, "alpha_mode": "binary",
                   "animations": {"idle": {"frames": [0, 1], "fps": 3, "loop": True}},
                   "desc": "主菜单 Logo 待机 2 帧：frame0 警灯左半洋红亮 + 左侧光芒，frame1 右半青色亮 + 右侧光芒（呼应警笛）",
                   "screen_anchor": [240, 34]})
    rel = save(A["icon_png"], "ui/icon_pink_siren_128.png")
    assets.append({"id": "icon_pink_siren_128", "type": "ui_texture", "set": "rebrand", "path": res(rel), "file": rel,
                   "frame_size": [128, 128], "frames": 1, "pivot": [64, 64], "centered": True, "collision": None,
                   "alpha_mode": "binary",
                   "desc": "应用图标像素版（32x32 网格 x4）：深海夜空 + 落日半圆 + 棕榈剪影 + 洋红/青色警灯 + PS 字；与 game/icon.svg 同源（SVG 用 #FF5FA2 / #2CE8F5 原色）",
                   "vector_source": "res://icon.svg"})
    for key, im in A["signs"].items():
        rel = save(im, f"props/signs/{key}.png")
        d, use, brand = SIGN_META[key]
        assets.append({"id": key, "type": "sign_decal", "set": "rebrand", "path": res(rel), "file": rel,
                       "frame_size": list(im.size), "frames": 1, "pivot": [im.size[0] // 2, im.size[1] // 2], "centered": True,
                       "collision": None, "alpha_mode": "binary", "brand": brand, "desc": d, "usage": use})
    # 应用图标矢量版
    svg = icon_svg(A["icon_grid"])
    assert not SCAN.search(svg)
    with open(os.path.join(GAME, "icon.svg"), "w", encoding="utf-8") as f:
        f.write(svg)
    FILES.append("../game/icon.svg")

    # manifest 合并
    mpath = os.path.join(ROOT, "manifest.json")
    with open(mpath, encoding="utf-8") as f:
        man = json.load(f)
    ids = {a["id"] for a in assets}
    man["assets"] = [a for a in man["assets"] if a.get("id") not in ids] + assets
    man["project"] = PROJECT_NAME
    man["rebrand"] = {"title_zh": "粉红警笛", "title_en": "PINK SIREN", "city": "Mirasol Bay 米拉索湾", "police": "MBPD",
                      "spec": "docs/design/gta6/06_original_ip_rename.md",
                      "rule": "内部文件名 / 资源 ID / building_id 保留（§0 L3）；画面、text、desc 已替换为原创名"}
    gens = man.get("generator", [])
    gens = gens if isinstance(gens, list) else [gens]
    if "assets/scripts/generate_rebrand_assets.py" not in gens:
        gens.append("assets/scripts/generate_rebrand_assets.py")
    man["generator"] = gens
    prevs = man.get("previews", [])
    if "previews/pink_siren_rebrand_preview.png" not in prevs:
        prevs.append("previews/pink_siren_rebrand_preview.png")
    man["previews"] = prevs
    bad = manifest_scan(man)
    assert not bad, "manifest 仍有原 IP 残留：\n" + "\n".join(bad)
    with open(mpath, "w", encoding="utf-8") as f:
        json.dump(man, f, ensure_ascii=False, indent=2)

    pv = build_preview(A, before)
    save(pv, "previews/pink_siren_rebrand_preview.png", check=False)
    for rel in FILES:
        if rel.endswith(".png") and not rel.startswith("previews/"):
            verify(Image.open(os.path.join(ROOT, rel)).convert("RGBA"), rel)
    print(f"OK - v1.1 40 色板 / 二值 Alpha / 确定性 (sha256 {d1[:12]}) / manifest 去敏扫描 全部通过")
    for p in FILES:
        print("  assets/" + p)


if __name__ == "__main__":
    main()
