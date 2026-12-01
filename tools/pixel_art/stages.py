"""
Stage art for Chaos Ballistics (one distinct arcade-style stage per arena).

Outputs per arena (1 px = 2.5 world units, covering world x -500..2100, y -100..1000):
  <id>_bg.png      1040x440 layered backdrop (sky, far, mid layers baked)
  <id>_fx.png      optional overlay that the game animates (neon, lights, glow)
  <id>_fill.png    128x440 terrain body texture (absolute y rows)
  <id>_crust.png   128x8 terrain surface strip
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from pixkit import Fig, ramp, hexc, mix, save, preview, blit, poly_mask

W, H = 1040, 440
X0, Y0 = -500.0, -100.0   # world coords of pixel (0, 0)
FONT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "fonts", "PressStart2P-Regular.ttf")


def wy(world_y):
    return int((world_y - Y0) / 2.5)


def wx(world_x):
    return int((world_x - X0) / 2.5)


BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


class Canvas:
    def __init__(self, w=W, h=H):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), dtype=np.uint8)
        ys, xs = np.mgrid[0:h, 0:w]
        self.X, self.Y = xs, ys

    def fill(self, c):
        self.a[:] = c

    def rect(self, x, y, w, h, c):
        x0, y0, x1, y1 = max(0, int(x)), max(0, int(y)), min(self.w, int(x + w)), min(self.h, int(y + h))
        if x1 > x0 and y1 > y0:
            self.a[y0:y1, x0:x1] = c

    def px(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x] = c

    def mask(self, m, c):
        self.a[m] = c

    def gradient(self, y0, y1, cols, dither=True):
        """Vertical banded gradient through a list of colours with ordered-dither seams."""
        n = len(cols) - 1
        for y in range(max(0, y0), min(self.h, y1)):
            t = (y - y0) / max(1, (y1 - y0)) * n
            i = min(n - 1, int(t))
            f = t - i
            row_a, row_b = cols[i], cols[i + 1]
            th = BAYER[y % 4, np.arange(self.w) % 4]
            use_b = (th < f) if dither else (np.full(self.w, f > 0.5))
            self.a[y, :] = np.where(use_b[:, None], np.array(row_b, dtype=np.uint8), np.array(row_a, dtype=np.uint8))

    def ridge(self, base, amp, col, seed, freq=0.01, rough=0.35, top_col=None, y_max=None):
        rng = np.random.default_rng(seed)
        ph = rng.uniform(0, math.tau, 4)
        xs = np.arange(self.w)
        h = (np.sin(xs * freq + ph[0]) * amp + np.sin(xs * freq * 2.3 + ph[1]) * amp * 0.5 * rough * 2
             + np.sin(xs * freq * 5.1 + ph[2]) * amp * 0.25 * rough * 2 + np.sin(xs * freq * 11 + ph[3]) * amp * 0.08)
        tops = (base - np.abs(h) if amp > 0 else np.full(self.w, base)).astype(int)
        for x in range(self.w):
            y0 = max(0, tops[x])
            self.a[y0:(y_max or self.h), x] = col
            if top_col is not None and 0 <= tops[x] < self.h:
                self.a[tops[x], x] = top_col
        return tops

    def stars(self, n, area, seed, cols):
        rng = np.random.default_rng(seed)
        for i in range(n):
            x = rng.integers(area[0], area[2])
            y = rng.integers(area[1], area[3])
            c = cols[rng.integers(0, len(cols))]
            self.px(x, y, c)
            if rng.random() < 0.08:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    self.px(x + dx, y + dy, mix(c, (0, 0, 0), 0.5))

    def disc(self, cx, cy, r, c, ring=None):
        m = (self.X - cx) ** 2 + (self.Y - cy) ** 2 <= r * r
        self.a[m] = c
        if ring:
            rm = ((self.X - cx) ** 2 + (self.Y - cy) ** 2 <= (r + 1.5) ** 2) & ~m
            self.a[rm] = ring

    def poly(self, pts, c):
        self.a[poly_mask(self.X + 0.5, self.Y + 0.5, pts)] = c

    def fig(self, fig_img, x, y):
        blit(self.a, fig_img, int(x), int(y))

    def text(self, s, x, y, size, c, outline=None):
        img = Image.new("L", (self.w, self.h), 0)
        d = ImageDraw.Draw(img)
        d.fontmode = "1"
        font = ImageFont.truetype(FONT, size)
        d.text((x, y), s, font=font, fill=255)
        m = np.array(img) > 127
        if outline is not None:
            o = np.zeros_like(m)
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    o |= np.roll(np.roll(m, dy, 0), dx, 1)
            self.a[o & ~m] = outline
        self.a[m] = c
        return m


def shaded_box(w, h, col, shade2=True, extra=None):
    """A Fig-shaded rectangular block (buildings, statues, crates)."""
    f = Fig(w + 2, h + 2, 1, 1)
    f.rect(0, 0, w, h, ramp(col), shade2=shade2)
    if extra:
        extra(f)
    return f.render()


def windows(c, x, y, w, h, cols, rows, win_w, win_h, lit_cols, seed, lit_p=0.55, frame=None):
    rng = np.random.default_rng(seed)
    gx = (w - cols * win_w) / (cols + 1)
    gy = (h - rows * win_h) / (rows + 1)
    for r in range(rows):
        for k in range(cols):
            xx = int(x + gx + k * (win_w + gx))
            yy = int(y + gy + r * (win_h + gy))
            lit = rng.random() < lit_p
            colr = lit_cols[rng.integers(0, len(lit_cols))] if lit else mix(lit_cols[0], (0, 0, 0), 0.75)
            if frame:
                c.rect(xx - 1, yy - 1, win_w + 2, win_h + 2, frame)
            c.rect(xx, yy, win_w, win_h, colr)
            if lit:
                c.rect(xx, yy, win_w, 1, mix(colr, (255, 255, 255), 0.4))


# ----------------------------------------------------------------------------- stages

def school():
    c = Canvas()
    c.gradient(0, 300, [hexc("2c6fd1"), hexc("3f8ae0"), hexc("67a9ec"), hexc("9bc9f2"), hexc("cfe6f7")])
    # sun + clouds
    c.disc(880, 60, 16, hexc("fff4c2"), ring=hexc("ffe28a"))
    for cx, cy, s in ((180, 70, 1.0), (420, 40, 0.8), (700, 95, 1.2), (960, 120, 0.7)):
        for dx, dy, r in ((-14, 4, 9), (0, -3, 12), (15, 3, 10), (6, 6, 8)):
            c.disc(cx + dx * s, cy + dy * s, r * s, hexc("f4f8ff"))
        c.rect(cx - 20 * s, cy + 8 * s, 40 * s, 3, hexc("c9d9ee"))
    # distant city + trees
    c.ridge(250, 0, hexc("8fb0d0"), 1)
    rng = np.random.default_rng(3)
    x = 0
    while x < W:
        bw = int(rng.integers(18, 40))
        bh = int(rng.integers(20, 70))
        c.rect(x, 250 - bh, bw, bh, hexc("9ab7d4"))
        x += bw + int(rng.integers(0, 6))
    c.ridge(262, 6, hexc("4f8c43"), 4, freq=0.08, rough=0.9, top_col=hexc("6faa52"))
    # school building
    bx, by, bw_, bh_ = wx(560) - 40, 150, 300, 132
    c.poly([(bx - 8, by), (bx + bw_ // 2, by - 46), (bx + bw_ + 8, by)], hexc("5a2a22"))
    for i in range(0, 46, 4):
        c.rect(bx + bw_ // 2 - i * 3.3, by - 46 + i, i * 6.6, 1, hexc("6e352b"))
    c.rect(bx, by, bw_, bh_, hexc("a8483a"))
    for yy in range(by, by + bh_, 4):
        off = 4 if (yy // 4) % 2 else 0
        c.rect(bx, yy, bw_, 1, hexc("8e3a2f"))
        for xx in range(bx + off, bx + bw_, 8):
            c.px(xx, yy + 1, hexc("8e3a2f"))
            c.px(xx, yy + 2, hexc("8e3a2f"))
    c.rect(bx, by + bh_ - 6, bw_, 6, hexc("6b6e78"))
    # windows showing classrooms (blackboards, desks inside)
    for r in range(2):
        for k in range(6):
            xx = bx + 14 + k * 48
            yy = by + 14 + r * 52
            c.rect(xx - 2, yy - 2, 34, 34, hexc("e8e2d0"))
            c.rect(xx, yy, 30, 30, hexc("cfe7f2"))
            c.rect(xx + 4, yy + 6, 22, 10, hexc("2e5236"))
            c.rect(xx + 6, yy + 9, 8, 1, hexc("d8e6d8"))
            c.rect(xx + 4, yy + 22, 22, 3, hexc("8b5a32"))
            c.rect(xx + 14, yy, 2, 30, hexc("e8e2d0"))
            c.rect(xx, yy + 14, 30, 2, hexc("e8e2d0"))
            c.rect(xx + 1, yy + 1, 5, 1, hexc("ffffff"))
    # clock + sign
    c.disc(bx + bw_ // 2, by - 18, 9, hexc("f6f0dc"), ring=hexc("3a2a20"))
    c.rect(bx + bw_ // 2, by - 24, 1, 6, hexc("201818"))
    c.rect(bx + bw_ // 2, by - 18, 5, 1, hexc("201818"))
    c.rect(bx + bw_ // 2 - 40, by + bh_ - 30, 80, 18, hexc("2b2f3a"))
    c.text("CLASS 1-A", bx + bw_ // 2 - 36, by + bh_ - 25, 8, hexc("ffd34d"))
    # fence, swing set and lockers outside
    for xx in range(0, W, 6):
        c.rect(xx, 258, 1, 22, hexc("4b5563"))
    c.rect(0, 260, W, 1, hexc("6b7280"))
    c.rect(0, 270, W, 1, hexc("6b7280"))
    sx = 120
    c.rect(sx, 222, 60, 3, hexc("c43c3c"))
    c.poly([(sx, 222), (sx - 10, 282), (sx - 6, 282), (sx + 3, 224)], hexc("c43c3c"))
    c.poly([(sx + 60, 222), (sx + 70, 282), (sx + 66, 282), (sx + 57, 224)], hexc("c43c3c"))
    for k in (18, 40):
        c.rect(sx + k, 225, 1, 34, hexc("9ca3af"))
        c.rect(sx + k - 4, 258, 9, 2, hexc("3b82f6"))
    for k in range(6):
        lx = 860 + k * 14
        c.rect(lx, 220, 13, 60, hexc("4f7cac"))
        c.rect(lx, 220, 1, 60, hexc("2f4f73"))
        for v in range(3):
            c.rect(lx + 3, 226 + v * 3, 7, 1, hexc("2f4f73"))
        c.px(lx + 10, 250, hexc("ffd34d"))
    return c.a, None


def desert():
    c = Canvas()
    c.gradient(0, 300, [hexc("2b1846"), hexc("6a2c55"), hexc("c4504b"), hexc("f08a4b"), hexc("fbc77a"), hexc("ffe3a8")])
    c.disc(760, 150, 46, hexc("fff0b8"), ring=hexc("ffd27a"))
    for i in range(6):
        c.rect(700, 150 + i * 6, 120, 1, hexc("f8b46a"))
    # distant mountains (haze layers)
    c.ridge(210, 40, hexc("8a4a7a"), 11, freq=0.006, rough=0.6, top_col=hexc("a5608e"))
    c.ridge(238, 22, hexc("b5606a"), 12, freq=0.01, rough=0.5, top_col=hexc("cf7a74"))
    # ancient ruins: colonnade, broken arch, half-buried colossal head
    base = 262
    for k in range(9):
        x = 140 + k * 26
        hgt = [62, 70, 48, 70, 30, 70, 56, 70, 40][k]
        col_img = shaded_box(10, hgt, hexc("d9b27a"))
        c.fig(col_img, x, base - hgt)
        c.rect(x - 2, base - hgt - 4, 15, 4, hexc("c39a62"))
    c.rect(130, base - 74, 220, 6, hexc("c39a62"))
    c.rect(130, base - 74, 120, 6, hexc("caa36c"))
    # colossal head
    f = Fig(80, 70, 40, 60)
    f.form_default = True
    sand = ramp(hexc("d4a865"))
    f.ellipse((0, -28), 26, 30, sand, shade2=True)
    f.poly([(14, -30), (34, -20), (22, -14)], sand)
    f.rect(-30, -10, 60, 14, ramp(hexc("e4bf7a")), shade2=True)
    f.px(10, -34, (60, 30, 20, 255))
    f.px(11, -34, (60, 30, 20, 255))
    f.line((4, -40), (16, -38), (90, 50, 30, 255))
    f.line((10, -18), (20, -19), (110, 60, 40, 255))
    c.fig(f.render(), 690, base - 58)
    # obelisk + arch
    c.fig(shaded_box(14, 90, hexc("caa36c")), 940, base - 90)
    c.poly([(940, base - 90), (948, base - 102), (956, base - 90)], hexc("e8c487"))
    # foreground dunes
    c.ridge(282, 14, hexc("e3a95c"), 13, freq=0.012, rough=0.4, top_col=hexc("f7cd86"))
    return c.a, None


def volcano():
    c = Canvas()
    c.gradient(0, 300, [hexc("0d0408"), hexc("2a0a0e"), hexc("561419"), hexc("8e2a1b"), hexc("d4521f"), hexc("ff8a2a")])
    rng = np.random.default_rng(5)
    for i in range(16):
        cx, cy, r = rng.integers(0, W), rng.integers(10, 140), rng.integers(10, 30)
        c.disc(cx, cy, r, hexc("2a0d10") if i % 2 else hexc("3a1214"))
    # erupting volcano silhouettes with lava rivers
    for vx, top, half in ((wx(250), 70, 240), (wx(1350), 110, 210)):
        c.poly([(vx - half, 300), (vx - 22, top), (vx + 22, top), (vx + half, 300)], hexc("1c0a0c"))
        c.poly([(vx - half * 0.7, 300), (vx - 18, top + 10), (vx, top + 6), (vx - half * 0.2, 300)], hexc("2b1013"))
        for k in range(3):
            x = vx - 10 + k * 9
            pts = []
            y = top + 4
            while y < 300:
                pts.append((x, y))
                x += rng.integers(-2, 3)
                y += 3
            for (px_, py_) in pts:
                c.rect(px_, py_, 2, 3, hexc("ff6a1a"))
                c.px(px_, py_, hexc("ffd34d"))
        c.disc(vx, top - 10, 18, hexc("ff8a2a"))
        c.disc(vx, top - 10, 10, hexc("ffd34d"))
    c.ridge(250, 28, hexc("120708"), 21, freq=0.01, rough=0.9)
    # cliffs with molten cracks
    tops = c.ridge(275, 20, hexc("2a1210"), 22, freq=0.02, rough=0.8, top_col=hexc("4a2418"))
    for i in range(40):
        x = int(rng.integers(0, W))
        y = int(tops[x] + rng.integers(4, 20))
        for k in range(int(rng.integers(3, 9))):
            c.px(x, y, hexc("ff5a1a"))
            x += int(rng.integers(-1, 2))
            y += 1
    fx = Canvas()
    for vx, top in ((wx(250), 70), (wx(1350), 110)):
        fx.disc(vx, top - 10, 30, (255, 140, 40, 70))
    return c.a, fx.a


def prison():
    c = Canvas()
    c.fill(hexc("2a2f38"))
    # concrete block wall
    for y in range(40, 300, 12):
        off = 12 if (y // 12) % 2 else 0
        c.rect(0, y, W, 12, hexc("5b6370"))
        c.rect(0, y, W, 1, hexc("4a515c"))
        for x in range(off, W, 24):
            c.rect(x, y, 1, 12, hexc("4a515c"))
            c.px(x + 3, y + 3, hexc("6b7482"))
    # upper catwalk + railing
    c.rect(0, 100, W, 6, hexc("3f4651"))
    c.rect(0, 100, W, 1, hexc("8a94a3"))
    for x in range(0, W, 10):
        c.rect(x, 84, 1, 16, hexc("7b8594"))
    c.rect(0, 84, W, 1, hexc("9aa4b3"))
    # cells with bars, upper and lower tier
    for tier, ty in ((0, 40), (1, 150)):
        for k in range(12):
            x = 20 + k * 86
            c.rect(x - 3, ty - 3, 66, 54 + 6, hexc("343a44"))
            c.rect(x, ty, 60, 54, hexc("161a20"))
            c.rect(x + 6, ty + 36, 26, 8, hexc("6b4f3a"))
            c.rect(x + 6, ty + 34, 26, 2, hexc("c8c8c0"))
            for b in range(0, 60, 6):
                c.rect(x + b, ty, 2, 54, hexc("8d97a6"))
                c.rect(x + b, ty, 1, 54, hexc("c2cad6"))
            c.rect(x, ty + 18, 60, 2, hexc("8d97a6"))
            c.text("C-%d%02d" % (tier + 1, k + 1), x + 12, ty - 12, 8, hexc("e8b923"))
    # pipes and hazard stripes
    c.rect(0, 30, W, 4, hexc("6d7480"))
    c.rect(0, 30, W, 1, hexc("a4acb8"))
    for x in range(0, W, 16):
        c.poly([(x, 280), (x + 8, 280), (x + 16, 292), (x + 8, 292)], hexc("e8b923"))
    c.rect(0, 292, W, 8, hexc("23272e"))
    # ceiling lights (fixtures; glow lives in the fx layer so it can flicker)
    fx = Canvas()
    for k in range(9):
        x = 40 + k * 118
        c.rect(x, 4, 30, 4, hexc("cfd8e3"))
        c.rect(x - 2, 2, 34, 2, hexc("4a515c"))
        fx.poly([(x, 8), (x + 30, 8), (x + 70, 290), (x - 40, 290)], (220, 240, 255, 26))
        fx.rect(x, 4, 30, 4, (255, 255, 255, 255))
    return c.a, fx.a


def underwater():
    c = Canvas()
    c.gradient(0, 320, [hexc("0a5f9e"), hexc("0b4a86"), hexc("0a3870"), hexc("082a59"), hexc("061d42")])
    rng = np.random.default_rng(8)
    for k in range(9):
        x = int(rng.integers(0, W))
        c.poly([(x, 0), (x + 30, 0), (x + 120, 300), (x + 70, 300)], (120, 200, 255, 255))
    # soften the god rays: blend over the gradient
    base = Canvas()
    base.gradient(0, 320, [hexc("0a5f9e"), hexc("0b4a86"), hexc("0a3870"), hexc("082a59"), hexc("061d42")])
    ray = (c.a[..., 2] == 255) & (c.a[..., 0] == 120)
    c.a[ray] = ((base.a[ray].astype(int) * 3 + np.array([120, 200, 255, 255])) // 4).astype(np.uint8)
    c.ridge(250, 30, hexc("06244a"), 31, freq=0.008, rough=0.6, top_col=hexc("0a3566"))
    # ruins in the deep
    for k in range(5):
        x = 80 + k * 200
        hgt = int(rng.integers(40, 90))
        c.rect(x, 250 - hgt, 16, hgt, hexc("0d3c6b"))
        c.rect(x - 4, 250 - hgt, 24, 4, hexc("11497f"))
    # coral reef and kelp
    tops = c.ridge(275, 14, hexc("123a5a"), 32, freq=0.03, rough=0.9, top_col=hexc("1d5578"))
    for i in range(46):
        x = int(rng.integers(0, W))
        y = int(tops[x])
        colr = [hexc("ff7a8a"), hexc("ffb35c"), hexc("c86bff"), hexc("ff5f7e")][i % 4]
        for b in range(int(rng.integers(2, 5))):
            bx, by = x, y
            for s in range(int(rng.integers(5, 14))):
                c.px(bx, by, colr)
                c.px(bx + 1, by, mix(colr, (0, 0, 0), 0.3))
                by -= 1
                bx += int(rng.integers(-1, 2))
    for i in range(24):
        x = int(rng.integers(0, W))
        y = int(tops[x])
        for s in range(int(rng.integers(20, 60))):
            xx = x + int(2 * math.sin(s * 0.3 + i))
            c.px(xx, y - s, hexc("2e8b57"))
            c.px(xx + 1, y - s, hexc("1f6b42"))
    return c.a, None


def atlantis():
    c = Canvas()
    c.gradient(0, 320, [hexc("02262a"), hexc("044046"), hexc("06636a"), hexc("0b8a8a"), hexc("37b5a9")])
    rng = np.random.default_rng(9)
    c.ridge(240, 20, hexc("05454a"), 41, freq=0.006)
    # palace: columns, pediment, dome, glowing windows
    px0 = wx(800) - 110
    c.fig(shaded_box(220, 12, hexc("7fd1c7")), px0, 150)
    c.poly([(px0 - 6, 150), (px0 + 110, 112), (px0 + 226, 150)], hexc("8fe0d4"))
    c.poly([(px0 + 20, 148), (px0 + 110, 120), (px0 + 200, 148)], hexc("5fb3a8"))
    c.disc(px0 + 110, 112, 30, hexc("5fb3a8"))
    c.disc(px0 + 110, 84, 4, hexc("ffd54f"))
    for k in range(9):
        c.fig(shaded_box(10, 100, hexc("9fe3d8")), px0 + 6 + k * 24, 162)
    c.rect(px0 - 6, 262, 232, 8, hexc("7fd1c7"))
    for k in range(4):
        c.rect(px0 + 22 + k * 48, 190, 12, 30, hexc("ffe28a"))
        c.rect(px0 + 22 + k * 48, 190, 12, 2, hexc("fff4c2"))
    # colossal statue with trident
    f = Fig(90, 200, 45, 196)
    f.form_default = True
    stone = ramp(hexc("6fbfb3"))
    f.rect(-18, -40, 36, 40, stone, shade2=True)
    f.poly([(-16, -40), (16, -40), (12, -120), (-12, -120)], stone, shade2=True)
    f.ellipse((0, -136), 12, 15, stone, shade2=True)
    f.poly([(-16, -112), (-28, -60), (-22, -58), (-8, -104)], stone)
    f.capsule((14, -112), (28, -140), 4, stone)
    f.capsule((30, -60), (30, -186), 1.6, ramp(hexc("e0b84a")))
    for dx in (-6, 0, 6):
        f.poly([(30 + dx - 1.5, -180), (30 + dx, -192), (30 + dx + 1.5, -180)], ramp(hexc("e0b84a")))
    f.rect(23, -182, 15, 3, ramp(hexc("e0b84a")))
    c.fig(f.render(), 120, 270 - 198)
    c.fig(f.render()[:, ::-1], 860, 270 - 198)
    # glowing coral
    tops = c.ridge(280, 10, hexc("0c5a5a"), 42, freq=0.03, top_col=hexc("1a8077"))
    for i in range(40):
        x = int(rng.integers(0, W))
        y = int(tops[x])
        colr = [hexc("7cffd4"), hexc("ffe28a"), hexc("ff9ad5")][i % 3]
        for s in range(int(rng.integers(4, 10))):
            c.px(x + int(rng.integers(-1, 2)), y - s, colr)
    fx = Canvas()
    for k in range(4):
        fx.rect(px0 + 18 + k * 48, 186, 20, 38, (255, 230, 140, 60))
    return c.a, fx.a


def vegas():
    c = Canvas()
    c.gradient(0, 300, [hexc("07031a"), hexc("12062e"), hexc("2a0b4a"), hexc("4a1366"), hexc("7a1f7a")])
    c.stars(220, (0, 0, W, 160), 51, [hexc("ffffff"), hexc("c8b6ff"), hexc("ffd6f0")])
    rng = np.random.default_rng(52)
    fx = Canvas()
    neon = [hexc("ff2e88"), hexc("21f0ff"), hexc("ffe14d"), hexc("7dff5a"), hexc("c34bff")]
    x = 0
    k = 0
    while x < W:
        bw = int(rng.integers(40, 90))
        bh = int(rng.integers(90, 220))
        top = 285 - bh
        c.rect(x, top, bw, bh, hexc("1a0b33"))
        c.rect(x, top, 1, bh, hexc("2c1650"))
        colr = neon[k % len(neon)]
        windows(c, x, top + 8, bw, bh - 10, max(2, bw // 12), max(3, bh // 18), 5, 6, [mix(colr, (0, 0, 0), 0.25)], 60 + k, 0.45)
        fx.rect(x, top, bw, 2, colr)
        fx.rect(x, top, 2, bh, mix(colr, (0, 0, 0), 0.4))
        if k % 3 == 0:
            c.rect(x + bw // 2, top - 26, 2, 26, hexc("3a2a5a"))
            fx.px(x + bw // 2, top - 27, (255, 60, 60, 255))
        x += bw + int(rng.integers(2, 10))
        k += 1
    # casino signs (drawn lit into the fx layer so the game can flicker them)
    for txt, sx, sy, colr in (("CASINO", 120, 70, neon[0]), ("777", 470, 46, neon[2]), ("JACKPOT", 640, 84, neon[1]), ("LUCKY", 880, 60, neon[3])):
        w_ = len(txt) * 16 + 12
        c.rect(sx - 6, sy - 6, w_, 28, hexc("140828"))
        c.rect(sx - 6, sy - 6, w_, 1, hexc("3a2a5a"))
        fx.text(txt, sx, sy, 16, colr, outline=mix(colr, (0, 0, 0), 0.55))
        for b in range(0, w_, 6):
            fx.px(sx - 6 + b, sy - 6, hexc("fff6c8"))
            fx.px(sx - 6 + b, sy + 21, hexc("fff6c8"))
    c.rect(0, 285, W, 15, hexc("120626"))
    return c.a, fx.a


def moon():
    c = Canvas()
    c.fill(hexc("02020a"))
    c.stars(420, (0, 0, W, 300), 61, [hexc("ffffff"), hexc("cfd8ff"), hexc("fff2c8"), hexc("8a93b8")])
    # Earth with continents, clouds and atmosphere rim
    ex_, ey, r = 820, 80, 34
    m = (c.X - ex_) ** 2 + (c.Y - ey) ** 2 <= r * r
    c.a[m] = hexc("1f5fbf")
    rng = np.random.default_rng(62)
    for i in range(14):
        cx_, cy_, rr = ex_ + rng.integers(-26, 26), ey + rng.integers(-26, 26), rng.integers(4, 11)
        mm = m & ((c.X - cx_) ** 2 + ((c.Y - cy_) * 1.3) ** 2 <= rr * rr)
        c.a[mm] = hexc("3f9a4a") if i % 3 else hexc("c9b46a")
    for i in range(10):
        cx_, cy_ = ex_ + rng.integers(-30, 30), ey + rng.integers(-30, 30)
        mm = m & ((c.X - cx_) ** 2 / 64 + (c.Y - cy_) ** 2 / 4 <= 1)
        c.a[mm] = hexc("eef4ff")
    shade = m & ((c.X - ex_ + 14) ** 2 + (c.Y - ey + 10) ** 2 > (r + 4) ** 2)
    c.a[shade] = (c.a[shade].astype(int) * 0.35).astype(np.uint8)
    c.a[shade, 3] = 255
    rim = ((c.X - ex_) ** 2 + (c.Y - ey) ** 2 <= (r + 2) ** 2) & ~m
    c.a[rim] = hexc("6fb4ff")
    # distant crater ridges and a lunar base
    tops = c.ridge(250, 26, hexc("4a4a56"), 63, freq=0.007, rough=0.5, top_col=hexc("7a7a88"))
    c.ridge(272, 12, hexc("626270"), 64, freq=0.02, rough=0.6, top_col=hexc("9a9aa8"))
    for i in range(18):
        x, y, rr = int(rng.integers(0, W)), int(rng.integers(262, 292)), int(rng.integers(3, 9))
        mm = (c.X - x) ** 2 / (rr * rr) + (c.Y - y) ** 2 / (rr * rr * 0.12) <= 1
        c.a[mm & (c.a[..., 0] > 80)] = hexc("4c4c58")
    bx = 200
    dome = Fig(70, 40, 35, 38)
    dome.form_default = True
    dome.ellipse((0, -2), 26, 22, ramp(hexc("c8ccd8")), shade2=True)
    dome.rect(-30, -6, 60, 8, ramp(hexc("7a808e")), shade2=True)
    c.fig(dome.render(), bx, 262 - 38)
    c.rect(bx + 70, 230, 2, 34, hexc("9aa0ae"))
    c.rect(bx + 72, 230, 12, 7, hexc("c43c3c"))
    return c.a, None


def mars():
    c = Canvas()
    c.gradient(0, 300, [hexc("1c0d14"), hexc("3a1612"), hexc("6e2a17"), hexc("b04a22"), hexc("d9773b"), hexc("efa463")])
    c.disc(900, 70, 9, hexc("fff0d0"), ring=hexc("ffd8a0"))
    c.disc(220, 50, 6, hexc("c9b2a4"))
    c.disc(300, 90, 4, hexc("a88e80"))
    # mesas with strata
    rng = np.random.default_rng(71)
    for mx, top, w_ in ((100, 170, 160), (420, 190, 120), (700, 160, 190), (960, 200, 110)):
        c.poly([(mx - w_ * 0.65, 300), (mx - w_ * 0.5, top), (mx + w_ * 0.5, top), (mx + w_ * 0.65, 300)], hexc("8a3216"))
        for s in range(top, 300, 7):
            c.rect(mx - w_ * 0.5 - (s - top) * 0.15, s, w_ + (s - top) * 0.3, 1, hexc("a8441f"))
        c.rect(mx - w_ * 0.5, top, w_, 2, hexc("c4602e"))
    # colony structures: habitat domes, antenna tower, modules
    for i, hx in enumerate((520, 580, 640)):
        dome = Fig(50, 30, 25, 28)
        dome.form_default = True
        dome.ellipse((0, 0), 20 - i * 3, 16 - i * 2, ramp(hexc("d8dde6")), shade2=True)
        c.fig(dome.render(), hx, 262 - 28)
    c.rect(500, 255, 170, 8, hexc("8a909e"))
    c.rect(700, 170, 3, 92, hexc("9aa0ae"))
    for k in range(0, 90, 10):
        c.rect(694, 172 + k, 15, 1, hexc("7a808e"))
    c.disc(701, 166, 5, hexc("d8dde6"))
    c.px(701, 160, (255, 60, 60, 255))
    c.ridge(282, 10, hexc("9c3f1c"), 72, freq=0.02, top_col=hexc("c4602e"))
    fx = Canvas()
    for y in range(140, 300):
        a = int(max(0, (y - 140)) / 160 * 70)
        fx.a[y, :] = (230, 140, 90, a)
    return c.a, fx.a


def sun():
    c = Canvas()
    c.gradient(0, 330, [hexc("5a0f00"), hexc("9c2400"), hexc("d94a00"), hexc("ff7a00"), hexc("ffb21e"), hexc("ffe066")])
    rng = np.random.default_rng(81)
    # granulation / sunspots
    for i in range(140):
        x, y, r = int(rng.integers(0, W)), int(rng.integers(0, 300)), int(rng.integers(2, 6))
        c.disc(x, y, r, mix(tuple(c.a[min(H - 1, y), min(W - 1, x)]), (90, 10, 0), 0.25))
    for i in range(6):
        x, y = int(rng.integers(50, W - 50)), int(rng.integers(30, 200))
        c.disc(x, y, 6, hexc("5a0f00"), ring=hexc("9c2400"))
    # solar flare arcs (the fx layer pulses them)
    fx = Canvas()
    for k in range(6):
        cx = 80 + k * 180
        rr = 40 + (k % 3) * 18
        for t in np.linspace(math.pi, math.tau, 120):
            for th in range(4):
                xx = cx + math.cos(t) * (rr + th)
                yy = 290 + math.sin(t) * (rr + th) * 1.3
                colr = (255, 245, 170, 255) if th == 1 else (255, 140, 30, 255)
                c.px(xx, yy, colr)
                fx.px(xx, yy - 1, (255, 255, 220, 200))
    c.ridge(290, 12, hexc("ff8a10"), 82, freq=0.03, top_col=hexc("ffd84a"))
    return c.a, fx.a


STAGES = {"school": school, "desert": desert, "volcano": volcano, "prison": prison, "underwater": underwater,
          "atlantis": atlantis, "vegas": vegas, "moon": moon, "mars": mars, "sun": sun}


# ----------------------------------------------------------------------------- terrain textures

TERRAIN = {
    # body colours (top->deep), crust colours (surface, highlight, shadow), pattern
    "school": (["7a5236", "6a4630", "573a28", "452e20"], ["4f9a3c", "8bd462", "2f6b26"], "dirt"),
    "desert": (["e2a85c", "d69a50", "c48644", "a86f36"], ["f3c57a", "ffe2a6", "c48a48"], "sand"),
    "volcano": (["3a1c16", "2e1612", "24100e", "1a0b0a"], ["4a2a20", "6e3e2c", "1e0e0c"], "basalt"),
    "prison": (["6e7480", "626874", "565c66", "4a4f58"], ["9aa2ae", "c8ced8", "4a4f58"], "concrete"),
    "underwater": (["c9a46a", "b8945e", "a28050", "8a6c42"], ["e8cf96", "fff0c4", "a8875a"], "sand"),
    "atlantis": (["6fbfb3", "5fae a3".replace(" ", ""), "4d9a90", "3c867c"], ["a8ece0", "e0fff8", "4d9a90"], "tiles"),
    "vegas": (["2a1258", "23104a", "1c0d3c", "150a2e"], ["ff2e88", "ffb0d8", "8a1450"], "neon"),
    "moon": (["9a9aa6", "8a8a96", "787884", "666672"], ["c8c8d2", "ececf4", "6a6a76"], "regolith"),
    "mars": (["b04a22", "9c3f1c", "873518", "702b14"], ["d9773b", "f3a46a", "8a3216"], "rock"),
    "sun": (["d94a00", "bf3d00", "a33200", "872800"], ["ffb21e", "fff0a0", "c45a00"], "plasma"),
}


def terrain_tex(aid):
    body, crust, pattern = TERRAIN[aid]
    cols = [hexc(h) for h in body]
    fill = np.zeros((H, 128, 4), dtype=np.uint8)
    rng = np.random.default_rng(hash(aid) % 1000)
    for y in range(H):
        depth = y / H
        i = min(len(cols) - 2, int(depth * (len(cols) - 1)))
        t = depth * (len(cols) - 1) - i
        th = BAYER[y % 4, np.arange(128) % 4]
        row = np.where((th < t)[:, None], np.array(cols[i + 1]), np.array(cols[i]))
        fill[y] = row
    dk = [mix(c_, (0, 0, 0), 0.25) for c_ in cols]
    lt = [mix(c_, (255, 255, 255), 0.15) for c_ in cols]
    def band(y):
        return min(len(cols) - 1, int(y / H * len(cols)))
    if pattern in ("dirt", "rock", "basalt"):
        for i in range(260):
            x, y = int(rng.integers(0, 128)), int(rng.integers(0, H))
            w_, h_ = int(rng.integers(2, 6)), int(rng.integers(2, 4))
            b = band(y)
            for yy in range(h_):
                for xx in range(w_):
                    fill[(y + yy) % H, (x + xx) % 128] = dk[b] if yy == h_ - 1 or xx == w_ - 1 else lt[b]
        if pattern == "basalt":
            for i in range(30):
                x, y = int(rng.integers(0, 128)), int(rng.integers(20, H))
                for k in range(int(rng.integers(3, 8))):
                    fill[y % H, x % 128] = hexc("ff5a1a")
                    x += int(rng.integers(-1, 2))
                    y += 1
    if pattern == "rock" or pattern == "sand":
        for y in range(0, H, 9 if pattern == "rock" else 6):
            for x in range(128):
                if (x + y * 3) % 11 < (6 if pattern == "rock" else 3):
                    fill[y, x] = dk[band(y)]
    if pattern == "concrete":
        for y in range(0, H, 16):
            fill[y, :] = dk[band(y)]
            for x in range((y // 16 % 2) * 16, 128, 32):
                fill[y:y + 16, x] = dk[band(y)]
        for i in range(200):
            fill[int(rng.integers(0, H)), int(rng.integers(0, 128))] = lt[0]
    if pattern == "tiles":
        for y in range(0, H, 12):
            fill[y, :] = dk[band(y)]
            fill[min(H - 1, y + 1), :] = lt[band(y)]
            for x in range((y // 12 % 2) * 8, 128, 16):
                fill[y:y + 12, x] = dk[band(y)]
    if pattern == "neon":
        for y in range(0, H, 16):
            fill[y, :] = hexc("3a1a78")
            for x in range(0, 128, 16):
                fill[y:y + 16, x] = hexc("3a1a78")
                if (x + y) % 48 == 0:
                    fill[y + 7:y + 9, x + 7:x + 9] = hexc("21f0ff")
    if pattern == "regolith":
        for i in range(600):
            x, y = int(rng.integers(0, 128)), int(rng.integers(0, H))
            fill[y, x] = dk[band(y)] if i % 3 else lt[band(y)]
        for i in range(20):
            x, y, r = int(rng.integers(0, 128)), int(rng.integers(0, H)), int(rng.integers(3, 7))
            for yy in range(-r, r + 1):
                for xx in range(-r, r + 1):
                    if xx * xx + yy * yy <= r * r:
                        fill[(y + yy) % H, (x + xx) % 128] = dk[band(y)] if yy < 0 else lt[band(y)]
    if pattern == "plasma":
        for i in range(160):
            x, y = int(rng.integers(0, 128)), int(rng.integers(0, H))
            for k in range(int(rng.integers(2, 6))):
                fill[y % H, (x + k) % 128] = hexc("ff8a10") if i % 2 else hexc("7a1e00")
    # crust strip
    top, hi, sh = [hexc(h) for h in crust]
    cr = np.zeros((8, 128, 4), dtype=np.uint8)
    cr[0, :] = INK_ROW(top)
    cr[1:4, :] = top
    cr[1, :] = hi
    cr[4, :] = sh
    for x in range(128):
        if aid in ("school",) and x % 3 == 0:
            cr[0, x] = (0, 0, 0, 0)
            cr[1, x] = hi
        if aid in ("school",) and x % 5 == 1:
            cr[0, x] = hi
        if aid == "vegas":
            cr[2, x] = hexc("ffd6ec") if x % 4 < 2 else top
        if aid == "volcano" and x % 9 < 2:
            cr[2, x] = hexc("ff6a1a")
    cr[5:8, :] = (0, 0, 0, 0)
    return fill, cr


def INK_ROW(c):
    return mix(c, (14, 8, 20), 0.75)


def main(root):
    out = os.path.join(root, "assets", "terrain")
    prev = os.path.join(root, "tools", "pixel_art", "_preview")
    for aid, fn in STAGES.items():
        bg, fx = fn()
        save(os.path.join(out, aid + "_bg.png"), bg)
        if fx is not None:
            save(os.path.join(out, aid + "_fx.png"), fx)
        fill, crust = terrain_tex(aid)
        save(os.path.join(out, aid + "_fill.png"), fill)
        save(os.path.join(out, aid + "_crust.png"), crust)
        comp = bg.copy()
        if fx is not None:
            blit(comp, fx, 0, 0)
        # mock terrain for the preview
        for x in range(W):
            gy = 300 + int(10 * math.sin(x * 0.02))
            comp[gy:H, x] = fill[gy:H, x % 128]
            comp[gy - 1:gy + 4, x] = crust[0:5, x % 128]
        preview(os.path.join(prev, "stage_" + aid + ".png"), comp[0:360, 200:840], 2)
        print("stage", aid)


if __name__ == "__main__":
    import sys
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", ".."))
