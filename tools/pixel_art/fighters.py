"""
Fighter sprite sheets + arcade portraits for Chaos Ballistics.

Each fighter: 34 animation frames (56x56 px, feet at pixel (28, 52)) and a
64x64 bust portrait. Proportions are adult "arcade fighter" proportions
(head ~1/4.5 of body height), poses are authored per animation with a
two-bone IK skeleton, and every frame is shaded as pixel art by pixkit.

The sprite matches the gameplay hitboxes (1 px = 2.5 world units):
head centre 32 px above the feet, torso 16-26 px, legs 0-16 px.
"""
import math
import os
import re

import numpy as np

from pixkit import Fig, ramp, hexc, from_godot, ik, reach, rot, add, lerp, save, preview, blit, mix

FW, FH = 56, 56
OX, OY = 28, 52
COLS = 8

# Frame layout shared with scripts/characters/character.gd (FRAMES constant).
ANIMS = [("idle", 4), ("walk", 4), ("aim", 5), ("throw", 3), ("hit", 2), ("headshot", 2),
         ("air", 2), ("victory", 4), ("defeat", 4), ("dazed", 2), ("special", 2)]

# Costume tweaks that the generic look dictionary does not express.
EXTRA = {
    "poseidon": {"bare_arms": True, "pauldrons": True, "skirt": True},
    "zeus": {"skirt": True, "toga": True},
    "thor": {"pauldrons": True, "bare_arms": True},
    "loki": {"skirt": True},
    "robin": {"skirt": True},
    "max_alloy": {"armor": True},
    "ashen_spartan": {"bare_arms": True, "bare_chest": True, "skirt": True, "pauldrons": True},
    "circe": {"robe": True},
    "morpheus": {"robe": True},
    "hercules": {"bare_arms": True, "pauldrons": True, "skirt": True},
    "phantom": {"coat": True},
    "butcher": {"bare_arms": True},
    "vex": {},
    "dr_taffy": {"coat": True},
    "pip": {},
    "rascal": {},
    "sunny_gills": {},
    "noodle_pup": {},
}


# ----------------------------------------------------------------------------- data from .tres

def parse_tres(path):
    text = open(path, encoding="utf-8").read()
    res = text.split("[resource]")[1]
    look = {}
    m = re.search(r"look = \{(.*?)\n\}", res, re.S)
    if m:
        for key, val in re.findall(r'"(\w+)":\s*(Color\([^)]*\)|"[^"]*")', m.group(1)):
            if val.startswith("Color"):
                look[key] = from_godot(*[float(v) for v in val[6:-1].split(",")])
            else:
                look[key] = val.strip('"')
    def field(block, name, default=None):
        mm = re.search(r"^%s = (.*)$" % name, block, re.M)
        if not mm:
            return default
        v = mm.group(1)
        if v.startswith("Color("):
            return from_godot(*[float(x) for x in v[6:-1].split(",")])
        return v.strip('"')
    weapon_block = text.split("[sub_resource")[1].split("[resource]")[0] if "[sub_resource" in text else ""
    return {
        "id": field(res, "id"), "name": field(res, "display_name"), "theme": field(res, "theme_color"),
        "idle": field(res, "idle_style", "bob"), "victory": field(res, "victory_style", "jump"),
        "defeat": field(res, "defeat_style", "topple"), "look": look,
        "weapon_shape": field(weapon_block, "shape", "bomb"), "weapon_color": field(weapon_block, "color", (200, 200, 200, 255)),
    }


def col(look, key, default):
    v = look.get(key)
    return v if isinstance(v, tuple) else hexc(default)


# ----------------------------------------------------------------------------- body proportions

class Body:
    def __init__(self, kind):
        self.kind = kind
        self.pelvis = -16.0
        self.torso = 9.5
        self.neck = 1.6
        self.head_rx, self.head_ry = 3.8, 4.3
        self.sh_w, self.waist_w, self.hip_w = 5.0, 3.4, 2.4
        self.arm_r, self.fore_r, self.hand_r = 1.6, 1.45, 1.6
        self.thigh_r, self.shin_r = 2.35, 1.85
        self.l_up, self.l_fore = 5.6, 5.4
        self.l_thigh, self.l_shin = 8.6, 8.4
        if kind == "big":
            self.sh_w, self.waist_w, self.hip_w = 6.4, 4.4, 2.9
            self.arm_r, self.fore_r, self.hand_r = 2.2, 1.95, 1.9
            self.thigh_r, self.shin_r = 2.8, 2.2
            self.torso = 10.0
            self.head_rx, self.head_ry = 3.5, 4.0
        elif kind == "slim":
            self.sh_w, self.waist_w = 4.4, 2.9
            self.arm_r, self.fore_r = 1.4, 1.3
            self.thigh_r, self.shin_r = 2.0, 1.65
        elif kind == "cat":
            self.head_rx, self.head_ry = 4.4, 4.1
            self.sh_w, self.waist_w = 3.9, 3.1
        elif kind == "dog":
            self.head_rx, self.head_ry = 4.0, 3.8
            self.sh_w, self.waist_w, self.hip_w = 4.2, 4.0, 2.6
            self.l_up, self.l_fore = 6.5, 6.5
        elif kind == "fish":
            self.sh_w, self.waist_w = 4.6, 4.6


# ----------------------------------------------------------------------------- poses

def skeleton(b, lean=0.0, bob=0.0, dx=0.0, head_off=(0.0, 0.0)):
    pelvis = (dx, b.pelvis + bob)
    up = (math.sin(lean), -math.cos(lean))
    chest = (pelvis[0] + up[0] * b.torso, pelvis[1] + up[1] * b.torso)
    head = (chest[0] + up[0] * (b.neck + b.head_ry) + 0.4 + head_off[0], chest[1] + up[1] * (b.neck + b.head_ry) + head_off[1])
    perp = (-up[1], up[0])
    sh_f = (chest[0] + perp[0] * b.sh_w * 0.45, chest[1] + perp[1] * b.sh_w * 0.45 + 1.2)
    sh_b = (chest[0] - perp[0] * b.sh_w * 0.8, chest[1] - perp[1] * b.sh_w * 0.8 + 1.2)
    hi_f = (pelvis[0] + perp[0] * b.hip_w * 0.6, pelvis[1] + perp[1] * b.hip_w * 0.6)
    hi_b = (pelvis[0] - perp[0] * b.hip_w * 0.9, pelvis[1] - perp[1] * b.hip_w * 0.9)
    return {"pelvis": pelvis, "chest": chest, "head": head, "up": up, "perp": perp,
            "sh_f": sh_f, "sh_b": sh_b, "hi_f": hi_f, "hi_b": hi_b, "lean": lean}


