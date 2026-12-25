"""Paints the character textures (faces, hair, skin, outfit fabrics and cloth folds) into
assets/characters/textures/. Original work, drawn from simple shapes and noise: colours
and patterns follow the character references, but no photo is used.

Run with the system Python (needs Pillow and numpy), before make_characters.py:
    python3 tools/blender/paint_outfits.py [faces]      (faces: only the face textures)

Texture conventions (make_characters.py maps the UVs to match):
  face_*   2048 px, wraps once around the head: u = 0.5 at the front, v = 0 at the top.
           Painted in head degrees (x = azimuth, + to the character's right; y = -elevation)
           on an even-scaled canvas, then squeezed into the square texture. The features sit
           where face_layout.py says (the head mesh is sculpted to the same layout). Above
           each style's hairline the scalp is painted as hair.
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
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import face_layout as FL  # noqa: E402  (shared with make_characters.py)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "characters", "textures")
FONT = os.path.join(ROOT, "assets", "fonts", "BebasNeue-Regular.ttf")
rng = np.random.default_rng(11)

FOLD_NEUTRAL = 0.8
# How deep the painted creases are (1 = the original strength).
FOLD_DEPTH = 1.45
# Face textures: output size, and the canvas they are painted on (head degrees, the same
# number of pixels per degree across and down).
FACE_PX = 2048
FACE_CANVAS = (5120, 2560)


def rgb(c):
    return tuple(int(round(v * 255)) for v in c)


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    img.convert("RGB").save(os.path.join(OUT, name + ".png"))
    print("wrote", name)


def save_rgba(img, name):
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".png"))
    print("wrote", name)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)



# --- Fabric -----------------------------------------------------------------------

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




def stripes(size, base, lines, pitch):
    """Tileable stripes running along v: `lines` = [(colour, offset, width)] in fractions
    of the pitch (a share of the tile)."""
    img = np.zeros((size, size, 3), np.float32)
    img[:] = np.array(base, np.float32)
    t = (np.arange(size) / size * (1.0 / pitch)) % 1.0
    for colour, off, width in lines:
        hit = ((t - off) % 1.0) < width
        img[:, hit, :] = img[:, hit, :] * 0.25 + np.array(colour, np.float32) * 0.75
    return fabric_noise(Image.fromarray((img * 255).astype(np.uint8)), 0.05, 0.02)


# --- Painting with soft masks ----------------------------------------------------------

class Mask:
    """A soft mask (0..1) on a canvas: `a` (h x w x 1) covers the pixels x0..x0+w, y0..y0+h
    and the mask is zero everywhere else, so a small shape costs only its own box. Masks
    multiply (the overlap), scale by numbers, and `1 - m` is the inverse (a factor only)."""

    def __init__(self, a, x0, y0):
        self.a = a
        self.x0 = x0
        self.y0 = y0

    @property
    def x1(self):
        return self.x0 + self.a.shape[1]

    @property
    def y1(self):
        return self.y0 + self.a.shape[0]

    def _overlap(self, o):
        return max(self.x0, o.x0), max(self.y0, o.y0), min(self.x1, o.x1), min(self.y1, o.y1)

    def __mul__(self, o):
        if isinstance(o, (int, float, np.floating)):
            return Mask(self.a * np.float32(o), self.x0, self.y0)
        if isinstance(o, Inverse):
            out = self.a.copy()
            x0, y0, x1, y1 = self._overlap(o.m)
            if x0 < x1 and y0 < y1:
                out[y0 - self.y0:y1 - self.y0, x0 - self.x0:x1 - self.x0] *= \
                    1.0 - o.m.a[y0 - o.m.y0:y1 - o.m.y0, x0 - o.m.x0:x1 - o.m.x0]
            return Mask(out, self.x0, self.y0)
        x0, y0, x1, y1 = self._overlap(o)
        if x0 >= x1 or y0 >= y1:
            return Mask(np.zeros((0, 0, 1), np.float32), 0, 0)
        return Mask(self.a[y0 - self.y0:y1 - self.y0, x0 - self.x0:x1 - self.x0]
                    * o.a[y0 - o.y0:y1 - o.y0, x0 - o.x0:x1 - o.x0], x0, y0)

    __rmul__ = __mul__

    def __rsub__(self, one):
        assert one == 1
        return Inverse(self)


class Inverse:
    """1 - mask: only as a factor of a bounded mask."""

    def __init__(self, m):
        self.m = m

    def __mul__(self, o):
        return o * self

    __rmul__ = __mul__


class Shape:
    """Something to draw: its design-space points (for its bounding box), a padding around
    them, and draw(d, P) with P mapping design space to the mask's pixels."""

    def __init__(self, pts, pad, draw):
        self.pts = pts
        self.pad = pad
        self.draw = draw


