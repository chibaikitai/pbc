"""Generate the stylised low-poly people: the protagonist (mirror avatar) and pedestrians.

    pip install numpy trimesh pygltflib
    python3 -B docs/models/make_people.py

Writes assets/models/people/<name>.glb:
  student.glb           the protagonist (university student) in indoor clothes: grey hoodie,
                        navy track trousers, white socks and indoor slippers
  student_coat.glb      the same student wearing the long charcoal coat from the clothes rack
                        (coat colour = COAT in make_clothes_rack.py)
  pedestrians for the town (night):
  ped_office_man.glb    navy suit + briefcase, side-parted black hair
  ped_office_man_b.glb  grey suit, blue shirt, glasses, brown hair + briefcase
  ped_office_woman.glb  grey blazer + skirt, long brown hair, shoulder bag
  ped_office_woman_b.glb  blue blazer + grey skirt, black bob, shoulder bag
  ped_grandma.glb       beige coat + scarf, grey bun, shopping bag
  ped_grandpa.glb       grey hair round a bald top, glasses, camel cardigan, slacks, cane
  ped_highschool.glb    boy in the black gakuran uniform, spiky hair, backpack
  ped_highschool_b.glb  girl in a navy sailor uniform with a red scarf, long hair, knee socks
  ped_parka.glb         olive parka + jeans, brown bob, closed umbrella
  ped_dad.glb           father: blue zip fleece, jeans, sneakers, backpack
  ped_mom.glb           mother: rose cardigan, long slate skirt, brown ponytail, tote bag
  ped_child_boy.glb     boy (~1.25 m): yellow school hat, blue hoodie, shorts, randoseru
  ped_child_girl.glb    girl (~1.20 m): pink coat, pigtails, white tights, yellow backpack
  ped_young_woman.glb   lilac puffer jacket, light jeans, long hair, crossbody bag + phone
  ped_worker.glb        navy work jacket + orange hi-vis vest, cap, cargo trousers, boots

Every model is ONE skinned mesh (one draw call) with flat vertex colours (COLOR_0, one
white material) and a small skeleton that GDScript poses (scripts/props/human_rig.gd):

  Hips (0, 0.92) -> Spine (0, 1.00) -> Head (0, 1.45)
                              Spine -> UpperArmL (+0.19, 1.38) -> ForearmL (+0.205, 1.11)
                              Spine -> UpperArmR (-0.19, 1.38) -> ForearmR (-0.205, 1.11)
  Hips -> ThighL (+0.095, 0.88) -> ShinL (+0.095, 0.47)
  Hips -> ThighR (-0.095, 0.88) -> ShinR (-0.095, 0.47)

These are the adult joint positions. A Body can be scaled as a whole (Body(scale=...) or
Body(height=...), used for the children): every vertex AND every joint position is
multiplied by the same factor about the origin (inverse bind matrices to match), so the
feet still stand on y = 0 and the rig works unchanged; the hips rest is then lower
(0.92 * scale). Body(head_scale=...) enlarges the head (all parts on the Head bone, about
the neck base) before that, for a child's head-to-body ratio.

Every bone rest is a pure translation (no rotation), so a pose rotation about X swings a
limb (positive = the limb's lower end goes back, -Z). Units are metres, the feet stand on
y = 0 and the person faces +Z (the town convention); L = the person's left = +X.
Each vertex follows exactly one bone (rigid parts, no blending).

Faces: the head is one smooth, slightly deformed sphere (round cranium, full cheeks, a
soft small chin); eyes, brows, mouth, blush and bangs are small thin ellipsoids set on
the head surface (found by casting a ray at it) and lifted slightly proud of it along the
surface normal, so they never z-fight or sink in. head() takes the eye style, mouth,
blush, hairstyle, hair colour, hat and glasses, so faces differ between characters.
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
# Head parts are enlarged (Body.head_scale) about the base of the neck.
HEAD_PIVOT = np.array([0.0, 1.40, 0.0])
HEAD_CENTER = np.array([0.0, 1.583, 0.0])
HEAD_RADII = (0.097, 0.118, 0.104)


def srgb(r, g, b):
    """sRGB 0..1 -> RGBA for COLOR_0. Stored unconverted: the colours are checked in the
    Godot renders (gl_compatibility), where linearised vertex colours came out far too dark."""
    return [float(r), float(g), float(b), 1.0]


def hexc(h):
    h = h.lstrip("#")
    return srgb(*(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)))


def mix(c0, c1, t):
    return [c0[i] * (1 - t) + c1[i] * t for i in range(3)] + [1.0]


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


def tilted_box(size, center, roll=0.0, pitch=0.0, yaw=0.0):
    """Box rotated about Z (roll), then X (pitch), then Y (yaw), then moved to `center`."""
    m = trimesh.creation.box(extents=size)
    for ang, axis in ((roll, [0, 0, 1]), (pitch, [1, 0, 0]), (yaw, [0, 1, 0])):
        if ang:
            m.apply_transform(trimesh.transformations.rotation_matrix(ang, axis))
    m.apply_translation(center)
    return m


# ------------------------------------------------------------------- head --

def head_mesh():
    """The head as ONE smooth deformed sphere: round cranium, full cheeks, soft small chin
    (no separate jaw / cheek blobs, so no creases on the face)."""
    m = ellipsoid((0, 0, 0), (1, 1, 1), 16, 12)
    v = m.vertices.copy()
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    low = np.clip(-y, 0, 1)                     # 0 at the eyes' line .. 1 at the chin
    x = x * (1 - 0.30 * low ** 2)               # narrow gently to a small round chin
    front = z > 0
    z = np.where(front, z * (1 + 0.07 * np.sin(np.pi * low)), z * (1 - 0.32 * low))  # cheeks / nape
    y = y * np.where(y < 0, 1 - 0.04 * np.abs(z), 1.0)
    m.vertices = np.column_stack([x, y, z]) * HEAD_RADII + HEAD_CENTER
    m.fix_normals()
    return m


def surface(mesh, x, y):
    """Front-most point of `mesh` on the ray along -Z through (x, y), and its (smooth)
    normal. Plain numpy ray / triangle test (no rtree / embree needed)."""
    tri = mesh.triangles
    o = np.array([x, y, 1.0])
    d = np.array([0.0, 0.0, -1.0])
    v0 = tri[:, 0]
    e1, e2 = tri[:, 1] - v0, tri[:, 2] - v0
    p = np.cross(d, e2)
    det = (e1 * p).sum(1)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
    s = o - v0
    u = (s * p).sum(1) * inv
    q = np.cross(s, e1)
    v = (q * d).sum(1) * inv
    t = (e2 * q).sum(1) * inv
    hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 0)
    if not hit.any():
        raise ValueError("no head surface at (%.3f, %.3f)" % (x, y))
    i = int(np.argmin(np.where(hit, t, np.inf)))
    vn = mesh.vertex_normals[mesh.faces[i]]
    n = (1 - u[i] - v[i]) * vn[0] + u[i] * vn[1] + v[i] * vn[2]
    return o + d * t[i], n / np.linalg.norm(n)


def on_face(body, face, x, y, radii, colour, proud, roll=0.0, lon=8, lat=5, bone="Head"):
    """A thin ellipsoid lying on the face surface at (x, y): its local Z along the surface
    normal, rolled by `roll` about it, its centre `proud` metres out from the surface."""
    p, n = surface(face, x, y)
    m = ellipsoid((0, 0, 0), radii, lon, lat)
    if roll:
        m.apply_transform(trimesh.transformations.rotation_matrix(roll, [0, 0, 1]))
    m.apply_transform(trimesh.geometry.align_vectors([0, 0, 1], n))
    m.apply_translation(p + n * proud)
    body.add(m, colour, bone)
    return p, n


def face_curve(body, face, pts, r, colour, proud):
    """A thin tube through points (x, y) on the face (mouth, closed eyes)."""
    ps = [surface(face, x, y) for x, y in pts]
    for (p0, n0), (p1, n1) in zip(ps[:-1], ps[1:]):
        body.add(limb(p0 + n0 * proud, p1 + n1 * proud, r, r, 6), colour, "Head")


EYE = hexc("#2b1f1d")
WHITE = hexc("#fbfbf8")
MOUTH = hexc("#b45e58")
BLUSH = hexc("#f2908f")


def head(body, skin, hair, style="short", eyes="round", mouth="smile", blush=0.55,
         hat=None, hat_colour=None, glasses=None, brow=None, part=1):
    """The head on the Head bone. eyes: round | big | lash | narrow | smile (closed, kind);
    mouth: smile | open (a wider, happier smile for kids); blush 0..1 (pink on the cheeks); style: short | side_part | spiky |
    long | ponytail | pigtails | bob | bun | buzz | bald; hat: None | cap | school_hat;
    glasses: None or a frame colour; part: which side a side parting sweeps to (+1 / -1)."""
    face = head_mesh()
    brow = hair if brow is None else brow
    body.add(limb((0, 1.40, 0), (0, 1.52, 0), 0.045, 0.043, 10), skin, "Head")   # neck
    body.add(face, skin, "Head")
    for x in (-0.096, 0.096):                                                     # ears
        body.add(ellipsoid((x, 1.575, -0.004), (0.016, 0.027, 0.021), 8, 5), skin, "Head")
    ey = 1.572
    # eyes: dark flattened ellipsoids with a tiny white highlight (same side on both, as
    # if lit from the upper left)
    for side in (1, -1):
        ex = side * 0.037
        if eyes == "smile":   # closed, upturned arcs: a kind, smiling look
            face_curve(body, face, [(ex + k * 0.012, ey + 0.002 + 0.006 * (1 - k * k)) for k in (-1, -0.5, 0, 0.5, 1)],
                       0.0028, EYE, 0.0025)
        else:
            rx, ry = {"round": (0.0135, 0.018), "big": (0.0155, 0.021), "lash": (0.0135, 0.018),
                      "narrow": (0.0135, 0.0125)}[eyes]
            on_face(body, face, ex, ey, (rx, ry, 0.005), EYE, 0.0022, lon=10, lat=6)
            on_face(body, face, ex + 0.0045, ey + ry * 0.4, (rx * 0.33, ry * 0.26, 0.002), WHITE, 0.0062, lon=6, lat=4)
            if eyes == "big":
                on_face(body, face, ex - 0.004, ey - ry * 0.45, (rx * 0.18, ry * 0.13, 0.002), WHITE, 0.0062, lon=6, lat=4)
            if eyes == "lash":   # a small upswept lash at the outer corner
                on_face(body, face, ex + side * 0.012, ey + 0.012, (0.008, 0.0025, 0.003), EYE, 0.0035,
                        roll=side * 0.6, lon=6, lat=4)
        # short, soft brows
        by = ey + (0.024 if eyes != "big" else 0.028)
        on_face(body, face, ex + side * 0.002, by, (0.012, 0.0032, 0.003), brow, 0.0025, roll=-side * 0.12, lon=6, lat=4)
        if blush > 0:
            on_face(body, face, side * 0.058, ey - 0.024, (0.016, 0.0085, 0.003), mix(skin, BLUSH, blush), 0.0014,
                    lon=8, lat=4)
    # a tiny soft nose, a little darker than the skin
    on_face(body, face, 0.0, 1.548, (0.0075, 0.0055, 0.005), mix(skin, hexc("#b07a5e"), 0.22), 0.0, lon=6, lat=4)
    # small gentle smile
    my = 1.526
    if mouth == "open":   # a little open smile (kids)
        face_curve(body, face, [(k * 0.016, my + 0.0075 * k * k) for k in (-1, -0.6, -0.25, 0, 0.25, 0.6, 1)],
                   0.0026, hexc("#a8504c"), 0.002)
    else:
        face_curve(body, face, [(k * 0.014, my + 0.0055 * k * k) for k in (-1, -0.5, 0, 0.5, 1)],
                   0.0022, MOUTH, 0.0018)
    if glasses is not None:
        for side in (1, -1):
            p, n = surface(face, side * 0.037, ey)
            ring = trimesh.creation.torus(0.019, 0.0022, 14, 4)
            ring.apply_transform(trimesh.geometry.align_vectors([0, 0, 1], n))
            ring.apply_translation(p + n * 0.012)
            body.add(ring, glasses, "Head")
            body.add(limb((side * 0.056, ey + 0.004, 0.072), (side * 0.093, ey + 0.006, 0.0), 0.002, 0.002, 4),
                     glasses, "Head")
        pl, nl = surface(face, 0.016, ey + 0.004)
        body.add(limb(pl + nl * 0.012 * np.array([1, 1, 1]), pl * [-1, 1, 1] + nl * [-1, 1, 1] * 0.012,
                      0.002, 0.002, 4), glasses, "Head")
    hair_style(body, face, hair, style, part, hat)
    if hat == "cap":
        body.add(ellipsoid((0, 1.655, -0.012), (0.108, 0.078, 0.116), 12, 7), hat_colour, "Head")
        brim = ellipsoid((0, 0, 0), (0.078, 0.007, 0.062), 10, 4)
        brim.apply_transform(trimesh.transformations.rotation_matrix(0.18, [1, 0, 0]))
        brim.apply_translation((0, 1.648, 0.112))
        body.add(brim, hat_colour, "Head")
        body.add(ellipsoid((0, 1.733, -0.012), (0.012, 0.007, 0.012), 6, 3), hat_colour, "Head")
    elif hat == "school_hat":   # the round yellow hat Japanese first-graders wear
        body.add(ellipsoid((0, 1.66, -0.012), (0.112, 0.085, 0.118), 12, 7), hat_colour, "Head")
        body.add(ellipsoid((0, 1.636, -0.005), (0.152, 0.009, 0.156), 14, 4), hat_colour, "Head")
        body.add(loft([(1.645, 0.112, 0.118, 0, -0.012), (1.665, 0.11, 0.116, 0, -0.012)], 12, False, False),
                 hexc("#d9a520"), "Head")


def hair_style(body, face, hair, style, part, hat=None):
    def bangs(locks, y=1.643, rz=0.011, proud=0.0055):
        """locks: (x, roll, dy, rx, ry), each a thin lock lying on the forehead."""
        for x, roll, dy, rx, ry in locks:
            on_face(body, face, x, y + dy, (rx, ry, rz), hair, proud, roll=roll, lon=10, lat=6)

    if style == "bald":   # grey hair only round the sides and back, a bald top
        body.add(ellipsoid((0, 1.598, -0.036), (0.104, 0.066, 0.094), 14, 7), hair, "Head")
        return
    if style == "buzz":
        body.add(ellipsoid((0, 1.627, -0.02), (0.1, 0.099, 0.108), 14, 8), hair, "Head")
        return
    body.add(ellipsoid((0, 1.625, -0.016), (0.105, 0.103, 0.113), 14, 8), hair, "Head")   # cap of hair
    if hat is not None:
        pass   # the hat hides the bangs
    elif style == "side_part":   # long locks swept across from the parting
        bangs([(part * -0.03, part * 1.15, 0.014, 0.056, 0.026), (part * 0.022, part * 0.95, 0.004, 0.05, 0.028),
               (part * 0.064, part * 0.4, 0.004, 0.024, 0.032)])
    elif style == "spiky":
        bangs([(x, -x * 5, 0.004 + abs(x) * 0.12, 0.015, 0.036) for x in (-0.06, -0.03, 0.0, 0.03, 0.06)])
    else:   # soft straight bangs: wide, overlapping locks
        bangs([(-0.06, 0.32, 0.006, 0.026, 0.034), (-0.022, 0.1, 0.0, 0.03, 0.034), (0.022, -0.1, 0.0, 0.03, 0.034),
               (0.06, -0.32, 0.006, 0.026, 0.034)])
    if style == "spiky":   # short tufts all over the crown, pointing out and back
        c = np.array([0, 1.625, -0.016])
        for ang_y, ang_x in ((0.0, 0.55), (0.9, 0.6), (-0.9, 0.6), (1.8, 0.45), (-1.8, 0.45), (2.6, 0.35),
                             (-2.6, 0.35), (3.14, 0.3), (0.45, 1.1), (-0.45, 1.1), (2.2, 1.0), (-2.2, 1.0), (3.14, 0.9)):
            dvec = np.array([math.sin(ang_y) * math.cos(ang_x), math.sin(ang_x), math.cos(ang_y) * math.cos(ang_x)])
            base = c + dvec * np.array([0.095, 0.093, 0.103])
            tip = dvec + np.array([0, 0.25, -0.35])
            tip /= np.linalg.norm(tip)
            body.add(limb(base - dvec * 0.02, base + tip * 0.032, 0.027, 0.005, 7), hair, "Head")
    if style == "long":
        body.add(ellipsoid((0, 1.525, -0.052), (0.108, 0.155, 0.068), 12, 8), hair, "Head")
        for side in (1, -1):
            body.add(ellipsoid((side * 0.088, 1.535, 0.012), (0.026, 0.092, 0.05), 8, 6), hair, "Head")
    elif style == "ponytail":
        body.add(ellipsoid((0, 1.635, -0.112), (0.022, 0.022, 0.018), 8, 4), hair, "Head")
        tail = ellipsoid((0, 0, 0), (0.036, 0.105, 0.036), 8, 6)
        tail.apply_transform(trimesh.transformations.rotation_matrix(-0.3, [1, 0, 0]))
        tail.apply_translation((0, 1.54, -0.15))
        body.add(tail, hair, "Head")
        for side in (1, -1):   # wisps in front of the ears
            body.add(ellipsoid((side * 0.087, 1.56, 0.03), (0.016, 0.05, 0.022), 6, 4), hair, "Head")
    elif style == "pigtails":
        for side in (1, -1):
            body.add(ellipsoid((side * 0.098, 1.61, -0.04), (0.02, 0.02, 0.02), 6, 4), hexc("#e05a6a"), "Head")
            tail = ellipsoid((0, 0, 0), (0.032, 0.085, 0.032), 8, 6)
            tail.apply_transform(trimesh.transformations.rotation_matrix(side * 0.35, [0, 0, 1]))
            tail.apply_translation((side * 0.13, 1.54, -0.045))
            body.add(tail, hair, "Head")
    elif style == "bob":
        body.add(ellipsoid((0, 1.565, -0.03), (0.114, 0.09, 0.1), 14, 7), hair, "Head")
    elif style == "bun":
        body.add(ellipsoid((0, 1.69, -0.085), (0.046, 0.046, 0.046), 10, 6), hair, "Head")


# ------------------------------------------------------------------ outfit --

class Body:
    """parts: (mesh, colour, bone, flat). scale: uniform factor for the whole person
    (vertices and joints); height: if set, the scale is chosen so the top of the head is at
    this height. head_scale enlarges the Head-bone parts about the neck base first."""

    def __init__(self, scale=1.0, height=None, head_scale=1.0):
        self.parts = []
        self.scale = scale
        self.height = height
        self.head_scale = head_scale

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


def leg(body, side, trouser, shoe, sock=None, skirt_skin=None, slipper=False, shoe_h=0.08, shorts_skin=None,
        thick=1.0, sole=None):
    """shorts_skin: shorts (trouser colour) ending above the knee, bare legs below."""
    s = "L" if side > 0 else "R"
    hip, knee = JOINT["Thigh" + s], JOINT["Shin" + s]
    ankle = np.array([side * 0.095, ANKLE_Y, 0.0])
    upper = skirt_skin if skirt_skin is not None else trouser
    if shorts_skin is not None:
        mid = hip + (knee - hip) * 0.55
        body.add(limb(hip + [0, 0.04, 0], mid, 0.084 * thick, 0.074 * thick), trouser, "Thigh" + s)
        body.add(limb(mid + [0, 0.02, 0], knee, 0.062 * thick, 0.054 * thick), shorts_skin, "Thigh" + s)
        upper = shorts_skin
    else:
        body.add(limb(hip + [0, 0.04, 0], knee, 0.078 * thick, 0.058 * thick), upper, "Thigh" + s)
    body.add(ellipsoid(knee, (0.058 * thick, 0.05, 0.06 * thick), 8, 4), upper, "Shin" + s)
    lower = skirt_skin if skirt_skin is not None else (shorts_skin if shorts_skin is not None else trouser)
    if sock is not None and (skirt_skin is not None or shorts_skin is not None):
        # knee socks (skirt) / crew socks (shorts)
        top = 0.1 if skirt_skin is not None else 0.28
        body.add(limb(knee - [0, 0.02, 0], knee - [0, top, 0], 0.056 * thick, 0.054 * thick), lower, "Shin" + s)
        body.add(limb(knee - [0, top, 0], ankle + [0, 0.02, 0], 0.055 * thick, 0.043 * thick), sock, "Shin" + s)
    elif sock is not None:
        body.add(limb(knee, ankle + [0, 0.1, 0], 0.056 * thick, 0.048 * thick), lower, "Shin" + s)
        body.add(limb(ankle + [0, 0.1, 0], ankle, 0.045 * thick, 0.042 * thick), sock, "Shin" + s)
    else:
        body.add(limb(knee, ankle + [0, 0.01, 0], 0.056 * thick, 0.05 * thick), lower, "Shin" + s)
    if slipper:
        body.add(box((0.1, 0.03, 0.25), (side * 0.095, 0.015, 0.045)), shoe, "Shin" + s, True)
        body.add(box((0.105, 0.035, 0.09), (side * 0.095, 0.045, 0.11)), shoe, "Shin" + s, True)
        body.add(ellipsoid((side * 0.095, 0.05, 0.02), (0.045, 0.035, 0.08), 8, 4), sock, "Shin" + s)
    else:
        body.add(box((0.1, shoe_h, 0.25), (side * 0.095, shoe_h / 2, 0.045)), shoe, "Shin" + s, True)
        body.add(box((0.095, 0.03, 0.12), (side * 0.095, shoe_h + 0.012, 0.0)), shoe, "Shin" + s, True)
        if sole is not None:   # sneakers: a contrasting sole
            body.add(box((0.104, 0.022, 0.254), (side * 0.095, 0.011, 0.045)), sole, "Shin" + s, True)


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


def band(body, colour, y0, y1, rx, rz, bone="Spine", cz=0.0, sides=12):
    """An open ring (belt, stripe, puffer baffle) round the body between y0 and y1."""
    body.add(loft([(y0, rx, rz, 0, cz), (y1, rx, rz, 0, cz)], sides, False, False), colour, bone)


def coat_skirt(body, colour, bottom_y=0.55, flare=0.2, front_open=None):
    """The coat below the waist: on Hips, wide enough for walking legs."""
    body.add(loft([(bottom_y, flare, 0.16, 0, 0.01), (0.80, 0.18, 0.13, 0, 0.0),
                   (0.98, 0.17, 0.113, 0, 0.0)], 12), colour, "Hips")
    if front_open is not None:  # a darker line where the coat closes
        body.add(box((0.012, 0.98 - bottom_y - 0.02, 0.01), (0.0, (0.98 + bottom_y) / 2, 0.168)), front_open, "Hips", True)


def backpack(body, colour, flap, w=0.28, h=0.36, d=0.14, y=1.17, strap=None):
    body.add(box((w, h, d), (0, y, -0.11 - d / 2)), colour, "Spine", True)
    body.add(box((w - 0.04, h * 0.33, 0.04), (0, y - h * 0.28, -0.11 - d - 0.018)), flap, "Spine", True)
    if strap is not None:
        for side in (1, -1):
            body.add(box((0.035, 0.3, 0.012), (side * 0.09, 1.25, 0.106)), strap, "Spine", True)


def randoseru(body, colour, flap, clasp):
    """The stiff Japanese school backpack: a tall box with a rounded flap over the top."""
    body.add(box((0.26, 0.3, 0.15), (0, 1.15, -0.19)), colour, "Spine", True)
    body.add(limb((-0.13, 1.25, -0.2), (0.13, 1.25, -0.2), 0.08, 0.08, 10, 1.0), colour, "Spine")
    body.add(box((0.25, 0.26, 0.02), (0, 1.17, -0.272)), flap, "Spine", True)
    body.add(box((0.04, 0.03, 0.012), (0, 1.07, -0.286)), clasp, "Spine", True)
    for side in (1, -1):
        body.add(box((0.04, 0.3, 0.012), (side * 0.085, 1.25, 0.106)), colour, "Spine", True)


def strap(body, p0, p1, colour, w=0.03, bone="Spine"):
    body.add(limb(p0, p1, w * 0.5, w * 0.5, 4, 0.3), colour, bone)


# ------------------------------------------------------------- characters --

SKIN = hexc("#e9c3a2")
SKIN2 = hexc("#d9ad8a")
SKIN_KID = hexc("#f0cdb0")
HAIR_BLACK = hexc("#1d1a19")
HAIR_DARK = hexc("#2e2420")
HAIR_BROWN = hexc("#4a3426")
HAIR_CHESTNUT = hexc("#6b4530")
HAIR_GREY = hexc("#a9a6a2")
HAIR_WHITE = hexc("#cfccc6")
# The charcoal coat on the clothes rack (make_clothes_rack.py COAT: sRGB 0.27, 0.28, 0.30,
# under a weave texture). Lighter here: the avatar is lit only by the washroom ceiling
# light, and under the filmic tonemap a 0.27 charcoal came out flat black in the mirror.
COAT = srgb(0.46, 0.46, 0.47)
COAT_DARK = srgb(0.27, 0.27, 0.28)


def student(coat=False):
    b = Body()
    hoodie, trousers = hexc("#8e9298"), hexc("#4a546e")
    socks, slipper = hexc("#e8e6e1"), hexc("#5b6b7d")
    head(b, SKIN, HAIR_BLACK, "short", eyes="round", blush=0.4)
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


def office_man(variant="a"):
    b = Body()
    if variant == "a":
        suit, shirt, tie, shoes, case = hexc("#272c38"), hexc("#e6e8ec"), hexc("#7a2730"), hexc("#191716"), hexc("#2a1d16")
        head(b, SKIN2, HAIR_BLACK, "side_part", eyes="narrow", blush=0.25)
    else:   # grey suit, pale blue shirt, navy tie, brown hair and glasses
        suit, shirt, tie, shoes, case = hexc("#6a6e77"), hexc("#d3e0ef"), hexc("#2e4d86"), hexc("#3b2a20"), hexc("#5a3a26")
        head(b, SKIN, HAIR_CHESTNUT, "side_part", eyes="round", blush=0.3, glasses=hexc("#2a2a2e"), part=-1)
    torso(b, suit, suit, chest_w=0.19, collar=shirt)
    b.add(box((0.06, 0.2, 0.012), (0, 1.33, 0.107)), shirt, "Spine", True)
    b.add(box((0.03, 0.2, 0.014), (0, 1.31, 0.112)), tie, "Spine", True)
    for side in (1, -1):
        arm(b, side, suit, SKIN2 if variant == "a" else SKIN, cuff=shirt)
        leg(b, side, suit, shoes)
    # briefcase in the right hand
    b.add(box((0.08, 0.3, 0.4), (-0.24, 0.62, 0.02)), case, "ForearmR", True)
    b.add(box((0.02, 0.05, 0.1), (-0.225, 0.79, 0.02)), case, "ForearmR", True)
    return b


def office_woman(variant="a"):
    b = Body()
    if variant == "a":
        blazer, blouse, skirt, legs, shoes, bag = (hexc("#5b5f66"), hexc("#f1eee8"), hexc("#30323a"), hexc("#c9a98f"),
                                                    hexc("#1d1b1b"), hexc("#8c5a3c"))
        head(b, SKIN, HAIR_BROWN, "long", eyes="lash", blush=0.6)
    else:   # blue blazer, grey skirt, black bob
        blazer, blouse, skirt, legs, shoes, bag = (hexc("#4b6f94"), hexc("#f4f1ea"), hexc("#55585f"), hexc("#cfae94"),
                                                    hexc("#2a2c3a"), hexc("#b08a60"))
        head(b, SKIN, HAIR_BLACK, "bob", eyes="lash", blush=0.65)
    torso(b, blazer, skirt, chest_w=0.165, hip_w=0.16, collar=blouse)
    b.add(box((0.05, 0.16, 0.012), (0, 1.33, 0.104)), blouse, "Spine", True)
    coat_skirt(b, skirt, 0.52, flare=0.19)
    for side in (1, -1):
        arm(b, side, blazer, SKIN, thick=0.95)
        leg(b, side, legs, shoes, shoe_h=0.07)
    # shoulder bag strap and bag on the left side
    b.add(box((0.06, 0.24, 0.3), (0.23, 0.98, -0.02)), bag, "Spine", True)
    b.add(box((0.02, 0.45, 0.03), (0.17, 1.22, 0.0)), mix(bag, hexc("#000000"), 0.25), "Spine", True)
    return b


def grandma():
    b = Body()
    coat, scarf, slacks, shoes = hexc("#a88f72"), hexc("#7b3b48"), hexc("#4a4744"), hexc("#3a302a")
    head(b, SKIN, HAIR_GREY, "bun", eyes="smile", blush=0.5)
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


def grandpa():
    b = Body()
    cardigan, shirt, slacks, shoes = hexc("#9a7f5c"), hexc("#e8e4da"), hexc("#5e5b57"), hexc("#3a2e26")
    head(b, SKIN2, HAIR_WHITE, "bald", eyes="smile", blush=0.35, glasses=hexc("#5a4a3a"), brow=HAIR_GREY)
    torso(b, cardigan, slacks, chest_w=0.185, hip_w=0.17, depth=0.115, collar=shirt)
    # shirt V and cardigan buttons
    b.add(tilted_box((0.07, 0.16, 0.012), (0, 1.33, 0.108)), shirt, "Spine", True)
    b.add(box((0.012, 0.3, 0.01), (0.0, 1.1, 0.118)), hexc("#7a6448"), "Spine", True)
    for y in (1.22, 1.12, 1.02):
        b.add(box((0.02, 0.02, 0.012), (0.018, y, 0.12)), hexc("#5a4a38"), "Spine", True)
    band(b, hexc("#7a6448"), 0.95, 0.99, 0.17, 0.106)
    for side in (1, -1):
        arm(b, side, cardigan, SKIN2, cuff=hexc("#7a6448"), thick=1.05)
        leg(b, side, slacks, shoes)
    # walking cane in the right hand
    hand = np.array([-0.215, WRIST_Y - 0.06, 0.03])
    b.add(limb(hand + [0, 0.02, 0.0], hand + [0, -0.76, 0.06], 0.011, 0.011, 6), hexc("#6b4a30"), "ForearmR")
    b.add(limb(hand + [0.0, 0.02, -0.05], hand + [0.0, 0.02, 0.03], 0.013, 0.013, 6), hexc("#6b4a30"), "ForearmR")
    return b


def highschool(variant="a"):
    b = Body()
    if variant == "a":
        jacket, shirt, trousers, shoes = hexc("#1b1f2c"), hexc("#f2f2f0"), hexc("#1d2029"), hexc("#2a2422")
        head(b, SKIN, HAIR_BLACK, "spiky", eyes="round", blush=0.35)
        torso(b, jacket, trousers, collar=jacket)
        for y in (1.32, 1.22, 1.12, 1.02):
            b.add(box((0.02, 0.02, 0.012), (0, y, 0.11)), hexc("#c7a64a"), "Spine", True)  # gold buttons
        for side in (1, -1):
            arm(b, side, jacket, SKIN, cuff=jacket)
            leg(b, side, trousers, shoes)
        backpack(b, hexc("#2f5d8a"), hexc("#264d73"))
        return b
    # sailor uniform: navy top with a white-trimmed collar and a red scarf, pleated skirt
    top, collar, trim, scarf = hexc("#2f3b63"), hexc("#2a3558"), hexc("#f2f2ee"), hexc("#c8343e")
    skirt, socks, shoes = hexc("#2e3556"), hexc("#2a2f45"), hexc("#3a2a22")
    head(b, SKIN, HAIR_DARK, "long", eyes="big", blush=0.7)
    torso(b, top, skirt, chest_w=0.165, hip_w=0.16)
    b.add(tilted_box((0.26, 0.16, 0.012), (0, 1.35, -0.118), pitch=-0.15), collar, "Spine", True)
    b.add(tilted_box((0.26, 0.012, 0.013), (0, 1.282, -0.108), pitch=-0.15), trim, "Spine", True)
    for side in (1, -1):
        lapel = tilted_box((0.05, 0.19, 0.012), (side * 0.05, 1.31, 0.11), roll=-side * 0.5)
        b.add(lapel, collar, "Spine", True)
        b.add(tilted_box((0.008, 0.19, 0.013), (side * 0.072, 1.31, 0.112), roll=-side * 0.5), trim, "Spine", True)
        b.add(tilted_box((0.03, 0.09, 0.016), (side * 0.016, 1.2, 0.114), roll=side * 0.25), scarf, "Spine", True)
    b.add(ellipsoid((0, 1.245, 0.112), (0.028, 0.02, 0.014), 8, 4), scarf, "Spine")
    b.add(box((0.17, 0.05, 0.01), (0, 1.37, 0.098)), top, "Spine", True)     # the dickey filling the V
    coat_skirt(b, skirt, 0.56, flare=0.2)
    for x in np.linspace(-0.15, 0.15, 6):   # pleats
        b.add(box((0.006, 0.22, 0.008), (x, 0.67, 0.12 + 0.17 * (1 - abs(x) / 0.2) * 0.25)), hexc("#262c48"), "Hips", True)
    for side in (1, -1):
        arm(b, side, top, SKIN, cuff=trim, thick=0.95)
        leg(b, side, socks, shoes, sock=socks, skirt_skin=SKIN, shoe_h=0.07)
    # school bag on the left shoulder
    b.add(box((0.07, 0.24, 0.32), (0.235, 0.98, -0.02)), hexc("#2b2b30"), "Spine", True)
    b.add(box((0.02, 0.45, 0.03), (0.17, 1.22, 0.0)), hexc("#3b3b42"), "Spine", True)
    return b


def parka():
    b = Body()
    jacket, jeans, shoes = hexc("#4d5a3a"), hexc("#3b4a66"), hexc("#d8d6d0")
    head(b, SKIN2, HAIR_BROWN, "bob", eyes="round", blush=0.45)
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


def dad():
    b = Body()
    fleece, dark, jeans, shoes, sole = hexc("#4f7f9c"), hexc("#3a5f76"), hexc("#3e5272"), hexc("#8c9096"), hexc("#e6e4de")
    head(b, SKIN2, HAIR_BLACK, "short", eyes="narrow", blush=0.25)
    torso(b, fleece, jeans, chest_w=0.195, depth=0.115)
    b.add(loft([(1.38, 0.08, 0.072, 0, 0.004), (1.48, 0.072, 0.066, 0, 0.0)], 10, False, False), dark, "Spine")  # collar
    b.add(box((0.012, 0.46, 0.01), (0.0, 1.17, 0.12)), dark, "Spine", True)               # zip
    b.add(box((0.02, 0.035, 0.012), (0.0, 1.36, 0.118)), hexc("#c9ccd0"), "Spine", True)   # zip pull
    b.add(tilted_box((0.07, 0.06, 0.012), (0.08, 1.26, 0.118), yaw=0.15), dark, "Spine", True)  # chest pocket
    band(b, dark, 0.95, 0.99, 0.172, 0.108)
    for side in (1, -1):
        arm(b, side, fleece, SKIN2, cuff=dark, thick=1.06)
        leg(b, side, jeans, shoes, sole=sole)
    backpack(b, hexc("#5c6450"), hexc("#4b523f"), w=0.3, h=0.4, d=0.15, y=1.15, strap=hexc("#3f4535"))
    return b


def mom():
    b = Body()
    cardigan, top, skirt, legs, shoes = hexc("#c08490"), hexc("#f2ece0"), hexc("#5a6e7c"), hexc("#c9a98f"), hexc("#4a3a36")
    head(b, SKIN, HAIR_CHESTNUT, "ponytail", eyes="lash", blush=0.65)
    torso(b, cardigan, skirt, chest_w=0.168, hip_w=0.162, collar=top)
    b.add(box((0.09, 0.2, 0.012), (0, 1.3, 0.104)), top, "Spine", True)              # top under the open front
    for side in (1, -1):                                                              # the cardigan's V neck
        b.add(tilted_box((0.05, 0.22, 0.012), (side * 0.05, 1.3, 0.108), roll=-side * 0.3), cardigan, "Spine", True)
    for y in (1.12, 1.03):
        b.add(box((0.018, 0.018, 0.012), (0.02, y, 0.106)), hexc("#f0e6d6"), "Spine", True)
    coat_skirt(b, skirt, 0.40, flare=0.23)
    for side in (1, -1):
        arm(b, side, cardigan, SKIN, cuff=hexc("#a86f7b"), thick=0.97)
        leg(b, side, legs, shoes, shoe_h=0.07)
    # canvas tote bag on the left shoulder
    b.add(box((0.08, 0.32, 0.3), (0.245, 0.9, -0.01)), hexc("#ddd3b8"), "Spine", True)
    b.add(box((0.082, 0.08, 0.302), (0.245, 0.98, -0.01)), hexc("#5d8a72"), "Spine", True)
    strap(b, (0.24, 1.06, 0.06), (0.15, 1.40, 0.03), hexc("#c9bfa2"))
    strap(b, (0.24, 1.06, -0.08), (0.15, 1.40, -0.05), hexc("#c9bfa2"))
    return b


def child_boy():
    # Built at adult size with a bigger head, then scaled to 1.25 m.
    b = Body(height=1.25, head_scale=1.3)
    hoodie, shorts, socks, shoes, sole = hexc("#4f86c6"), hexc("#3d4660"), hexc("#f2f0ea"), hexc("#d04a3a"), hexc("#f2f0ea")
    head(b, SKIN_KID, HAIR_BLACK, "short", eyes="big", mouth="open", blush=0.7, hat="school_hat",
         hat_colour=hexc("#f4cc32"))
    torso(b, hoodie, shorts, chest_w=0.185, hip_w=0.17, depth=0.115, hood=hexc("#4377b2"))
    b.add(box((0.2, 0.09, 0.02), (0.0, 1.07, 0.108)), hexc("#4377b2"), "Spine", True)
    for side in (1, -1):
        arm(b, side, hoodie, SKIN_KID, cuff=hexc("#4377b2"), thick=1.12)
        leg(b, side, shorts, shoes, sock=socks, shorts_skin=SKIN_KID, thick=1.12, sole=sole)
    randoseru(b, hexc("#3a3236"), hexc("#4a4044"), hexc("#d8c27a"))
    return b


def child_girl():
    b = Body(height=1.20, head_scale=1.3)
    coat, tights, shoes = hexc("#e98ba4"), hexc("#f1eef0"), hexc("#c23a45")
    head(b, SKIN_KID, HAIR_BROWN, "pigtails", eyes="big", mouth="open", blush=0.8)
    torso(b, coat, coat, chest_w=0.18, hip_w=0.17, depth=0.115, collar=hexc("#f6f0e6"))
    coat_skirt(b, coat, 0.58, flare=0.21, front_open=hexc("#d27490"))
    for y in (1.25, 1.12, 0.99):
        b.add(box((0.026, 0.026, 0.012), (0.0, y, 0.12)), hexc("#f6f0e6"), "Spine", True)
    for side in (1, -1):
        b.add(box((0.1, 0.012, 0.012), (side * 0.1, 0.85, 0.165)), hexc("#d27490"), "Hips", True)
        arm(b, side, coat, SKIN_KID, cuff=hexc("#f6f0e6"), thick=1.1)
        leg(b, side, tights, shoes, thick=1.1, shoe_h=0.075)
    backpack(b, hexc("#f2c23c"), hexc("#e0a82a"), w=0.24, h=0.28, d=0.13, y=1.17, strap=hexc("#e0a82a"))
    return b


def young_woman():
    b = Body()
    puffer, baffle, jeans, shoes, sole = hexc("#a690d0"), hexc("#9480bf"), hexc("#647ca6"), hexc("#ecebe6"), hexc("#d9d6ce")
    head(b, SKIN, HAIR_DARK, "long", eyes="lash", blush=0.65)
    torso(b, puffer, jeans, chest_w=0.19, hip_w=0.16, depth=0.122, collar=puffer)
    for y, rx, rz in ((1.04, 0.172, 0.12), (1.16, 0.18, 0.122), (1.28, 0.197, 0.135)):   # puffy baffles
        b.add(loft([(y - 0.04, rx, rz, 0, 0.0), (y, rx + 0.012, rz + 0.012, 0, 0.0), (y + 0.04, rx, rz, 0, 0.0)],
                   12, False, False), puffer, "Spine")
        band(b, baffle, y + 0.038, y + 0.046, rx - 0.002, rz - 0.002)
    b.add(loft([(0.86, 0.172, 0.112, 0, 0), (0.98, 0.18, 0.12, 0, 0)], 12, False, False), puffer, "Hips")
    b.add(box((0.012, 0.42, 0.01), (0.0, 1.13, 0.142)), baffle, "Spine", True)
    for side in (1, -1):
        arm(b, side, puffer, SKIN, cuff=baffle, thick=1.15)
        leg(b, side, jeans, shoes, sole=sole)
    # crossbody bag: strap from the left shoulder to a small bag on the right hip
    strap(b, (0.12, 1.43, 0.0), (0.03, 1.26, 0.152), hexc("#5a3a2e"), w=0.024)
    strap(b, (0.03, 1.26, 0.152), (-0.15, 0.99, 0.158), hexc("#5a3a2e"), w=0.024)
    b.add(box((0.15, 0.11, 0.05), (-0.15, 0.93, 0.15)), hexc("#7a4a3a"), "Hips", True)
    b.add(box((0.152, 0.04, 0.052), (-0.15, 0.97, 0.151)), hexc("#5a3a2e"), "Hips", True)
    # phone in the right hand, screen lit
    hand = np.array([-0.215, WRIST_Y - 0.06, 0.06])
    b.add(box((0.012, 0.13, 0.065), hand), hexc("#26262c"), "ForearmR", True)
    b.add(box((0.004, 0.115, 0.055), hand + [0.007, 0, 0]), hexc("#9fd4ff"), "ForearmR", True)
    return b


def worker():
    b = Body()
    jacket, vest, refl, trousers, boots = hexc("#34507a"), hexc("#f08a24"), hexc("#e8e8e2"), hexc("#4a4f57"), hexc("#7a5a3a")
    head(b, SKIN2, HAIR_BLACK, "buzz", eyes="narrow", blush=0.3, hat="cap", hat_colour=hexc("#2e4670"))
    torso(b, jacket, trousers, chest_w=0.2, hip_w=0.17, depth=0.118, collar=jacket)
    # hi-vis vest with two reflective bands
    vest_secs = [(0.98, 0.178, 0.116, 0, 0), (1.12, 0.19, 0.118, 0, 0), (1.30, 0.207, 0.128, 0, 0.01),
                 (1.38, 0.19, 0.115, 0, 0)]
    b.add(loft(vest_secs, 12, False, False), vest, "Spine")
    ys = [sec[0] for sec in vest_secs]
    for y in (1.05, 1.19):   # reflective bands, just outside the vest
        secs = []
        for yy in (y, y + 0.03):
            rx, rz, cz = (float(np.interp(yy, ys, [sec[k] for sec in vest_secs])) for k in (1, 2, 4))
            secs.append((yy, rx + 0.004, rz + 0.004, 0, cz))
        b.add(loft(secs, 12, False, False), refl, "Spine")
    b.add(box((0.012, 0.38, 0.01), (0.0, 1.17, 0.132)), hexc("#c86a14"), "Spine", True)
    band(b, hexc("#2b2b2e"), 0.92, 0.97, 0.168, 0.106, bone="Hips")    # belt
    for side in (1, -1):
        arm(b, side, jacket, SKIN2, cuff=hexc("#2a4064"), thick=1.1)
        leg(b, side, trousers, boots, shoe_h=0.1)
        b.add(box((0.03, 0.13, 0.09), (side * 0.165, 0.62, 0.0)), hexc("#3f444b"), "Thigh" + ("L" if side > 0 else "R"), True)
    return b


CHARACTERS = {
    "student": lambda: student(False),
    "student_coat": lambda: student(True),
    "ped_office_man": office_man,
    "ped_office_woman": office_woman,
    "ped_grandma": grandma,
    "ped_highschool": highschool,
    "ped_parka": parka,
    "ped_office_man_b": lambda: office_man("b"),
    "ped_office_woman_b": lambda: office_woman("b"),
    "ped_highschool_b": lambda: highschool("b"),
    "ped_dad": dad,
    "ped_mom": mom,
    "ped_child_boy": child_boy,
    "ped_child_girl": child_girl,
    "ped_grandpa": grandpa,
    "ped_young_woman": young_woman,
    "ped_worker": worker,
}


# ------------------------------------------------------------------ export --

def build_arrays(body):
    """Vertex arrays at adult size (head_scale applied, the global scale not yet)."""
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
        v = np.asarray(v, np.float64)
        if bone == "Head" and body.head_scale != 1.0:
            v = HEAD_PIVOT + (v - HEAD_PIVOT) * body.head_scale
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


def body_scale(body, pos):
    """The uniform scale for the whole person: Body.height wins over Body.scale."""
    if body.height is not None:
        return float(body.height) / float(pos[:, 1].max())
    return float(body.scale)


def write_glb(name, body, scale=None):
    """scale: override for the uniform scale (default: from the Body). Vertices and joint
    positions are both multiplied by it, so the skin stays bound and the feet stay on y=0."""
    pos, nrm, col, joints, weights, faces = build_arrays(body)
    s = body_scale(body, pos) if scale is None else float(scale)
    pos = (pos * s).astype(np.float32)
    joint_pos = {bname: np.asarray(p, float) * s for bname, _, p in BONES}
    index_type = np.uint16 if len(pos) < 65535 else np.uint32
    indices = faces.astype(index_type).reshape(-1)
    ibm = []
    for bname, _, _ in BONES:
        mtx = np.eye(4, dtype=np.float32)
        mtx[:3, 3] = -joint_pos[bname].astype(np.float32)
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
    for bname, parent, _ in BONES:
        local = joint_pos[bname] - (joint_pos[parent] if parent else 0.0)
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
    print("wrote %s: %d triangles, %d vertices, height %.2f m, scale %.3f" % (
        os.path.relpath(path, ROOT), len(faces), len(pos), pos[:, 1].max(), s))


def main():
    for name, make in CHARACTERS.items():
        write_glb(name, make())


if __name__ == "__main__":
    main()
