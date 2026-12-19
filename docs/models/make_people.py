"""Generate the stylised low-poly people: the protagonist (mirror avatar) and pedestrians.

    pip install numpy trimesh pygltflib
    python3 -B docs/models/make_people.py

Writes assets/models/people/<name>.glb:
  student.glb        the protagonist (university student) in indoor clothes: grey hoodie,
                     navy track trousers, white socks and indoor slippers
  student_coat.glb   the same student wearing the long charcoal coat from the clothes rack
                     (coat colour = COAT in make_clothes_rack.py)
  ped_office_man.glb, ped_office_woman.glb, ped_grandma.glb, ped_highschool.glb,
  ped_parka.glb      pedestrians for the town (night): suit + briefcase, blazer + shoulder
                     bag, beige coat + shopping bag, school uniform + backpack, parka +
                     closed umbrella

Every model is ONE skinned mesh (one draw call) with flat vertex colours (COLOR_0, one
white material) and a small skeleton that GDScript poses (scripts/props/human_rig.gd):

  Hips (0, 0.92) -> Spine (0, 1.00) -> Head (0, 1.45)
                              Spine -> UpperArmL (+0.19, 1.38) -> ForearmL (+0.205, 1.11)
                              Spine -> UpperArmR (-0.19, 1.38) -> ForearmR (-0.205, 1.11)
  Hips -> ThighL (+0.095, 0.88) -> ShinL (+0.095, 0.47)
  Hips -> ThighR (-0.095, 0.88) -> ShinR (-0.095, 0.47)

Every bone rest is a pure translation (no rotation), so a pose rotation about X swings a
limb (positive = the limb's lower end goes back, -Z). Units are metres, the feet stand on
y = 0 and the person faces +Z (the town convention); L = the person's left = +X.
Each vertex follows exactly one bone (rigid parts, no blending).
"""

import math
import os

import numpy as np
import pygltflib
import trimesh

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "models", "people")

# name, parent, joint position in model space
BONES = [
    ("Hips", None, (0.0, 0.92, 0.0)),
    ("Spine", "Hips", (0.0, 1.00, 0.0)),
    ("Head", "Spine", (0.0, 1.45, 0.0)),
    ("UpperArmL", "Spine", (0.19, 1.38, 0.0)),
    ("ForearmL", "UpperArmL", (0.205, 1.11, 0.0)),
    ("UpperArmR", "Spine", (-0.19, 1.38, 0.0)),
    ("ForearmR", "UpperArmR", (-0.205, 1.11, 0.0)),
    ("ThighL", "Hips", (0.095, 0.88, 0.0)),
    ("ShinL", "ThighL", (0.095, 0.47, 0.0)),
    ("ThighR", "Hips", (-0.095, 0.88, 0.0)),
    ("ShinR", "ThighR", (-0.095, 0.47, 0.0)),
]
BONE_INDEX = {b[0]: i for i, b in enumerate(BONES)}
JOINT = {b[0]: np.array(b[2], float) for b in BONES}
WRIST_Y = 0.85
ANKLE_Y = 0.08


def srgb(r, g, b):
    """sRGB 0..1 -> RGBA for COLOR_0. Stored unconverted: the colours are checked in the
    Godot renders (gl_compatibility), where linearised vertex colours came out far too dark."""
    return [float(r), float(g), float(b), 1.0]


def hexc(h):
    h = h.lstrip("#")
    return srgb(*(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)))


# ------------------------------------------------------------------ shapes --

def ellipsoid(center, radii, lon=8, lat=5):
    """Low-poly UV ellipsoid: `lon` segments around, `lat` bands from pole to pole."""
    verts = [(0.0, 1.0, 0.0)]
    for i in range(1, lat):
        t = math.pi * i / lat
        for j in range(lon):
            a = 2 * math.pi * j / lon
            verts.append((math.sin(t) * math.sin(a), math.cos(t), math.sin(t) * math.cos(a)))
    verts.append((0.0, -1.0, 0.0))
    faces = []
    for j in range(lon):
        faces.append([0, 1 + j, 1 + (j + 1) % lon])
    for i in range(lat - 2):
        for j in range(lon):
            a = 1 + i * lon + j
            b = 1 + i * lon + (j + 1) % lon
            faces += [[a, a + lon, b], [b, a + lon, b + lon]]
    last = len(verts) - 1
    base = 1 + (lat - 2) * lon
    for j in range(lon):
        faces.append([last, base + (j + 1) % lon, base + j])
    m = trimesh.Trimesh(np.array(verts) * np.asarray(radii, float) + np.asarray(center, float),
                        np.array(faces), process=True)
    m.fix_normals()
    return m


