"""Paint the alpha-cutout foliage textures used by TreeProp and ScatterProp.

Run from the project root:  python3 tools/textures/make_foliage.py
Writes assets/textures/foliage/*.png. Everything is drawn here from simple shapes
(no photos), so the images are original and free to ship. Colours are light
yellow-greens; the shaders multiply them by each plant's palette colour.
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "assets" / "textures" / "foliage"
SS = 2  # supersampling: draw at 2x, then shrink for soft edges

LEAF_GREENS = [(118, 150, 58), (139, 168, 66), (160, 182, 78), (98, 132, 50), (176, 190, 92), (128, 160, 70)]
DRY = [(196, 178, 112), (176, 160, 98), (210, 196, 136), (160, 150, 86)]


def jitter(c, amount, rng):
    return tuple(max(0, min(255, int(v + rng.uniform(-amount, amount)))) for v in c)


def leaf_polygon(base, angle, length, width, bend, steps=10):
    """Points of a lanceolate leaf from `base`, pointing at `angle` (radians)."""
    left, right = [], []
    for i in range(steps + 1):
        t = i / steps
        w = width * math.sin(math.pi * min(t * 1.15, 1.0)) * (1.0 - 0.35 * t)
        a = angle + bend * t * t
        cx = base[0] + math.cos(angle) * length * t + math.cos(a) * 0.0
        cy = base[1] + math.sin(angle) * length * t
        # bend the leaf sideways as it goes out
        cx += -math.sin(angle) * bend * length * 0.25 * t * t
        cy += math.cos(angle) * bend * length * 0.25 * t * t
        nx, ny = -math.sin(a), math.cos(a)
        left.append((cx + nx * w, cy + ny * w))
        right.append((cx - nx * w, cy - ny * w))
    tip = right[-1]
    return left + [tip] + right[::-1], (base, (left[-1][0] * 0.5 + tip[0] * 0.5, left[-1][1] * 0.5 + tip[1] * 0.5))


def draw_leaf(d, base, angle, length, width, bend, color, rng):
    poly, rib = leaf_polygon(base, angle, length, width, bend)
    d.polygon(poly, fill=color + (255,))
    # light side and a darker midrib, for a painted look
    half = poly[: len(poly) // 2 + 1]
    light = jitter(tuple(min(255, int(v * 1.12)) for v in color), 6, rng)
    d.polygon(half + [rib[0]], fill=light + (255,))
    dark = tuple(int(v * 0.72) for v in color)
    d.line([rib[0], rib[1]], fill=dark + (255,), width=max(1, int(width * 0.18)))


def broad_leaves(size=512, seed=7):
    """Mango-like leaf clump: dense elongated leaves radiating from a few
    sub-clumps, with an irregular outline that stays inside the card."""
    rng = random.Random(seed)
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    centre = (s * 0.5, s * 0.52)
    blobs = [(centre, 0.27 * s)]
    for _ in range(5):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.14, 0.24) * s
        blobs.append(((centre[0] + math.cos(a) * r, centre[1] + math.sin(a) * r * 0.85), rng.uniform(0.14, 0.2) * s))
    for (bx, by), _ in blobs[1:]:
        d.line([centre, (bx, by)], fill=(84, 66, 44, 255), width=int(0.007 * s))
    # back leaves darker, front leaves lighter
    leaves = []
    for (bx, by), br in blobs:
        for _ in range(int(br / s * 520)):
            a = rng.uniform(0, math.tau)
            r = br * math.sqrt(rng.random()) * 0.7
            leaves.append((bx + math.cos(a) * r, by + math.sin(a) * r, a, rng.random()))
    leaves.sort(key=lambda l: l[3])
    for x, y, a, depth in leaves:
        base = jitter(rng.choice(LEAF_GREENS), 12, rng)
        shade = 0.72 + 0.4 * depth
        col = tuple(max(0, min(255, int(v * shade))) for v in base)
        la = a + rng.uniform(-0.6, 0.6)
        draw_leaf(d, (x, y), la, rng.uniform(0.075, 0.11) * s, rng.uniform(0.017, 0.025) * s,
                  rng.uniform(-0.6, 0.6), col, rng)
    return img.resize((size, size), Image.LANCZOS)


def palm_frond(width=1024, height=256, seed=11):
    """Feather frond, laid along +x: a rachis with drooping leaflets on both sides."""
    rng = random.Random(seed)
    w, h = width * SS, height * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    mid = h * 0.5
    n = 46
    for i in range(n):
        t = 0.04 + 0.95 * i / n
        x = w * t
        reach = h * 0.46 * math.sin(math.pi * min(t * 1.05, 1.0)) ** 0.6 * (1.0 - 0.25 * t)
        for side in (-1, 1):
            a = math.atan2(side * 1.0, 0.55 + 0.4 * t)  # leaflets angle out and forward
            col = jitter(rng.choice(LEAF_GREENS), 12, rng)
            draw_leaf(d, (x, mid), a, reach / max(abs(math.sin(a)), 0.3), h * 0.022,
                      side * rng.uniform(0.1, 0.35), col, rng)
    d.line([(0, mid), (w, mid)], fill=(120, 116, 60, 255), width=int(h * 0.03))
    return img.resize((width, height), Image.LANCZOS)


def bamboo_leaves(size=512, seed=23):
    """Sprays of narrow bamboo leaves hanging from thin twigs."""
    rng = random.Random(seed)
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for _ in range(9):
        start = (rng.uniform(0.25, 0.75) * s, rng.uniform(0.05, 0.45) * s)
        twig_a = rng.uniform(math.pi * 0.15, math.pi * 0.85)
        tl = rng.uniform(0.25, 0.45) * s
        end = (start[0] + math.cos(twig_a) * tl, start[1] + math.sin(twig_a) * tl)
        d.line([start, end], fill=(120, 130, 60, 255), width=int(0.005 * s))
        for i in range(9):
            t = rng.uniform(0.1, 1.0)
            p = (start[0] + (end[0] - start[0]) * t, start[1] + (end[1] - start[1]) * t)
            la = math.pi * 0.5 + rng.uniform(-0.9, 0.9)
            draw_leaf(d, p, la, rng.uniform(0.16, 0.26) * s, rng.uniform(0.012, 0.018) * s,
                      rng.uniform(-0.4, 0.4), jitter(rng.choice(LEAF_GREENS[1:]), 14, rng), rng)
    return img.resize((size, size), Image.LANCZOS)


def grass_tuft(size=256, seed=31, dry=True):
    """A tuft of grass blades fanning up from the bottom centre."""
    rng = random.Random(seed)
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cols = DRY if dry else LEAF_GREENS
    for _ in range(70):
        base = (s * 0.5 + rng.uniform(-0.18, 0.18) * s, s)
        a = -math.pi * 0.5 + rng.uniform(-0.75, 0.75)
        draw_leaf(d, base, a, rng.uniform(0.45, 0.95) * s, rng.uniform(0.008, 0.016) * s,
                  rng.uniform(-0.8, 0.8), jitter(rng.choice(cols), 16, rng), rng)
    return img.resize((size, size), Image.LANCZOS)


def bleed(img):
    """Fill transparent pixels with nearby leaf colour (alpha stays 0), so mipmaps
    and filtering don't pull dark fringes into the cut-out edges."""
    rgb = img.convert("RGB")
    alpha = img.getchannel("A")
    blur = img.copy()
    for r in (2, 6, 16):
        b = img.filter(ImageFilter.GaussianBlur(r))
        a = b.getchannel("A").point(lambda v: 255 if v > 2 else 0)
        # un-premultiply roughly: keep colour where the blur saw leaves
        blur = Image.composite(blur, b.convert("RGBA"), blur.getchannel("A").point(lambda v: 255 if v > 0 else 0))
        blur.putalpha(ImageChops_max(blur.getchannel("A"), a))
    out = Image.composite(rgb, blur.convert("RGB"), alpha.point(lambda v: 255 if v > 0 else 0))
    out.putalpha(alpha)
    return out


def ImageChops_max(a, b):
    from PIL import ImageChops
    return ImageChops.lighter(a, b)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    items = {
        "leaves_broad.png": broad_leaves(),
        "palm_frond.png": palm_frond(),
        "bamboo_leaves.png": bamboo_leaves(),
        "grass_dry.png": grass_tuft(dry=True),
        "grass_green.png": grass_tuft(seed=37, dry=False),
    }
    for name, img in items.items():
        bleed(img).save(OUT / name)
        print("wrote", OUT / name, img.size)


if __name__ == "__main__":
    main()
