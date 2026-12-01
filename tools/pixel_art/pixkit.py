"""
pixkit - tiny pixel-art toolkit used to author Chaos Ballistics' sprites.

Art is built from *parts* (capsules, ellipses, polygons) painted into a label
buffer at 1:1 pixel resolution. Shading is then done the way a pixel artist
would: every part gets a hue-shifted 5-colour ramp, a light source from the
upper-left gives 1px highlights on top/left edges and shadows on bottom/right
edges, big parts get a second shadow band, and the silhouette receives a
selective dark outline. Small details (eyes, buckles, gems) are placed pixel
by pixel afterwards. Nothing is drawn smooth and down-sampled.
"""
import colorsys
import math
import os

import numpy as np
from PIL import Image

INK = (18, 10, 26, 255)


# ----------------------------------------------------------------------------- colour

def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def from_godot(r, g, b, a=1.0):
    return (int(round(r * 255)), int(round(g * 255)), int(round(b * 255)), int(round(a * 255)))


def _hsv(c):
    return colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)


def _rgb(h, s, v, a=255):
    r, g, b = colorsys.hsv_to_rgb(h % 1.0, max(0, min(1, s)), max(0, min(1, v)))
    return (int(r * 255), int(g * 255), int(b * 255), a)


def _hue_toward(h, target, amt):
    d = ((target - h + 0.5) % 1.0) - 0.5
    return h + d * amt


def ramp(base):
    """Hue-shifted ramp: shadows drift to blue/purple, lights drift to warm yellow."""
    h, s, v = _hsv(base)
    grey = s < 0.08
    def dark(k):
        hh = h if grey else _hue_toward(h, 0.72, 0.18 * k)
        return _rgb(hh, s * (1 + 0.15 * k) if not grey else 0.12 * k, v * (1 - 0.22 * k))
    def light(k):
        hh = h if grey else _hue_toward(h, 0.13, 0.12 * k)
        return _rgb(hh, s * (1 - 0.18 * k), v + (1 - v) * 0.35 * k + 0.06 * k)
    return {"out": dark(3.2), "dk2": dark(2.0), "dk": dark(1.0), "base": tuple(base[:3]) + (255,),
            "lt": light(1.0), "lt2": light(2.0)}


def mix(a, b, t):
    return tuple(int(int(a[i]) + (int(b[i]) - int(a[i])) * t) for i in range(3)) + (255,)


# ----------------------------------------------------------------------------- figure

