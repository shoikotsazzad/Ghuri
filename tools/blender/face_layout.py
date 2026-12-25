"""Where the face sits on a character's head. Shared by make_characters.py (which sculpts the
head mesh and its expression shape keys) and paint_outfits.py (which paints the face
texture), so the painted eyes, nose and mouth land on their sculpted shapes.

Positions are directions from the head's centre, in degrees: azimuth (0 at the front,
+ toward the character's right, which is +X in Blender) and elevation (+ up). The face
texture wraps the head once: u = 0.5 + az / 360, v = 0.5 - el / 180 (v = 0 at the top).
Only the right side is listed; the left mirrors it (azimuth negated).

Pure Python (no numpy): Blender's Python imports it too.
"""
import math

# Hairline per hair style: elevation (deg) at the front, the sides and the back. The hair
# cap is cut along it (make_characters.py) and the scalp under it is painted as hair.
HAIRLINES = {"messy": (40, 10, -38), "short": (44, 13, -30), "spiky": (42, 11, -34), "receding": (62, 8, -26)}

# Eyes: centre, the inner and outer corners (azimuth), how far the lids open above and below
# the centre, and the iris radius (deg). Large almond eyes, set about one eye apart, with an
# iris big enough that both lids cut it.
EYE_AZ, EYE_EL = 19.0, 4.0
EYE_INNER, EYE_OUTER = 8.4, 30.5
EYE_TOP, EYE_BOTTOM = 5.0, 3.7
IRIS = 5.0
# Brows: inner end, peak and tail (az, el). Heavy, nearly straight and close over the eyes.
BROW = ((7.4, 12.6), (18.0, 15.0), (30.5, 13.2))
# Nose: the bridge starts between the eyes and runs down to the tip; the base sits under the
# tip, above the upper lip; the nostrils and the wings either side.
NOSE_TOP_EL = 7.5
NOSE_TIP_EL = -8.6
NOSE_BASE_EL = -12.6
NOSTRIL = (4.3, -12.1)
NOSE_WING = (7.6, -10.4)
# Mouth: the line between the lips, the corners, and each lip's height (deg).
MOUTH_EL = -23.8
MOUTH_HALF = 11.5
UPPER_LIP, LOWER_LIP = 2.8, 4.1
# Chin: its point, and the jaw line: where the face turns under toward the neck, at the
# chin, at the jaw's corners below the ears, and at the nape (the back of the skull). The
# chin is small and comes to a soft point (CHIN_POINT: how much lower the line dips there).
CHIN_EL = -40.0
JAW_EL = -45.0
JAW_SIDE_EL = -31.0
NAPE_EL = -44.0
CHIN_POINT = 0.8
# The apples of the cheeks.
CHEEK = (27.0, -11.5)
# Each ear's centre (az, el).
EAR = (96.0, 2.0)

# Expression shape keys: moves of the face surface, each a soft round patch centred at
# (az, el) with spreads (s_az, s_el) in degrees, moving the surface by (d_az, d_el) degrees
# along the head and d_r (m, for a 1.5 m kid) outward. Listed for the right side; the left
# side mirrors (az and d_az negated). Painted features move with the surface.
EXPRESSIONS = {
    # A grin: the mouth corners up and out, the lips parting (the face texture's grin shows
    # in the gap, see paint_outfits.face_lines), the cheeks lifting into the lower lids (the
    # eyes narrow from below), the brows up a little.
    "happy": [
        (MOUTH_HALF, MOUTH_EL, 5.0, 3.6, 1.8, 3.2, 0.0006),
        (0.0, MOUTH_EL - LOWER_LIP, 8.0, 2.6, 0.0, -1.1, 0.0),
        (0.0, MOUTH_EL + UPPER_LIP, 8.0, 2.2, 0.0, 0.5, 0.0),
        (CHEEK[0], CHEEK[1], 8.5, 7.0, 0.8, 1.6, 0.0022),
        (EYE_AZ, EYE_EL - EYE_BOTTOM, 7.5, 2.2, 0.0, 1.5, 0.0),
        (BROW[1][0], BROW[1][1] - 1.0, 10.0, 4.0, 0.0, 0.9, 0.0),
    ],
    # Inner brows up, outer brows and upper lids down, the mouth corners down.
    "sad": [
        (BROW[0][0], BROW[0][1], 5.0, 3.6, 0.4, 2.4, 0.0),
        (BROW[2][0], BROW[2][1], 6.0, 3.6, 0.0, -1.4, 0.0),
        (EYE_AZ + 6.0, EYE_EL + EYE_TOP - 1.0, 6.0, 2.2, 0.0, -1.2, 0.0),
        (MOUTH_HALF, MOUTH_EL, 5.0, 3.6, -0.8, -2.4, 0.0),
        (0.0, MOUTH_EL - LOWER_LIP, 7.0, 2.5, 0.0, 0.6, 0.0006),
    ],
    # Brows down and drawn together with a furrow between them, the eyes narrowed, the lips
    # pressed together.
    "focused": [
        (BROW[0][0], BROW[0][1], 5.5, 3.6, -1.4, -2.0, 0.0),
        (BROW[1][0], BROW[1][1], 7.0, 3.6, -0.6, -1.3, 0.0),
        (EYE_AZ, EYE_EL + EYE_TOP - 0.7, 7.5, 2.2, 0.0, -1.2, 0.0),
        (EYE_AZ, EYE_EL - EYE_BOTTOM, 7.5, 2.2, 0.0, 0.9, 0.0),
        (0.0, MOUTH_EL + UPPER_LIP * 0.9, 10.0, 2.0, 0.0, -0.7, -0.0005),
        (0.0, MOUTH_EL - LOWER_LIP * 0.7, 9.0, 2.0, 0.0, 0.8, -0.0005),
        (MOUTH_HALF, MOUTH_EL, 4.0, 3.0, -0.9, 0.0, 0.0),
        (0.0, BROW[0][1] - 0.5, 3.0, 4.0, 0.0, 0.0, -0.0012),
    ],
}


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def jaw_el(az_deg):
    """Elevation (deg) of the jaw line at an azimuth: a rounded chin at the front, rising to
    the jaw's corners below the ears, then down round the back of the skull to the nape."""
    az = abs(az_deg)
    el = JAW_EL + (JAW_SIDE_EL - JAW_EL) * smoothstep(18.0, 90.0, az) ** 1.4
    el -= CHIN_POINT * (1.0 - smoothstep(0.0, 16.0, az))
    return el + (NAPE_EL - JAW_SIDE_EL) * smoothstep(95.0, 165.0, az)


def hairline(style, az_deg):
    """Elevation (deg) of the hairline at an azimuth."""
    front, side, back = HAIRLINES[style]
    fwd = math.cos(math.radians(az_deg))
    return side + (front - side) * max(fwd, 0.0) ** 1.5 + (back - side) * max(-fwd, 0.0) ** 1.2


def expression_move(name, az, el):
    """(d_az, d_el, d_r) of an expression at a point of the head (deg, deg, m for a 1.5 m kid)."""
    daz = del_ = dr = 0.0
    for a0, e0, sa, se, ma, me, mr in EXPRESSIONS[name]:
        for side in (1.0, -1.0):
            if a0 == 0.0 and side < 0.0:
                continue  # on the centre line: once
            da = (az - side * a0) / sa
            de = (el - e0) / se
            w = math.exp(-0.5 * (da * da + de * de))
            if w < 1e-4:
                continue
            daz += side * ma * w
            del_ += me * w
            dr += mr * w
    return daz, del_, dr
