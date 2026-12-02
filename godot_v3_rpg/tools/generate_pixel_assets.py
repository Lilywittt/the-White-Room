# -*- coding: utf-8 -*-
import os
import math
from PIL import Image, ImageDraw

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PIXEL_DIR = os.path.join(BASE_DIR, "assets", "pixel")
CHAR_DIR = os.path.join(PIXEL_DIR, "characters")
PORTRAIT_DIR = os.path.join(PIXEL_DIR, "portraits")
STAGE_DIR = os.path.join(PIXEL_DIR, "stages")
UI_DIR = os.path.join(PIXEL_DIR, "ui")

BAYER_4X4 = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
]


def ensure_dirs():
    for d in [CHAR_DIR, PORTRAIT_DIR, STAGE_DIR, UI_DIR]:
        os.makedirs(d, exist_ok=True)


def clamp_byte(v):
    if v < 0:
        return 0
    if v > 255:
        return 255
    return int(round(v))


def lerp_color(c1, c2, t):
    if t <= 0.0:
        return c1
    if t >= 1.0:
        return c2
    r = clamp_byte(c1[0] + (c2[0] - c1[0]) * t)
    g = clamp_byte(c1[1] + (c2[1] - c1[1]) * t)
    b = clamp_byte(c1[2] + (c2[2] - c1[2]) * t)
    a1 = c1[3] if len(c1) > 3 else 255
    a2 = c2[3] if len(c2) > 3 else 255
    a = clamp_byte(a1 + (a2 - a1) * t)
    return (r, g, b, a)


def dither_pick(c1, c2, t, x, y):
    if t <= 0.04:
        return c1
    if t >= 0.96:
        return c2
    threshold = (BAYER_4X4[y & 3][x & 3] + 0.5) / 16.0
    return c2 if t > threshold else c1


def dither_ramp(ramp, t, x, y):
    n = len(ramp)
    if n == 1:
        return ramp[0]
    if t <= 0.0:
        return ramp[0]
    if t >= 1.0:
        return ramp[-1]
    scaled = t * (n - 1)
    idx = int(math.floor(scaled))
    if idx >= n - 1:
        return ramp[-1]
    frac = scaled - idx
    return dither_pick(ramp[idx], ramp[idx + 1], frac, x, y)


def put_px(img, x, y, col):
    w, h = img.size
    ix = int(round(x))
    iy = int(round(y))
    if ix < 0 or iy < 0 or ix >= w or iy >= h:
        return
    if len(col) == 3:
        col = (col[0], col[1], col[2], 255)
    if col[3] <= 0:
        return
    if col[3] >= 255:
        img.putpixel((ix, iy), col)
        return
    dst = img.getpixel((ix, iy))
    sa = col[3] / 255.0
    da = dst[3] / 255.0
    out_a = sa + da * (1.0 - sa)
    if out_a <= 0.001:
        return
    r = clamp_byte((col[0] * sa + dst[0] * da * (1.0 - sa)) / out_a)
    g = clamp_byte((col[1] * sa + dst[1] * da * (1.0 - sa)) / out_a)
    b = clamp_byte((col[2] * sa + dst[2] * da * (1.0 - sa)) / out_a)
    img.putpixel((ix, iy), (r, g, b, clamp_byte(out_a * 255.0)))


def fill_rect(img, x, y, w, h, col):
    for py in range(int(y), int(y + h)):
        for px in range(int(x), int(x + w)):
            put_px(img, px, py, col)


def stroke_rect(img, x, y, w, h, col):
    x0, y0 = int(x), int(y)
    x1, y1 = int(x + w - 1), int(y + h - 1)
    for px in range(x0, x1 + 1):
        put_px(img, px, y0, col)
        put_px(img, px, y1, col)
    for py in range(y0 + 1, y1):
        put_px(img, x0, py, col)
        put_px(img, x1, py, col)


def draw_line_px(img, x0, y0, x1, y1, col):
    x0, y0 = int(round(x0)), int(round(y0))
    x1, y1 = int(round(x1)), int(round(y1))
    dx = abs(x1 - x0)
    dy = -abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx + dy
    while True:
        put_px(img, x0, y0, col)
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def fill_ellipse_px(img, cx, cy, rx, ry, col):
    if rx <= 0 or ry <= 0:
        return
    x_min = int(math.floor(cx - rx - 1))
    x_max = int(math.ceil(cx + rx + 1))
    y_min = int(math.floor(cy - ry - 1))
    y_max = int(math.ceil(cy + ry + 1))
    for py in range(y_min, y_max + 1):
        ny = (py - cy) / float(ry)
        for px in range(x_min, x_max + 1):
            nx = (px - cx) / float(rx)
            if nx * nx + ny * ny <= 1.0:
                put_px(img, px, py, col)


def add_glow(img, cx, cy, radius, col, max_alpha=120):
    r_int = int(math.ceil(radius))
    for py in range(int(cy - r_int), int(cy + r_int) + 1):
        for px in range(int(cx - r_int), int(cx + r_int) + 1):
            dist = math.hypot(px - cx, py - cy)
            if dist <= radius:
                falloff = (1.0 - dist / radius) ** 1.8
                a = clamp_byte(max_alpha * falloff)
                if a > 0:
                    put_px(img, px, py, (col[0], col[1], col[2], a))


def draw_tree_emblem_mini(img, cx, cy, scale=1):
    # 纯图形倒垂分岔银树徽章，零文字
    if scale == 1:
        put_px(img, cx, cy - 1, (43, 183, 176, 255))
        put_px(img, cx, cy, (195, 212, 224, 255))
        put_px(img, cx - 1, cy + 1, (150, 172, 188, 255))
        put_px(img, cx + 1, cy + 1, (150, 172, 188, 255))
    else:
        fill_ellipse_px(img, cx, cy, 4 * scale, 4 * scale, (242, 247, 250, 255))
        fill_ellipse_px(img, cx, cy, 3.2 * scale, 3.2 * scale, (28, 40, 52, 255))
        fill_ellipse_px(img, cx, cy, 2.6 * scale, 2.6 * scale, (235, 242, 247, 255))
        draw_line_px(img, cx, cy - 2 * scale, cx, cy, (24, 36, 48, 255))
        draw_line_px(img, cx, cy, cx - 2 * scale, cy + 2 * scale, (45, 62, 78, 255))
        draw_line_px(img, cx, cy, cx + 2 * scale, cy + 2 * scale, (45, 62, 78, 255))
        fill_ellipse_px(img, cx, cy - 2 * scale, 0.9 * scale, 0.9 * scale, (43, 183, 176, 255))


HUMAN_SPECS = {
    "xiaolin": {
        "skin": (244, 224, 212),
        "skin_sh": (208, 180, 168),
        "hair": (26, 30, 40),
        "hair_hi": (72, 84, 106),
        "hair_style": "boy_short",
        "eye": (24, 28, 38),
        "coat": (242, 247, 252),
        "coat_sh": (196, 210, 224),
        "inner": (222, 232, 242),
        "pants": (236, 243, 249),
        "pants_sh": (188, 202, 218),
        "shoes": (230, 236, 242),
        "width": 8,
        "head_gear": "none",
    },
    "xiaoyi": {
        "skin": (246, 222, 205),
        "skin_sh": (212, 180, 162),
        "hair": (20, 22, 30),
        "hair_hi": (64, 72, 92),
        "hair_style": "bob_bangs",
        "eye": (18, 20, 28),
        "big_eyes": True,
        "coat": (244, 248, 252),
        "coat_sh": (198, 212, 226),
        "inner": (230, 238, 246),
        "pants": (246, 222, 205),
        "pants_sh": (212, 180, 162),
        "shoes": (234, 240, 246),
        "width": 7,
        "head_gear": "none",
    },
    "nurse": {
        "skin": (248, 232, 226),
        "skin_sh": (214, 190, 184),
        "hair": (22, 24, 34),
        "hair_hi": (68, 78, 100),
        "hair_style": "long_sidelock",
        "eye": (28, 32, 44),
        "lips": (202, 52, 68),
        "coat": (246, 250, 254),
        "coat_sh": (198, 214, 228),
        "inner": (234, 242, 248),
        "pants": (242, 236, 238),
        "pants_sh": (208, 198, 204),
        "shoes": (240, 245, 250),
        "width": 8,
        "emblem": True,
        "head_gear": "none",
    },
    "ye": {
        "skin": (228, 208, 194),
        "skin_sh": (186, 162, 148),
        "hair": (168, 174, 182),
        "hair_hi": (210, 216, 224),
        "hair_style": "bald_fringe",
        "eye": (34, 38, 46),
        "coat": (238, 244, 249),
        "coat_sh": (186, 200, 214),
        "inner": (92, 104, 118),
        "pants": (72, 80, 92),
        "pants_sh": (48, 54, 64),
        "shoes": (42, 46, 54),
        "width": 8,
        "hunch": 1,
        "head_gear": "mushroom",
    },
    "liulan": {
        "skin": (245, 224, 210),
        "skin_sh": (210, 182, 168),
        "hair": (42, 32, 36),
        "hair_hi": (92, 74, 82),
        "hair_style": "long_sleek",
        "eye": (32, 28, 36),
        "coat": (242, 247, 252),
        "coat_sh": (192, 206, 220),
        "open_coat": True,
        "inner": (228, 236, 244),
        "pants": (76, 86, 102),
        "pants_sh": (54, 62, 76),
        "bare_calves": True,
        "shoes": (60, 68, 82),
        "width": 8,
        "head_gear": "band",
    },
    "yangdai": {
        "skin": (244, 225, 212),
        "skin_sh": (208, 184, 170),
        "hair": (26, 32, 44),
        "hair_hi": (74, 88, 112),
        "hair_style": "neat_youth",
        "eye": (28, 36, 48),
        "glasses": True,
        "gold_pen": True,
        "coat": (244, 248, 253),
        "coat_sh": (194, 208, 224),
        "inner": (64, 82, 106),
        "pants": (52, 62, 78),
        "pants_sh": (36, 44, 58),
        "shoes": (38, 42, 52),
        "width": 9,
        "head_gear": "band",
    },
    "kishi": {
        "skin": (238, 220, 206),
        "skin_sh": (200, 178, 162),
        "hair": (30, 34, 40),
        "hair_hi": (72, 80, 92),
        "hair_style": "parted_strict",
        "eye": (26, 30, 38),
        "glasses": True,
        "coat": (240, 245, 250),
        "coat_sh": (188, 202, 216),
        "buttoned": True,
        "inner": (70, 80, 92),
        "pants": (46, 52, 62),
        "pants_sh": (32, 36, 44),
        "shoes": (34, 38, 44),
        "width": 9,
        "head_gear": "band",
    },
    "no53": {
        "skin": (232, 226, 228),
        "skin_sh": (192, 184, 190),
        "hair": (24, 24, 30),
        "hair_hi": (56, 58, 70),
        "hair_style": "messy_veil",
        "eye": (30, 28, 36),
        "coat": (222, 228, 234),
        "coat_sh": (172, 180, 190),
        "inner": (200, 206, 214),
        "pants": (222, 216, 218),
        "pants_sh": (184, 176, 182),
        "shoes": (222, 216, 218),
        "width": 6,
        "hunch": 1,
        "head_gear": "none",
    },
    "guard": {
        "skin": (226, 198, 178),
        "skin_sh": (186, 156, 138),
        "hair": (28, 30, 36),
        "hair_hi": (64, 68, 78),
        "hair_style": "buzz",
        "eye": (24, 28, 34),
        "visor": True,
        "coat": (42, 52, 68),
        "coat_sh": (26, 34, 46),
        "inner": (30, 38, 50),
        "pants": (34, 42, 56),
        "pants_sh": (22, 28, 38),
        "shoes": (24, 26, 32),
        "width": 11,
        "head_gear": "band_dark",
    },
    "gold_prof": {
        "skin": (248, 226, 212),
        "skin_sh": (214, 186, 170),
        "hair": (232, 194, 92),
        "hair_hi": (252, 232, 158),
        "hair_style": "neat_youth",
        "eye": (56, 116, 168),
        "coat": (242, 247, 252),
        "coat_sh": (192, 206, 220),
        "inner": (98, 82, 68),
        "pants": (92, 78, 66),
        "pants_sh": (68, 56, 46),
        "shoes": (56, 44, 36),
        "width": 9,
        "head_gear": "band",
    },
    "vip_yang": {
        "skin": (236, 212, 194),
        "skin_sh": (198, 170, 152),
        "hair": (44, 48, 58),
        "hair_hi": (132, 140, 152),
        "hair_style": "parted_strict",
        "eye": (28, 30, 38),
        "coat": (58, 64, 78),
        "coat_sh": (38, 44, 56),
        "inner": (196, 204, 214),
        "pants": (44, 48, 60),
        "pants_sh": (30, 34, 44),
        "shoes": (28, 30, 38),
        "width": 10,
        "head_gear": "band",
    },
}


def draw_headgear(img, ox, hy, facing, gear_type):
    cx = ox + 12
    if gear_type == "mushroom":
        # 灰银色蘑菇状半球屏蔽脑机
        fill_ellipse_px(img, cx, hy + 2, 6.5, 4.2, (132, 146, 162, 255))
        fill_ellipse_px(img, cx, hy + 1, 5.5, 3.2, (176, 190, 206, 255))
        fill_ellipse_px(img, cx - 1, hy, 2.6, 1.4, (226, 236, 246, 255))
        draw_line_px(img, cx - 6, hy + 4, cx + 6, hy + 4, (84, 96, 112, 255))
        put_px(img, cx - 3, hy + 3, (56, 214, 204, 255))
        put_px(img, cx, hy + 3, (56, 214, 204, 255))
        put_px(img, cx + 3, hy + 3, (56, 214, 204, 255))
    elif gear_type == "band":
        draw_line_px(img, cx - 5, hy + 2, cx + 5, hy + 2, (214, 226, 238, 255))
        put_px(img, cx - 5, hy + 3, (56, 212, 206, 255))
        put_px(img, cx + 5, hy + 3, (56, 212, 206, 255))
    elif gear_type == "band_dark":
        draw_line_px(img, cx - 5, hy + 2, cx + 5, hy + 2, (92, 108, 126, 255))
        put_px(img, cx + 4, hy + 2, (56, 212, 206, 255))