class Fig:
    """A label buffer of parts that is shaded into real pixel art by render()."""

    def __init__(self, w, h, ox=0.0, oy=0.0):
        self.w, self.h = w, h
        self.ox, self.oy = ox, oy
        self.lab = np.full((h, w), -1, dtype=np.int32)
        self.parts = []       # list of dict(pal, shade2, flat)
        ys, xs = np.mgrid[0:h, 0:w]
        self.X = xs + 0.5 - ox
        self.Y = ys + 0.5 - oy
        self.details = []     # (x, y, rgba) in figure coords
        self.glow = []
        self.form_default = False   # portraits turn this on: shade2 parts get volume shading

    def _paint(self, mask, pal, shade2=False, flat=False, outline=True, form=None):
        pid = len(self.parts)
        if form is None:
            form = self.form_default and shade2
        self.parts.append({"pal": pal, "shade2": shade2, "flat": flat, "outline": outline, "form": form})
        self.lab[mask] = pid
        return pid

    # shapes (figure coords: origin at (ox, oy), y down)
    def capsule(self, a, b, r, pal, **kw):
        ax, ay = a
        bx, by = b
        dx, dy = bx - ax, by - ay
        L2 = dx * dx + dy * dy
        if L2 < 1e-6:
            t = np.zeros_like(self.X)
        else:
            t = np.clip(((self.X - ax) * dx + (self.Y - ay) * dy) / L2, 0, 1)
        px = ax + t * dx - self.X
        py = ay + t * dy - self.Y
        return self._paint(px * px + py * py <= r * r, pal, **kw)

    def taper(self, a, b, r0, r1, pal, **kw):
        ax, ay = a
        bx, by = b
        dx, dy = bx - ax, by - ay
        L2 = max(dx * dx + dy * dy, 1e-6)
        t = np.clip(((self.X - ax) * dx + (self.Y - ay) * dy) / L2, 0, 1)
        px = ax + t * dx - self.X
        py = ay + t * dy - self.Y
        r = r0 + (r1 - r0) * t
        return self._paint(px * px + py * py <= r * r, pal, **kw)

    def ellipse(self, c, rx, ry, pal, rot=0.0, **kw):
        cx, cy = c
        x = self.X - cx
        y = self.Y - cy
        if rot:
            cs, sn = math.cos(rot), math.sin(rot)
            x, y = x * cs + y * sn, -x * sn + y * cs
        return self._paint((x / rx) ** 2 + (y / ry) ** 2 <= 1.0, pal, **kw)

    def poly(self, pts, pal, **kw):
        return self._paint(poly_mask(self.X, self.Y, pts), pal, **kw)

    def rect(self, x, y, w, h, pal, **kw):
        m = (self.X >= x) & (self.X < x + w) & (self.Y >= y) & (self.Y < y + h)
        return self._paint(m, pal, **kw)

    def erase(self, mask_fn):
        self.lab[mask_fn(self.X, self.Y)] = -1

    def px(self, x, y, c):
        self.details.append((x, y, c))

    def line(self, a, b, c):
        for x, y in bresenham(round(a[0]), round(a[1]), round(b[0]), round(b[1])):
            self.details.append((x, y, c))

    # rendering
    def render(self, outline=INK, light=True):
        lab = self.lab
        h, w = lab.shape
        out = np.zeros((h, w, 4), dtype=np.uint8)
        pad = np.pad(lab, 2, constant_values=-1)
        def nb(dy, dx):
            return pad[2 + dy:2 + dy + h, 2 + dx:2 + dx + w]
        up, dn, lf, rt = nb(-1, 0), nb(1, 0), nb(0, -1), nb(0, 1)
        dn2, rt2 = nb(2, 0), nb(0, 2)
        for pid, part in enumerate(self.parts):
            m = lab == pid
            if not m.any():
                continue
            pal = part["pal"]
            out[m] = pal["base"]
            if part["flat"] or not light:
                continue
            if part.get("form"):
                _form_shade(out, m, pal, up, lf, dn, rt, pid)
                continue
            if part["shade2"]:
                d2 = m & ((dn2 != pid) | (rt2 != pid))
                out[d2] = pal["dk"]
            lt = m & ((up != pid) | (lf != pid))
            dk = m & ((dn != pid) | (rt != pid))
            out[lt] = pal["lt"]
            out[dk & ~lt] = pal["dk"]
            out[dk & lt] = pal["base"]
            corner = m & (dn != pid) & (rt != pid)
            out[corner] = pal["dk2"]
        # selective outline: empty pixels touching a part get that part's darkest tone
        if outline is not None:
            empty = lab == -1
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                n = nb(dy, dx)
                touch = empty & (n >= 0) & (out[..., 3] == 0)
                if not touch.any():
                    continue
                ids = n[touch]
                cols = np.array([self.parts[i]["pal"]["out"] if self.parts[i]["outline"] else (0, 0, 0, 0) for i in ids], dtype=np.uint8)
                out[touch] = cols
        for x, y, c in self.details:
            ix, iy = int(math.floor(x + self.ox)), int(math.floor(y + self.oy))
            if 0 <= ix < w and 0 <= iy < h:
                out[iy, ix] = c
        return out


_BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def _form_shade(out, m, pal, up, lf, dn, rt, pid):
    """Volume shading for large parts: a dome height-field from the distance to
    the part edge gives a normal; light comes from the upper-left-front.
    The result is banded into the 5-colour ramp, with a 4x4 ordered dither
    only on the transition rows (a classic pixel-art technique)."""
    from scipy import ndimage
    d = ndimage.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1]
    R = max(2.0, float(d.max()))
    hgt = np.sqrt(np.clip(1.0 - (1.0 - np.clip(d / R, 0, 1)) ** 2, 0, 1)) * R
    gy, gx = np.gradient(hgt)
    nz = np.ones_like(hgt)
    nx, ny = -gx, -gy
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    L = np.array([-0.55, -0.65, 0.52])
    L = L / np.linalg.norm(L)
    lit = (nx * L[0] + ny * L[1] + nz * L[2]) / ln
    h, w = m.shape
    th = _BAYER[np.arange(h)[:, None] % 4, np.arange(w)[None, :] % 4]
    v = lit * 4.0 + (th - 0.5) * 0.32
    levels = np.clip(np.floor(v + 0.2), 0, 4).astype(int)
    cols = [pal["dk2"], pal["dk"], pal["base"], pal["lt"], pal["lt2"]]
    for i, c in enumerate(cols):
        sel = m & (levels == i)
        out[sel] = c
    # crisp rim on the shadow side keeps the silhouette readable
    out[m & ((dn != pid) | (rt != pid)) & ~((up != pid) | (lf != pid))] = pal["dk2"]


def poly_mask(X, Y, pts):
    inside = np.zeros(X.shape, dtype=bool)
    n = len(pts)
    for i in range(n):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % n]
        cond = (y0 > Y) != (y1 > Y)
        with np.errstate(divide="ignore", invalid="ignore"):
            xint = x0 + (Y - y0) * (x1 - x0) / (y1 - y0 + 1e-12)
        inside ^= cond & (X < xint)
    return inside


def bresenham(x0, y0, x1, y1):
    pts = []
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        pts.append((x0, y0))
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy
    return pts


# ----------------------------------------------------------------------------- geometry helpers

def ik(root, target, l1, l2, bend):
    """Two-bone IK: returns the middle joint. bend=+1/-1 picks the elbow side."""
    rx, ry = root
    tx, ty = target
    dx, dy = tx - rx, ty - ry
    d = max(1e-4, math.hypot(dx, dy))
    d_cl = min(d, l1 + l2 - 1e-3)
    a = (l1 * l1 - l2 * l2 + d_cl * d_cl) / (2 * d_cl)
    hgt = math.sqrt(max(0.0, l1 * l1 - a * a))
    ux, uy = dx / d, dy / d
    mx, my = rx + ux * a, ry + uy * a
    return (mx - uy * hgt * bend, my + ux * hgt * bend)


def reach(root, target, length):
    """Point at most `length` from root toward target."""
    dx, dy = target[0] - root[0], target[1] - root[1]
    d = math.hypot(dx, dy)
    if d <= length or d < 1e-6:
        return target
    return (root[0] + dx / d * length, root[1] + dy / d * length)


def rot(p, ang, c=(0.0, 0.0)):
    cs, sn = math.cos(ang), math.sin(ang)
    x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * cs - y * sn, c[1] + x * sn + y * cs)


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


# ----------------------------------------------------------------------------- output

def save(path, rgba):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(np.ascontiguousarray(rgba), "RGBA").save(path, optimize=True)


def preview(path, rgba, scale=4, bg=(40, 36, 52)):
    """Enlarged copy (nearest neighbour) on a dark background for reviewing art."""
    img = Image.fromarray(np.ascontiguousarray(rgba), "RGBA")
    back = Image.new("RGBA", img.size, bg + (255,))
    back.alpha_composite(img)
    back = back.resize((img.width * scale, img.height * scale), Image.NEAREST)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    back.save(path)


def blit(dst, src, x, y):
    """Alpha-blit src (h,w,4) into dst at (x, y), clipping at the borders."""
    h, w = src.shape[:2]
    H, W = dst.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(W, x + w), min(H, y + h)
    if x1 <= x0 or y1 <= y0:
        return
    s = src[y0 - y:y1 - y, x0 - x:x1 - x].astype(np.float32)
    d = dst[y0:y1, x0:x1].astype(np.float32)
    a = s[..., 3:4] / 255.0
    d[..., :3] = s[..., :3] * a + d[..., :3] * (1 - a)
    d[..., 3:4] = np.maximum(d[..., 3:4], s[..., 3:4])
    dst[y0:y1, x0:x1] = d.astype(np.uint8)
