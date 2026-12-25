"""Builds the four rigged characters and exports them as glTF to assets/characters/.

    python3 tools/blender/paint_outfits.py          # textures first
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \\
        --python tools/blender/make_characters.py -- [main_boy helper_boy rival_kid uncle] [--preview DIR]
    (--face-preview DIR [--sculpt]: head close-ups with each expression, nothing exported)

Everything is built from code (original work): a skin-modifier body, a shaped
head with a painted face, hair, clothes, a 16-bone rig and the animations.
Facing: the character looks along Blender +Y, which is Godot -Z after export.
Bone names (Godot keeps them): hips spine chest neck head, upper_arm_L/R,
forearm_L/R, hand_L/R, thigh_L/R, shin_L/R, foot_L/R.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import face_layout as FL  # noqa: E402  (shared with paint_outfits.py)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "characters")
TEX = os.path.join(OUT, "textures")
FPS = 30

# --- Character specs ---------------------------------------------------------

# Skin tones (sRGB), the same as in paint_outfits.py (which paints the faces and skin).
SKIN = {
    "main_boy": (0.53, 0.35, 0.25),
    "helper_boy": (0.56, 0.37, 0.26),
    "rival_kid": (0.7, 0.5, 0.37),
    "uncle": (0.62, 0.43, 0.31),
}
# Cloth fold atlases on UV2 (see paint_outfits.py): parts of the texture's height.
TOP_ATLAS = {"torso": (0.0, 0.7), "sleeve": (0.75, 1.0)}
PANJABI_ATLAS = {"torso": (0.0, 0.4), "skirt": (0.4, 0.7), "sleeve": (0.75, 1.0)}
BOTTOM_ATLAS = {"pelvis": (0.0, 0.3), "leg": (0.3, 1.0), "skirt": (0.0, 1.0)}

KID = dict(height=1.5, adult=False, girth=1.0, belly=1.0)
SPECS = {
    "main_boy": dict(KID, skin=SKIN["main_boy"],
        face="face_main_boy", hair="messy", hair_tex="hair_black",
        top=dict(kind="shirt", tex="plaid_shirt_main", tile=0.16, sleeve=0.55),
        bottom=dict(kind="shorts", tex="cloth_shorts_brown", tile=0.2, length=0.86),
        gamcha="gamcha_red", feet="bare"),
    # The younger boy in the references: muted brick-red shirt, navy denim shorts, sandals.
    "helper_boy": dict(KID, height=1.46, skin=SKIN["helper_boy"], head_shape=(0.97, 1.045),
        face="face_helper_boy", hair="short", hair_tex="hair_black",
        top=dict(kind="shirt", tex="shirt_brick", tile=0.12, sleeve=0.5),
        bottom=dict(kind="shorts", tex="denim_navy", tile=0.14, length=0.8),
        gamcha=None, feet="sandals"),
    "rival_kid": dict(KID, height=1.52, girth=1.04, skin=SKIN["rival_kid"],
        face="face_rival_kid", hair="spiky", hair_tex="hair_brown",
        top=dict(kind="jersey", tex="jersey7_wrap", sleeve_tex="jersey_sleeve", sleeve=0.5),
        bottom=dict(kind="sport_shorts", tex="shorts_sport_wrap", length=0.62),
        gamcha=None, feet="sneakers"),
    "uncle": dict(KID, height=1.68, adult=True, girth=1.1, belly=1.3, skin=SKIN["uncle"],
        face="face_uncle", hair="receding", hair_tex="hair_grey",
        top=dict(kind="panjabi", tex="panjabi_wrap", cloth_tex="cloth_panjabi", tile=0.15, sleeve=2.0),
        bottom=dict(kind="lungi", tex="lungi_plaid", tile=0.26),
        gamcha=None, feet="sandals", glasses=True, nose=1.25),
}


# --- Small helpers -----------------------------------------------------------

def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.actions, bpy.data.images):
        for d in list(coll):
            coll.remove(d)


def new_object(name, mesh):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def bm_to_object(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    return new_object(name, mesh)


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def seg_point(p, a, b):
    """Closest point parameter t on segment a-b, and the distance."""
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return t, (a + ab * t - p).length


# --- Proportions ---------------------------------------------------------------

def joints(spec):
    """Joint positions (Blender space, metres) and girths for a spec."""
    h = spec["height"]
    ad = spec["adult"]
    g = spec["girth"]
    b = spec["belly"]
    s = h / 1.5
    J = {}
    z = lambda r: r * h
    J["pelvis"] = Vector((0, 0, z(0.535)))
    J["waist"] = Vector((0, 0, z(0.615)))
    J["chest"] = Vector((0, 0, z(0.72)))
    J["upper_chest"] = Vector((0, 0, z(0.785)))
    J["neck"] = Vector((0, 0, z(0.83 if not ad else 0.845)))
    J["neck_top"] = Vector((0, 0, z(0.868 if not ad else 0.878)))
    head_r = (0.073 if not ad else 0.06) * h
    # The head sits a little below the top of the head bone (the short chin would leave a
    # long neck); hair makes up the height.
    J["head_c"] = Vector((0, 0.004 * s, z(1.0) - head_r * 1.05 - 0.022 * s))
    J["head_top"] = Vector((0, 0, z(1.0)))
    sx = (0.107 if not ad else 0.118) * h * (1.0 + (g - 1.0) * 0.4)
    J["shoulder_R"] = Vector((sx, 0, z(0.805 if not ad else 0.82)))
    arm = [0.18 * h, 0.15 * h, 0.085 * h]
    down = math.radians(50)
    d = Vector((math.cos(down), 0, -math.sin(down)))
    J["elbow_R"] = J["shoulder_R"] + d * arm[0]
    J["wrist_R"] = J["elbow_R"] + d * arm[1]
    J["hand_R"] = J["wrist_R"] + d * arm[2]
    hx = 0.057 * h * (1.0 + (b - 1.0) * 0.3)
    J["hip_R"] = Vector((hx, 0, z(0.515)))
    J["knee_R"] = Vector((hx * 0.95, 0.004 * s, z(0.283)))
    J["ankle_R"] = Vector((hx * 0.9, -0.005 * s, z(0.047)))
    J["toe_R"] = Vector((hx * 0.95, 0.11 * s, z(0.012)))
    J["heel_R"] = Vector((hx * 0.9, -0.035 * s, z(0.018)))
    for k in list(J):
        if k.endswith("_R"):
            v = J[k]
            J[k[:-2] + "_L"] = Vector((-v.x, v.y, v.z))
    G = dict(
        pelvis=(0.122 * s * g * (1 + (b - 1) * 0.6), 0.085 * s * g * b),
        waist=(0.108 * s * g * b, 0.074 * s * g * b ** 1.6),
        chest=(0.124 * s * g * (1 + (b - 1) * 0.5), 0.08 * s * g * (1 + (b - 1) * 0.8)),
        upper_chest=(0.132 * s * g, 0.075 * s * g),
        neck=0.047 * s * (1 + (g - 1) * 0.8), hip=0.076 * s * g, thigh=0.07 * s * g,
        knee=0.046 * s * g, calf=0.05 * s * g, ankle=0.032 * s, toe=(0.035 * s, 0.019 * s), heel=0.032 * s,
        shoulder=0.047 * s * g, upper_arm=0.041 * s * g, elbow=0.034 * s * g, forearm=0.035 * s * g,
        wrist=0.026 * s * g, hand_scale=s * (1.12 if ad else 1.0),
        head=(0.073 * s if not ad else 0.08 * s, 0.094 * s if not ad else 0.1 * s, head_r * 1.05),
    )
    # A character's own head shape: (width, height) multipliers (the helper's face is longer).
    wx, wz = spec.get("head_shape", (1.0, 1.0))
    rx, ry, rz = G["head"]
    G["head"] = (rx * wx, ry, rz * wz)
    return J, G


# --- Body ------------------------------------------------------------------------

def build_body(J, G):
    verts, radii, edges, names = [], [], [], {}

    def add(name, pos, r):
        names[name] = len(verts)
        verts.append(pos.copy())
        radii.append(r if isinstance(r, tuple) else (r, r))

    def link(a, b):
        edges.append((names[a], names[b]))

    add("pelvis", J["pelvis"], G["pelvis"])
    add("waist", J["waist"], G["waist"])
    add("chest", J["chest"], G["chest"])
    add("upper_chest", J["upper_chest"], G["upper_chest"])
    add("neck", J["neck"], G["neck"])
    add("neck_top", J["neck_top"], G["neck"] * 0.95)
    # Geometry only: the neck goes on up inside the head, closing the gap under the short
    # chin (the bones stop at neck_top).
    add("neck_in", J["head_c"] - Vector((0, J["head_c"].y, G["head"][2] * 0.4)), G["neck"] * 0.85)
    for a, b in [("pelvis", "waist"), ("waist", "chest"), ("chest", "upper_chest"),
                 ("upper_chest", "neck"), ("neck", "neck_top"), ("neck_top", "neck_in")]:
        link(a, b)
    for sd in ("R", "L"):
        S = lambda k: k + "_" + sd
        add(S("shoulder"), J[S("shoulder")], G["shoulder"])
        add(S("upper_arm"), J[S("shoulder")].lerp(J[S("elbow")], 0.5), G["upper_arm"])
        add(S("elbow"), J[S("elbow")], G["elbow"])
        add(S("forearm"), J[S("elbow")].lerp(J[S("wrist")], 0.45), G["forearm"])
        add(S("wrist"), J[S("wrist")], G["wrist"])
        # The arm ends in a short stub just past the wrist; the hand (palm and fingers)
        # is a separate mesh that covers it (build_hand).
        stub = J[S("wrist")] + (J[S("hand")] - J[S("wrist")]).normalized() * 0.012 * G["hand_scale"]
        add(S("hand"), stub, G["wrist"] * 0.6)
        for a, b in [("upper_chest", S("shoulder")), (S("shoulder"), S("upper_arm")), (S("upper_arm"), S("elbow")),
                     (S("elbow"), S("forearm")), (S("forearm"), S("wrist")), (S("wrist"), S("hand"))]:
            link(a, b)
        add(S("hip"), J[S("hip")], G["hip"])
        add(S("thigh"), J[S("hip")].lerp(J[S("knee")], 0.45), G["thigh"])
        add(S("knee"), J[S("knee")], G["knee"])
        add(S("calf"), J[S("knee")].lerp(J[S("ankle")], 0.3), G["calf"])
        add(S("ankle"), J[S("ankle")], G["ankle"])
        add(S("toe"), J[S("toe")], G["toe"])
        add(S("heel"), J[S("heel")], G["heel"])
        for a, b in [("pelvis", S("hip")), (S("hip"), S("thigh")), (S("thigh"), S("knee")), (S("knee"), S("calf")),
                     (S("calf"), S("ankle")), (S("ankle"), S("toe")), (S("ankle"), S("heel"))]:
            link(a, b)
    mesh = bpy.data.meshes.new("body_src")
    mesh.from_pydata([tuple(v) for v in verts], edges, [])
    obj = new_object("body_src", mesh)
    skin = obj.modifiers.new("skin", "SKIN")
    skin.use_smooth_shade = True
    skin.use_x_symmetry = True
    skin.branch_smoothing = 0.6
    layer = mesh.skin_vertices[0].data
    for i, r in enumerate(radii):
        layer[i].radius = r
    layer[names["pelvis"]].use_root = True
    sub = obj.modifiers.new("sub", "SUBSURF")
    sub.levels = 1
    sub.render_levels = 1
    deps = bpy.context.evaluated_depsgraph_get()
    body_mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(deps))
    bpy.data.objects.remove(obj, do_unlink=True)
    body = new_object("body", body_mesh)
    for p in body_mesh.polygons:
        p.use_smooth = True
    return body


# --- Head --------------------------------------------------------------------------
#
# The head is a sphere of directions from head_c, denser over the face, each pushed out to
# a base surface (a rounded skull with a short chin, head_base) and then sculpted: eye
# sockets, brow ridge, nose, cheeks, lips and chin are soft bumps at the places the face
# layout gives (face_layout.py). The face texture's UVs come from the same directions, so
# the painted features sit on their shapes. Expression shape keys slide the surface along
# the head (with its bumps), so the painted features move with it.

HEAD_TOP = 0.95        # the skull's height above the centre, as a share of rz
HEAD_BACK = 1.05       # the back of the skull, fuller than the front
HEAD_JAW_NARROW = 0.17  # how much narrower the head gets toward the jaw (cheeks taper to the chin)
JAW_ROUND = 0.2       # rounding of the jaw's edge, as a share of rz (the line: FL.jaw_el)
# How steeply the underside falls from the jaw line toward the neck: under the chin, at the
# jaw's corners and at the back of the skull (rise per run).
JAW_TILT = (0.35, 0.15, 0.6)
# Sculpted face: (az, el, spread az, spread el, height in m for a 1.5 m kid); a patch off the
# centre line has a mirror twin. Spreads are kept wide enough that no crease is sharper than
# the outline is thick (an inverted hull folds over in a tight crease).
FACE_BUMPS = [
    (FL.EYE_AZ, FL.EYE_EL + 0.5, 8.5, 5.5, -0.0045),                    # eye socket
    (FL.EYE_AZ, FL.EYE_EL, 6.0, 3.4, 0.0024),                           # eyeball under the lids
    (18.0, FL.BROW[1][1] - 1.3, 11.0, 3.8, 0.0028),                     # brow ridge
    (0.0, FL.BROW[0][1] - 0.5, 5.0, 4.0, 0.0014),                       # between the brows
    (0.0, (FL.NOSE_TOP_EL + FL.NOSE_TIP_EL) * 0.5, 3.0, 6.5, 0.0046),   # nose bridge
    (0.0, FL.NOSE_TIP_EL, 4.6, 4.0, 0.0105),                            # nose tip
    (FL.NOSE_WING[0], FL.NOSE_WING[1], 3.3, 2.6, 0.0048),               # nose wing
    (0.0, FL.NOSE_BASE_EL + 0.5, 2.6, 2.4, 0.0035),                     # under the tip
    (33.0, FL.CHEEK[1] + 7.0, 9.0, 5.5, 0.0028),                        # cheekbone
    (FL.CHEEK[0], FL.CHEEK[1], 8.0, 7.0, 0.0034),                       # cheek
    (0.0, FL.MOUTH_EL + 2.4, 10.0, 2.4, 0.0028),                        # upper lip
    (0.0, FL.MOUTH_EL - 2.6, 8.0, 2.5, 0.0032),                         # lower lip
    (0.0, FL.MOUTH_EL - 7.2, 8.0, 2.4, -0.0013),                        # under the lower lip
    (0.0, FL.CHIN_EL, 6.5, 4.4, 0.004),                                 # chin
    (44.0, 16.0, 9.0, 9.0, -0.0018),                                    # temple
    (40.0, -22.0, 9.0, 6.0, -0.0012),                                   # hollow under the cheekbone
    (52.0, -27.0, 14.0, 10.0, 0.0034),                                  # lower cheeks
]
NOSE_BUMPS = (4, 5, 6, 7)  # indices of the nose patches (an adult's nose is bigger)


def head_dir(az, el):
    """Unit direction from the head's centre at an azimuth and elevation (deg)."""
    a, e = math.radians(az), math.radians(el)
    return Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))