def draw_human_directional(img, ox, oy, char_id, spec, facing, step_idx):
    # 单格 24x32，脚底中心 (ox+12, oy+30)
    cx = ox + 12
    bob = 1 if step_idx == 2 else 0
    stride = 0
    if step_idx == 1:
        stride = -1
    elif step_idx == 3:
        stride = 1
    hunch = spec.get("hunch", 0)
    hy = oy + 5 + bob + hunch
    by = oy + 16 + bob + hunch
    bw = spec["width"]

    # 柔和地面椭圆阴影
    fill_ellipse_px(img, cx, oy + 29, 5.5, 2.0, (12, 18, 28, 78))

    # 后发层（朝下或侧面时在身体后面先画长发）
    h_col = spec["hair"]
    h_sh = lerp_color(h_col, (8, 10, 16), 0.35)
    style = spec["hair_style"]
    if style in ("long_sidelock", "long_sleek", "messy_veil") and facing != "up":
        fill_rect(img, cx - 5, hy + 6, 10, 10, h_sh)
    if style == "bob_bangs" and facing != "up":
        fill_rect(img, cx - 5, hy + 5, 10, 7, h_sh)

    # 双腿与鞋子
    lx_l = cx - 2
    lx_r = cx + 1
    ly_l = oy + 24 + (1 if stride < 0 else 0)
    ly_r = oy + 24 + (1 if stride > 0 else 0)
    if facing in ("left", "right"):
        lx_l = cx - 1 + stride
        lx_r = cx - stride
        ly_l = oy + 24
        ly_r = oy + 24

    leg_col = spec["pants"]
    leg_sh = spec["pants_sh"]
    fill_rect(img, lx_l, oy + 22, 2, 5, leg_col)
    fill_rect(img, lx_r, oy + 22, 2, 5, leg_sh)
    if spec.get("bare_calves"):
        fill_rect(img, lx_l, oy + 24, 2, 3, spec["skin"])
        fill_rect(img, lx_r, oy + 24, 2, 3, spec["skin_sh"])
    fill_rect(img, lx_l, ly_l + 3, 2, 2, spec["shoes"])
    fill_rect(img, lx_r, ly_r + 3, 2, 2, spec["shoes"])

    # 躯干与服装
    half_w = bw // 2
    fill_rect(img, cx - half_w, by, bw, 8, spec["coat"])
    fill_rect(img, cx + half_w - 2, by + 1, 2, 7, spec["coat_sh"])
    draw_line_px(img, cx - half_w, by + 7, cx + half_w - 1, by + 7, spec["coat_sh"])

    # 长款白袍下摆
    if char_id in ("ye", "yangdai", "kishi", "gold_prof", "liulan", "nurse"):
        fill_rect(img, cx - half_w, by + 7, bw, 3, spec["coat"])
        put_px(img, cx + half_w - 1, by + 8, spec["coat_sh"])

    if facing == "down":
        # 领口与特征装饰
        put_px(img, cx, by, spec["skin_sh"])
        if spec.get("open_coat"):
            fill_rect(img, cx - 1, by + 1, 3, 6, spec["inner"])
            fill_rect(img, cx - 1, by + 7, 3, 2, spec["pants"])
        elif spec.get("buttoned"):
            draw_line_px(img, cx, by + 1, cx, by + 8, spec["coat_sh"])
        else:
            put_px(img, cx - 1, by + 1, spec["inner"])
            put_px(img, cx, by + 1, spec["inner"])
        if spec.get("emblem"):
            draw_tree_emblem_mini(img, cx + 2, by + 3, 1)
        if spec.get("gold_pen"):
            put_px(img, cx + 2, by + 2, (224, 178, 68, 255))
            put_px(img, cx + 2, by + 3, (176, 130, 42, 255))

    # 手臂摆动
    arm_swing = stride
    if facing == "down" or facing == "up":
        fill_rect(img, cx - half_w - 1, by + 1 + arm_swing, 2, 5, spec["coat"])
        put_px(img, cx - half_w - 1, by + 6 + arm_swing, spec["skin"])
        fill_rect(img, cx + half_w - 1, by + 1 - arm_swing, 2, 5, spec["coat_sh"])
        put_px(img, cx + half_w, by + 6 - arm_swing, spec["skin_sh"])
    elif facing == "left":
        fill_rect(img, cx - 1 - arm_swing, by + 2, 3, 5, spec["coat_sh"])
        put_px(img, cx - 1 - arm_swing, by + 7, spec["skin"])
    elif facing == "right":
        fill_rect(img, cx - 1 + arm_swing, by + 2, 3, 5, spec["coat_sh"])
        put_px(img, cx + 1 + arm_swing, by + 7, spec["skin"])

    # 头部轮廓
    fill_ellipse_px(img, cx, hy + 5, 5.2, 5.0, spec["skin"])
    draw_line_px(img, cx - 3, hy + 9, cx + 3, hy + 9, spec["skin_sh"])

    # 头发与五官
    if facing == "up":
        if style == "bald_fringe":
            fill_ellipse_px(img, cx, hy + 4, 5.0, 4.5, spec["skin"])
            fill_rect(img, cx - 5, hy + 4, 10, 4, h_col)
        else:
            fill_ellipse_px(img, cx, hy + 4, 5.6, 5.2, h_col)
            draw_line_px(img, cx - 3, hy + 2, cx + 3, hy + 2, spec["hair_hi"])
            if style in ("long_sidelock", "long_sleek", "messy_veil"):
                fill_rect(img, cx - 5, hy + 6, 10, 10, h_col)
                draw_line_px(img, cx - 2, hy + 8, cx - 2, hy + 15, h_sh)
                draw_line_px(img, cx + 2, hy + 8, cx + 2, hy + 15, h_sh)
            elif style == "bob_bangs":
                fill_rect(img, cx - 5, hy + 6, 10, 5, h_col)
    elif facing == "down":
        # 眼睛
        ey = hy + 5
        if spec.get("visor"):
            fill_rect(img, cx - 4, ey, 9, 2, (36, 178, 196, 255))
            draw_line_px(img, cx - 3, ey, cx, ey, (186, 244, 252, 255))
        elif style == "messy_veil":
            put_px(img, cx + 2, ey + 1, spec["eye"])
        else:
            if spec.get("big_eyes"):
                fill_rect(img, cx - 3, ey, 2, 2, spec["eye"])
                fill_rect(img, cx + 2, ey, 2, 2, spec["eye"])
                put_px(img, cx - 3, ey, (245, 250, 255, 255))
                put_px(img, cx + 2, ey, (245, 250, 255, 255))
            else:
                put_px(img, cx - 2, ey, spec["eye"])
                put_px(img, cx - 2, ey + 1, spec["eye"])
                put_px(img, cx + 2, ey, spec["eye"])
                put_px(img, cx + 2, ey + 1, spec["eye"])
            if spec.get("glasses"):
                draw_line_px(img, cx - 4, ey, cx + 4, ey, (196, 224, 242, 220))
                put_px(img, cx - 3, ey, (245, 252, 255, 255))
                put_px(img, cx + 1, ey, (245, 252, 255, 255))
        if spec.get("lips"):
            put_px(img, cx, hy + 8, spec["lips"])

        # 前发造型
        if style == "bald_fringe":
            put_px(img, cx - 5, hy + 3, h_col)
            put_px(img, cx - 5, hy + 4, h_col)
            put_px(img, cx + 5, hy + 3, h_col)
            put_px(img, cx + 5, hy + 4, h_col)
            put_px(img, cx - 1, hy + 1, (252, 240, 232, 255))
        elif style == "bob_bangs":
            fill_ellipse_px(img, cx, hy + 2, 5.6, 3.2, h_col)
            fill_rect(img, cx - 4, hy + 2, 9, 2, h_col)
            draw_line_px(img, cx - 3, hy + 1, cx + 2, hy + 1, spec["hair_hi"])
            fill_rect(img, cx - 5, hy + 3, 2, 7, h_col)
            fill_rect(img, cx + 4, hy + 3, 2, 7, h_col)
            put_px(img, cx - 4, hy + 9, h_col)
            put_px(img, cx + 3, hy + 9, h_col)
        elif style == "long_sidelock":
            fill_ellipse_px(img, cx, hy + 2, 5.6, 3.0, h_col)
            draw_line_px(img, cx - 3, hy + 1, cx + 2, hy + 1, spec["hair_hi"])
            # 左鬓垂落一绺标志性黑发
            fill_rect(img, cx - 5, hy + 3, 2, 10, h_col)
            put_px(img, cx - 4, hy + 13, h_col)
            fill_rect(img, cx + 4, hy + 3, 2, 6, h_col)
        elif style == "messy_veil":
            fill_ellipse_px(img, cx, hy + 2, 5.6, 3.5, h_col)
            fill_rect(img, cx - 5, hy + 3, 6, 8, h_col)
            fill_rect(img, cx + 3, hy + 3, 3, 8, h_col)
            draw_line_px(img, cx, hy + 4, cx, hy + 8, h_col)
        elif style == "buzz":
            fill_ellipse_px(img, cx, hy + 1, 5.2, 2.4, h_col)
        else:
            fill_ellipse_px(img, cx, hy + 2, 5.5, 3.0, h_col)
            draw_line_px(img, cx - 3, hy + 1, cx + 2, hy + 1, spec["hair_hi"])
            put_px(img, cx - 3, hy + 4, h_col)
            put_px(img, cx, hy + 4, h_col)
            put_px(img, cx + 3, hy + 4, h_col)
            if style == "long_sleek":
                fill_rect(img, cx - 5, hy + 3, 2, 9, h_col)
                fill_rect(img, cx + 4, hy + 3, 2, 9, h_col)
    else:
        # 左右侧面头与头发
        dir_sign = -1 if facing == "left" else 1
        ex = cx + dir_sign * 3
        ey = hy + 5
        if spec.get("visor"):
            draw_line_px(img, cx + dir_sign * 1, ey, cx + dir_sign * 5, ey, (46, 198, 214, 255))
        else:
            put_px(img, ex, ey, spec["eye"])
            put_px(img, ex, ey + 1, spec["eye"])
            if spec.get("glasses"):
                draw_line_px(img, cx, ey, ex + dir_sign, ey, (204, 232, 248, 230))
        if spec.get("lips"):
            put_px(img, cx + dir_sign * 4, hy + 8, spec["lips"])

        if style == "bald_fringe":
            fill_rect(img, cx - dir_sign * 4, hy + 3, 3, 4, h_col)
        else:
            fill_ellipse_px(img, cx - dir_sign * 1, hy + 2, 5.2, 3.2, h_col)
            fill_rect(img, cx - dir_sign * 5 if dir_sign > 0 else cx + 2, hy + 2, 4, 6, h_col)
            draw_line_px(img, cx - 2, hy + 1, cx + 2, hy + 1, spec["hair_hi"])
            if style in ("long_sidelock", "long_sleek", "messy_veil"):
                bx = cx - dir_sign * 4
                fill_rect(img, bx - 1, hy + 4, 4, 11, h_col)
            elif style == "bob_bangs":
                fill_rect(img, cx - 2, hy + 3, 5, 7, h_col)

    if spec["head_gear"] != "none":
        draw_headgear(img, ox, hy, facing, spec["head_gear"])