def loft(sections, sides=10, cap_top=True, cap_bottom=True):
    """Closed tube through horizontal elliptical sections (y, rx, rz, cx, cz), bottom to top."""
    ang = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    verts, faces = [], []
    for y, rx, rz, cx, cz in sections:
        for a in ang:
            verts.append((cx + rx * math.sin(a), y, cz + rz * math.cos(a)))
    n = len(sections)
    for i in range(n - 1):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            faces += [[a, b, a + sides], [b, b + sides, a + sides]]
    if cap_bottom:
        c = len(verts)
        y, _, _, cx, cz = sections[0]
        verts.append((cx, y, cz))
        faces += [[c, (j + 1) % sides, j] for j in range(sides)]
    if cap_top:
        c = len(verts)
        y, _, _, cx, cz = sections[-1]
        verts.append((cx, y, cz))
        base = (n - 1) * sides
        faces += [[c, base + j, base + (j + 1) % sides] for j in range(sides)]
    m = trimesh.Trimesh(np.array(verts), np.array(faces), process=True)
    m.fix_normals()
    return m


def limb(p0, p1, r0, r1, sides=8, squash=1.0):
    """Tapered closed tube from p0 (radius r0) to p1 (radius r1)."""
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    length = float(np.linalg.norm(p1 - p0))
    m = loft([(0.0, r0, r0 * squash, 0, 0), (length, r1, r1 * squash, 0, 0)], sides)
    d = (p1 - p0) / length
    up = np.array([0.0, 1.0, 0.0])
    axis = np.cross(up, d)
    if np.linalg.norm(axis) > 1e-6:
        ang = math.acos(np.clip(np.dot(up, d), -1, 1))
        m.apply_transform(trimesh.transformations.rotation_matrix(ang, axis))
    elif d[1] < 0:
        m.apply_transform(trimesh.transformations.rotation_matrix(math.pi, [1, 0, 0]))
    m.apply_translation(p0)
    return m


def box(size, center, flat=True):
    m = trimesh.creation.box(extents=size)
    m.apply_translation(center)
    return m


# ------------------------------------------------------------------ outfit --

class Body:
    def __init__(self):
        self.parts = []   # (mesh, colour, bone, flat)

    def add(self, mesh, colour, bone, flat=False):
        self.parts.append((mesh, colour, bone, flat))


def arm(body, side, sleeve, skin, sleeve_to_wrist=True, cuff=None, thick=1.0):
    """side = +1 (left, +X) or -1. Upper arm on UpperArm*, forearm + hand on Forearm*."""
    s = "L" if side > 0 else "R"
    sh, el = JOINT["UpperArm" + s], JOINT["Forearm" + s]
    wr = np.array([side * 0.215, WRIST_Y, 0.01])
    body.add(ellipsoid(sh + [side * -0.02, 0.0, 0], (0.056 * thick, 0.056 * thick, 0.058 * thick), 8, 5),
             sleeve, "UpperArm" + s)
    body.add(limb(sh, el, 0.055 * thick, 0.047 * thick), sleeve, "UpperArm" + s)
    body.add(ellipsoid(el, (0.047 * thick, 0.045, 0.047 * thick), 8, 4), sleeve, "Forearm" + s)
    if sleeve_to_wrist:
        body.add(limb(el, wr + [0, 0.005, 0], 0.046 * thick, 0.044 * thick), sleeve, "Forearm" + s)
        if cuff is not None:
            body.add(limb(wr + [0, 0.05, 0], wr + [0, 0.015, 0], 0.047 * thick, 0.047 * thick), cuff, "Forearm" + s)
    else:  # short sleeve: skin forearm
        mid = el + (wr - el) * 0.25
        body.add(limb(el, mid, 0.05, 0.046), sleeve, "Forearm" + s)
        body.add(limb(mid, wr, 0.038, 0.032), skin, "Forearm" + s)
    # wrist reaching up into the sleeve, then the hand (a flattened ellipsoid) right under it
    body.add(limb(wr + [0, 0.04, 0], wr + [0, -0.03, 0.003], 0.03, 0.031, 8), skin, "Forearm" + s)
    body.add(ellipsoid(wr + [0.0, -0.06, 0.006], (0.03, 0.065, 0.045), 8, 5), skin, "Forearm" + s)
    # thumb, so the hand reads as a hand
    body.add(ellipsoid(wr + [side * -0.012, -0.05, 0.04], (0.014, 0.035, 0.014), 6, 4), skin, "Forearm" + s)


