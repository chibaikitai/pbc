"""Town models: the primary-school gym (the designated evacuation shelter), its gate and fence.

    python3 -B docs/models/make_town_school.py

Writes assets/models/town/{school_gym,school_gym_door_leaf,school_gate,school_fence}.glb.

The gym is 34 m (x) x 22 m (z), 9.5 m to the eaves, ridge 13 m. Its entrance is a 4 m x 2.7 m
doorway (x -2..2) in the middle of the +Z long side, left as an empty opening into the lit
hall. The doors are a separate model, school_gym_door_leaf (one steel sliding leaf, 2.0 x
2.7 x 0.06 m, origin at its bottom centre): the game places two leaves closing the doorway
(DOOR_LEAF_Z, centres x = -1 and +1, the right one turned 180 degrees about Y so both
handles sit at the meeting edge) and slides them apart into the wall when they are opened.

Night look: the gym's upper and lower windows, the lit hall behind the doorway (see "inside
the hall": the whole building is one big lit gym hall used as the evacuation shelter), the lit canopy
underside, the canopy lamp and the door leaves' small windows carry emissive textures, so the
gym reads from far away under dim moonlight. The building carries no signs or notices.
No real lights are added.

COLLISION_SCHOOL lists axis-aligned boxes ((size), (centre)) in model coordinates for the
town scene. ENTRANCE_POINT is a spot under the canopy just in front of the doors (for a
"reached the shelter" trigger).
"""

import math
import os
import random
import sys

import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export, merge, new_image, plain, srgb, textured, with_material  # noqa: E402

# Axis-aligned collision boxes: ((sx, sy, sz), (cx, cy, cz)) in model coordinates.
COLLISION_SCHOOL = {
    "school_gym": [
        # Hollow, so the player can walk into the hall: outer walls, the front wall either
        # side of the doorway (z 10.75..11, the doorway line; the door leaves at z = 10.9
        # have their own collision), the lintel, the roof space, the stage (solid), the
        # supply stacks and the canopy posts. Keep in step with COLLISION["school_gym"] in
        # make_town_scene.py, which is what the game uses.
        ((34.0, 9.5, 0.3), (0.0, 4.75, -10.85)),
        ((0.3, 9.5, 22.0), (-16.85, 4.75, 0.0)),
        ((0.3, 9.5, 22.0), (16.85, 4.75, 0.0)),
        ((15.0, 9.5, 0.25), (-9.5, 4.75, 10.875)),
        ((15.0, 9.5, 0.25), (9.5, 4.75, 10.875)),
        ((4.0, 6.8, 0.25), (0.0, 6.1, 10.875)),
        ((34.0, 4.0, 22.0), (0.0, 11.0, 0.0)),
        ((4.5, 9.0, 21.45), (-14.45, 4.5, 0.025)),
        ((0.9, 1.3, 3.8), (16.25, 0.65, -8.3)),
        ((0.9, 1.3, 2.5), (16.25, 0.65, -0.35)),
        ((0.9, 1.3, 3.8), (16.25, 0.65, 7.5)),
        ((2.5, 1.3, 0.9), (5.65, 0.65, 10.25)),
        ((3.8, 1.3, 0.9), (-6.5, 0.65, 10.25)),
        # Canopy posts.
        ((0.14, 2.8, 0.14), (-2.85, 1.4, 13.85)),
        ((0.14, 2.8, 0.14), (2.85, 1.4, 13.85)),
    ],
    "school_gate": [
        ((0.6, 1.8, 0.6), (-2.3, 0.9, 0.0)),     # left pillar (name plate, lamp)
        ((0.6, 1.8, 0.6), (2.3, 0.9, 0.0)),      # right pillar
        ((4.1, 1.45, 0.12), (4.72, 0.725, -0.5)),  # sliding gate, pushed open behind the fence
    ],
    "school_fence": [
        ((10.0, 2.0, 0.2), (0.0, 1.0, 0.0)),
    ],
}

# Under the canopy, just in front of the gym doors (model coordinates).
ENTRANCE_POINT = (0.0, 0.0, 12.0)

# Door leaves (school_gym_door_leaf): centre plane z, inside the doorway reveal
# (wall face z = 11.0, reveal back to z = 10.75); closed leaves span x -2..0 and 0..2.
DOOR_LEAF_Z = 10.9

JP_FONT = "/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf"
EN_FONTS = ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
            "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"]


def jp_font(size):
    return ImageFont.truetype(JP_FONT, size)


def en_font(size):
    for p in EN_FONTS:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return jp_font(size)


def text_c(d, xy_wh, text, f, fill, spacing=0):
    """Draw text centred in (x, y, w, h). spacing > 0 adds letter spacing (pixels)."""
    x, y, w, h = xy_wh
    if spacing:
        widths = [d.textbbox((0, 0), ch, font=f)[2] for ch in text]
        tw = sum(widths) + spacing * (len(text) - 1)
        l, t, r, b = d.textbbox((0, 0), text, font=f)
        cx = x + (w - tw) / 2
        cy = y + (h - (b - t)) / 2 - t
        for ch, cw in zip(text, widths):
            d.text((cx, cy), ch, font=f, fill=fill)
            cx += cw + spacing
        return
    l, t, r, b = d.textbbox((0, 0), text, font=f)
    d.text((x + (w - (r - l)) / 2 - l, y + (h - (b - t)) / 2 - t), text, font=f, fill=fill)


def fit_font(d, text, maker, max_w, max_h):
    s = int(max_h)
    while s > 6:
        f = maker(s)
        l, t, r, b = d.textbbox((0, 0), text, font=f)
        if r - l <= max_w and b - t <= max_h:
            return f
        s -= 1
    return maker(6)


# ---------------------------------------------------------------- geometry helpers


def mesh(verts, faces, uvs=None):
    m = trimesh.Trimesh(np.asarray(verts, float), np.asarray(faces, int), process=False)
    m.metadata["uv"] = np.zeros((len(verts), 2)) if uvs is None else np.asarray(uvs, float)
    return m


def quad(p0, p1, p2, p3, uv=((0, 0), (1, 0), (1, 1), (0, 1))):
    """Quad p0..p3 counter-clockwise seen from its front side."""
    return mesh([p0, p1, p2, p3], [(0, 1, 2), (0, 2, 3)], uv)


class Atlas:
    """Pixel rectangles (x0, y0, x1, y1, top-left origin) of an atlas image -> UVs."""

    def __init__(self, w, h):
        self.w, self.h = w, h

    def uv(self, rect, s, t):
        """s, t in 0..1 across the rect (t = 0 at its bottom edge)."""
        x0, y0, x1, y1 = rect
        return ((x0 + s * (x1 - x0)) / self.w, 1.0 - (y1 - t * (y1 - y0)) / self.h)

    def quad(self, rect, p0, p1, p2, p3, inset=1.5):
        x0, y0, x1, y1 = rect
        r = (x0 + inset, y0 + inset, x1 - inset, y1 - inset)
        return quad(p0, p1, p2, p3, uv=[self.uv(r, 0, 0), self.uv(r, 1, 0), self.uv(r, 1, 1), self.uv(r, 0, 1)])

    def point(self, m, rect):
        """Pin every UV of m to the centre of rect (a flat colour patch)."""
        u, v = self.uv(rect, 0.5, 0.5)
        m.metadata["uv"] = np.tile([u, v], (len(m.vertices), 1)).astype(float)
        return m


# box() face order: +Z, -Z, +X, -X, +Y, -Y (two triangles, four vertices each).
FACE = {"front": 0, "back": 1, "right": 2, "left": 3, "top": 4, "bottom": 5}


def box_split(size, center, faces):
    """Split a box into (mesh of the named faces with 0..1 UVs, mesh of the other faces)."""
    sx, sy, sz = size
    tiles = {0: (sx, sy), 1: (sx, sy), 2: (sz, sy), 3: (sz, sy), 4: (sx, sz), 5: (sx, sz)}
    b = box(size, center)
    want = [FACE[f] for f in faces]
    sel, rest = [], []
    for i in range(6):
        v = b.vertices[4 * i:4 * i + 4]
        uv = np.asarray(b.metadata["uv"][4 * i:4 * i + 4], float)
        uv = uv / np.array(tiles[i])  # box() used tile = 1 m: normalise to 0..1 over the face
        f = np.asarray(b.faces[2 * i:2 * i + 2]) - 4 * i
        (sel if i in want else rest).append(mesh(v, f, uv))
    return (merge(sel) if sel else None), (merge(rest) if rest else None)


def remap(m, atlas, rect, inset=1.5):
    x0, y0, x1, y1 = rect
    r = (x0 + inset, y0 + inset, x1 - inset, y1 - inset)
    uv = np.asarray(m.metadata["uv"], float)
    m.metadata["uv"] = np.array([atlas.uv(r, s, t) for s, t in uv])
    return m