def limbs(b, s, ft_f, ft_b, ha_f, ha_b, kb_f=1, kb_b=1, eb_f=1, eb_b=-1):
    s["ft_f"], s["ft_b"] = ft_f, ft_b
    s["kn_f"] = ik(s["hi_f"], ft_f, b.l_thigh, b.l_shin, kb_f)
    s["kn_b"] = ik(s["hi_b"], ft_b, b.l_thigh, b.l_shin, kb_b)
    ha_f = reach(s["sh_f"], ha_f, b.l_up + b.l_fore - 0.2)
    ha_b = reach(s["sh_b"], ha_b, b.l_up + b.l_fore - 0.2)
    s["ha_f"], s["ha_b"] = ha_f, ha_b
    s["el_f"] = ik(s["sh_f"], ha_f, b.l_up, b.l_fore, eb_f)
    s["el_b"] = ik(s["sh_b"], ha_b, b.l_up, b.l_fore, eb_b)
    return s


def pose(b, anim, i, victory="jump", idle="bob"):
    """Returns (skeleton, weapon_angle_or_None, extras dict)."""
    ex = {"rotate": 0.0, "rot_c": (0.0, -17.0), "shift": (0.0, 0.0), "aura": False, "weapon": True}
    wa = -1.15  # weapon angle (screen radians, 0 = forward, negative = up)
    if anim == "idle":
        bob = [0, 0, 1, 1][i]
        lean = 0.06
        if idle == "stomp":
            bob = [0, 1, 1, 0][i]
        s = skeleton(b, lean, bob)
        breathe = [0, 0, 1, 0][i] * 0.5
        s = limbs(b, s, (5.5, 0), (-5, 0), (6.5, -23 + bob + breathe), (2.5, -21 + bob), 1, 1, 1, -1)
    elif anim == "walk":
        ph = i / 4 * math.tau
        bob = [0, -1, 0, -1][i]
        s = skeleton(b, 0.1, bob)
        f = (4.5 * math.cos(ph), -max(0, math.sin(ph)) * 2.2)
        k = (-4.5 * math.cos(ph), -max(0, -math.sin(ph)) * 2.2)
        s = limbs(b, s, f, k, (6.5 + math.cos(ph), -22 + bob), (1.5 - math.cos(ph) * 2, -20 + bob))
    elif anim == "aim":
        a = math.radians([0, 22, 45, 67, 88][i])
        s = skeleton(b, -0.08, 0)
        d = (math.cos(a), -math.sin(a))
        ha = add(s["sh_f"], (d[0] * (b.l_up + b.l_fore - 0.6), d[1] * (b.l_up + b.l_fore - 0.6)))
        s = limbs(b, s, (6, 0), (-5.5, 0), ha, (3, -22), 1, 1, -1 if i >= 3 else 1, -1)
        wa = -a
    elif anim == "throw":
        lean = [-0.25, 0.2, 0.32][i]
        s = skeleton(b, lean, [0, 0, 1][i])
        hand = [(-6, -31), (9, -28), (9, -17)][i]
        s = limbs(b, s, (6.5, 0), (-6, 0), hand, [(4, -24), (-3, -22), (-4, -20)][i], 1, 1, -1, -1)
        wa = [-2.3, -0.3, 0.6][i]
        ex["weapon"] = i == 0
    elif anim in ("hit", "headshot"):
        hs = anim == "headshot"
        lean = [-0.32, -0.22][i] * (1.5 if hs else 1.0)
        s = skeleton(b, lean, [0, 1][i], -1.0 * (i + 1), (-1.2 if hs else -0.4, 0.4 if hs else 0.0))
        s = limbs(b, s, (4, 0), (-6.5, 0), (2 - 4 * hs, -31 + 2 * i), (-7, -27), 1, 1, -1, -1)
        wa = 0.9
    elif anim == "air":
        s = skeleton(b, -0.2, -3)
        s = limbs(b, s, (5, -5), (-4, -2), (8, -30), (-8, -29), 1, 1, -1, -1)
        ex["rotate"] = [-0.7, -1.7][i]
        wa = 0.5
    elif anim == "victory":
        if victory == "flex":
            bob = [0, 0, 1, 0][i]
            s = skeleton(b, 0.0, bob)
            up = [0, 1, 1, 0][i]
            s = limbs(b, s, (6, 0), (-6, 0), (7, -33 - up), (-6, -33 - up), 1, 1, 1, -1)
            ex["weapon"] = False
        elif victory == "jump":
            lift = [1, -5, -6, -1][i]
            s = skeleton(b, 0.05, lift)
            s = limbs(b, s, (4, lift * 0.6), (-4, lift * 0.6), (4, -41 + lift), (-3, -22 + lift), 1, 1, -1, -1)
            wa = -1.5
        elif victory == "spin":
            s = skeleton(b, 0.0, [0, 0, 1, 1][i])
            s = limbs(b, s, (5, 0), (-5, 0), (2, -42), (-4, -18), 1, 1, -1, -1)
            wa = -1.57
            ex["gleam"] = i % 2 == 0
        elif victory == "laugh":
            bob = [0, 1, 0, 1][i]
            s = skeleton(b, -0.25, bob, 0, (-0.5, 0))
            s = limbs(b, s, (5, 0), (-5, 0), (3, -18 + bob), (-1, -19 + bob), 1, 1, 1, -1)
            ex["weapon"] = False
            ex["laugh"] = True
        else:  # dance
            sway = [-1, 1, -1, 1][i]
            s = skeleton(b, sway * 0.12, [0, 1, 0, 1][i], sway)
            hi = (6, -36) if i % 2 == 0 else (7, -20)
            lo = (-5, -20) if i % 2 == 0 else (-6, -35)
            s = limbs(b, s, (5 + sway, 0), (-5 + sway, 0), hi, lo, 1, 1, -1, -1)
            ex["weapon"] = False
    elif anim == "defeat":
        if i == 0:
            s = skeleton(b, -0.35, 1, -1)
            s = limbs(b, s, (4, 0), (-6, 0), (4, -30), (-6, -28), 1, 1, -1, -1)
        elif i == 1:
            s = skeleton(b, 0.25, 7)
            s = limbs(b, s, (6, 0), (-5, 0), (6, -10), (-3, -9), 1, 1, 1, -1)
        else:
            s = skeleton(b, -0.1, 0)
            s = limbs(b, s, (5, 0), (-5, 0), (8, -27), (-7, -27), 1, 1, -1, -1)
            ex["rotate"] = [-0.9, -1.57][i - 2]
            ex["rot_c"] = (0.0, 0.0)
            ex["shift"] = [(-3, -1), (-1, -3)][i - 2]
        ex["weapon"] = i == 0
        ex["ko"] = i >= 2
    elif anim == "dazed":
        s = skeleton(b, 0.3, 7 + i * 0.0, [0, 1][i])
        s = limbs(b, s, (6, 0), (-5, 0), (6, -9), (-2, -8), 1, 1, 1, -1)
        ex["weapon"] = False
        ex["dizzy"] = True
    else:  # special
        s = skeleton(b, -0.05, 1)
        s = limbs(b, s, (7.5, 0), (-7, 0), (10, -31), (-9, -30), 1, 1, -1, -1)
        ex["aura"] = True
        ex["aura_phase"] = i
        wa = -0.8
    return s, wa, ex