def leg(body, side, trouser, shoe, sock=None, skirt_skin=None, slipper=False, shoe_h=0.08):
    s = "L" if side > 0 else "R"
    hip, knee = JOINT["Thigh" + s], JOINT["Shin" + s]
    ankle = np.array([side * 0.095, ANKLE_Y, 0.0])
    upper = skirt_skin if skirt_skin is not None else trouser
    body.add(limb(hip + [0, 0.04, 0], knee, 0.078, 0.058), upper, "Thigh" + s)
    body.add(ellipsoid(knee, (0.058, 0.05, 0.06), 8, 4), upper, "Shin" + s)
    lower = skirt_skin if skirt_skin is not None else trouser
    if sock is not None and skirt_skin is not None:
        # knee socks
        body.add(limb(knee - [0, 0.02, 0], knee - [0, 0.1, 0], 0.056, 0.054), skirt_skin, "Shin" + s)
        body.add(limb(knee - [0, 0.1, 0], ankle + [0, 0.02, 0], 0.054, 0.042), sock, "Shin" + s)
    elif sock is not None:
        body.add(limb(knee, ankle + [0, 0.1, 0], 0.056, 0.048), lower, "Shin" + s)
        body.add(limb(ankle + [0, 0.1, 0], ankle, 0.045, 0.042), sock, "Shin" + s)
    else:
        body.add(limb(knee, ankle + [0, 0.01, 0], 0.056, 0.05), lower, "Shin" + s)
    if slipper:
        body.add(box((0.1, 0.03, 0.25), (side * 0.095, 0.015, 0.045)), shoe, "Shin" + s, True)
        body.add(box((0.105, 0.035, 0.09), (side * 0.095, 0.045, 0.11)), shoe, "Shin" + s, True)
        body.add(ellipsoid((side * 0.095, 0.05, 0.02), (0.045, 0.035, 0.08), 8, 4), sock, "Shin" + s)
    else:
        body.add(box((0.1, shoe_h, 0.25), (side * 0.095, shoe_h / 2, 0.045)), shoe, "Shin" + s, True)
        body.add(box((0.095, 0.03, 0.12), (side * 0.095, shoe_h + 0.012, 0.0)), shoe, "Shin" + s, True)


def head(body, skin, hair, style="short", eye=hexc("#231d1a")):
    c = np.array([0.0, 1.585, 0.0])
    body.add(limb((0, 1.40, 0), (0, 1.52, 0), 0.045, 0.043), skin, "Head")
    body.add(ellipsoid(c, (0.092, 0.115, 0.102), 10, 7), skin, "Head")
    # eyes and brows
    for x in (-0.035, 0.035):
        body.add(box((0.022, 0.012, 0.01), (x, 1.598, 0.097)), eye, "Head", True)
        body.add(box((0.03, 0.007, 0.01), (x, 1.625, 0.094)), hair, "Head", True)
    body.add(box((0.018, 0.03, 0.02), (0, 1.57, 0.104)), skin, "Head", True)       # nose
    body.add(box((0.035, 0.007, 0.01), (0, 1.535, 0.096)), hexc("#9c5a52"), "Head", True)  # mouth
    for x in (-0.093, 0.093):
        body.add(ellipsoid((x, 1.585, 0.0), (0.015, 0.03, 0.022), 6, 4), skin, "Head")  # ears
    # jaw and chin, cheeks: a less round face
    body.add(ellipsoid((0, 1.515, 0.035), (0.066, 0.05, 0.062), 10, 6), skin, "Head")
    body.add(ellipsoid((0, 1.497, 0.068), (0.03, 0.022, 0.03), 8, 4), skin, "Head")
    for x in (-0.048, 0.048):
        body.add(ellipsoid((x, 1.555, 0.06), (0.026, 0.024, 0.026), 8, 4), skin, "Head")
    if style in ("short", "long", "bun", "grey_short", "bob"):
        body.add(ellipsoid((0, 1.62, -0.014), (0.1, 0.1, 0.108), 10, 6), hair, "Head")
        # fringe
        body.add(ellipsoid((0, 1.655, 0.05), (0.088, 0.04, 0.06), 10, 5), hair, "Head")
    if style == "long":
        body.add(box((0.17, 0.26, 0.06), (0, 1.5, -0.07)), hair, "Head")
    if style == "bob":
        body.add(ellipsoid((0, 1.555, -0.035), (0.104, 0.085, 0.09), 10, 6), hair, "Head")
    if style == "bun":
        body.add(ellipsoid((0, 1.68, -0.085), (0.045, 0.045, 0.045), 8, 5), hair, "Head")


