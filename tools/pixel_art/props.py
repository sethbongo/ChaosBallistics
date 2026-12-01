"""
Props, projectiles, effects, UI pieces and logo for Chaos Ballistics (pixel art).
"""
import math
import os
import re

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from pixkit import Fig, ramp, hexc, from_godot, mix, save, preview, blit, INK

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
FONT = os.path.join(ROOT, "assets", "ui", "fonts", "PressStart2P-Regular.ttf")


# ----------------------------------------------------------------------------- obstacles

def obstacles():
    out = {}
    # desk 29x18
    f = Fig(31, 20, 1, 1)
    wood, dark = ramp(hexc("8a5230")), ramp(hexc("5c3420"))
    f.rect(0, 0, 29, 4, wood, shade2=True)
    f.rect(2, 4, 3, 14, dark)
    f.rect(24, 4, 3, 14, dark)
    f.rect(6, 5, 17, 5, dark, shade2=True)
    f.px(13, 7, (200, 170, 90, 255))
    out["desk"] = f.render()
    # locker 18x46
    f = Fig(20, 48, 1, 1)
    steel = ramp(hexc("4f6f9c"))
    f.rect(0, 0, 18, 46, steel, shade2=True)
    f.rect(8, 1, 1, 44, ramp(hexc("2f4466")), flat=True)
    for y in (5, 8, 11):
        f.line((2, y), (6, y), (34, 48, 74, 255))
        f.line((11, y), (15, y), (34, 48, 74, 255))
    f.px(6, 24, (255, 210, 80, 255))
    f.px(11, 24, (255, 210, 80, 255))
    f.line((1, 1), (6, 1), (150, 180, 220, 255))
    out["locker"] = f.render()
    # steel wall 12x72 and beam 64x9
    for name, (w, h) in (("metal_wall", (12, 72)), ("metal_beam", (64, 9))):
        f = Fig(w + 2, h + 2, 1, 1)
        f.rect(0, 0, w, h, ramp(hexc("8e98a8")), shade2=True)
        if h > w:
            for y in range(4, h - 2, 9):
                f.px(2, y, (40, 44, 54, 255))
                f.px(w - 3, y, (40, 44, 54, 255))
            for y in range(0, h, 18):
                f.line((1, y), (w - 2, y), (110, 118, 132, 255))
        else:
            for x in range(4, w - 2, 9):
                f.px(x, 4, (40, 44, 54, 255))
            for x in range(0, w, 6):
                f.px(x, h - 2, (230, 190, 40, 255) if (x // 6) % 2 else (30, 30, 34, 255))
        out[name] = f.render()
    # slot machine 23x34
    f = Fig(27, 36, 1, 1)
    body = ramp(hexc("b0154f"))
    f.rect(0, 4, 23, 30, body, shade2=True)
    f.rect(2, 0, 19, 6, ramp(hexc("e0a82e")), shade2=True)
    f.rect(3, 10, 17, 9, ramp(hexc("f2ecd8")), flat=True)
    f.rect(23, 9, 2, 10, ramp(hexc("9aa4b4")))
    f.ellipse((24.5, 8), 1.8, 1.8, ramp(hexc("e8303a")))
    f.rect(4, 24, 15, 6, ramp(hexc("4a0a22")))
    for i, colr in enumerate(((230, 40, 50, 255), (240, 190, 40, 255), (60, 200, 90, 255))):
        f.px(6 + i * 5, 14, colr)
        f.px(6 + i * 5, 13, colr)
        f.px(7 + i * 5, 14, colr)
    for x in range(3, 21, 3):
        f.px(x, 2, (255, 250, 200, 255))
    out["slot"] = f.render()
    # floating solar platform 48x10
    f = Fig(50, 12, 1, 1)
    f.form_default = True
    f.poly([(0, 0), (48, 0), (44, 10), (4, 10)], ramp(hexc("c45a10")), shade2=True)
    f.rect(2, 0, 44, 2, ramp(hexc("ffd84a")))
    for x in range(6, 44, 7):
        f.px(x, 6, (255, 140, 40, 255))
    out["platform"] = f.render()
    return out


# ----------------------------------------------------------------------------- projectiles

def parse_weapons():
    res = {}
    def grab(block):
        def g(name, default=None):
            m = re.search(r"^%s = (.*)$" % name, block, re.M)
            if not m:
                return default
            v = m.group(1)
            if v.startswith("Color("):
                return from_godot(*[float(x) for x in v[6:-1].split(",")])
            return v.strip('"')
        return {"id": g("id"), "shape": g("shape", "bomb"), "color": g("color", (200, 200, 200, 255)), "size": float(g("size", "10"))}
    cdir = os.path.join(ROOT, "resources", "characters")
    for fn in os.listdir(cdir):
        t = open(os.path.join(cdir, fn), encoding="utf-8").read()
        if "[sub_resource" in t:
            w = grab(t.split("[sub_resource")[1].split("[resource]")[0])
            res[w["id"]] = w
    wdir = os.path.join(ROOT, "resources", "weapons")
    for fn in os.listdir(wdir):
        t = open(os.path.join(wdir, fn), encoding="utf-8").read()
        w = grab(t.split("[resource]")[1])
        res[w["id"]] = w
    return res


def projectile(w):
    S = 24
    f = Fig(S, S, S / 2, S / 2)
    f.form_default = True
    shape, cc = w["shape"], ramp(w["color"])
    gold, metal, wood = ramp(hexc("e0a82e")), ramp(hexc("aab4c4")), ramp(hexc("7a4a2a"))
    if shape == "trident":
        f.capsule((-10, 0), (3, 0), 0.8, gold)
        for s in (-3, 0, 3):
            f.poly([(2, s - 1), (9, s), (2, s + 1)], cc)
        f.capsule((2.5, -3.5), (2.5, 3.5), 0.8, gold)
    elif shape == "bolt":
        f.poly([(-8, -1.5), (0, -3), (-0.6, -0.6), (9, -1.6), (0, 3.2), (0.6, 0.8), (-8, 1.6)], cc, shade2=True)
    elif shape == "hammer":
        f.capsule((-9, 0), (1, 0), 1.0, wood)
        f.rect(0, -5, 7, 10, metal, shade2=True)
    elif shape == "dagger":
        f.poly([(-2, -1.6), (9, 0), (-2, 1.6)], cc, shade2=True)
        f.capsule((-2, -3), (-2, 3), 0.8, gold)
        f.capsule((-7, 0), (-2, 0), 0.9, wood)
    elif shape == "arrow":
        f.capsule((-10, 0), (5, 0), 0.6, wood)
        f.poly([(4, -2), (9, 0), (4, 2)], metal)
        f.poly([(-10, 0), (-12, -3), (-7, 0), (-12, 3)], ramp(hexc("c8302a")))
    elif shape == "rocket":
        f.poly([(-6, -2.5), (4, -2.5), (9, 0), (4, 2.5), (-6, 2.5)], cc, shade2=True)
        f.poly([(-6, -2.5), (-9, -5), (-4, -2.5)], gold)
        f.poly([(-6, 2.5), (-9, 5), (-4, 2.5)], gold)
    elif shape == "chain_blade":
        f.poly([(-3, -2), (5, -4), (9, 0), (5, 4), (-3, 2)], cc, shade2=True)
        for x in (-5, -8, -11):
            f.px(x, 0, (160, 160, 170, 255))
    elif shape == "moon":
        f.ellipse((0, 0), 6, 6, cc, shade2=True)
        f.ellipse((2.6, -1.4), 4.6, 4.6, ramp(hexc("2a1240")), flat=True)
    elif shape == "sand":
        for k in range(8):
            a = k / 8 * math.tau
            f.ellipse((math.cos(a) * 3.5, math.sin(a) * 3.5), 1.6, 1.6, cc)
        f.ellipse((0, 0), 2.6, 2.6, ramp(hexc("f4ecff")))
    elif shape == "cheese":
        f.poly([(-6, 4), (7, 4), (-4, -5)], cc, shade2=True)
        f.px(-2, 1, (190, 140, 30, 255))
        f.px(2, 2, (190, 140, 30, 255))
    elif shape == "bubble":
        f.ellipse((0, 0), 6, 6, ramp(mix(w["color"], (255, 255, 255), 0.3)), shade2=True)
        f.px(-3, -3, (255, 255, 255, 255))
        f.px(-2, -3, (255, 255, 255, 255))
    elif shape == "sword":
        f.poly([(-2, -1.2), (9, -1), (11, 0), (9, 1), (-2, 1.2)], ramp(hexc("e6e8f0")), shade2=True)
        f.capsule((-2, -3.6), (-2, 3.6), 0.9, gold)
        f.capsule((-7, 0), (-2, 0), 1.0, ramp(hexc("3a6a3a")))
    elif shape == "fist":
        f.ellipse((3, 0), 5, 4.6, cc, shade2=True)
        f.capsule((-10, 0), (-2, 0), 2.4, cc)
        for y in (-2, 0, 2):
            f.px(7, y, mix(w["color"], (0, 0, 0), 0.5))
    elif shape == "candy":
        f.ellipse((0, 0), 4.4, 4.4, cc, shade2=True)
        f.poly([(-4, 0), (-8, -3), (-8, 3)], ramp(mix(w["color"], (255, 255, 255), 0.3)))
        f.poly([(4, 0), (8, -3), (8, 3)], ramp(mix(w["color"], (255, 255, 255), 0.3)))
        f.px(-1, -1, (255, 255, 255, 255))
        f.px(1, 1, (255, 255, 255, 255))
    elif shape == "speaker":
        f.rect(-6, -6, 12, 12, ramp(hexc("383838")), shade2=True)
        f.ellipse((0, 1), 3.4, 3.4, ramp(hexc("1a1a1a")))
        f.ellipse((0, 1), 1.6, 1.6, ramp(hexc("c8282d")))
        f.px(0, -4, (200, 200, 200, 255))
    elif shape == "boulder":
        f.poly([(-8, -2), (-4, -8), (4, -7), (8, 0), (5, 7), (-5, 6)], cc, shade2=True)
    elif shape == "razor":
        pts = []
        for k in range(16):
            a = k / 16 * math.tau
            r = 7 if k % 2 == 0 else 4.4
            pts.append((math.cos(a) * r, math.sin(a) * r))
        f.poly(pts, cc, shade2=True)
        f.ellipse((0, 0), 1.6, 1.6, gold)
    elif shape == "cleaver":
        f.rect(-1, -5, 9, 7, metal, shade2=True)
        f.capsule((-8, -1), (-1, -1), 1.1, wood)
    elif shape == "grenade":
        f.ellipse((0, 1), 5, 5, cc, shade2=True)
        f.rect(-1.5, -6, 3, 3, metal)
        f.line((-4, 1), (4, 1), mix(w["color"], (0, 0, 0), 0.4))
    else:  # bomb
        f.ellipse((0, 1), 6, 6, cc, shade2=True)
        f.capsule((0, -5), (3, -8), 0.7, ramp(hexc("8a6a3a")))
        f.px(3, -9, (255, 220, 80, 255))
        f.px(4, -9, (255, 120, 40, 255))
    return f.render()


# ----------------------------------------------------------------------------- effects

def explosion_sheet(frames=8, S=48):
    out = np.zeros((S, S * frames, 4), dtype=np.uint8)
    rng = np.random.default_rng(7)
    ys, xs = np.mgrid[0:S, 0:S]
    cx = cy = S / 2
    ang = np.arctan2(ys - cy, xs - cx)
    dist = np.hypot(xs - cx + 0.5, ys - cy + 0.5)
    noise = sum(np.sin(ang * k + rng.uniform(0, 6.28)) * (0.5 / k) for k in range(3, 9))
    cols = [hexc("ffffff"), hexc("fff3a0"), hexc("ffc93c"), hexc("ff7a1a"), hexc("d4321e"), hexc("6e1e1e"), hexc("3a2a30"), hexc("2a2028")]
    for i in range(frames):
        t = i / (frames - 1)
        R = 6 + 17 * math.sqrt(t)
        heat = max(0.0, 1.0 - t * 1.25)
        v = dist / R + noise * 0.18 * (0.5 + t)
        fr = np.zeros((S, S, 4), dtype=np.uint8)
        inside = v < 1.0
        # colour by depth into the fireball and by age
        idx = np.clip((v * (1.6 - heat) + (1 - heat) * 2.2) * 2.0, 0, len(cols) - 1).astype(int)
        for k, c in enumerate(cols):
            fr[inside & (idx == k)] = c
        if t > 0.5:  # smoke breaks apart
            holes = (np.sin(xs * 0.9 + i) * np.cos(ys * 0.8 - i) > 0.55 + (1 - t)) & inside
            fr[holes] = 0
        edge = inside & ~np.roll(inside, 1, 0) | inside & ~np.roll(inside, -1, 0) | inside & ~np.roll(inside, 1, 1) | inside & ~np.roll(inside, -1, 1)
        fr[edge & (fr[..., 3] > 0)] = mix(cols[min(len(cols) - 1, 4 + i // 3)], (0, 0, 0), 0.3)
        out[:, i * S:(i + 1) * S] = fr
    return out


def spark_sheet(frames=4, S=24):
    """Fighting-game style hit spark: white-yellow star burst with rays."""
    out = np.zeros((S, S * frames, 4), dtype=np.uint8)
    for i in range(frames):
        fr = np.zeros((S, S, 4), dtype=np.uint8)
        c = S / 2
        L = [4, 10, 11, 7][i]
        rays = 8
        for k in range(rays):
            a = k / rays * math.tau + (0.2 if i % 2 else 0)
            ln = L if k % 2 == 0 else L * 0.6
            for s in np.linspace(0, ln, 30):
                x, y = int(c + math.cos(a) * s), int(c + math.sin(a) * s)
                if 0 <= x < S and 0 <= y < S:
                    fr[y, x] = hexc("ffffff") if s < ln * 0.5 else hexc("ffd84a")
        r = [3, 3, 2, 0][i]
        for y in range(S):
            for x in range(S):
                if (x - c + 0.5) ** 2 + (y - c + 0.5) ** 2 <= r * r:
                    fr[y, x] = hexc("ffffff")
        out[:, i * S:(i + 1) * S] = fr
    return out


def puff_sheet(frames=4, S=16, base="d8ccb8"):
    out = np.zeros((S, S * frames, 4), dtype=np.uint8)
    for i in range(frames):
        f = Fig(S, S, S / 2, S / 2)
        r = 2.5 + i * 1.6
        pal = ramp(mix(hexc(base), (0, 0, 0), i * 0.12))
        f.ellipse((-1.5, 1), r, r * 0.8, pal, shade2=True)
        f.ellipse((2, 0), r * 0.8, r * 0.7, pal)
        img = f.render(outline=None)
        if i == frames - 1:
            img[::2, ::2, 3] = 0
        out[:, i * S:(i + 1) * S] = img
    return out


# ----------------------------------------------------------------------------- UI

def steel_panel(S=24, face="1a1824", border_hi="c8ced8", border_mid="7a8292", border_lo="2a2c36", accent=None):
    p = np.zeros((S, S, 4), dtype=np.uint8)
    p[:] = hexc(face)
    p[0, :] = p[:, 0] = hexc("0c0a12")
    p[-1, :] = p[:, -1] = hexc("0c0a12")
    p[1, 1:-1] = p[1:-1, 1] = hexc(border_hi)
    p[-2, 1:-1] = p[1:-1, -2] = hexc(border_lo)
    p[2, 2:-2] = p[2:-2, 2] = hexc(border_mid)
    p[-3, 2:-2] = p[2:-2, -3] = hexc(border_mid)
    p[3, 3:-3] = p[3:-3, 3] = hexc("0c0a12")
    p[-4, 3:-3] = p[3:-3, -4] = hexc("0c0a12")
    # rivets
    for (x, y) in ((5, 5), (S - 6, 5), (5, S - 6), (S - 6, S - 6)):
        p[y, x] = hexc(border_mid)
    if accent:
        p[4, 4:-4] = hexc(accent)
    return p


def button(color, state):
    S = 24
    base = hexc(color)
    r = ramp(base)
    p = np.zeros((S, S, 4), dtype=np.uint8)
    top = r["lt"] if state != "pressed" else r["dk"]
    mid = r["base"] if state == "normal" else (r["lt"] if state == "hover" else r["dk"])
    bot = r["dk2"]
    for y in range(S):
        t = y / (S - 1)
        p[y, :] = mix(top, mid, min(1, t * 2)) if t < 0.5 else mix(mid, bot, (t - 0.5) * 2)
    p[0, :] = p[-1, :] = p[:, 0] = p[:, -1] = hexc("0c0a12")
    hi = hexc("ffffff") if state == "hover" else mix(r["lt2"], (255, 255, 255), 0.4)
    if state != "pressed":
        p[1, 1:-1] = hi
        p[1:-1, 1] = mix(hi, r["base"], 0.4)
        p[-2, 1:-1] = r["out"]
        p[1:-1, -2] = r["out"]
    else:
        p[1, 1:-1] = r["out"]
        p[1:-1, 1] = r["out"]
    # metallic bevel corners
    for (x, y) in ((2, 2), (S - 3, 2)):
        p[y, x] = hexc("e8ecf4")
    return p


def icon(name):
    S = 16
    f = Fig(S, S, 0, 0)
    gold = ramp(hexc("f2b632"))
    if name == "coin":
        f.ellipse((8, 8), 6.5, 6.5, gold, shade2=True)
        f.ellipse((8, 8), 4, 4, ramp(hexc("ffd666")))
        f.rect(7, 5, 2, 6, ramp(hexc("b07a14")), flat=True)
    elif name == "lock":
        f.rect(3, 7, 10, 8, gold, shade2=True)
        f.capsule((5, 7), (5, 3.5), 1.2, ramp(hexc("aab4c4")))
        f.capsule((11, 7), (11, 3.5), 1.2, ramp(hexc("aab4c4")))
        f.capsule((5, 3.5), (11, 3.5), 1.2, ramp(hexc("aab4c4")))
        f.px(8, 10, INK)
        f.px(8, 11, INK)
    elif name in ("star", "star_empty"):
        pts = []
        for k in range(10):
            a = -math.pi / 2 + k * math.pi / 5
            r = 7 if k % 2 == 0 else 3.1
            pts.append((8 + math.cos(a) * r, 8.5 + math.sin(a) * r))
        f.poly(pts, gold if name == "star" else ramp(hexc("3a3448")), shade2=True)
    elif name == "pause":
        f.rect(4, 3, 3, 10, ramp(hexc("e8ecf4")))
        f.rect(9, 3, 3, 10, ramp(hexc("e8ecf4")))
    elif name == "skull":
        f.ellipse((8, 7), 5.5, 5, ramp(hexc("e8e4d8")), shade2=True)
        f.rect(5, 10, 6, 4, ramp(hexc("e8e4d8")))
        f.px(6, 7, INK); f.px(10, 7, INK); f.px(6, 8, INK); f.px(10, 8, INK)
    return f.render()


def logo():
    font_big = ImageFont.truetype(FONT, 32)
    font_sm = ImageFont.truetype(FONT, 16)
    W, H = 340, 96
    def mask(text, font, x, y):
        img = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(img)
        d.fontmode = "1"
        d.text((x, y), text, font=font, fill=255)
        return np.array(img) > 127
    m1 = mask("CHAOS", font_big, (W - 5 * 32) // 2, 6)
    m2 = mask("BALLISTICS", font_sm, (W - 10 * 16) // 2, 54)
    out = np.zeros((H, W, 4), dtype=np.uint8)
    def stamp(m, top_col, bot_col, y0, y1, outline_col, shadow_col):
        # drop shadow, thick outline, metallic vertical gradient with a highlight seam
        sh = np.roll(np.roll(m, 3, 0), 3, 1)
        o = np.zeros_like(m)
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                if abs(dx) + abs(dy) <= 3:
                    o |= np.roll(np.roll(m, dy, 0), dx, 1)
        out[np.roll(np.roll(o, 3, 0), 3, 1) & ~o] = shadow_col
        out[o & ~m] = outline_col
        ys = np.arange(H)
        for y in range(y0, y1):
            t = (y - y0) / max(1, y1 - y0)
            c = mix(top_col, bot_col, t)
            if abs(t - 0.5) < 0.06:
                c = mix(c, (255, 255, 255), 0.6)
            row = m[y]
            out[y, row] = c
    stamp(m1, hexc("fff2c4"), hexc("c8501e"), 6, 38, hexc("1a0a12"), hexc("5a0a1a"))
    stamp(m2, hexc("e8ecf4"), hexc("5a6478"), 54, 70, hexc("0c0a12"), hexc("2a2c40"))
    # slash accent
    for i in range(W - 40):
        x = 20 + i
        y = 46
        if (i // 4) % 2 == 0:
            out[y, x] = hexc("e8302a")
            out[y + 1, x] = hexc("8a1418")
    return out


def main():
    a = os.path.join(ROOT, "assets")
    prev = os.path.join(ROOT, "tools", "pixel_art", "_preview")
    obs = obstacles()
    for k, img in obs.items():
        save(os.path.join(a, "terrain", "obstacles", k + ".png"), img)
    ws = parse_weapons()
    strip = []
    for wid, w in sorted(ws.items()):
        img = projectile(w)
        save(os.path.join(a, "projectiles", wid + ".png"), img)
        strip.append(img)
    preview(os.path.join(prev, "projectiles.png"), np.concatenate(strip, axis=1), 4)
    ex = explosion_sheet()
    save(os.path.join(a, "effects", "explosion.png"), ex)
    sp = spark_sheet()
    save(os.path.join(a, "effects", "spark.png"), sp)
    save(os.path.join(a, "effects", "dust.png"), puff_sheet())
    save(os.path.join(a, "effects", "smoke.png"), puff_sheet(base="5a5060"))
    preview(os.path.join(prev, "explosion.png"), ex, 4)
    preview(os.path.join(prev, "spark.png"), sp, 6)
    save(os.path.join(a, "ui", "panel.png"), steel_panel())
    save(os.path.join(a, "ui", "panel_gold.png"), steel_panel(face="1a1620", border_hi="ffe7a0", border_mid="c8902a", border_lo="5a3a10"))
    save(os.path.join(a, "ui", "panel_red.png"), steel_panel(face="24101a", border_hi="ff9a9a", border_mid="b8282d", border_lo="4a0a10"))
    colors = {"red": "c8282d", "blue": "2a5bb8", "green": "1f9a4f", "gold": "c88a14", "steel": "4a5468", "purple": "6a2ab8"}
    for name, colr in colors.items():
        for st in ("normal", "hover", "pressed"):
            save(os.path.join(a, "ui", "buttons", "%s_%s.png" % (name, st)), button(colr, st))
    for ic in ("coin", "lock", "star", "star_empty", "pause", "skull"):
        save(os.path.join(a, "ui", "icons", ic + ".png"), icon(ic))
    lg = logo()
    save(os.path.join(a, "ui", "logo.png"), lg)
    preview(os.path.join(prev, "logo.png"), lg, 3)
    obs_strip = np.zeros((80, 220, 4), dtype=np.uint8)
    x = 0
    for k, img in obs.items():
        blit(obs_strip, img, x, 2)
        x += img.shape[1] + 4
    preview(os.path.join(prev, "obstacles.png"), obs_strip, 4)
    print("props done")


if __name__ == "__main__":
    main()