def transform(s, ang, c, shift):
    out = {}
    for k, v in s.items():
        if isinstance(v, tuple) and len(v) == 2 and k not in ("up", "perp"):
            p = rot(v, ang, c) if ang else v
            out[k] = (p[0] + shift[0], p[1] + shift[1])
        else:
            out[k] = v
    return out


# ----------------------------------------------------------------------------- drawing

class Palettes:
    def __init__(self, look, theme):
        self.skin = ramp(col(look, "skin", "f2c6a0"))
        self.outfit = ramp(col(look, "outfit", "777777"))
        self.outfit2 = ramp(col(look, "outfit2", "555555"))
        self.pants = ramp(col(look, "pants", "444444"))
        self.boots = ramp(col(look, "boots", "3e2723"))
        self.accent = ramp(col(look, "accent", "ffd54f"))
        self.hair = ramp(col(look, "hair", "3e2723"))
        self.beard = ramp(col(look, "beard_color", "3e2723"))
        cape = look.get("cape")
        self.cape = ramp(cape) if isinstance(cape, tuple) else None
        self.theme = ramp(theme)
        self.metal = ramp(hexc("9aa4b4"))
        self.dark_metal = ramp(hexc("4a5262"))
        self.white = ramp(hexc("e8e8f0"))
        self.black = ramp(hexc("1c1a24"))
        self.red = ramp(hexc("c0282d"))
        self.gold = ramp(hexc("e0a82e"))
        self.wood = ramp(hexc("7a4a2a"))
        self.green = ramp(hexc("3f8f3a"))


def back_pal(p):
    """Limbs on the far side are drawn one ramp step darker for depth."""
    return {"out": p["out"], "dk2": p["out"], "dk": p["dk2"], "base": p["dk"], "lt": p["base"], "lt2": p["lt"]}


def draw_fighter(f, data, s, wa, ex, b):
    look = data["look"]
    P = Palettes(look, data["theme"])
    x = EXTRA.get(data["id"], {})
    body = look.get("body", "human")
    sleeve = P.skin if x.get("bare_arms") or body in ("cat", "fish", "dog") else P.outfit
    if x.get("armor"):
        sleeve = P.outfit
    legs_pal = P.skin if body in ("fish",) else P.pants

    # cape behind everything
    if P.cape and anim_allows_cape(ex):
        sh_b, sh_f = s["sh_b"], s["sh_f"]
        sway = 1.0 if ex.get("rotate", 0) == 0 else 0.0
        f.poly([add(sh_b, (-0.5, -0.5)), add(sh_f, (-1, -0.5)), add(s["pelvis"], (-2 - sway, 9)), add(s["pelvis"], (-7 - sway, 10))], P.cape, shade2=True)

    # far arm + far leg
    _arm(f, s["sh_b"], s["el_b"], s["ha_b"], b, back_pal(sleeve), back_pal(P.skin if sleeve is not P.skin else P.skin), gloves=x.get("armor"), P=P)
    _leg(f, s["hi_b"], s["kn_b"], s["ft_b"], b, back_pal(legs_pal), back_pal(P.boots), body)

    # torso
    _torso(f, s, b, P, x, body, look)

    # near leg
    _leg(f, s["hi_f"], s["kn_f"], s["ft_f"], b, legs_pal, P.boots, body)
    if x.get("skirt") or x.get("robe") or x.get("coat"):
        _skirt(f, s, b, P, x)

    # head
    draw_head(f, s["head"], b.head_rx, b.head_ry, look, P, x, body, detail=0, ex=ex, lean=s["lean"])

    # near arm + weapon
    if wa is not None and ex.get("weapon", True):
        held = look.get("held", "none")
        if held != "none":
            _held(f, held, s["ha_f"], wa, P, data, back=False)
    _arm(f, s["sh_f"], s["el_f"], s["ha_f"], b, sleeve, P.skin, gloves=x.get("armor"), P=P)
    if x.get("pauldrons") or x.get("armor"):
        f.ellipse(add(s["sh_f"], (0.2, -0.3)), b.arm_r + 1.1, b.arm_r + 0.6, P.accent if x.get("armor") else P.metal, rot=s["lean"])

    if ex.get("aura"):
        _aura(f, s, ex.get("aura_phase", 0), data["theme"])
    if ex.get("gleam") and wa is not None:
        tip = add(s["ha_f"], (math.cos(wa) * 9, math.sin(wa) * 9))
        for dx, dy in ((0, -2), (0, 2), (-2, 0), (2, 0), (0, 0)):
            f.px(tip[0] + dx, tip[1] + dy, (255, 255, 230, 255))
    if ex.get("dizzy"):
        h = s["head"]
        for k, (dx, dy) in enumerate(((-5, -6), (0, -8), (5, -6))):
            f.px(h[0] + dx, h[1] + dy, (255, 220, 60, 255))


def anim_allows_cape(ex):
    return True


def _arm(f, sh, el, ha, b, sleeve, skin, gloves=False, P=None):
    f.capsule(sh, el, b.arm_r, sleeve)
    f.capsule(el, ha, b.fore_r, sleeve if gloves else skin)
    f.ellipse(ha, b.hand_r, b.hand_r, P.accent if gloves else skin)