def torso(body, top, bottom, length_top=1.43, hip_w=0.165, chest_w=0.18, depth=0.105, hood=None, collar=None):
    # Pelvis / trousers top on Hips
    body.add(loft([(0.80, hip_w * 0.95, 0.1, 0, 0), (0.92, hip_w, 0.105, 0, 0), (1.0, hip_w * 0.97, 0.1, 0, 0)], 10),
             bottom, "Hips")
    # Chest on Spine
    body.add(loft([(0.96, hip_w * 1.0, depth * 0.98, 0, 0), (1.12, chest_w * 0.92, depth * 0.95, 0, 0.0),
                   (1.30, chest_w, depth * 1.05, 0, 0.01), (1.40, chest_w * 0.93, depth, 0, 0),
                   (length_top, 0.07, 0.06, 0, 0)], 10), top, "Spine")
    if hood is not None:
        body.add(ellipsoid((0, 1.41, -0.085), (0.1, 0.06, 0.05), 8, 5), hood, "Spine")
    if collar is not None:
        body.add(loft([(1.39, 0.07, 0.065, 0, 0.005), (1.47, 0.064, 0.06, 0, 0.0)], 10, False, False), collar, "Spine")


def coat_skirt(body, colour, bottom_y=0.55, flare=0.2, front_open=None):
    """The coat below the waist: on Hips, wide enough for walking legs."""
    body.add(loft([(bottom_y, flare, 0.16, 0, 0.01), (0.80, 0.18, 0.13, 0, 0.0),
                   (0.98, 0.17, 0.113, 0, 0.0)], 12), colour, "Hips")
    if front_open is not None:  # a darker line where the coat closes
        body.add(box((0.012, 0.98 - bottom_y - 0.02, 0.01), (0.0, (0.98 + bottom_y) / 2, 0.168)), front_open, "Hips", True)


# ------------------------------------------------------------- characters --

SKIN = hexc("#e9c3a2")
SKIN2 = hexc("#d9ad8a")
HAIR_BLACK = hexc("#1d1a19")
HAIR_BROWN = hexc("#4a3426")
HAIR_GREY = hexc("#a9a6a2")
# The charcoal coat on the clothes rack (make_clothes_rack.py COAT: sRGB 0.27, 0.28, 0.30,
# under a weave texture). Lighter here: the avatar is lit only by the washroom ceiling
# light, and under the filmic tonemap a 0.27 charcoal came out flat black in the mirror.
COAT = srgb(0.46, 0.46, 0.47)
COAT_DARK = srgb(0.27, 0.27, 0.28)