def cyl(r, h, center=(0, 0, 0), n=8):
    """Closed cylinder along Y; center = middle of the bottom face (no UVs)."""
    cx, cy, cz = center
    v, f = [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        v.append((cx + r * math.sin(a), cy, cz + r * math.cos(a)))
        v.append((cx + r * math.sin(a), cy + h, cz + r * math.cos(a)))
    for i in range(n):
        a, b = 2 * i, 2 * ((i + 1) % n)
        f += [(a, b, b + 1), (a, b + 1, a + 1)]
    for i in range(1, n - 1):
        f.append((1, 2 * i + 1, 2 * (i + 1) + 1))
        f.append((0, 2 * (i + 1), 2 * i))
    m = mesh(v, f)
    m.fix_normals()
    return m


def solid(name, colour, meshes, metal=0.0, rough=0.7):
    return (name, with_material(merge(meshes), plain(name, colour, metal, rough)))


def night_material(name, base, emis, strength=1.0, rough=0.8, metal=0.0):
    return trimesh.visual.material.PBRMaterial(
        name=name, baseColorTexture=base.convert("RGB"), baseColorFactor=[1.0, 1.0, 1.0, 1.0],
        emissiveTexture=emis.convert("RGB"), emissiveFactor=[float(strength)] * 3,
        metallicFactor=metal, roughnessFactor=rough)


# ================================================================ gym

GW, GD, GH, RIDGE = 34.0, 22.0, 9.5, 13.0     # walls, eaves, ridge
HW, HD = GW / 2, GD / 2
DOOR_W, DOOR_H = 4.0, 2.7                     # open doorway x -2..2

WALL_T = 0.25                                 # visible wall thickness at the doorway
CANOPY = dict(w=6.0, depth=3.0, y0=2.8, y1=3.3)

BAY_L = GW / 11                               # 3.09 m window bays on the long sides (odd:
                                              # the doorway sits in the middle bay)
BAY_S = GD / 7                                # 3.14 m bays on the short sides

WALL = (226, 214, 184)
WALL_DARK = (205, 192, 162)
PLINTH = (128, 120, 108)
FRAME = (176, 180, 182)
DOOR_STEEL = (0.3, 0.37, 0.35)                # painted steel (sRGB 0..1), leaves + door frame


# ---------------------------------------------------------------- facade texture
# Two window bays x full wall height (0..9.5 m). Base = cream concrete, aluminium frames
# and glass; emission = lit windows only (black elsewhere).

FW, FH = 512, 1024


def _fx(m, bay=BAY_L * 2):
    return int(round(m / bay * FW))


def _fy(m):
    return int(round(FH - m / GH * FH))


def facade_texture(seed=7):
    rng = random.Random(seed)
    base = new_image(FW, FH, WALL)
    emis = new_image(FW, FH, (0, 0, 0))
    b, e = ImageDraw.Draw(base), ImageDraw.Draw(emis)
    # Faint board-mark noise on the concrete.
    px = base.load()
    for _ in range(9000):
        x, y = rng.randrange(FW), rng.randrange(FH)
        k = rng.randint(-7, 5)
        c = px[x, y]
        px[x, y] = tuple(max(0, min(255, v + k)) for v in c)
    # Horizontal formwork joints.
    for ym in np.arange(0.9, GH, 0.9):
        b.line([0, _fy(ym), FW, _fy(ym)], fill=(214, 202, 172), width=1)
    # Pilasters at the bay edges (columns), plinth, eave band, string course.
    for xm in (0.0, BAY_L, 2 * BAY_L):
        b.rectangle([_fx(xm) - 12, 0, _fx(xm) + 11, FH], fill=WALL_DARK)
        b.line([_fx(xm) - 12, 0, _fx(xm) - 12, FH], fill=(190, 178, 150), width=1)
        b.line([_fx(xm) + 11, 0, _fx(xm) + 11, FH], fill=(236, 226, 200), width=1)
    b.rectangle([0, _fy(0.5), FW, FH], fill=PLINTH)
    b.line([0, _fy(0.5), FW, _fy(0.5)], fill=(100, 94, 84), width=2)
    b.rectangle([0, 0, FW, _fy(9.15)], fill=(196, 184, 156))
    b.rectangle([0, _fy(2.15), FW, _fy(2.05)], fill=(200, 188, 160))
    b.line([0, _fy(2.05), FW, _fy(2.05)], fill=(150, 140, 118), width=2)
    b.rectangle([0, _fy(5.0), FW, _fy(4.9)], fill=(200, 188, 160))
    b.line([0, _fy(4.9), FW, _fy(4.9)], fill=(150, 140, 118), width=2)

    def window(x0, y0, x1, y1, cols, rows, lit_top, lit_bot, catwalk=False, curtain=None, transom=0.0):
        X0, X1, Y1, Y0 = _fx(x0), _fx(x1), _fy(y0), _fy(y1)  # Y0 = top row
        # frame + glass (base)
        b.rectangle([X0 - 4, Y0 - 4, X1 + 4, Y1 + 5], fill=FRAME)
        b.rectangle([X0 - 4, Y1 + 2, X1 + 4, Y1 + 6], fill=(150, 152, 150))  # sill
        b.rectangle([X0, Y0, X1, Y1], fill=(120, 116, 100))
        # emission: vertical gradient of warm-white light
        for y in range(Y0, Y1 + 1):
            t = (y - Y0) / max(1, Y1 - Y0)
            c = tuple(int(lit_top[i] * (1 - t) + lit_bot[i] * t) for i in range(3))
            e.line([X0, y, X1, y], fill=c)
            cb = tuple(int(v * 0.85) for v in c)
            b.line([X0, y, X1, y], fill=cb)
        if catwalk:
            # silhouette of the inside catwalk railing across the bottom of the window
            for yy in (y0 + 0.35, y0 + 0.95):
                Y = _fy(yy)
                for img_d in (b, e):
                    img_d.rectangle([X0, Y - 3, X1, Y + 2], fill=(60, 56, 50))
            for xx in np.arange(x0 + 0.15, x1, 0.55):
                for img_d in (b, e):
                    img_d.rectangle([_fx(xx) - 2, _fy(y0 + 0.95), _fx(xx) + 1, Y1], fill=(70, 64, 56))
            for img_d in (b, e):
                img_d.rectangle([X0, _fy(y0 + 0.2), X1, Y1], fill=(90, 80, 66))
        if curtain is not None:
            # a curtain drawn over part of the window: dimmer, cream, with folds
            cx0, cx1 = _fx(curtain[0]), _fx(curtain[1])
            for x in range(cx0, cx1):
                k = 0.78 + 0.12 * math.sin((x - cx0) * 0.55)
                e.line([x, Y0, x, Y1], fill=(int(200 * k), int(176 * k), int(130 * k)))
                b.line([x, Y0, x, Y1], fill=(int(214 * k), int(196 * k), int(160 * k)))
        # mullions / transoms
        for i in range(1, cols):
            x = X0 + (X1 - X0) * i // cols
            for img_d in (b, e):
                img_d.rectangle([x - 3, Y0, x + 3, Y1], fill=FRAME if img_d is b else (40, 40, 40))
        for i in range(1, rows):
            y = Y0 + (Y1 - Y0) * i // rows
            for img_d in (b, e):
                img_d.rectangle([X0, y - 3, X1, y + 3], fill=FRAME if img_d is b else (40, 40, 40))
        if transom:
            y = _fy(y1 - transom)
            for img_d in (b, e):
                img_d.rectangle([X0, y - 3, X1, y + 3], fill=FRAME if img_d is b else (40, 40, 40))

    warm_top, warm_bot = (255, 246, 222), (236, 208, 160)
    for k in range(2):
        ox = k * BAY_L
        # tall upper window (with the catwalk railing seen inside)
        window(ox + 0.45, 5.4, ox + BAY_L - 0.45, 8.85, 2, 1, warm_top, warm_bot, catwalk=True,
               curtain=None if k == 0 else (ox + 0.5, ox + 1.1), transom=0.85)
        # low ventilation window near the floor
        window(ox + 0.75, 0.65, ox + BAY_L - 0.75, 1.55, 2, 1, (236, 222, 190), (205, 180, 140))
    return base, emis


# ---------------------------------------------------------------- inside the hall
# The hall fills the building: inner walls 0.3 m inside the outer walls, a wooden floor
# with court lines, a flat ceiling at 9 m on steel beams, a catwalk along both long walls
# under the high windows, a stage with a closed dark curtain at the -X end, two
# ceiling-hung basketball goals, and the evacuation shelter laid out on the floor (blue
# mats with blankets and pillows in family spaces, low cardboard partitions, stacks of
# supply boxes). Everything inside is lit by its own emission (no real lights).

HALL = dict(x0=-(HW - 0.3), x1=HW - 0.3, z0=-(HD - 0.3), z1=HD - WALL_T, floor=0.03, ceil=9.0)
STAGE = dict(front=-12.2, prosc=-12.6, curtain=-13.0, top=1.0, open_z=7.0, open_y=6.2)
CATWALK = dict(y=5.25, depth=0.85, x0=STAGE["prosc"])
COURT_X = (STAGE["front"] + HALL["x1"]) / 2 + 0.0   # basketball court centre (x)
LAMP_Y = 8.2

# ---------------------------------------------------------------- hall texture (walls + floor)
HA = Atlas(1024, 1024)
H_WALL = (0, 0, 1024, 384)       # one window bay of the inner wall (BAY_L x 9 m), repeats in u
H_FLOOR = (0, 384, 1024, 1024)   # the whole floor, x -16.7..16.7, z -10.7..10.75


def _lamp_xz():
    xs = [-HW + (k + 0.5) * BAY_L for k in range(2, 11)]
    return [(x, z) for x in xs for z in (-6.3, 0.0, 6.3)]


def hall_texture(seed=11):
    rng = random.Random(seed)
    base = new_image(1024, 1024, (236, 230, 214))
    d = ImageDraw.Draw(base)
    # ---- wall bay: px/m across = 1024 / BAY_L, up = 384 / 9 m
    sx, sy = 1024 / BAY_L, 384 / HALL["ceil"]

    def wx(m):
        return int(round(m * sx))

    def wy(m):
        return int(round(384 - m * sy))

    CREAM, CREAM_D = (236, 230, 214), (222, 214, 196)
    d.rectangle([0, 0, 1023, 383], fill=CREAM)
    # pilasters at the bay edges (the band repeats, so half a pilaster at each end)
    for x0, x1 in ((0, wx(0.16)), (wx(BAY_L - 0.16), 1023)):
        d.rectangle([x0, 0, x1, 383], fill=CREAM_D)
    # wooden wainscot (0..2 m), vertical boards, cap rail, skirting
    WOOD_W = (190, 142, 88)
    d.rectangle([0, wy(2.0), 1023, 383], fill=WOOD_W)
    for x in range(0, 1024, 30):
        d.line([x, wy(2.0), x, 383], fill=(166, 120, 72), width=2)
        d.line([x + 1, wy(2.0), x + 1, 383], fill=(206, 160, 104))
    d.rectangle([0, wy(2.06), 1023, wy(1.97)], fill=(140, 98, 58))
    d.rectangle([0, wy(0.1), 1023, 383], fill=(118, 84, 52))
    # low ventilation window (same place as outside), dark at night
    gx0, gx1 = wx(0.75), wx(BAY_L - 0.75)
    d.rectangle([gx0 - 5, wy(1.55) - 3, gx1 + 5, wy(0.65) + 3], fill=(150, 154, 156))
    d.rectangle([gx0, wy(1.55), gx1, wy(0.65)], fill=(26, 32, 48))
    d.rectangle([(gx0 + gx1) // 2 - 3, wy(1.55), (gx0 + gx1) // 2 + 3, wy(0.65)], fill=(150, 154, 156))
    # high windows above the catwalk: night glass with frames, mullion, transom
    hx0, hx1 = wx(0.45), wx(BAY_L - 0.45)
    hy0, hy1 = wy(8.85), wy(5.4)
    d.rectangle([hx0 - 7, hy0 - 3, hx1 + 7, hy1 + 3], fill=(160, 164, 166))
    for y in range(hy0, hy1 + 1):
        t = (y - hy0) / max(1, hy1 - hy0)
        d.line([hx0, y, hx1, y], fill=(int(22 + 14 * t), int(28 + 16 * t), int(46 + 20 * t)))
    for x in (hx0 + (hx1 - hx0) // 2,):
        d.rectangle([x - 4, hy0, x + 4, hy1], fill=(160, 164, 166))
    ty = wy(8.85 - 0.85)
    d.rectangle([hx0, ty - 2, hx1, ty + 2], fill=(160, 164, 166))
    # faint reflections of the hall lights in the glass
    for x in (hx0 + 60, hx0 + (hx1 - hx0) // 2 + 70):
        d.line([x, hy0 + 30, x + 40, hy0 + 20], fill=(70, 78, 96), width=3)
    # ---- floor: varnished boards along x, ~30.7 px/m
    FX0, FZ0 = HALL["x0"], HALL["z0"]
    fw, fd = HALL["x1"] - FX0, HALL["z1"] - FZ0

    def fx(m):
        return int(round((m - FX0) / fw * 1023))

    def fz(m):
        return 384 + int(round((m - FZ0) / fd * 639))

    WOOD = (206, 160, 104)
    d.rectangle([0, 384, 1023, 1023], fill=WOOD)
    y = 384
    while y < 1024:
        k = rng.randint(-10, 8)
        col = tuple(max(0, min(255, c + k)) for c in WOOD)
        d.rectangle([0, y, 1023, y + 2], fill=col)
        x = rng.randrange(0, 60)
        while x < 1024:
            d.line([x, y, x, y + 2], fill=(176, 130, 80))
            x += rng.randrange(40, 90)
        d.line([0, y + 3, 1023, y + 3], fill=(184, 138, 86))
        y += 4

    def line(p, q, col, w=2):
        d.line([fx(p[0]), fz(p[1]), fx(q[0]), fz(q[1])], fill=col, width=w)

    def rect(x0, z0, x1, z1, col, w=2):
        d.rectangle([fx(x0), fz(z0), fx(x1), fz(z1)], outline=col, width=w)

    def arc(cx, cz, r, a0, a1, col, w=2):
        d.arc([fx(cx - r), fz(cz - r), fx(cx + r), fz(cz + r)], a0, a1, fill=col, width=w)

    # volleyball (orange) and badminton (green) under the basketball court (white)
    OR, GR, WH, RED = (232, 120, 40), (60, 150, 90), (250, 248, 240), (200, 60, 50)
    cx = COURT_X
    rect(cx - 9, -4.5, cx + 9, 4.5, OR)
    line((cx, -4.5), (cx, 4.5), OR)
    for s in (-1, 1):
        line((cx + s * 3, -4.5), (cx + s * 3, 4.5), OR)
    for bxc in (cx - 7.5, cx + 7.5):
        rect(bxc - 3.05, -6.7, bxc + 3.05, 6.7, GR)
        line((bxc - 3.05, 0), (bxc + 3.05, 0), GR)
    # basketball: 28 x 15 court, centre circle, keys, free-throw circles, three-point lines
    rect(cx - 14, -7.5, cx + 14, 7.5, WH, 3)
    line((cx, -7.5), (cx, 7.5), WH, 3)
    arc(cx, 0, 1.8, 0, 360, WH, 3)
    d.ellipse([fx(cx - 1.75), fz(-1.75), fx(cx + 1.75), fz(1.75)], fill=(180, 60, 50))
    for s in (-1, 1):
        bl = cx + s * 14
        ft = bl - s * 5.8
        d.rectangle([fx(min(bl, ft)), fz(-2.45), fx(max(bl, ft)), fz(2.45)], fill=(176, 70, 52))
        rect(min(bl, ft), -2.45, max(bl, ft), 2.45, WH, 3)
        arc(ft, 0, 1.8, 0, 360, WH, 3)
        hoop = bl - s * 1.575
        a0, a1 = (90 + 12.5, 270 - 12.5) if s > 0 else (-90 + 12.5, 90 - 12.5)
        arc(hoop, 0, 6.75, a0, a1, WH, 3)
        line((bl, -6.6), (hoop - s * 0.0, -6.6), WH, 3)
        line((bl, 6.6), (hoop, 6.6), WH, 3)
    # outer red border line
    rect(FX0 + 0.6, FZ0 + 0.6, HALL["x1"] - 0.6, HALL["z1"] - 0.6, RED, 2)

    emis = Image.new("RGB", (1024, 1024))
    bp, ep = base.load(), emis.load()
    # walls: evenly lit, a little dimmer towards the ceiling
    for y in range(384):
        h = (384 - y) / sy
        k = 0.95 - 0.12 * (h / HALL["ceil"])
        for x in range(1024):
            c = bp[x, y]
            ep[x, y] = (int(c[0] * k), int(c[1] * k), int(c[2] * k))
    # floor: soft pools of light under the ceiling lamps
    lamps = _lamp_xz()
    for y in range(384, 1024):
        z = FZ0 + (y - 384) / 639 * fd
        for x in range(0, 1024):
            xm = FX0 + x / 1023 * fw
            k = 0.78
            for lx, lz in lamps:
                dx, dz = xm - lx, z - lz
                if abs(dx) < 4 and abs(dz) < 4:
                    k += 0.16 * math.exp(-(dx * dx + dz * dz) / 5.0)
            k = min(k, 1.0)
            c = bp[x, y]
            ep[x, y] = (int(c[0] * k), int(c[1] * k), int(c[2] * k))
    return base, emis


# ---------------------------------------------------------------- interior + canopy atlas

IA = Atlas(1024, 1024)
R_CURTAIN = (0, 0, 512, 256)     # stage curtain (closed), 14 x 5.2 m
R_STAGEF = (0, 256, 512, 384)    # stage front: wooden panels
R_BOARD = (0, 384, 256, 512)     # basketball backboard face
R_NET = (256, 384, 320, 448)     # basketball net
R_STACK = (320, 384, 512, 512)   # side of a stack of cardboard boxes (3 x 3 boxes)
R_MATS = (512, 0, 1024, 512)     # 8 mat tops (0.9 x 1.8 m), 128 x 256 px each
R_CEIL = (512, 512, 768, 768)    # one ceiling bay (BAY_L x 21.45 m)
R_CARD = (768, 512, 1024, 768)   # cardboard partition
R_POOL = (512, 768, 768, 1024)   # canopy floor slab: concrete + light pool
R_SOFFIT = (768, 768, 1024, 960)  # canopy underside lit by the lamp
R_LAMP = (768, 960, 1024, 1024)  # lamp diffuser

# flat colour swatches (32 x 32 px cells in 0..512 x 512..1024)
SWATCH = {
    "steel": (104, 112, 124), "steel_d": (78, 84, 96),
    "rail": (170, 172, 172), "catwalk": (196, 190, 178), "catwalk_d": (160, 154, 144),
    "prosc": (232, 224, 204), "prosc_d": (206, 198, 178),
    "stage": (178, 132, 82), "stage_d": (150, 108, 66),
    "mat_side": (30, 62, 132), "pillow": (246, 246, 244), "pillow_d": (214, 214, 212),
    "card": (204, 168, 118), "card_d": (176, 140, 94),
    "rim": (236, 104, 34), "board_edge": (238, 238, 236),
    "lamp_side": (176, 180, 186), "frame": (70, 84, 82),
    "bag0": (58, 62, 74), "bag1": (164, 58, 52), "bag2": (44, 112, 96), "bag3": (196, 156, 60),
    "bl0": (138, 140, 156), "bl0_d": (112, 114, 128),
    "bl1": (196, 118, 98), "bl1_d": (166, 96, 80),
    "bl2": (108, 150, 118), "bl2_d": (88, 124, 96),
    "bl3": (214, 202, 168), "bl3_d": (184, 172, 140),
    "bl4": (118, 128, 190), "bl4_d": (96, 104, 160),
}
BLANKETS = [SWATCH[k] for k in ("bl0", "bl1", "bl2", "bl3", "bl4")]


def sw(name):
    i = list(SWATCH).index(name)
    c, r = i % 16, i // 16
    return (c * 32, 512 + r * 32, c * 32 + 32, 512 + r * 32 + 32)


def mat_rect(i):
    """Mat top i (0..7): 0..3 pillow end towards +z, 4..7 the same mats turned round."""
    c, r = i % 4, i // 4
    return (512 + c * 128, r * 256, 512 + c * 128 + 128, r * 256 + 256)


def interior_texture(seed=3):
    rng = random.Random(seed)
    img = new_image(1024, 1024, (240, 238, 232))
    d = ImageDraw.Draw(img)

    # ---- curtain: deep maroon velvet with folds, valance along the top
    x0, y0, x1, y1 = R_CURTAIN
    for x in range(x0, x1):
        k = 0.72 + 0.28 * (0.5 + 0.5 * math.sin((x - x0) * 0.42)) ** 1.5
        if abs(x - (x0 + x1) // 2) < 2:
            k = 0.45                                       # the closed centre seam
        d.line([x, y0 + 26, x, y1], fill=(int(104 * k), int(26 * k), int(38 * k)))
    for x in range(x0, x1):
        k = 0.7 + 0.3 * (0.5 + 0.5 * math.sin((x - x0) * 0.25)) ** 2
        d.line([x, y0, x, y0 + 25], fill=(int(86 * k), int(20 * k), int(30 * k)))
    d.line([x0, y0 + 25, x1, y0 + 25], fill=(60, 14, 22), width=2)
    # ---- stage front: wooden panels with a dark skirting
    x0, y0, x1, y1 = R_STAGEF
    d.rectangle([x0, y0, x1 - 1, y1 - 1], fill=(180, 132, 80))
    for i in range(16):
        px0 = x0 + i * 32
        d.rectangle([px0 + 3, y0 + 14, px0 + 29, y1 - 18], outline=(150, 106, 62), width=2)
    d.rectangle([x0, y0, x1 - 1, y0 + 8], fill=(150, 106, 62))
    d.rectangle([x0, y1 - 12, x1 - 1, y1 - 1], fill=(96, 68, 42))
    # ---- backboard: white, black border, red target square
    x0, y0, x1, y1 = R_BOARD
    d.rectangle([x0, y0, x1 - 1, y1 - 1], fill=(244, 244, 242))
    d.rectangle([x0 + 3, y0 + 3, x1 - 4, y1 - 4], outline=(30, 30, 30), width=5)
    d.rectangle([x0 + 92, y0 + 62, x0 + 164, y0 + 116], outline=(214, 70, 40), width=5)
    # ---- net: white diamond mesh on a dark ground
    x0, y0, x1, y1 = R_NET
    d.rectangle([x0, y0, x1 - 1, y1 - 1], fill=(200, 190, 180))
    for i in range(-8, 9):
        d.line([x0 + i * 8, y0, x0 + i * 8 + 64, y1], fill=(250, 250, 250), width=2)
        d.line([x0 + i * 8 + 64, y0, x0 + i * 8, y1], fill=(250, 250, 250), width=2)
    # ---- stack of cardboard boxes (3 x 3), tape across each lid seam
    x0, y0, x1, y1 = R_STACK
    w, h = (x1 - x0) / 3, (y1 - y0) / 3
    for i in range(3):
        for j in range(3):
            k = rng.randint(-10, 8)
            col = (204 + k, 166 + k, 114 + k)
            bx0, by0 = int(x0 + i * w), int(y0 + j * h)
            d.rectangle([bx0, by0, int(bx0 + w) - 1, int(by0 + h) - 1], fill=col, outline=(150, 116, 74), width=2)
            d.rectangle([bx0 + 2, by0 + 2, int(bx0 + w) - 3, by0 + 7], fill=(186, 150, 100))
            d.line([int(bx0 + w / 2), by0 + 2, int(bx0 + w / 2), by0 + 10], fill=(170, 136, 90), width=3)
    # ---- mats: blue mat with a darker border, blanket over most of it (pillow is 3D)
    for i in range(4):
        x0, y0, x1, y1 = mat_rect(i)
        d.rectangle([x0, y0, x1 - 1, y1 - 1], fill=(44, 92, 176))
        d.rectangle([x0 + 2, y0 + 2, x1 - 3, y1 - 3], outline=(30, 62, 132), width=4)
        for yy in range(y0 + 40, y1, 40):
            d.line([x0 + 6, yy, x1 - 7, yy], fill=(38, 80, 158), width=2)
        if i < 3:
            col = BLANKETS[(i * 2) % 5]
            dk = tuple(int(c * 0.82) for c in col)
            by0 = y0 + 70 + rng.randint(-8, 8)
            d.rectangle([x0 + 8, by0, x1 - 9, y1 - 12], fill=col)
            d.rectangle([x0 + 8, by0, x1 - 9, by0 + 14], fill=tuple(min(255, int(c * 1.08)) for c in col))
            d.line([x0 + 8, by0 + 15, x1 - 9, by0 + 15], fill=dk, width=3)
            for _ in range(3):
                yy = rng.randrange(by0 + 30, y1 - 20)
                d.line([x0 + 14, yy, x1 - 16, yy + rng.randint(-10, 10)], fill=dk, width=2)
        # the same mat turned round (pillow end towards -z)
        tile = img.crop((x0, y0, x1, y1)).rotate(180)
        img.paste(tile, mat_rect(i + 4)[:2])
    # ---- ceiling bay: wood-wool cement boards on a grid
    x0, y0, x1, y1 = R_CEIL
    d.rectangle([x0, y0, x1 - 1, y1 - 1], fill=(206, 200, 186))
    for yy in range(y0, y1, 11):
        d.line([x0, yy, x1, yy], fill=(184, 178, 164))
    for xx in (x0 + 86, x0 + 170):
        d.line([xx, y0, xx, y1], fill=(184, 178, 164))
    for _ in range(900):
        px_, py_ = rng.randrange(x0, x1), rng.randrange(y0, y1)
        d.point((px_, py_), fill=(190, 184, 170))
    # ---- cardboard partition
    d.rectangle([768, 512, 1023, 767], fill=(198, 160, 110))
    d.line([896, 512, 896, 767], fill=(160, 124, 80), width=3)
    d.rectangle([768, 512, 1023, 522], fill=(176, 140, 92))
    # ---- swatches
    for name, col in SWATCH.items():
        d.rectangle(sw(name), fill=col)

    base = img.copy()
    emis = img.copy()
    bd, ed = ImageDraw.Draw(base), ImageDraw.Draw(emis)
    # ceiling a little dimmer than what is under the lamps
    ec = Image.eval(img.crop(R_CEIL), lambda v: int(v * 0.82))
    emis.paste(ec, R_CEIL[:2])
    # ---- concrete slab under the canopy: base grey, emission = soft pool of light
    bd.rectangle(R_POOL, fill=(150, 148, 142))
    ed.rectangle(R_POOL, fill=(0, 0, 0))
    pool = Image.new("RGB", (256, 256))
    pp = pool.load()
    for y in range(256):
        for x in range(256):
            # slab: x across (-3.3..3.3), y = 0 at the front edge (z 12.3) .. 255 at the wall
            u = (x - 128) / 128.0
            v = (255 - y) / 255.0                # 0 at wall ... 1 at the front edge
            k = math.exp(-((u / 0.85) ** 2) - ((v - 0.45) / 0.55) ** 2) * 0.75
            k += math.exp(-((u / 0.55) ** 2) - (v / 0.25) ** 2) * 0.45  # spill from the doorway
            k = min(k, 1.0)
            pp[x, y] = (int(150 * k), int(140 * k), int(118 * k))
    emis.paste(pool, R_POOL[:2])
    gr = Image.new("RGB", (256, 192))
    gp = gr.load()
    for y in range(192):
        for x in range(256):
            u = (x - 128) / 128.0
            v = (y - 96) / 96.0
            k = math.exp(-(u * u) / 0.55 - (v * v) / 0.7)
            gp[x, y] = (int(118 * k), int(112 * k), int(96 * k))
    emis.paste(gr, R_SOFFIT[:2])
    bd.rectangle(R_SOFFIT, fill=(190, 188, 182))
    bd.rectangle(R_LAMP, fill=(255, 250, 236))
    ed.rectangle(R_LAMP, fill=(255, 246, 222))
    return base, emis

def roof_texture():
    """Standing-seam metal roof, dark green; one tile = 0.5 m across x 1 m down the slope."""
    img = new_image(64, 64, (52, 84, 70))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 5, 63], fill=(76, 112, 96))
    d.rectangle([6, 0, 8, 63], fill=(36, 60, 50))
    return img


# ---------------------------------------------------------------- hall geometry helpers

_FACE_NAMES = ["front", "back", "right", "left", "top", "bottom"]


def tbox(size, center, look, skip=("bottom",), atlas=None, inset=2.0):
    """Box whose faces take a rect of the interior atlas each.

    look: {face name or "side": rect}; a 32 px swatch rect pins the face to a flat colour,
    any other rect is stretched over the face. Faces in skip are left out.
    """
    atlas = atlas or IA
    sx, sy, sz = size
    tiles = {0: (sx, sy), 1: (sx, sy), 2: (sz, sy), 3: (sz, sy), 4: (sx, sz), 5: (sx, sz)}
    b = box(size, center)
    out = []
    for i, fname in enumerate(_FACE_NAMES):
        if fname in skip:
            continue
        rect = look.get(fname, look.get("side"))
        v = b.vertices[4 * i:4 * i + 4]
        uv = np.asarray(b.metadata["uv"][4 * i:4 * i + 4], float) / np.array(tiles[i])
        f = np.asarray(b.faces[2 * i:2 * i + 2]) - 4 * i
        m = mesh(v, f, uv)
        if rect[2] - rect[0] <= 32 and rect[3] - rect[1] <= 32:
            atlas.point(m, rect)
        else:
            remap(m, atlas, rect, inset=inset)
        out.append(m)
    return merge(out)


def beam(p, q, w, h, look, skip=()):
    """tbox of cross-section w x h running from point p to point q."""
    p, q = np.asarray(p, float), np.asarray(q, float)
    dvec = q - p
    L = float(np.linalg.norm(dvec))
    dz = dvec / L
    up = np.array([0.0, 1.0, 0.0]) if abs(dz[1]) < 0.95 else np.array([1.0, 0.0, 0.0])
    dx = np.cross(up, dz)
    dx /= np.linalg.norm(dx)
    dy = np.cross(dz, dx)
    m = tbox((w, h, L), (0, 0, 0), look, skip=skip)
    R = np.c_[dx, dy, dz]
    m.vertices = m.vertices @ R.T + (p + q) / 2
    return m


def hall_quad(p0, p1, p2, p3, u0, u1, y0, y1):
    """Inner wall quad (counter-clockwise from inside), u in window bays, y in metres."""
    r = (H_WALL[0], H_WALL[1] + 2, H_WALL[2], H_WALL[3] - 2)
    v0 = HA.uv(r, 0, y0 / HALL["ceil"])[1]
    v1 = HA.uv(r, 0, y1 / HALL["ceil"])[1]
    return quad(p0, p1, p2, p3, uv=[(u0, v0), (u1, v0), (u1, v1), (u0, v1)])


def build_hall():
    """(hall-material meshes, interior-atlas meshes) for the inside of the gym."""
    rng = random.Random(5)
    X0, X1, Z0, Z1 = HALL["x0"], HALL["x1"], HALL["z0"], HALL["z1"]
    FY, CY = HALL["floor"], HALL["ceil"]
    hall, ia = [], []

    # ---- floor, walls (the stage end wall hides behind the proscenium)
    hall.append(HA.quad(H_FLOOR, (X0, FY, Z1), (X1, FY, Z1), (X1, FY, Z0), (X0, FY, Z0), inset=1.0))
    ub = lambda x: (x + HW) / BAY_L          # noqa: E731  back wall: bays from x = -17
    uf = lambda x: (HW - x) / BAY_L          # noqa: E731  front wall, seen from inside
    hall.append(hall_quad((X0, 0, Z0), (X1, 0, Z0), (X1, CY, Z0), (X0, CY, Z0), ub(X0), ub(X1), 0, CY))
    dw = DOOR_W / 2
    for xa, xb, ya in ((X0, -dw, 0.0), (dw, X1, 0.0), (-dw, dw, DOOR_H)):
        hall.append(hall_quad((xb, ya, Z1), (xa, ya, Z1), (xa, CY, Z1), (xb, CY, Z1), uf(xb), uf(xa), ya, CY))
    us = lambda z: (z + HD) / BAY_S          # noqa: E731
    hall.append(hall_quad((X1, 0, Z0), (X1, 0, Z1), (X1, CY, Z1), (X1, CY, Z0), us(Z0), us(Z1), 0, CY))

    # ---- ceiling bays + steel beams + hanging lamps
    xs = [X0] + [-HW + k * BAY_L for k in range(1, 11)] + [X1]
    for xa, xb in zip(xs[:-1], xs[1:]):
        if xb <= STAGE["prosc"]:
            continue
        xa = max(xa, STAGE["prosc"])
        ia.append(IA.quad(R_CEIL, (xa, CY, Z0), (xb, CY, Z0), (xb, CY, Z1), (xa, CY, Z1)))
    steel = {"side": sw("steel"), "bottom": sw("steel_d")}
    for x in xs[1:-1]:
        if x > STAGE["prosc"]:
            ia.append(tbox((0.24, 0.55, Z1 - Z0), (x, CY - 0.275, (Z0 + Z1) / 2), steel, skip=("top", "front", "back")))
    for lx, lz in _lamp_xz():
        ia.append(tbox((0.7, 0.16, 0.7), (lx, LAMP_Y, lz), {"side": sw("lamp_side"), "bottom": R_LAMP}, skip=("top",)))
        ia.append(tbox((0.04, CY - LAMP_Y - 0.08, 0.04), (lx, (CY + LAMP_Y + 0.08) / 2, lz), {"side": sw("steel")},
                       skip=("top", "bottom")))

    # ---- catwalks along both long walls, under the high windows
    cw = {"top": sw("catwalk"), "side": sw("catwalk_d"), "bottom": sw("catwalk_d")}
    rail = {"side": sw("rail")}
    cx0 = CATWALK["x0"]
    for sz, zw in ((-1, Z0), (1, Z1)):
        ze = zw - sz * CATWALK["depth"]
        ia.append(tbox((X1 - cx0, 0.22, CATWALK["depth"]), ((cx0 + X1) / 2, CATWALK["y"] - 0.11, (zw + ze) / 2), cw,
                       skip=("left", "right", "back" if sz < 0 else "front")))
        for yy in (CATWALK["y"] + 0.5, CATWALK["y"] + 1.05):
            ia.append(tbox((X1 - cx0, 0.05, 0.05), ((cx0 + X1) / 2, yy, ze - sz * 0.03), rail, skip=("left", "right")))
        for x in xs[1:-1] + [X1 - 0.05]:
            if x > cx0:
                ia.append(tbox((0.05, 1.05, 0.05), (x, CATWALK["y"] + 0.53, ze - sz * 0.03), rail, skip=("top", "bottom")))

    # ---- stage: wooden front, proscenium wall, closed curtain
    sf, pr, cu, st = STAGE["front"], STAGE["prosc"], STAGE["curtain"], STAGE["top"]
    oz, oy = STAGE["open_z"], STAGE["open_y"]
    ia.append(IA.quad(R_STAGEF, (sf, 0, Z1), (sf, 0, Z0), (sf, st, Z0), (sf, st, Z1)))
    stg = IA.point(quad((cu, st, Z1), (sf, st, Z1), (sf, st, Z0), (cu, st, Z0)), sw("stage"))
    ia.append(stg)
    ia.append(tbox((0.06, 0.04, Z1 - Z0), (sf + 0.02, st + 0.02, (Z0 + Z1) / 2), {"side": sw("stage_d")},
                   skip=("bottom", "front", "back")))
    pros = []
    for za, zb, ya, yb in ((Z0, -oz, st, CY), (oz, Z1, st, CY), (-oz, oz, oy, CY)):
        pros.append(quad((pr, ya, zb), (pr, ya, za), (pr, yb, za), (pr, yb, zb)))
    for m in pros:
        ia.append(IA.point(m, sw("prosc")))
    ia.append(IA.point(quad((cu, st, -oz), (pr, st, -oz), (pr, oy, -oz), (cu, oy, -oz)), sw("prosc_d")))
    ia.append(IA.point(quad((pr, st, oz), (cu, st, oz), (cu, oy, oz), (pr, oy, oz)), sw("prosc_d")))
    ia.append(IA.point(quad((cu, oy, -oz), (pr, oy, -oz), (pr, oy, oz), (cu, oy, oz)), sw("prosc_d")))
    ia.append(IA.quad(R_CURTAIN, (cu, st, oz), (cu, st, -oz), (cu, oy, -oz), (cu, oy, oz)))
    # wooden frame around the stage opening
    wood = {"side": sw("stage_d")}
    ia.append(tbox((0.06, 0.25, 2 * oz + 0.5), (pr + 0.03, oy + 0.125, 0), wood, skip=("left", "bottom")))
    for s in (-1, 1):
        ia.append(tbox((0.06, oy - st, 0.25), (pr + 0.03, (oy + st) / 2, s * (oz + 0.125)), wood, skip=("left", "top", "bottom")))

    # ---- basketball goals hung from the ceiling over each end line
    def goal(xb, s):
        """Backboard plane at x = xb, facing the court (s = +1: towards +x)."""
        ia.append(tbox((0.05, 1.05, 1.8), (xb, 3.425, 0.0),
                       {"side": sw("board_edge"), "right": R_BOARD, "left": R_BOARD}, skip=()))
        rim = {"side": sw("rim")}
        rc = xb + s * (0.15 + 0.23)
        for a, b in (((rc - 0.23, -0.23), (rc + 0.23, -0.23)), ((rc - 0.23, 0.23), (rc + 0.23, 0.23)),
                     ((rc - 0.23, -0.23), (rc - 0.23, 0.23)), ((rc + 0.23, -0.23), (rc + 0.23, 0.23))):
            ia.append(beam((a[0], 3.05, a[1]), (b[0], 3.05, b[1]), 0.03, 0.03, rim))
        ia.append(beam((xb, 3.05, 0), (rc - s * 0.23, 3.05, 0), 0.08, 0.06, rim))
        n, r0, r1, y0, y1 = 6, 0.22, 0.14, 3.04, 2.62
        for i in range(n):
            a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            p = lambda a, r, y: (rc + r * math.cos(a), y, r * math.sin(a))  # noqa: E731
            ia.append(IA.quad(R_NET, p(a1, r1, y1), p(a0, r1, y1), p(a0, r0, y0), p(a1, r0, y0), inset=1))
            ia.append(IA.quad(R_NET, p(a0, r1, y1), p(a1, r1, y1), p(a1, r0, y0), p(a0, r0, y0), inset=1))
        fr = {"side": sw("steel")}
        xf = xb - s * 0.12
        for zz in (-0.55, 0.55):
            ia.append(beam((xf, 3.9, zz), (xf, CY - 0.5, zz), 0.1, 0.1, fr))
            ia.append(beam((xf, 4.6, zz), (xf + s * 2.6, CY - 0.5, zz), 0.08, 0.08, fr))
        ia.append(beam((xf, 3.95, -0.7), (xf, 3.95, 0.7), 0.1, 0.1, fr))

    goal(COURT_X + 14 - 1.2, -1)
    goal(COURT_X - 14 + 1.2, 1)

    # ---- inside face of the doorway: steel frame
    fr = {"side": sw("frame")}
    for s in (-1, 1):
        ia.append(tbox((0.08, DOOR_H + 0.08, 0.04), (s * (dw + 0.04), (DOOR_H + 0.08) / 2, Z1 - 0.02), fr, skip=("bottom", "front")))
    ia.append(tbox((DOOR_W + 0.16, 0.08, 0.04), (0, DOOR_H + 0.04, Z1 - 0.02), fr, skip=("front",)))

    # ---- evacuation shelter: family spaces of 2.3 x 2.3 m in pairs of rows, centre aisle
    # from the doors, open space just inside the doors
    blk = 2.3
    cols = [-10.25, -7.75, -5.25, -2.75, 2.75, 5.25, 7.75, 10.25, 12.75]
    rows = [(-9.25, -6.85), (-3.15, -0.75), (2.95, 5.35)]
    card = R_CARD
    pil = {"side": sw("pillow_d"), "top": sw("pillow")}

    def partition(size, c):
        cb = box(size, c)
        cb.metadata["uv"] = np.asarray(cb.metadata["uv"]) / np.array([2.4, 1.25])
        keep = [i for i in range(6) if i != 5]
        v = np.vstack([cb.vertices[4 * i:4 * i + 4] for i in keep])
        uv = np.vstack([cb.metadata["uv"][4 * i:4 * i + 4] for i in keep])
        f = np.vstack([np.asarray(cb.faces[2 * i:2 * i + 2]) - 4 * i + 4 * k for k, i in enumerate(keep)])
        return remap(mesh(v, f, uv), IA, card, inset=4)

    PH = 0.9
    for pair in rows:
        for ri, cz in enumerate(pair):
            head = 1 if ri == 0 else -1              # pillows towards the shared partition
            for cx in cols:
                if rng.random() < 0.1:
                    continue
                n = 2 if rng.random() < 0.75 else 1
                offs = (-0.5, 0.5) if n == 2 else (rng.choice((-0.5, 0.5)),)
                for ox in offs:
                    mx, mz = cx + ox + rng.uniform(-0.04, 0.04), cz + rng.uniform(-0.08, 0.08)
                    mi = rng.randrange(4) + (0 if head > 0 else 4)
                    ia.append(tbox((0.9, 0.05, 1.8), (mx, FY + 0.025, mz), {"top": mat_rect(mi), "side": sw("mat_side")}))
                    if rng.random() < 0.85:
                        ia.append(tbox((0.55, 0.11, 0.34), (mx + rng.uniform(-0.05, 0.05), FY + 0.1, mz + head * 0.68), pil))
                    if mi % 4 == 3 or rng.random() < 0.2:
                        k = rng.randrange(5)
                        bl = {"top": sw("bl%d" % k), "side": sw("bl%d_d" % k)}
                        ia.append(tbox((0.7, 0.14, 0.45), (mx, FY + 0.12, mz - head * 0.55), bl))
                if rng.random() < 0.45:
                    bag = {"side": sw("bag%d" % rng.randrange(4))}
                    bx_ = cx + rng.choice((-1, 1)) * 0.95
                    ia.append(tbox((0.3, 0.38, 0.22), (bx_, FY + 0.19, cz + rng.uniform(-0.6, 0.6)), bag))
                # partitions: along the back of the family space and between neighbours
                if ri == 0 and rng.random() < 0.8:
                    ia.append(partition((blk, PH, 0.03), (cx, FY + PH / 2, (pair[0] + pair[1]) / 2)))
                if cx not in (-2.75, 12.75) and rng.random() < 0.5:
                    ia.append(partition((0.03, PH, blk), (cx + 1.25, FY + PH / 2, cz)))

    # ---- supplies: stacks of cardboard boxes along the far end wall and by the doors
    stack = {"side": R_STACK, "top": sw("card")}
    for z, h in ((-9.6, 1.3), (-8.3, 0.9), (-7.0, 1.3), (-1.0, 1.3), (0.3, 0.9), (6.2, 1.3), (7.5, 1.3), (8.8, 0.9)):
        ia.append(tbox((0.85, h, 1.2), (X1 - 0.45, FY + h / 2, z), stack))
    for x, h in ((5.0, 1.3), (6.3, 0.9), (-5.2, 1.3), (-6.5, 1.3), (-7.8, 0.9)):
        ia.append(tbox((1.2, h, 0.85), (x, FY + h / 2, Z1 - 0.5), stack))
    return hall, ia

def make_gym():
    parts = []
    fbase, femis = facade_texture()
    facade = night_material("Facade", fbase, femis, rough=0.85)
    ibase, iemis = interior_texture()
    inter = night_material("Interior", ibase, iemis, rough=0.6)
    roofm = textured("Roof", roof_texture(), metal=0.35, rough=0.55)

    # ---- walls (facade texture: u = metres / two bays, v = height / 9.5 m)
    walls = []

    def wall_front(xa, xb, ya, yb):
        uv = [((x + HW) / (2 * BAY_L), y / GH) for x, y in ((xa, ya), (xb, ya), (xb, yb), (xa, yb))]
        walls.append(quad((xa, ya, HD), (xb, ya, HD), (xb, yb, HD), (xa, yb, HD), uv))

    dw = DOOR_W / 2
    wall_front(-HW, -dw, 0, GH)
    wall_front(dw, HW, 0, GH)
    wall_front(-dw, dw, DOOR_H, GH)
    # back (seen from -Z: u runs from x = +17 to -17)
    uvb = [(0, 0), (GW / (2 * BAY_L), 0), (GW / (2 * BAY_L), 1), (0, 1)]
    walls.append(quad((HW, 0, -HD), (-HW, 0, -HD), (-HW, GH, -HD), (HW, GH, -HD), uvb))
    # sides (+X seen from +X: u runs from z = +11 to -11)
    us = GD / (2 * BAY_S)
    walls.append(quad((HW, 0, HD), (HW, 0, -HD), (HW, GH, -HD), (HW, GH, HD), [(0, 0), (us, 0), (us, 1), (0, 1)]))
    walls.append(quad((-HW, 0, -HD), (-HW, 0, HD), (-HW, GH, HD), (-HW, GH, -HD), [(0, 0), (us, 0), (us, 1), (0, 1)]))
    # gables: map onto a plain stretch of wall between the window rows
    g_uv = lambda z, y: (0.13 + (z + HD) / GD * 0.08, (3.0 + (y - GH) / (RIDGE - GH) * 1.2) / GH)  # noqa: E731
    for sx in (1, -1):
        pts = [(sx * HW, GH, sx * HD), (sx * HW, GH, -sx * HD), (sx * HW, RIDGE, 0)]
        walls.append(mesh(pts, [(0, 1, 2)], [g_uv(p[2], p[1]) for p in pts]))
    parts.append(("Facade", with_material(merge(walls), facade)))

    # ---- roof: two slabs + ridge cap, overhang 0.6 m
    ov = 0.6
    slope = (RIDGE - GH) / HD
    rx = HW + ov
    eave_y = GH - ov * slope
    th = 0.18
    roofs = []
    for sz in (1, -1):
        top = [(-rx, RIDGE + th * 0.5, 0), (rx, RIDGE + th * 0.5, 0),
               (-rx, eave_y + th * 0.5, sz * (HD + ov)), (rx, eave_y + th * 0.5, sz * (HD + ov))]
        pts = top + [(x, y - th, z) for x, y, z in top]
        hull = trimesh.convex.convex_hull(np.array(pts))
        v = np.asarray(hull.vertices)
        uv = np.c_[v[:, 0] / 0.5, (RIDGE - v[:, 1]) / slope / 1.0 + np.abs(v[:, 2])]
        roofs.append(mesh(v, hull.faces, uv))
    parts.append(("Roof", with_material(merge(roofs), roofm)))

    plain_bits = {"trim": [], "pipe": [], "door": [], "post": [], "dark": []}
    plain_bits["trim"].append(box((2 * rx + 0.04, 0.16, 0.4), (0, RIDGE + th * 0.5 + 0.02, 0)))  # ridge cap
    # gutters + downpipes
    for sz in (1, -1):
        plain_bits["pipe"].append(box((2 * rx - 0.2, 0.16, 0.16), (0, eave_y - th * 0.5 - 0.06, sz * (HD + ov - 0.1))))
        for x in (-HW + 0.35, -2.5 * BAY_L, 2.5 * BAY_L, HW - 0.35):  # corners + pilasters
            z = sz * (HD + 0.08)
            plain_bits["pipe"].append(box((0.1, eave_y - 0.4, 0.1), (x, (eave_y - 0.4) / 2 + 0.05, z)))
            plain_bits["pipe"].append(box((0.1, 0.1, ov - 0.1), (x, eave_y - 0.4, sz * (HD + 0.08 + (ov - 0.18) / 2))))
            plain_bits["pipe"].append(box((0.24, 0.06, 0.24), (x, 0.03, z)))  # drain boot
    # verge boards along the gable roof edges
    for sx in (1, -1):
        for sz in (1, -1):
            a = np.array([sx * rx, RIDGE - 0.02, 0.0])
            bpt = np.array([sx * rx, eave_y - 0.02, sz * (HD + ov)])
            dvec = bpt - a
            L = float(np.linalg.norm(dvec))
            vb = box((0.06, 0.3, L), (0, 0, 0))
            ang = math.atan2(-dvec[1], dvec[2])
            c, s = math.cos(ang), math.sin(ang)
            R = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
            v = vb.vertices @ R.T + (a + bpt) / 2
            plain_bits["trim"].append(mesh(v, vb.faces))

    # ---- entrance: an empty doorway (the leaves are school_gym_door_leaf), jambs,
    # threshold, canopy, posts
    for sx in (-1, 1):
        # jamb reveals (face into the opening)
        if sx < 0:
            plain_bits["trim"].append(quad((-dw, 0, HD), (-dw, 0, HD - WALL_T), (-dw, DOOR_H, HD - WALL_T), (-dw, DOOR_H, HD)))
        else:
            plain_bits["trim"].append(quad((dw, 0, HD - WALL_T), (dw, 0, HD), (dw, DOOR_H, HD), (dw, DOOR_H, HD - WALL_T)))
    # head soffit (faces down) and threshold (faces up)
    plain_bits["trim"].append(quad((-dw, DOOR_H, HD - WALL_T), (dw, DOOR_H, HD - WALL_T), (dw, DOOR_H, HD), (-dw, DOOR_H, HD)))
    plain_bits["trim"].append(quad((-dw, 0.03, HD), (dw, 0.03, HD), (dw, 0.03, HD - WALL_T), (-dw, 0.03, HD - WALL_T)))
    # door-frame trim around the opening (proud of the wall), painted like the door leaves
    for sx in (-1, 1):
        plain_bits["door"].append(box((0.08, DOOR_H + 0.08, 0.05), (sx * (dw + 0.04), (DOOR_H + 0.08) / 2, HD + 0.025)))
    plain_bits["door"].append(box((DOOR_W + 0.16, 0.08, 0.05), (0, DOOR_H + 0.04, HD + 0.025)))
    # the leaves' track inside the head of the doorway, running on into the wall
    plain_bits["dark"].append(box((DOOR_W, 0.02, 0.1), (0, DOOR_H - 0.01, DOOR_LEAF_Z)))

    cw, cd = CANOPY["w"], CANOPY["depth"]
    cy0, cy1 = CANOPY["y0"], CANOPY["y1"]
    ccz = HD + cd / 2
    front, _ = box_split((cw, cy1 - cy0, cd), (0, (cy0 + cy1) / 2, ccz), ["front"])
    sides, _ = box_split((cw, cy1 - cy0, cd), (0, (cy0 + cy1) / 2, ccz), ["left", "right", "top"])
    under, _ = box_split((cw, cy1 - cy0, cd), (0, (cy0 + cy1) / 2, ccz), ["bottom"])
    plain_bits["post"] += [sides, front]  # plain painted fascia, no sign
    inter_parts = [remap(under, IA, R_SOFFIT)]
    for sx in (-1, 1):
        plain_bits["post"].append(box((0.12, cy0, 0.12), (sx * 2.85, cy0 / 2, HD + cd - 0.15)))
    # canopy lamp
    lamp = box((0.5, 0.05, 0.5), (0, cy0 - 0.025, HD + 1.4))
    inter_parts.append(IA.point(lamp, R_LAMP))
    plain_bits["trim"].append(box((0.56, 0.02, 0.56), (0, cy0 - 0.008, HD + 1.4)))
    # canopy floor slab (top face = light pool)
    sw, sdp = 6.6, 3.3
    stop, sside = box_split((sw, 0.03, sdp), (0, 0.015, HD + sdp / 2), ["top"])
    inter_parts.append(remap(stop, IA, R_POOL))
    plain_bits["dark"].append(sside)

    # ---- the hall behind the doorway (inward-facing, inside the outer walls)
    hall_parts, hall_inter = build_hall()
    inter_parts += hall_inter
    hb, he = hall_texture()
    parts.append(("Hall", with_material(merge(hall_parts), night_material("Hall", hb, he, rough=0.6))))

    parts.append(("Interior", with_material(merge(inter_parts), inter)))
    parts.append(solid("Trim", (0.6, 0.6, 0.6), plain_bits["trim"], metal=0.3, rough=0.5))
    parts.append(solid("Pipe", (0.55, 0.56, 0.55), plain_bits["pipe"], metal=0.2, rough=0.6))
    parts.append(solid("Door", DOOR_STEEL, plain_bits["door"], metal=0.4, rough=0.45))
    parts.append(solid("Post", (0.7, 0.71, 0.72), plain_bits["post"], metal=0.3, rough=0.5))
    parts.append(solid("Slab", (0.55, 0.54, 0.52), plain_bits["dark"], rough=0.9))
    export(parts, "school_gym")


# ================================================================ door leaf

LEAF_W, LEAF_H, LEAF_T = 2.0, 2.7, 0.06
LEAF_WIN = (0.0, 1.6, 0.4, 0.5)               # window centre x, y and size (eye height)
LEAF_HANDLE_X = 0.8                           # handle near the meeting edge (+x)
LA = Atlas(256, 512)
R_LFACE = (0, 0, 192, 512)                    # one face of the leaf (2.0 x 2.7 m)
R_LSTEEL = (200, 0, 256, 64)                  # flat steel patch for the edges


def leaf_texture():
    steel = tuple(int(c * 255) for c in DOOR_STEEL)
    base = new_image(256, 512, steel)
    emis = new_image(256, 512, (0, 0, 0))
    b, e = ImageDraw.Draw(base), ImageDraw.Draw(emis)
    fw, fh = 192, 512

    def px(xm):
        return int(round((xm + LEAF_W / 2) / LEAF_W * fw))

    def py(ym):
        return int(round(fh - ym / LEAF_H * fh))

    rng = random.Random(11)
    p = base.load()
    for _ in range(2500):                     # faint paint mottling
        x, y = rng.randrange(fw), rng.randrange(fh)
        k = rng.randint(-6, 6)
        p[x, y] = tuple(max(0, min(255, v + k)) for v in p[x, y])
    hi = tuple(min(255, c + 22) for c in steel)
    lo = tuple(max(0, c - 22) for c in steel)
    # outer stile / rail frame
    b.rectangle([0, 0, fw - 1, fh - 1], outline=lo, width=3)
    b.rectangle([4, 4, fw - 5, fh - 5], outline=hi, width=1)
    # pressed panels below and above the window
    for y0, y1 in ((0.25, 1.25), (2.0, 2.55)):
        b.rectangle([px(-0.82), py(y1), px(0.82), py(y0)], outline=hi, width=2)
        b.rectangle([px(-0.82) + 3, py(y1) + 3, px(0.82) + 3, py(y0) + 3], outline=lo, width=1)
    # kick plate
    b.rectangle([2, py(0.2), fw - 3, fh - 3], fill=tuple(max(0, c - 12) for c in steel))
    b.line([2, py(0.2), fw - 3, py(0.2)], fill=hi, width=1)
    # the canopy lamp (outside) / the hall lights (inside) spill onto the leaf: a faint warm
    # emission of the painted face, brighter towards the top, so it reads at night
    fp, ep = base.load(), emis.load()
    for y in range(fh):
        k = 0.16 + 0.22 * (1.0 - y / fh)
        for x in range(fw):
            r, g, bb = fp[x, y]
            ep[x, y] = (int(r * k * 1.15), int(g * k * 1.05), int(bb * k * 0.9))
    # window: frame, warm wired glass lit from the gym behind (bright emission)
    wx, wy, ww, wh = LEAF_WIN
    X0, X1, Y0, Y1 = px(wx - ww / 2), px(wx + ww / 2), py(wy + wh / 2), py(wy - wh / 2)
    b.rectangle([X0 - 4, Y0 - 4, X1 + 4, Y1 + 4], fill=(150, 154, 152))
    gw, gh = X1 - X0 + 1, Y1 - Y0 + 1
    glass = Image.new("RGB", (gw, gh))
    g = ImageDraw.Draw(glass)
    for y in range(gh):
        t = y / max(1, gh - 1)
        g.line([0, y, gw, y], fill=tuple(int(a * (1 - t) + c * t) for a, c in zip((255, 238, 200), (232, 196, 140))))
    for k in range(-gh, gw + gh, 9):          # faint diamond wire grid
        g.line([k, 0, k + gh, gh], fill=(200, 172, 124), width=1)
        g.line([k, 0, k - gh, gh], fill=(200, 172, 124), width=1)
    emis.paste(glass, (X0, Y0))
    base.paste(glass.point(lambda v: int(v * 0.85)), (X0, Y0))
    # edge patch
    b.rectangle(R_LSTEEL, fill=lo)
    return base, emis


def make_door_leaf():
    lb, le = leaf_texture()
    leafm = night_material("DoorLeaf", lb, le, rough=0.45, metal=0.25)
    faces, edges = box_split((LEAF_W, LEAF_H, LEAF_T), (0, LEAF_H / 2, 0), ["front", "back"])
    leaf = [remap(faces, LA, R_LFACE, inset=0.5), LA.point(edges, R_LSTEEL)]
    handle = []
    for sz in (1, -1):                        # vertical bar handle on both faces
        z = sz * (LEAF_T / 2 + 0.045)
        handle.append(box((0.025, 0.36, 0.025), (LEAF_HANDLE_X, 1.05, z)))
        for y in (0.9, 1.2):
            handle.append(box((0.02, 0.02, 0.045), (LEAF_HANDLE_X, y, sz * (LEAF_T / 2 + 0.0225))))
    parts = [
        ("DoorLeaf", with_material(merge(leaf), leafm)),
        solid("Handle", (0.72, 0.73, 0.72), handle, metal=0.6, rough=0.35),
    ]
    export(parts, "school_gym_door_leaf")


# ================================================================ gate

GA = Atlas(256, 1024)
R_GPLATE = (0, 0, 256, 960)
R_GLAMP = (0, 970, 256, 1024)


def gate_texture():
    base = new_image(256, 1024, (40, 40, 40))
    pw, ph = 256, 960
    plate = Image.new("RGB", (pw, ph), (214, 210, 198))
    d = ImageDraw.Draw(plate)
    rng = random.Random(5)
    px = plate.load()
    for _ in range(6000):  # granite speckle
        x, y = rng.randrange(pw), rng.randrange(ph)
        k = rng.randint(-30, 12)
        px[x, y] = tuple(max(0, min(255, v + k)) for v in px[x, y])
    d.rectangle([0, 0, pw - 1, ph - 1], outline=(150, 146, 136), width=6)
    f = jp_font(150)
    chars = "さくら小学校"
    y = 34
    for ch in chars:
        l, t, r, b = d.textbbox((0, 0), ch, font=f)
        d.text(((pw - (r - l)) / 2 - l, y - t), ch, font=f, fill=(26, 24, 22))
        y += 122
    for i, line in enumerate(("SAKURA", "ELEMENTARY", "SCHOOL")):
        fe = fit_font(d, line, en_font, pw - 30, 30)
        text_c(d, (0, 790 + i * 50, pw, 44), line, fe, (26, 24, 22))
    base.paste(plate, (0, 0))
    ImageDraw.Draw(base).rectangle(R_GLAMP, fill=(255, 244, 214))
    emis = Image.new("RGB", base.size, (0, 0, 0))
    emis.paste(plate.point(lambda v: int(v * 0.42)), (0, 0))
    emis.paste((255, 238, 200), R_GLAMP)
    return base, emis


def make_gate():
    gb, ge = gate_texture()
    platem = night_material("Plate", gb, ge, rough=0.6)
    concrete, steel, dark = [], [], []
    for sx in (-1, 1):
        concrete.append(box((0.6, 1.8, 0.6), (sx * 2.3, 0.9, 0)))
        concrete.append(box((0.68, 0.08, 0.68), (sx * 2.3, 1.84, 0)))
        dark.append(box((0.62, 0.12, 0.62), (sx * 2.3, 0.06, 0)))
    # vertical name plate on the left pillar's front face
    pf, pr = box_split((0.36, 1.3, 0.03), (-2.3, 0.95, 0.315), ["front"])
    plate_parts = [remap(pf, GA, R_GPLATE, inset=0.5)]
    dark.append(pr)
    # lamp on top of the left pillar
    dark.append(cyl(0.035, 0.3, (-2.3, 1.88, 0), n=8))
    dark.append(box((0.3, 0.04, 0.3), (-2.3, 2.44, 0)))   # lamp cap
    globe = box((0.22, 0.24, 0.22), (-2.3, 2.3, 0))
    plate_parts.append(GA.point(globe, R_GLAMP))
    dark.append(box((0.26, 0.03, 0.26), (-2.3, 2.165, 0)))  # lamp base
    # sliding gate pushed open behind the fence line, along +X past the right pillar
    gx0, gx1, gz, gh = 2.67, 6.77, -0.5, 1.45
    steel.append(box((gx1 - gx0, 0.06, 0.06), ((gx0 + gx1) / 2, gh - 0.03, gz)))
    steel.append(box((gx1 - gx0, 0.08, 0.08), ((gx0 + gx1) / 2, 0.16, gz)))
    steel.append(box((gx1 - gx0, 0.04, 0.04), ((gx0 + gx1) / 2, 1.1, gz)))
    for x in (gx0 + 0.04, gx1 - 0.04):
        steel.append(box((0.08, gh - 0.12, 0.08), (x, (gh - 0.12) / 2 + 0.12, gz)))
    x = gx0 + 0.16
    while x < gx1 - 0.12:
        steel.append(box((0.025, gh - 0.26, 0.025), (x, 0.2 + (gh - 0.26) / 2, gz)))
        x += 0.12
    for x in (gx0 + 0.3, (gx0 + gx1) / 2, gx1 - 0.3):  # wheels
        dark.append(box((0.14, 0.12, 0.05), (x, 0.06, gz)))
    dark.append(box((4.3, 0.012, 0.05), ((gx0 + gx1) / 2, 0.006, gz)))  # ground guide rail
    parts = [
        ("Plate", with_material(merge(plate_parts), platem)),
        solid("Concrete", (0.68, 0.66, 0.62), concrete, rough=0.9),
        solid("Steel", (0.62, 0.65, 0.66), steel, metal=0.5, rough=0.45),
        solid("Dark", (0.25, 0.26, 0.27), dark, metal=0.3, rough=0.6),
    ]
    export(parts, "school_gate")


# ================================================================ fence


def mesh_texture():
    """Green diamond wire mesh with alpha (64 px = 0.1 m); thick strands survive mipmaps."""
    c = (46, 128, 74)
    img = Image.new("RGBA", (64, 64), c + (0,))
    d = ImageDraw.Draw(img)
    for off in (-64, 0, 64):
        d.line([(off, 0), (off + 64, 64)], fill=c + (255,), width=7)
        d.line([(off + 64, 0), (off, 64)], fill=c + (255,), width=7)
    return img


def make_fence():
    L = 10.0
    concrete, green = [], []
    concrete.append(box((L, 0.5, 0.2), (0, 0.25, 0)))
    concrete.append(box((L, 0.04, 0.24), (0, 0.52, 0)))  # coping
    # posts every 2.5 m (offset so neighbouring segments never double a post)
    for x in (-3.75, -1.25, 1.25, 3.75):
        green.append(cyl(0.03, 1.48, (x, 0.54, 0.0), n=6))
    green.append(box((L, 0.04, 0.04), (0, 1.98, 0)))
    green.append(box((L, 0.03, 0.03), (0, 0.6, 0)))
    t = 0.1
    y0, y1 = 0.54, 1.96
    net = quad((-L / 2, y0, 0), (L / 2, y0, 0), (L / 2, y1, 0), (-L / 2, y1, 0),
               uv=((0, 0), (L / t, 0), (L / t, (y1 - y0) / t), (0, (y1 - y0) / t)))
    netm = trimesh.visual.material.PBRMaterial(
        name="WireMesh", baseColorTexture=mesh_texture(), baseColorFactor=[1.0, 1.0, 1.0, 1.0],
        metallicFactor=0.2, roughnessFactor=0.6, alphaMode="MASK", alphaCutoff=0.5, doubleSided=True)
    parts = [
        ("WireMesh", with_material(net, netm)),
        solid("Concrete", (0.66, 0.64, 0.6), concrete, rough=0.9),
        solid("Green", (0.2, 0.46, 0.3), green, metal=0.3, rough=0.55),
    ]
    export(parts, "school_fence")


def main():
    make_gym()
    make_door_leaf()
    make_gate()
    make_fence()
    print("COLLISION_SCHOOL =", COLLISION_SCHOOL)
    print("ENTRANCE_POINT (under the canopy, in front of the gym doors) =", ENTRANCE_POINT)
    print("DOOR_LEAF_Z = %.2f; closed leaves: centres x = -1.0 and +1.0 (doorway x -2..2), "
          "y = 0; right leaf turned 180 deg about Y" % DOOR_LEAF_Z)


if __name__ == "__main__":
    main()