def _leg(f, hi, kn, ft, b, pal, boot, body):
    f.taper(hi, kn, b.thigh_r, b.shin_r + 0.2, pal)
    f.taper(kn, ft, b.shin_r + 0.1, b.shin_r - 0.2, pal)
    # boot: a forward-pointing wedge sitting on the ground line
    fx, fy = ft
    f.poly([(fx - 1.6, fy - 3.0), (fx + 1.4, fy - 3.0), (fx + 3.6, fy - 0.6), (fx + 3.6, fy + 0.6), (fx - 1.8, fy + 0.6)], boot)


def _torso(f, s, b, P, x, body, look):
    up, perp = s["up"], s["perp"]
    ch, pv = s["chest"], s["pelvis"]
    def at(base, u, p):
        return (base[0] + up[0] * u + perp[0] * p, base[1] + up[1] * u + perp[1] * p)
    if body == "fish":
        f.ellipse(lerp(ch, pv, 0.35), b.sh_w + 0.6, 9.0, P.skin, rot=s["lean"], shade2=True)
        f.ellipse(add(lerp(ch, pv, 0.5), (1.2, 1)), 2.6, 4.5, ramp(mix(P.skin["base"], (255, 255, 255), 0.45)), rot=s["lean"])
        f.poly([at(pv, 6, -4.5), at(pv, 10, -9), at(pv, 2, -9)], P.outfit2)
        return
    top_w, bot_w = b.sh_w, b.waist_w
    torso_pal = P.skin if x.get("bare_chest") else P.outfit
    pts = [at(ch, 0.6, -top_w * 0.95), at(ch, 0.6, top_w * 0.75), at(pv, 1.0, bot_w * 0.85), at(pv, -0.6, b.hip_w + 0.6), at(pv, -0.6, -b.hip_w - 0.9), at(pv, 1.0, -bot_w)]
    f.poly(pts, torso_pal, shade2=True)
    # chest plate / shirt detail
    if x.get("armor"):
        f.poly([at(ch, -0.5, -1.5), at(ch, -0.5, 2.6), at(ch, -5, 1.6), at(ch, -5, -1.0)], P.outfit2)
    if x.get("toga"):
        f.poly([at(ch, 0.5, -top_w * 0.9), at(ch, 0.5, -top_w * 0.4), at(pv, 1, bot_w * 0.8), at(pv, 2.5, bot_w * 0.3)], P.white)
    if x.get("bare_chest"):
        f.poly([at(ch, 0.5, -top_w * 0.9), at(ch, 0.5, -top_w * 0.4), at(pv, 1.5, bot_w * 0.8), at(pv, 3, bot_w * 0.4)], P.outfit2)
    if x.get("coat"):
        f.poly([at(ch, 0.3, 0.2), at(ch, 0.3, 1.8), at(ch, -4, 0.8)], P.white if look.get("held") == "flask" else P.red)
    # belt
    belt_pal = P.accent if body not in ("cat", "dog") else P.outfit2
    f.poly([at(pv, 2.4, -bot_w - 0.2), at(pv, 2.4, bot_w * 0.85 + 0.2), at(pv, 0.8, bot_w * 0.85 + 0.4), at(pv, 0.8, -bot_w - 0.4)], belt_pal if body != "dog" else P.skin)
    emblem = look.get("emblem", "")
    c = at(ch, -3.2, 0.9)
    if emblem == "reactor":
        f.px(c[0], c[1], (180, 255, 255, 255))
        f.px(c[0] + 1, c[1], (90, 220, 255, 255))
        f.px(c[0], c[1] + 1, (90, 220, 255, 255))
    elif emblem == "bolt":
        f.px(c[0], c[1], (255, 220, 80, 255))
        f.px(c[0] - 1, c[1] + 1, (255, 220, 80, 255))
    if look.get("markings") == "stripes":
        for u in (-1.8, -4.2, -6.6):
            a, bb = at(ch, u, -top_w * 0.8), at(ch, u, top_w * 0.65)
            f.line(a, bb, (30, 24, 30, 255))
    if look.get("markings") == "red_tattoo":
        f.line(at(ch, -0.5, -top_w * 0.6), at(pv, 3, bot_w * 0.3), (180, 20, 20, 255))
    if body == "dog":
        f.ellipse(at(ch, -5, 1.2), 2.0, 3.0, ramp(mix(P.skin["base"], (255, 255, 255), 0.4)), rot=s["lean"])


def _skirt(f, s, b, P, x):
    pv, up, perp = s["pelvis"], s["up"], s["perp"]
    def at(u, p):
        return (pv[0] + up[0] * u + perp[0] * p, pv[1] + up[1] * u + perp[1] * p)
    length = 9.0 if x.get("robe") or x.get("coat") else 5.0
    pal = P.outfit2 if not x.get("robe") else P.outfit
    if x.get("coat"):
        pal = P.outfit
    kf, kb = s["kn_f"], s["kn_b"]
    f.poly([at(1.0, -b.hip_w - 1.2), at(1.0, b.hip_w + 1.0), (kf[0] + 1.2, min(kf[1], pv[1] + length) + 0.5),
            (kb[0] - 1.6, min(kb[1], pv[1] + length) + 0.5)], pal, shade2=True)


def _aura(f, s, phase, theme):
    c = s["chest"]
    rr = 15 + phase
    t = ramp(theme)
    for k in range(18):
        a = k / 18 * math.tau + phase * 0.3
        r = rr + (k % 3)
        f.px(c[0] + math.cos(a) * r * 0.75, c[1] + math.sin(a) * r, t["lt2"] if k % 2 else t["lt"])


# ----------------------------------------------------------------------------- head (shared by sprites and portraits)