def draw_human_pose(img, ox, oy, char_id, spec, pose_name):
    cx = ox + 12
    h_col = spec["hair"]
    if pose_name == "lie_bed":
        # 平躺姿（适配病床与地板仰卧）
        fill_ellipse_px(img, cx, oy + 24, 9.0, 3.2, (14, 20, 32, 70))
        fill_rect(img, ox + 4, oy + 20, 15, 5, spec["coat"])
        draw_line_px(img, ox + 4, oy + 24, ox + 18, oy + 24, spec["coat_sh"])
        fill_rect(img, ox + 18, oy + 21, 3, 3, spec["skin"])
        fill_ellipse_px(img, ox + 6, oy + 19, 4.2, 4.0, spec["skin"])
        if spec["hair_style"] != "bald_fringe":
            fill_ellipse_px(img, ox + 5, oy + 18, 4.5, 3.5, h_col)
        put_px(img, ox + 7, oy + 19, spec["eye"])
    elif pose_name == "sit_curl":
        # 抱膝蜷缩一团
        fill_ellipse_px(img, cx, oy + 29, 6.0, 2.2, (12, 18, 28, 88))
        fill_ellipse_px(img, cx, oy + 24, 5.2, 4.5, spec["coat"])
        fill_ellipse_px(img, cx + 1, oy + 25, 3.5, 3.0, spec["coat_sh"])
        # 双臂环抱膝盖
        draw_line_px(img, cx - 3, oy + 24, cx + 3, oy + 24, spec["skin"])
        hy = oy + 12
        fill_ellipse_px(img, cx, hy + 4, 5.0, 4.6, spec["skin"])
        if spec["hair_style"] != "bald_fringe":
            fill_ellipse_px(img, cx, hy + 2, 5.4, 3.6, h_col)
            draw_line_px(img, cx - 2, hy + 1, cx + 2, hy + 1, spec["hair_hi"])
        put_px(img, cx - 2, hy + 5, spec["eye"])
        put_px(img, cx + 2, hy + 5, spec["eye"])
    elif pose_name == "lean_wall":
        # 侧身贴靠白墙倾听
        draw_human_directional(img, ox + 1, oy, char_id, spec, "right", 0)
        put_px(img, ox + 17, oy + 18, spec["skin"])
    elif pose_name == "knock_wall":
        # 抬手笃笃敲墙 / 按墙
        draw_human_directional(img, ox + 1, oy, char_id, spec, "right", 2)
        draw_line_px(img, ox + 15, oy + 17, ox + 19, oy + 14, spec["coat"])
        put_px(img, ox + 20, oy + 14, spec["skin"])
        put_px(img, ox + 21, oy + 13, (120, 224, 242, 180))
    elif pose_name == "clutch_head":
        # 双手捂头剧痛
        draw_human_directional(img, ox, oy + 1, char_id, spec, "down", 0)
        draw_line_px(img, cx - 5, oy + 16, cx - 4, oy + 10, spec["coat"])
        draw_line_px(img, cx + 5, oy + 16, cx + 4, oy + 10, spec["coat"])
        put_px(img, cx - 4, oy + 9, spec["skin"])
        put_px(img, cx + 4, oy + 9, spec["skin"])
        if char_id == "xiaolin":
            put_px(img, cx, oy + 14, (206, 42, 54, 255))
    elif pose_name == "collapsed":
        # 扑倒瘫软在地（叶老师无头盔狼狈倒地）
        fill_ellipse_px(img, cx, oy + 27, 9.5, 3.0, (12, 18, 28, 86))
        fill_rect(img, ox + 5, oy + 23, 13, 5, spec["coat"])
        fill_rect(img, ox + 16, oy + 24, 5, 3, spec["pants"])
        fill_ellipse_px(img, ox + 6, oy + 24, 4.0, 3.5, spec["skin"])
        if spec["hair_style"] != "bald_fringe":
            fill_ellipse_px(img, ox + 5, oy + 22, 4.4, 2.8, h_col)
        else:
            put_px(img, ox + 4, oy + 23, h_col)
    elif pose_name == "special_1":
        if char_id == "nurse":
            # 端托盘与白粥碗
            draw_human_directional(img, ox, oy, char_id, spec, "down", 0)
            fill_rect(img, cx - 4, oy + 19, 9, 2, (186, 202, 216, 255))
            fill_rect(img, cx - 2, oy + 17, 5, 2, (248, 252, 255, 255))
            put_px(img, cx, oy + 16, (242, 214, 136, 255))
        elif char_id == "liulan":
            # 挥动电击鞭带电弧
            draw_human_directional(img, ox, oy, char_id, spec, "right", 1)
            draw_line_px(img, ox + 16, oy + 19, ox + 22, oy + 14, (36, 42, 52, 255))
            draw_line_px(img, ox + 22, oy + 14, ox + 23, oy + 21, (48, 56, 68, 255))
            put_px(img, ox + 22, oy + 13, (96, 232, 255, 255))
            put_px(img, ox + 23, oy + 18, (156, 246, 255, 255))
        elif char_id in ("yangdai", "gold_prof", "vip_yang"):
            # 鼓掌合拢帧
            draw_human_directional(img, ox, oy, char_id, spec, "down", 0)
            put_px(img, cx - 1, oy + 19, spec["skin"])
            put_px(img, cx + 1, oy + 19, spec["skin"])
        elif char_id == "guard":
            # 向下死死按压水箱
            draw_human_directional(img, ox, oy + 1, char_id, spec, "left", 1)
            draw_line_px(img, ox + 9, oy + 18, ox + 4, oy + 22, spec["coat"])
            put_px(img, ox + 3, oy + 22, spec["skin"])
        else:
            # 双手合十祈祷 / 背手
            draw_human_directional(img, ox, oy, char_id, spec, "down", 0)
            put_px(img, cx, oy + 19, spec["skin"])
            put_px(img, cx, oy + 20, spec["skin"])
    elif pose_name == "special_2":
        if char_id == "ye":
            # 失去头盔的惊怒态
            no_hat = dict(spec)
            no_hat["head_gear"] = "none"
            draw_human_directional(img, ox, oy, char_id, no_hat, "down", 2)
        elif char_id in ("yangdai", "gold_prof", "vip_yang"):
            # 鼓掌张开帧 + 声波微光
            draw_human_directional(img, ox, oy, char_id, spec, "down", 2)
            put_px(img, cx - 3, oy + 19, spec["skin"])
            put_px(img, cx + 3, oy + 19, spec["skin"])
            put_px(img, cx, oy + 17, (220, 244, 255, 200))
        elif char_id == "liulan":
            # 叉腰审视
            draw_human_directional(img, ox, oy, char_id, spec, "down", 0)
            put_px(img, cx - 5, oy + 19, spec["skin"])
            put_px(img, cx + 5, oy + 19, spec["skin"])
        else:
            draw_human_directional(img, ox, oy, char_id, spec, "up", 2)


def generate_human_sheet(char_id, spec):
    # 4列 x 6行，每格 24x32 => 96x192
    img = Image.new("RGBA", (96, 192), (0, 0, 0, 0))
    facings = ["down", "left", "right", "up"]
    for row_idx, facing in enumerate(facings):
        for col_idx in range(4):
            draw_human_directional(img, col_idx * 24, row_idx * 32, char_id, spec, facing, col_idx)
    poses_r4 = ["lie_bed", "sit_curl", "lean_wall", "knock_wall"]
    for col_idx, p_name in enumerate(poses_r4):
        draw_human_pose(img, col_idx * 24, 4 * 32, char_id, spec, p_name)
    poses_r5 = ["clutch_head", "collapsed", "special_1", "special_2"]
    for col_idx, p_name in enumerate(poses_r5):
        draw_human_pose(img, col_idx * 24, 5 * 32, char_id, spec, p_name)
    img.save(os.path.join(CHAR_DIR, f"{char_id}.png"))


def generate_child_sheet():
    # 20x28 单格，4列 x 6行 => 80x168
    img = Image.new("RGBA", (80, 168), (0, 0, 0, 0))
    skin = (248, 224, 206)
    hair = (82, 54, 40)
    shirt = (106, 184, 232)
    shorts = (196, 168, 124)
    bag = (244, 202, 68)
    facings = ["down", "left", "right", "up"]
    for r, f in enumerate(facings):
        for c in range(4):
            ox, oy = c * 20, r * 28
            cx = ox + 10
            bob = 1 if c % 2 == 1 else 0
            stride = -1 if c == 1 else (1 if c == 3 else 0)
            fill_ellipse_px(img, cx, oy + 25, 4.5, 1.8, (12, 18, 28, 76))
            if f != "down":
                bx = cx + (2 if f == "left" else (-2 if f == "right" else 0))
                fill_rect(img, bx - 2, oy + 14 + bob, 5, 5, bag)
            fill_rect(img, cx - 2 + stride, oy + 20, 2, 4, shorts)
            fill_rect(img, cx + 1 - stride, oy + 20, 2, 4, shorts)
            fill_rect(img, cx - 2 + stride, oy + 24, 2, 2, (226, 92, 78, 255))
            fill_rect(img, cx + 1 - stride, oy + 24, 2, 2, (226, 92, 78, 255))
            fill_rect(img, cx - 3, oy + 14 + bob, 7, 6, shirt)
            if f == "down":
                draw_line_px(img, cx - 2, oy + 14 + bob, cx - 2, oy + 18 + bob, bag)
                draw_line_px(img, cx + 2, oy + 14 + bob, cx + 2, oy + 18 + bob, bag)
            fill_ellipse_px(img, cx, oy + 9 + bob, 4.4, 4.2, skin)
            fill_ellipse_px(img, cx, oy + 6 + bob, 4.6, 2.8, hair)
            if f == "down":
                put_px(img, cx - 2, oy + 9 + bob, (28, 30, 38, 255))
                put_px(img, cx + 2, oy + 9 + bob, (28, 30, 38, 255))
            elif f in ("left", "right"):
                dx = -2 if f == "left" else 2
                put_px(img, cx + dx, oy + 9 + bob, (28, 30, 38, 255))

    # Row 4 & 5: 坐地揉眼哭泣与欢呼帧
    for r in (4, 5):
        for c in range(4):
            ox, oy = c * 20, r * 28
            cx = ox + 10
            fill_ellipse_px(img, cx, oy + 25, 5.2, 2.0, (12, 18, 28, 84))
            fill_rect(img, cx - 4, oy + 21, 9, 4, shorts)
            fill_rect(img, cx - 3, oy + 16, 7, 5, shirt)
            fill_ellipse_px(img, cx, oy + 11, 4.5, 4.2, skin)
            fill_ellipse_px(img, cx, oy + 8, 4.7, 2.8, hair)
            if c in (0, 1):
                # 揉眼落泪
                put_px(img, cx - 3, oy + 12, skin)
                put_px(img, cx + 3, oy + 12, skin)
                put_px(img, cx - 2, oy + 13, (112, 206, 248, 255))
                put_px(img, cx + 2, oy + 13, (112, 206, 248, 255))
            else:
                # 举手欢呼
                put_px(img, cx - 2, oy + 11, (28, 30, 38, 255))
                put_px(img, cx + 2, oy + 11, (28, 30, 38, 255))
                draw_line_px(img, cx - 4, oy + 16, cx - 5, oy + 12, skin)
                draw_line_px(img, cx + 4, oy + 16, cx + 5, oy + 12, skin)
    img.save(os.path.join(CHAR_DIR, "child.png"))


def generate_rabbit_sheet():
    # 16x16 单格，4列 x 4行 => 64x64（竖耳跳跃与垂耳团身白兔）
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    fur = (248, 250, 254, 255)
    fur_sh = (206, 218, 232, 255)
    ear_in = (242, 186, 198, 255)
    ruby = (216, 58, 84, 255)
    for r in range(4):
        for c in range(4):
            ox, oy = c * 16, r * 16
            hop = -2 if c in (1, 3) else 0
            fill_ellipse_px(img, ox + 8, oy + 14, 4.5, 1.5, (12, 18, 28, 70))
            if r == 3 and c >= 2:
                # 直立引颈张望姿态
                fill_ellipse_px(img, ox + 8, oy + 11, 3.2, 4.0, fur)
                fill_ellipse_px(img, ox + 8, oy + 6, 2.6, 2.4, fur)
                draw_line_px(img, ox + 7, oy + 1, ox + 7, oy + 4, fur)
                draw_line_px(img, ox + 9, oy + 1, ox + 9, oy + 4, fur)
                put_px(img, ox + 7, oy + 3, ear_in)
                put_px(img, ox + 9, oy + 3, ruby)
            else:
                dir_x = -1 if r == 1 else (1 if r == 2 else 0)
                fill_ellipse_px(img, ox + 8 - dir_x, oy + 11 + hop, 4.0, 2.8, fur)
                draw_line_px(img, ox + 5, oy + 13 + hop, ox + 11, oy + 13 + hop, fur_sh)
                hx = ox + 8 + dir_x * 2
                hy = oy + 9 + hop
                fill_ellipse_px(img, hx, hy, 2.6, 2.4, fur)
                # 耳朵
                draw_line_px(img, hx - 1, hy - 5, hx - 1, hy - 2, fur)
                draw_line_px(img, hx + 1, hy - 5, hx + 1, hy - 2, fur)
                put_px(img, hx - 1, hy - 3, ear_in)
                put_px(img, hx + (1 if dir_x >= 0 else -1), hy, ruby)
                # 小圆尾
                put_px(img, ox + 8 - dir_x * 4, oy + 11 + hop, fur)
    img.save(os.path.join(CHAR_DIR, "rabbit.png"))



PORTRAIT_THEMES = {
    "normal": ((20, 28, 40), (46, 64, 86), (168, 206, 232)),
    "smile": ((24, 32, 44), (58, 78, 98), (218, 232, 246)),
    "happy": ((28, 30, 44), (72, 68, 92), (248, 218, 176)),
    "pain": ((28, 14, 22), (76, 26, 38), (214, 58, 76)),
    "cold": ((12, 18, 30), (28, 44, 68), (112, 156, 198)),
    "shock": ((18, 20, 32), (52, 58, 82), (164, 232, 246)),
    "sad": ((16, 22, 36), (38, 52, 78), (132, 168, 212)),
    "worried": ((18, 24, 38), (44, 58, 84), (150, 188, 224)),
    "angry": ((30, 16, 24), (78, 32, 44), (228, 84, 92)),
    "broken": ((10, 18, 32), (22, 42, 68), (92, 158, 196)),
    "sleep": ((14, 20, 34), (34, 48, 74), (144, 182, 222)),
    "mock": ((22, 24, 34), (52, 56, 74), (156, 182, 196)),
    "tired": ((18, 18, 30), (44, 42, 64), (138, 136, 172)),
    "serious": ((16, 24, 36), (38, 56, 80), (162, 204, 232)),
    "fear": ((14, 14, 24), (38, 34, 54), (142, 152, 184)),
}


def make_skin_ramp(base_rgb, pale=False):
    r, g, b = base_rgb
    if pale:
        r = clamp_byte(r * 0.94 + 10)
        g = clamp_byte(g * 0.96 + 12)
        b = clamp_byte(b * 0.98 + 18)
    c_deep = (clamp_byte(r * 0.62), clamp_byte(g * 0.56), clamp_byte(b * 0.62), 255)
    c_sh2 = (clamp_byte(r * 0.78), clamp_byte(g * 0.72), clamp_byte(b * 0.75), 255)
    c_sh1 = (clamp_byte(r * 0.90), clamp_byte(g * 0.86), clamp_byte(b * 0.87), 255)
    c_mid = (r, g, b, 255)
    c_hi = (clamp_byte(r + (255 - r) * 0.45), clamp_byte(g + (255 - g) * 0.45), clamp_byte(b + (255 - b) * 0.48), 255)
    return [c_deep, c_sh2, c_sh1, c_mid, c_hi]


def make_hair_ramp(base_rgb):
    r, g, b = base_rgb
    c0 = (clamp_byte(r * 0.45), clamp_byte(g * 0.45), clamp_byte(b * 0.52), 255)
    c1 = (clamp_byte(r * 0.75), clamp_byte(g * 0.75), clamp_byte(b * 0.80), 255)
    c2 = (r, g, b, 255)
    c3 = (clamp_byte(r + 42), clamp_byte(g + 46), clamp_byte(b + 58), 255)
    c4 = (clamp_byte(r + 92), clamp_byte(g + 98), clamp_byte(b + 116), 255)
    return [c0, c1, c2, c3, c4]


def draw_portrait_bg(img, expr):
    c_outer, c_inner, c_glow = PORTRAIT_THEMES.get(expr, PORTRAIT_THEMES["normal"])
    for y in range(128):
        for x in range(128):
            dist = math.hypot((x - 64) / 72.0, (y - 58) / 72.0)
            t = max(0.0, min(1.0, 1.0 - dist * 0.85))
            col = dither_pick(c_outer, c_inner, t, x, y)
            put_px(img, x, y, (col[0], col[1], col[2], 255))
    add_glow(img, 64, 56, 48, c_glow, 48)
    if expr in ("pain", "angry"):
        # 边缘像素神经电脉冲纹理
        for i in range(8):
            ang = i * math.pi * 0.25 + 0.3
            x0 = 64 + math.cos(ang) * 46
            y0 = 56 + math.sin(ang) * 46
            x1 = 64 + math.cos(ang + 0.12) * 62
            y1 = 56 + math.sin(ang + 0.12) * 62
            draw_line_px(img, x0, y0, x1, y1, (220, 64, 82, 95))
    elif expr == "shock":
        for i in range(12):
            ang = i * math.pi / 6.0
            draw_line_px(img, 64 + math.cos(ang) * 44, 54 + math.sin(ang) * 44, 64 + math.cos(ang) * 62, 54 + math.sin(ang) * 62, (190, 240, 255, 70))
    elif expr == "broken":
        # 深海气泡微光点
        for bx, by, br in [(22, 34, 2), (104, 28, 3), (18, 86, 2), (108, 76, 2), (96, 46, 1)]:
            fill_ellipse_px(img, bx, by, br, br, (140, 214, 246, 90))
    elif expr in ("happy", "smile"):
        for sx, sy in [(22, 28), (104, 24), (18, 68), (108, 62)]:
            put_px(img, sx, sy, (255, 242, 198, 160))
            put_px(img, sx - 1, sy, (255, 242, 198, 90))
            put_px(img, sx + 1, sy, (255, 242, 198, 90))
            put_px(img, sx, sy - 1, (255, 242, 198, 90))
            put_px(img, sx, sy + 1, (255, 242, 198, 90))


