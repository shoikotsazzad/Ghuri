"""Paints the character textures (faces, hair, outfit fabrics) into
assets/characters/textures/. Original work, drawn from simple shapes: colours
and patterns follow the character references, but no photo is used.

Run with the system Python (needs Pillow and numpy), before make_characters.py:
    python3 tools/blender/paint_outfits.py

Texture conventions (make_characters.py maps the UVs to match):
  face_*   wraps once around the head: u = 0.5 at the front, v = 0 at the top.
  *_wrap   wraps once around the torso: u = 0.5 at the front centre, v = 0 at the
           shoulders, 1 at the hem.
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


def rgb(c):
    return tuple(int(round(v * 255)) for v in c)


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    img.convert("RGB").save(os.path.join(OUT, name + ".png"))
    print("wrote", name)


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


# --- Faces -------------------------------------------------------------------

def face(name, skin, brow=(0.05, 0.04, 0.04), iris=(0.16, 0.09, 0.06), lip=(0.42, 0.2, 0.17),
         brow_tilt=0.0, moustache=False, smile=0.0, age_lines=False):
    s = 256
    img = Image.new("RGB", (s, s), rgb(skin))
    d = ImageDraw.Draw(img)
    cx = s // 2
    shade = tuple(int(v * 0.86) for v in rgb(skin))
    light = tuple(min(255, int(v * 1.08)) for v in rgb(skin))
    # Soft shapes first: cheeks and nose shading.
    d.ellipse([cx - 30, 150, cx - 12, 166], fill=light)
    d.ellipse([cx + 12, 150, cx + 30, 166], fill=light)
    d.polygon([(cx - 3, 136), (cx + 3, 136), (cx + 6, 160), (cx - 6, 160)], fill=shade)
    d.ellipse([cx - 8, 156, cx + 8, 164], fill=shade)
    img = img.filter(ImageFilter.GaussianBlur(2.5))
    d = ImageDraw.Draw(img)
    for side in (-1, 1):
        ex = cx + side * 15
        # Eye: white almond, dark iris, dark upper lid line.
        d.ellipse([ex - 7, 133, ex + 7, 141], fill=(236, 230, 220))
        d.ellipse([ex - 4, 132, ex + 4, 141], fill=rgb(iris))
        d.ellipse([ex - 2, 134, ex + 1, 137], fill=(250, 245, 240))
        d.line([(ex - 8, 134), (ex, 131), (ex + 8, 134)], fill=(30, 22, 20), width=2)
        # Brow: thick; brow_tilt lowers the inner end for a determined look.
        d.line([(cx + side * 7, 122 + int(brow_tilt)), (cx + side * 24, 120 - int(brow_tilt * 0.4))],
               fill=rgb(brow), width=4)
        if age_lines:
            d.line([(ex - 6, 146), (ex + 5, 147)], fill=shade, width=1)
    # Mouth.
    my = 180
    if smile > 0:
        d.arc([cx - 13, my - 10, cx + 13, my + 6], 20, 160, fill=rgb(lip), width=3)
    else:
        d.line([(cx - 11, my), (cx + 11, my)], fill=rgb(lip), width=3)
    d.line([(cx - 7, my + 4), (cx + 7, my + 4)], fill=tuple(int(v * 0.95) for v in rgb(skin)), width=2)
    if moustache:
        d.polygon([(cx - 18, my - 4), (cx - 3, my - 9), (cx + 3, my - 9), (cx + 18, my - 4),
                   (cx + 14, my - 1), (cx, my - 4), (cx - 14, my - 1)], fill=rgb(brow))
    return img


def hair(colour, grey=0.0):
    s = 128
    a = np.zeros((s, s, 3), np.float32) + np.array(colour, np.float32)
    # Strands: streaks along v (down the head), tileable along u.
    cols = rng.normal(0.0, 0.18, (1, s, 1))
    cols = (cols + np.roll(cols, 1, 1) + np.roll(cols, -1, 1)) / 3.0
    a = a * (1.0 + cols) + rng.normal(0.0, 0.04, (s, s, 1))
    if grey > 0.0:
        mask = rng.random((1, s, 1)) < grey
        a = np.where(mask, a * 0.4 + np.array([0.62, 0.6, 0.58]) * 0.6, a)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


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


def main():
    # Faces (skin tones from the references: main boy darkest, rival lightest).
    save(face("main", (0.45, 0.28, 0.19), brow_tilt=3), "face_main_boy")
    save(face("helper", (0.48, 0.31, 0.21), smile=1.0), "face_helper_boy")
    save(face("rival", (0.66, 0.45, 0.32), brow=(0.18, 0.11, 0.07), brow_tilt=5, iris=(0.2, 0.12, 0.07)),
         "face_rival_kid")
    save(face("uncle", (0.58, 0.39, 0.27), brow=(0.25, 0.23, 0.22), moustache=True, smile=1.0, age_lines=True),
         "face_uncle")
    save(hair((0.06, 0.05, 0.05)), "hair_black")
    save(hair((0.25, 0.15, 0.09)), "hair_brown")
    save(hair((0.2, 0.19, 0.19), grey=0.45), "hair_grey")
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
    # Helper boy: light shirt with faint stripes, grey shorts.
    stripe = plain(128, (0.84, 0.82, 0.74), 0.04, 0.015)
    sd = ImageDraw.Draw(stripe)
    for x in range(0, 128, 16):
        sd.line([(x, 0), (x, 128)], fill=rgb((0.72, 0.74, 0.76)), width=2)
    save(stripe, "shirt_light")
    save(plain(128, (0.36, 0.37, 0.36), 0.08, 0.04), "cloth_shorts_grey")
    # Rival: orange #7 jersey, black sports shorts with white stripes, sneakers.
    save(jersey(), "jersey7_wrap")
    save(jersey_sleeve(), "jersey_sleeve")
    save(sport_shorts(), "shorts_sport_wrap")
    save(sneaker_top(), "sneaker_top")
    # Uncle: off-white panjabi, blue-green checked lungi.
    save(panjabi(), "panjabi_wrap")
    save(plain(128, (0.9, 0.87, 0.78), 0.035, 0.015), "cloth_panjabi")
    save(plaid(256, (0.42, 0.52, 0.52),
               bands=[((0.2, 0.27, 0.38), 0.0, 0.3), ((0.55, 0.62, 0.58), 0.55, 0.15)],
               lines=[((0.88, 0.86, 0.8), 0.4, 0.035), ((0.12, 0.15, 0.2), 0.8, 0.04)], pitch=0.5),
         "lungi_plaid")


if __name__ == "__main__":
    main()