def draw_head(f, c, rx, ry, look, P, x, body, detail, ex=None, lean=0.0):
    """detail 0 = sprite (head ~8px), 1 = portrait (head ~26px)."""
    ex = ex or {}
    k = rx / 3.6   # scale relative to sprite head
    cx, cy = c
    hw = look.get("headwear", "none")
    hs = look.get("hair_style", "none")
    def S(dx, dy):
        return (cx + dx * k, cy + dy * k)
    # hair behind head
    if hs == "long" and hw not in ("dream_hood", "hood_feather"):
        f.poly([S(-3.8, -2.5), S(1.0, -4.0), S(-1.0, 3.0), S(-2.5, 9.0), S(-5.5, 7.5), S(-4.6, 0)], P.hair, shade2=detail > 0)
    if body == "cat":
        f.poly([S(-3.2, -2.5), S(-2.8, -7.2), S(-0.6, -3.6)], P.skin)
        f.poly([S(0.6, -3.8), S(2.6, -7.4), S(3.6, -2.4)], P.skin)
    if body == "dog":
        f.poly([S(-2.6, -2.6), S(-5.2, 3.5), S(-2.4, 2.6)], ramp(mix(P.skin["base"], (90, 50, 30), 0.35)))
    # neck
    f.capsule(S(-0.6, 2.5), S(-0.8, 5.0), 1.4 * k, P.skin)
    # skull
    if body == "fish":
        return _fish_face(f, c, k, P, detail)
    f.ellipse(c, rx, ry, P.skin, rot=0.0, shade2=detail > 0)
    # jaw / muzzle
    if body == "cat":
        f.ellipse(S(2.6, 1.6), 1.8 * k, 1.3 * k, ramp(mix(P.skin["base"], (255, 255, 255), 0.5)))
    elif body == "dog":
        f.ellipse(S(3.4, 1.0), 2.4 * k, 1.6 * k, P.skin)
    else:
        f.poly([S(-1.5, 1.0), S(3.5, 0.5), S(3.4, 3.0), S(1.0, 4.4), S(-1.8, 3.4)], P.skin, shade2=detail > 0)
        f.poly([S(3.2, -1.2), S(4.4, 0.8), S(3.2, 1.0)], P.skin)   # nose
    if detail > 0:
        f.ellipse(S(-2.4, 0.3), 1.0 * k, 1.4 * k, P.skin)   # ear
    # beard
    beard = look.get("beard", "none")
    if beard in ("full", "long"):
        f.poly([S(-2.6, 0.5), S(-1.0, 1.4), S(3.6, 1.8), S(3.2, 4.0), S(1.0, 6.5 if beard == "long" else 5.0), S(-1.5, 5.0 if beard == "long" else 3.8)], P.beard, shade2=detail > 0)
        if beard == "long":
            f.poly([S(-0.5, 4.5), S(2.5, 4.5), S(0.8, 10.0)], P.beard)
    elif beard == "goatee":
        f.poly([S(1.2, 3.0), S(3.0, 3.0), S(2.0, 5.2)], P.beard)
    # hair on top
    if hw not in ("visor_helm", "dream_hood", "hood_feather", "top_hat"):
        if hs == "short":
            f.poly([S(-3.8, -0.5), S(-3.3, -3.3), S(0.0, -4.6), S(3.0, -3.6), S(3.4, -2.2), S(0.5, -2.6), S(-1.6, -1.2)], P.hair, shade2=detail > 0)
        elif hs == "long":
            f.poly([S(-3.9, 0.5), S(-3.5, -3.3), S(0.0, -4.7), S(3.4, -3.4), S(3.6, -1.6), S(0.8, -2.8), S(-2.2, -0.8)], P.hair, shade2=detail > 0)
        elif hs == "curly":
            for dx, dy in ((-3.0, -2.6), (-1.0, -4.0), (1.4, -4.0), (3.0, -2.8), (-3.6, -0.4)):
                f.ellipse(S(dx, dy), 1.4 * k, 1.3 * k, P.hair)
        elif hs == "spiky":
            f.poly([S(-3.6, -1.0), S(-5.0, -4.6), S(-2.0, -3.8), S(-1.6, -7.0), S(0.6, -4.4), S(2.4, -6.6), S(2.6, -3.8), S(4.0, -3.0), S(0.0, -2.6)], P.hair, shade2=detail > 0)
    _headwear(f, hw, S, k, P, look, detail)
    _face(f, S, k, P, look, body, detail, ex, hw)


def _fish_face(f, c, k, P, detail):
    def S(dx, dy):
        return (c[0] + dx * k, c[1] + dy * k)
    f.ellipse(S(0.5, 0.5), 4.4 * k, 4.6 * k, P.skin, shade2=detail > 0)
    f.poly([S(-1.0, -4.0), S(1.0, -6.6), S(2.4, -3.8)], P.outfit2)
    eye_w = (240, 240, 240, 255)
    f.px(*S(2.2, -1.2), eye_w)
    f.px(*S(2.9, -1.2), (20, 14, 26, 255))
    f.line(S(1.5, -2.6), S(3.5, -2.2), (60, 30, 20, 255))
    f.line(S(2.0, 2.0), S(3.8, 1.6), (90, 30, 20, 255))
    if detail > 0:
        for dx, dy in ((1.6, -1.6), (3.0, -1.6), (1.6, -0.8), (3.0, -0.8)):
            f.px(*S(dx, dy), eye_w)
        f.px(*S(2.6, -1.0), (20, 14, 26, 255))