def student(coat=False):
    b = Body()
    hoodie, trousers = hexc("#8e9298"), hexc("#4a546e")
    socks, slipper = hexc("#e8e6e1"), hexc("#5b6b7d")
    head(b, SKIN, HAIR_BLACK, "short")
    if coat:
        torso(b, COAT, COAT, chest_w=0.19, depth=0.115, collar=COAT_DARK)
        # the hoodie's hood shows above the coat collar
        b.add(ellipsoid((0, 1.43, -0.09), (0.095, 0.05, 0.045), 8, 5), hoodie, "Spine")
        b.add(box((0.012, 0.42, 0.01), (0.0, 1.17, 0.118)), COAT_DARK, "Spine", True)
        for y in (1.27, 1.12, 0.98):
            b.add(box((0.022, 0.022, 0.012), (0.03, y, 0.12)), COAT_DARK, "Spine", True)
        coat_skirt(b, COAT, 0.5, front_open=COAT_DARK)
        # lapels (darker, folded open over the chest), pockets and a hem band
        for side in (1, -1):
            lapel = box((0.06, 0.2, 0.012), (0, 0, 0))
            lapel.apply_transform(trimesh.transformations.rotation_matrix(-side * 0.42, [0, 0, 1]))
            lapel.apply_translation((side * 0.06, 1.3, 0.114))
            b.add(lapel, COAT_DARK, "Spine", True)
            b.add(box((0.11, 0.015, 0.012), (side * 0.1, 0.86, 0.162)), COAT_DARK, "Hips", True)
            b.add(box((0.004, 0.11, 0.008), (side * 0.155, 0.81, 0.16)), COAT_DARK, "Hips", True)
        b.add(loft([(0.5, 0.203, 0.163, 0, 0.01), (0.54, 0.2, 0.16, 0, 0.01)], 12, False, False), COAT_DARK, "Hips")
        for side in (1, -1):
            arm(b, side, COAT, SKIN, cuff=COAT_DARK, thick=1.12)
    else:
        torso(b, hoodie, trousers, hood=hexc("#7f848a"))
        b.add(box((0.012, 0.16, 0.012), (0.03, 1.30, 0.108)), hexc("#d8d8d8"), "Spine", True)    # drawstrings
        b.add(box((0.012, 0.16, 0.012), (-0.03, 1.30, 0.108)), hexc("#d8d8d8"), "Spine", True)
        b.add(box((0.2, 0.09, 0.02), (0.0, 1.07, 0.1)), hexc("#7f848a"), "Spine", True)          # front pocket
        for side in (1, -1):
            arm(b, side, hoodie, SKIN, cuff=hexc("#7f848a"))
    for side in (1, -1):
        leg(b, side, trousers, slipper, sock=socks, slipper=True)
    return b


def office_man():
    b = Body()
    suit, shirt, tie, shoes = hexc("#272c38"), hexc("#e6e8ec"), hexc("#7a2730"), hexc("#191716")
    head(b, SKIN2, HAIR_BLACK, "short")
    torso(b, suit, suit, chest_w=0.19, collar=shirt)
    b.add(box((0.06, 0.2, 0.012), (0, 1.33, 0.107)), shirt, "Spine", True)
    b.add(box((0.03, 0.2, 0.014), (0, 1.31, 0.112)), tie, "Spine", True)
    for side in (1, -1):
        arm(b, side, suit, SKIN2, cuff=shirt)
        leg(b, side, suit, shoes)
    # briefcase in the right hand
    b.add(box((0.08, 0.3, 0.4), (-0.24, 0.62, 0.02)), hexc("#2a1d16"), "ForearmR", True)
    b.add(box((0.02, 0.05, 0.1), (-0.225, 0.79, 0.02)), hexc("#2a1d16"), "ForearmR", True)
    return b


def office_woman():
    b = Body()
    blazer, blouse, skirt, legs, shoes = hexc("#5b5f66"), hexc("#f1eee8"), hexc("#30323a"), hexc("#c9a98f"), hexc("#1d1b1b")
    head(b, SKIN, HAIR_BROWN, "long")
    torso(b, blazer, skirt, chest_w=0.165, hip_w=0.16, collar=blouse)
    b.add(box((0.05, 0.16, 0.012), (0, 1.33, 0.104)), blouse, "Spine", True)
    coat_skirt(b, skirt, 0.52, flare=0.19)
    for side in (1, -1):
        arm(b, side, blazer, SKIN, thick=0.95)
        leg(b, side, legs, shoes, shoe_h=0.07)
    # shoulder bag strap and bag on the left side
    b.add(box((0.06, 0.24, 0.3), (0.23, 0.98, -0.02)), hexc("#8c5a3c"), "Spine", True)
    b.add(box((0.02, 0.45, 0.03), (0.17, 1.22, 0.0)), hexc("#6b4430"), "Spine", True)
    return b


