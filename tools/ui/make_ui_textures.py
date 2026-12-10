"""Paint the few UI textures the theme needs: toggle switches and the slider knob.

Original art, drawn from simple shapes (no third-party images). Colours follow the
Sprint 3B UI palette (see tools/ui/make_theme.gd).

Run from the project root:  python3 tools/ui/make_ui_textures.py
Writes assets/ui/toggle_on.png, toggle_off.png, knob.png, knob_hover.png, and gloss.png
(a white top-light for buttons and cards, used as a 9-patch with 14 px margins).
"""
from PIL import Image, ImageDraw

OUT = "assets/ui"
SS = 4  # supersampling for smooth edges

CREAM = (247, 236, 216)
TEAL = (54, 194, 176)
SLATE_LIGHT = (38, 52, 75)
SHADOW = (8, 12, 20)


def canvas(w, h):
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def finish(img, w, h, name):
    img.resize((w, h), Image.LANCZOS).save(f"{OUT}/{name}")
    print(f"{OUT}/{name}")


def toggle(on):
    w, h = 52, 28
    img = canvas(w, h)
    d = ImageDraw.Draw(img)
    r = h * SS // 2
    track = TEAL + (255,) if on else SLATE_LIGHT + (255,)
    border = (120, 230, 214, 255) if on else CREAM + (90,)
    d.rounded_rectangle([SS, SS, w * SS - SS, h * SS - SS], radius=r - SS, fill=track,
                        outline=border, width=SS)
    knob_r = (h * SS) // 2 - 4 * SS
    cx = w * SS - r if on else r
    cy = h * SS // 2
    # Soft drop shadow under the knob.
    d.ellipse([cx - knob_r, cy - knob_r + SS, cx + knob_r, cy + knob_r + SS], fill=SHADOW + (90,))
    knob = CREAM + (255,) if on else CREAM + (210,)
    d.ellipse([cx - knob_r, cy - knob_r, cx + knob_r, cy + knob_r], fill=knob)
    finish(img, w, h, "toggle_on.png" if on else "toggle_off.png")


def knob(hover):
    s = 24
    img = canvas(s, s)
    d = ImageDraw.Draw(img)
    c = s * SS // 2
    r = c - 2 * SS
    d.ellipse([c - r, c - r + SS, c + r, c + r + SS], fill=SHADOW + (110,))
    if hover:
        d.ellipse([c - r, c - r, c + r, c + r], fill=TEAL + (255,))
        r2 = r - 3 * SS
        d.ellipse([c - r2, c - r2, c + r2, c + r2], fill=CREAM + (255,))
    else:
        d.ellipse([c - r, c - r, c + r, c + r], fill=CREAM + (255,))
        r2 = r - 7 * SS
        d.ellipse([c - r2, c - r2, c + r2, c + r2], fill=TEAL + (255,))
    finish(img, s, s, "knob_hover.png" if hover else "knob.png")


def gloss():
    """Rounded 64 x 64 white top-light: strong along the top edge, gone by mid-height.
    The theme tints it and draws it as a 9-patch over button fills (14 px margins)."""
    s = 64
    img = canvas(s, s)
    mask = Image.new("L", (s * SS, s * SS), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, s * SS - 1, s * SS - 1], radius=10 * SS, fill=255)
    grad = Image.new("L", (s * SS, s * SS), 0)
    gd = ImageDraw.Draw(grad)
    for y in range(s * SS):
        t = y / (s * SS)
        a = 0.0 if t > 0.56 else (1.0 - t / 0.56) ** 1.6
        if t < 0.05:  # a brighter rim right at the top edge
            a = min(1.0, a + (0.05 - t) / 0.05 * 0.6)
        gd.line([(0, y), (s * SS, y)], fill=int(255 * a))
    alpha = Image.composite(grad, Image.new("L", grad.size, 0), mask)
    img.paste((255, 255, 255, 255), (0, 0, s * SS, s * SS))
    img.putalpha(alpha)
    finish(img, s, s, "gloss.png")


if __name__ == "__main__":
    gloss()
    toggle(True)
    toggle(False)
    knob(False)
    knob(True)