def _headwear(f, hw, S, k, P, look, detail):
    sd = detail > 0
    if hw == "sea_crown":
        f.poly([S(-3.4, -2.6), S(-3.4, -5.6), S(-2.2, -4.0), S(-0.8, -7.4), S(0.6, -4.2), S(2.0, -7.0), S(3.0, -4.0), S(3.8, -5.8), S(3.6, -2.4)], P.accent, shade2=sd)
        f.px(*S(-0.6, -3.6), (90, 230, 230, 255))
    elif hw == "laurel":
        for i in range(7):
            a = math.pi + 0.15 + i * 0.47
            p = S(math.cos(a) * 3.9, math.sin(a) * 4.2 - 0.3)
            f.ellipse(p, 0.9 * k, 0.6 * k, P.green, rot=a)
    elif hw == "winged_helm":
        f.poly([S(-3.8, -0.8), S(-3.4, -3.6), S(0.0, -5.0), S(3.4, -3.8), S(3.8, -1.0), S(0, -1.6)], P.metal, shade2=sd)
        f.poly([S(-3.6, -2.6), S(-7.0, -6.6), S(-6.4, -3.6), S(-7.2, -2.0), S(-3.8, -1.2)], P.white)
    elif hw == "horned_helm":
        f.poly([S(-3.8, -0.6), S(-3.4, -3.6), S(0.0, -5.0), S(3.4, -3.8), S(3.8, -0.6), S(1.0, -1.4)], P.accent, shade2=sd)
        f.poly([S(-1.4, -4.2), S(-3.6, -10.5), S(-2.8, -10.8), S(0.2, -4.6)], P.accent)
        f.poly([S(1.0, -4.4), S(2.4, -10.8), S(3.2, -10.6), S(2.4, -4.0)], P.accent)
    elif hw == "hood_feather":
        f.poly([S(-4.6, 4.0), S(-4.4, -2.4), S(-1.0, -6.0), S(2.8, -4.8), S(4.0, -2.0), S(3.0, -1.6), S(0.6, -2.6), S(-1.6, 0.6), S(-1.6, 4.4)], P.outfit, shade2=sd)
        f.line(S(-1.0, -5.4), S(-4.6, -8.6), (200, 40, 40, 255))
        f.line(S(-1.4, -5.0), S(-5.0, -8.0), (150, 20, 20, 255))
    elif hw == "visor_helm":
        f.ellipse(S(0.2, -0.2), 4.0 * k, 4.4 * k, P.outfit, shade2=sd)
        f.poly([S(0.6, -2.6), S(4.2, -2.0), S(4.0, 2.8), S(1.6, 3.6), S(0.4, 1.0)], P.accent, shade2=sd)
        f.line(S(1.0, -1.0), S(3.8, -1.0), (120, 250, 255, 255))
    elif hw == "circlet":
        f.line(S(-3.4, -2.0), S(3.6, -2.4), P.accent["base"])
        f.px(*S(1.6, -2.4), (210, 90, 255, 255))
    elif hw == "dream_hood":
        f.poly([S(-4.8, 5.0), S(-4.6, -2.6), S(-0.8, -6.4), S(3.6, -4.4), S(4.8, -0.4), S(4.6, 4.0), S(2.8, 4.6), S(1.0, 0.0), S(-1.6, 4.6)], P.outfit, shade2=sd)
        f.ellipse(S(2.4, 0.4), 1.8 * k, 2.6 * k, P.black, flat=True)
    elif hw == "cap":
        f.poly([S(-3.8, -1.0), S(-3.2, -3.8), S(0.2, -5.0), S(3.2, -3.8), S(3.6, -2.0)], P.red, shade2=sd)
        f.poly([S(2.0, -2.4), S(6.0, -2.0), S(6.0, -1.2), S(2.4, -1.2)], P.red)
    elif hw == "tiara":
        f.poly([S(-2.0, -3.4), S(-1.4, -5.6), S(-0.4, -4.0), S(0.6, -6.4), S(1.6, -4.0), S(2.6, -5.4), S(3.0, -3.0)], P.accent)
        f.px(*S(0.6, -4.4), (80, 200, 255, 255))
    elif hw == "headband":
        f.poly([S(-3.8, -1.6), S(3.6, -2.4), S(3.7, -1.2), S(-3.9, -0.4)], P.red)
        f.poly([S(-3.8, -1.2), S(-7.0, 0.2), S(-6.6, 1.2), S(-3.8, 0.0)], P.red)
    elif hw == "top_hat":
        f.poly([S(-5.0, -2.6), S(5.0, -3.0), S(5.0, -2.0), S(-5.0, -1.6)], P.black)
        f.poly([S(-3.0, -2.6), S(-3.0, -10.0), S(3.0, -10.4), S(3.2, -2.8)], P.black, shade2=sd)
        f.line(S(-2.8, -4.0), S(3.0, -4.2), (190, 30, 30, 255))


def _face(f, S, k, P, look, body, detail, ex, hw):
    eyes = look.get("eyes", "normal")
    ink = (22, 12, 24, 255)
    if hw == "visor_helm":
        return
    if hw == "dream_hood":
        f.px(*S(1.6, -0.4), (200, 180, 255, 255))
        f.px(*S(3.0, -0.4), (200, 180, 255, 255))
        return
    ko = ex.get("ko") or ex.get("dizzy")
    skin_dk = P.skin["dk2"]
    if detail == 0:
        ex_y = -0.6
        if eyes == "glow":
            f.px(*S(2.4, ex_y), (255, 250, 190, 255))
        elif eyes == "mask":
            f.line(S(0.5, ex_y - 0.6), S(3.4, ex_y - 0.8), (235, 235, 240, 255))
            f.px(*S(2.4, ex_y), ink)
        elif ko:
            f.px(*S(2.4, ex_y), ink)
            f.px(*S(1.6, ex_y - 1), ink)
        else:
            f.px(*S(2.4, ex_y), ink)
            f.px(*S(2.4, ex_y - 1.2), mix(P.hair["dk2"], ink, 0.5))  # brow
            if body not in ("cat", "dog"):
                f.px(*S(1.4, ex_y - 1.2), mix(P.hair["dk2"], ink, 0.5))
        if eyes == "goggles":
            f.px(*S(0.0, -3.0), (120, 230, 255, 255))
            f.px(*S(1.6, -3.0), (120, 230, 255, 255))
        mouth = S(2.4, 2.4) if body not in ("cat", "dog") else S(3.6, 2.2)
        f.px(*mouth, skin_dk if not ex.get("laugh") else (90, 20, 30, 255))
        if look.get("markings") == "red_tattoo":
            f.line(S(1.6, -3.0), S(2.2, 2.0), (170, 20, 20, 255))
        if body == "cat":
            f.px(*S(4.0, 1.0), ink)
        if body == "dog":
            f.px(*S(5.4, 0.4), ink)
        return
    # ---- portrait-level face (head ~26 px tall): explicit pixel placement
    portrait_face(f, S(0, 0), k, P, look, body, ex)


