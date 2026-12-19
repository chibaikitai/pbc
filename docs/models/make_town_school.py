"""Town models: the primary-school gym (the designated evacuation shelter), its gate and fence.

    python3 -B docs/models/make_town_school.py

Writes assets/models/town/{school_gym,school_gym_door_leaf,school_gate,school_fence}.glb.

The gym is 34 m (x) x 22 m (z), 9.5 m to the eaves, ridge 13 m. Its entrance is a 4 m x 2.7 m
doorway (x -2..2) in the middle of the +Z long side, left as an empty opening into a lit
room. The doors are a separate model, school_gym_door_leaf (one steel sliding leaf, 2.0 x
2.7 x 0.06 m, origin at its bottom centre): the game places two leaves closing the doorway
(DOOR_LEAF_Z, centres x = -1 and +1, the right one turned 180 degrees about Y so both
handles sit at the meeting edge) and slides them apart into the wall when they are opened.

Night look: the gym's upper and lower windows, the lit room behind the doorway (wooden
floor, blue mats and blankets, cardboard partitions, a basketball backboard), the lit canopy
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
        # Main hall up to the inner end of the doorway reveal (z = 10.75), so the player can
        # step into the 4 m doorway up to the door leaves (z = 10.9, own collision).
        ((34.0, 13.0, 21.75), (0.0, 6.5, -0.125)),
        # Front wall either side of the doorway (z 10.75..11, the doorway line).
        ((15.0, 9.5, 0.25), (-9.5, 4.75, 10.875)),
        ((15.0, 9.5, 0.25), (9.5, 4.75, 10.875)),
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
ROOM = dict(x=3.5, z0=HD - 5.0, h=5.0)        # lit room behind the doorway (4.75 m deep)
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


# ---------------------------------------------------------------- interior + canopy atlas

IA = Atlas(1024, 1024)
R_BACK = (0, 0, 512, 512)        # back wall of the lit room, 7 x 5 m
R_FLOOR = (512, 0, 1024, 512)    # room floor, 7 x 4.75 m
R_SIDE = (0, 512, 512, 1024)     # side walls, 4.75 x 5 m
R_CEIL = (512, 512, 768, 768)
R_CARD = (768, 512, 1024, 768)   # cardboard partition
R_POOL = (512, 768, 768, 1024)   # canopy floor slab: concrete + light pool
R_SOFFIT = (768, 768, 1024, 960)  # canopy underside lit by the lamp
R_LAMP = (768, 960, 1024, 1024)  # lamp diffuser


def interior_texture(seed=3):
    rng = random.Random(seed)
    img = new_image(1024, 1024, (240, 238, 232))
    d = ImageDraw.Draw(img)
    WOOD = (214, 170, 112)

    # ---- back wall (x -3.5..3.5 -> 0..512, y 0..5 m -> 512..0), ~102 px/m
    def bx(m):
        return int((m + 3.5) / 7.0 * 512)

    def by(m):
        return int(512 - m / 5.0 * 512)

    d.rectangle([0, 0, 511, 511], fill=(242, 240, 234))
    d.rectangle([0, by(1.2), 511, 511], fill=(196, 150, 96))           # wood wainscot
    for x in range(0, 512, 9):
        d.line([x, by(1.2), x, 511], fill=(178, 134, 84))
    d.rectangle([0, by(1.24), 511, by(1.2)], fill=(150, 110, 70))
    for xm in (-2.6, -0.9, 0.9, 2.6):                                  # high windows (night)
        d.rectangle([bx(xm - 0.6), by(4.85), bx(xm + 0.6), by(4.05)], fill=(150, 156, 170))
        d.rectangle([bx(xm - 0.55), by(4.8), bx(xm + 0.55), by(4.1)], fill=(36, 44, 70))
        d.line([bx(xm), by(4.8), bx(xm), by(4.1)], fill=(150, 156, 170), width=2)
    # basketball backboard on its frame
    d.rectangle([bx(-0.06), by(4.9), bx(0.06), by(3.0)], fill=(120, 124, 128))
    d.rectangle([bx(-0.9), by(4.15), bx(0.9), by(3.1)], fill=(252, 252, 252), outline=(30, 30, 30), width=3)
    d.rectangle([bx(-0.3), by(3.62), bx(0.3), by(3.2)], outline=(220, 70, 40), width=4)
    d.rectangle([bx(-0.22), by(3.12), bx(0.22), by(3.05)], fill=(235, 100, 30))  # rim
    for i in range(6):                                                  # net
        x = bx(-0.21 + i * 0.084)
        d.line([x, by(3.05), bx(-0.13 + i * 0.052), by(2.7)], fill=(250, 250, 250), width=2)
    d.line([bx(-0.13), by(2.88), bx(0.13), by(2.88)], fill=(250, 250, 250), width=2)
    # clock
    d.ellipse([bx(2.6), by(3.6), bx(3.0), by(3.2)], fill=(255, 255, 255), outline=(40, 40, 40), width=3)
    d.line([bx(2.8), by(3.4), bx(2.8), by(3.53)], fill=(20, 20, 20), width=2)
    d.line([bx(2.8), by(3.4), bx(2.9), by(3.4)], fill=(20, 20, 20), width=2)
    # row of cardboard partitions across the far end, blankets hanging over some
    x = -3.5
    while x < 3.5:
        w = rng.uniform(0.9, 1.3)
        d.rectangle([bx(x), by(1.15), bx(x + w) - 2, 511], fill=(196, 160, 112), outline=(150, 118, 78))
        d.line([bx(x + w / 2), by(1.15), bx(x + w / 2), 511], fill=(170, 136, 92))
        if rng.random() < 0.5:
            col = rng.choice([(70, 100, 170), (130, 130, 140), (170, 90, 80), (90, 140, 110)])
            d.rectangle([bx(x + 0.15), by(1.17), bx(x + 0.6), by(0.6)], fill=col)
        x += w + 0.04
    d.rectangle([0, by(0.06), 511, 511], fill=(200, 160, 104))

    # ---- floor (x -3.5..3.5 -> 512..1024, z back..front -> 0..512)
    def fx(m):
        return 512 + int((m + 3.5) / 7.0 * 512)

    def fz(m):  # m = distance from the back wall
        return int(m / 4.75 * 512)

    d.rectangle([512, 0, 1023, 511], fill=WOOD)
    for x in range(512, 1024, 7):
        d.line([x, 0, x, 511], fill=(196, 152, 98))
    for x in range(512, 1024, 7):
        for _ in range(3):
            y = rng.randrange(512)
            d.line([x, y, x + 6, y], fill=(190, 146, 92))
    d.line([fx(-3.5), fz(3.9), fx(3.5), fz(3.9)], fill=(250, 250, 250), width=4)   # court lines
    d.line([fx(1.8), fz(0), fx(1.8), fz(4.75)], fill=(230, 200, 40), width=4)
    d.arc([fx(-2.5), fz(-1.0), fx(1.5), fz(3.0)], 0, 180, fill=(220, 60, 50), width=4)
    # blue mats with blankets laid out in rows (aisle down the middle)
    for row_z in (0.45, 2.35):
        for col_x in (-3.3, -2.25, 1.1, 2.15):
            if rng.random() < 0.12:
                continue
            x0, z0 = col_x, row_z + rng.uniform(-0.05, 0.05)
            d.rectangle([fx(x0), fz(z0), fx(x0 + 0.95), fz(z0 + 1.75)], fill=(48, 96, 178), outline=(30, 64, 130), width=2)
            if rng.random() < 0.85:
                col = rng.choice([(150, 150, 160), (196, 120, 100), (110, 150, 120), (210, 200, 170), (120, 130, 190)])
                d.rectangle([fx(x0 + 0.08), fz(z0 + 0.55), fx(x0 + 0.87), fz(z0 + 1.6)], fill=col)
                d.line([fx(x0 + 0.08), fz(z0 + 0.7), fx(x0 + 0.87), fz(z0 + 0.7)], fill=tuple(c - 30 for c in col), width=2)
            d.rectangle([fx(x0 + 0.2), fz(z0 + 0.1), fx(x0 + 0.75), fz(z0 + 0.4)], fill=(250, 250, 250))  # pillow
    # a few bottles / boxes of supplies near the front
    for i in range(5):
        x0 = -0.6 + i * 0.25
        d.rectangle([fx(x0), fz(4.2), fx(x0 + 0.2), fz(4.45)], fill=(200, 164, 110), outline=(140, 110, 70))

    # ---- side walls (depth 4.75 m -> 512 px, height 5 m -> 512 px)
    d.rectangle([0, 512, 511, 1023], fill=(242, 240, 234))
    d.rectangle([0, 512 + int(512 - 1.2 / 5 * 512), 511, 1023], fill=(196, 150, 96))
    for x in range(0, 512, 9):
        d.line([x, 512 + int(512 - 1.2 / 5 * 512), x, 1023], fill=(178, 134, 84))
    for xm in (1.2, 3.4):
        X = int(xm / 4.75 * 512)
        d.rectangle([X - 60, 512 + 40, X + 60, 512 + 120], fill=(150, 156, 170))
        d.rectangle([X - 55, 512 + 45, X + 55, 512 + 115], fill=(36, 44, 70))
    d.rectangle([250, 512 + 300, 290, 512 + 352], fill=(210, 40, 40))  # fire extinguisher box

    # ---- ceiling: light panels
    d.rectangle([512, 512, 767, 767], fill=(226, 228, 230))
    for gx in range(3):
        for gy in range(3):
            x0, y0 = 530 + gx * 80, 530 + gy * 80
            d.rectangle([x0, y0, x0 + 60, y0 + 40], fill=(255, 255, 250))

    # ---- cardboard
    d.rectangle([768, 512, 1023, 767], fill=(198, 160, 110))
    d.line([896, 512, 896, 767], fill=(160, 124, 80), width=3)
    d.rectangle([768, 512, 1023, 522], fill=(176, 140, 92))

    base = img.copy()
    emis = img.copy()
    # ---- concrete slab under the canopy: base grey, emission = soft pool of light
    bd, ed = ImageDraw.Draw(base), ImageDraw.Draw(emis)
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

    # ---- lit room behind the doorway (inward-facing quads)
    rx_, z0, z1, rh = ROOM["x"], ROOM["z0"], HD - WALL_T, ROOM["h"]
    inter_parts += [
        IA.quad(R_BACK, (-rx_, 0, z0), (rx_, 0, z0), (rx_, rh, z0), (-rx_, rh, z0)),
        IA.quad(R_FLOOR, (-rx_, 0.03, z1), (rx_, 0.03, z1), (rx_, 0.03, z0), (-rx_, 0.03, z0)),
        IA.quad(R_CEIL, (-rx_, rh, z0), (rx_, rh, z0), (rx_, rh, z1), (-rx_, rh, z1)),
        IA.quad(R_SIDE, (-rx_, 0, z1), (-rx_, 0, z0), (-rx_, rh, z0), (-rx_, rh, z1)),
        IA.quad(R_SIDE, (rx_, 0, z0), (rx_, 0, z1), (rx_, rh, z1), (rx_, rh, z0)),
    ]
    # cardboard partitions standing in the room (1.2 m high)
    for size, c in (((1.9, 1.2, 0.03), (-2.3, 0.63, z0 + 2.2)), ((0.03, 1.2, 1.5), (-1.35, 0.63, z0 + 2.95)),
                    ((1.6, 1.2, 0.03), (2.55, 0.63, z0 + 1.4)), ((0.03, 1.2, 1.2), (1.75, 0.63, z0 + 2.0))):
        cb = box(size, c)
        cb.metadata["uv"] = np.asarray(cb.metadata["uv"]) / np.array([2.0, 1.25])
        inter_parts.append(remap(cb, IA, R_CARD, inset=4))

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