def draw_portrait_eye(img, cx, cy, is_left, char_id, expr, eye_rgb):
    dir_s = -1 if is_left else 1
    if expr == "sleep":
        for dx in range(-6, 7):
            dy = int(round(1.8 - (dx * dx) / 22.0))
            put_px(img, cx + dx, cy + dy, (26, 28, 38, 255))
            if abs(dx) >= 3:
                put_px(img, cx + dx, cy + dy + 1, (54, 58, 72, 200))
        return
    if expr == "happy":
        for dx in range(-6, 7):
            dy = int(round(-2.0 + (dx * dx) / 16.0))
            put_px(img, cx + dx, cy + dy, (24, 26, 36, 255))
            put_px(img, cx + dx, cy + dy - 1, (48, 50, 64, 220))
        return

    rx = 6.5 if char_id == "xiaoyi" else (5.2 if char_id == "ye" else 5.8)
    ry = 4.8 if char_id == "xiaoyi" else (3.0 if char_id in ("ye", "kishi") else 4.0)
    if expr == "shock" or expr == "fear":
        ry += 1.0
    elif expr in ("cold", "tired", "mock"):
        ry -= 0.7

    # 眼白与顶部眼睑阴影
    for py in range(int(cy - ry - 1), int(cy + ry + 2)):
        for px in range(int(cx - rx - 1), int(cx + rx + 2)):
            nx = (px - cx) / rx
            ny = (py - cy) / ry
            if nx * nx + ny * ny <= 1.0:
                sclera = (238, 244, 250, 255) if ny > -0.3 else (196, 208, 222, 255)
                if expr == "shock" and char_id == "ye":
                    sclera = (244, 226, 228, 255)
                put_px(img, px, py, sclera)

    # 虹膜与瞳孔
    ir_r = ry * (0.72 if expr in ("shock", "fear") else 0.92)
    ir_x = cx + (-0.5 if is_left else 0.5)
    ir_y = cy + (0.4 if expr in ("sad", "broken") else 0.0)
    for py in range(int(ir_y - ir_r - 1), int(ir_y + ir_r + 2)):
        for px in range(int(ir_x - ir_r - 1), int(ir_x + ir_r + 2)):
            dist = math.hypot(px - ir_x, py - ir_y)
            if dist <= ir_r:
                ny = (py - ir_y) / max(1.0, ir_r)
                if dist <= ir_r * 0.42:
                    col = (12, 14, 22, 255)
                else:
                    bright = max(0.0, min(1.0, (ny + 0.6) * 0.65))
                    col = lerp_color((eye_rgb[0], eye_rgb[1], eye_rgb[2], 255), (clamp_byte(eye_rgb[0] + 76), clamp_byte(eye_rgb[1] + 88), clamp_byte(eye_rgb[2] + 104), 255), bright)
                    if expr == "broken":
                        col = lerp_color(col, (58, 68, 82, 255), 0.65)
                put_px(img, px, py, col)

    # 眼神光（broken 与 cold 刻意抑制高光体现空洞/冰冷）
    if expr not in ("broken", "cold"):
        put_px(img, ir_x - 2, ir_y - 2, (252, 254, 255, 255))
        put_px(img, ir_x - 1, ir_y - 2, (252, 254, 255, 255))
        put_px(img, ir_x - 2, ir_y - 1, (226, 242, 255, 235))
        if char_id in ("xiaoyi", "xiaolin", "nurse"):
            put_px(img, ir_x + 2, ir_y + 2, (196, 234, 255, 210))
    elif expr == "cold":
        put_px(img, ir_x + 1, ir_y + 2, (148, 186, 216, 160))

    # 上眼睑浓密睫毛弧线
    for dx in range(-int(rx) - 1, int(rx) + 2):
        curve = -ry + (dx * dx) / (rx * rx * 1.45) * 1.8
        if expr in ("angry", "pain", "serious"):
            curve += (dx * (-dir_s)) * 0.16
        ly = int(round(cy + curve))
        put_px(img, cx + dx, ly, (18, 20, 30, 255))
        put_px(img, cx + dx, ly - 1, (32, 34, 48, 230))
    # 眼尾微挑睫毛
    if char_id in ("xiaoyi", "nurse"):
        put_px(img, cx + dir_s * (int(rx) + 1), int(cy - 1), (18, 20, 30, 255))

    # 泪光点缀
    if expr in ("sad", "worried", "broken"):
        put_px(img, cx - dir_s * 2, int(cy + ry), (182, 234, 255, 235))
        put_px(img, cx - dir_s * 1, int(cy + ry), (232, 250, 255, 245))
        if expr == "broken":
            for ty in range(int(cy + ry + 1), int(cy + ry + 14)):
                put_px(img, cx - dir_s * 1 + (ty % 2), ty, (164, 224, 252, 175))

    # 眉毛
    by_base = cy - int(ry) - 4
    for dx in range(-6, 7):
        slope = 0.0
        if expr in ("angry", "serious"):
            slope = dx * (-dir_s) * 0.32 + 1.2
        elif expr in ("pain", "sad", "worried", "broken", "fear"):
            slope = dx * dir_s * 0.28 - 0.5
        elif expr == "mock" and not is_left:
            slope = -1.6 + abs(dx) * 0.15
        by = int(round(by_base + slope + (dx * dx) * 0.04))
        put_px(img, cx + dx, by, (34, 34, 46, 235))
        if abs(dx) <= 4:
            put_px(img, cx + dx, by + 1, (54, 52, 66, 150))


