"""Paints the character textures (faces, hair, skin, outfit fabrics and cloth folds) into
assets/characters/textures/. Original work, drawn from simple shapes and noise: colours
and patterns follow the character references, but no photo is used.

Run with the system Python (needs Pillow and numpy), before make_characters.py:
    python3 tools/blender/paint_outfits.py

Texture conventions (make_characters.py maps the UVs to match):
  face_*   1024 px, wraps once around the head: u = 0.5 at the front, v = 0 at the top.
           Painted in a 256-unit design space (the face sits around x 98-158, y 104-200),
           at 2x supersampling. Above each style's hairline the scalp is painted as hair.
  hair_*   strands along v: v = 0 at the root of a clump, 1 at its tip (the cap uses it too).
  skin_*   tiles in metres over the body's bare skin: soft warm and cool blotches, pores.
  *_wrap   wraps once around the torso: u = 0.5 at the front centre, v = 0 at the
           shoulders, 1 at the hem.
  folds_*  grey multipliers on the second UV set (UV2): 0.8 is neutral (the toon shader
           multiplies by fold_gain = 1.25), darker in creases, lighter on the ridges.
           Tops: torso v 0-0.7 (or 0-0.4 plus a skirt 0.4-0.7 for a panjabi), sleeves
           v 0.75-1. Bottoms: pelvis v 0-0.3, legs 0.3-1 (inner leg at u = 0.25 on both
           legs), or one wrap for a lungi. u = 0.5 at the front.
  others   tile in both directions (fabric), mapped in metres.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "characters", "textures")
FONT = os.path.join(ROOT, "assets", "fonts", "BebasNeue-Regular.ttf")
rng = np.random.default_rng(11)

# Hairline per hair style, degrees of elevation on the head (front, side, back). The same
# table is in make_characters.py (the hair cap is cut there).
HAIRLINES = {"messy": (18, -2, -38), "short": (22, 4, -30), "spiky": (20, 0, -34), "receding": (48, -4, -26)}
FOLD_NEUTRAL = 0.8


def rgb(c):
    return tuple(int(round(v * 255)) for v in c)


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    img.convert("RGB").save(os.path.join(OUT, name + ".png"))
    print("wrote", name)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def fabric_noise(img, amount=0.06, streak=0.0):
    """Fine weave noise (tileable: per-pixel noise has no seams)."""
    a = np.asarray(img).astype(np.float32)
    h, w = a.shape[:2]
    n = rng.normal(0.0, amount, (h, w, 1))
    if streak > 0.0:
        rows = rng.normal(0.0, streak, (h, 1, 1))
        cols = rng.normal(0.0, streak, (1, w, 1))
        n = n + rows + cols
    a = np.clip(a * (1.0 + n), 0, 255)
    return Image.fromarray(a.astype(np.uint8))


def value_noise(w, h, cells_x, cells_y, r):
    """Smooth noise in -1..1 that tiles in both directions."""
    g = r.random((cells_y, cells_x)).astype(np.float32)
    tiled = np.tile(g, (3, 3))
    im = Image.fromarray((tiled * 255).astype(np.uint8)).resize((w * 3, h * 3), Image.BICUBIC)
    a = np.asarray(im, np.float32)[h:2 * h, w:2 * w] / 255.0
    return (a - a.mean()) * 2.0


def fbm(w, h, octaves, r):
    """Sum of value noise layers: octaves = [(cells across, weight)], tileable."""
    out = np.zeros((h, w), np.float32)
    for cells, weight in octaves:
        out += value_noise(w, h, cells, max(1, int(round(cells * h / w))), r) * weight
    return out


def plaid(size, base, bands, lines, pitch):
    """Tileable plaid: `bands` = [(colour, offset, width)] crossing both ways
    (mixed where they cross), `lines` = thin lines. Units: fraction of pitch."""
    img = np.zeros((size, size, 3), np.float32)
    img[:] = np.array(base, np.float32)
    t = (np.arange(size) / size * (1.0 / pitch)) % 1.0
    for colour, off, width in bands + lines:
        hit = ((t - off) % 1.0) < width
        c = np.array(colour, np.float32)
        img[hit, :, :] = img[hit, :, :] * 0.45 + c * 0.55
        img[:, hit, :] = img[:, hit, :] * 0.45 + c * 0.55
    return fabric_noise(Image.fromarray((img * 255).astype(np.uint8)), 0.05, 0.02)


def plain(size, colour, amount=0.07, streak=0.03):
    return fabric_noise(Image.new("RGB", (size, size), rgb(colour)), amount, streak)


# --- Supersampled painting --------------------------------------------------------

class Canvas:
    """A float RGB picture painted in a design space `units` wide (y down), rendered at
    `px` x `px` with `ss` x supersampling. Shapes are drawn as soft masks."""

    def __init__(self, px, units, base, ss=2):
        self.px = px
        self.n = px * ss
        self.k = self.n / units
        self.a = np.empty((self.n, self.n, 3), np.float32)
        self.a[:] = np.array(base, np.float32)

    def P(self, x, y):
        return (x * self.k, y * self.k)

    def mask(self, shape, blur=0.0):
        m = Image.new("L", (self.n, self.n), 0)
        shape(ImageDraw.Draw(m), self)
        if blur > 0.0:
            m = m.filter(ImageFilter.GaussianBlur(blur * self.k))
        return np.asarray(m, np.float32)[..., None] / 255.0

    def mix(self, m, colour, alpha=1.0):
        self.a += (np.array(colour, np.float32) - self.a) * (m * alpha)

    def mul(self, m, f):
        self.a *= 1.0 + (np.array(f, np.float32) - 1.0) * m

    def light(self, m, amount):
        self.a += (1.0 - self.a) * (m * amount)

    def image(self):
        img = Image.fromarray((np.clip(self.a, 0.0, 1.0) * 255).astype(np.uint8))
        return img.resize((self.px, self.px), Image.LANCZOS)


def ell(x, y, rx, ry):
    return lambda d, c: d.ellipse([*c.P(x - rx, y - ry), *c.P(x + rx, y + ry)], fill=255)


def poly(pts):
    return lambda d, c: d.polygon([c.P(x, y) for x, y in pts], fill=255)


def line(pts, w):
    return lambda d, c: d.line([c.P(x, y) for x, y in pts], fill=255,
                               width=max(1, int(round(w * c.k))), joint="curve")


def shapes(*fns):
    def draw(d, c):
        for f in fns:
            f(d, c)
    return draw


def bez(p0, p1, p2, n=28):
    """Quadratic Bezier through p0 (start), p1 (control), p2 (end)."""
    out = []
    for t in np.linspace(0.0, 1.0, n):
        out.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
                    (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]))
    return out


def ribbon(pts, widths):
    """A stroke whose width changes along it (widths per point)."""
    left, right = [], []
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        x0, y0 = pts[max(i - 1, 0)]
        x1, y1 = pts[min(i + 1, n - 1)]
        tx, ty = x1 - x0, y1 - y0
        ln = math.hypot(tx, ty) or 1.0
        nx, ny = -ty / ln, tx / ln
        w = widths[i] * 0.5
        left.append((x + nx * w, y + ny * w))
        right.append((x - nx * w, y - ny * w))
    return poly(left + right[::-1])


def profile(n, *stops):
    """Widths along a stroke: stops = [(t, width)] interpolated linearly."""
    ts = [s[0] for s in stops]
    ws = [s[1] for s in stops]
    return [float(np.interp(t, ts, ws)) for t in np.linspace(0.0, 1.0, n)]


def darker(c, f):
    return tuple(v * f for v in c)


def mixc(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


# --- Faces -------------------------------------------------------------------------

def hair_mask(c, style, r):
    """1 where the scalp is under hair (above the hairline), soft and a little ragged."""
    front, side, back = HAIRLINES[style]
    n = c.n
    u = (np.arange(n) + 0.5) / n
    v = (np.arange(n) + 0.5) / n
    az = (u[None, :] - 0.5) * math.tau
    elev = 90.0 - v[:, None] * 180.0
    fwd = np.cos(az)
    hl = side + (front - side) * np.maximum(fwd, 0) ** 1.5 + (back - side) * np.maximum(-fwd, 0) ** 1.2
    jag = fbm(n, n, [(48, 1.0), (140, 0.5)], r) * 1.6
    m = smoothstep(hl - 4.0, hl + 0.5, elev + jag)
    if style != "receding":
        # Short sideburns in front of the ears.
        deg = np.degrees(np.abs(az))
        burn = smoothstep(62, 70, deg) * (1 - smoothstep(84, 92, deg)) * smoothstep(hl - 13, hl - 9, elev + jag)
        m = np.maximum(m, burn * 0.9)
    return m[..., None]


def paint_eye(c, s, cx, iris, lash, open_=1.0):
    """One eye at the side s (-1 or 1): lid crease, almond, iris, pupil, catchlights, lashes."""
    ex, ey = cx + s * 15.8, 136.6
    x_in, x_out = ex - s * 7.5, ex + s * 8.2
    y_in, y_out = 137.4, 136.0
    top = bez((x_in, y_in), (ex - s * 1.6, ey - 8.8 * open_), (x_out, y_out))
    bot = bez((x_out, y_out), (ex + s * 0.8, ey + 5.6), (x_in, y_in))
    almond = poly(top + bot)
    # Socket shade, the crease above the lid, and a soft shade under the eye.
    c.mul(c.mask(ell(ex - s * 0.5, ey - 2.0, 11.5, 7.5), 3.2), 0.93)
    c.mul(c.mask(ell(cx + s * 7.5, ey - 1.0, 3.2, 5.0), 2.0), 0.88)
    crease = bez((x_in + s * 0.6, y_in - 3.4), (ex - s * 1.2, ey - 10.6 * open_), (x_out - s * 0.4, y_out - 2.6))
    c.mul(c.mask(line(crease, 1.0), 0.9), 0.84)
    c.light(c.mask(ell(ex + s * 1.0, ey - 10.0, 7.0, 2.2), 1.6), 0.05)
    c.mul(c.mask(line(bez((x_in, y_in + 2.2), (ex, ey + 7.5), (x_out, y_out + 1.6)), 1.4), 1.4), 0.9)
    # Eye white, shaded under the upper lid and toward the corners.
    m_eye = c.mask(almond)
    c.mix(m_eye, (0.9, 0.87, 0.82))
    c.mul(m_eye * c.mask(line(top, 2.4), 1.0), 0.72)
    c.mul(m_eye * c.mask(ell(x_in, y_in, 2.4, 2.4), 1.0), (0.92, 0.78, 0.76))
    c.mul(m_eye * c.mask(ell(x_out, y_out, 2.4, 2.6), 1.2), 0.86)
    # Iris: dark ring, lighter low on the far side, fine streaks; then the pupil.
    ix, iy = ex + s * 0.3, ey + 0.1
    m_iris = m_eye * c.mask(ell(ix, iy, 4.8, 4.8), 0.15)
    c.mix(m_iris, iris)
    c.mix(m_eye * c.mask(ell(ix + s * 0.4, iy + 1.5, 2.8, 2.2), 1.4), mixc(iris, (0.62, 0.38, 0.18), 0.5), 0.75)
    for k in range(18):
        a = k / 18 * math.tau
        c.mul(m_iris * c.mask(line([(ix + math.cos(a) * 2.0, iy + math.sin(a) * 2.0),
                                    (ix + math.cos(a) * 4.6, iy + math.sin(a) * 4.6)], 0.35), 0.15), 0.86)
    c.mix(m_eye * c.mask(ell(ix, iy, 4.8, 4.8), 0.2) * (1 - c.mask(ell(ix, iy, 4.0, 4.0), 0.4)), darker(iris, 0.45), 0.8)
    c.mix(m_eye * c.mask(ell(ix, iy, 2.0, 2.0), 0.2), (0.03, 0.02, 0.02))
    # The upper lid's shadow across the top of the iris.
    c.mul(m_eye * c.mask(line(top, 3.0), 1.4), 0.78)
    # Catchlights: one large, one small (the same direction in both eyes).
    c.mix(m_eye * c.mask(ell(ix - 1.5, iy - 1.7, 1.25, 1.25), 0.2), (1.0, 0.99, 0.96), 0.95)
    c.mix(m_eye * c.mask(ell(ix + 1.6, iy + 1.4, 0.5, 0.5), 0.15), (1.0, 0.99, 0.96), 0.6)
    # Lash line along the upper lid, heavier at the outer corner, with a small flick.
    c.mix(c.mask(ribbon(top, profile(len(top), (0.0, 0.4), (0.35, 0.95), (0.8, 1.2), (1.0, 0.8))), 0.1), lash, 0.92)
    flick = [(x_out - s * 0.5, y_out - 0.3), (x_out + s * 0.8, y_out - 0.9), (x_out + s * 1.3, y_out - 1.2)]
    c.mix(c.mask(ribbon(flick, [0.7, 0.4, 0.1]), 0.1), lash, 0.7)
    # Lower lash line: thin, soft.
    c.mix(c.mask(ribbon(bot, profile(len(bot), (0.0, 0.7), (0.5, 0.45), (1.0, 0.2))), 0.15), darker(lash, 1.4), 0.55)


def paint_brow(c, s, cx, colour, tilt, r, thick=1.0):
    inner = (cx + s * 6.4, 125.3 + tilt)
    peak = (cx + s * 15.5, 120.6)
    tail = (cx + s * 24.5, 123.6 - tilt * 0.3)
    spine = bez(inner, (peak[0] - s * 1.0, peak[1] - 1.2), tail, 30)
    widths = profile(len(spine), (0.0, 3.3 * thick), (0.45, 2.7 * thick), (1.0, 0.9 * thick))
    c.mix(c.mask(ribbon(spine, widths), 0.7), colour, 0.38)
    # Hair strokes: upward at the inner end, along the brow toward the tail.
    for _ in range(int(90 * thick)):
        t = float(r.random())
        i = min(int(t * (len(spine) - 1)), len(spine) - 2)
        (x0, y0), (x1, y1) = spine[i], spine[i + 1]
        tx, ty = (x1 - x0), (y1 - y0)
        ln = math.hypot(tx, ty) or 1.0
        tx, ty = tx / ln, ty / ln
        nx, ny = -ty, tx
        w = widths[i]
        off = (r.random() - 0.5) * w * 0.9
        px, py = x0 + nx * off, y0 + ny * off
        up = 1.0 - smoothstep(0.0, 0.3, t)
        dx, dy = tx * (1 - up) + 0.25 * s * up, ty * (1 - up) - 0.95 * up - 0.18
        dl = math.hypot(dx, dy)
        L = 1.4 + r.random() * 1.3
        dx, dy = dx / dl * L, dy / dl * L
        c.mix(c.mask(line([(px - dx * 0.5, py - dy * 0.5), (px + dx * 0.5, py + dy * 0.5)], 0.32)),
              darker(colour, 0.8 + r.random() * 0.4), 0.55 + r.random() * 0.4)


def face(skin, hair_col, style, brow=(0.06, 0.045, 0.04), iris=(0.17, 0.095, 0.06), lip=(0.5, 0.26, 0.22),
         brow_tilt=0.0, brow_thick=1.0, smile=0.0, smirk=0.0, teeth=False, moustache=False, age=False,
         blush=0.14, seed=1):
    r = np.random.default_rng(seed)
    c = Canvas(1024, 256, skin, ss=2)
    n = c.n
    cx = 128.0
    lash = darker(brow, 0.55)
    # Skin: soft blotches in brightness and warmth, fine pores.
    c.a *= 1.0 + 0.04 * fbm(n, n, [(5, 0.55), (13, 0.3), (36, 0.15)], r)[..., None]
    c.a += np.array([0.013, 0.003, -0.009], np.float32) * fbm(n, n, [(7, 1.0)], r)[..., None]
    c.a *= 1.0 + r.normal(0.0, 0.011, (n, n, 1)).astype(np.float32)
    yy = (np.arange(n)[:, None] + 0.5) / c.k
    xx = (np.arange(n)[None, :] + 0.5) / c.k
    deg = np.abs(xx - 128.0) / 256.0 * 360.0
    # Form: under the jaw darker, the sides of the face toward the ears warmer and a
    # little darker, the forehead and cheekbones lighter.
    c.mul(smoothstep(194.0, 222.0, yy)[..., None] * np.ones((1, 1, 3)), 0.8)
    c.mul((smoothstep(34, 70, deg) * (1 - smoothstep(110, 150, deg)) * smoothstep(118, 150, yy)
           * (1 - smoothstep(196, 214, yy)))[..., None], (0.95, 0.9, 0.88))
    c.light(c.mask(ell(cx, 109, 21, 8), 6.0), 0.05)
    for s in (-1, 1):
        c.light(c.mask(ell(cx + s * 21.5, 148.5, 7.0, 3.2), 3.0), 0.07)
        c.mul(c.mask(ell(cx + s * 22, 166, 7.0, 9.0), 4.0), 0.95)
        c.mix(c.mask(ell(cx + s * 19.5, 156, 9.0, 6.0), 4.2), (0.78, 0.36, 0.3), blush * (1.0 + smile * 0.4))
    # Nose: shaded sides of the bridge, the lit tip, the wings, the nostrils, and the
    # shadow it casts on the upper lip.
    for s in (-1, 1):
        c.mul(c.mask(line([(cx + s * 3.8, 129.0), (cx + s * 4.6, 141.0), (cx + s * 5.8, 151.0)], 2.6), 2.2), 0.88)
        c.mul(c.mask(line(bez((cx + s * 3.2, 153.0), (cx + s * 7.8, 154.0), (cx + s * 5.6, 159.4)), 0.9), 0.7), 0.82)
        c.mix(c.mask(ell(cx + s * 3.5, 158.0, 2.0, 1.1), 0.55), darker(skin, 0.42), 0.85)
        c.mul(c.mask(ell(cx + s * 6.2, 156.0, 2.6, 2.8), 1.5), (0.94, 0.86, 0.84))
    c.light(c.mask(line([(cx, 132.0), (cx, 147.0)], 1.6), 1.3), 0.06)
    c.light(c.mask(ell(cx - 0.4, 151.8, 2.4, 2.0), 1.3), 0.13)
    c.mix(c.mask(ell(cx, 153.5, 4.2, 3.4), 2.2), (0.72, 0.4, 0.33), 0.08)
    c.mul(c.mask(ell(cx, 161.0, 7.0, 2.4), 1.6), 0.82)
    for s in (-1, 1):
        c.mul(c.mask(line([(cx + s * 1.6, 162.0), (cx + s * 2.3, 176.5)], 0.6), 0.8), 0.93)
    # Eyes and brows.
    for s in (-1, 1):
        paint_eye(c, s, cx, iris, lash, open_=1.0 - smile * 0.12)
        paint_brow(c, s, cx, brow, brow_tilt, r, brow_thick)
    # Mouth: the upper lip with its bow, the fuller lower lip with a highlight, the line
    # between them; a smile lifts the corners (smirk: only the left one).
    my = 179.6
    lift_l = 2.6 * smile + 2.4 * smirk
    lift_r = 2.6 * smile
    wl = 10.5 + 1.2 * smile
    left_c = (cx - wl, my + 0.2 - lift_l)
    right_c = (cx + wl, my + 0.2 - lift_r)
    mouth = bez(left_c, (cx, my + 1.0 + 1.6 * smile), right_c, 30)
    upper = bez(left_c, (cx - 5.0, my - 3.6), (cx, my - 1.8), 14) + bez((cx, my - 1.8), (cx + 5.0, my - 3.6), right_c, 14)
    c.mix(c.mask(poly(upper + mouth[::-1]), 0.35), darker(lip, 0.82), 0.8)
    lower = bez((left_c[0] + 1.6, left_c[1] + 0.4), (cx, my + 7.4 + smile), (right_c[0] - 1.6, right_c[1] + 0.4), 30)
    c.mix(c.mask(poly(mouth + lower[::-1]), 0.55), lip, 0.6)
    c.light(c.mask(ell(cx, my + 2.9 + smile * 0.8, 3.6, 1.0), 0.8), 0.14)
    if teeth:
        upper_t = bez((cx - 7.6, my + 0.6 - smile), (cx, my + 1.8 + smile * 1.4), (cx + 7.6, my + 0.6 - smile), 20)
        lower_t = bez((cx - 6.8, my + 1.6 - smile * 0.6), (cx, my + 3.6 + smile * 1.6), (cx + 6.8, my + 1.6 - smile * 0.6), 20)
        c.mix(c.mask(poly(upper_t + lower_t[::-1]), 0.25), (0.93, 0.9, 0.84), 0.95)
        c.mul(c.mask(line(upper_t, 0.5), 0.25), 0.8)
    c.mix(c.mask(ribbon(mouth, profile(len(mouth), (0.0, 1.0), (0.5, 0.75), (1.0, 1.0))), 0.25),
          darker(lip, 0.32), 0.9)
    for corner, lift in ((left_c, lift_l), (right_c, lift_r)):
        c.mul(c.mask(ell(corner[0], corner[1], 1.1, 1.1), 0.6), 0.72)
        if lift > 1.0:
            s = -1 if corner[0] < cx else 1
            c.mul(c.mask(line(bez((corner[0] + s * 0.6, corner[1] - 2.8), (corner[0] + s * 2.4, corner[1]),
                                  (corner[0] + s * 1.0, corner[1] + 2.6)), 0.6), 0.6), 0.84)
    c.mul(c.mask(ell(cx, my + 8.6, 6.0, 1.5), 1.3), 0.88)
    c.light(c.mask(ell(cx, 193.0, 6.0, 3.4), 2.5), 0.07)
    if age:
        for s in (-1, 1):
            c.mul(c.mask(line(bez((cx + s * 6.4, 157.5), (cx + s * 12.5, 166.0), (cx + s * 13.4, 182.5)), 0.8), 0.9), 0.84)
            for k in range(3):
                y0 = 134.5 + k * 2.1
                c.mul(c.mask(line([(cx + s * 24.0, y0), (cx + s * 27.5, y0 - 1.2 + k * 1.1)], 0.45), 0.4), 0.88)
            c.mul(c.mask(line(bez((cx + s * 9.5, 143.0), (cx + s * 15.0, 145.0), (cx + s * 21.0, 142.5)), 0.5), 0.7), 0.9)
        for k in range(3):
            y0 = 103.0 + k * 5.0
            c.mul(c.mask(line(bez((cx - 15.0, y0 + 0.6), (cx, y0 - 1.6), (cx + 15.0, y0 + 0.6)), 0.55), 0.7), 0.9)
    if moustache:
        band = bez((cx - 17.0, my - 2.0), (cx, my - 10.0), (cx + 17.0, my - 2.0), 30)
        widths = profile(len(band), (0.0, 0.8), (0.3, 4.2), (0.5, 4.8), (0.7, 4.2), (1.0, 0.8))
        c.mix(c.mask(ribbon([(x, y - 1.8) for x, y in band], widths), 0.5), brow, 0.7)
        for _ in range(140):
            t = float(r.random())
            i = min(int(t * (len(band) - 1)), len(band) - 1)
            x, y = band[i]
            s = -1 if x < cx else 1
            y -= 1.8 + (r.random() - 0.5) * widths[i] * 0.9
            L = 1.6 + r.random() * 1.2
            c.mix(c.mask(line([(x, y), (x + s * L * 0.45, y + L)], 0.32)), darker(brow, 0.7 + r.random() * 0.6),
                  0.7)
    # Scalp under the hair, painted as hair so the gaps between clumps stay dark.
    hm = hair_mask(c, style, r)
    streak = fbm(n, n, [(220, 1.0)], r)[..., None]
    tone = np.array(hair_col, np.float32) * (1.0 + 0.18 * streak)
    c.a += (tone - c.a) * hm
    return c.image()


# --- Hair, skin -------------------------------------------------------------------

def hair(colour, grey=0.0, seed=3):
    """Strands along v (root at the top, tip at the bottom), tileable across u."""
    r = np.random.default_rng(seed)
    w, h = 128, 256
    col = np.array(colour, np.float32)
    strands = r.normal(0.0, 1.0, (w,)).astype(np.float32)
    strands = (strands + np.roll(strands, 1) + np.roll(strands, -1)) / 3.0
    # Strands wander a little sideways along their length.
    shift = (np.sin(np.linspace(0, math.tau * 1.5, h)) * 3.0).astype(int)
    idx = (np.arange(w)[None, :] + shift[:, None]) % w
    s = strands[idx][..., None]
    a = col * (1.0 + 0.22 * s)
    v = np.linspace(0.0, 1.0, h)[:, None, None]
    a *= 0.66 + 0.34 * smoothstep(0.0, 0.3, v)
    # A soft sheen band (cool on dark hair), broken up strand by strand.
    sheen = col * 2.4 + np.array([0.07, 0.08, 0.1], np.float32)
    band = np.exp(-((v - 0.4) / 0.11) ** 2) * (0.55 + 0.45 * np.clip(s * 0.6 + 0.5, 0, 1))
    a += (sheen - a) * band * 0.42
    a *= 1.0 + 0.1 * smoothstep(0.75, 1.0, v)
    a *= 1.0 + r.normal(0.0, 0.04, (h, w, 1)).astype(np.float32)
    if grey > 0.0:
        pick = (r.random((1, w, 1)) < grey)
        a = np.where(pick, a * 0.35 + np.array([0.66, 0.64, 0.62], np.float32) * 0.65, a)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def skin_tile(skin, seed=5):
    """Bare skin, tiled in metres: soft blotches in brightness and warmth, fine pores."""
    r = np.random.default_rng(seed)
    s = 256
    a = np.zeros((s, s, 3), np.float32) + np.array(skin, np.float32)
    a *= 1.0 + 0.045 * fbm(s, s, [(4, 0.55), (9, 0.3), (24, 0.15)], r)[..., None]
    a += np.array([0.014, 0.003, -0.01], np.float32) * fbm(s, s, [(5, 1.0)], r)[..., None]
    a *= 1.0 + r.normal(0.0, 0.012, (s, s, 1)).astype(np.float32)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


# --- Cloth folds (UV2) -------------------------------------------------------------

class Folds:
    """A grey fold map (FOLD_NEUTRAL = no change) in UV units 0..1, wrapping across u."""

    def __init__(self, px=512, seed=7):
        self.c = Canvas(px, 1.0, (FOLD_NEUTRAL,) * 3, ss=2)
        self.r = np.random.default_rng(seed)

    def _wrapped(self, pts, fn):
        return shapes(*[fn([(x + du, y) for x, y in pts]) for du in (-1.0, 0.0, 1.0)])

    def crease(self, pts, width, depth, blur=None, ridge=0.5, ridge_side=(0.0, -1.0)):
        """A dark soft line with a lit ridge beside it (ridge_side: offset direction)."""
        b = blur if blur is not None else width * 0.8
        self.c.mul(self.c.mask(self._wrapped(pts, lambda p: line(p, width)), b), 1.0 - depth)
        if ridge > 0.0:
            ox, oy = ridge_side[0] * width * 1.4, ridge_side[1] * width * 1.4
            lit = [(x + ox, y + oy) for x, y in pts]
            self.c.light(self.c.mask(self._wrapped(lit, lambda p: line(p, width * 0.8)), b * 1.2), depth * ridge)

    def band(self, y0, y1, depth, blur):
        self.c.mul(self.c.mask(lambda d, c: d.rectangle([*c.P(-0.1, y0), *c.P(1.1, y1)], fill=255), blur), 1.0 - depth)

    def wavy(self, u, y0, y1, amp, n=12):
        ph = self.r.random() * math.tau
        return [(u + math.sin(ph + t * 2.6) * amp, y0 + (y1 - y0) * t) for t in np.linspace(0, 1, n)]

    def dots(self, u, ys, radius, depth):
        for y in ys:
            self.c.mul(self.c.mask(ell(u, y, radius, radius * 2.0), radius * 0.4), 1.0 - depth)
            self.c.light(self.c.mask(ell(u - radius * 0.3, y - radius * 0.6, radius * 0.4, radius * 0.8),
                                     radius * 0.3), 0.3)

    def image(self):
        return self.c.image().filter(ImageFilter.GaussianBlur(0.6))


def top_folds(kind, torso=(0.0, 0.7), skirt=None, sleeve=(0.75, 1.0), long_sleeve=False, buttons=False, seed=7):
    f = Folds(seed=seed)
    r = f.r
    t0, t1 = torso
    T = lambda v: t0 + (t1 - t0) * v
    # Collar shadow round the neck, and a seam across the shoulders.
    f.band(T(0.0), T(0.035), 0.22, 0.012)
    for u in (0.0, 0.5):
        f.crease([(u - 0.2, T(0.07)), (u + 0.2, T(0.07))], 0.004, 0.08, ridge=0.0)
    # Creases from each armpit, fanning across the chest and the back.
    for side in (0.25, 0.75):
        for k in range(5):
            a = (k - 2) * 0.035
            f.crease([(side + a * 0.4, T(0.13)), (side + a * 2.2 + (0.05 if k % 2 else -0.05), T(0.32 + k * 0.03))],
                     0.007, 0.16 - k * 0.015, ridge_side=(0.0, -1.0))
    # Drape: long soft folds from the chest down to the hem, gathering a little at the waist.
    n = 9 if kind != "panjabi" else 12
    for k in range(n):
        u = (k + 0.2 + r.random() * 0.6) / n
        if buttons and abs(u - 0.5) < 0.04:
            continue
        top = T(0.32 + r.random() * 0.3)
        bottom = T(0.82 + r.random() * 0.16)
        # Folds lean a little toward the sides of the waist.
        lean = (0.25 if u < 0.5 else 0.75) - u
        pts = f.wavy(u, top, bottom, 0.008)
        pts = [(x + lean * 0.12 * i / (len(pts) - 1), y) for i, (x, y) in enumerate(pts)]
        f.crease(pts, 0.014 + r.random() * 0.01, 0.07 + r.random() * 0.07, blur=0.016, ridge_side=(1.0, 0.0))
    # Hem: the turned edge and small bunches at the sides.
    f.band(T(0.94), T(1.0), 0.18, 0.006)
    f.crease([(0.0, T(0.92)), (1.0, T(0.92))], 0.003, 0.1, ridge=0.8, ridge_side=(0.0, -1.0))
    if buttons:
        for du in (-0.012, 0.012):
            f.crease([(0.5 + du, T(0.035)), (0.5 + du, T(0.96))], 0.0028, 0.18, ridge=0.6, ridge_side=(1.0, 0.0))
        f.dots(0.5, [T(0.12 + i * 0.14) for i in range(6)], 0.0055, 0.42)
    if kind == "jersey":
        f.crease([(0.25, T(0.0)), (0.25, T(1.0))], 0.004, 0.08, ridge=0.0)
        f.crease([(0.75, T(0.0)), (0.75, T(1.0))], 0.004, 0.08, ridge=0.0)
    if kind == "panjabi":
        # A belly fold across the front.
        f.crease(bez((0.38, T(0.66)), (0.5, T(0.72)), (0.62, T(0.66))), 0.01, 0.14, ridge_side=(0.0, 1.0))
    if skirt:
        s0, s1 = skirt
        S = lambda v: s0 + (s1 - s0) * v
        for k in range(14):
            u = (k + r.random() * 0.5) / 14
            f.crease(f.wavy(u, S(0.0), S(1.0), 0.008), 0.012, 0.14, ridge_side=(1.0, 0.0))
        f.band(S(0.95), S(1.0), 0.16, 0.006)
        f.crease([(0.5, S(0.0)), (0.5, S(0.6))], 0.004, 0.2, ridge=0.5, ridge_side=(1.0, 0.0))
    # Sleeves: creases from the armpit (inner side, u 0.25) and a rolled or hemmed end.
    a0, a1 = sleeve
    A = lambda v: a0 + (a1 - a0) * v
    for k in range(4):
        f.crease([(0.25 - 0.02 + k * 0.012, A(0.02)), (0.25 + 0.12 - k * 0.04, A(0.32 + k * 0.08))],
                 0.008, 0.18 - k * 0.025, ridge_side=(0.0, -1.0))
    if long_sleeve:
        for k in range(5):
            y = A(0.42 + k * 0.03)
            f.crease(bez((0.12, y), (0.25, y + 0.03), (0.38, y)), 0.006, 0.16, ridge_side=(0.0, -1.0))
        for k in range(3):
            f.crease(bez((0.0, A(0.86 + k * 0.035)), (0.5, A(0.88 + k * 0.035)), (1.0, A(0.86 + k * 0.035))),
                     0.005, 0.12, ridge_side=(0.0, -1.0))
    else:
        f.band(A(0.8), A(1.0), 0.1, 0.01)
        f.crease([(0.0, A(0.8)), (1.0, A(0.8))], 0.005, 0.22, ridge=0.9, ridge_side=(0.0, -1.0))
        for k in range(8):
            u = k / 8 + r.random() * 0.05
            f.crease([(u, A(0.82)), (u + 0.02, A(0.98))], 0.004, 0.08, ridge=0.0)
    return f.image()


def bottom_folds(kind, seed=9):
    f = Folds(seed=seed)
    r = f.r
    if kind == "lungi":
        # A wrap: the knot at the front of the waist, folds hanging from it, a hem.
        f.band(0.0, 0.03, 0.2, 0.01)
        for k in range(6):
            f.crease(bez((0.44, 0.0 + k * 0.012), (0.5, 0.05 + k * 0.012), (0.56, 0.0 + k * 0.012)), 0.006, 0.22,
                     ridge_side=(0.0, 1.0))
        for k in range(22):
            u = (k + r.random() * 0.6) / 22
            top = 0.03 + abs(u - 0.5) * 0.15
            f.crease(f.wavy(u, top, 1.0, 0.01), 0.01 + r.random() * 0.006, 0.12 + r.random() * 0.06,
                     ridge_side=(1.0, 0.0))
        for k in range(5):
            f.crease([(0.5 + (k - 2) * 0.03, 0.04), (0.5 + (k - 2) * 0.09, 0.55)], 0.008, 0.16,
                     ridge_side=(1.0, 0.0))
        f.band(0.96, 1.0, 0.18, 0.006)
        return f.image()
    P = lambda v: 0.3 * v
    L = lambda v: 0.3 + 0.7 * v
    # Waistband: a dark line and gathers (elastic) or belt loops.
    f.band(P(0.0), P(0.1), 0.12, 0.008)
    f.crease([(0.0, P(0.12)), (1.0, P(0.12))], 0.004, 0.26, ridge=0.6, ridge_side=(0.0, 1.0))
    gathers = 40 if kind == "sport_shorts" else 10
    for k in range(gathers):
        u = (k + r.random() * 0.5) / gathers
        f.crease([(u, P(0.0)), (u + 0.004, P(0.11))], 0.003, 0.14 if kind == "sport_shorts" else 0.08, ridge=0.0)
    if kind == "shorts":
        # Fly seam and the front pockets.
        f.crease(bez((0.5, P(0.12)), (0.515, P(0.7)), (0.5, P(0.98))), 0.004, 0.22, ridge=0.6, ridge_side=(1.0, 0.0))
        for s in (-1, 1):
            f.crease(bez((0.5 + s * 0.09, P(0.12)), (0.5 + s * 0.12, P(0.45)), (0.5 + s * 0.17, P(0.55))),
                     0.004, 0.2, ridge=0.5, ridge_side=(0.0, 1.0))
    # Folds from the crotch round the inner thigh, the seams down the sides.
    for k in range(5):
        f.crease([(0.25 + (k - 2) * 0.03, L(0.0)), (0.25 + (k - 2) * 0.1, L(0.35 + k * 0.05))], 0.008, 0.2 - k * 0.02,
                 ridge_side=(1.0, 0.0))
    for k in range(3):
        f.crease(bez((0.42, P(0.6 + k * 0.1)), (0.5, P(0.75 + k * 0.1)), (0.58, P(0.6 + k * 0.1))), 0.007, 0.12,
                 ridge_side=(0.0, -1.0))
    f.crease([(0.75, L(0.0)), (0.75, L(1.0))], 0.003, 0.14, ridge=0.5, ridge_side=(1.0, 0.0))
    # Bunching above the hem, and the turned hem.
    for k in range(9):
        u = k / 9 + r.random() * 0.04
        f.crease(bez((u, L(0.7 + r.random() * 0.1)), (u + 0.05, L(0.82)), (u + 0.08, L(0.9))), 0.007, 0.12,
                 ridge_side=(0.0, -1.0))
    f.band(L(0.93), L(1.0), 0.16, 0.006)
    f.crease([(0.0, L(0.92)), (1.0, L(0.92))], 0.004, 0.16, ridge=0.8, ridge_side=(0.0, -1.0))
    return f.image()


# --- Wrap-around tops --------------------------------------------------------

def jersey():
    w, h = 512, 256
    orange = rgb((0.93, 0.45, 0.14))
    img = Image.new("RGB", (w, h), orange)
    d = ImageDraw.Draw(img)
    black, white = (28, 26, 28), (245, 242, 235)
    # V-neck trim at the front (u = 0.5) and a round collar band at the back.
    cx = w // 2
    d.polygon([(cx - 46, 0), (cx - 34, 0), (cx, 48), (cx + 34, 0), (cx + 46, 0), (cx, 62)], fill=black)
    d.polygon([(cx - 34, 0), (cx - 30, 0), (cx, 42), (cx + 30, 0), (cx + 34, 0), (cx, 47)], fill=white)
    d.rectangle([0, 0, 40, 8], fill=black)
    d.rectangle([w - 40, 0, w, 8], fill=black)
    # Side panels (under the arms, u = 0.25 and 0.75).
    for u in (0.25, 0.75):
        x = int(u * w)
        d.rectangle([x - 6, 0, x + 6, h], fill=tuple(int(v * 0.88) for v in orange))
    # Hem band.
    d.rectangle([0, h - 10, w, h], fill=tuple(int(v * 0.85) for v in orange))
    # Number 7, front and back (the back one is split across the wrap seam).
    font = ImageFont.truetype(FONT, 120)
    for x in (cx, 0, w):
        for dx, dy in [(-3, 0), (3, 0), (0, -3), (0, 3), (-2, -2), (2, 2), (-2, 2), (2, -2)]:
            d.text((x + dx, 140 + dy), "7", font=font, fill=black, anchor="mm")
        d.text((x, 140), "7", font=font, fill=white, anchor="mm")
    return fabric_noise(img, 0.035, 0.01)


def jersey_sleeve():
    # Tiles around the arm (u); v runs from the shoulder (0) to the cuff (1).
    w, h = 64, 128
    img = Image.new("RGB", (w, h), rgb((0.93, 0.45, 0.14)))
    d = ImageDraw.Draw(img)
    d.rectangle([0, h - 18, w, h - 8], fill=(28, 26, 28))
    d.rectangle([0, h - 8, w, h], fill=(245, 242, 235))
    return fabric_noise(img, 0.035, 0.01)


def sport_shorts():
    # Wraps once around each leg: u = 0 on the outer side (white stripe).
    w, h = 128, 128
    img = Image.new("RGB", (w, h), (30, 30, 33))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 6, h], fill=(238, 236, 230))
    d.rectangle([w - 6, 0, w, h], fill=(238, 236, 230))
    d.rectangle([0, h - 8, w, h], fill=(238, 236, 230))
    return fabric_noise(img, 0.05, 0.02)


def panjabi():
    w, h = 512, 256
    cream = (0.9, 0.87, 0.78)
    img = plain(w, cream, 0.035, 0.015).resize((w, h))
    d = ImageDraw.Draw(img)
    cx = w // 2
    edge = tuple(int(v * 0.84) for v in rgb(cream))
    # Placket down the front with four buttons, and a band collar.
    d.rectangle([cx - 7, 0, cx + 7, 120], outline=edge, width=2)
    for i in range(4):
        y = 18 + i * 26
        d.ellipse([cx - 4, y - 4, cx + 4, y + 4], fill=(200, 190, 168), outline=(150, 140, 120))
    d.rectangle([0, 0, w, 7], fill=tuple(int(v * 0.92) for v in rgb(cream)))
    return img


def denim(size, colour, seed=13):
    """Twill denim: fine diagonal weave, lighter wear streaks."""
    r = np.random.default_rng(seed)
    a = np.zeros((size, size, 3), np.float32) + np.array(colour, np.float32)
    yy, xx = np.mgrid[0:size, 0:size]
    twill = ((xx + yy) % 4 < 2).astype(np.float32) * 2.0 - 1.0
    a *= 1.0 + 0.06 * twill[..., None]
    a *= 1.0 + 0.05 * fbm(size, size, [(3, 0.6), (8, 0.4)], r)[..., None]
    wear = np.clip(fbm(size, size, [(2, 1.0), (6, 0.5)], r), 0, 1)[..., None]
    a += (np.array([0.42, 0.5, 0.62], np.float32) - a) * wear * 0.25
    a *= 1.0 + r.normal(0.0, 0.05, (size, size, 1)).astype(np.float32)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def sneaker_top():
    # Top view of the shoe: u across, v from the heel (0) to the toe (1).
    s = 128
    img = Image.new("RGB", (s, s), (238, 236, 232))
    d = ImageDraw.Draw(img)
    d.rectangle([40, 30, 88, 92], fill=(225, 222, 218))
    red = (196, 38, 40)
    for i in range(5):
        y = 38 + i * 12
        d.line([(44, y), (84, y + 8)], fill=red, width=4)
        d.line([(84, y), (44, y + 8)], fill=red, width=4)
    d.ellipse([46, 96, 82, 124], fill=(214, 212, 208))
    return img


# Skin tones (sRGB), from the references: main boy darkest, rival lightest. make_characters.py
# uses the same values for the plain-coloured parts (hands, ears, nose).
SKIN = {
    "main_boy": (0.53, 0.35, 0.25),
    "helper_boy": (0.56, 0.37, 0.26),
    "rival_kid": (0.7, 0.5, 0.37),
    "uncle": (0.62, 0.43, 0.31),
}
HAIR = {"black": (0.07, 0.06, 0.06), "brown": (0.26, 0.16, 0.1), "grey": (0.3, 0.29, 0.28)}


def main():
    # Faces.
    save(face(SKIN["main_boy"], HAIR["black"], "messy", brow_tilt=2.5, seed=1), "face_main_boy")
    save(face(SKIN["helper_boy"], HAIR["black"], "short", brow_tilt=-1.2, smile=1.0, teeth=True, blush=0.17,
              seed=2), "face_helper_boy")
    save(face(SKIN["rival_kid"], HAIR["brown"], "spiky", brow=(0.2, 0.12, 0.08), iris=(0.22, 0.13, 0.07),
              brow_tilt=4.5, smirk=1.0, seed=3), "face_rival_kid")
    save(face(SKIN["uncle"], HAIR["grey"], "receding", brow=(0.32, 0.3, 0.29), brow_thick=1.15, moustache=True,
              smile=0.6, age=True, blush=0.1, seed=4), "face_uncle")
    for name, tone in SKIN.items():
        save(skin_tile(tone, seed=len(name)), "skin_" + name)
    save(hair(HAIR["black"]), "hair_black")
    save(hair(HAIR["brown"], seed=4), "hair_brown")
    save(hair(HAIR["grey"], grey=0.45, seed=5), "hair_grey")
    # Main boy: blue-grey and beige plaid shirt, dark brown shorts, red gamcha.
    save(plaid(256, (0.62, 0.55, 0.44),
               bands=[((0.33, 0.38, 0.46), 0.0, 0.32), ((0.42, 0.36, 0.3), 0.5, 0.12)],
               lines=[((0.18, 0.18, 0.2), 0.36, 0.04), ((0.78, 0.72, 0.6), 0.7, 0.03)], pitch=0.5),
         "plaid_shirt_main")
    save(plain(128, (0.34, 0.27, 0.21), 0.08, 0.04), "cloth_shorts_brown")
    save(plaid(128, (0.78, 0.32, 0.32),
               bands=[((0.62, 0.2, 0.22), 0.0, 0.28)],
               lines=[((0.93, 0.8, 0.72), 0.4, 0.05), ((0.3, 0.45, 0.3), 0.7, 0.03)], pitch=0.5),
         "gamcha_red")
    save(top_folds("shirt", buttons=True, seed=21), "folds_main_boy_top")
    save(bottom_folds("shorts", seed=22), "folds_main_boy_bottom")
    # Helper boy (references: the younger boy): muted brick-red shirt, navy denim shorts.
    save(plaid(128, (0.62, 0.3, 0.24), bands=[((0.55, 0.26, 0.21), 0.0, 0.5)],
               lines=[((0.7, 0.38, 0.3), 0.25, 0.04)], pitch=0.25), "shirt_brick")
    save(denim(128, (0.17, 0.22, 0.33)), "denim_navy")
    save(top_folds("shirt", buttons=True, seed=31), "folds_helper_boy_top")
    save(bottom_folds("shorts", seed=32), "folds_helper_boy_bottom")
    # Rival: orange #7 jersey, black sports shorts with white stripes, sneakers.
    save(jersey(), "jersey7_wrap")
    save(jersey_sleeve(), "jersey_sleeve")
    save(sport_shorts(), "shorts_sport_wrap")
    save(sneaker_top(), "sneaker_top")
    save(top_folds("jersey", seed=41), "folds_rival_kid_top")
    save(bottom_folds("sport_shorts", seed=42), "folds_rival_kid_bottom")
    # Uncle: off-white panjabi, blue-green checked lungi.
    save(panjabi(), "panjabi_wrap")
    save(plain(128, (0.9, 0.87, 0.78), 0.035, 0.015), "cloth_panjabi")
    save(plaid(256, (0.42, 0.52, 0.52),
               bands=[((0.2, 0.27, 0.38), 0.0, 0.3), ((0.55, 0.62, 0.58), 0.55, 0.15)],
               lines=[((0.88, 0.86, 0.8), 0.4, 0.035), ((0.12, 0.15, 0.2), 0.8, 0.04)], pitch=0.5),
         "lungi_plaid")
    save(top_folds("panjabi", torso=(0.0, 0.4), skirt=(0.4, 0.7), long_sleeve=True, seed=51), "folds_uncle_top")
    save(bottom_folds("lungi", seed=52), "folds_uncle_bottom")


if __name__ == "__main__":
    main()