def grandma():
    b = Body()
    coat, scarf, slacks, shoes = hexc("#a88f72"), hexc("#7b3b48"), hexc("#4a4744"), hexc("#3a302a")
    head(b, SKIN, HAIR_GREY, "bun")
    torso(b, coat, slacks, chest_w=0.185, hip_w=0.175, depth=0.12, collar=scarf)
    coat_skirt(b, coat, 0.6, flare=0.2, front_open=hexc("#8a7359"))
    for side in (1, -1):
        arm(b, side, coat, SKIN, thick=1.08)
        leg(b, side, slacks, shoes)
    # shopping bag in the left hand
    b.add(box((0.24, 0.26, 0.12), (0.27, 0.58, 0.02)), hexc("#e4e1d6"), "ForearmL", True)
    b.add(box((0.24, 0.06, 0.122), (0.27, 0.68, 0.02)), hexc("#3f7a4e"), "ForearmL", True)
    b.add(box((0.02, 0.1, 0.02), (0.23, 0.76, 0.02)), hexc("#e4e1d6"), "ForearmL", True)
    return b


def highschool():
    b = Body()
    jacket, shirt, trousers, shoes = hexc("#1b1f2c"), hexc("#f2f2f0"), hexc("#1d2029"), hexc("#2a2422")
    head(b, SKIN, HAIR_BLACK, "short")
    torso(b, jacket, trousers, collar=jacket)
    for y in (1.32, 1.22, 1.12, 1.02):
        b.add(box((0.02, 0.02, 0.012), (0, y, 0.11)), hexc("#c7a64a"), "Spine", True)  # gold buttons
    for side in (1, -1):
        arm(b, side, jacket, SKIN, cuff=jacket)
        leg(b, side, trousers, shoes)
    # backpack
    b.add(box((0.28, 0.36, 0.14), (0, 1.17, -0.18)), hexc("#2f5d8a"), "Spine", True)
    b.add(box((0.24, 0.12, 0.04), (0, 1.07, -0.26)), hexc("#264d73"), "Spine", True)
    return b


def parka():
    b = Body()
    jacket, jeans, shoes = hexc("#4d5a3a"), hexc("#3b4a66"), hexc("#d8d6d0")
    head(b, SKIN2, HAIR_BROWN, "bob")
    torso(b, jacket, jeans, chest_w=0.19, depth=0.12, hood=hexc("#435033"))
    b.add(box((0.012, 0.42, 0.01), (0.0, 1.17, 0.124)), hexc("#2f3826"), "Spine", True)
    for side in (1, -1):
        arm(b, side, jacket, SKIN2, cuff=hexc("#2f3826"), thick=1.1)
        leg(b, side, jeans, shoes)
    # a closed umbrella hanging from the right hand
    hand = np.array([-0.215, WRIST_Y - 0.08, 0.02])
    b.add(limb(hand + [0, 0.02, 0], hand + [0, -0.62, 0.04], 0.012, 0.012, 6), hexc("#2c2c33"), "ForearmR")
    b.add(limb(hand + [0, -0.18, 0.012], hand + [0, -0.55, 0.035], 0.035, 0.012, 8), hexc("#3a5a8c"), "ForearmR")
    b.add(limb(hand + [0, 0.05, 0], hand + [0, 0.0, 0], 0.016, 0.016, 6), hexc("#5a3a26"), "ForearmR")
    return b


CHARACTERS = {
    "student": lambda: student(False),
    "student_coat": lambda: student(True),
    "ped_office_man": office_man,
    "ped_office_woman": office_woman,
    "ped_grandma": grandma,
    "ped_highschool": highschool,
    "ped_parka": parka,
}


# ------------------------------------------------------------------ export --

def build_arrays(body):
    pos, nrm, col, jnt, idx = [], [], [], [], []
    base = 0
    for mesh, colour, bone, flat in body.parts:
        m = mesh.copy()
        if flat:
            v = m.vertices[m.faces].reshape(-1, 3)
            n = np.repeat(m.face_normals, 3, axis=0)
            f = np.arange(len(v)).reshape(-1, 3)
        else:
            m = trimesh.graph.smooth_shade(m, angle=math.radians(50))
            v, n, f = m.vertices, m.vertex_normals, m.faces
        pos.append(np.asarray(v, np.float32))
        nrm.append(np.asarray(n, np.float32))
        col.append(np.tile(np.asarray(colour, np.float32), (len(v), 1)))
        jnt.append(np.full(len(v), BONE_INDEX[bone], np.uint8))
        idx.append(np.asarray(f, np.uint32) + base)
        base += len(v)
    pos, nrm, col = np.vstack(pos), np.vstack(nrm), np.vstack(col)
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
    j = np.zeros((len(pos), 4), np.uint8)
    j[:, 0] = np.concatenate(jnt)
    w = np.zeros((len(pos), 4), np.float32)
    w[:, 0] = 1.0
    return pos, nrm, col, j, w, np.vstack(idx)