def portrait_face(f, c, k, P, look, body, ex):
    cx, cy = int(round(c[0])), int(round(c[1]))
    ink = (22, 12, 24, 255)
    white = (238, 234, 226, 255)
    sk = P.skin
    eyes = look.get("eyes", "normal")
    hair_dark = P.hair["dk2"] if look.get("hair_style", "none") != "none" else sk["out"]
    brow = mix(hair_dark, ink, 0.35)
    iris = (70, 96, 150, 255) if eyes != "glow" else (255, 236, 140, 255)
    def px(x, y, col):
        f.px(cx + x - f.ox + 0.5 - 0.5, cy + y - f.oy + 0.5 - 0.5, col) if False else f.details.append((cx + x - f.ox, cy + y - f.oy, col))
    if body in ("cat", "dog"):
        # muzzle-forward animal face
        for x in range(0, 5):
            px(x, -1, white if x < 4 else ink)
        px(3, -1, ink); px(2, -1, iris)
        for x in range(-1, 5):
            px(x, -3 + (x > 2), brow)
        for x in range(7, 9):
            px(x, -1, white); px(8, -1, ink)
        mouth_y = 4 if body == "cat" else 3
        for x in range(4, 10):
            px(x, mouth_y, ink)
        if body == "cat":
            for j in range(3):
                for i in range(7):
                    px(9 + i, 1 + j * 2 - (i // 3), ink)
        if look.get("markings") == "fangs":
            px(6, mouth_y + 1, white)
        return
    # brows: two pixels thick, inner ends low (intense look)
    for i, x in enumerate(range(-2, 5)):
        y = -6 + (1 if x >= 3 else 0)
        px(x, y, brow); px(x, y + 1, brow)
    for x in range(7, 10):
        px(x, -5, brow); px(x, -4, brow)
    if eyes == "mask":
        for y in range(-5, 1):
            for x in range(-4, 11):
                px(x, y, (228, 228, 234, 255))
        for x in range(0, 4):
            px(x, -2, ink)
        for x in range(7, 9):
            px(x, -2, ink)
    else:
        # near eye: lash line, white, iris with highlight, lower lid
        for x in range(-1, 5):
            px(x, -3, ink)
        for x in range(0, 4):
            px(x, -2, white)
        px(2, -2, iris); px(3, -2, ink); px(2, -1, iris); px(3, -1, ink)
        px(2, -2, (255, 255, 255, 255) if eyes != "glow" else (255, 250, 200, 255))
        for x in range(0, 4):
            px(x, -1, sk["dk"]) if x < 2 else None
        # far eye (partly hidden by the nose)
        for x in range(7, 10):
            px(x, -3, ink)
        px(7, -2, white); px(8, -2, ink)
        if eyes == "glow":
            for x in range(0, 4):
                px(x, -2, (255, 245, 170, 255))
            px(7, -2, (255, 245, 170, 255)); px(8, -2, (255, 245, 170, 255))
    # nose: bridge shadow, tip, cast shadow underneath
    for y in range(-2, 4):
        px(5 + (y > 0), y, sk["dk"])
    px(9, 3, sk["dk2"]); px(10, 3, sk["dk2"]); px(8, 4, sk["dk2"]); px(9, 4, sk["dk"])
    px(10, 1, sk["lt"]); px(10, 2, sk["lt"])
    # cheekbone light
    for x in range(-1, 3):
        px(x, 1, sk["lt"])
    px(0, 2, sk["lt2"])
    # mouth
    laugh = ex.get("laugh")
    for x in range(2, 9):
        px(x, 7, (110, 36, 44, 255) if laugh else mix(sk["dk2"], ink, 0.5))
    px(1, 6, sk["dk2"]); px(9, 6, sk["dk2"])
    for x in range(3, 8):
        px(x, 8, sk["lt"])
    if look.get("markings") == "fangs":
        px(3, 8, white); px(6, 8, white)
    if look.get("markings") == "red_tattoo":
        for y in range(-9, 9):
            px(3 + (y > 0) - (y < -4), y, (176, 22, 22, 255))
    if look.get("beard") == "stubble":
        for y in range(5, 12):
            for x in range(-4, 10):
                if (x * 3 + y * 5) % 4 == 0:
                    px(x, y, mix(sk["dk"], P.beard["dk"], 0.6))
    if eyes == "goggles":
        for gx in (-1, 6):
            for x in range(gx, gx + 4):
                px(x, -8, (60, 60, 70, 255)); px(x, -7, (120, 230, 255, 255)); px(x, -6, (60, 60, 70, 255))


def _held(f, held, hand, wa, P, data, back=False):
    """Weapon/item in the hand, pointing along angle wa (screen radians)."""
    d = (math.cos(wa), math.sin(wa))
    n = (-d[1], d[0])
    def at(t, s=0.0):
        return (hand[0] + d[0] * t + n[0] * s, hand[1] + d[1] * t + n[1] * s)
    wc = ramp(data["weapon_color"])
    if held == "trident":
        f.capsule(at(-6), at(9), 0.6, P.gold)
        for s in (-1.8, 0, 1.8):
            f.poly([at(8.5, s - 0.6), at(12.5, s), at(8.5, s + 0.6)], wc)
        f.capsule(at(8.4, -2), at(8.4, 2), 0.6, P.gold)
    elif held == "bolt":
        f.poly([at(-1, -0.8), at(4, -1.6), at(3.4, -0.2), at(9, -1.0), at(2.4, 1.6), at(3.0, 0.4), at(-1, 1.2)], ramp(hexc("ffe14a")))
    elif held == "hammer":
        f.capsule(at(-1), at(6), 0.7, P.wood)
        f.poly([at(5.2, -2.6), at(9.2, -2.6), at(9.2, 2.6), at(5.2, 2.6)], P.metal, shade2=True)
    elif held == "dagger":
        f.poly([at(0.5, -0.9), at(6.5, 0), at(0.5, 0.9)], wc)
        f.capsule(at(0.4, -1.8), at(0.4, 1.8), 0.5, P.gold)
    elif held == "bow":
        for i in range(9):
            a = -1.1 + i * 0.275
            p = (hand[0] + math.cos(a) * 1.0 - 1.0, hand[1] + math.sin(a) * 6.5)
            f.ellipse(p, 0.8, 0.8, P.wood)
        f.line((hand[0] - 1.4, hand[1] - 6.2), (hand[0] - 1.4, hand[1] + 6.2), (230, 225, 210, 255))
    elif held == "blade_chain":
        f.poly([at(0.5, -0.8), at(5, -1.8), at(7, 0), at(5, 1.6), at(0.5, 0.8)], wc)
        for t in (-1.5, -3.0, -4.5):
            f.px(*at(t, 0.8), (150, 150, 160, 255))
    elif held == "book":
        f.poly([at(-0.5, -2.0), at(3.5, -2.0), at(3.5, 2.0), at(-0.5, 2.0)], ramp(hexc("5b1c7a")))
        f.px(*at(1.5, 0), (255, 210, 90, 255))
    elif held == "sand":
        f.ellipse(at(2.2), 1.8, 1.8, ramp(hexc("b39ddb")))
        f.px(*at(2.6, -0.6), (255, 245, 255, 255))
    elif held == "cheese_cannon":
        f.poly([at(-1, -1.6), at(6, -1.6), at(6, 1.6), at(-1, 1.6)], ramp(hexc("c0561a")), shade2=True)
        f.poly([at(6, -1.2), at(8.4, 0), at(6, 1.2)], ramp(hexc("f3c34a")))
    elif held == "bubble_wand":
        f.capsule(at(0), at(5), 0.5, P.wood)
        f.ellipse(at(6.6), 1.6, 1.6, ramp(hexc("9be7ff")))
    elif held == "sword":
        f.capsule(at(-0.6, -1.8), at(-0.6, 1.8), 0.6, P.gold)
        f.poly([at(0.4, -0.8), at(9.6, -0.6), at(11, 0), at(9.6, 0.6), at(0.4, 0.8)], P.white)
    elif held == "flask":
        f.poly([at(0.4, -0.6), at(1.8, -0.6), at(3.6, 1.8), at(-1.4, 1.8)], ramp(hexc("e8508a")))
    elif held == "axe_bass":
        f.capsule(at(-3), at(8), 0.6, P.wood)
        f.poly([at(-3, -2.8), at(1, -1.6), at(1.4, 2.8), at(-3.6, 3.6), at(-5, 0.4)], ramp(hexc("b31b1b")), shade2=True)
    elif held == "boulder":
        f.ellipse(at(1.0, -2.6), 3.6, 3.2, ramp(hexc("7d6a5c")), shade2=True)
    elif held == "razor":
        f.ellipse(at(2.4), 2.4, 2.4, P.metal)
        f.px(*at(2.4), (40, 40, 50, 255))
    elif held == "cleaver":
        f.capsule(at(-1), at(2), 0.7, P.wood)
        f.poly([at(2, -1.0), at(6.6, -1.0), at(6.6, 3.0), at(2, 3.0)], P.metal, shade2=True)


# ----------------------------------------------------------------------------- frames, sheets, portraits

def render_frame(data, anim, i):
    look = data["look"]
    b = Body(look.get("body", "human"))
    s, wa, ex = pose(b, anim, i, data["victory"], data["idle"])
    if ex["rotate"] or ex["shift"] != (0.0, 0.0):
        s = transform(s, ex["rotate"], ex["rot_c"], ex["shift"])
        if ex["rotate"]:
            ang = ex["rotate"]
            s["up"] = rot(s["up"], ang)
            s["perp"] = rot(s["perp"], ang)
            s["lean"] = s["lean"] + ang
            if wa is not None:
                wa += ang
    f = Fig(FW, FH, OX, OY)
    draw_fighter(f, data, s, wa, ex, b)
    return f.render()


def sheet(data):
    frames = []
    for anim, n in ANIMS:
        for i in range(n):
            frames.append(render_frame(data, anim, i))
    rows = math.ceil(len(frames) / COLS)
    out = np.zeros((rows * FH, COLS * FW, 4), dtype=np.uint8)
    for idx, fr in enumerate(frames):
        r, c = divmod(idx, COLS)
        out[r * FH:(r + 1) * FH, c * FW:(c + 1) * FW] = fr
    return out


def portrait(data, size=64):
    look = data["look"]
    P = Palettes(look, data["theme"])
    x = EXTRA.get(data["id"], {})
    body = look.get("body", "human")
    f = Fig(size, size, 0, 0)
    f.form_default = True
    th = ramp(data["theme"])
    # background: dark panel with a diagonal theme-colour light
    bg = np.zeros((size, size, 4), dtype=np.uint8)
    for yy in range(size):
        for xx in range(size):
            band = ((xx + yy * 0.6) // 6) % 2
            base = mix(th["out"], (10, 8, 16, 255), 0.55)
            if xx + yy > size * 0.9:
                base = mix(th["dk2"], (10, 8, 16, 255), 0.35 + 0.1 * band)
            bg[yy, xx] = base
    hx, hy = size * 0.47, size * 0.43
    rx, ry = 11.2, 12.8
    k = rx / 3.6
    # shoulders / torso bust
    sh_pal = P.skin if x.get("bare_chest") or (x.get("bare_arms") and body == "big") else P.outfit
    if body == "fish":
        sh_pal = P.skin
    f.poly([(2, size), (6, hy + 20), (18, hy + 15), (40, hy + 15), (size - 4, hy + 21), (size - 1, size)], sh_pal, shade2=True)
    if x.get("pauldrons") or x.get("armor"):
        f.ellipse((9, hy + 22), 9, 6, P.accent if x.get("armor") else P.metal, shade2=True)
        f.ellipse((size - 8, hy + 23), 8, 6, P.accent if x.get("armor") else P.metal, shade2=True)
    if P.cape:
        f.poly([(0, size), (2, hy + 22), (8, hy + 20), (6, size)], P.cape)
    if x.get("toga"):
        f.poly([(14, hy + 16), (24, hy + 16), (44, size), (30, size)], P.white, shade2=True)
    if look.get("markings") == "stripes":
        pass
    draw_head(f, (hx, hy), rx, ry, look, P, x, body, detail=1)
    img = f.render()
    out = bg.copy()
    blit(out, img, 0, 0)
    if look.get("markings") == "stripes":
        for yy in range(int(hy + 19), size, 5):
            for xx in range(4, size - 2):
                if img[yy, xx, 3] and img[yy, xx][:3].tolist() != list(P.skin["base"][:3]):
                    out[yy, xx] = (30, 24, 30, 255)
    # frame: metallic border
    out[0, :] = out[-1, :] = out[:, 0] = out[:, -1] = (190, 196, 210, 255)
    out[1, 1:-1] = out[1:-1, 1] = (110, 116, 130, 255)
    out[-2, 1:-1] = out[1:-1, -2] = (40, 42, 54, 255)
    return out


def main(root):
    char_dir = os.path.join(root, "resources", "characters")
    out_dir = os.path.join(root, "assets", "characters")
    prev_dir = os.path.join(root, "tools", "pixel_art", "_preview")
    roster = []
    for fn in sorted(os.listdir(char_dir)):
        if not fn.endswith(".tres"):
            continue
        data = parse_tres(os.path.join(char_dir, fn))
        sh = sheet(data)
        save(os.path.join(out_dir, data["id"] + "_sheet.png"), sh)
        pt = portrait(data)
        save(os.path.join(out_dir, data["id"] + "_portrait.png"), pt)
        roster.append((data["id"], sh, pt))
        print("fighter", data["id"])
    # review sheets (not shipped)
    for cid, sh, pt in roster:
        preview(os.path.join(prev_dir, cid + "_sheet.png"), sh, 3)
    strip = np.zeros((64, 64 * len(roster), 4), dtype=np.uint8)
    for i, (cid, sh, pt) in enumerate(roster):
        strip[:, i * 64:(i + 1) * 64] = pt
    preview(os.path.join(prev_dir, "portraits.png"), strip, 3)
    lineup = np.zeros((FH, FW * len(roster), 4), dtype=np.uint8)
    for i, (cid, sh, pt) in enumerate(roster):
        lineup[:, i * FW:(i + 1) * FW] = sh[0:FH, 0:FW]
    preview(os.path.join(prev_dir, "lineup.png"), lineup, 4)


if __name__ == "__main__":
    import sys
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", ".."))
