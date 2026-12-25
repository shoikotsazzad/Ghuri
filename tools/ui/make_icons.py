"""Draw the game's icon set: original glyphs, no third-party images.

Every icon is a white glyph on a transparent square (the theme tints it), and every one also
gets a framed copy for buttons: the glyph in cream inside a diamond (the ghuri's shape) with a
dark glass fill, a warm inner glow and a cream edge. UiFx swaps a button's plain icon for its
framed copy, so scenes only name the plain one.

Run from the project root:  python3 tools/ui/make_icons.py
Writes assets/ui/icons/<name>.png (96 px) and assets/ui/icons/framed/<name>.png (112 px).
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = "assets/ui/icons"
SIZE = 96
FRAMED = 112
SS = 4  # supersampling

CREAM = (247, 236, 216)
ACCENT = (239, 106, 58)
GLASS_TOP = (44, 59, 87)
GLASS_BOTTOM = (13, 20, 32)
OUTLINE = (6, 10, 18)


class Glyph:
    """A white-on-black mask drawn in unit coordinates (0..1 across the canvas)."""

    def __init__(self, px):
        self.px = px
        self.m = Image.new("L", (px, px), 0)
        self.d = ImageDraw.Draw(self.m)

    def p(self, x, y):
        return (x * self.px, y * self.px)

    def pts(self, pts):
        return [self.p(x, y) for x, y in pts]

    def w(self, v):
        return max(1, int(v * self.px))

    def poly(self, pts, on=True):
        self.d.polygon(self.pts(pts), fill=255 if on else 0)

    def line(self, pts, width, on=True, round_caps=True):
        self.d.line(self.pts(pts), fill=255 if on else 0, width=self.w(width), joint="curve")
        if round_caps:
            for x, y in (pts[0], pts[-1]):
                self.circle(x, y, width / 2, on)

    def circle(self, x, y, r, on=True):
        self.d.ellipse([self.p(x - r, y - r), self.p(x + r, y + r)], fill=255 if on else 0)

    def ring(self, x, y, r, width, on=True):
        self.d.ellipse([self.p(x - r, y - r), self.p(x + r, y + r)], outline=255 if on else 0, width=self.w(width))

    def arc(self, x, y, r, a0, a1, width, on=True):
        self.d.arc([self.p(x - r, y - r), self.p(x + r, y + r)], a0, a1, fill=255 if on else 0, width=self.w(width))

    def rect(self, x0, y0, x1, y1, radius=0.0, on=True):
        self.d.rounded_rectangle([self.p(x0, y0), self.p(x1, y1)], radius=radius * self.px, fill=255 if on else 0)

    def star(self, x, y, r_out, r_in, n, on=True, turn=-90.0):
        pts = []
        for i in range(n * 2):
            r = r_out if i % 2 == 0 else r_in
            a = math.radians(turn + 180.0 * i / n)
            pts.append((x + math.cos(a) * r, y + math.sin(a) * r))
        self.poly(pts, on)


def bez(p0, p1, p2, n=24):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
             (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]) for t in (i / n for i in range(n + 1))]


def octagon(cx, cy, rx, ry, k=0.4):
    return [(cx - rx * k, cy - ry), (cx + rx * k, cy - ry), (cx + rx, cy - ry * k), (cx + rx, cy + ry * k),
            (cx + rx * k, cy + ry), (cx - rx * k, cy + ry), (cx - rx, cy + ry * k), (cx - rx, cy - ry * k)]


# ---------------------------------------------------------------- glyphs
def play(g):
    pts = [(0.3, 0.17), (0.84, 0.5), (0.3, 0.83)]
    g.poly(pts)
    g.line(pts + [pts[0]], 0.07)


def back(g):
    g.line([(0.84, 0.5), (0.3, 0.5)], 0.14)
    g.poly([(0.1, 0.5), (0.46, 0.17), (0.46, 0.83)])


def home(g):
    g.poly([(0.5, 0.1), (0.93, 0.48), (0.07, 0.48)])
    g.rect(0.2, 0.42, 0.8, 0.88, 0.03)
    g.rect(0.41, 0.6, 0.59, 0.88, 0.02, on=False)


def quit_(g):
    g.arc(0.5, 0.55, 0.32, -55, 235, 0.12)
    g.line([(0.5, 0.13), (0.5, 0.48)], 0.13)


def exit_(g):
    g.rect(0.14, 0.1, 0.56, 0.9, 0.03)
    g.rect(0.22, 0.18, 0.48, 0.82, 0.01, on=False)
    g.line([(0.42, 0.5), (0.8, 0.5)], 0.12)
    g.poly([(0.95, 0.5), (0.72, 0.3), (0.72, 0.7)])


def settings(g):
    cx, cy = 0.5, 0.5
    for i in range(8):
        a = math.radians(i * 45)
        dx, dy = math.cos(a), math.sin(a)
        nx, ny = -dy, dx
        w, r0, r1 = 0.085, 0.24, 0.45
        g.poly([(cx + dx * r0 + nx * w, cy + dy * r0 + ny * w), (cx + dx * r1 + nx * w * 0.8, cy + dy * r1 + ny * w * 0.8),
                (cx + dx * r1 - nx * w * 0.8, cy + dy * r1 - ny * w * 0.8), (cx + dx * r0 - nx * w, cy + dy * r0 - ny * w)])
    g.circle(cx, cy, 0.32)
    g.circle(cx, cy, 0.13, on=False)


def profile(g):
    g.circle(0.5, 0.31, 0.19)
    g.d.ellipse([g.p(0.14, 0.56), g.p(0.86, 1.2)], fill=255)
    g.rect(0.0, 0.9, 1.0, 1.0, on=False)
    g.d.ellipse([g.p(0.3, 0.5), g.p(0.7, 0.56)], fill=0)


def shop(g):
    # A stall: scalloped awning over a counter, a small kite hung in the window.
    g.rect(0.1, 0.16, 0.9, 0.36, 0.02)
    for i in range(5):
        g.circle(0.18 + i * 0.16, 0.37, 0.08)
    g.rect(0.16, 0.42, 0.84, 0.88, 0.02)
    g.rect(0.26, 0.5, 0.74, 0.76, 0.01, on=False)
    g.poly([(0.5, 0.53), (0.6, 0.62), (0.5, 0.73), (0.4, 0.62)])


def restart(g):
    g.arc(0.5, 0.52, 0.31, 40, 320, 0.12)
    a = math.radians(320)
    px, py = 0.5 + math.cos(a) * 0.31, 0.52 + math.sin(a) * 0.31
    tx, ty = -math.sin(a), math.cos(a)  # direction the arc runs at its end
    nx, ny = -ty, tx
    g.poly([(px - tx * 0.17, py - ty * 0.17), (px + nx * 0.16 + tx * 0.02, py + ny * 0.16 + ty * 0.02),
            (px - nx * 0.16 + tx * 0.02, py - ny * 0.16 + ty * 0.02)])


def pause(g):
    g.rect(0.25, 0.18, 0.43, 0.82, 0.04)
    g.rect(0.57, 0.18, 0.75, 0.82, 0.04)


def trophy(g):
    g.arc(0.25, 0.36, 0.16, 90, 270, 0.08)
    g.arc(0.75, 0.36, 0.16, -90, 90, 0.08)
    g.poly([(0.22, 0.14), (0.78, 0.14), (0.72, 0.42), (0.58, 0.58), (0.42, 0.58), (0.28, 0.42)])
    g.rect(0.44, 0.56, 0.56, 0.74)
    g.rect(0.26, 0.74, 0.74, 0.88, 0.03)
    g.star(0.5, 0.33, 0.1, 0.045, 5, on=False)


def star(g):
    g.star(0.5, 0.54, 0.46, 0.2, 5)


def medal(g):
    g.poly([(0.26, 0.06), (0.42, 0.06), (0.56, 0.42), (0.42, 0.48)])
    g.poly([(0.74, 0.06), (0.58, 0.06), (0.44, 0.42), (0.58, 0.48)])
    g.circle(0.5, 0.64, 0.26)
    g.star(0.5, 0.65, 0.15, 0.065, 5, on=False)


def locked(g):
    g.arc(0.5, 0.36, 0.2, 180, 360, 0.1)
    g.rect(0.29, 0.34, 0.39, 0.46)
    g.rect(0.61, 0.34, 0.71, 0.46)
    g.rect(0.18, 0.44, 0.82, 0.9, 0.05)
    g.circle(0.5, 0.62, 0.075, on=False)
    g.rect(0.47, 0.62, 0.53, 0.77, on=False)


def unlocked(g):
    g.arc(0.64, 0.3, 0.2, 180, 360, 0.1)
    g.rect(0.75, 0.29, 0.85, 0.44)
    g.rect(0.18, 0.44, 0.82, 0.9, 0.05)
    g.circle(0.5, 0.62, 0.075, on=False)
    g.rect(0.47, 0.62, 0.53, 0.77, on=False)


def check(g):
    g.line([(0.14, 0.52), (0.39, 0.77), (0.87, 0.24)], 0.16)


def close(g):
    g.line([(0.2, 0.2), (0.8, 0.8)], 0.16)
    g.line([(0.8, 0.2), (0.2, 0.8)], 0.16)


def info(g):
    g.ring(0.5, 0.5, 0.42, 0.1)
    g.circle(0.5, 0.29, 0.07)
    g.rect(0.44, 0.41, 0.56, 0.75, 0.02)


def warning(g):
    pts = [(0.5, 0.1), (0.93, 0.86), (0.07, 0.86)]
    g.poly(pts)
    g.line(pts + [pts[0]], 0.08)
    g.rect(0.455, 0.35, 0.545, 0.62, 0.02, on=False)
    g.circle(0.5, 0.73, 0.055, on=False)


def target(g):
    g.ring(0.5, 0.5, 0.34, 0.09)
    g.circle(0.5, 0.5, 0.1)
    for a, b in (((0.5, 0.02), (0.5, 0.24)), ((0.5, 0.76), (0.5, 0.98)), ((0.02, 0.5), (0.24, 0.5)), ((0.76, 0.5), (0.98, 0.5))):
        g.line([a, b], 0.09, round_caps=False)


def gamepad(g):
    g.rect(0.08, 0.28, 0.92, 0.66, 0.16)
    g.circle(0.25, 0.66, 0.15)
    g.circle(0.75, 0.66, 0.15)
    g.rect(0.2, 0.44, 0.38, 0.5, on=False)
    g.rect(0.26, 0.38, 0.32, 0.56, on=False)
    g.circle(0.66, 0.42, 0.045, on=False)
    g.circle(0.76, 0.52, 0.045, on=False)


def audio(g):
    g.poly([(0.1, 0.37), (0.3, 0.37), (0.54, 0.16), (0.54, 0.84), (0.3, 0.63), (0.1, 0.63)])
    g.arc(0.52, 0.5, 0.2, -50, 50, 0.08)
    g.arc(0.52, 0.5, 0.36, -50, 50, 0.08)


def stats(g):
    g.rect(0.12, 0.46, 0.3, 0.86, 0.02)
    g.rect(0.41, 0.2, 0.59, 0.86, 0.02)
    g.rect(0.7, 0.58, 0.88, 0.86, 0.02)


def kite(g):
    top, right, bot, left = (0.5, 0.05), (0.86, 0.4), (0.5, 0.86), (0.14, 0.4)
    g.poly([top, right, bot, left])
    g.line([top, bot], 0.035, on=False, round_caps=False)
    g.line(bez(left, (0.5, 0.18), right), 0.035, on=False, round_caps=False)
    g.poly([(0.5, 0.82), (0.6, 0.97), (0.4, 0.97)])


def spool(g):
    g.rect(0.02, 0.45, 0.98, 0.55, 0.05)
    g.rect(0.26, 0.24, 0.74, 0.76, 0.05)
    for i in range(5):
        y = 0.32 + i * 0.09
        g.line([(0.3, y), (0.7, y + 0.03)], 0.025, on=False, round_caps=False)
    for x in (0.22, 0.78):
        g.poly(octagon(x, 0.5, 0.08, 0.34))


def wind(g):
    for y, length in ((0.27, 0.58), (0.5, 0.78), (0.73, 0.48)):
        x0 = 0.08
        ex = x0 + length
        g.line([(x0, y), (ex, y)], 0.1)
        g.arc(ex, y - 0.11, 0.11, -200, 90, 0.1)


def hooked(g):
    g.line([(0.08, 0.82), (0.92, 0.2)], 0.11)
    g.line([(0.08, 0.3), (0.92, 0.74)], 0.11)
    g.circle(0.5, 0.505, 0.2, on=False)
    g.star(0.5, 0.505, 0.2, 0.07, 6)


def cut(g):
    g.line([(0.06, 0.9), (0.34, 0.62)], 0.11)
    g.line([(0.66, 0.38), (0.94, 0.1)], 0.11)
    g.star(0.5, 0.5, 0.25, 0.08, 8)
    g.circle(0.22, 0.4, 0.04)
    g.circle(0.78, 0.6, 0.04)
    g.circle(0.68, 0.84, 0.03)


def helper(g):
    g.rect(0.26, 0.42, 0.74, 0.9, 0.12)
    for x, top in ((0.3, 0.16), (0.42, 0.08), (0.54, 0.1), (0.66, 0.2)):
        g.rect(x - 0.045, top, x + 0.065, 0.56, 0.05)
    g.line([(0.28, 0.66), (0.1, 0.44)], 0.12)


def ratchet(g):
    cx, cy, n = 0.42, 0.56, 10
    pts = []
    for i in range(n):
        a0 = math.radians(i * 360 / n)
        a1 = math.radians((i + 0.82) * 360 / n)
        pts.append((cx + math.cos(a0) * 0.26, cy + math.sin(a0) * 0.26))
        pts.append((cx + math.cos(a1) * 0.38, cy + math.sin(a1) * 0.38))
    g.poly(pts)
    g.circle(cx, cy, 0.1, on=False)
    # The pawl: an arm on a pivot, its tip resting in a tooth.
    g.circle(0.86, 0.14, 0.07)
    g.line([(0.86, 0.14), (0.66, 0.2)], 0.08)


def tail(g):
    top, right, bot, left = (0.5, 0.02), (0.72, 0.18), (0.5, 0.36), (0.28, 0.18)
    g.poly([top, right, bot, left])
    pts = [(0.5 + 0.13 * math.sin(t * math.pi * 2.0), 0.36 + t * 0.6) for t in (i / 30 for i in range(31))]
    g.line(pts, 0.06)
    for t in (0.33, 0.8):
        x, y = 0.5 + 0.13 * math.sin(t * math.pi * 2.0), 0.36 + t * 0.6
        g.poly([(x - 0.2, y - 0.09), (x, y), (x - 0.2, y + 0.09)])
        g.poly([(x + 0.2, y - 0.09), (x, y), (x + 0.2, y + 0.09)])


def bridle(g):
    top, right, bot, left = (0.36, 0.06), (0.64, 0.36), (0.36, 0.72), (0.08, 0.36)
    g.line([top, right, bot, left, top], 0.07)
    g.line([top, bot], 0.06)
    knot = (0.84, 0.58)
    g.line([(0.36, 0.24), knot], 0.05)
    g.line([(0.36, 0.56), knot], 0.05)
    g.circle(knot[0], knot[1], 0.07)
    g.line([knot, (0.95, 0.95)], 0.05)


def line_(g):
    g.line(bez((0.12, 0.9), (0.2, 0.3), (0.72, 0.3)), 0.06)
    g.poly([(0.78, 0.1), (0.94, 0.28), (0.78, 0.48), (0.62, 0.28)])
    g.circle(0.12, 0.9, 0.08)


def clock(g):
    g.ring(0.5, 0.5, 0.42, 0.1)
    g.line([(0.5, 0.5), (0.5, 0.24)], 0.09)
    g.line([(0.5, 0.5), (0.7, 0.62)], 0.09)


def two_players(g):
    # Two people, the front one cut out of the back one by a thin gap.
    def person(cx, on=True, grow=0.0):
        g.circle(cx, 0.33, 0.16 + grow, on)
        g.d.ellipse([g.p(cx - 0.29 - grow, 0.56 - grow), g.p(cx + 0.29 + grow, 1.12 + grow)], fill=255 if on else 0)
    person(0.34)
    person(0.64, on=False, grow=0.05)
    person(0.64)
    g.rect(0.0, 0.9, 1.0, 1.0, on=False)


def rooftop(g):
    g.rect(0.06, 0.52, 0.94, 0.94)
    g.rect(0.02, 0.48, 0.98, 0.55)
    g.rect(0.56, 0.18, 0.84, 0.4, 0.03)
    g.rect(0.59, 0.4, 0.63, 0.5)
    g.rect(0.77, 0.4, 0.81, 0.5)
    g.rect(0.14, 0.3, 0.38, 0.5)
    for x in (0.16, 0.4, 0.64):
        g.rect(x, 0.64, x + 0.12, 0.76, on=False)


def field(g):
    g.rect(0.0, 0.84, 1.0, 0.94, 0.02)
    trunk = bez((0.56, 0.86), (0.6, 0.5), (0.44, 0.3))
    g.line(trunk, 0.07)
    crown = (0.44, 0.3)
    for a in (-160, -125, -90, -55, -20, 15, 160, 195):
        r = math.radians(a)
        tip = (crown[0] + math.cos(r) * 0.36, crown[1] + math.sin(r) * 0.26 + 0.12)
        mid = (crown[0] + math.cos(r) * 0.2, crown[1] + math.sin(r) * 0.2 - 0.02)
        g.line(bez(crown, mid, tip, 12), 0.06)


def xp(g):
    g.poly([(0.5, 0.06), (0.86, 0.36), (0.5, 0.94), (0.14, 0.36)])
    g.line([(0.14, 0.36), (0.86, 0.36)], 0.035, on=False, round_caps=False)
    g.line([(0.5, 0.06), (0.36, 0.36), (0.5, 0.94)], 0.03, on=False, round_caps=False)
    g.line([(0.5, 0.06), (0.64, 0.36), (0.5, 0.94)], 0.03, on=False, round_caps=False)


def flame(g):
    outer = bez((0.5, 0.94), (0.06, 0.8), (0.3, 0.4)) + bez((0.3, 0.4), (0.38, 0.5), (0.42, 0.06))[1:] + \
        bez((0.42, 0.06), (0.92, 0.42), (0.5, 0.94))[1:]
    g.poly(outer)
    inner = bez((0.5, 0.88), (0.3, 0.8), (0.42, 0.56)) + bez((0.42, 0.56), (0.66, 0.72), (0.5, 0.88))[1:]
    g.poly(inner, on=False)


def eye(g):
    top = bez((0.04, 0.5), (0.5, 0.06), (0.96, 0.5))
    bottom = bez((0.96, 0.5), (0.5, 0.94), (0.04, 0.5))
    g.poly(top + bottom[1:])
    g.circle(0.5, 0.5, 0.2, on=False)
    g.circle(0.5, 0.5, 0.11)


def mini_spool(g, cx, cy, s):
    """A thread reel standing up: two flanges and the wound drum between them."""
    g.rect(cx - s * 0.5, cy - s * 0.5, cx + s * 0.5, cy - s * 0.36, s * 0.04)
    g.rect(cx - s * 0.5, cy + s * 0.36, cx + s * 0.5, cy + s * 0.5, s * 0.04)
    g.rect(cx - s * 0.34, cy - s * 0.4, cx + s * 0.34, cy + s * 0.4)
    for i in range(3):
        y = cy - s * 0.18 + i * s * 0.18
        g.line([(cx - s * 0.34, y - s * 0.04), (cx + s * 0.34, y + s * 0.04)], s * 0.05, on=False, round_caps=False)


def let_out(g):
    mini_spool(g, 0.3, 0.68, 0.56)
    g.line([(0.4, 0.5), (0.74, 0.22)], 0.09)
    g.poly([(0.95, 0.05), (0.6, 0.12), (0.88, 0.4)])


def reel_in(g):
    mini_spool(g, 0.7, 0.68, 0.56)
    g.line([(0.08, 0.14), (0.4, 0.4)], 0.09)
    g.poly([(0.6, 0.56), (0.26, 0.5), (0.52, 0.24)])


def online(g):
    # A globe: the outline, a meridian, the equator and two parallels.
    g.ring(0.5, 0.5, 0.4, 0.075)
    g.d.ellipse([g.p(0.34, 0.11), g.p(0.66, 0.89)], outline=255, width=g.w(0.065))
    g.line([(0.12, 0.5), (0.88, 0.5)], 0.065, round_caps=False)
    g.line([(0.2, 0.3), (0.8, 0.3)], 0.055, round_caps=False)
    g.line([(0.2, 0.7), (0.8, 0.7)], 0.055, round_caps=False)


def add_friend(g):
    # A person with a plus beside them.
    g.circle(0.38, 0.33, 0.17)
    g.d.ellipse([g.p(0.06, 0.57), g.p(0.7, 1.15)], fill=255)
    g.rect(0.0, 0.9, 1.0, 1.0, on=False)
    g.line([(0.82, 0.22), (0.82, 0.58)], 0.1)
    g.line([(0.64, 0.4), (1.0 - 0.04, 0.4)], 0.1)


def signal(g):
    # Connection strength: four rising bars.
    for i in range(4):
        x0 = 0.1 + i * 0.215
        g.rect(x0, 0.72 - i * 0.18, x0 + 0.15, 0.9, 0.03)


def sun(g):
    # Clear weather: a disc with eight rays.
    g.circle(0.5, 0.5, 0.2)
    for i in range(8):
        a = math.radians(i * 45.0)
        g.line([(0.5 + math.cos(a) * 0.3, 0.5 + math.sin(a) * 0.3),
                (0.5 + math.cos(a) * 0.42, 0.5 + math.sin(a) * 0.42)], 0.08)


def cloud(g):
    # Cloudy weather: three puffs on a flat base.
    g.circle(0.34, 0.58, 0.17)
    g.circle(0.55, 0.45, 0.22)
    g.circle(0.74, 0.6, 0.15)
    g.rect(0.17, 0.58, 0.89, 0.75, 0.08)


def gust(g):
    # A strong gust: two swept lines that curl, and a third bent hard.
    g.line(bez((0.06, 0.34), (0.5, 0.34), (0.7, 0.24)), 0.09)
    g.arc(0.72, 0.14, 0.1, -210, 100, 0.09)
    g.line(bez((0.06, 0.56), (0.6, 0.56), (0.9, 0.46)), 0.1)
    g.line(bez((0.16, 0.78), (0.5, 0.78), (0.66, 0.7)), 0.08)


def bike(g):
    # A roadster bicycle: two wheels, the frame, the handlebar and the saddle.
    for x in (0.24, 0.76):
        g.ring(x, 0.66, 0.17, 0.065)
    g.line([(0.24, 0.66), (0.44, 0.4), (0.68, 0.4), (0.76, 0.66)], 0.06)
    g.line([(0.44, 0.4), (0.52, 0.66), (0.68, 0.4)], 0.06)
    g.line([(0.4, 0.3), (0.5, 0.3)], 0.08)
    g.line([(0.68, 0.4), (0.64, 0.24), (0.74, 0.22)], 0.06)


def run(g):
    # Someone running: a head and a leaning body with arms and legs mid-stride.
    g.circle(0.6, 0.16, 0.1)
    g.line([(0.56, 0.3), (0.46, 0.56)], 0.11)
    g.line([(0.56, 0.32), (0.76, 0.44), (0.86, 0.36)], 0.08)
    g.line([(0.54, 0.32), (0.36, 0.38), (0.26, 0.5)], 0.08)
    g.line([(0.46, 0.56), (0.64, 0.7), (0.6, 0.9)], 0.09)
    g.line([(0.46, 0.56), (0.32, 0.74), (0.12, 0.76)], 0.09)


def workshop(g):
    # The workshop: a kite frame (spine and bow) with a knife across it.
    g.line([(0.4, 0.08), (0.4, 0.92)], 0.07)
    g.line(bez((0.08, 0.42), (0.4, 0.16), (0.72, 0.42)), 0.07)
    g.line([(0.56, 0.9), (0.9, 0.56)], 0.13)
    g.poly([(0.84, 0.62), (0.94, 0.52), (0.98, 0.3), (0.76, 0.6)])


def banner(g):
    # A hanging banner on a rod: the rivalry board.
    g.line([(0.12, 0.14), (0.88, 0.14)], 0.08)
    g.poly([(0.22, 0.14), (0.78, 0.14), (0.78, 0.88), (0.5, 0.72), (0.22, 0.88)])
    g.star(0.5, 0.42, 0.15, 0.065, 5, on=False)


def pin(g):
    # A map pin: where the kite came down.
    g.circle(0.5, 0.36, 0.26)
    g.poly([(0.27, 0.46), (0.73, 0.46), (0.5, 0.94)])
    g.circle(0.5, 0.36, 0.1, on=False)


GLYPHS = {
    "play": play, "back": back, "home": home, "quit": quit_, "exit": exit_, "settings": settings,
    "profile": profile, "shop": shop, "restart": restart, "pause": pause, "trophy": trophy, "star": star,
    "medal": medal, "locked": locked, "unlocked": unlocked, "check": check, "close": close, "info": info,
    "warning": warning, "target": target, "gamepad": gamepad, "audio": audio, "stats": stats,
    "kite": kite, "spool": spool, "wind": wind, "hooked": hooked, "cut": cut, "helper": helper,
    "ratchet": ratchet, "tail": tail, "bridle": bridle, "line": line_, "clock": clock,
    "two_players": two_players, "rooftop": rooftop, "field": field, "xp": xp, "flame": flame, "eye": eye,
    "let_out": let_out, "reel_in": reel_in, "online": online, "add_friend": add_friend, "signal": signal,
    "sun": sun, "cloud": cloud, "gust": gust, "bike": bike, "run": run, "workshop": workshop,
    "banner": banner, "pin": pin,
}


def glyph_mask(name, px):
    g = Glyph(px)
    GLYPHS[name](g)
    return g.m


def plain(name):
    m = glyph_mask(name, SIZE * SS)
    img = Image.new("RGBA", m.size, (255, 255, 255, 0))
    img.putalpha(m)
    img.resize((SIZE, SIZE), Image.LANCZOS).save(f"{OUT}/{name}.png")


def framed(name):
    px = FRAMED * SS
    c = px / 2

    def diamond(r, dx=0.0, dy=0.0):
        return [(c + dx, c - r + dy), (c + r + dx, c + dy), (c + dx, c + r + dy), (c - r + dx, c + dy)]

    img = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    # Soft drop shadow, then a dark outline round the frame.
    sh = Image.new("L", (px, px), 0)
    ImageDraw.Draw(sh).polygon(diamond(px * 0.47, 0, px * 0.025), fill=200)
    sh = sh.filter(ImageFilter.GaussianBlur(px * 0.02))
    shadow = Image.new("RGBA", (px, px), OUTLINE + (0,))
    shadow.putalpha(sh)
    img.alpha_composite(shadow)
    ImageDraw.Draw(img).polygon(diamond(px * 0.47), fill=OUTLINE + (255,))
    # Glass fill: a vertical gradient with a warm glow in the middle.
    inner = Image.new("L", (px, px), 0)
    ImageDraw.Draw(inner).polygon(diamond(px * 0.43), fill=255)
    grad = Image.new("RGBA", (px, px))
    gd = ImageDraw.Draw(grad)
    for y in range(px):
        t = y / px
        col = tuple(int(GLASS_TOP[i] + (GLASS_BOTTOM[i] - GLASS_TOP[i]) * t) for i in range(3))
        gd.line([(0, y), (px, y)], fill=col + (255,))
    grad.putalpha(inner)
    img.alpha_composite(grad)
    glow = Image.new("L", (px, px), 0)
    ImageDraw.Draw(glow).ellipse([c - px * 0.26, c - px * 0.2, c + px * 0.26, c + px * 0.3], fill=110)
    glow = ImageChops.multiply(glow.filter(ImageFilter.GaussianBlur(px * 0.08)), inner)
    warm = Image.new("RGBA", (px, px), ACCENT + (0,))
    warm.putalpha(glow)
    img.alpha_composite(warm)
    # Top-light on the upper half of the frame.
    hi = Image.new("L", (px, px), 0)
    ImageDraw.Draw(hi).polygon([(c, c - px * 0.41), (c + px * 0.41, c), (c - px * 0.41, c)], fill=34)
    light = Image.new("RGBA", (px, px), (255, 255, 255, 0))
    light.putalpha(hi)
    img.alpha_composite(light)
    # Cream edge.
    ImageDraw.Draw(img).line(diamond(px * 0.43) + [diamond(px * 0.43)[0]], fill=CREAM + (240,), width=int(px * 0.03),
                             joint="curve")
    # The glyph in cream, about half the frame.
    gpx = int(px * 0.44)
    m = glyph_mask(name, gpx)
    glyph = Image.new("RGBA", (gpx, gpx), CREAM + (0,))
    glyph.putalpha(m)
    img.alpha_composite(glyph, (int(c - gpx / 2), int(c - gpx / 2)))
    img.resize((FRAMED, FRAMED), Image.LANCZOS).save(f"{OUT}/framed/{name}.png")


def main():
    os.makedirs(f"{OUT}/framed", exist_ok=True)
    for name in GLYPHS:
        plain(name)
        framed(name)
    print(f"{len(GLYPHS)} icons -> {OUT}/ and {OUT}/framed/")


if __name__ == "__main__":
    main()