def smin(a, b, k):
    """Smooth minimum: like min(a, b), rounded over a width k."""
    h = min(max(0.5 + 0.5 * (b - a) / k, 0.0), 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


def skull_axes(G, d):
    """Half-axes of the skull's ellipsoid on the side of the direction d."""
    rx, ry, rz = G["head"]
    jaw = smoothstep(0.0, -1.0, d.z)
    return (rx * (1.0 - HEAD_JAW_NARROW * jaw), ry * (1.0 - 0.08 * jaw) * (HEAD_BACK if d.y < 0.0 else 1.0),
            rz * (HEAD_TOP if d.z > 0.0 else 1.0))


def skull_radius(G, d):
    sx, sy, sz = skull_axes(G, d)
    return 1.0 / math.sqrt((d.x / sx) ** 2 + (d.y / sy) ** 2 + (d.z / sz) ** 2)


def jaw_line(az):
    """Elevation (deg) of the jaw line at an azimuth (face_layout.jaw_el), and how steeply
    the underside falls from it toward the neck."""
    side = smoothstep(10.0, 88.0, abs(az))
    back = smoothstep(95.0, 165.0, abs(az))
    tilt = JAW_TILT[0] + (JAW_TILT[1] - JAW_TILT[0]) * side
    tilt += (JAW_TILT[2] - JAW_TILT[1]) * back
    return FL.jaw_el(az), tilt


def head_base(G, d):
    """Distance from head_c to the unsculpted head along the unit direction d: the skull,
    cut off below the jaw line all round (rounded), the underside falling toward the neck.
    So the face ends in a short chin, the jaw turns under below the ears and the back of
    the skull meets the neck at the nape."""
    r = skull_radius(G, d)
    if d.z > 0.2:
        return r
    az = math.degrees(math.atan2(d.x, d.y))
    el_edge, tilt = jaw_line(az)
    edge = head_dir(az, el_edge)
    # In the vertical plane through this azimuth: the cut line passes the jaw line's point
    # on the skull (rho_e, z_e) and falls by `tilt` per metre toward the neck.
    t_e = skull_radius(G, edge)
    rho_e, z_e = t_e * math.cos(math.radians(el_edge)), t_e * math.sin(math.radians(el_edge))
    el = math.asin(max(-1.0, min(1.0, d.z)))
    den = math.sin(el) - tilt * math.cos(el)
    if den > -1e-4:
        return r
    cut = (z_e - tilt * rho_e) / den
    return smin(r, cut, G["head"][2] * JAW_ROUND) if cut > 0.0 else r


def face_bump(az, el, s, nose=1.0):
    """Height of the sculpted face (m) above the base surface at a direction (deg)."""
    total = 0.0
    for i, (a0, e0, sa, se, h) in enumerate(FACE_BUMPS):
        k = nose if i in NOSE_BUMPS else 1.0
        for side in ((1.0, -1.0) if a0 else (1.0,)):
            q = ((az - side * a0) / sa) ** 2 + ((el - e0) / se) ** 2
            if q < 20.0:
                total += h * k * math.exp(-0.5 * q)
    return total * s


def head_point(J, G, az, el, s, nose=1.0):
    d = head_dir(az, el)
    return J["head_c"] + d * (head_base(G, d) + face_bump(az, el, s, nose))


def head_normal(G, d):
    """Outward normal of the skull's ellipsoid at the direction d (no face bumps)."""
    sx, sy, sz = skull_axes(G, d)
    p = d * skull_radius(G, d)
    return Vector((p.x / sx ** 2, p.y / sy ** 2, p.z / sz ** 2)).normalized()


def spaced(lo, hi, step):
    """Angles from lo to hi (deg) whose spacing follows step(angle), the last one on hi."""
    pts = [lo]
    while pts[-1] < hi - 1e-6:
        pts.append(pts[-1] + step(pts[-1]))
    k = (hi - lo) / (pts[-1] - lo)
    return [lo + (p - lo) * k for p in pts]


def head_az_step(a):
    a = abs(a)
    return 1.8 + 1.7 * smoothstep(34.0, 58.0, a) + 6.5 * smoothstep(60.0, 110.0, a)


def head_el_step(e):
    return (1.8 + 1.7 * (smoothstep(20.0, 32.0, e) + smoothstep(-42.0, -54.0, e))
            + 5.0 * (smoothstep(34.0, 62.0, e) + smoothstep(-56.0, -76.0, e)))


def build_head(J, G, spec):
    """The sculpted head (its directions from head_c are kept for the UVs and the shape
    keys) and the two ears."""
    s = spec["height"] / 1.5
    nose = spec.get("nose", 1.0)
    azs = spaced(-180.0, 180.0, head_az_step)[:-1]
    els = spaced(-90.0, 90.0, head_el_step)
    bm = bmesh.new()
    coords = []

    def vert(az, el):
        coords.append((az, el))
        return bm.verts.new(head_point(J, G, az, el, s, nose))
    bottom = vert(0.0, -90.0)
    rings = [[vert(az, el) for az in azs] for el in els[1:-1]]
    top = vert(0.0, 90.0)
    n = len(azs)
    for k in range(len(rings) - 1):
        lo, hi = rings[k], rings[k + 1]
        for j in range(n):
            bm.faces.new((lo[j], lo[(j + 1) % n], hi[(j + 1) % n], hi[j]))
    for j in range(n):
        bm.faces.new((bottom, rings[0][(j + 1) % n], rings[0][j]))
        bm.faces.new((top, rings[-1][j], rings[-1][(j + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    head = bm_to_object("head", bm)
    add_expression_keys(head, J, G, coords, s, nose)
    parts = [head] + [build_ear(J, G, spec, side) for side in (1, -1)]
    for o in parts:
        for poly in o.data.polygons:
            poly.use_smooth = True
    return parts


def add_expression_keys(head, J, G, coords, s, nose):
    """Shape keys 'happy', 'focused' and 'sad' (face_layout.EXPRESSIONS): each vertex slides
    along the head to its new direction and keeps its own sculpted height there."""
    head.shape_key_add(name="Basis", from_mix=False)
    c = J["head_c"]
    for name in ("happy", "focused", "sad"):
        key = head.shape_key_add(name=name, from_mix=False)
        key.value = 0.0
        for i, (az, el) in enumerate(coords):
            if abs(el) > 80.0:
                continue
            daz, d_el, dr = FL.expression_move(name, az, el)
            if abs(daz) + abs(d_el) < 1e-5 and abs(dr) < 1e-7:
                continue
            d = head_dir(az + daz, el + d_el)
            key.data[i].co = c + d * (head_base(G, d) + face_bump(az, el, s, nose) + dr * s)


def build_ear(J, G, spec, side):
    """A big ear that stands off the head: a thick oval disc, dished on its outer face
    (the bowl inside the rim), narrower at the lobe, its top leaning back and its face
    turned forward so the back edge sticks out."""
    s = spec["height"] / 1.5 * (1.08 if spec["adult"] else 1.0)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=1.0)
    flare = math.radians(30.0)
    turn = Matrix.Rotation(flare, 3, "Z") @ Matrix.Rotation(math.radians(12.0), 3, "X")
    d = head_dir(FL.EAR[0], FL.EAR[1])
    # Out from the head so the front edge meets it and the back edge stands off.
    centre = J["head_c"] + d * head_base(G, d) + Vector((0.003 + 0.0165 * math.sin(flare) * 0.8, -0.004, 0)) * s
    for v in bm.verts:
        x, y, z = v.co  # x: out from the head, y: forward, z: up
        if x > 0.0:
            x -= 1.2 * (1.0 - min(y * y + z * z, 1.0))
        y *= 0.86 + 0.16 * z
        p = turn @ Vector((x * 0.0075, y * 0.0155, z * 0.0245)) * s + centre
        v.co = Vector((p.x * side, p.y, p.z))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm_to_object("ear", bm)


def hairline(style, n):
    """Elevation (degrees) of the hairline in the direction n (from the head centre)."""
    return FL.hairline(style, math.degrees(math.atan2(n.x, n.y)))


# Hair per style. Clumps: how many, their length range and root width (shares of the head
# height), thickness (share of the width), how far the middle stands off the head (share),
# the tip's curl away from the head (deg), a random turn (deg), and the lowest elevation
# (deg) a tip may reach at the front (above the brows), the sides and the back. Then a fringe
# of locks over the forehead (count, length range), a few stray strands, and how far the cap
# sits off the scalp.
HAIR = {
    "messy": dict(count=72, length=(0.32, 0.5), width=0.17, thick=0.72, stand=0.065, curl=42.0, jitter=38.0,
                  lowest=(17.0, 10.0, -32.0), fringe=(9, (0.28, 0.4)), strays=4, lift=1.05, groove=0.4),
    "short": dict(count=115, length=(0.18, 0.28), width=0.12, thick=0.62, stand=0.018, curl=12.0, jitter=10.0,
                  lowest=(30.0, 12.0, -26.0), fringe=(0, (0.0, 0.0)), strays=0, lift=1.035, groove=0.35,
                  part=-0.32),
    "spiky": dict(count=46, length=(0.3, 0.48), width=0.21, thick=0.6, stand=0.15, curl=14.0, jitter=24.0,
                  lowest=(26.0, 10.0, -28.0), fringe=(0, (0.0, 0.0)), strays=0, lift=1.045),
    "receding": dict(count=44, length=(0.1, 0.17), width=0.15, thick=0.55, stand=0.014, curl=10.0, jitter=16.0,
                     lowest=(54.0, 6.0, -24.0), fringe=(0, (0.0, 0.0)), strays=0, lift=1.03),
}
# groove: how deep the crease along each clump's outer face is (a share of its thickness),
# so a clump reads as two strands; part: a side parting at this x of the head's direction
# (short hair is combed away from it), or none.
HAIR_RINGS = 8      # rings along each clump
HAIR_SEGMENTS = 8   # sides round each clump


def build_hair(J, G, style):
    """A thin cap over the scalp, then clumps of hair on it: tapered, flattened locks that
    follow the style's flow and curl away from the head at their tips (messy: out from the
    crown, a fringe falling over the forehead and a few strays; short: close tufts; spiky:
    up and back; receding: sides and back only). UVs: the cap wraps the head (strands run
    down it); each clump has u round it and v from root (0) to tip (1)."""
    P = HAIR[style]
    c = J["head_c"]
    height = G["head"][2] * 2.0
    rnd = __import__("random").Random(sum(map(ord, style)))
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    lift = P["lift"]
    groove = P.get("groove", 0.0)
    part = P.get("part")
    low_front, low_side, low_back = P["lowest"]

    def surface(d, scale):
        return c + d * (head_base(G, d) * scale)

    def lowest(d):
        """Lowest elevation (deg) a tip may reach in the direction d."""
        fwd = math.cos(math.atan2(d.x, d.y))
        return low_side + (low_front - low_side) * max(fwd, 0.0) + (low_back - low_side) * max(-fwd, 0.0)

    def elevation(d):
        return math.degrees(math.asin(max(-1.0, min(1.0, d.z))))

    # Cap: a grid over the scalp whose lowest ring runs just above the painted hairline (the
    # face texture paints the soft edge below it), closed by a fan at the crown.
    cols, rows = 60, 12
    cap_faces = []
    grid = []
    for k in range(rows):
        row = []
        for j in range(cols):
            az = -180.0 + j / cols * 360.0
            hl = FL.hairline(style, az) + 1.5
            el = hl + (90.0 - hl) * (k / rows) ** 0.9
            d = head_dir(az, el)
            bump = 0.004 * (noise.noise(d * 5.0) * 0.5 + 0.5) * smoothstep(0.0, 2.0, k)
            row.append((bm.verts.new(surface(d, lift) + d * bump), az, el))
        grid.append(row)
    crown_v = bm.verts.new(surface(Vector((0, 0, 1)), lift) + Vector((0, 0, 0.004)))

    def cap_face(corners):
        f = bm.faces.new([v for v, _az, _el in corners])
        us = [((0.5 + az / 360.0) * 3.0, (90.0 - el) / 90.0) for _v, az, el in corners]
        if max(u for u, _ in us) - min(u for u, _ in us) > 1.5:
            us = [(u + 3.0 if u < 1.5 else u, v) for u, v in us]
        for loop, (u, v) in zip(f.loops, us):
            loop[uvl].uv = (u, 1.0 - v)
        cap_faces.append(f)
    for k in range(rows - 1):
        for j in range(cols):
            j2 = (j + 1) % cols
            cap_face([grid[k][j], grid[k][j2], grid[k + 1][j2], grid[k + 1][j]])
    for j in range(cols):
        j2 = (j + 1) % cols
        a, b = grid[-1][j], grid[-1][j2]
        cap_face([a, b, (crown_v, (a[1] + b[1]) * 0.5 if abs(a[1] - b[1]) < 180 else a[1], 90.0)])

    clumps = []  # (faces, probe face, a point on the axis by it)

    def lock(d0, flow, length, w0, th, stand, curl, twist):
        """One clump rooted at the direction d0, leaving along `flow` (a tangent)."""
        root = surface(d0, lift - 0.012)
        rings = HAIR_RINGS

        def trace(L):
            pts = [root]
            d = flow
            for k in range(1, rings):
                t = k / (rings - 1)
                p = pts[-1] + d * (L / (rings - 1))
                q = (p - c).normalized()
                want = lift + (stand / height) * 2.0 * math.sin(t * math.pi * 0.6)
                if (p - c).length < head_base(G, q) * want:
                    p = surface(q, want)
                pts.append(p)
                Nk = head_normal(G, (p - c).normalized())
                # Hug the head along the root half, then let the tip curl away from it and
                # turn a little to one side.
                d = (d - Nk * d.dot(Nk) * 0.6 * (1.0 - smoothstep(0.35, 0.6, t))).normalized()
                if style in ("messy", "short") and q.z < 0.55:
                    d = (d + Vector((0, 0, -0.18 * t))).normalized()
                if t > 0.4:
                    side = d.cross(Nk)
                    if side.length > 1e-4:
                        d = Quaternion(side.normalized(), curl / (rings - 1) * 1.6) @ d
                    d = Quaternion(Nk, twist / (rings - 1) * 1.6) @ d
            return pts

        # Shorten clumps that would hang into the face, over the ears or down the neck.
        L = length
        pts = trace(L)
        for _try in range(4):
            bad = next((k for k, p in enumerate(pts)
                        if elevation((p - c).normalized()) < lowest((p - c).normalized())), None)
            if bad is None:
                break
            L *= max(0.25, (bad - 0.6) / (rings - 1))
            pts = trace(L)
        segs = HAIR_SEGMENTS
        ring_verts = []
        for k, p in enumerate(pts):
            t = k / (rings - 1)
            tan = (pts[min(k + 1, rings - 1)] - pts[max(k - 1, 0)]).normalized()
            out = head_normal(G, (p - c).normalized())
            b = (out - tan * out.dot(tan))
            b = b.normalized() if b.length > 1e-5 else tan.orthogonal().normalized()
            a = tan.cross(b)
            # Full through the root half, then tapering to the tip.
            wk = w0 * (1.0 + 0.15 * math.sin(t * math.pi)) * (1.0 - smoothstep(0.3, 1.0, t)) ** 0.65
            hk = th * (1.0 - smoothstep(0.4, 1.0, t)) ** 0.5
            ring = []
            for j in range(segs + 1):
                ang = j / segs * math.tau
                # The crease along the outer face (the side away from the head).
                dent = 1.0 - groove * math.exp(-((ang - math.pi * 0.5) / 0.5) ** 2) * (1.0 - smoothstep(0.7, 1.0, t))
                ring.append(bm.verts.new(p + a * math.cos(ang) * wk * 0.5 + b * math.sin(ang) * hk * 0.5 * dent))
            ring_verts.append(ring)
        tip = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * L * 0.05)
        faces = []
        for k in range(rings - 1):
            for j in range(segs):
                f = bm.faces.new((ring_verts[k][j], ring_verts[k][j + 1], ring_verts[k + 1][j + 1],
                                  ring_verts[k + 1][j]))
                faces.append(f)
                for loop, (uu, vv) in zip(f.loops, ((j / segs, k / (rings - 1)), ((j + 1) / segs, k / (rings - 1)),
                                                     ((j + 1) / segs, (k + 1) / (rings - 1)),
                                                     (j / segs, (k + 1) / (rings - 1)))):
                    loop[uvl].uv = (uu, 1.0 - vv * 0.98)
        last = ring_verts[-1]
        for j in range(segs):
            f = bm.faces.new((last[j], last[j + 1], tip))
            faces.append(f)
            for loop, (uu, vv) in zip(f.loops, ((j / segs, 0.98), ((j + 1) / segs, 0.98), ((j + 0.5) / segs, 1.0))):
                loop[uvl].uv = (uu, 1.0 - vv)
        clumps.append((faces, faces[segs + 1], pts[1]))

    def tangent(d, v):
        n = head_normal(G, d)
        v = v - n * v.dot(n)
        return v.normalized() if v.length > 1e-5 else n.orthogonal().normalized()

    # Clumps rooted on an even spread of points over the hair area. Hair grows away from the
    # crown (for a receding line, from the top of the forehead).
    crown = Vector((0.0, 0.4, 0.92) if style == "receding" else (0.0, -0.35, 0.94)).normalized()
    golden = math.pi * (3.0 - math.sqrt(5.0))
    spots = []
    total = 4000
    for i in range(total):
        z = 1.0 - (i + 0.5) / total * 2.0
        rad = math.sqrt(max(0.0, 1.0 - z * z))
        n = Vector((math.cos(golden * i) * rad, math.sin(golden * i) * rad, z))
        if elevation(n) >= hairline(style, n) + 3.0:
            spots.append(n)
    count = P["count"]
    for i in range(count):
        d0 = spots[int((i + 0.5) / count * len(spots))]
        N = head_normal(G, d0)
        if style == "spiky":
            flow = (N * 0.9 + Vector((0.0, -0.45, 0.6))).normalized()
        elif part is not None:
            # Combed away from the side parting, sideways and a little back.
            away = 1.0 if d0.x > part else -1.0
            if abs(d0.x - part) < 0.035 and d0.y > -0.3:
                continue  # the parting itself shows the cap
            flow = tangent(d0, Vector((away, -0.35, -0.15)))
        else:
            flow = tangent(d0, d0 * d0.dot(crown) - crown) if (d0 - crown).length > 0.05 else tangent(d0, Vector((0, -1, 0)))
        flow = Quaternion(N, math.radians(rnd.uniform(-P["jitter"], P["jitter"]))) @ flow
        top = max(d0.z, 0.0)
        # Near the top the clumps lie flatter and curl less, so the crown doesn't rise into a
        # lump; the sides and back keep the volume.
        flat = smoothstep(0.75, 0.97, top)
        lock(d0, flow, height * rnd.uniform(*P["length"]) * (1.0 - 0.25 * flat),
             height * P["width"] * rnd.uniform(0.75, 1.15),
             height * P["width"] * P["thick"], height * P["stand"] * rnd.uniform(0.5, 1.2) * (0.5 + 0.5 * top) * (1.0 - 0.6 * flat),
             math.radians(P["curl"]) * rnd.uniform(0.5, 1.3) * (1.0 - 0.6 * flat), math.radians(rnd.uniform(-30.0, 30.0)))
    # The fringe: locks rooted just behind the front hairline, falling down the forehead and
    # a little out toward their own side, the tips curling out and to alternate sides.
    nf, (f_lo, f_hi) = P["fringe"]
    for i in range(nf):
        az = -38.0 + 76.0 * (i + 0.5) / nf + rnd.uniform(-3.0, 3.0)
        el = FL.hairline(style, az) + rnd.uniform(5.0, 11.0)
        d0 = head_dir(az, el)
        a, e = math.radians(az), math.radians(el)
        down = Vector((math.sin(a) * math.sin(e), math.cos(a) * math.sin(e), -math.cos(e)))
        across = Vector((math.cos(a), -math.sin(a), 0.0))
        if style == "spiky":
            flow = tangent(d0, -down * 0.3 + Vector((0, 1, 0)) + across * (az / 38.0) * 0.3)
        else:
            flow = tangent(d0, down + across * (az / 38.0) * 0.45)
        lock(d0, flow, height * rnd.uniform(f_lo, f_hi), height * P["width"] * rnd.uniform(0.8, 0.95),
             height * P["width"] * P["thick"] * 0.85, height * 0.015,
             math.radians(22.0 if style != "spiky" else 12.0), math.radians(36.0 * (1 if i % 2 else -1)))
    # Strays: a few thin strands over the ears, falling down and curling out.
    for i in range(P["strays"]):
        side = 1.0 if i % 2 else -1.0
        az = side * rnd.uniform(62.0, 112.0)
        el = FL.hairline(style, az) + rnd.uniform(6.0, 12.0)
        d0 = head_dir(az, el)
        flow = Quaternion(head_normal(G, d0), math.radians(rnd.uniform(-25, 25))) @ tangent(d0, Vector((0, -0.3, -1)))
        lock(d0, flow, height * rnd.uniform(0.2, 0.28), height * 0.06, height * 0.04, height * 0.03,
             math.radians(45.0), math.radians(rnd.uniform(-40.0, 40.0)))
    bm.normal_update()
    # Normals out: the cap away from the head centre, each clump away from its own axis.
    for f in cap_faces:
        if f.normal.dot(f.calc_center_median() - c) < 0.0:
            f.normal_flip()
    for faces, probe, centre in clumps:
        if probe.normal.dot(probe.calc_center_median() - centre) < 0.0:
            for f in faces:
                f.normal_flip()
    obj = bm_to_object("hair", bm)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def tube(name, rings, segments=16, closed_top=False):
    """rings: list of (centre Vector, rx, ry). An open tube through them (vertical)."""
    bm = bmesh.new()
    loops = []
    for ctr, rx, ry in rings:
        loop = []
        for i in range(segments):
            a = i / segments * math.tau
            loop.append(bm.verts.new(ctr + Vector((math.sin(a) * rx, math.cos(a) * ry, 0))))
        loops.append(loop)
    for k in range(len(loops) - 1):
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((loops[k][i], loops[k][j], loops[k + 1][j], loops[k + 1][i]))
    bm.normal_update()
    obj = bm_to_object(name, bm)
    # Normals out: the rings go top to bottom or bottom to top depending on caller.
    mid = sum((r[0] for r in rings), Vector()) / len(rings)
    p = obj.data.polygons[0]
    if p.normal.dot(p.center - Vector((mid.x, mid.y, p.center.z))) < 0:
        obj.data.flip_normals()
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def limb_ring(J, a, b, t, r, length, name):
    """A short sleeve/hem ring around the segment a-b at parameter t."""
    pa, pb = J[a], J[b]
    axis = (pb - pa).normalized()
    ctr = pa.lerp(pb, t)
    bm = bmesh.new()
    seg = 14
    ref = Vector((0, 1, 0))
    u = (ref - axis * ref.dot(axis)).normalized()
    w = axis.cross(u)
    loops = []
    for k, off in enumerate((-length * 0.5, length * 0.5)):
        rr = r * (1.0 + 0.12 * k)
        loops.append([bm.verts.new(ctr + axis * off + (u * math.cos(i / seg * math.tau)
                                                        + w * math.sin(i / seg * math.tau)) * rr) for i in range(seg)])
    for i in range(seg):
        j = (i + 1) % seg
        bm.faces.new((loops[0][i], loops[0][j], loops[1][j], loops[1][i]))
    bm.normal_update()
    obj = bm_to_object(name, bm)
    poly = obj.data.polygons[0]
    if poly.normal.dot(poly.center - ctr) < 0:
        obj.data.flip_normals()
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def build_gamcha(J, G, spec):
    s = spec["height"] / 1.5
    parts = []
    nb = J["neck"]
    # Loop around the neck, resting on the shoulders: a thin torus.
    bm = bmesh.new()
    seg, sides = 22, 8
    R = G["neck"] + 0.03 * s
    rr = 0.02 * s
    loops = []
    for i in range(seg):
        a = i / seg * math.tau
        ctr = nb + Vector((math.sin(a) * R * 1.2, math.cos(a) * R, -0.01 * s + 0.025 * s * math.cos(a) * -1))
        radial = Vector((math.sin(a), math.cos(a), 0))
        loop = []
        for k in range(sides):
            b = k / sides * math.tau
            loop.append(bm.verts.new(ctr + radial * math.cos(b) * rr * 1.3 + Vector((0, 0, 1)) * math.sin(b) * rr))
        loops.append(loop)
    for i in range(seg):
        for k in range(sides):
            bm.faces.new((loops[i][k], loops[(i + 1) % seg][k], loops[(i + 1) % seg][(k + 1) % sides],
                          loops[i][(k + 1) % sides]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    parts.append(bm_to_object("gamcha_loop", bm))
    # Two ends hanging down the front of the chest.
    chest_front = G["chest"][1] + 0.012 * s
    for side in (1, -1):
        pts = []
        top = nb + Vector((side * 0.06 * s, R * 0.9, -0.02 * s))
        bottom_z = J["waist"].z - 0.03 * s
        n = 8
        for i in range(n + 1):
            t = i / n
            zz = top.z + (bottom_z - top.z) * t
            yy = max(chest_front * (1 - (1 - t) ** 3 * 0.5), top.y * (1 - t))
            pts.append(Vector((side * (0.06 + 0.012 * t) * s, yy + 0.008 * s, zz)))
        bm = bmesh.new()
        w, th = 0.026 * s, 0.006 * s
        prev = None
        for p in pts:
            q = [bm.verts.new(p + Vector((dx, dy, 0))) for dx, dy in ((-w, -th), (w, -th), (w, th), (-w, th))]
            if prev:
                for k in range(4):
                    bm.faces.new((prev[k], prev[(k + 1) % 4], q[(k + 1) % 4], q[k]))
            prev = q
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        parts.append(bm_to_object("gamcha_end", bm))
    return parts


def build_shoes(J, G, spec, kind):
    s = spec["height"] / 1.5
    parts = []
    for sd in ("R", "L"):
        ank, toe, heel = J["ankle_" + sd], J["toe_" + sd], J["heel_" + sd]
        mid = Vector(((ank.x + toe.x) * 0.5, (heel.y + toe.y) * 0.5 + 0.005 * s, 0))
        length = (toe.y - heel.y) + 0.05 * s
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        if kind == "sneakers":
            sx, sy, sz, z0 = 0.075 * s, length, 0.065 * s, 0.032 * s
        else:  # sandal sole
            sx, sy, sz, z0 = 0.07 * s, length * 0.98, 0.014 * s, 0.007 * s
        for v in bm.verts:
            x, y, z = v.co
            taper = 1.0 - 0.25 * max(y, 0) * 2 if kind == "sneakers" else 1.0
            zz = z * sz
            if kind == "sneakers" and y > 0.1 and z > 0:
                zz -= sz * 0.35 * (y - 0.1) * 2.5  # toe cap slopes down
            v.co = Vector((x * sx * taper, y * sy, zz)) + mid + Vector((0, 0, z0))
        if kind == "sneakers":
            bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=0.6)
        bm.normal_update()
        o = bm_to_object("shoe_" + sd, bm)
        for p in o.data.polygons:
            p.use_smooth = kind == "sneakers"
        parts.append((o, "foot_" + sd))
        if kind == "sandals":
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0)
            for v in bm.verts:
                v.co = Vector((v.co.x * 0.072 * s, v.co.y * 0.02 * s, v.co.z * 0.012 * s)) \
                    + Vector((mid.x, mid.y + 0.02 * s, 0.035 * s))
            o2 = bm_to_object("strap_" + sd, bm)
            parts.append((o2, "foot_" + sd))
    return parts


def build_skirt(J, G, spec, top_z, bottom_z, top_r, bottom_r, folds, name):
    rings = []
    n = 7
    for i in range(n + 1):
        t = i / n
        zz = top_z + (bottom_z - top_z) * t
        rx = top_r[0] + (bottom_r[0] - top_r[0]) * smoothstep(0, 1, t)
        ry = top_r[1] + (bottom_r[1] - top_r[1]) * smoothstep(0, 1, t)
        rings.append((Vector((0, 0.005, zz)), rx, ry))
    obj = tube(name, rings, segments=28)
    # Soft vertical folds.
    for v in obj.data.vertices:
        a = math.atan2(v.co.x, v.co.y)
        t = (top_z - v.co.z) / max(top_z - bottom_z, 1e-6)
        k = 1.0 + 0.04 * t * math.sin(a * folds)
        v.co.x *= k
        v.co.y = (v.co.y - 0.005) * k + 0.005
    return obj


def build_glasses(J, G, spec):
    """Round reading glasses: two thin rims in front of the eyes, a bridge over the nose and
    arms back over the ears. Thin square tubes; Godot draws no outline on them."""
    s = spec["height"] / 1.5
    nose = spec.get("nose", 1.0)
    rx, rz, t = 0.0185 * s, 0.0165 * s, 0.0011 * s
    bm = bmesh.new()

    def tube(pts, closed):
        n = len(pts)
        loops = []
        for i, p in enumerate(pts):
            a = pts[(i - 1) % n] if closed or i > 0 else p
            b = pts[(i + 1) % n] if closed or i < n - 1 else p
            along = (b - a).normalized()
            across = along.cross(Vector((0, 0, 1)))
            if across.length < 1e-4:
                across = along.cross(Vector((0, 1, 0)))
            across.normalize()
            up = across.cross(along).normalized()
            loops.append([bm.verts.new(p + (across * math.cos(k * math.pi / 2) + up * math.sin(k * math.pi / 2)) * t)
                          for k in range(4)])
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            for k in range(4):
                bm.faces.new((loops[i][k], loops[j][k], loops[j][(k + 1) % 4], loops[i][(k + 1) % 4]))
        if not closed:
            bm.faces.new(loops[0])
            bm.faces.new(loops[-1][::-1])

    bridge = head_point(J, G, 0.0, FL.EYE_EL, s, nose)
    centres = {}
    for side in (1, -1):
        eye = head_point(J, G, side * FL.EYE_AZ, FL.EYE_EL, s, nose)
        c = Vector((eye.x + side * 0.002 * s, max(eye.y + 0.017 * s, bridge.y - 0.001 * s), eye.z + 0.001 * s))
        centres[side] = c
        # The rim, its outer half swept back a little to follow the face.
        rim = []
        for i in range(20):
            a = i / 20 * math.tau
            x = math.cos(a) * rx * side
            rim.append(c + Vector((x, -max(0.0, math.cos(a)) * 0.004 * s, math.sin(a) * rz)))
        tube(rim, True)
        # The arm: from the rim's outer edge, back along the side of the head to over the ear.
        arm = [c + Vector((side * rx, -0.004 * s, rz * 0.35))]
        for az in (58, 74, 90, 104):
            d = head_dir(side * az, FL.EAR[1] + 7.0)
            arm.append(head_point(J, G, side * az, FL.EAR[1] + 7.0, s, nose) + head_normal(G, d) * 0.005 * s)
        tube(arm, False)
    # The bridge: a low arch over the nose between the rims' inner edges.
    bridge_pts = []
    for i in range(7):
        u = i / 6
        x = centres[1].x - rx + (centres[-1].x + rx - (centres[1].x - rx)) * u
        y = max(centres[1].y, bridge.y + 0.003 * s) + 0.001 * s * math.sin(u * math.pi)
        z = centres[1].z + rz * 0.3 + 0.003 * s * math.sin(u * math.pi)
        bridge_pts.append(Vector((x, y, z)))
    tube(bridge_pts, False)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return [bm_to_object("glasses", bm)]


# --- Hands -----------------------------------------------------------------------
#
# Each hand is a palm and five separate fingers, every finger a smooth tapered tube
# with a rounded tip, bent at its joints by three bones (thumb_01..03, index_01..03,
# middle_, ring_, pinky_; suffix _R/_L). Bone roll: local Z points to the side the
# finger curls toward, so a positive turn about local X curls it in (Godot poses
# the fingers that way). The rest pose is a relaxed, slightly curled hand.

FINGERS = ("thumb", "index", "middle", "ring", "pinky")
FINGER_PREFIXES = tuple(f + "_0" for f in FINGERS)
# Right hand, in metres for a 1.5 m kid (scaled by G["hand_scale"]). Per finger:
# knuckle offset toward the thumb side, knuckle distance from the wrist, arch toward
# the palm, splay toward the thumb (deg), radius, and the three segment lengths.
FINGER_SPEC = {
    "index": (0.0205, 0.072, 0.0015, 5.0, 0.0084, (0.026, 0.017, 0.015)),
    "middle": (0.0068, 0.075, 0.0, 1.0, 0.0087, (0.028, 0.019, 0.016)),
    "ring": (-0.0072, 0.072, 0.001, -3.0, 0.0082, (0.026, 0.018, 0.015)),
    "pinky": (-0.0205, 0.066, 0.003, -8.0, 0.0071, (0.021, 0.013, 0.013)),
}
# Thumb joints (base CMC, MCP, IP, tip) as (along, toward the thumb side, toward the
# palm): it runs along the index side of the palm and rests against the index finger.
THUMB_POINTS = [(0.012, 0.017, 0.006), (0.036, 0.029, 0.013), (0.056, 0.032, 0.017), (0.072, 0.030, 0.019)]
THUMB_RADIUS = 0.0099
REST_CURL = {"thumb": (0.0, 8.0, 8.0), "index": (8.0, 12.0, 6.0), "middle": (10.0, 14.0, 7.0),
             "ring": (12.0, 16.0, 8.0), "pinky": (14.0, 18.0, 9.0)}
# Palm stations: fraction of the length, half-width, half-thickness.
PALM_LENGTH = 0.075
PALM_RINGS = [(-0.16, 0.0245, 0.022), (0.05, 0.0255, 0.019), (0.3, 0.0275, 0.0148), (0.62, 0.029, 0.0128),
              (0.9, 0.0288, 0.0118), (1.0, 0.0272, 0.011), (1.07, 0.0235, 0.0094), (1.11, 0.017, 0.0068)]


def rotated(v, axis, deg):
    return Quaternion(axis.normalized(), math.radians(deg)) @ v


def hand_axes(J, sd):
    """Rest-pose axes of a hand: along (wrist to fingertips), thumb side, palm normal."""
    along = (J["hand_" + sd] - J["wrist_" + sd]).normalized()
    thumb = Vector((0, 1, 0))
    thumb = (thumb - along * thumb.dot(along)).normalized()
    c = along.cross(thumb)
    return along, thumb, (-c if sd == "R" else c)


def mirror_x(v):
    return Vector((-v.x, v.y, v.z))


def finger_layout(J, G):
    """Right and left finger chains: {(finger, side): (points[4], radius, curl_side)}.
    points = base joint (knuckle or thumb CMC), two middle joints, fingertip."""
    hs = G["hand_scale"]
    w = J["wrist_R"]
    along, thumb, palm = hand_axes(J, "R")
    out = {}
    for f, (across, knuckle, arch, splay, r, lens) in FINGER_SPEC.items():
        d = rotated(along, palm, -splay)  # a turn about the palm normal: + moves toward the little finger
        axis = d.cross(palm).normalized()
        pts = [w + along * knuckle * hs + thumb * across * hs + palm * arch * hs]
        cur = d
        for k in range(3):
            cur = rotated(cur, axis, REST_CURL[f][k])
            pts.append(pts[-1] + cur * lens[k] * hs)
        out[(f, "R")] = (pts, r * hs, palm)
    pts = [w + (along * a + thumb * c + palm * b) * hs for a, c, b in THUMB_POINTS]
    # The thumb curls toward the middle of the palm (across it, and palm-ward).
    out[("thumb", "R")] = (pts, THUMB_RADIUS * hs, (-thumb * 0.75 + palm * 0.66).normalized())
    for (f, _sd), (pts, r, side) in list(out.items()):
        out[(f, "L")] = ([mirror_x(p) for p in pts], r, mirror_x(side))
    return out


def finger_bones(layout):
    """(name, head, tail, parent, roll_z) for every finger bone."""
    bones = []
    for (f, sd), (pts, _r, side) in layout.items():
        for k in range(3):
            seg = (pts[k + 1] - pts[k]).normalized()
            z = (side - seg * side.dot(seg)).normalized()
            parent = "hand_" + sd if k == 0 else "%s_0%d_%s" % (f, k, sd)
            bones.append(("%s_0%d_%s" % (f, k + 1, sd), pts[k], pts[k + 1], parent, z))
    return bones


def _sweep(bm, path, radius_at, side_ref, segs, weights_at, verts_out):
    """Tube through `path` (list of (point, arc length)), rings slightly flattened
    toward `side_ref`, closed at the start, with a rounded cap at the end.
    weights_at(arc) -> {bone: weight}. Appends (BMVert, weights) to verts_out.
    Returns (faces, probe): probe = (a side face, the centre of its ring)."""
    faces = []
    rings = []
    n = len(path)
    for i, (p, a) in enumerate(path):
        t = (path[min(i + 1, n - 1)][0] - path[max(i - 1, 0)][0]).normalized()
        v = (side_ref - t * side_ref.dot(t)).normalized()
        u = t.cross(v)
        r = radius_at(a)
        ring = []
        for k in range(segs):
            ang = k / segs * math.tau
            q = p + u * math.cos(ang) * r * 1.05 + v * (math.sin(ang) * r * 0.93 + r * 0.03)
            bv = bm.verts.new(q)
            verts_out.append((bv, weights_at(a)))
            ring.append(bv)
        rings.append((ring, p, t, u, v, r, a))
    probe = None
    for k in range(len(rings) - 1):
        ra, rb = rings[k][0], rings[k + 1][0]
        for i in range(segs):
            j = (i + 1) % segs
            faces.append(bm.faces.new((ra[i], ra[j], rb[j], rb[i])))
            if probe is None and k == len(rings) // 2:
                probe = (faces[-1], rings[k][1])
    # Start: a flat fan (it sits inside the palm).
    ring0, p0, t0, *_rest, a0 = rings[0]
    c0 = bm.verts.new(p0 - t0 * radius_at(a0) * 0.3)
    verts_out.append((c0, weights_at(a0)))
    for i in range(segs):
        faces.append(bm.faces.new((ring0[(i + 1) % segs], ring0[i], c0)))
    # End: a rounded tip.
    last, p1, t1, u1, v1, r1, a1 = rings[-1]
    prev = last
    steps = 3
    for s_i in range(1, steps + 1):
        phi = s_i / (steps + 0.6) * math.pi * 0.5
        ring = []
        for k in range(segs):
            ang = k / segs * math.tau
            q = (p1 + t1 * math.sin(phi) * r1 * 0.95 + u1 * math.cos(ang) * r1 * 1.05 * math.cos(phi)
                 + v1 * (math.sin(ang) * r1 * 0.93 + r1 * 0.03) * math.cos(phi))
            bv = bm.verts.new(q)
            verts_out.append((bv, weights_at(a1)))
            ring.append(bv)
        for i in range(segs):
            j = (i + 1) % segs
            faces.append(bm.faces.new((prev[i], prev[j], ring[j], ring[i])))
        prev = ring
    tip = bm.verts.new(p1 + t1 * r1 * 0.95)
    verts_out.append((tip, weights_at(a1)))
    for i in range(segs):
        faces.append(bm.faces.new((prev[i], prev[(i + 1) % segs], tip)))
    return faces, probe


def _chain_weights(bones, bounds, blend):
    """Weights along a finger: bones[k] owns the arc between bounds[k-1] and bounds[k],
    blended linearly over +-blend around each boundary."""
    def at(a):
        for k, b in enumerate(bounds):
            if a < b - blend:
                return {bones[k]: 1.0}
            if a <= b + blend:
                w = (a - (b - blend)) / (2.0 * blend)
                return {bones[k]: 1.0 - w, bones[k + 1]: w}
        return {bones[-1]: 1.0}
    return at


def build_hand(J, G, layout, sd):
    """Palm and five fingers for one side, weighted to hand_<sd> and its finger bones."""
    hs = G["hand_scale"]
    bm = bmesh.new()
    verts = []
    parts = []  # (faces, probe face, probe centre): each part is oriented on its own
    w = J["wrist_" + sd]
    along, across, palm = hand_axes(J, sd)
    # Palm: rounded slab rings from the wrist to the knuckles.
    segs = 12
    rings = []
    palm_faces = []
    for frac, hw, ht in PALM_RINGS:
        c = w + along * frac * PALM_LENGTH * hs
        ring = []
        for k in range(segs):
            ang = k / segs * math.tau
            cs, sn = math.cos(ang), math.sin(ang)
            # Superellipse: flat back and palm, round sides.
            ex = 2.0 / 2.4
            x = math.copysign(abs(cs) ** ex, cs) * hw * hs
            y = math.copysign(abs(sn) ** ex, sn) * ht * hs
            bv = bm.verts.new(c + across * x + palm * y)
            verts.append((bv, {"hand_" + sd: 1.0}))
            ring.append(bv)
        rings.append((ring, c))
    for k in range(len(rings) - 1):
        ra, rb = rings[k][0], rings[k + 1][0]
        for i in range(segs):
            j = (i + 1) % segs
            palm_faces.append(bm.faces.new((ra[i], ra[j], rb[j], rb[i])))
    palm_probe = (palm_faces[len(palm_faces) // 2], rings[len(rings) // 2][1])
    for idx, sign in ((0, -1.0), (len(rings) - 1, 1.0)):
        ring, c = rings[idx]
        cv = bm.verts.new(c + along * sign * 0.004 * hs)
        verts.append((cv, {"hand_" + sd: 1.0}))
        for i in range(segs):
            j = (i + 1) % segs
            palm_faces.append(bm.faces.new((ring[i], ring[j], cv) if sign > 0 else (ring[j], ring[i], cv)))
    parts.append((palm_faces, palm_probe))
    # Fingers.
    for f in FINGERS:
        pts, r, side = layout[(f, sd)]
        base_ext = (0.012 if f != "thumb" else 0.006) * hs
        start = pts[0] - (pts[1] - pts[0]).normalized() * base_ext
        poly = [start] + pts
        arcs = [0.0]
        for k in range(1, len(poly)):
            arcs.append(arcs[-1] + (poly[k] - poly[k - 1]).length)
        step = 0.005 * hs
        path = []
        a = 0.0
        while a < arcs[-1] - 1e-6:
            k = max(i for i in range(len(arcs) - 1) if arcs[i] <= a)
            t = (a - arcs[k]) / max(arcs[k + 1] - arcs[k], 1e-9)
            path.append((poly[k].lerp(poly[k + 1], t), a))
            a += step
        path.append((poly[-1], arcs[-1]))
        total = arcs[-1]
        knuckles = arcs[1:4]

        def radius_at(arc, r=r, total=total, knuckles=knuckles, f=f):
            taper = 1.0 - 0.17 * smoothstep(knuckles[0], total, arc)
            bump = sum(0.04 * max(0.0, 1.0 - abs(arc - kk) / (0.006 * hs)) for kk in knuckles[1:])
            if f == "thumb":  # the fleshy pad at the thumb's base joins it to the palm
                base = 1.0 + 0.55 * (1.0 - smoothstep(knuckles[0], knuckles[1], arc))
            else:
                base = 1.0 + 0.04 * (1.0 - smoothstep(0.0, knuckles[0] + 0.006 * hs, arc))
            return r * taper * (1.0 + bump) * base

        names = ["hand_" + sd] + ["%s_0%d_%s" % (f, k, sd) for k in (1, 2, 3)]
        parts.append(_sweep(bm, path, radius_at, side, 10, _chain_weights(names, knuckles, 0.005 * hs), verts))
        # A nail on the back of the last segment (its own material, no outline in Godot).
        a_d, b_d = pts[2], pts[3]
        t_d = (b_d - a_d).normalized()
        v_d = (side - t_d * side.dot(t_d)).normalized()
        u_d = t_d.cross(v_d)
        rows = []
        for frac in (0.32, 0.5, 0.68, 0.84):
            rr = radius_at(arcs[3] + (arcs[4] - arcs[3]) * frac) * 1.07
            ctr = a_d.lerp(b_d, frac)
            half = 0.6 if frac < 0.8 else 0.5
            row = []
            for j in range(5):
                ang = -math.pi * 0.5 + (j / 4.0 - 0.5) * 2.0 * half
                q = ctr + u_d * math.cos(ang) * rr * 1.05 + v_d * (math.sin(ang) * rr * 0.93 + rr * 0.03)
                bv = bm.verts.new(q)
                verts.append((bv, {names[3]: 1.0}))
                row.append(bv)
            rows.append(row)
        nail_faces = []
        for i in range(3):
            for j in range(4):
                nf = bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
                nf.material_index = 1
                nail_faces.append(nf)
        parts.append((nail_faces, (nail_faces[5], a_d.lerp(b_d, 0.58))))
    # Normals out, part by part.
    bm.normal_update()
    for faces, (face, centre) in parts:
        if face.normal.dot(face.calc_center_median() - centre) < 0.0:
            bmesh.ops.reverse_faces(bm, faces=faces)
    bm.normal_update()
    bm.verts.index_update()
    weights = {bv.index: ws for bv, ws in verts}
    obj = bm_to_object("hand_" + sd, bm)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    groups = {}
    for i, ws in weights.items():
        for bone, wt in ws.items():
            if wt <= 0.0:
                continue
            g = groups.get(bone) or obj.vertex_groups.new(name=bone)
            groups[bone] = g
            g.add([i], wt, "REPLACE")
    return obj


# --- Rig -----------------------------------------------------------------------

BONES = [
    ("hips", "pelvis", "waist", None),
    ("spine", "waist", "chest", "hips"),
    ("chest", "chest", "neck", "spine"),
    ("neck", "neck", "neck_top", "chest"),
    ("head", "neck_top", "head_top", "neck"),
]
for _sd in ("R", "L"):
    BONES += [
        ("upper_arm_" + _sd, "shoulder_" + _sd, "elbow_" + _sd, "chest"),
        ("forearm_" + _sd, "elbow_" + _sd, "wrist_" + _sd, "upper_arm_" + _sd),
        ("hand_" + _sd, "wrist_" + _sd, "hand_" + _sd, "forearm_" + _sd),
        ("thigh_" + _sd, "hip_" + _sd, "knee_" + _sd, "hips"),
        ("shin_" + _sd, "knee_" + _sd, "ankle_" + _sd, "thigh_" + _sd),
        ("foot_" + _sd, "ankle_" + _sd, "toe_" + _sd, "shin_" + _sd),
    ]


def build_armature(name, J, fingers=()):
    """The body bones from BONES, then the finger bones: (name, head, tail, parent, roll_z)."""
    arm_data = bpy.data.armatures.new(name + "_rig")
    arm = new_object(name, arm_data)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for bname, h, t, parent in BONES:
        eb = arm_data.edit_bones.new(bname)
        eb.head = J[h]
        eb.tail = J[t]
        if parent:
            eb.parent = arm_data.edit_bones[parent]
            eb.use_connect = False
        # Roll so that local X points to the character's right where possible.
        eb.align_roll(Vector((0, 1, 0)) if abs((eb.tail - eb.head).normalized().y) < 0.9 else Vector((0, 0, 1)))
    for bname, head, tail, parent, roll_z in fingers:
        eb = arm_data.edit_bones.new(bname)
        eb.head = head
        eb.tail = tail
        eb.parent = arm_data.edit_bones[parent]
        eb.use_connect = False
        eb.align_roll(roll_z)  # local Z = the side the finger curls toward
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def segments(J):
    return {bname: (J[h], J[t]) for bname, h, t, _ in BONES}


def nearest_bone(p, segs, exclude=()):
    best, bt, bd = None, 0.0, 1e9
    for name, (a, b) in segs.items():
        if name in exclude:
            continue
        t, d = seg_point(p, a, b)
        if d < bd:
            best, bt, bd = name, t, d
    return best, bt, bd


def smooth_weights(obj, J, allowed=None, blend=0.05):
    """Distance-based weights: the nearest bone, blended with the second nearest
    around joints. Limbs only take bones from their own side."""
    segs = segments(J)
    groups = {n: obj.vertex_groups.get(n) or obj.vertex_groups.new(name=n) for n in segs}
    for v in obj.data.vertices:
        p = v.co
        cands = []
        for name, (a, b) in segs.items():
            if allowed and name not in allowed:
                continue
            side = name[-2:]
            if side == "_R" and p.x < -0.02:
                continue
            if side == "_L" and p.x > 0.02:
                continue
            t, d = seg_point(p, a, b)
            cands.append((d, name))
        cands.sort()
        d0, n0 = cands[0]
        if len(cands) > 1:
            d1, n1 = cands[1]
            w1 = max(0.0, 1.0 - (d1 - d0) / blend) * 0.5
        else:
            w1, n1 = 0.0, None
        groups[n0].add([v.index], 1.0 - w1, "REPLACE")
        if w1 > 0.0:
            groups[n1].add([v.index], w1, "REPLACE")


def rigid_weights(obj, bone):
    g = obj.vertex_groups.new(name=bone)
    g.add([v.index for v in obj.data.vertices], 1.0, "REPLACE")


def skirt_weights(obj, J, top_z, bottom_z, leg_share):
    """Top follows the hips; lower down each side follows its thigh and shin a little."""
    gh = obj.vertex_groups.new(name="hips")
    gs = {sd: (obj.vertex_groups.new(name="thigh_" + sd), obj.vertex_groups.new(name="shin_" + sd))
          for sd in ("R", "L")}
    for v in obj.data.vertices:
        t = (top_z - v.co.z) / max(top_z - bottom_z, 1e-6)
        side = smoothstep(-0.05, 0.05, v.co.x)  # 1 = right
        leg = smoothstep(0.1, 1.0, t) * leg_share
        knee_t = smoothstep(0.55, 1.0, t)
        gh.add([v.index], 1.0 - leg, "REPLACE")
        both = 0.001 < side < 0.999  # on the centre line: thighs only (at most 4 bones)
        for sd, share in (("R", side), ("L", 1.0 - side)):
            if share * leg > 0.001:
                shin = 0.0 if both else knee_t * 0.5
                gs[sd][0].add([v.index], share * leg * (1.0 - shin), "REPLACE")
                if shin > 0.0:
                    gs[sd][1].add([v.index], share * leg * shin, "REPLACE")


# --- Materials and UVs -----------------------------------------------------------

def material(name, colour=None, tex=None):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.9
    if tex:
        img = bpy.data.images.get(tex + ".png") or bpy.data.images.load(os.path.join(TEX, tex + ".png"))
        node = m.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = img
        m.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*[c ** 2.2 for c in colour], 1.0)
    return m


def set_material(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def bone_frame(a, b, ref=Vector((0, 1, 0))):
    axis = (b - a).normalized()
    if abs(axis.dot(ref)) > 0.95:
        ref = Vector((1, 0, 0))
    u = (ref - axis * ref.dot(axis)).normalized()
    w = axis.cross(u)
    return axis, u, w


def cyl_uv(obj, face_frames, mode, layer="UVMap"):
    """Set UVs per face corner. face_frames[poly.index] = (origin, axis, u, w,
    scale_u, scale_v, v0, kind[, v_range, flip]); kind 'metric' uses arc length, 'wrap'
    one turn = 1. For a wrap, v_range = (a, b) squeezes v (0..1) into a..b of the texture
    (an atlas) and flip mirrors u (the left arm and leg, so both inner sides match)."""
    uv = obj.data.uv_layers.get(layer) or obj.data.uv_layers.new(name=layer)
    me = obj.data
    for poly in me.polygons:
        fr = face_frames.get(poly.index)
        if fr is None:
            for li in poly.loop_indices:
                uv.data[li].uv = (0.5, 0.5)
            continue
        origin, axis, u, w, su, sv, v0, kind = fr[:8]
        v_range = fr[8] if len(fr) > 8 else None
        flip = fr[9] if len(fr) > 9 else False
        angs, rads, alongs = [], [], []
        for li in poly.loop_indices:
            p = me.vertices[me.loops[li].vertex_index].co - origin
            along = p.dot(axis)
            perp = p - axis * along
            angs.append(math.atan2(perp.dot(w), perp.dot(u)))
            rads.append(perp.length)
            alongs.append(along)
        if max(angs) - min(angs) > math.pi:
            angs = [a + math.tau if a < 0 else a for a in angs]
        for li, a, r, al in zip(poly.loop_indices, angs, rads, alongs):
            # Blender's UV origin is the image's bottom left: v counts down from the top here.
            if kind == "metric":
                uv.data[li].uv = (a * max(r, 0.01) * su, 1.0 - (al - v0) * sv)
            else:
                uu = 0.5 + a / math.tau
                vv = (al - v0) * sv
                if v_range:
                    vv = v_range[0] + (v_range[1] - v_range[0]) * min(max(vv, 0.0), 1.0)
                uv.data[li].uv = (1.0 - uu if flip else uu, 1.0 - vv)


# --- Assembly --------------------------------------------------------------------

def top_atlas(spec):
    return PANJABI_ATLAS if spec["top"]["kind"] == "panjabi" else TOP_ATLAS


def fold_frame(J, spec, part, bone="spine"):
    """UV2 frame for the cloth folds atlas (paint_outfits.py): torso, sleeve, pelvis or
    leg. Sleeves and legs mirror u on the left, so the inner side is at u = 0.25 on both."""
    s = spec["height"] / 1.5
    top, bottom = spec["top"], spec["bottom"]
    hem_z = J["pelvis"].z + (0.045 if top["kind"] != "panjabi" else 0.0) * s
    down = (Vector(), Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((-1, 0, 0)))
    if part == "torso":
        sh = J["shoulder_R"].z
        return (*down, 1.0, 1.0 / (sh - hem_z), -sh, "wrap", top_atlas(spec)["torso"], False)
    if part == "pelvis":
        crotch = J["hip_R"].z - 0.06 * s
        return (*down, 1.0, 1.0 / (hem_z - crotch), -hem_z, "wrap", BOTTOM_ATLAS["pelvis"], False)
    side = bone[-1]
    flip = side == "L"
    if part == "sleeve":
        sa, el, wr = J["shoulder_" + side], J["elbow_" + side], J["wrist_" + side]
        sleeve = top["sleeve"]
        rng = top_atlas(spec)["sleeve"]
        if not bone.startswith("forearm"):
            axis, u, w = bone_frame(sa, el)
            # Short sleeves: v 0..1 over the sleeve. Long: the upper arm is the first half.
            length = (el - sa).length * (sleeve if sleeve < 1.0 else 2.0)
            return (sa, axis, u, w, 1.0, 1.0 / length, 0.0, "wrap", rng, flip)
        axis, u, w = bone_frame(el, wr)
        fl = (wr - el).length * max(sleeve - 1.0, 0.05)
        return (el, axis, u, w, 1.0, 0.5 / fl, -fl, "wrap", rng, flip)
    hip, knee = J["hip_" + side], J["knee_" + side]
    axis, u, w = bone_frame(hip, knee)
    return (hip, axis, u, w, 1.0, 1.0 / ((knee - hip).length * bottom.get("length", 1.0)), 0.0, "wrap",
            BOTTOM_ATLAS["leg"], flip)


def skirt_fold_frame(top_z, bot_z, v_range):
    return (Vector(), Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((-1, 0, 0)), 1.0, 1.0 / (top_z - bot_z),
            -top_z, "wrap", v_range, False)


def body_fold_frames(body, J, spec, slots):
    """UV2 frames for the body's clothed faces (the rest get a constant UV2)."""
    segs = segments(J)
    frames = {}
    for poly in body.data.polygons:
        region = slots[poly.index]
        if region not in ("top", "sleeve", "bottom"):
            continue
        bone, _t, _d = nearest_bone(poly.center, segs)
        if region == "top":
            frames[poly.index] = fold_frame(J, spec, "torso")
        elif region == "sleeve":
            frames[poly.index] = fold_frame(J, spec, "sleeve", bone)
        elif bone.startswith("thigh"):
            frames[poly.index] = fold_frame(J, spec, "leg", bone)
        else:
            frames[poly.index] = fold_frame(J, spec, "pelvis")
    return frames


def set_uv2(o, frame):
    cyl_uv(o, {p.index: frame for p in o.data.polygons}, None, layer="UV2")


def classify_body(body, J, spec):
    """Material slot per face and UV frames: skin, top, sleeve, bottom, sock."""
    segs = segments(J)
    top, bottom = spec["top"], spec["bottom"]
    s = spec["height"] / 1.5
    hem_z = J["pelvis"].z + (0.045 if top["kind"] != "panjabi" else 0.0) * s
    shorts_top = J["waist"].z
    slots = {}
    frames = {}
    me = body.data
    for poly in me.polygons:
        c = poly.center
        bone, t, d = nearest_bone(c, segs)
        region = "skin"
        if bone in ("hips", "spine", "chest"):
            if c.z > hem_z:
                region = "top" if c.z < J["neck"].z - 0.01 * s else "skin"
            elif bottom["kind"] in ("shorts", "sport_shorts"):
                region = "bottom"
        elif bone.startswith("upper_arm"):
            if t < top["sleeve"]:
                region = "sleeve"
        elif bone.startswith("forearm") or bone.startswith("hand"):
            if top["sleeve"] > 1.0 and bone.startswith("forearm") and t < (top["sleeve"] - 1.0) * 0.98:
                region = "sleeve"
        elif bone.startswith("thigh"):
            if bottom["kind"] in ("shorts", "sport_shorts") and t < bottom["length"]:
                region = "bottom"
        elif bone.startswith("shin"):
            if spec["feet"] == "sneakers" and t > 0.62:
                region = "sock"
        slots[poly.index] = region
        a, b = segs[bone]
        if region == "skin":
            # Bare skin: the skin texture in metres round the nearest bone.
            axis, u, w = bone_frame(a, b)
            frames[poly.index] = (a, axis, u, w, 1.0 / 0.3, 1.0 / 0.3, 0.0, "metric")
        elif region == "top":
            if top["kind"] in ("jersey", "panjabi"):
                frames[poly.index] = (Vector((0, 0, 0)), Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((-1, 0, 0)),
                                      1.0, 1.0 / (J["shoulder_R"].z - hem_z), -J["shoulder_R"].z - 0.02 * s, "wrap")
            else:
                frames[poly.index] = (Vector((0, 0, 0)), Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((-1, 0, 0)),
                                      1.0 / top["tile"], 1.0 / top["tile"], 0.0, "metric")
        elif region == "sleeve":
            axis, u, w = bone_frame(a, b)
            if top["kind"] == "jersey":
                length = (b - a).length * top["sleeve"]
                frames[poly.index] = (a, axis, u, w, 1.0, 1.0 / length, 0.0, "wrap")
            else:
                tile = top["tile"]
                frames[poly.index] = (a, axis, u, w, 1.0 / tile, 1.0 / tile, 0.0, "metric")
        elif region == "bottom":
            if bottom["kind"] == "sport_shorts" and not bone.startswith("thigh"):
                continue  # plain black round the hips (the stripes belong down the legs)
            if bone.startswith("thigh") and bottom["kind"] == "sport_shorts":
                out = Vector((1, 0, 0)) if bone.endswith("_R") else Vector((-1, 0, 0))
                axis, u, w = bone_frame(a, b, out)
                length = (b - a).length * bottom["length"]
                frames[poly.index] = (a, axis, u, w, 1.0, 1.0 / length, -0.0, "wrap")
            else:
                tile = bottom.get("tile", 0.2)
                axis, u, w = bone_frame(a, b) if bone.startswith("thigh") else \
                    (Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((-1, 0, 0)))
                frames[poly.index] = (a if bone.startswith("thigh") else Vector(), axis, u, w,
                                      1.0 / tile, 1.0 / tile, 0.0, "metric")
    return slots, frames


def build_character(name, spec):
    clear_scene()
    bpy.context.scene.render.fps = FPS
    J, G = joints(spec)
    s = spec["height"] / 1.5
    top, bottom = spec["top"], spec["bottom"]
    skin_m = material(name + "_skin", tex="skin_" + name)
    # Ears: the skin a little warmer and redder (blood shows through them).
    ear_m = material(name + "_ear", tuple(0.97 * (a + (b - a) * 0.14) for a, b in zip(spec["skin"], (0.8, 0.42, 0.34))))
    face_m = material(name + "_face", tex=spec["face"])
    hair_m = material(name + "_hair", tex=spec["hair_tex"])
    if top["kind"] == "jersey":
        top_m = material(name + "_top", tex=top["tex"])
        sleeve_m = material(name + "_sleeve", tex=top["sleeve_tex"])
    elif top["kind"] == "panjabi":
        top_m = material(name + "_top", tex=top["tex"])
        sleeve_m = material(name + "_sleeve", tex=top["cloth_tex"])
    else:
        top_m = material(name + "_top", tex=top["tex"])
        sleeve_m = top_m
    bottom_m = material(name + "_bottom", tex=bottom["tex"])
    sock_m = material(name + "_sock", (0.92, 0.91, 0.88))

    body = build_body(J, G)
    layout = finger_layout(J, G)
    slots, frames = classify_body(body, J, spec)
    mats = {"skin": skin_m, "top": top_m, "sleeve": sleeve_m, "bottom": bottom_m, "sock": sock_m}
    order = ["skin", "top", "sleeve", "bottom", "sock"]
    for k in order:
        body.data.materials.append(mats[k])
    for poly in body.data.polygons:
        poly.material_index = order.index(slots[poly.index])
    cyl_uv(body, frames, None)
    cyl_uv(body, body_fold_frames(body, J, spec, slots), None, layer="UV2")
    smooth_weights(body, J)

    parts = []  # (object, weight function)
    head_obj = None
    for o in build_head(J, G, spec):
        set_material(o, face_m if o.name.startswith("head") else ear_m)
        if not o.name.startswith("head"):
            parts.append(o)
        else:
            head_obj = o
            uv = o.data.uv_layers.new(name="UVMap")
            c = J["head_c"]
            for poly in o.data.polygons:
                us = []
                for li in poly.loop_indices:
                    n = (o.data.vertices[o.data.loops[li].vertex_index].co - c).normalized()
                    us.append((0.5 + math.atan2(n.x, n.y) / math.tau, math.acos(max(-1, min(1, n.z))) / math.pi))
                if max(u for u, _ in us) - min(u for u, _ in us) > 0.5:
                    us = [(u + 1.0 if u < 0.5 else u, v) for u, v in us]
                for li, (u, v) in zip(poly.loop_indices, us):
                    uv.data[li].uv = (u, 1.0 - v)
        rigid_weights(o, "head")
    hair = build_hair(J, G, spec["hair"])
    set_material(hair, hair_m)
    rigid_weights(hair, "head")
    parts.append(hair)

    def metric_tube_uv(o, tile, centre=Vector()):
        fr = {p.index: (centre, Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((-1, 0, 0)),
                        1.0 / tile, 1.0 / tile, 0.0, "metric") for p in o.data.polygons}
        cyl_uv(o, fr, None)

    # Sleeve hems, shirt hem, shorts hems.
    if top["sleeve"] < 1.0:
        for sd in ("R", "L"):
            o = limb_ring(J, "shoulder_" + sd, "elbow_" + sd, top["sleeve"] - 0.03,
                          G["upper_arm"] * 1.2, 0.025 * s, "sleeve_hem")
            set_material(o, sleeve_m)
            fr = {}
            a, b = J["shoulder_" + sd], J["elbow_" + sd]
            axis, u, w = bone_frame(a, b)
            for p in o.data.polygons:
                if top["kind"] == "jersey":
                    fr[p.index] = (a, axis, u, w, 1.0, 1.0 / ((b - a).length * top["sleeve"]), 0.0, "wrap")
                else:
                    fr[p.index] = (a, axis, u, w, 1.0 / top["tile"], 1.0 / top["tile"], 0.0, "metric")
            cyl_uv(o, fr, None)
            set_uv2(o, fold_frame(J, spec, "sleeve", "upper_arm_" + sd))
            rigid_weights(o, "upper_arm_" + sd)
            parts.append(o)
    else:
        for sd in ("R", "L"):
            o = limb_ring(J, "elbow_" + sd, "wrist_" + sd, 0.9, G["wrist"] * 1.45, 0.035 * s, "cuff")
            set_material(o, sleeve_m)
            metric_tube_uv(o, top["tile"], J["elbow_" + sd])
            set_uv2(o, fold_frame(J, spec, "sleeve", "forearm_" + sd))
            rigid_weights(o, "forearm_" + sd)
            parts.append(o)
    hem_z = J["pelvis"].z + (0.045 if top["kind"] != "panjabi" else 0.0) * s
    if top["kind"] in ("shirt", "jersey"):
        px, py = G["pelvis"]
        o = tube("shirt_hem", [(Vector((0, 0, hem_z + 0.03 * s)), px * 1.02, py * 1.08),
                               (Vector((0, 0, hem_z - 0.005 * s)), px * 1.12, py * 1.2)], segments=24)
        set_material(o, top_m)
        if top["kind"] == "jersey":
            fr = {p.index: (Vector(), Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((-1, 0, 0)), 1.0,
                            1.0 / (J["shoulder_R"].z - hem_z), -J["shoulder_R"].z - 0.02 * s, "wrap")
                  for p in o.data.polygons}
            cyl_uv(o, fr, None)
        else:
            metric_tube_uv(o, top["tile"])
        set_uv2(o, fold_frame(J, spec, "torso"))
        smooth_weights(o, J, allowed=("hips", "spine"))
        parts.append(o)
    if bottom["kind"] in ("shorts", "sport_shorts"):
        for sd in ("R", "L"):
            o = limb_ring(J, "hip_" + sd, "knee_" + sd, bottom["length"] - 0.03,
                          G["thigh"] * (1.16 if bottom["kind"] == "shorts" else 1.12), 0.03 * s, "shorts_hem")
            set_material(o, bottom_m)
            a, b = J["hip_" + sd], J["knee_" + sd]
            if bottom["kind"] == "sport_shorts":
                out = Vector((1, 0, 0)) if sd == "R" else Vector((-1, 0, 0))
                axis, u, w = bone_frame(a, b, out)
                fr = {p.index: (a, axis, u, w, 1.0, 1.0 / ((b - a).length * bottom["length"]), 0.0, "wrap")
                      for p in o.data.polygons}
                cyl_uv(o, fr, None)
            else:
                metric_tube_uv(o, bottom["tile"], a)
            set_uv2(o, fold_frame(J, spec, "leg", "thigh_" + sd))
            rigid_weights(o, "thigh_" + sd)
            parts.append(o)
    if bottom["kind"] == "lungi":
        top_z = J["waist"].z - 0.01 * s
        bot_z = J["ankle_R"].z + 0.02 * s
        # Under a panjabi the lungi starts just inside the body, so its folds stay under the
        # panjabi's skirt all the way down to its hem.
        top_scale = 0.92 if top["kind"] == "panjabi" else 1.04
        o = build_skirt(J, G, spec, top_z, bot_z, (G["waist"][0] * top_scale, G["waist"][1] * top_scale),
                        (0.2 * s, 0.16 * s), 9, "lungi")
        set_material(o, bottom_m)
        metric_tube_uv(o, bottom["tile"])
        set_uv2(o, skirt_fold_frame(top_z, bot_z, BOTTOM_ATLAS["skirt"]))
        skirt_weights(o, J, top_z, bot_z, 0.55)
        parts.append(o)
    if top["kind"] == "panjabi":
        top_z = J["waist"].z + 0.02 * s
        bot_z = J["knee_R"].z - 0.01 * s
        # Its top starts inside the body, so it comes out from under the panjabi's top with no
        # open rim at the waist.
        o = build_skirt(J, G, spec, top_z, bot_z, (G["waist"][0] * 0.97, G["waist"][1] * 0.97),
                        (G["pelvis"][0] * 1.25, G["pelvis"][1] * 1.32), 6, "panjabi_skirt")
        set_material(o, sleeve_m)
        metric_tube_uv(o, top["tile"])
        set_uv2(o, skirt_fold_frame(top_z, bot_z, PANJABI_ATLAS["skirt"]))
        skirt_weights(o, J, top_z, bot_z, 0.4)
        parts.append(o)
    if spec.get("gamcha"):
        gm = material(name + "_gamcha", tex=spec["gamcha"])
        for o in build_gamcha(J, G, spec):
            set_material(o, gm)
            fr = {p.index: (Vector(), Vector((0, 0, -1)), Vector((0, 1, 0)), Vector((-1, 0, 0)),
                            1.0 / 0.12, 1.0 / 0.12, 0.0, "metric") for p in o.data.polygons}
            cyl_uv(o, fr, None)
            if o.name.startswith("gamcha_loop"):
                smooth_weights(o, J, allowed=("chest", "neck"), blend=0.08)
            else:
                rigid_weights(o, "chest")
            parts.append(o)
    if spec["feet"] in ("sneakers", "sandals"):
        if spec["feet"] == "sneakers":
            upper = material(name + "_shoe", tex="sneaker_top")
            sole = material(name + "_sole", (0.62, 0.6, 0.58))
        else:
            upper = material(name + "_shoe", (0.36, 0.22, 0.14))
            sole = material(name + "_sole", (0.28, 0.17, 0.11))
        for o, bone in build_shoes(J, G, spec, spec["feet"]):
            o.data.materials.append(upper)
            o.data.materials.append(sole)
            uv = o.data.uv_layers.new(name="UVMap")
            xs = [v.co.x for v in o.data.vertices]
            ys = [v.co.y for v in o.data.vertices]
            for p in o.data.polygons:
                p.material_index = 1 if p.center.z < 0.012 * s and spec["feet"] == "sneakers" else 0
                for li in p.loop_indices:
                    co = o.data.vertices[o.data.loops[li].vertex_index].co
                    uv.data[li].uv = ((co.x - min(xs)) / (max(xs) - min(xs) + 1e-6),
                                      1.0 - (co.y - min(ys)) / (max(ys) - min(ys) + 1e-6))
            rigid_weights(o, bone)
            parts.append(o)
    if spec.get("glasses"):
        gm = material(name + "_glasses", (0.12, 0.1, 0.1))
        for o in build_glasses(J, G, spec):
            set_material(o, gm)
            rigid_weights(o, "head")
            parts.append(o)
    # Hands: same skin colour, their own material (Godot gives them a finer outline).
    hand_m = material(name + "_hand", spec["skin"])
    nail_m = material(name + "_nail", tuple(a + (b - a) * 0.55 for a, b in zip(spec["skin"], (0.86, 0.68, 0.62))))
    for sd in ("R", "L"):
        o = build_hand(J, G, layout, sd)
        o.data.materials.clear()
        o.data.materials.append(hand_m)
        o.data.materials.append(nail_m)
        parts.append(o)

    # Join everything into the body (one skinned mesh, one surface per material).
    # Plain-colour parts get one UV for every corner: a new layer's default (each face
    # its own square) would split every vertex in the export and triple the hands.
    for o in parts:
        if not o.data.uv_layers:
            uv = o.data.uv_layers.new(name="UVMap")
            for loop_uv in uv.data:
                loop_uv.uv = (0.5, 0.5)
    for o in parts + [head_obj]:
        if "UV2" not in o.data.uv_layers:
            uv = o.data.uv_layers.new(name="UV2")
            for loop_uv in uv.data:
                loop_uv.uv = (0.5, 0.5)
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = body.data.name = name + "_mesh"
    # The head stays a mesh of its own: only it carries the expression shape keys, because
    # Godot's Compatibility renderer pays for blend shapes on every surface of a mesh.
    head_obj.name = head_obj.data.name = name + "_head"
    for k in head_obj.data.shape_keys.key_blocks:
        k.value = 0.0  # the export's default weights: a neutral face
    print("shape keys:", [k.name for k in head_obj.data.shape_keys.key_blocks],
          "vertices:", len(body.data.vertices) + len(head_obj.data.vertices))

    arm = build_armature(name, J, finger_bones(layout))
    for o in (body, head_obj):
        o.parent = arm
        mod = o.modifiers.new("Armature", "ARMATURE")
        mod.object = arm
    make_actions(arm, J)
    return arm, body, head_obj


# --- Animation -------------------------------------------------------------------

def bone_axes(arm):
    """Per bone: rest orientation (armature space) and the named rotation axes."""
    out = {}
    for b in arm.data.bones:
        d = (b.tail_local - b.head_local).normalized()
        flex = d.cross(Vector((0, 1, 0)))
        if flex.length < 1e-3:
            flex = Vector((1, 0, 0))
        flex.normalize()
        side = -1.0 if b.name.endswith("_L") else 1.0
        if b.name.startswith(("upper_arm", "forearm", "hand", "thigh", "shin", "foot")):
            abduct = Vector((0, -side, 0))
        else:
            abduct = Vector((0, 1, 0))  # side bend toward the character's right
        out[b.name] = dict(rest=b.matrix_local.to_quaternion(), F=flex, A=abduct, T=d)
    return out


def pose_quat(axes, rots):
    q = Quaternion()
    for ax, deg in rots:
        q = Quaternion(axes[ax], math.radians(deg)) @ q
    return q


def key_pose(arm, axes, pose, frame, last):
    for b in arm.pose.bones:
        if b.name.startswith(FINGER_PREFIXES):
            continue  # fingers are posed in Godot (HandPose), never keyed
        rots = pose.get(b.name, [])
        world = pose_quat(axes[b.name], rots)
        rest = axes[b.name]["rest"]
        q = rest.inverted() @ world @ rest
        prev = last.get(b.name)
        if prev is not None and prev.dot(q) < 0:
            q.negate()
        last[b.name] = q
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = q
        b.keyframe_insert("rotation_quaternion", frame=frame)
    hips = arm.pose.bones["hips"]
    loc = Vector(pose.get("_loc", (0, 0, 0)))
    hips.location = axes["hips"]["rest"].inverted() @ loc
    hips.keyframe_insert("location", frame=frame)


def P(**bones):
    """Pose from keyword args: bone=[(axis, deg), ...]; '_R'/'_L' suffixes, or
    'arm'/'forearm'/... without a suffix for both sides. loc=(x, y, z)."""
    pose = {}
    for k, v in bones.items():
        if k == "loc":
            pose["_loc"] = v
        elif k.endswith(("_R", "_L")) or k in ("hips", "spine", "chest", "neck", "head"):
            pose[k] = v
        else:
            pose[k + "_R"] = v
            pose[k + "_L"] = v
    return pose


def mirror(pose):
    out = {}
    for k, v in pose.items():
        if k.endswith("_R"):
            out[k[:-2] + "_L"] = v
        elif k.endswith("_L"):
            out[k[:-2] + "_R"] = v
        elif k in ("hips", "spine", "chest", "neck", "head"):
            out[k] = [(a, -d if a in ("T", "A") else d) for a, d in v]
        else:
            out[k] = v
    return out


ARMS_DOWN = [("F", 5), ("A", -37)]


def anims():
    idle0 = P(upper_arm=ARMS_DOWN, forearm=[("F", 12)], chest=[("F", -1)], loc=(0, 0, 0))
    idle1 = P(upper_arm=[("F", 7), ("A", -36)], forearm=[("F", 14)], chest=[("F", -3)], head=[("T", 3)],
              loc=(0, 0, -0.004))
    walk0 = P(thigh_R=[("F", 24)], shin_R=[("F", -4)], foot_R=[("F", 6)],
              thigh_L=[("F", -18)], shin_L=[("F", -14)], foot_L=[("F", -8)],
              upper_arm_R=[("F", -16), ("A", -37)], upper_arm_L=[("F", 22), ("A", -37)],
              forearm_R=[("F", 14)], forearm_L=[("F", 26)], hips=[("T", 5)], chest=[("T", -8)],
              loc=(0, 0, -0.018))
    walk1 = P(thigh_R=[("F", 2)], shin_R=[("F", -6)], thigh_L=[("F", 12)], shin_L=[("F", -55)], foot_L=[("F", 10)],
              upper_arm=[("F", 3), ("A", -37)], forearm=[("F", 18)], loc=(0, 0, 0.008))
    run0 = P(thigh_R=[("F", 48)], shin_R=[("F", -22)], foot_R=[("F", 8)],
             thigh_L=[("F", -26)], shin_L=[("F", -70)], foot_L=[("F", -20)],
             upper_arm_R=[("F", -42), ("A", -30)], upper_arm_L=[("F", 50), ("A", -30)],
             forearm=[("F", 85)], spine=[("F", 12)], hips=[("T", 8)], chest=[("T", -12)], loc=(0, 0, -0.025))
    run1 = P(thigh_R=[("F", 22)], shin_R=[("F", -35)], thigh_L=[("F", 8)], shin_L=[("F", -105)],
             upper_arm=[("F", 4), ("A", -30)], forearm=[("F", 85)], spine=[("F", 12)], loc=(0, 0, 0.035))
    pull0 = P(upper_arm=[("F", 118), ("A", -28)], forearm=[("F", 35)], spine=[("F", -3)],
              thigh=[("F", 4)], shin=[("F", -6)], loc=(0, 0, 0))
    pull1 = P(upper_arm=[("F", 68), ("A", -32)], forearm=[("F", 88)], spine=[("F", -10)], head=[("F", 6)],
              thigh=[("F", 14)], shin=[("F", -24)], loc=(0, 0, -0.018))
    hold0 = P(upper_arm_R=[("F", 72), ("A", -22)], forearm_R=[("F", 38)],
              upper_arm_L=[("F", 28), ("A", -30)], forearm_L=[("F", 82)], hand_L=[("F", -10)],
              spine=[("F", -3)], thigh_R=[("F", 7)], thigh_L=[("F", -7)], shin_L=[("F", -4)], loc=(0, 0, 0))
    hold1 = P(upper_arm_R=[("F", 74), ("A", -22)], forearm_R=[("F", 40)],
              upper_arm_L=[("F", 30), ("A", -30)], forearm_L=[("F", 84)], hand_L=[("F", -10)],
              spine=[("F", -4)], chest=[("F", -2)], thigh_R=[("F", 7)], thigh_L=[("F", -7)], shin_L=[("F", -4)],
              loc=(0, 0, -0.004))
    kite0 = P(upper_arm=[("F", 72), ("A", -24)], forearm=[("F", 30)], spine=[("F", 6)], loc=(0, 0, 0))
    kite1 = P(upper_arm=[("F", 75), ("A", -24)], forearm=[("F", 32)], spine=[("F", 5)], chest=[("F", -2)],
              loc=(0, 0, -0.004))
    high0 = P(upper_arm=[("F", 150), ("A", -14)], forearm=[("F", 14)], spine=[("F", -4)], head=[("F", -10)],
              loc=(0, 0, 0))
    high1 = P(upper_arm=[("F", 152), ("A", -14)], forearm=[("F", 16)], spine=[("F", -5)], head=[("F", -12)],
              loc=(0, 0, -0.004))
    launch1 = P(upper_arm=[("F", 112), ("A", -22)], forearm=[("F", 20)], spine=[("F", -6)], loc=(0, 0, 0.01))
    launch2 = P(upper_arm=[("F", 145), ("A", -18)], forearm=[("F", 4)], spine=[("F", -9)], head=[("F", -12)],
                loc=(0, 0, 0.02))
    launch3 = P(upper_arm=[("F", 60), ("A", -28)], forearm=[("F", 30)], spine=[("F", -2)], loc=(0, 0, 0))
    cheer0 = P(upper_arm=[("F", 165), ("A", 12)], forearm=[("F", 12)], thigh=[("F", 22)], shin=[("F", -42)],
               foot=[("F", 14)], spine=[("F", 6)], loc=(0, 0, -0.06))
    cheer1 = P(upper_arm=[("F", 175), ("A", 20)], forearm=[("F", 6)], thigh=[("F", 4)], shin=[("F", -10)],
               foot=[("F", -12)], spine=[("F", -6)], head=[("F", -10)], loc=(0, 0, 0.1))
    cheer2 = P(upper_arm=[("F", 172), ("A", 16)], forearm=[("F", 8)], thigh=[("F", 8)], shin=[("F", -16)],
               spine=[("F", -4)], loc=(0, 0, 0.06))
    sad0 = P(upper_arm=[("F", 4), ("A", -40)], forearm=[("F", 8)], spine=[("F", 8)], chest=[("F", 10)],
             neck=[("F", 8)], head=[("F", 26)], loc=(0, 0, -0.01))
    sad1 = P(upper_arm=[("F", 6), ("A", -40)], forearm=[("F", 10)], spine=[("F", 9), ("A", 2)], chest=[("F", 11)],
             neck=[("F", 8)], head=[("F", 30), ("T", 6)], loc=(0, 0, -0.014))
    # Teasing: points up at the kite with the right hand, the left on the belly, laughing.
    tease0 = P(upper_arm_R=[("F", 92), ("A", -66)], forearm_R=[("F", 8)],
               upper_arm_L=[("F", 22), ("A", -32)], forearm_L=[("F", 96)], hand_L=[("F", -8)],
               spine=[("F", -9)], head=[("F", -16)], thigh_R=[("F", 5)], loc=(0, 0, 0))
    tease1 = P(upper_arm_R=[("F", 98), ("A", -64)], forearm_R=[("F", 12)],
               upper_arm_L=[("F", 24), ("A", -32)], forearm_L=[("F", 100)], hand_L=[("F", -8)],
               spine=[("F", 5)], chest=[("F", 7)], head=[("F", 6)], thigh_R=[("F", 5)], shin=[("F", -8)],
               loc=(0, 0, -0.025))
    return {
        # name: (keys [(frame, pose)], loop)
        "idle": ([(0, idle0), (30, idle1), (60, idle0)], True),
        "walk": ([(0, walk0), (8, walk1), (15, mirror(walk0)), (23, mirror(walk1)), (30, walk0)], True),
        "run": ([(0, run0), (5, run1), (10, mirror(run0)), (15, mirror(run1)), (20, run0)], True),
        "pull": ([(0, pull0), (12, pull1), (24, pull0)], True),
        "hold_line": ([(0, hold0), (40, hold1), (80, hold0)], True),
        "hold_kite": ([(0, kite0), (40, kite1), (80, kite0)], True),
        "hold_high": ([(0, high0), (40, high1), (80, high0)], True),
        "launch": ([(0, kite0), (6, launch1), (12, launch2), (24, launch3)], False),
        "cheer": ([(0, cheer0), (8, cheer1), (15, cheer0), (22, cheer2), (30, cheer0)], True),
        "sad": ([(0, sad0), (45, sad1), (90, sad0)], True),
        "tease": ([(0, tease0), (7, tease1), (14, tease0), (21, tease1), (28, tease0)], True),
    }


def make_actions(arm, J):
    axes = bone_axes(arm)
    arm.animation_data_create()
    for name, (keys, loop) in anims().items():
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        arm.animation_data.action = act
        last = {}
        for frame, pose in keys:
            key_pose(arm, axes, pose, frame, last)
        act.use_frame_range = True
        act.frame_start = keys[0][0]
        act.frame_end = keys[-1][0] - (1 if loop else 0)
        act.use_cyclic = loop
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, keys[0][0], act)
        track.mute = True
    arm.animation_data.action = None
    for b in arm.pose.bones:
        b.rotation_quaternion = Quaternion()
        b.location = Vector()


# --- Export and preview ------------------------------------------------------------

def export(name, arm, body, head):
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    body.select_set(True)
    head.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = os.path.join(OUT, name + ".gltf")
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLTF_SEPARATE", export_texture_dir="textures",
        use_selection=True, export_yup=True, export_apply=False, export_skins=True,
        export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
        export_frame_range=False, export_anim_single_armature=True, export_materials="EXPORT",
        export_image_format="AUTO", export_cameras=False, export_lights=False)
    print("exported", path)


def preview(name, arm, body, out_dir):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x = 900
    scene.render.resolution_y = 700
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("w") if not scene.world else scene.world
    scene.world = world
    cam_data = bpy.data.cameras.new("cam")
    cam = new_object("cam", cam_data)
    scene.camera = cam
    cam_data.lens = 60
    h = max(v.co.z for v in body.data.vertices)
    os.makedirs(out_dir, exist_ok=True)
    poses = [("rest", None, 0), ("idle", "idle", 0), ("walk", "walk", 0), ("hold_line", "hold_line", 0),
             ("pull", "pull", 12), ("cheer", "cheer", 8), ("sad", "sad", 45), ("hold_high", "hold_high", 0), ("tease", "tease", 7)]
    for label, act, frame in poses:
        arm.animation_data.action = bpy.data.actions[act] if act else None
        if not act:
            for b in arm.pose.bones:
                b.rotation_quaternion = Quaternion()
        scene.frame_set(frame)
        for view, loc in (("front", (0.9, 3.4, h * 0.55)), ("side", (3.4, 0.6, h * 0.55))):
            cam.location = Vector(loc)
            d = Vector((0, 0, h * 0.5)) - cam.location
            cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
            scene.render.filepath = os.path.join(out_dir, "%s_%s_%s.png" % (name, label, view))
            bpy.ops.render.render(write_still=True)
    preview_hands(name, arm, cam, out_dir)


# Test curls for the hand preview (degrees about each finger bone's local X).
TEST_GRIP = {"thumb": (18.0, 22.0, 18.0), "index": (55.0, 62.0, 30.0), "middle": (58.0, 66.0, 32.0),
             "ring": (60.0, 68.0, 34.0), "pinky": (62.0, 70.0, 36.0)}


def preview_hands(name, arm, cam, out_dir):
    """Close-ups of the right hand in the rest pose, relaxed and with a test grip
    (checks that a positive turn about local X curls a finger in)."""
    scene = bpy.context.scene
    arm.animation_data.action = None
    for b in arm.pose.bones:
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = Quaternion()
    scene.frame_set(0)
    hand = arm.matrix_world @ arm.pose.bones["hand_R"].head
    tip = arm.matrix_world @ arm.pose.bones["middle_03_R"].tail
    ctr = hand.lerp(tip, 0.5)
    cam.data.lens = 85
    for label, curls in (("relaxed", None), ("grip", TEST_GRIP)):
        for b in arm.pose.bones:
            if b.name.startswith(FINGER_PREFIXES) and b.name.endswith("_R"):
                f, k = b.name.split("_")[0], int(b.name.split("_")[1]) - 1
                ang = curls[f][k] if curls else 0.0
                b.rotation_quaternion = Quaternion(Vector((1, 0, 0)), math.radians(ang))
        bpy.context.view_layer.update()
        for view, off in (("palm", Vector((-0.22, 0.12, -0.28))), ("back", Vector((0.25, 0.1, 0.22))),
                          ("side", Vector((0.05, 0.42, 0.0)))):
            cam.location = ctr + off
            d = ctr - cam.location
            cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
            scene.render.filepath = os.path.join(out_dir, "%s_hand_%s_%s.png" % (name, label, view))
            bpy.ops.render.render(write_still=True)
    for b in arm.pose.bones:
        b.rotation_quaternion = Quaternion()


def preview_face(name, arm, head, out_dir, shading="TEXTURE"):
    """Close-ups of the head (front, three-quarter and side) in the rest pose, neutral and
    with each expression key at full strength (shading: TEXTURE or SINGLE for the bare
    sculpt). Doesn't export anything."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = shading
    scene.display.shading.show_cavity = False
    scene.render.resolution_x = 640
    scene.render.resolution_y = 720
    scene.render.film_transparent = False
    cam_data = bpy.data.cameras.new("face_cam")
    cam = new_object("face_cam", cam_data)
    scene.camera = cam
    cam_data.lens = 85
    arm.animation_data.action = None
    for b in arm.pose.bones:
        b.rotation_quaternion = Quaternion()
    scene.frame_set(0)
    J, _G = joints(SPECS[name])
    aim = J["head_c"] + Vector((0, 0, -0.01 * SPECS[name]["height"] / 1.5))
    keys = head.data.shape_keys.key_blocks
    os.makedirs(out_dir, exist_ok=True)
    for expr in ("neutral", "happy", "focused", "sad"):
        for k in keys[1:]:
            k.value = 1.0 if k.name == expr else 0.0
        views = (("front", 0.0), ("quarter", 35.0), ("side", 90.0)) if expr == "neutral" else (("front", 0.0),)
        for view, az in views:
            a = math.radians(az)
            cam.location = aim + Vector((math.sin(a), math.cos(a), 0.03)) * 0.75
            d = aim - cam.location
            cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
            scene.render.filepath = os.path.join(out_dir, "%s_face_%s_%s.png" % (name, expr, view))
            bpy.ops.render.render(write_still=True)
    for k in keys[1:]:
        k.value = 0.0


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    preview_dir = None
    face_dir = None
    if "--preview" in argv:
        i = argv.index("--preview")
        preview_dir = argv[i + 1]
        argv = argv[:i] + argv[i + 2:]
    face_shading = "TEXTURE"
    if "--sculpt" in argv:
        argv.remove("--sculpt")
        face_shading = "SINGLE"
    if "--face-preview" in argv:
        i = argv.index("--face-preview")
        face_dir = argv[i + 1]
        argv = argv[:i] + argv[i + 2:]
    names = argv or list(SPECS)
    os.makedirs(OUT, exist_ok=True)
    for name in names:
        arm, body, head = build_character(name, SPECS[name])
        if face_dir:
            preview_face(name, arm, head, face_dir, face_shading)
            continue
        export(name, arm, body, head)
        if preview_dir:
            preview(name, arm, body, preview_dir)


main()