class Canvas:
    """A float RGB picture painted in a design space: the box (x0, y0)-(x1, y1) (y down)
    spread over w x h pixels. Each shape becomes a soft mask over its own bounding box only.
    image() resizes to the output size."""

    def __init__(self, w, h, box, base, out=None):
        self.w, self.h = w, h
        self.bx0, self.by0, bx1, by1 = box
        self.kx = w / (bx1 - self.bx0)
        self.ky = h / (by1 - self.by0)
        self.out = out or (w, h)
        self.a = np.empty((h, w, 3), np.float32)
        self.a[:] = np.array(base, np.float32)

    def grid(self):
        """Design coordinates of the pixel centres: x (1, w) and y (h, 1)."""
        x = (np.arange(self.w, dtype=np.float32) + 0.5) / self.kx + self.bx0
        y = (np.arange(self.h, dtype=np.float32) + 0.5) / self.ky + self.by0
        return x[None, :], y[:, None]

    def field(self, a):
        """A whole-canvas mask from an array (h x w)."""
        return Mask(np.ascontiguousarray(a, np.float32)[..., None], 0, 0)

    def mask(self, shape, blur=0.0):
        xs = [p[0] for p in shape.pts]
        ys = [p[1] for p in shape.pts]
        mx = (shape.pad + blur * 3.0) * self.kx + 2.0
        my = (shape.pad + blur * 3.0) * self.ky + 2.0
        x0 = int(math.floor((min(xs) - self.bx0) * self.kx - mx))
        x1 = int(math.ceil((max(xs) - self.bx0) * self.kx + mx))
        y0 = int(math.floor((min(ys) - self.by0) * self.ky - my))
        y1 = int(math.ceil((max(ys) - self.by0) * self.ky + my))
        cx0, cy0, cx1, cy1 = max(x0, 0), max(y0, 0), min(x1, self.w), min(y1, self.h)
        if cx0 >= cx1 or cy0 >= cy1:
            return Mask(np.zeros((0, 0, 1), np.float32), 0, 0)
        img = Image.new("L", (x1 - x0, y1 - y0), 0)
        shape.draw(ImageDraw.Draw(img),
                   lambda x, y: ((x - self.bx0) * self.kx - x0, (y - self.by0) * self.ky - y0))
        if blur > 0.0:
            img = img.filter(ImageFilter.GaussianBlur(blur * self.kx))
        a = np.asarray(img, np.float32)[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0, None] / 255.0
        return Mask(a, cx0, cy0)

    def _region(self, m):
        return self.a[m.y0:m.y1, m.x0:m.x1]

    def mix(self, m, colour, alpha=1.0):
        if m.a.size:
            r = self._region(m)
            r += (np.array(colour, np.float32) - r) * (m.a * alpha)

    def mul(self, m, f):
        if m.a.size:
            r = self._region(m)
            r *= 1.0 + (np.array(f, np.float32) - 1.0) * m.a

    def light(self, m, amount):
        if m.a.size:
            r = self._region(m)
            r += (1.0 - r) * (m.a * amount)

    def image(self):
        img = Image.fromarray((np.clip(self.a, 0.0, 1.0) * 255).astype(np.uint8))
        return img.resize(self.out, Image.LANCZOS) if self.out != (self.w, self.h) else img


def ell(x, y, rx, ry):
    return Shape([(x - rx, y - ry), (x + rx, y + ry)], 0.0,
                 lambda d, P: d.ellipse([*P(x - rx, y - ry), *P(x + rx, y + ry)], fill=255))


def poly(pts):
    pts = list(pts)
    return Shape(pts, 0.0, lambda d, P: d.polygon([P(x, y) for x, y in pts], fill=255))


def rect(x0, y0, x1, y1):
    return poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])


def ribbon(pts, widths):
    """A stroke whose width changes along it (widths per point), in design units."""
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


def line(pts, w):
    """A stroke of even width w (design units)."""
    return ribbon(pts, [w] * len(pts))


def shapes(*items):
    def draw(d, P):
        for it in items:
            it.draw(d, P)
    return Shape([p for it in items for p in it.pts], max(it.pad for it in items), draw)


def bez(p0, p1, p2, n=28):
    """Quadratic Bezier through p0 (start), p1 (control), p2 (end)."""
    out = []
    for t in np.linspace(0.0, 1.0, n):
        out.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
                    (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]))
    return out


def profile(n, *stops):
    """Widths along a stroke: stops = [(t, width)] interpolated linearly."""
    ts = [s[0] for s in stops]
    ws = [s[1] for s in stops]
    return [float(np.interp(t, ts, ws)) for t in np.linspace(0.0, 1.0, n)]


def darker(c, f):
    return tuple(v * f for v in c)