def write_glb(name, body):
    pos, nrm, col, joints, weights, faces = build_arrays(body)
    index_type = np.uint16 if len(pos) < 65535 else np.uint32
    indices = faces.astype(index_type).reshape(-1)
    ibm = []
    for _, _, p in BONES:
        mtx = np.eye(4, dtype=np.float32)
        mtx[:3, 3] = -np.asarray(p, np.float32)
        ibm.append(mtx.T.reshape(-1))   # column-major
    ibm = np.array(ibm, np.float32)

    blobs, views, accessors = bytearray(), [], []

    def add(arr, comp, typ, target=None, minmax=False):
        nonlocal blobs
        while len(blobs) % 4:
            blobs += b"\0"
        data = arr.tobytes()
        views.append(pygltflib.BufferView(buffer=0, byteOffset=len(blobs), byteLength=len(data), target=target))
        blobs += data
        count = arr.shape[0] if typ != "SCALAR" else arr.size
        acc = pygltflib.Accessor(bufferView=len(views) - 1, componentType=comp, count=count, type=typ)
        if minmax:
            acc.min = arr.min(axis=0).tolist()
            acc.max = arr.max(axis=0).tolist()
        accessors.append(acc)
        return len(accessors) - 1

    a_pos = add(pos, pygltflib.FLOAT, "VEC3", pygltflib.ARRAY_BUFFER, True)
    a_nrm = add(nrm, pygltflib.FLOAT, "VEC3", pygltflib.ARRAY_BUFFER)
    a_col = add(col, pygltflib.FLOAT, "VEC4", pygltflib.ARRAY_BUFFER)
    a_jnt = add(joints, pygltflib.UNSIGNED_BYTE, "VEC4", pygltflib.ARRAY_BUFFER)
    a_wgt = add(weights, pygltflib.FLOAT, "VEC4", pygltflib.ARRAY_BUFFER)
    a_idx = add(indices, pygltflib.UNSIGNED_SHORT if index_type == np.uint16 else pygltflib.UNSIGNED_INT,
                "SCALAR", pygltflib.ELEMENT_ARRAY_BUFFER)
    a_ibm = add(ibm, pygltflib.FLOAT, "MAT4")

    nodes = []
    for bname, parent, p in BONES:
        local = np.asarray(p, float) - (JOINT[parent] if parent else 0.0)
        nodes.append(pygltflib.Node(name=bname, translation=[float(c) for c in local], children=[]))
    for i, (bname, parent, _) in enumerate(BONES):
        if parent:
            nodes[BONE_INDEX[parent]].children.append(i)
    nodes.append(pygltflib.Node(name="Body", mesh=0, skin=0))
    gltf = pygltflib.GLTF2(
        asset=pygltflib.Asset(generator="docs/models/make_people.py"),
        scene=0,
        scenes=[pygltflib.Scene(nodes=[0, len(nodes) - 1])],
        nodes=nodes,
        meshes=[pygltflib.Mesh(name="Body", primitives=[pygltflib.Primitive(
            attributes=pygltflib.Attributes(POSITION=a_pos, NORMAL=a_nrm, COLOR_0=a_col,
                                            JOINTS_0=a_jnt, WEIGHTS_0=a_wgt),
            indices=a_idx, material=0)])],
        materials=[pygltflib.Material(name="Person", pbrMetallicRoughness=pygltflib.PbrMetallicRoughness(
            baseColorFactor=[1.0, 1.0, 1.0, 1.0], metallicFactor=0.0, roughnessFactor=0.85))],
        skins=[pygltflib.Skin(name="Rig", joints=list(range(len(BONES))), skeleton=0, inverseBindMatrices=a_ibm)],
        accessors=accessors,
        bufferViews=views,
        buffers=[pygltflib.Buffer(byteLength=len(blobs))],
    )
    gltf.set_binary_blob(bytes(blobs))
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".glb")
    gltf.save_binary(path)
    print("wrote %s: %d triangles, %d vertices, height %.2f m" % (
        os.path.relpath(path, ROOT), len(faces), len(pos), pos[:, 1].max()))


def main():
    for name, make in CHARACTERS.items():
        write_glb(name, make())


if __name__ == "__main__":
    main()