def generate_portrait(char_id, expr):
    spec = HUMAN_SPECS[char_id]
    img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    draw_portrait_bg(img, expr)

    pale_mode = expr in ("broken", "pain", "fear", "shock") or char_id == "no53"
    skin_ramp = make_skin_ramp(spec["skin"], pale=pale_mode)
    hair_ramp = make_hair_ramp(spec["hair"])
    style = spec["hair_style"]

    # 1. 后发底衬层
    if style in ("long_sidelock", "long_sleek", "messy_veil"):
        for py in range(36, 122):
            half_hw = 30 + (py - 36) * 0.14
            for px in range(int(64 - half_hw), int(64 + half_hw)):
                nx = (px - 64) / half_hw
                shade = 0.25 + 0.35 * (1.0 - abs(nx))
                put_px(img, px, py, dither_ramp(hair_ramp, shade * 0.65, px, py))
    elif style == "bob_bangs":
        for py in range(34, 94):
            flare = math.sin((py - 34) / 60.0 * math.pi) * 4.5
            half_hw = 28 + flare
            for px in range(int(64 - half_hw), int(64 + half_hw)):
                nx = (px - 64) / half_hw
                put_px(img, px, py, dither_ramp(hair_ramp, 0.2 + 0.35 * (1.0 - abs(nx)), px, py))

    # 2. 颈部与胸肩服装层
    shoulder_half = 29 if char_id in ("xiaoyi", "no53") else (33 if char_id == "xiaolin" else (44 if char_id == "guard" else 38))
    neck_half = 8 if char_id in ("xiaoyi", "no53", "xiaolin") else 10

    for py in range(74, 98):
        for px in range(64 - neck_half, 64 + neck_half + 1):
            nx = (px - 64) / float(neck_half)
            # 下巴投下的弧形暗影
            chin_shadow = 1.0 if py < 83 + int((1.0 - nx * nx) * 4) else 0.0
            light = 0.58 - nx * 0.22 - chin_shadow * 0.32
            put_px(img, px, py, dither_ramp(skin_ramp, max(0.08, min(0.92, light)), px, py))
    # 锁骨微光与凹窝阴影
    if char_id in ("xiaolin", "xiaoyi", "no53", "liulan"):
        draw_line_px(img, 55, 93, 61, 95, skin_ramp[1])
        draw_line_px(img, 73, 93, 67, 95, skin_ramp[1])
        draw_line_px(img, 55, 92, 60, 94, skin_ramp[4])

    coat_base = spec["coat"]
    coat_sh = spec["coat_sh"]
    coat_ramp = [
        (clamp_byte(coat_sh[0] * 0.72), clamp_byte(coat_sh[1] * 0.74), clamp_byte(coat_sh[2] * 0.80), 255),
        (coat_sh[0], coat_sh[1], coat_sh[2], 255),
        (coat_base[0], coat_base[1], coat_base[2], 255),
        (clamp_byte(coat_base[0] + (255 - coat_base[0]) * 0.6), clamp_byte(coat_base[1] + (255 - coat_base[1]) * 0.6), clamp_byte(coat_base[2] + (255 - coat_base[2]) * 0.6), 255),
    ]

    for py in range(88, 127):
        t_row = (py - 88) / 39.0
        cur_hw = neck_half + 4 + (shoulder_half - neck_half - 4) * (t_row ** 0.55)
        for px in range(int(64 - cur_hw), int(64 + cur_hw) + 1):
            dx = px - 64
            # 领口开合造型
            v_open = max(0, 12 - (py - 88) * 0.85)
            if char_id in ("kishi", "nurse", "vip_yang", "guard"):
                v_open = max(0, 6 - (py - 88) * 0.9)
            if abs(dx) < v_open:
                if py > 95:
                    put_px(img, px, py, (spec["inner"][0], spec["inner"][1], spec["inner"][2], 255))
                continue
            if spec.get("open_coat") and abs(dx) < 11 and py >= 94:
                in_c = spec["inner"]
                shade_in = 0.88 if dx < 2 else 0.74
                put_px(img, px, py, (clamp_byte(in_c[0] * shade_in), clamp_byte(in_c[1] * shade_in), clamp_byte(in_c[2] * shade_in), 255))
                continue

            nx = dx / max(1.0, cur_hw)
            fold = math.sin(dx * 0.42 + py * 0.12) * 0.08
            light = 0.68 - nx * 0.28 + fold - (0.15 if abs(abs(dx) - v_open) < 2.2 else 0.0)
            if abs(px - int(64 - cur_hw)) <= 1 or abs(px - int(64 + cur_hw)) <= 1:
                put_px(img, px, py, (28, 36, 48, 255))
            else:
                put_px(img, px, py, dither_ramp(coat_ramp, max(0.05, min(0.98, light)), px, py))

    # 服装标志性细节：倒垂银树徽章 / 暗金复古钢笔 / 翻领折线
    if spec.get("emblem"):
        draw_tree_emblem_mini(img, 76, 108, 2)
    if spec.get("gold_pen"):
        fill_rect(img, 75, 106, 10, 2, (168, 182, 198, 255))
        draw_line_px(img, 78, 101, 78, 108, (238, 192, 78, 255))
        draw_line_px(img, 79, 102, 79, 108, (176, 128, 36, 255))
        put_px(img, 78, 101, (255, 244, 186, 255))
    if char_id in ("ye", "liulan", "yangdai", "kishi", "gold_prof"):
        draw_line_px(img, 54, 90, 48, 114, coat_ramp[0])
        draw_line_px(img, 74, 90, 80, 114, coat_ramp[0])

    # 3. 立体面部解剖曲面渲染（饱满头骨圆弧 + 柔和日系瓜子/鹅蛋下颌线）
    face_top = 24
    face_bot = 80 if char_id in ("xiaoyi", "xiaolin", "no53") else 83
    max_face_hw = 22.0 if char_id in ("xiaoyi", "no53") else (22.8 if char_id in ("xiaolin", "nurse") else 23.6)

    # 双耳（紧贴脸侧）
    ear_x = int(max_face_hw) - 1
    for side in (-1, 1):
        fill_ellipse_px(img, 64 + side * ear_x, 57, 3.2, 5.8, skin_ramp[2])
        fill_ellipse_px(img, 64 + side * ear_x, 57, 1.5, 3.2, skin_ramp[1])

    for py in range(face_top, face_bot + 1):
        t_y = (py - face_top) / float(face_bot - face_top)
        if t_y < 0.48:
            # 饱满圆润的头颅上半球椭圆
            ny_top = (0.48 - t_y) / 0.48
            hw = max_face_hw * math.sqrt(max(0.04, 1.0 - (ny_top ** 2) * 0.88))
        else:
            # 柔和弧线收窄至圆润小下巴（避免生硬直线尖刺）
            u = (t_y - 0.48) / 0.52
            chin_w = 3.6 if char_id in ("xiaoyi", "no53") else (4.2 if char_id in ("xiaolin", "nurse") else 5.2)
            curve = math.cos(u * math.pi * 0.5) ** (1.18 if char_id in ("xiaoyi", "no53") else 1.02)
            hw = chin_w + (max_face_hw - chin_w) * curve
            if u > 0.90:
                tip_u = (u - 0.90) / 0.10
                hw *= math.sqrt(max(0.12, 1.0 - tip_u * tip_u * 0.72))
        if hw < 2.0:
            continue
        x_l = int(round(64 - hw))
        x_r = int(round(64 + hw))
        for px in range(x_l, x_r + 1):
            if px == x_l or px == x_r or (py == face_bot and abs(px - 64) <= int(hw)):
                put_px(img, px, py, (36, 32, 42, 255))
                continue
            nx = (px - 64) / hw
            ny = (t_y - 0.45) * 1.5
            nz = math.sqrt(max(0.08, 1.0 - min(0.92, nx * nx * 0.78 + ny * ny * 0.42)))
            lit = nz * 0.70 - nx * 0.20 - ny * 0.12
            if expr == "cold" and px > 62:
                lit -= 0.22
            if char_id == "ye" and 0.54 < t_y < 0.82 and 0.42 < abs(nx) < 0.76:
                lit -= 0.14
            col = dither_ramp(skin_ramp, max(0.08, min(0.96, lit)), px, py)
            if px == x_r - 1 and expr != "broken":
                col = lerp_color(col, (186, 226, 250, 255), 0.35)
            put_px(img, px, py, col)

    # 脸颊红晕 / 黑眼圈 / 老年法令纹
    if expr in ("happy", "smile") and char_id in ("xiaoyi", "xiaolin"):
        add_glow(img, 51, 63, 6, (244, 132, 140), 72)
        add_glow(img, 77, 63, 6, (244, 132, 140), 72)
    if expr == "tired":
        for side in (-1, 1):
            for dx in range(-5, 6):
                put_px(img, 64 + side * 10 + dx, 60 + abs(dx) // 3, (88, 76, 108, 165))
                put_px(img, 64 + side * 10 + dx, 61 + abs(dx) // 3, (104, 90, 122, 120))
    if char_id == "ye":
        draw_line_px(img, 55, 63, 52, 71, skin_ramp[1])
        draw_line_px(img, 73, 63, 76, 71, skin_ramp[1])
        draw_line_px(img, 56, 39, 72, 39, skin_ramp[1])
        draw_line_px(img, 58, 42, 70, 42, skin_ramp[1])

    # 立体鼻梁高光与鼻底微影
    draw_line_px(img, 63, 56, 63, 63, skin_ramp[4])
    put_px(img, 64, 64, skin_ramp[1])
    put_px(img, 65, 64, skin_ramp[1])

    # 单小林剧痛鼻下鲜红鼻血
    if char_id == "xiaolin" and expr == "pain":
        draw_line_px(img, 63, 65, 63, 71, (208, 34, 48, 255))
        put_px(img, 62, 69, (234, 64, 76, 225))

    # 4. 嘴唇与情绪口型
    my = 71 if char_id in ("xiaoyi", "xiaolin", "no53") else 73
    lip_col = spec.get("lips", (176, 112, 112))
    if expr in ("smile", "happy"):
        for dx in range(-5, 6):
            dy = -int(abs(dx) * 0.35)
            put_px(img, 64 + dx, my + dy, (lip_col[0], lip_col[1], lip_col[2], 255))
        if expr == "happy":
            fill_rect(img, 61, my, 7, 2, (218, 98, 108, 255))
            draw_line_px(img, 61, my - 1, 67, my - 1, (250, 246, 248, 255))
    elif expr == "mock":
        draw_line_px(img, 59, my + 1, 66, my, (142, 98, 96, 255))
        draw_line_px(img, 66, my, 70, my - 2, (142, 98, 96, 255))
    elif expr in ("shock", "fear"):
        fill_ellipse_px(img, 64, my, 3.0, 2.2, (86, 44, 54, 255))
    elif expr in ("angry", "pain"):
        draw_line_px(img, 59, my, 69, my + 1, (146, 82, 88, 255))
        put_px(img, 59, my + 1, (146, 82, 88, 255))
    elif expr in ("sad", "worried", "broken"):
        for dx in range(-4, 5):
            dy = int(abs(dx) * 0.28)
            put_px(img, 64 + dx, my + dy, (158, 114, 122, 235))
    else:
        draw_line_px(img, 60, my, 68, my, (lip_col[0], lip_col[1], lip_col[2], 245))
        if spec.get("lips"):
            draw_line_px(img, 61, my + 1, 67, my + 1, (clamp_byte(lip_col[0] + 24), clamp_byte(lip_col[1] + 24), clamp_byte(lip_col[2] + 28), 235))
            put_px(img, 63, my + 1, (255, 188, 196, 220))

    # 5. 双眼精细刻画（黄金眼距 54 / 74）
    draw_portrait_eye(img, 54, 55, True, char_id, expr, spec["eye"])
    draw_portrait_eye(img, 74, 55, False, char_id, expr, spec["eye"])

    # 眼镜刻画（杨代银丝眼镜 / 岸本方框眼镜）
    if spec.get("glasses"):
        frame_c = (212, 228, 242, 240) if char_id == "yangdai" else (62, 72, 86, 245)
        glare_a = 175 if expr == "serious" else 95
        for cx_g in (54, 74):
            stroke_rect(img, cx_g - 7, 50, 15, 11, frame_c)
            draw_line_px(img, cx_g - 5, 58, cx_g, 51, (232, 248, 255, glare_a))
            draw_line_px(img, cx_g - 3, 59, cx_g + 2, 52, (212, 242, 255, glare_a // 2))
        draw_line_px(img, 61, 54, 67, 54, frame_c)

    if spec.get("visor"):
        fill_rect(img, 44, 49, 40, 12, (24, 152, 178, 215))
        draw_line_px(img, 47, 51, 72, 51, (192, 248, 255, 220))
        stroke_rect(img, 44, 49, 40, 12, (28, 38, 52, 255))

    # 6. 前发刘海、发丝簇、湿发、天使环高光
    if style == "bald_fringe":
        # 贴合头骨两侧的灰白鬓发簇（shock 时凌乱炸毛）
        for side in (-1, 1):
            for py in range(36, 56):
                base_x = int(round(64 + side * (max_face_hw - 1.5 - max(0, (42 - py) * 0.35))))
                tuft = (py * 3) % 4 if expr == "shock" else (py % 2)
                for w in range(4 + tuft):
                    put_px(img, base_x + side * w, py, hair_ramp[2 if w < 2 else 3])
    else:
        # 额前刘海在皮肤上的柔和锯齿投影
        for px in range(43, 86):
            bang_len = 44 + int(math.sin(px * 0.45) * 3.5)
            if style == "bob_bangs":
                gap = -2 if px in (51, 61, 73) else (-1 if px in (52, 62, 74) else 0)
                bang_len = 46 + gap
            elif style == "messy_veil":
                bang_len = 62 if px < 68 else 49
            put_px(img, px, bang_len + 1, (skin_ramp[0][0], skin_ramp[0][1], skin_ramp[0][2], 145))
            put_px(img, px, bang_len + 2, (skin_ramp[1][0], skin_ramp[1][1], skin_ramp[1][2], 95))

        for py in range(16, 70):
            for px in range(34, 95):
                dx = px - 64
                dy = py - 42
                in_dome = (dx * dx) / (27.5 * 27.5) + (dy * dy) / (25.5 * 25.5) <= 1.0 and py <= 45
                in_bang = False
                if abs(dx) <= 22:
                    if style == "bob_bangs":
                        gap = -3 if px in (51, 61, 73) else (-1 if px in (50, 52, 62, 74) else 0)
                        limit_y = 46 + gap
                        in_bang = 24 <= py <= limit_y
                    elif style == "messy_veil":
                        limit_y = 73 - abs((px - 52) % 5) * 3 if px < 67 else 48 + (px % 4) * 2
                        in_bang = 24 <= py <= limit_y and not (68 <= px <= 81 and py >= 48)
                    else:
                        strand = int(math.sin(px * 0.55) * 4.2 + math.cos(px * 0.27) * 2.2)
                        in_bang = 24 <= py <= 43 + strand

                in_side = False
                if style == "bob_bangs" and 19 <= abs(dx) <= 27 and 32 <= py <= 86:
                    curl = math.sin((py - 58) * 0.14) * 2.2 if py > 60 else 0.0
                    in_side = abs(abs(dx) - (23.2 - curl)) <= 3.6
                elif style == "long_sidelock":
                    if -26 <= dx <= -17 and 32 <= py <= 108:
                        in_side = abs(dx - (-21 + (py - 32) * 0.05)) <= 3.2
                    elif 20 <= dx <= 26 and 32 <= py <= 82:
                        in_side = True
                elif style in ("long_sleek", "messy_veil") and 19 <= abs(dx) <= 27 and 32 <= py <= 108:
                    in_side = True
                elif style in ("boy_short", "neat_youth", "parted_strict") and 20 <= abs(dx) <= 25 and 32 <= py <= 56:
                    in_side = True

                if in_dome or in_bang or in_side:
                    streak = math.sin(px * 0.9) * 0.12
                    ring = 0.36 if (27 <= py <= 31 and abs(dx) <= 17 and (px % 3 != 0)) else 0.0
                    h_lit = 0.42 - (dx / 30.0) * 0.16 - ((py - 22) / 70.0) * 0.18 + streak + ring
                    put_px(img, px, py, dither_ramp(hair_ramp, max(0.05, min(0.98, h_lit)), px, py))

        if char_id == "xiaoyi" and expr == "broken":
            for sx, sy0, sy1 in [(46, 45, 68), (58, 45, 53), (70, 45, 52), (81, 45, 70)]:
                draw_line_px(img, sx, sy0, sx + 1, sy1, hair_ramp[1])
            for wx, wy in [(48, 58), (80, 62), (59, 49)]:
                put_px(img, wx, wy, (196, 238, 255, 220))

    # 7. 单小林 pain 自然抬手按住额角与眉心（带前臂衣袖、手掌与分开的五指）
    if char_id == "xiaolin" and expr == "pain":
        # 左下抬起的前臂病号服袖口与手腕
        for step_i in range(28):
            ax = 34 + int(step_i * 0.42)
            ay = 112 - step_i * 2
            fill_rect(img, ax - 5, ay, 10, 3, coat_ramp[2] if step_i < 18 else skin_ramp[2])
            put_px(img, ax + 5, ay, coat_ramp[1] if step_i < 18 else skin_ramp[1])
        # 手掌与四指横按左额角
        fill_ellipse_px(img, 47, 50, 6.5, 5.5, skin_ramp[2])
        for f_idx, (fx1, fy1) in enumerate([(56, 42), (58, 45), (58, 49), (56, 53)]):
            draw_line_px(img, 45, 46 + f_idx * 2, fx1, fy1, skin_ramp[3])
            draw_line_px(img, 45, 47 + f_idx * 2, fx1, fy1 + 1, skin_ramp[1])

    if expr in ("shock", "fear", "pain"):
        put_px(img, 80, 47, (196, 238, 255, 235))
        put_px(img, 80, 48, (196, 238, 255, 245))
        put_px(img, 79, 49, (152, 214, 248, 210))

    # 8. 头部屏蔽脑机装备（圆润饱满半球形金属蘑菇穹顶）
    gear = spec["head_gear"]
    if gear == "mushroom" and expr != "shock":
        for py in range(13, 41):
            t_m = (py - 13) / 28.0
            ny_m = 1.0 - min(1.0, t_m * 1.05)
            hw_m = 32.0 * math.sqrt(max(0.06, 1.0 - ny_m * ny_m * 0.92))
            for px in range(int(64 - hw_m), int(64 + hw_m) + 1):
                nx = (px - 64) / max(1.0, hw_m)
                metal_ramp = [(54, 64, 78, 255), (96, 110, 126, 255), (148, 164, 182, 255), (198, 212, 226, 255), (240, 248, 255, 255)]
                m_lit = 0.68 - nx * 0.30 - t_m * 0.16 + (0.24 if (-0.55 < nx < -0.15 and t_m < 0.72) else 0.0)
                if py >= 38 or abs(px - int(64 - hw_m)) <= 1 or abs(px - int(64 + hw_m)) <= 1:
                    put_px(img, px, py, (34, 42, 54, 255))
                else:
                    put_px(img, px, py, dither_ramp(metal_ramp, max(0.05, min(0.98, m_lit)), px, py))
        draw_line_px(img, 64, 14, 64, 37, (68, 80, 96, 220))
        for lx in (44, 54, 64, 74, 84):
            fill_rect(img, lx - 1, 34, 3, 2, (56, 226, 214, 255))
            put_px(img, lx, 34, (212, 255, 252, 255))
    elif gear in ("band", "band_dark"):
        band_c = (212, 226, 240, 255) if gear == "band" else (78, 92, 110, 255)
        band_sh = (132, 148, 168, 255) if gear == "band" else (42, 52, 66, 255)
        for px in range(38, 91):
            by = int(round(32 + ((px - 64) ** 2) / 110.0))
            put_px(img, px, by, band_c)
            put_px(img, px, by + 1, band_sh)
        for sx in (39, 89):
            fill_rect(img, sx - 2, 37, 4, 6, band_sh)
            put_px(img, sx, 39, (64, 232, 222, 255))

    # 9. 外圈精致 2px 临床暗银装饰画框（纯几何零文字）
    stroke_rect(img, 0, 0, 128, 128, (14, 18, 26, 255))
    stroke_rect(img, 1, 1, 126, 126, (76, 94, 116, 190))
    for cx_c, cy_c in [(3, 3), (124, 3), (3, 124), (124, 124)]:
        put_px(img, cx_c, cy_c, (132, 196, 218, 220))

    img.save(os.path.join(PORTRAIT_DIR, f"{char_id}_{expr}.png"))


def generate_all_portraits():
    portrait_plan = {
        "xiaolin": ["normal", "pain", "smile", "cold", "shock", "sad"],
        "xiaoyi": ["normal", "happy", "worried", "angry", "broken", "sleep"],
        "nurse": ["normal", "smile"],
        "ye": ["normal", "mock", "shock"],
        "liulan": ["normal", "angry", "tired"],
        "yangdai": ["normal", "serious"],
        "kishi": ["normal"],
        "no53": ["normal", "fear"],
        "guard": ["normal"],
        "gold_prof": ["normal"],
        "vip_yang": ["normal"],
    }
    for cid, exprs in portrait_plan.items():
        for ex in exprs:
            generate_portrait(cid, ex)



def draw_tiled_floor(img, x0, y0, w, h, c_light, c_dark, c_grout, tile_w=16, tile_h=12):
    for py in range(y0, y0 + h):
        ry = py - y0
        is_gy = (ry % tile_h) == 0
        ty = ry // tile_h
        for px in range(x0, x0 + w):
            rx = px - x0
            is_gx = (rx % tile_w) == 0
            tx = rx // tile_w
            if is_gx or is_gy:
                put_px(img, px, py, c_grout)
            else:
                checker = (tx + ty) & 1
                base = c_light if checker == 0 else c_dark
                # 细微顶光柔和中心提亮
                cx_dist = abs((px - (x0 + w * 0.5)) / max(1.0, w * 0.55))
                cy_dist = abs((py - (y0 + h * 0.45)) / max(1.0, h * 0.6))
                vignette = max(0.0, min(0.28, (cx_dist * cx_dist + cy_dist * cy_dist) * 0.18))
                col = lerp_color(base, c_grout, vignette)
                put_px(img, px, py, col)


def draw_soft_white_wall(img, x0, y0, w, h, tint=(242, 246, 251, 255), shade=(198, 210, 224, 255)):
    for py in range(y0, y0 + h):
        t = (py - y0) / max(1.0, float(h - 1))
        for px in range(x0, x0 + w):
            panel_seam = ((px - x0) % 24) == 0
            c = dither_pick(tint, shade, t * 0.65, px, py)
            if panel_seam:
                c = lerp_color(c, (164, 178, 196, 255), 0.45)
            put_px(img, px, py, c)
    # 顶部洗墙冷白灯带与底部医疗踢脚线
    fill_rect(img, x0, y0, w, 2, (252, 254, 255, 255))
    fill_rect(img, x0, y0 + 2, w, 2, (214, 236, 248, 255))
    fill_rect(img, x0, y0 + h - 4, w, 4, (176, 190, 206, 255))
    draw_line_px(img, x0, y0 + h - 1, x0 + w - 1, y0 + h - 1, (132, 148, 166, 255))


def generate_stage_ward_dual():
    img = Image.new("RGBA", (480, 270), (8, 11, 18, 255))
    # 地下封闭建筑外轮廓暗影底座
    fill_rect(img, 38, 22, 404, 198, (18, 24, 36, 255))
    fill_rect(img, 42, 26, 396, 188, (34, 44, 58, 255))

    # 左病房（51号单小林：冷青白光洁质感）
    draw_soft_white_wall(img, 52, 32, 176, 40, (244, 249, 254, 255), (196, 212, 228, 255))
    draw_tiled_floor(img, 52, 72, 176, 134, (236, 243, 250, 255), (226, 235, 245, 255), (198, 212, 226, 255), 16, 12)
    # 左后墙隐藏掌纹裂合门微缝 (X=140)
    stroke_rect(img, 126, 38, 28, 34, (210, 222, 236, 255))
    draw_line_px(img, 140, 38, 140, 71, (186, 202, 218, 255))

    # 右病房（52号单小伊：镜像对称囚笼 + 右下瑟缩角落孤寂微影反差）
    draw_soft_white_wall(img, 252, 32, 176, 40, (240, 244, 250, 255), (190, 202, 218, 255))
    draw_tiled_floor(img, 252, 72, 176, 134, (230, 237, 246, 255), (220, 228, 240, 255), (190, 204, 220, 255), 16, 12)
    stroke_rect(img, 326, 38, 28, 34, (206, 218, 232, 255))
    draw_line_px(img, 340, 38, 340, 71, (182, 196, 214, 255))
    # 右下瑟缩角落环境暗影 (408, 184) 与右侧远墙压抑阴影
    add_glow(img, 414, 192, 34, (26, 36, 54), 92)
    fill_rect(img, 422, 72, 6, 134, (176, 188, 206, 95))

    # 左右两侧外包厚墙与底部截面墙体
    fill_rect(img, 42, 26, 10, 186, (218, 228, 238, 255))
    fill_rect(img, 428, 26, 10, 186, (212, 222, 234, 255))
    fill_rect(img, 42, 206, 396, 8, (148, 164, 182, 255))
    fill_rect(img, 42, 214, 396, 6, (68, 82, 100, 255))

    # 核心视觉灵魂：正中央厚重纯白复合隔墙 X=228..252 (中心 X=240)
    # 先在左右病房地板投下柔和立体墙根阴影
    fill_rect(img, 222, 72, 6, 134, (158, 176, 196, 115))
    fill_rect(img, 252, 72, 6, 134, (152, 170, 192, 125))
    # 墙体流形白壁两侧外层与重型金属隔音芯层
    fill_rect(img, 228, 26, 24, 188, (238, 244, 250, 255))
    fill_rect(img, 228, 26, 4, 188, (248, 252, 255, 255))
    fill_rect(img, 248, 26, 4, 188, (232, 240, 248, 255))
    # 顶部厚重金属隔音装甲切面
    fill_rect(img, 232, 26, 16, 180, (112, 128, 146, 255))
    fill_rect(img, 235, 26, 10, 180, (74, 88, 106, 255))
    draw_line_px(img, 240, 26, 240, 206, (38, 48, 62, 255))
    for ry in range(34, 204, 16):
        put_px(img, 233, ry, (186, 204, 222, 255))
        put_px(img, 246, ry, (186, 204, 222, 255))
    # 顶部左右病房冷白顶光光晕
    add_glow(img, 140, 96, 72, (235, 248, 255), 36)
    add_glow(img, 340, 96, 68, (228, 242, 255), 28)

    img.save(os.path.join(STAGE_DIR, "ward_dual.png"))


def generate_stage_corridor_ring():
    img = Image.new("RGBA", (480, 270), (8, 11, 18, 255))
    fill_rect(img, 24, 34, 432, 174, (28, 38, 52, 255))
    # 弧形走廊后墙与地面
    draw_soft_white_wall(img, 40, 42, 400, 54, (236, 243, 250, 255), (186, 202, 218, 255))
    draw_tiled_floor(img, 40, 96, 400, 98, (224, 233, 242, 255), (212, 222, 234, 255), (182, 196, 212, 255), 20, 14)

    # 表现同心圆环走廊的微弧导引条（地面与墙腰银青弧线）
    for px in range(44, 436):
        arc = int(round(((px - 240) / 196.0) ** 2 * 6.0))
        put_px(img, px, 68 + arc // 2, (92, 194, 204, 185))
        put_px(img, px, 142 + arc, (156, 176, 196, 210))
        put_px(img, px, 143 + arc, (112, 196, 206, 165))

    # 走廊中段倒垂银树地砖拼花 (240, 142)
    draw_tree_emblem_mini(img, 240, 142, 3)

    # 三扇无文字隐秘病房门：门顶用 1 / 2 / 3 颗几何发光点区分 51 / 52 / 53 号门
    doors = [(132, 1, (72, 224, 218, 255)), (224, 2, (72, 224, 218, 255)), (316, 3, (226, 86, 98, 255))]
    for dx, dots_n, dot_col in doors:
        fill_rect(img, dx - 14, 52, 28, 44, (228, 236, 246, 255))
        stroke_rect(img, dx - 14, 52, 28, 44, (152, 168, 188, 255))
        draw_line_px(img, dx, 52, dx, 95, (168, 184, 202, 255))
        for i in range(dots_n):
            lx = dx - (dots_n - 1) * 2 + i * 4
            put_px(img, lx, 48, dot_col)
            add_glow(img, lx, 48, 4, dot_col, 85)

    # 左右两端三岔甬道气密电梯舱 passage_left(56,142) & passage_right(424,142)
    for px_pod, is_right in [(46, False), (434, True)]:
        bx = px_pod - 18 if not is_right else px_pod - 6
        fill_rect(img, bx, 64, 24, 126, (162, 178, 196, 255))
        stroke_rect(img, bx, 64, 24, 126, (88, 104, 122, 255))
        fill_rect(img, bx + 4, 76, 16, 102, (54, 68, 86, 255))
        draw_line_px(img, bx + 12, 76, bx + 12, 177, (116, 198, 214, 200))
        if is_right:
            # 右端向上出口甬道透出微弱暖金天光暗示
            add_glow(img, bx + 12, 84, 18, (255, 228, 168), 75)

    fill_rect(img, 24, 194, 432, 10, (78, 92, 112, 255))
    img.save(os.path.join(STAGE_DIR, "corridor_ring.png"))


def generate_stage_surgery_room():
    img = Image.new("RGBA", (480, 270), (6, 9, 15, 255))
    fill_rect(img, 84, 30, 312, 184, (32, 44, 58, 255))
    draw_soft_white_wall(img, 92, 36, 296, 48, (214, 228, 238, 255), (158, 178, 196, 255))
    # 医疗管线与墙面氧气负压接口（纯几何色点）
    draw_line_px(img, 96, 62, 384, 62, (118, 148, 168, 255))
    for gx, gcol in [(164, (72, 212, 196, 255)), (172, (226, 92, 98, 255)), (180, (238, 202, 88, 255))]:
        fill_rect(img, gx, 58, 4, 4, gcol)

    draw_tiled_floor(img, 92, 84, 296, 122, (198, 214, 226, 255), (186, 202, 216, 255), (154, 172, 188, 255), 16, 12)
    # 左下通道口 op_door(120, 176)
    fill_rect(img, 98, 198, 44, 8, (112, 132, 152, 255))
    draw_line_px(img, 102, 202, 138, 202, (82, 218, 214, 220))

    # 顶部悬垂巨型六边蜂窝手术无影灯盘与中央聚光区
    draw_line_px(img, 240, 10, 240, 34, (132, 148, 166, 255))
    fill_ellipse_px(img, 240, 38, 24, 7, (172, 188, 206, 255))
    fill_ellipse_px(img, 240, 40, 20, 5, (238, 250, 255, 255))
    for lx in (-12, -4, 4, 12):
        fill_ellipse_px(img, 240 + lx, 40, 2.5, 1.5, (196, 244, 255, 255))
    add_glow(img, 240, 132, 68, (238, 252, 255), 62)

    img.save(os.path.join(STAGE_DIR, "surgery_room.png"))


def generate_stage_atrium_center():
    img = Image.new("RGBA", (480, 270), (8, 12, 20, 255))
    fill_rect(img, 52, 16, 384, 204, (26, 36, 52, 255))

    # 二楼观察连廊 Y=20..66（俯瞰位 upper_gallery_1/2/3 在 Y=54）
    fill_rect(img, 60, 20, 368, 44, (44, 58, 78, 255))
    draw_tiled_floor(img, 64, 42, 360, 22, (86, 102, 124, 255), (76, 92, 112, 255), (58, 72, 92, 255), 16, 11)
    # 二楼半透明防护玻璃栏杆
    fill_rect(img, 64, 56, 360, 8, (138, 196, 224, 110))
    draw_line_px(img, 64, 56, 424, 56, (206, 224, 240, 235))

    # 后墙中央巨幅 50 顶点最短路几何图论节点连线大屏（纯图形零文字！）
    fill_rect(img, 126, 22, 148, 28, (14, 26, 42, 255))
    stroke_rect(img, 126, 22, 148, 28, (92, 136, 168, 255))
    # 顶部倒计时色彩进度条（纯色条无数字）
    fill_rect(img, 132, 25, 136, 3, (34, 52, 72, 255))
    fill_rect(img, 132, 25, 92, 3, (64, 228, 214, 255))
    nodes = [(138, 42), (152, 33), (166, 44), (182, 32), (198, 41), (214, 31), (228, 43), (246, 34), (262, 40)]
    for i in range(len(nodes) - 1):
        draw_line_px(img, nodes[i][0], nodes[i][1], nodes[i + 1][0], nodes[i + 1][1], (42, 96, 128, 200))
        draw_line_px(img, nodes[i][0], nodes[i][1], nodes[i + 1][0], nodes[i + 1][1], (92, 244, 232, 235))
    for nx, ny in nodes:
        fill_ellipse_px(img, nx, ny, 1.8, 1.8, (218, 255, 252, 255))

    # 一楼评估主厅后墙与地面 Rect2(64, 92, 236, 118)
    draw_soft_white_wall(img, 60, 64, 242, 28, (232, 240, 248, 255), (182, 198, 216, 255))
    draw_tiled_floor(img, 60, 92, 242, 118, (232, 240, 248, 255), (220, 230, 242, 255), (190, 204, 220, 255), 18, 14)

    # 玛茵之脑圆形升降地舱盖 brain_vat(232, 136)
    fill_ellipse_px(img, 232, 136, 24, 14, (164, 180, 198, 255))
    fill_ellipse_px(img, 232, 136, 20, 11, (198, 212, 226, 255))
    draw_line_px(img, 212, 136, 252, 136, (118, 136, 156, 255))

    # 右侧单向透明观察隔间 Rect2(316, 96, 108, 110)
    draw_soft_white_wall(img, 314, 64, 112, 32, (224, 232, 242, 255), (176, 190, 208, 255))
    draw_tiled_floor(img, 314, 96, 112, 114, (218, 228, 238, 255), (208, 218, 230, 255), (178, 192, 208, 255), 16, 12)

    # X=302..314 单向观察隔墙导槽基座（墙体开闭状态由 diorama_stage 动态渲染）
    fill_rect(img, 302, 64, 12, 146, (122, 142, 164, 255))
    img.save(os.path.join(STAGE_DIR, "atrium_center.png"))


def generate_stage_e3_water_tank():
    img = Image.new("RGBA", (480, 270), (6, 8, 14, 255))
    fill_rect(img, 38, 28, 404, 190, (20, 26, 36, 255))

    # 左侧：E3 阴冷潮湿混凝土受刑室 Rect2(48, 80, 188, 128)
    for py in range(36, 80):
        for px in range(44, 236):
            stain = math.sin(px * 0.17) * math.cos(py * 0.23) * 0.25
            t = 0.35 + (py - 36) / 44.0 * 0.35 + stain
            col = dither_pick((64, 76, 86, 255), (42, 50, 58, 255), max(0.0, min(1.0, t)), px, py)
            put_px(img, px, py, col)
    draw_tiled_floor(img, 44, 80, 192, 130, (74, 86, 96, 255), (64, 76, 86, 255), (44, 52, 62, 255), 16, 12)
    # 地面潮湿积水反光与生锈铁格栅地漏
    fill_ellipse_px(img, 136, 142, 34, 16, (48, 92, 118, 95))
    fill_ellipse_px(img, 108, 166, 18, 8, (54, 104, 132, 85))
    fill_rect(img, 128, 174, 16, 10, (34, 38, 44, 255))
    for gx in range(130, 144, 3):
        draw_line_px(img, gx, 175, gx, 182, (92, 74, 62, 255))

    # 中央重型钢制防爆隔墙 X=236..256
    fill_rect(img, 236, 30, 20, 182, (52, 60, 74, 255))
    fill_rect(img, 240, 30, 12, 182, (82, 94, 110, 255))
    draw_line_px(img, 246, 30, 246, 212, (32, 38, 48, 255))

    # 右侧：E3 纯白封闭观察室 Rect2(256, 80, 176, 128)
    draw_soft_white_wall(img, 256, 36, 178, 44, (242, 247, 252, 255), (194, 208, 224, 255))
    draw_tiled_floor(img, 256, 80, 178, 130, (234, 242, 249, 255), (224, 233, 243, 255), (194, 208, 224, 255), 16, 12)
    img.save(os.path.join(STAGE_DIR, "e3_water_tank.png"))


def generate_stage_exit_sunlight():
    img = Image.new("RGBA", (480, 270), (12, 16, 26, 255))
    # 右半部蔚蓝天空远景与白云
    for py in range(0, 104):
        t = py / 104.0
        sky_c = lerp_color((86, 172, 242, 255), (192, 234, 255, 255), t)
        for px in range(208, 480):
            put_px(img, px, py, sky_c)
    fill_ellipse_px(img, 310, 34, 38, 12, (250, 253, 255, 220))
    fill_ellipse_px(img, 336, 38, 26, 9, (250, 253, 255, 210))
    fill_ellipse_px(img, 418, 26, 32, 10, (250, 253, 255, 200))

    # 左侧幽暗地下甬道口 X=36..220
    fill_rect(img, 36, 24, 186, 194, (24, 32, 44, 255))
    draw_soft_white_wall(img, 48, 42, 172, 54, (132, 146, 164, 255), (84, 96, 114, 255))
    draw_tiled_floor(img, 48, 96, 172, 116, (96, 108, 124, 255), (84, 96, 112, 255), (62, 72, 86, 255), 16, 12)
    # 甬道拱门外缘截面 X=214..224
    fill_rect(img, 214, 24, 10, 190, (158, 172, 188, 255))

    # 右侧金黄阳光草坪与湿润泥土过渡 X=220..456, Y=92..220
    for py in range(92, 224):
        for px in range(220, 464):
            # 泥土边缘过渡
            if px < 234 + int(math.sin(py * 0.25) * 4):
                col = dither_pick((156, 124, 88, 255), (132, 102, 70, 255), 0.5, px, py)
            else:
                sun_t = max(0.0, min(1.0, 1.0 - math.hypot((px - 318) / 140.0, (py - 142) / 90.0)))
                grass_hi = (168, 222, 92, 255)
                grass_mid = (108, 184, 74, 255)
                col = dither_pick(grass_mid, grass_hi, sun_t * 0.85, px, py)
                if (px * 7 + py * 13) % 29 == 0:
                    col = (84, 156, 58, 255)
            put_px(img, px, py, col)

    # 草丛像素叶片与小野花点缀
    for gx, gy, fc in [(264, 126, (255, 244, 138, 255)), (296, 168, (255, 252, 240, 255)), (348, 138, (255, 236, 118, 255)), (382, 172, (255, 250, 240, 255)), (316, 148, (255, 242, 132, 255)), (362, 160, (255, 252, 244, 255))]:
        put_px(img, gx, gy, fc)
        put_px(img, gx - 1, gy + 1, (72, 148, 52, 255))
        put_px(img, gx + 1, gy + 1, (72, 148, 52, 255))

    # 倾泻而下的金黄丁达尔斜阳光束分界线 sunlight_edge(220, 148)
    for py in range(24, 220):
        edge_x = 220 - int((py - 96) * 0.16)
        for dx in range(-8, 36):
            alpha = clamp_byte(max(0, (1.0 - abs(dx - 10) / 26.0) * 68))
            put_px(img, edge_x + dx, py, (255, 236, 152, alpha))

    img.save(os.path.join(STAGE_DIR, "exit_sunlight.png"))


def generate_stage_sky_tree():
    img = Image.new("RGBA", (480, 270), (18, 22, 38, 255))
    # 顶部「天空之树」都市立体天幕与树状钢拱顶
    for py in range(0, 98):
        t = py / 98.0
        c = lerp_color((38, 52, 88, 255), (82, 112, 162, 255), t)
        for px in range(0, 480):
            put_px(img, px, py, c)
    # 巨型白色分岔树状穹顶肋梁
    for bx in (80, 240, 400):
        draw_line_px(img, bx, 0, bx - 36, 36, (186, 208, 232, 160))
        draw_line_px(img, bx, 0, bx + 36, 36, (186, 208, 232, 160))

    # 二楼商业街建筑立面与都市窗格灯火 Y=24..98
    fill_rect(img, 36, 28, 212, 70, (42, 52, 78, 255))
    stroke_rect(img, 36, 28, 212, 70, (66, 82, 114, 255))
    for wy in (38, 54, 70):
        for wx in (46, 62, 78, 94, 214, 230):
            lit_w = (248, 224, 158, 210) if ((wx + wy) % 3 == 0) else (76, 112, 156, 180)
            fill_rect(img, wx, wy, 8, 10, lit_w)
    fill_rect(img, 258, 32, 112, 66, (58, 48, 66, 255))
    stroke_rect(img, 258, 32, 112, 66, (88, 72, 98, 255))

    # 二楼裸眼3D大屏：靛青色双马尾虚拟少女像素剪影（严格还原人设集，双马尾垂出屏幕框，绝对零文字！）
    fill_rect(img, 118, 32, 84, 44, (18, 30, 58, 255))
    for sy in range(34, 75, 3):
        draw_line_px(img, 120, sy, 200, sy, (32, 58, 96, 140))
    stroke_rect(img, 118, 32, 84, 44, (112, 228, 248, 255))
    add_glow(img, 160, 54, 44, (88, 212, 246), 72)
    indigo_hi = (88, 226, 244, 255)
    indigo_mid = (42, 152, 192, 255)
    fill_ellipse_px(img, 160, 47, 6.2, 6.0, indigo_hi)
    # 少女纤细肩腰与百褶短裙剪影
    fill_rect(img, 156, 54, 9, 8, (226, 244, 255, 255))
    for ky in range(62, 73):
        kw = 5 + (ky - 62) // 2
        fill_rect(img, 160 - kw, ky, kw * 2 + 1, 1, (168, 222, 252, 255))
    # 左右两条飘逸靛青双马尾一直垂出 Y=76 下边框至 Y=85！
    for side in (-1, 1):
        for ty in range(43, 85):
            tx = int(round(160 + side * (7 + (ty - 43) * 0.25 + math.sin(ty * 0.24) * 1.6)))
            w_t = 4 if ty < 68 else (3 if ty < 79 else 2)
            fill_rect(img, tx - w_t // 2, ty, w_t, 2, indigo_hi if ty < 66 else indigo_mid)
    # 屏幕角落纯像素音符小气泡（无任何文字！）
    fill_rect(img, 183, 37, 13, 9, (255, 255, 255, 190))
    put_px(img, 187, 42, (236, 98, 168, 255))
    put_px(img, 191, 41, (236, 98, 168, 255))
    draw_line_px(img, 188, 39, 192, 38, (236, 98, 168, 255))

    # 中右咖啡书店橱窗 cafe_window(308, 120) —— 挂冒热气咖啡杯霓虹图标（零文字！）
    fill_rect(img, 268, 52, 88, 46, (88, 62, 48, 255))
    fill_rect(img, 274, 58, 76, 36, (248, 212, 148, 255))
    add_glow(img, 312, 82, 38, (255, 206, 128), 64)
    book_cols = [(214, 88, 92, 255), (86, 168, 214, 255), (112, 188, 118, 255), (228, 172, 78, 255)]
    for shelf_y in (66, 76):
        draw_line_px(img, 278, shelf_y + 6, 316, shelf_y + 6, (124, 84, 58, 255))
        for bx_i, bx in enumerate(range(280, 314, 3)):
            fill_rect(img, bx, shelf_y, 2, 6, book_cols[bx_i % 4])
    # 窗内靠右暖色咖啡桌与双人对坐剪影（呼应争吵情侣观察细节）
    fill_rect(img, 326, 84, 14, 3, (128, 84, 56, 255))
    fill_rect(img, 331, 87, 4, 7, (108, 70, 46, 255))
    fill_ellipse_px(img, 323, 78, 3.2, 3.2, (112, 78, 68, 220))
    fill_ellipse_px(img, 342, 78, 3.2, 3.2, (86, 94, 116, 220))
    # 门头霓虹咖啡杯图标
    fill_rect(img, 304, 36, 16, 13, (32, 24, 38, 255))
    stroke_rect(img, 304, 36, 16, 13, (255, 192, 96, 255))
    fill_rect(img, 308, 42, 7, 5, (255, 232, 176, 255))
    put_px(img, 315, 43, (255, 232, 176, 255))
    put_px(img, 310, 39, (126, 238, 255, 255))
    put_px(img, 313, 38, (126, 238, 255, 255))

    # 右侧 F4 儿童乐园与梦幻充气城堡 playground_rail(392, 148)
    fill_rect(img, 376, 48, 68, 50, (244, 162, 198, 255))
    fill_rect(img, 428, 48, 16, 50, (218, 136, 174, 255))
    for cx_b in (384, 398, 412, 426, 438):
        fill_rect(img, cx_b, 44, 6, 5, (250, 186, 214, 255))
    fill_rect(img, 382, 30, 16, 18, (118, 198, 248, 255))
    fill_rect(img, 422, 30, 16, 18, (118, 198, 248, 255))
    for py in range(18, 30):
        hw = (py - 18) * 0.78
        fill_rect(img, int(390 - hw), py, int(hw * 2) + 1, 1, (255, 218, 98, 255))
        fill_rect(img, int(430 - hw), py, int(hw * 2) + 1, 1, (255, 218, 98, 255))
    fill_ellipse_px(img, 410, 80, 10, 15, (72, 92, 142, 255))
    # 飘浮彩色气球束
    for bx_g, by_g, bcol in [(378, 28, (255, 118, 138, 255)), (383, 24, (116, 224, 248, 255)), (442, 26, (255, 222, 102, 255))]:
        fill_ellipse_px(img, bx_g, by_g, 3.2, 4.0, bcol)
        draw_line_px(img, bx_g, by_g + 4, bx_g, by_g + 14, (212, 224, 238, 180))

    # 商业街地面与十字路口斑马线 crosswalk(224, 156)
    draw_tiled_floor(img, 36, 98, 412, 118, (192, 198, 214, 255), (180, 188, 204, 255), (154, 164, 182, 255), 18, 14)
    # 车行道与白色斑马线
    fill_rect(img, 192, 98, 64, 118, (64, 72, 88, 255))
    for sy in range(106, 208, 12):
        fill_rect(img, 200, sy, 48, 6, (238, 244, 252, 255))
    # 街角信号灯柱（纯红绿圆灯，无数字）
    fill_rect(img, 258, 86, 4, 28, (54, 62, 76, 255))
    fill_rect(img, 256, 80, 8, 12, (34, 40, 52, 255))
    put_px(img, 260, 83, (238, 76, 88, 255))
    put_px(img, 260, 88, (76, 236, 156, 255))

    # 儿童乐园蓝白护栏
    for rx in range(374, 444, 8):
        fill_rect(img, rx, 102, 4, 14, (242, 248, 255, 255))
    fill_rect(img, 372, 104, 74, 3, (108, 192, 246, 255))

    # 地面霓虹柔和倒影光斑
    add_glow(img, 160, 118, 36, (96, 214, 250), 42)
    add_glow(img, 308, 118, 32, (255, 204, 132), 45)
    img.save(os.path.join(STAGE_DIR, "sky_tree.png"))


def generate_stage_props():
    # 1. 左右单人病床 prop_bed_left / prop_bed_right (36x44)
    for side in ("left", "right"):
        bed = Image.new("RGBA", (36, 44), (0, 0, 0, 0))
        fill_rect(bed, 3, 36, 30, 6, (16, 24, 38, 75))
        fill_rect(bed, 4, 4, 28, 6, (186, 202, 218, 255))
        fill_rect(bed, 4, 8, 28, 30, (238, 245, 252, 255))
        stroke_rect(bed, 4, 6, 28, 32, (158, 176, 196, 255))
        # 洁白枕头
        fill_rect(bed, 8, 9, 20, 7, (250, 253, 255, 255))
        stroke_rect(bed, 8, 9, 20, 7, (206, 220, 234, 255))
        # 被褥（右床带轻微褶皱痕迹）
        fill_rect(bed, 6, 18, 24, 18, (224, 236, 248, 255))
        draw_line_px(bed, 6, 18, 29, 18, (250, 254, 255, 255))
        if side == "right":
            draw_line_px(bed, 10, 23, 24, 26, (192, 208, 226, 255))
            draw_line_px(bed, 12, 29, 26, 27, (192, 208, 226, 255))
        bed.save(os.path.join(STAGE_DIR, f"prop_bed_{side}.png"))

    # 2. 人形立式透明清洁舱 prop_clean_pod (30x48)
    pod = Image.new("RGBA", (30, 48), (0, 0, 0, 0))
    fill_ellipse_px(pod, 15, 44, 12, 3, (16, 24, 38, 80))
    fill_rect(pod, 4, 6, 22, 38, (214, 226, 238, 255))
    fill_rect(pod, 6, 10, 18, 30, (164, 218, 238, 165))
    draw_line_px(pod, 9, 12, 9, 36, (236, 252, 255, 210))
    fill_rect(pod, 4, 4, 22, 4, (176, 192, 210, 255))
    fill_rect(pod, 4, 40, 22, 5, (162, 178, 198, 255))
    pod.save(os.path.join(STAGE_DIR, "prop_clean_pod.png"))

    # 3. 微蓝光晕生命监测立柱 prop_monitor_pillar (18x36)
    mon = Image.new("RGBA", (18, 36), (0, 0, 0, 0))
    fill_ellipse_px(mon, 9, 33, 7, 2, (16, 24, 38, 80))
    fill_rect(mon, 4, 4, 10, 29, (218, 228, 240, 255))
    stroke_rect(mon, 4, 4, 10, 29, (152, 170, 190, 255))
    fill_rect(mon, 6, 7, 6, 8, (22, 44, 68, 255))
    draw_line_px(mon, 6, 11, 8, 9, (84, 232, 255, 255))
    draw_line_px(mon, 8, 9, 10, 13, (84, 232, 255, 255))
    put_px(mon, 11, 11, (84, 232, 255, 255))
    put_px(mon, 9, 18, (72, 214, 255, 255))
    mon.save(os.path.join(STAGE_DIR, "prop_monitor_pillar.png"))

    # 4. 手术拘束转运床 prop_op_bed (48x34)
    opb = Image.new("RGBA", (48, 34), (0, 0, 0, 0))
    fill_rect(opb, 6, 26, 36, 5, (14, 22, 34, 90))
    fill_rect(opb, 4, 10, 40, 14, (226, 236, 246, 255))
    stroke_rect(opb, 4, 10, 40, 14, (132, 152, 172, 255))
    # 金属拘束带
    for sx in (14, 26, 36):
        fill_rect(opb, sx, 10, 2, 14, (86, 102, 120, 255))
    fill_rect(opb, 6, 12, 7, 10, (246, 250, 255, 255))
    opb.save(os.path.join(STAGE_DIR, "prop_op_bed.png"))

    # 5. 手术监测仪器台 prop_op_console (40x34)
    opc = Image.new("RGBA", (40, 34), (0, 0, 0, 0))
    fill_rect(opc, 4, 14, 32, 18, (196, 210, 224, 255))
    stroke_rect(opc, 4, 14, 32, 18, (132, 148, 168, 255))
    fill_rect(opc, 6, 4, 13, 10, (20, 36, 54, 255))
    fill_rect(opc, 21, 4, 13, 10, (20, 36, 54, 255))
    draw_line_px(opc, 7, 9, 12, 6, (76, 242, 214, 255))
    draw_line_px(opc, 12, 6, 17, 11, (76, 242, 214, 255))
    draw_line_px(opc, 22, 10, 32, 7, (96, 208, 255, 255))
    opc.save(os.path.join(STAGE_DIR, "prop_op_console.png"))

    # 6. 中厅测试桌台（含真空管白羽毛与感应头盔）prop_test_desk (44x32)
    td = Image.new("RGBA", (44, 32), (0, 0, 0, 0))
    fill_rect(td, 4, 26, 36, 4, (16, 24, 38, 75))
    fill_rect(td, 4, 12, 36, 16, (236, 243, 250, 255))
    stroke_rect(td, 4, 12, 36, 16, (162, 180, 198, 255))
    # 透明真空玻璃管与底部洁白羽毛
    fill_rect(td, 10, 2, 5, 12, (168, 232, 248, 165))
    stroke_rect(td, 10, 2, 5, 12, (112, 176, 204, 235))
    put_px(td, 12, 11, (255, 255, 255, 255))
    put_px(td, 13, 10, (255, 255, 255, 255))
    # 桌面感应头盔
    fill_ellipse_px(td, 28, 10, 4.5, 3.0, (178, 194, 212, 255))
    put_px(td, 28, 10, (72, 234, 224, 255))
    td.save(os.path.join(STAGE_DIR, "prop_test_desk.png"))

    # 7. 巨型培养容器「玛茵之脑」prop_brain_vat (44x62)
    vat = Image.new("RGBA", (44, 62), (0, 0, 0, 0))
    fill_ellipse_px(vat, 22, 56, 18, 5, (14, 24, 38, 110))
    # 底部与顶部重金属环座
    fill_rect(vat, 6, 48, 32, 10, (118, 136, 156, 255))
    fill_rect(vat, 8, 6, 28, 6, (132, 150, 172, 255))
    # 幽青色发光营养液圆柱
    fill_rect(vat, 9, 12, 26, 36, (42, 176, 192, 188))
    stroke_rect(vat, 9, 12, 26, 36, (164, 242, 252, 235))
    # 悬浮生物脑组织与银色神经导管束
    fill_ellipse_px(vat, 22, 28, 9.5, 7.5, (232, 186, 202, 245))
    fill_ellipse_px(vat, 19, 26, 5.0, 4.5, (246, 208, 220, 255))
    draw_line_px(vat, 22, 21, 22, 35, (182, 128, 150, 235))
    draw_line_px(vat, 16, 28, 28, 28, (196, 142, 164, 210))
    for nx in (19, 22, 25):
        draw_line_px(vat, nx, 35, nx, 47, (188, 236, 246, 215))
    draw_line_px(vat, 12, 14, 12, 45, (232, 254, 255, 220))
    vat.save(os.path.join(STAGE_DIR, "prop_brain_vat.png"))

    # 8. E3 透明注水受刑水箱 prop_water_tank (42x52)
    wt = Image.new("RGBA", (42, 52), (0, 0, 0, 0))
    fill_rect(wt, 4, 44, 34, 6, (44, 54, 68, 255))
    fill_rect(wt, 6, 8, 30, 36, (56, 138, 176, 155))
    fill_rect(wt, 6, 16, 30, 28, (36, 108, 152, 195))
    draw_line_px(wt, 7, 16, 35, 16, (186, 242, 255, 235))
    stroke_rect(wt, 5, 7, 32, 38, (96, 114, 134, 255))
    draw_line_px(wt, 9, 10, 9, 41, (224, 248, 255, 195))
    wt.save(os.path.join(STAGE_DIR, "prop_water_tank.png"))

    # 9. E3 曲线分析台 prop_chart_desk (34x28)
    cd = Image.new("RGBA", (34, 28), (0, 0, 0, 0))
    fill_rect(cd, 3, 12, 28, 14, (86, 98, 114, 255))
    fill_rect(cd, 6, 3, 22, 10, (16, 28, 42, 255))
    draw_line_px(cd, 8, 10, 16, 5, (86, 236, 212, 255))
    draw_line_px(cd, 16, 5, 25, 9, (242, 112, 136, 255))
    cd.save(os.path.join(STAGE_DIR, "prop_chart_desk.png"))

    # 10. 无声八音盒 prop_music_box (16x16)
    mb = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    fill_ellipse_px(mb, 8, 13, 5, 2, (16, 24, 38, 80))
    fill_rect(mb, 4, 8, 8, 5, (148, 92, 58, 255))
    fill_rect(mb, 4, 5, 8, 3, (176, 116, 74, 255))
    fill_rect(mb, 6, 7, 4, 2, (244, 206, 98, 255))
    mb.save(os.path.join(STAGE_DIR, "prop_music_box.png"))

    # 11. 加长豪华跑车 prop_limo (68x30)
    limo = Image.new("RGBA", (68, 30), (0, 0, 0, 0))
    fill_ellipse_px(limo, 34, 26, 30, 4, (10, 14, 24, 120))
    fill_rect(limo, 4, 13, 60, 11, (26, 32, 46, 255))
    fill_rect(limo, 14, 7, 36, 7, (36, 46, 66, 255))
    fill_rect(limo, 17, 8, 30, 5, (112, 178, 224, 215))
    draw_line_px(limo, 6, 14, 62, 14, (168, 196, 228, 200))
    fill_ellipse_px(limo, 15, 24, 4.5, 4.5, (18, 20, 26, 255))
    fill_ellipse_px(limo, 53, 24, 4.5, 4.5, (18, 20, 26, 255))
    fill_rect(limo, 60, 15, 4, 3, (255, 236, 168, 255))
    limo.save(os.path.join(STAGE_DIR, "prop_limo.png"))

    # 12. 掉落的蘑菇状屏蔽脑机 prop_dropped_helmet (16x12)
    dh = Image.new("RGBA", (16, 12), (0, 0, 0, 0))
    fill_ellipse_px(dh, 8, 9, 6, 2, (12, 18, 28, 85))
    fill_ellipse_px(dh, 8, 6, 5.5, 3.8, (148, 164, 182, 255))
    fill_ellipse_px(dh, 7, 5, 3.0, 1.8, (218, 230, 242, 255))
    put_px(dh, 6, 8, (64, 224, 214, 255))
    dh.save(os.path.join(STAGE_DIR, "prop_dropped_helmet.png"))


def generate_ui_assets():
    # 1. 临床冷白对话框九宫格 dialogue_box_9slice.png (48x48)
    dbox = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    fill_rect(dbox, 2, 2, 44, 44, (14, 20, 30, 236))
    stroke_rect(dbox, 1, 1, 46, 46, (186, 206, 224, 245))
    stroke_rect(dbox, 3, 3, 42, 42, (68, 92, 118, 210))
    for cx, cy in [(4, 4), (43, 4), (4, 43), (43, 43)]:
        fill_rect(dbox, cx - 1, cy - 1, 2, 2, (92, 224, 218, 255))
    dbox.save(os.path.join(UI_DIR, "dialogue_box_9slice.png"))

    # 2. 心灵通话幽蓝星辉九宫格 telepathy_box_9slice.png (48x48)
    tbox = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    fill_rect(tbox, 2, 2, 44, 44, (12, 26, 48, 232))
    stroke_rect(tbox, 1, 1, 46, 46, (108, 222, 252, 245))
    stroke_rect(tbox, 3, 3, 42, 42, (52, 128, 178, 215))
    for cx, cy in [(5, 5), (42, 5), (5, 42), (42, 42)]:
        put_px(tbox, cx, cy, (224, 252, 255, 255))
    tbox.save(os.path.join(UI_DIR, "telepathy_box_9slice.png"))

    # 3. 立绘外框 portrait_frame.png (136x136)
    pf = Image.new("RGBA", (136, 136), (0, 0, 0, 0))
    fill_rect(pf, 0, 0, 136, 136, (12, 18, 28, 245))
    stroke_rect(pf, 1, 1, 134, 134, (164, 188, 212, 245))
    stroke_rect(pf, 3, 3, 130, 130, (64, 84, 108, 220))
    pf.save(os.path.join(UI_DIR, "portrait_frame.png"))

    # 4. 头顶纯像素图形气泡表 emotes_sheet.png (96x16, 6格 16x16，严禁任何文字字符！)
    em = Image.new("RGBA", (96, 16), (0, 0, 0, 0))
    for i in range(6):
        ox = i * 16
        fill_ellipse_px(em, ox + 8, 7, 6.8, 6.2, (248, 252, 255, 242))
        fill_ellipse_px(em, ox + 8, 7, 5.8, 5.2, (24, 34, 48, 235))
        put_px(em, ox + 8, 14, (248, 252, 255, 242))
    # 0: exclaim 亮金放射菱星束
    draw_line_px(em, 8, 3, 8, 8, (255, 224, 96, 255))
    draw_line_px(em, 6, 5, 10, 5, (255, 242, 168, 255))
    put_px(em, 8, 10, (255, 224, 96, 255))
    # 1: question 冰蓝螺旋波纹圈
    fill_ellipse_px(em, 16 + 8, 6, 2.8, 2.4, (96, 224, 255, 255))
    fill_ellipse_px(em, 16 + 8, 6, 1.4, 1.2, (24, 34, 48, 255))
    put_px(em, 16 + 8, 10, (168, 242, 255, 255))
    # 2: dots 三颗呼吸光珠
    for dx in (5, 8, 11):
        put_px(em, 32 + dx, 7, (196, 236, 255, 255))
    # 3: heart_wave 像素小心形与波纹
    for hx, hy in [(6, 6), (9, 6), (5, 7), (6, 7), (7, 7), (8, 7), (9, 7), (10, 7), (6, 8), (7, 8), (8, 8), (9, 8), (7, 9), (8, 9)]:
        put_px(em, 48 + hx, hy, (252, 112, 146, 255))
    # 4: pain_spark 绯红锯齿神经电火花
    draw_line_px(em, 64 + 5, 4, 64 + 11, 10, (242, 68, 86, 255))
    draw_line_px(em, 64 + 11, 4, 64 + 5, 10, (112, 238, 255, 255))
    # 5: music_note 翠青双八分音符
    fill_rect(em, 80 + 5, 8, 2, 2, (98, 244, 212, 255))
    fill_rect(em, 80 + 9, 7, 2, 2, (98, 244, 212, 255))
    draw_line_px(em, 80 + 6, 4, 80 + 6, 8, (98, 244, 212, 255))
    draw_line_px(em, 80 + 10, 3, 80 + 10, 7, (98, 244, 212, 255))
    draw_line_px(em, 80 + 6, 4, 80 + 10, 3, (98, 244, 212, 255))
    em.save(os.path.join(UI_DIR, "emotes_sheet.png"))

    # 5. 交互信标表 markers_sheet.png (48x16, 3格 16x16)
    mk = Image.new("RGBA", (48, 16), (0, 0, 0, 0))
    # 0: advance 青白双层菱形
    for r, col in [(5, (92, 232, 246, 220)), (3, (242, 254, 255, 255))]:
        for dy in range(-r, r + 1):
            w = r - abs(dy)
            draw_line_px(mk, 8 - w, 8 + dy, 8 + w, 8 + dy, col)
    # 1: hotspot 琥珀金四角星芒
    draw_line_px(mk, 16 + 8, 2, 16 + 8, 14, (255, 214, 102, 255))
    draw_line_px(mk, 16 + 2, 8, 16 + 14, 8, (255, 214, 102, 255))
    fill_ellipse_px(mk, 16 + 8, 8, 2.2, 2.2, (255, 248, 206, 255))
    # 2: walk_target 地面青色呼吸椭圆环
    fill_ellipse_px(mk, 32 + 8, 10, 6.5, 3.2, (84, 232, 224, 215))
    fill_ellipse_px(mk, 32 + 8, 10, 4.5, 1.8, (0, 0, 0, 0))
    for py in range(8, 13):
        for px in range(36, 45):
            if ((px - 40) / 4.2) ** 2 + ((py - 10) / 1.6) ** 2 <= 1.0:
                mk.putpixel((px, py), (0, 0, 0, 0))
    mk.save(os.path.join(UI_DIR, "markers_sheet.png"))

    # 6. 记忆碎片插画银树徽章底框 memory_badge_frame.png (64x64)
    mb_img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    fill_rect(mb_img, 4, 4, 56, 56, (18, 26, 40, 245))
    stroke_rect(mb_img, 3, 3, 58, 58, (176, 198, 218, 255))
    stroke_rect(mb_img, 6, 6, 52, 52, (76, 118, 148, 220))
    draw_tree_emblem_mini(mb_img, 32, 18, 2)
    # 中央菱形记忆晶体符号
    for dy in range(-10, 11):
        w = int((10 - abs(dy)) * 0.7)
        draw_line_px(mb_img, 32 - w, 39 + dy, 32 + w, 39 + dy, (108, 226, 242, 215))
    for dy in range(-5, 6):
        w = int((5 - abs(dy)) * 0.7)
        draw_line_px(mb_img, 32 - w, 39 + dy, 32 + w, 39 + dy, (232, 254, 255, 255))
    mb_img.save(os.path.join(UI_DIR, "memory_badge_frame.png"))


def main():
    ensure_dirs()
    for cid, spec in HUMAN_SPECS.items():
        generate_human_sheet(cid, spec)
    generate_child_sheet()
    generate_rabbit_sheet()
    generate_all_portraits()
    generate_stage_ward_dual()
    generate_stage_corridor_ring()
    generate_stage_surgery_room()
    generate_stage_atrium_center()
    generate_stage_e3_water_tank()
    generate_stage_exit_sunlight()
    generate_stage_sky_tree()
    generate_stage_props()
    generate_ui_assets()
    print("PIXEL_ASSETS_GENERATED_OK")


if __name__ == "__main__":
    main()