def mixc(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def soft_noise(c, octaves, r):
    """Smooth noise over a whole canvas, about -1..1: octaves = [(cells across, weight)].
    Each layer is made small (tileable across) and scaled up, so it stays cheap on a big
    canvas."""
    out = np.zeros((c.h, c.w), np.float32)
    for cells, weight in octaves:
        cy = max(1, int(round(cells * c.h / c.w)))
        sw, sh = cells * 8, cy * 8
        small = value_noise(sw, sh, cells, cy, r)
        big = Image.fromarray(small.astype(np.float32)).resize((c.w, c.h), Image.BICUBIC)
        out += np.asarray(big, np.float32) * weight
    return out


def grain(c, r, size_px=2):
    """Fine grain (pores) about size_px pixels across, about -1..1."""
    g = r.normal(0.0, 1.0, (c.h // size_px, c.w // size_px)).astype(np.float32)
    g = np.asarray(Image.fromarray(g).resize((c.w, c.h), Image.BICUBIC), np.float32)
    return g / (g.std() + 1e-6) * 0.5


# --- Faces -------------------------------------------------------------------------
#
# Painted in head degrees: x = azimuth (+ to the character's right), y = -elevation (down).
# Near the front a degree is the same length either way, so round shapes stay round.

def head_canvas(skin):
    return Canvas(FACE_CANVAS[0], FACE_CANVAS[1], (-180.0, -90.0, 180.0, 90.0), skin, out=(FACE_PX, FACE_PX))


def hair_mask(c, style, r):
    """1 where the scalp is under hair (above the hairline), soft and a little ragged, with
    short sideburns in front of the ears."""
    X, Y = c.grid()
    el = -Y
    hl = np.array([FL.hairline(style, float(a)) for a in X[0]], np.float32)[None, :]
    jag = soft_noise(c, [(60, 1.0), (170, 0.5)], r) * 1.6
    m = smoothstep(hl - 4.0, hl + 0.5, el + jag)
    if style != "receding":
        deg = np.abs(X)
        burn = smoothstep(72.0, 78.0, deg) * (1 - smoothstep(86.0, 91.0, deg)) * smoothstep(hl - 13.0, hl - 9.0, el + jag)
        m = np.maximum(m, burn * 0.9)
    return m, hl


def paint_eye(c, s, iris, lash, r, open_=1.0):
    """One eye at the side s (+1 right, -1 left): socket and lid crease, the almond white
    with shaded corners, a big iris with a dark rim and a lighter lower part, the pupil, two
    catchlights (the same way in both eyes), the upper lash line with a flick, the light rim
    and soft lashes of the lower lid, and the shade under the eye."""
    ex, ey = s * FL.EYE_AZ, -FL.EYE_EL
    xi, xo = s * FL.EYE_INNER, s * FL.EYE_OUTER
    yi, yo = ey + 0.7, ey - 0.4
    th, bh = FL.EYE_TOP * open_, FL.EYE_BOTTOM
    top = bez((xi, yi), (ex - s * 1.4, ey - 2.0 * th), (xo, yo), 32)
    bot = bez((xo, yo), (ex + s * 1.2, ey + 2.0 * bh), (xi, yi), 32)
    # Socket, the shadow by the nose, the lid crease, the lit lid, the shade under the eye.
    c.mul(c.mask(ell(ex - s * 0.6, ey - 1.8, 11.5, 7.5), 3.4), (0.93, 0.89, 0.9))
    c.mul(c.mask(ell(s * 8.6, ey - 0.6, 2.8, 4.0), 1.6), 0.9)
    crease = bez((xi + s * 0.9, yi - 2.0), (ex - s * 1.0, ey - 2.0 * th - 2.4), (xo - s * 0.2, yo - 2.0))
    c.mul(c.mask(line(crease, 0.6), 0.55), 0.78)
    c.light(c.mask(ell(ex - s * 0.4, ey - th - 1.4, 5.5, 1.3), 1.0), 0.05)
    c.mul(c.mask(line(bez((xi + s * 0.5, yi + 1.6), (ex, ey + 2.0 * bh + 3.6), (xo, yo + 1.3)), 1.5), 1.4),
          (0.92, 0.89, 0.9))
    # The white: warm, shaded under the upper lid, pink at the inner corner, darker outside.
    m_eye = c.mask(poly(top + bot), 0.06)
    c.mix(m_eye, (0.82, 0.77, 0.7))
    c.mul(m_eye * c.mask(ell(xi + s * 1.0, yi, 1.6, 1.3), 0.5), (0.9, 0.72, 0.7))
    c.mul(m_eye * c.mask(ell(xo - s * 0.6, yo, 2.2, 1.8), 0.9), 0.84)
    c.mul(m_eye * c.mask(line(top, 3.0), 1.2), 0.6)
    # Iris (a little low, so the upper lid covers its top), streaks, dark rim, pupil.
    R = FL.IRIS
    ix, iy = ex + s * 0.2, ey + 0.5
    m_iris = m_eye * c.mask(ell(ix, iy, R, R), 0.1)
    c.mix(m_iris, iris)
    c.mix(m_iris * c.mask(ell(ix + s * 0.3, iy + R * 0.42, R * 0.62, R * 0.45), 0.9),
          mixc(iris, (0.6, 0.38, 0.18), 0.5), 0.75)
    for k in range(26):
        a = k / 26 * math.tau + float(r.random()) * 0.1
        c.mul(m_iris * c.mask(line([(ix + math.cos(a) * R * 0.45, iy + math.sin(a) * R * 0.45),
                                    (ix + math.cos(a) * R * 0.95, iy + math.sin(a) * R * 0.95)], 0.13), 0.06), 0.86)
    ring = c.mask(ell(ix, iy, R * 0.66, R * 0.66), 0.35) * (1 - c.mask(ell(ix, iy, R * 0.4, R * 0.4), 0.2))
    c.mix(m_iris * ring, mixc(iris, (0.55, 0.34, 0.16), 0.55), 0.5)
    c.mix(m_eye * c.mask(ell(ix, iy, R, R), 0.12) * (1 - c.mask(ell(ix, iy, R * 0.8, R * 0.8), 0.35)),
          darker(iris, 0.35), 0.9)
    c.mix(m_eye * c.mask(ell(ix, iy, R * 0.38, R * 0.38), 0.12), (0.03, 0.02, 0.02))
    c.mul(m_eye * c.mask(line(top, 3.6), 1.5), 0.7)
    # One small, soft catchlight up toward the light (the same side in both eyes).
    c.mix(m_eye * c.mask(ell(ix - R * 0.3, iy - R * 0.36, R * 0.15, R * 0.15), R * 0.06), (1.0, 0.98, 0.94), 0.8)
    # Upper lash line, a little heavier toward the outer corner, ending in a short taper.
    c.mix(c.mask(ribbon(top, profile(len(top), (0.0, 0.3), (0.3, 0.75), (0.8, 1.0), (1.0, 0.7))), 0.08), lash, 0.95)
    flick = [(xo - s * 0.6, yo - 0.05), (xo + s * 0.4, yo - 0.3), (xo + s * 1.2, yo - 0.55), (xo + s * 1.7, yo - 0.7)]
    c.mix(c.mask(ribbon(flick, [0.7, 0.5, 0.25, 0.04]), 0.08), lash, 0.85)
    # Lower lid: a light rim inside the white, then a thin, soft lash line.
    c.mix(m_eye * c.mask(ribbon(bot, [0.55] * len(bot)), 0.15), (0.86, 0.64, 0.6), 0.45)
    c.mix(c.mask(ribbon(bot, profile(len(bot), (0.0, 0.45), (0.5, 0.3), (1.0, 0.12))), 0.12), darker(lash, 1.5), 0.45)


def paint_brow(c, s, colour, tilt, r, thick=1.0):
    """A thick brow: a soft base and hair strokes, rising at the inner end and running
    along it to the tail. tilt (deg) lowers the inner end (a determined look)."""
    (ia, ie), (pa, pe), (ta, te) = FL.BROW
    inner = (s * ia, -ie + tilt)
    peak = (s * pa, -pe)
    tail = (s * ta, -te - tilt * 0.3)
    spine = bez(inner, (peak[0] - s * 1.0, peak[1] - 1.4), tail, 34)
    widths = profile(len(spine), (0.0, 3.2 * thick), (0.45, 2.8 * thick), (1.0, 1.1 * thick))
    c.mix(c.mask(ribbon(spine, widths), 0.5), colour, 0.66)
    for _ in range(int(330 * thick)):
        t = float(r.random())
        i = min(int(t * (len(spine) - 1)), len(spine) - 2)
        (x0, y0), (x1, y1) = spine[i], spine[i + 1]
        tx, ty = (x1 - x0), (y1 - y0)
        ln = math.hypot(tx, ty) or 1.0
        tx, ty = tx / ln, ty / ln
        nx, ny = -ty, tx
        off = (r.random() - 0.5) * widths[i] * 0.9
        px, py = x0 + nx * off, y0 + ny * off
        up = 1.0 - float(smoothstep(0.0, 0.3, t))
        dx, dy = tx * (1 - up) + 0.25 * s * up, ty * (1 - up) - 0.95 * up - 0.18
        dl = math.hypot(dx, dy)
        L = 1.0 + r.random() * 0.8
        dx, dy = dx / dl * L, dy / dl * L
        c.mix(c.mask(ribbon([(px - dx * 0.5, py - dy * 0.5), (px, py), (px + dx * 0.5, py + dy * 0.5)],
                            [0.26, 0.24, 0.08])),
              darker(colour, 0.8 + r.random() * 0.4), 0.55 + r.random() * 0.4)


def face(skin, hair_col, style, brow=(0.06, 0.045, 0.04), iris=(0.17, 0.095, 0.06), lip=None,
         brow_tilt=0.0, brow_thick=1.0, smile=0.0, smirk=0.0, teeth=False, moustache=False, age=False,
         blush=0.14, freckles=0.0, seed=1):
    r = np.random.default_rng(seed)
    c = head_canvas(skin)
    X, Y = c.grid()
    el = -Y
    lip = lip or mixc(darker(skin, 0.82), (0.62, 0.28, 0.26), 0.4)
    lash = mixc(darker(brow, 0.7), darker(skin, 0.3), 0.3)
    # Skin: soft blotches in brightness and warmth, a fine grain of pores.
    c.a *= 1.0 + 0.045 * soft_noise(c, [(16, 0.55), (40, 0.3), (110, 0.15)], r)[..., None]
    c.a += np.array([0.014, 0.003, -0.01], np.float32) * soft_noise(c, [(22, 1.0)], r)[..., None]
    c.a *= 1.0 + 0.02 * grain(c, r)[..., None]
    # Form and zones: darker under the jaw, warmer and darker toward the ears, a lighter
    # forehead and cheekbones, warm cheeks, a cooler upper lip and temples.
    jaw = np.array([FL.jaw_el(float(a)) for a in X[0]], np.float32)[None, :]
    c.mul(c.field(smoothstep(jaw - 1.5, jaw - 9.0, el)), (0.82, 0.8, 0.8))
    deg = np.abs(X)
    side = smoothstep(38.0, 75.0, deg) * (1 - smoothstep(100.0, 140.0, deg)) * smoothstep(-44.0, -30.0, el) \
        * (1 - smoothstep(14.0, 26.0, el))
    c.mul(c.field(side), (0.95, 0.9, 0.88))
    c.light(c.mask(ell(0.0, -26.0, 22.0, 10.0), 7.0), 0.07)
    for s in (-1, 1):
        c.light(c.mask(ell(s * 31.0, 2.0, 9.0, 3.6), 3.0), 0.055)
        c.mul(c.mask(ell(s * 31.0, 16.0, 7.0, 8.0), 4.0), 0.95)
        c.mix(c.mask(ell(s * FL.CHEEK[0], -FL.CHEEK[1], 9.5, 7.0), 5.0), (0.78, 0.36, 0.3), blush * (1.0 + smile * 0.4))
        c.mul(c.mask(ell(s * 44.0, -16.0, 9.0, 9.0), 5.0), (0.97, 0.96, 0.97))
        # Under the cheekbone: a cooler hollow.
        c.mul(c.mask(ell(s * 40.0, 22.0, 9.0, 4.5), 4.0), (0.93, 0.91, 0.94))
    c.mul(c.mask(ell(0.0, (-FL.NOSE_BASE_EL - FL.MOUTH_EL) * 0.5, 9.0, 4.5), 2.5), (0.94, 0.91, 0.93))
    if freckles > 0.0:
        for _ in range(int(70 * freckles)):
            s = 1 if r.random() < 0.5 else -1
            fx = s * (4.0 + r.random() ** 0.7 * 26.0)
            fy = 2.0 + r.random() * 10.0 + abs(fx) * 0.1
            rr = 0.25 + r.random() * 0.3
            c.mul(c.mask(ell(fx, fy, rr, rr), 0.1), (0.88, 0.8, 0.78))
    # Eyes and brows.
    for s in (-1, 1):
        paint_eye(c, s, iris, lash, r, open_=1.0 - smile * 0.1)
        paint_brow(c, s, brow, brow_tilt, r, brow_thick)
    # Nose: shaded sides of the bridge, the lit bridge and tip, the wings and their creases,
    # the nostrils, a warm tip, and the shadow it casts on the upper lip.
    tip, base = -FL.NOSE_TIP_EL, -FL.NOSE_BASE_EL
    for s in (-1, 1):
        c.mul(c.mask(ribbon([(s * 3.3, tip - 11.0), (s * 3.6, tip - 5.5), (s * 4.8, tip - 0.5)], [1.4, 2.0, 2.4]), 1.8), 0.9)
        c.mul(c.mask(line(bez((s * 4.0, tip + 0.6), (s * 9.0, tip + 1.4), (s * 6.0, base + 0.4)), 0.65), 0.55), 0.8)
        c.mix(c.mask(ell(s * FL.NOSTRIL[0], -FL.NOSTRIL[1], 1.5, 0.85), 0.4), darker(skin, 0.42), 0.85)
        c.mul(c.mask(ell(s * 6.4, -FL.NOSE_WING[1] + 0.3, 2.4, 2.4), 1.3), (0.95, 0.88, 0.86))
    c.light(c.mask(line([(0.0, tip - 12.0), (0.0, tip - 3.0)], 1.4), 1.2), 0.08)
    c.light(c.mask(ell(-0.3, tip - 0.8, 1.9, 1.5), 1.0), 0.12)
    c.mix(c.mask(ell(0.0, tip - 0.5, 6.5, 5.0), 3.0), (0.74, 0.38, 0.32), 0.14)
    c.mul(c.mask(ell(0.0, base + 1.3, 6.2, 1.8), 1.3), 0.84)
    my = -FL.MOUTH_EL
    for s in (-1, 1):
        c.mul(c.mask(line([(s * 1.4, base + 1.6), (s * 2.0, my - FL.UPPER_LIP - 0.3)], 0.55), 0.6), 0.9)
    c.light(c.mask(line([(0.0, base + 1.8), (0.0, my - FL.UPPER_LIP - 0.4)], 1.4), 0.7), 0.04)
    # Mouth: a darker upper lip with its bow, a fuller lower lip with a highlight, the line
    # between them; a smile lifts the corners (a smirk only the left one).
    lift_l = 2.4 * smile + 2.2 * smirk
    lift_r = 2.4 * smile
    w = FL.MOUTH_HALF + 1.0 * smile
    left_c = (-w, my + 0.2 - lift_l)
    right_c = (w, my + 0.2 - lift_r)
    mouth = bez(left_c, (0.0, my + 1.0 + 1.2 * smile), right_c, 34)
    ul, ll = FL.UPPER_LIP, FL.LOWER_LIP
    upper = (bez(left_c, (-4.8, my - ul * 1.25), (0.0, my - ul + 0.5), 16)
             + bez((0.0, my - ul + 0.5), (4.8, my - ul * 1.25), right_c, 16))
    c.mix(c.mask(poly(upper + mouth[::-1]), 0.3), darker(lip, 0.74), 0.86)
    lower = bez((left_c[0] + 1.6, left_c[1] + 0.4), (0.0, my + 2.0 * ll + smile), (right_c[0] - 1.6, right_c[1] + 0.4), 34)
    c.mix(c.mask(poly(mouth + lower[::-1]), 0.45), lip, 0.74)
    c.light(c.mask(ell(0.0, my + ll * 0.55 + smile * 0.6, 3.4, 0.85), 0.6), 0.14)
    c.light(c.mask(line(bez((-4.5, my - ul - 0.4), (0.0, my - ul + 0.4), (4.5, my - ul - 0.4)), 0.5), 0.4), 0.06)
    if teeth:
        upper_t = bez((-7.0, my + 0.5 - smile), (0.0, my + 1.6 + smile * 1.3), (7.0, my + 0.5 - smile), 20)
        lower_t = bez((-6.2, my + 1.5 - smile * 0.6), (0.0, my + 3.4 + smile * 1.5), (6.2, my + 1.5 - smile * 0.6), 20)
        c.mix(c.mask(poly(upper_t + lower_t[::-1]), 0.2), (0.93, 0.9, 0.84), 0.95)
        c.mul(c.mask(line(upper_t, 0.4), 0.2), 0.8)
    c.mix(c.mask(ribbon(mouth, profile(len(mouth), (0.0, 0.75), (0.5, 0.5), (1.0, 0.75))), 0.15), darker(lip, 0.3), 0.92)
    for corner, lift in ((left_c, lift_l), (right_c, lift_r)):
        c.mul(c.mask(ell(corner[0], corner[1], 1.0, 1.0), 0.5), 0.72)
        if lift > 1.0:
            s = -1 if corner[0] < 0 else 1
            c.mul(c.mask(line(bez((corner[0] + s * 0.6, corner[1] - 2.6), (corner[0] + s * 2.2, corner[1]),
                                  (corner[0] + s * 1.0, corner[1] + 2.4)), 0.5), 0.5), 0.84)
    c.mul(c.mask(ell(0.0, my + ll + 2.3, 5.8, 1.4), 1.1), 0.82)
    c.light(c.mask(ell(0.0, -FL.CHIN_EL - 1.0, 6.0, 3.0), 2.2), 0.06)
    if age:
        ey = -FL.EYE_EL
        for s in (-1, 1):
            c.mul(c.mask(line(bez((s * 6.0, base - 1.5), (s * 11.5, base + 4.5), (s * 12.8, my + 3.5)), 0.8), 0.9), 0.84)
            for k in range(3):
                y0 = ey - 1.2 + k * 1.5
                c.mul(c.mask(line([(s * 32.0, y0), (s * 35.5, y0 - 0.9 + k * 0.8)], 0.4), 0.35), 0.88)
            c.mul(c.mask(line(bez((s * 12.5, ey + 5.0), (s * 20.0, ey + 6.6), (s * 27.5, ey + 4.6)), 0.45), 0.6), 0.9)
        for k in range(3):
            y0 = -24.0 - k * 4.5
            c.mul(c.mask(line(bez((-15.0, y0 + 0.6), (0.0, y0 - 1.6), (15.0, y0 + 0.6)), 0.5), 0.6), 0.9)
    if moustache:
        band = bez((-15.5, my - 1.2), (0.0, my - 8.4), (15.5, my - 1.2), 30)
        widths = profile(len(band), (0.0, 0.8), (0.3, 3.8), (0.5, 4.3), (0.7, 3.8), (1.0, 0.8))
        c.mix(c.mask(ribbon([(x, y - 1.6) for x, y in band], widths), 0.45), brow, 0.7)
        for _ in range(170):
            t = float(r.random())
            i = min(int(t * (len(band) - 1)), len(band) - 1)
            x, y = band[i]
            s = -1 if x < 0 else 1
            y -= 1.6 + (r.random() - 0.5) * widths[i] * 0.9
            L = 1.4 + r.random() * 1.0
            c.mix(c.mask(ribbon([(x, y), (x + s * L * 0.45, y + L)], [0.28, 0.06]), 0.04),
                  darker(brow, 0.7 + r.random() * 0.6), 0.7)
    # Scalp under the hair, painted as hair so the gaps between clumps stay dark; the skin
    # just below the hairline a little shaded by it.
    hm, hl = hair_mask(c, style, r)
    c.mul(c.field(smoothstep(hl - 10.0, hl - 1.0, el) * (1.0 - hm)), 0.93)
    streak = soft_noise(c, [(260, 1.0)], r)[..., None]
    tone = np.array(hair_col, np.float32) * (1.0 + 0.18 * streak)
    c.a += (tone - c.a) * hm[..., None]
    return c.image()


# The lines texture: as many pixels per degree across as down (the UVs are the same as the
# face's, so any size works).
LINES_PX = (2048, 1024)


def face_lines(smirk=0.0, seed=1):
    """The lines each expression brings (face_lines_*): a multiplier per expression on the
    face's UVs, white where nothing changes: red for happy (smile lines from the nose to the
    mouth corners, the cheeks pushing up under the eyes, crinkles at the outer corners),
    green for focused (two short lines between the brows and a crease over the bridge) and
    blue for sad (folds across the middle of the forehead, the chin puckered, lines down
    from the mouth corners). The toon shader fades each in with its shape key."""
    r = np.random.default_rng(seed)
    c = Canvas(FACE_CANVAS[0] // 2, FACE_CANVAS[1] // 2, (-180.0, -90.0, 180.0, 90.0), (1.0, 1.0, 1.0),
               out=LINES_PX)
    H, F, S = (0.42, 1.0, 1.0), (1.0, 0.55, 1.0), (1.0, 1.0, 0.55)
    ey, my = -FL.EYE_EL, -FL.MOUTH_EL
    wing_x, wing_y = FL.NOSE_WING[0], -FL.NOSE_WING[1]
    for s in (-1, 1):
        # Happy: the fold from the nose wing round the mouth corner, deeper at its top.
        fold = bez((s * (wing_x + 0.8), wing_y - 0.6), (s * (FL.MOUTH_HALF + 3.6), my - 7.0),
                   (s * (FL.MOUTH_HALF + 2.6), my + 2.2), 30)
        c.mul(c.mask(ribbon(fold, profile(len(fold), (0.0, 1.3), (0.5, 1.1), (1.0, 0.3))), 0.7), H)
        lid = bez((s * (FL.EYE_INNER + 2.5), ey + FL.EYE_BOTTOM + 2.4), (s * FL.EYE_AZ, ey + FL.EYE_BOTTOM + 4.2),
                  (s * (FL.EYE_OUTER - 1.0), ey + FL.EYE_BOTTOM + 1.6), 24)
        c.mul(c.mask(ribbon(lid, profile(len(lid), (0.0, 0.2), (0.5, 0.7), (1.0, 0.3))), 0.6), mixc(H, (1, 1, 1), 0.3))
        for k in range(3):
            a = math.radians(-28.0 + k * 26.0 + float(r.uniform(-4.0, 4.0)))
            x0, y0 = s * (FL.EYE_OUTER + 1.6), ey + 0.4
            pts = [(x0, y0), (x0 + s * math.cos(a) * 3.4, y0 + math.sin(a) * 3.4)]
            c.mul(c.mask(ribbon(pts, [0.45, 0.1]), 0.3), mixc(H, (1, 1, 1), 0.2))
        # Focused: two short furrows between the brows, leaning in at the top.
        bx = FL.BROW[0][0]
        c.mul(c.mask(ribbon([(s * 1.9, -FL.BROW[0][1] + 2.6), (s * 1.4, -FL.BROW[0][1] - 1.6)], [0.75, 0.25]), 0.45), F)
        c.mul(c.mask(ribbon([(s * (bx - 1.0), -FL.BROW[0][1] + 2.2), (s * (bx + 2.0), -FL.BROW[0][1] + 3.2)],
                            [0.5, 0.15]), 0.5), mixc(F, (1, 1, 1), 0.3))
        # Sad: lines down from the mouth corners.
        down = [(s * (FL.MOUTH_HALF + 0.3), my + 0.8), (s * (FL.MOUTH_HALF + 1.6), my + 4.6)]
        c.mul(c.mask(ribbon(down, [0.7, 0.15]), 0.5), S)
    c.mul(c.mask(line([(-3.0, -FL.NOSE_TOP_EL + 0.5), (3.0, -FL.NOSE_TOP_EL + 0.5)], 0.45), 0.4), mixc(F, (1, 1, 1), 0.3))
    # Sad: short folds across the middle of the forehead, raised in the middle with the brows.
    for k in range(3):
        y0 = -FL.BROW[1][1] - 4.0 - k * 3.2
        w = 9.0 - k * 1.5
        fold = bez((-w, y0 + 0.4), (0.0, y0 - 1.8), (w, y0 + 0.4), 24)
        c.mul(c.mask(ribbon(fold, profile(len(fold), (0.0, 0.1), (0.5, 0.8), (1.0, 0.1))), 0.55), S)
    # Sad: the chin pushed up under the lower lip, a soft crease across it.
    c.mul(c.mask(ribbon(bez((-5.0, -FL.CHIN_EL - 4.4), (0.0, -FL.CHIN_EL - 6.0), (5.0, -FL.CHIN_EL - 4.4), 20),
                        profile(20, (0.0, 0.1), (0.5, 0.9), (1.0, 0.1))), 0.7), mixc(S, (1, 1, 1), 0.4))
    if smirk > 0.0:
        # A one-sided smile line stays a little even at rest on a smirker: deepen the happy
        # fold on the raised side (the left).
        fold = bez((-(wing_x + 0.8), wing_y - 0.6), (-(FL.MOUTH_HALF + 3.6), my - 7.0),
                   (-(FL.MOUTH_HALF + 2.6), my + 2.2), 30)
        c.mul(c.mask(ribbon(fold, profile(len(fold), (0.0, 0.8), (1.0, 0.2))), 0.6), mixc(H, (1, 1, 1), 0.5))
    # The grin, in the alpha: where it covers (alpha), red says teeth (1) or the dark inside
    # of the mouth (0). The happy shape key parts the lips over it.
    g = Canvas(c.w, c.h, (-180.0, -90.0, 180.0, 90.0), (0.0, 0.0, 0.0), out=c.out)
    w = FL.MOUTH_HALF - 1.2
    top = bez((-w, my + 0.1), (0.0, my - 1.6), (w, my + 0.1), 30)
    bottom = bez((w, my + 0.1), (0.0, my + 4.6), (-w, my + 0.1), 30)
    m_grin = g.mask(poly(top + bottom), 0.22)
    g.mix(m_grin, (1.0, 0.0, 0.0))
    teeth_edge = bez((w - 0.5, my + 0.5), (0.0, my + 2.7), (-(w - 0.5), my + 0.5), 30)
    g.mix(m_grin * g.mask(poly(top + teeth_edge), 0.1), (1.0, 0.9, 0.0))
    for k, x in enumerate((1.25, 3.6, 5.8, 7.8)):
        for sx in (-1, 1):
            g.mix(m_grin * g.mask(line([(sx * x, my - 1.2), (sx * x * 0.98, my + 1.6 - k * 0.25)], 0.22), 0.1),
                  (1.0, 0.74, 0.0))
    g.mix(m_grin * g.mask(line(top, 0.35), 0.15), (1.0, 0.45, 0.0))  # the upper lip's shadow on the teeth
    cov = np.clip(g.a[..., 0], 0.0, 1.0)
    c.a[..., 0] = c.a[..., 0] * (1.0 - cov) + g.a[..., 1] * cov
    rgb = c.image()
    alpha = Image.fromarray((cov * 255).astype(np.uint8)).resize(c.out, Image.LANCZOS)
    return Image.merge("RGBA", (*rgb.split(), alpha))


# --- Hair, skin -------------------------------------------------------------------

def hair(colour, grey=0.0, seed=3, sheen=(0.07, 0.08, 0.1)):
    """Strands along v (root at the top, tip at the bottom), tileable across u: darker
    roots, lighter tips, and a sheen band (the ring of light on hair) broken up strand by
    strand, with a cool tint on dark hair."""
    r = np.random.default_rng(seed)
    w, h = 128, 256
    col = np.array(colour, np.float32)
    strands = r.normal(0.0, 1.0, (w,)).astype(np.float32)
    strands = (strands + np.roll(strands, 1) + np.roll(strands, -1)) / 3.0
    # Strands wander a little sideways along their length.
    shift = (np.sin(np.linspace(0, math.tau * 1.5, h)) * 3.0).astype(int)
    idx = (np.arange(w)[None, :] + shift[:, None]) % w
    s = strands[idx][..., None]
    a = col * (1.0 + 0.24 * s)
    v = np.linspace(0.0, 1.0, h)[:, None, None]
    a *= 0.62 + 0.38 * smoothstep(0.0, 0.3, v)
    # Lighter toward the tips.
    a *= 1.0 + 0.3 * smoothstep(0.55, 1.0, v)
    # The sheen band, its edge shifted strand by strand.
    sh = col * 2.6 + np.array(sheen, np.float32)
    jitter = (strands[idx][..., None] * 0.035)
    band = np.exp(-((v - 0.36 + jitter) / 0.075) ** 2) * (0.5 + 0.5 * np.clip(s * 0.7 + 0.5, 0, 1))
    a += (sh - a) * band * 0.55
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
        self.c = Canvas(px * 2, px * 2, (0.0, 0.0, 1.0, 1.0), (FOLD_NEUTRAL,) * 3, out=(px, px))
        self.r = np.random.default_rng(seed)

    def _wrapped(self, pts, fn):
        return shapes(*[fn([(x + du, y) for x, y in pts]) for du in (-1.0, 0.0, 1.0)])

    def crease(self, pts, width, depth, blur=None, ridge=0.5, ridge_side=(0.0, -1.0)):
        """A dark soft line with a lit ridge beside it (ridge_side: offset direction)."""
        depth = min(depth * FOLD_DEPTH, 0.6)
        b = blur if blur is not None else width * 0.8
        self.c.mul(self.c.mask(self._wrapped(pts, lambda p: line(p, width)), b), 1.0 - depth)
        if ridge > 0.0:
            ox, oy = ridge_side[0] * width * 1.4, ridge_side[1] * width * 1.4
            lit = [(x + ox, y + oy) for x, y in pts]
            self.c.light(self.c.mask(self._wrapped(lit, lambda p: line(p, width * 0.8)), b * 1.2), depth * ridge)

    def band(self, y0, y1, depth, blur):
        self.c.mul(self.c.mask(rect(-0.1, y0, 1.1, y1), blur), 1.0 - min(depth * FOLD_DEPTH, 0.6))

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
    img = stripes(w, cream, [((0.83, 0.8, 0.71), 0.0, 0.35)], pitch=1.0 / 32).resize((w, h))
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
# uses the same values for the plain-coloured parts (hands, ears).
SKIN = {
    "main_boy": (0.53, 0.35, 0.25),
    "helper_boy": (0.56, 0.37, 0.26),
    "rival_kid": (0.7, 0.5, 0.37),
    "uncle": (0.62, 0.43, 0.31),
}
HAIR = {"black": (0.07, 0.06, 0.06), "brown": (0.26, 0.16, 0.1), "grey": (0.3, 0.29, 0.28)}


def main():
    only_faces = "faces" in sys.argv[1:]
    # Faces.
    save(face(SKIN["main_boy"], HAIR["black"], "messy", brow_tilt=1.6, brow_thick=1.1, seed=1), "face_main_boy")
    save(face(SKIN["helper_boy"], HAIR["black"], "short", brow_tilt=-0.9, smile=0.7, teeth=True, blush=0.17,
              seed=2), "face_helper_boy")
    save(face(SKIN["rival_kid"], HAIR["brown"], "spiky", brow=(0.2, 0.12, 0.08), iris=(0.22, 0.13, 0.07),
              brow_tilt=3.0, smirk=0.8, freckles=0.6, seed=3), "face_rival_kid")
    save(face(SKIN["uncle"], HAIR["grey"], "receding", brow=(0.32, 0.3, 0.29), brow_thick=1.15, moustache=True,
              smile=0.45, age=True, blush=0.1, seed=4), "face_uncle")
    for name, smirk in (("main_boy", 0.0), ("helper_boy", 0.0), ("rival_kid", 0.8), ("uncle", 0.0)):
        save_rgba(face_lines(smirk, seed=len(name)), "face_lines_" + name)
    if only_faces:
        return
    for name, tone in SKIN.items():
        save(skin_tile(tone, seed=len(name)), "skin_" + name)
    save(hair(HAIR["black"]), "hair_black")
    save(hair(HAIR["brown"], seed=4, sheen=(0.12, 0.08, 0.04)), "hair_brown")
    save(hair(HAIR["grey"], grey=0.45, seed=5, sheen=(0.1, 0.1, 0.1)), "hair_grey")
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
    # Helper boy (references: the younger boy): a muted brick-red shirt with darker and cream
    # stripes, navy denim shorts.
    save(stripes(128, (0.62, 0.3, 0.24),
                 [((0.47, 0.2, 0.16), 0.0, 0.3), ((0.88, 0.78, 0.66), 0.5, 0.07), ((0.4, 0.17, 0.14), 0.75, 0.04)],
                 pitch=0.25), "shirt_brick")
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
    # Uncle: off-white panjabi with a faint woven stripe, blue-green checked lungi.
    save(panjabi(), "panjabi_wrap")
    save(stripes(128, (0.9, 0.87, 0.78), [((0.83, 0.8, 0.71), 0.0, 0.35)], pitch=0.125), "cloth_panjabi")
    save(plaid(256, (0.42, 0.52, 0.52),
               bands=[((0.2, 0.27, 0.38), 0.0, 0.3), ((0.55, 0.62, 0.58), 0.55, 0.15)],
               lines=[((0.88, 0.86, 0.8), 0.4, 0.035), ((0.12, 0.15, 0.2), 0.8, 0.04)], pitch=0.5),
         "lungi_plaid")
    save(top_folds("panjabi", torso=(0.0, 0.4), skirt=(0.4, 0.7), long_sleeve=True, seed=51), "folds_uncle_top")
    save(bottom_folds("lungi", seed=52), "folds_uncle_bottom")


if __name__ == "__main__":
    main()
