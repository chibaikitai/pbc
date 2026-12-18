"""Town models: the rest of Sakura Elementary School (the gym is in make_town_school.py).

    python3 -B docs/models/make_town_school_grounds.py

Writes assets/models/town/{school_main,school_goal,school_tetsubo,school_choreidai,
school_flagpole,school_junglegym}.glb.

school_main is the 4-storey reinforced-concrete main building (本館): classroom windows and
continuous balconies on the yard side (+Z), corridor windows at the back (-Z), a central
stair tower with a round clock facing the yard and the entrance (昇降口) under a flat canopy.
No signs or text anywhere on the building. Night look: one facade atlas with an emissive
image; the building is mostly dark (staff room on the ground floor, one corridor, the stair
and the entrance faintly lit, small green emergency-exit lights).

COLLISION_GROUNDS lists axis-aligned boxes ((size), (centre)) in model coordinates.
"""

import math
import os
import random
import sys

import numpy as np
import trimesh
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export, merge, new_image, with_material  # noqa: E402
from make_town_school import Atlas, box_split, night_material, remap, solid  # noqa: E402
from make_town_street import bar, mesh, quad  # noqa: E402

# Axis-aligned collision boxes: ((sx, sy, sz), (cx, cy, cz)) in model coordinates.
COLLISION_GROUNDS = {
    "school_main": [
        ((40.0, 15.6, 10.0), (0.0, 7.8, 0.0)),     # main block (balconies start at 3.57 m)
        ((8.0, 18.6, 10.6), (0.0, 9.3, 0.0)),      # central stair / clock tower
    ],
    "school_goal": [
        ((0.1, 2.0, 0.1), (-2.5, 1.0, 0.75)),      # posts
        ((0.1, 2.0, 0.1), (2.5, 1.0, 0.75)),
        ((5.1, 2.0, 0.7), (0.0, 1.0, -0.4)),       # back frame + net
    ],
    "school_tetsubo": [
        ((4.6, 1.4, 0.12), (0.0, 0.7, 0.0)),
    ],
    "school_choreidai": [
        ((2.0, 1.25, 1.2), (0.0, 0.625, 0.5)),     # platform
        ((0.9, 1.0, 1.0), (0.0, 0.5, -0.6)),       # steps at the back
    ],
    "school_flagpole": [
        ((0.8, 0.25, 0.8), (0.0, 0.125, 0.0)),     # base
        ((0.14, 9.2, 0.14), (0.0, 4.6, 0.0)),      # pole
    ],
    "school_junglegym": [
        ((3.1, 2.55, 3.1), (0.0, 1.275, 0.0)),
    ],
}

CREAM = (226, 219, 198)
CREAM_F = tuple(c / 255 for c in CREAM)
GREY = (0.56, 0.56, 0.54)

# ================================================================ main building

L, D = 40.0, 10.0
HL, HD = L / 2, D / 2
FH = 3.75                      # floor height; 4 floors -> roof slab at 15.0
ROOF = 4 * FH
BAY = 4.0
TW, TD, TH = 8.0, 10.6, 18.0   # tower width, depth, wall top (parapet to 18.6)
HTW, HTD = TW / 2, TD / 2
BAL = 1.2                      # balcony depth
REC = dict(w=6.0, h=2.8, d=0.6)  # entrance recess in the tower front

# ---- facade atlas (1024 x 1024, top-left origin)
A = Atlas(1024, 1024)
RH = 208
F_DARK = [(0, 0, 256, RH), (256, 0, 512, RH), (512, 0, 768, RH)]   # classroom bays
F_LIT = (768, 0, 1024, RH)                                        # staff room (lit)
B_DARK, B_EXIT, B_LIT, B_DOOR = [(i * 256, RH, i * 256 + 256, 2 * RH) for i in range(4)]
T_DARK = (0, 2 * RH, 512, 3 * RH)       # tower stair window (8 m)
T_LIT = (512, 2 * RH, 1024, 3 * RH)
ENTR = (0, 3 * RH, 512, 4 * RH)         # recessed entrance (6 x 2.8 m)
END = (512, 3 * RH, 1024, 4 * RH)       # end wall (10 m)
CLOCK = (0, 832, 192, 1024)
SOFFIT = (192, 832, 448, 1024)          # canopy underside with its lamp


class Cell:
    """Draw in metres inside an atlas rect (y measured up from the rect's bottom)."""

    def __init__(self, b, e, rect, w, h):
        self.b, self.e = b, e
        self.x0, self.y0, self.x1, self.y1 = rect
        self.sx = (self.x1 - self.x0) / w
        self.sy = (self.y1 - self.y0) / h

    def r(self, x0, y0, x1, y1):
        return [self.x0 + x0 * self.sx, self.y1 - y1 * self.sy, self.x0 + x1 * self.sx - 1, self.y1 - y0 * self.sy - 1]

    def fill(self, x0, y0, x1, y1, base=None, emis=None):
        if base is not None:
            self.b.rectangle(self.r(x0, y0, x1, y1), fill=base)
        if emis is not None:
            self.e.rectangle(self.r(x0, y0, x1, y1), fill=emis)


FRAME = (178, 182, 186)
GLASS = (46, 54, 68)
GLASS_E = (3, 4, 7)
BAND = (168, 166, 158)


def wall_noise(img, rect, rng, n):
    px = img.load()
    x0, y0, x1, y1 = rect
    for _ in range(n):
        x, y = rng.randrange(x0, x1), rng.randrange(y0, y1)
        k = rng.randint(-8, 6)
        px[x, y] = tuple(max(0, min(255, v + k)) for v in px[x, y])


def window(c, x0, y0, x1, y1, panes, transom=None, glass=GLASS, glass_e=GLASS_E):
    c.fill(x0 - 0.06, y0 - 0.06, x1 + 0.06, y1 + 0.04, FRAME, (0, 0, 0))
    c.fill(x0 - 0.1, y0 - 0.1, x1 + 0.1, y0 - 0.04, (150, 150, 146))  # sill
    c.fill(x0, y0, x1, y1, glass, glass_e)
    # faint moonlight reflection streak on dark glass
    if glass_e == GLASS_E:
        w = x1 - x0
        for k in range(3):
            xs = x0 + w * (0.15 + 0.3 * k)
            c.b.polygon([tuple(c.r(xs, y0, xs, y0)[:2]), tuple(c.r(xs + 0.25, y0, xs, y0)[:2]),
                         tuple(c.r(xs + 0.65, y1, xs, y1)[:2]), tuple(c.r(xs + 0.4, y1, xs, y1)[:2])],
                        fill=(58, 67, 82))
    for i in range(1, panes):
        x = x0 + (x1 - x0) * i / panes
        c.fill(x - 0.03, y0, x + 0.03, y1, FRAME, (20, 20, 20))
    if transom is not None:
        c.fill(x0, transom - 0.03, x1, transom + 0.03, FRAME, (20, 20, 20))


def lit_glass(c, x0, y0, x1, y1, top, bot):
    X0, Y0, X1, Y1 = [int(v) for v in c.r(x0, y0, x1, y1)]
    for y in range(Y0, Y1 + 1):
        t = (y - Y0) / max(1, Y1 - Y0)
        col = tuple(int(top[i] * (1 - t) + bot[i] * t) for i in range(3))
        c.e.line([X0, y, X1, y], fill=col)
        c.b.line([X0, y, X1, y], fill=tuple(int(v * 0.8) for v in col))


def exit_light(c, x, y, w=0.36, h=0.13):
    """Small green emergency-exit light (pictogram only)."""
    c.fill(x - w / 2, y - h / 2, x + w / 2, y + h / 2, (60, 190, 110), (40, 230, 110))
    c.fill(x - w / 2 + 0.03, y - h / 2 + 0.03, x - w / 2 + 0.11, y + h / 2 - 0.03, (230, 250, 235), (200, 255, 215))


def facade_atlas(seed=11):
    rng = random.Random(seed)
    base = new_image(1024, 1024, CREAM)
    emis = new_image(1024, 1024, (0, 0, 0))
    b, e = ImageDraw.Draw(base), ImageDraw.Draw(emis)
    wall_noise(base, (0, 0, 1024, 832), rng, 30000)

    def bay_frame(c, w):
        c.fill(0, 0, w, 0.25, BAND)                  # floor slab edge / plinth
        c.fill(0, 0.24, w, 0.27, (140, 138, 130))
        c.fill(0, 0.25, 0.22, 3.75, (214, 206, 184))   # column strips
        c.fill(w - 0.22, 0.25, w, 3.75, (214, 206, 184))

    # ---- front classroom bays (4 x 3.75 m): window 0.85..3.0, transom at 2.6
    for k, rect in enumerate(F_DARK + [F_LIT]):
        c = Cell(b, e, rect, 4.0, 3.75)
        bay_frame(c, 4.0)
        x0, x1, y0, y1 = 0.3, 3.7, 0.85, 3.0
        if rect == F_LIT:
            window(c, x0, y0, x1, y1, 4, 2.6)
            lit_glass(c, x0, y0, x1, y1, (236, 244, 246), (200, 212, 214))
            # ceiling fluorescent tubes, cabinets / desks / monitors in silhouette, blind
            for xm in (0.8, 2.0, 3.2):
                c.fill(xm - 0.35, 2.7, xm + 0.35, 2.76, (255, 255, 255), (255, 255, 255))
            c.fill(x0, y0, x1, 1.45, (70, 72, 74), (60, 64, 66))
            for xm in (0.7, 1.6, 2.7):
                c.fill(xm, 1.45, xm + 0.45, 1.78, (40, 44, 50), (40, 46, 52))
            c.fill(2.95, y0, 3.7, 2.2, (110, 112, 108), (110, 116, 112))
            c.fill(x0, 2.6, x1, 3.0, (210, 210, 200), (170, 176, 170))      # blind lowered
            for i in range(1, 4):
                x = x0 + (x1 - x0) * i / 4
                c.fill(x - 0.03, y0, x + 0.03, y1, FRAME, (30, 30, 30))
            c.fill(x0, 2.57, x1, 2.63, FRAME, (30, 30, 30))
        else:
            window(c, x0, y0, x1, y1, 4, 2.6)
            # curtains gathered at the pane edges (cream / pale green), seen in moonlight
            col = [(196, 186, 150), (168, 188, 160), (196, 186, 150)][k]
            spots = [(x0, 0.32), (x1 - 0.32, 0.32)] if k != 1 else [(x0, 0.3), (1.7, 0.45), (x1 - 0.3, 0.3)]
            for xs, w in spots:
                for j in range(int(w / 0.05)):
                    sh = 0.78 + 0.18 * math.sin(j * 1.7)
                    c.fill(xs + j * 0.05, y0 + 0.05, xs + j * 0.05 + 0.05, 2.55,
                           tuple(int(v * sh * 0.55) for v in col))

    # ---- back corridor bays (4 x 3.75 m): window 0.9..2.7
    for rect in (B_DARK, B_EXIT, B_LIT, B_DOOR):
        c = Cell(b, e, rect, 4.0, 3.75)
        bay_frame(c, 4.0)
        if rect == B_DOOR:
            c.fill(0.6, 0.25, 1.6, 2.3, (120, 128, 132), (0, 0, 0))        # steel door
            c.fill(0.56, 0.25, 1.64, 2.34, None, None)
            c.fill(0.85, 1.5, 1.35, 2.0, GLASS, GLASS_E)
            c.fill(1.45, 1.1, 1.52, 1.25, (60, 60, 60))
            exit_light(c, 1.1, 2.55, 0.4, 0.15)
            window(c, 2.2, 0.9, 3.6, 2.7, 2)
            continue
        window(c, 0.3, 0.9, 3.7, 2.7, 4)
        if rect == B_LIT:
            lit_glass(c, 0.3, 0.9, 3.7, 2.7, (232, 238, 236), (176, 182, 176))
            # the classroom wall across the corridor: sliding doors and notice board
            c.fill(0.6, 0.9, 1.6, 2.2, (150, 120, 90), (150, 124, 96))
            c.fill(0.8, 1.6, 1.4, 2.0, (200, 206, 200), (210, 218, 214))
            c.fill(2.0, 1.2, 3.3, 1.9, (170, 140, 100), (172, 146, 104))
            c.fill(0.3, 2.55, 3.7, 2.62, (255, 255, 255), (255, 255, 255))    # ceiling light
            for i in range(1, 4):
                x = 0.3 + 3.4 * i / 4
                c.fill(x - 0.03, 0.9, x + 0.03, 2.7, FRAME, (30, 30, 30))
        if rect == B_EXIT:
            exit_light(c, 2.9, 2.45, 0.3, 0.11)
            c.fill(2.4, 2.25, 3.5, 2.7, None, (8, 26, 14))                   # its glow on the ceiling

    # ---- tower stair windows (8 x 3.75 m): tall glazing 2.5..5.5, half-landing silhouette
    for rect in (T_DARK, T_LIT):
        c = Cell(b, e, rect, 8.0, 3.75)
        bay_frame(c, 8.0)
        c.fill(0.0, 0.25, 0.3, 3.75, (214, 206, 184))
        c.fill(7.7, 0.25, 8.0, 3.75, (214, 206, 184))
        window(c, 2.5, 0.5, 5.5, 3.45, 3, 2.0)
        if rect == T_LIT:
            lit_glass(c, 2.5, 0.5, 5.5, 3.45, (96, 100, 96), (58, 60, 56))   # dim emergency light
            exit_light(c, 3.0, 3.1, 0.34, 0.12)
            for i in range(1, 3):
                x = 2.5 + 3.0 * i / 3
                c.fill(x - 0.03, 0.5, x + 0.03, 3.45, FRAME, (20, 20, 20))
            c.fill(2.5, 1.97, 5.5, 2.03, FRAME, (20, 20, 20))
        # half-landing slab and handrail crossing the window
        c.fill(2.5, 1.75, 5.5, 1.95, (120, 118, 110), (0, 0, 0))
        c.b.line(c.r(2.5, 2.9, 5.5, 2.9)[:2] + c.r(5.5, 1.95, 5.5, 1.95)[:2], fill=(90, 90, 90), width=3)

    # ---- entrance (6 x 2.8 m): four glass doors, faintly lit lobby with shoe lockers
    c = Cell(b, e, ENTR, 6.0, 2.8)
    c.fill(0, 0, 6, 2.8, (200, 194, 176))
    c.fill(0.25, 0, 5.75, 2.65, FRAME, (0, 0, 0))
    lit_glass(c, 0.3, 0.02, 5.7, 2.6, (120, 118, 104), (86, 80, 66))
    for i in range(7):                                  # shoe lockers (下駄箱) behind the glass
        x = 0.45 + i * 0.75
        c.fill(x, 0.02, x + 0.62, 1.55, (70, 62, 50), (44, 40, 32))
        for j in range(1, 5):
            c.fill(x, j * 0.3, x + 0.62, j * 0.3 + 0.03, (40, 36, 30), (20, 18, 14))
    c.fill(0.3, 1.6, 5.7, 1.63, None, (70, 66, 56))
    for i in range(5):                                  # door frames
        x = 0.3 + i * 1.35
        c.fill(x - 0.05, 0.02, x + 0.05, 2.6, FRAME, (24, 24, 24))
    c.fill(0.3, 2.15, 5.7, 2.22, FRAME, (24, 24, 24))   # transom
    c.fill(0.3, 0.02, 5.7, 0.12, (150, 154, 156), (30, 30, 30))
    for i in range(4):                                  # pull handles
        x = 0.3 + i * 1.35 + (1.2 if i % 2 == 0 else 0.15)
        c.fill(x - 0.02, 0.8, x + 0.02, 1.4, (200, 204, 206), (60, 60, 60))
    exit_light(c, 3.0, 2.42, 0.42, 0.15)

    # ---- end wall (10 x 3.75 m): two small dark windows
    c = Cell(b, e, END, 10.0, 3.75)
    bay_frame(c, 10.0)
    for x in (2.2, 6.8):
        window(c, x, 1.1, x + 1.0, 2.6, 2)

    # ---- clock face
    x0, y0, x1, y1 = CLOCK
    cx, cy, r = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 - 1
    b.rectangle(CLOCK, fill=(40, 40, 40))
    b.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(30, 30, 32))
    b.ellipse([cx - r + 8, cy - r + 8, cx + r - 8, cy + r - 8], fill=(246, 246, 240))
    e.ellipse([cx - r + 8, cy - r + 8, cx + r - 8, cy + r - 8], fill=(26, 26, 24))
    for i in range(60):
        a = i / 60 * 2 * math.pi
        ro, ri = r - 13, (r - 30 if i % 5 == 0 else r - 19)
        w = 5 if i % 5 == 0 else 1
        b.line([cx + ro * math.sin(a), cy - ro * math.cos(a), cx + ri * math.sin(a), cy - ri * math.cos(a)],
               fill=(20, 20, 20), width=w)
    hh, mm = 8, 47
    for ang, ln, w in (((hh % 12 + mm / 60) / 12, r * 0.5, 7), (mm / 60, r * 0.75, 5)):
        a = ang * 2 * math.pi
        b.line([cx - 10 * math.sin(a), cy + 10 * math.cos(a), cx + ln * math.sin(a), cy - ln * math.cos(a)],
               fill=(16, 16, 16), width=w)
        e.line([cx - 10 * math.sin(a), cy + 10 * math.cos(a), cx + ln * math.sin(a), cy - ln * math.cos(a)],
               fill=(0, 0, 0), width=w)
    b.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=(16, 16, 16))

    # ---- canopy soffit with a round downlight
    x0, y0, x1, y1 = SOFFIT
    b.rectangle(SOFFIT, fill=(200, 198, 190))
    sx, sy = (x0 + x1) / 2, (y0 + y1) / 2
    for rr in range(90, 0, -2):
        k = (1 - rr / 90) ** 2
        e.ellipse([sx - rr, sy - rr, sx + rr, sy + rr], fill=(int(70 * k), int(66 * k), int(56 * k)))
    b.ellipse([sx - 16, sy - 16, sx + 16, sy + 16], fill=(250, 246, 230))
    e.ellipse([sx - 16, sy - 16, sx + 16, sy + 16], fill=(255, 244, 214))
    return base, emis


def wire_texture():
    """Green diamond wire mesh with alpha (64 px = 0.1 m), as on the school fence."""
    col = (46, 110, 74)
    img = Image.new("RGBA", (64, 64), col + (0,))
    d = ImageDraw.Draw(img)
    for off in (-64, 0, 64):
        d.line([(off, 0), (off + 64, 64)], fill=col + (255,), width=7)
        d.line([(off + 64, 0), (off, 64)], fill=col + (255,), width=7)
    return img


def front_q(rect, x0, x1, y0, y1, z):
    return A.quad(rect, (x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z))


def back_q(rect, x0, x1, y0, y1, z):
    return A.quad(rect, (x1, y0, z), (x0, y0, z), (x0, y1, z), (x1, y1, z))


def disc_z(r, z, cx, cy, n=24, uv_rect=None):
    """Disc facing +Z at depth z (fan), UVs mapped into an atlas rect."""
    v = [(cx, cy, z)]
    uv = [A.uv(uv_rect, 0.5, 0.5)]
    for i in range(n):
        a = 2 * math.pi * i / n
        v.append((cx + r * math.cos(a), cy + r * math.sin(a), z))
        uv.append(A.uv(uv_rect, 0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)))
    f = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    return mesh(v, f, uv)


def make_main(seed=5):
    rng = random.Random(seed)
    base, emis = facade_atlas()
    facm = night_material("Facade", base, emis, rough=0.85)
    fac = []
    cream, grey, dark, alu, green, glow = [], [], [], [], [], []

    # ---- main block walls, per bay and floor (front +Z, back -Z), skipping the tower
    xs = [x for x in np.arange(-HL, HL, BAY) if not (-HTW <= x < HTW)]
    for f in range(4):
        y0, y1 = f * FH, (f + 1) * FH
        for x in xs:
            # front: classrooms dark, the staff room (ground floor, left of the tower) lit
            if f == 0 and -12.0 <= x < -4.0:
                r = F_LIT
            else:
                r = F_DARK[rng.randrange(3)]
            fac.append(front_q(r, x, x + BAY, y0, y1, HD))
            # back: corridor; one lit corridor bay, exit lights at the stairwell ends
            if f == 0 and x == 12.0:
                r = B_DOOR
            elif f == 1 and x in (-16.0, -12.0):
                r = B_LIT
            elif x in (-20.0, 16.0):
                r = B_EXIT
            else:
                r = B_DARK
            fac.append(back_q(r, x, x + BAY, y0, y1, -HD))
        # end walls
        fac.append(A.quad(END, (HL, y0, HD), (HL, y0, -HD), (HL, y1, -HD), (HL, y1, HD)))
        fac.append(A.quad(END, (-HL, y0, -HD), (-HL, y0, HD), (-HL, y1, HD), (-HL, y1, -HD)))

    # roof deck (two halves either side of the tower) and parapets with coping
    for sx in (-1, 1):
        xa, xb = sorted((sx * HTW, sx * HL))
        cx, w = (xa + xb) / 2, xb - xa
        grey.append(quad((xa, ROOF, HD), (xb, ROOF, HD), (xb, ROOF, -HD), (xa, ROOF, -HD)))
        # eave slab over the top-floor balcony
        grey.append(box((w, 0.18, BAL), (cx, ROOF - 0.09, HD + BAL / 2)))
        grey.append(box((w, 0.75, 0.26), (cx, ROOF + 0.3, HD + BAL - 0.13)))       # front parapet
        grey.append(box((w, 0.75, 0.26), (cx, ROOF + 0.225, -HD - 0.03)))          # back parapet
        ex = sx * (HL + 0.03)
        grey.append(box((0.26, 0.75, D + BAL + 0.06), (ex - sx * 0.1, ROOF + 0.225, BAL / 2)))
        dark.append(box((w, 0.04, 0.32), (cx, ROOF + 0.69, HD + BAL - 0.13)))       # coping
        dark.append(box((w, 0.04, 0.32), (cx, ROOF + 0.615, -HD - 0.03)))
        dark.append(box((0.32, 0.04, D + BAL + 0.12), (ex - sx * 0.1, ROOF + 0.615, BAL / 2)))

        # balconies on floors 2-4 (slab, solid parapet, aluminium handrail, end panel)
        for f in (1, 2, 3):
            y = f * FH
            grey.append(box((w, 0.18, BAL), (cx, y - 0.09, HD + BAL / 2)))
            cream.append(box((w, 1.0, 0.12), (cx, y + 0.5, HD + BAL - 0.06)))
            alu.append(box((w, 0.05, 0.08), (cx, y + 1.08, HD + BAL - 0.06)))
            for px in np.arange(xa + 0.5, xb, 2.0):
                alu.append(box((0.04, 0.06, 0.04), (px, y + 1.03, HD + BAL - 0.06)))
            cream.append(box((0.14, FH - 0.18, BAL), (sx * (HL - 0.07), y + (FH - 0.18) / 2, HD + BAL / 2)))
            # drain at the slab edge
            dark.append(box((w, 0.03, 0.04), (cx, y + 0.015, HD + BAL - 0.15)))
        # ground-floor end of the balcony stack: a fin down to the ground
        cream.append(box((0.14, FH - 0.18, BAL), (sx * (HL - 0.07), (FH - 0.18) / 2, HD + BAL / 2)))
        # downpipes on the balcony front
        for px in (sx * (HL - 0.4), sx * (HTW + 0.4)):
            dark.append(box((0.1, ROOF - 0.1, 0.1), (px, (ROOF - 0.1) / 2, HD + BAL + 0.07)))
        # back downpipes
        dark.append(box((0.1, ROOF, 0.1), (sx * 10.0, ROOF / 2, -HD - 0.06)))

        # rooftop fence (wire mesh between green posts), set in from the parapet
        fy0, fy1 = ROOF, ROOF + 1.8
        fz, bz, fx = HD + 0.6, -HD + 0.35, sx * (HL - 0.35)
        ia, ib = (xa + 0.05, xb - 0.35) if sx > 0 else (xa + 0.35, xb - 0.05)
        runs = [((ia, fz), (ib, fz)), ((ia, bz), (ib, bz)), ((fx, bz), (fx, fz))]
        for (ax, az), (bx, bz2) in runs:
            ln = math.hypot(bx - ax, bz2 - az)
            n = max(1, int(round(ln / 2.0)))
            for i in range(n + 1):
                t = i / n
                green.append(box((0.06, 1.85, 0.06), (ax + (bx - ax) * t, fy0 + 0.925, az + (bz2 - az) * t)))
            mx, mz = (ax + bx) / 2, (az + bz2) / 2
            if az == bz2:
                green.append(box((ln, 0.05, 0.05), (mx, fy1, mz)))
            else:
                green.append(box((0.05, 0.05, ln), (mx, fy1, mz)))
            tt = 0.1
            wire_q = quad((ax, fy0 + 0.05, az), (bx, fy0 + 0.05, bz2), (bx, fy1, bz2), (ax, fy1, az),
                          uv=((0, 0), (ln / tt, 0), (ln / tt, (fy1 - fy0) / tt), (0, (fy1 - fy0) / tt)))
            glow.append(wire_q)

    # ---- tower
    tz = HTD
    for f in range(1, 4):                      # front stair windows above the entrance
        fac.append(front_q(T_DARK if f != 1 else T_LIT, -HTW, HTW, f * FH, (f + 1) * FH, tz))
    for f in range(4):                         # back stair windows
        fac.append(back_q(T_LIT if f == 2 else T_DARK, -HTW, HTW, f * FH, (f + 1) * FH, -tz))
    # tower walls above the roof, side walls, and the ground-floor front around the recess
    cream.append(quad((-HTW, ROOF, tz), (HTW, ROOF, tz), (HTW, TH, tz), (-HTW, TH, tz)))
    cream.append(quad((HTW, ROOF, -tz), (-HTW, ROOF, -tz), (-HTW, TH, -tz), (HTW, TH, -tz)))
    cream.append(quad((HTW, 0, tz), (HTW, 0, -tz), (HTW, TH, -tz), (HTW, TH, tz)))
    cream.append(quad((-HTW, 0, -tz), (-HTW, 0, tz), (-HTW, TH, tz), (-HTW, TH, -tz)))
    rw, rh, rd = REC["w"] / 2, REC["h"], REC["d"]
    cream.append(quad((-HTW, 0, tz), (-rw, 0, tz), (-rw, FH, tz), (-HTW, FH, tz)))
    cream.append(quad((rw, 0, tz), (HTW, 0, tz), (HTW, FH, tz), (rw, FH, tz)))
    cream.append(quad((-rw, rh, tz), (rw, rh, tz), (rw, FH, tz), (-rw, FH, tz)))
    grey.append(quad((-HTW, 0.0, tz), (HTW, 0.0, tz), (HTW, 0.25, tz + 0.002), (-HTW, 0.25, tz + 0.002)))
    # recess: entrance glass at the back, reveals, ceiling, floor
    rz = tz - rd
    fac.append(front_q(ENTR, -rw, rw, 0.0, rh, rz))
    cream.append(quad((-rw, 0, rz), (-rw, 0, tz), (-rw, rh, tz), (-rw, rh, rz)))
    cream.append(quad((rw, 0, tz), (rw, 0, rz), (rw, rh, rz), (rw, rh, tz)))
    cream.append(quad((-rw, rh, tz), (rw, rh, tz), (rw, rh, rz), (-rw, rh, rz)))
    grey.append(quad((-rw, 0.02, tz), (rw, 0.02, tz), (rw, 0.02, rz), (-rw, 0.02, rz)))
    # flat canopy over the entrance (soffit with a downlight), max z = 6.5
    cw, cz0, cz1, cy0, cy1 = 7.2, tz, 6.5, 2.85, 3.1
    under, rest = box_split((cw, cy1 - cy0, cz1 - cz0), (0, (cy0 + cy1) / 2, (cz0 + cz1) / 2), ["bottom"])
    fac.append(remap(under, A, SOFFIT, inset=2))
    grey.append(rest)
    dark.append(box((cw + 0.04, 0.05, 0.06), (0, cy1 + 0.02, cz1 - 0.03)))
    # tower roof: parapet, coping, deck
    grey.append(quad((-HTW, TH, tz), (HTW, TH, tz), (HTW, TH, -tz), (-HTW, TH, -tz)))
    for sz in (-1, 1):
        grey.append(box((TW + 0.12, 0.6, 0.22), (0, TH + 0.25, sz * (tz - 0.05))))
        dark.append(box((TW + 0.18, 0.04, 0.28), (0, TH + 0.57, sz * (tz - 0.05))))
    for sx in (-1, 1):
        grey.append(box((0.22, 0.6, TD - 0.1), (sx * (HTW - 0.05), TH + 0.25, 0)))
        dark.append(box((0.28, 0.04, TD - 0.1), (sx * (HTW - 0.05), TH + 0.57, 0)))
    # a string course at the main roof line around the tower
    grey.append(box((TW + 0.1, 0.2, 0.1), (0, ROOF + 0.1, tz + 0.04)))
    # louvre vents on the tower sides above the roof
    for sx in (-1, 1):
        for i in range(5):
            dark.append(box((0.06, 0.05, 1.6), (sx * (HTW + 0.03), ROOF + 1.4 + i * 0.18, -2.0)))

    # ---- clock on the tower front
    ccy = ROOF + (TH - ROOF) / 2 + 0.1
    rim = trimesh.creation.cylinder(radius=1.12, segment=[(0, ccy, tz), (0, ccy, tz + 0.14)], sections=24)
    dark.append(mesh(rim.vertices, rim.faces))
    fac.append(disc_z(1.06, tz + 0.145, 0, ccy, 24, CLOCK))

    parts = [
        ("Facade", with_material(merge(fac), facm)),
        ("Wire", with_material(merge(glow), trimesh.visual.material.PBRMaterial(
            name="Wire", baseColorTexture=wire_texture(), baseColorFactor=[1.0, 1.0, 1.0, 1.0],
            metallicFactor=0.2, roughnessFactor=0.6, alphaMode="MASK", alphaCutoff=0.5, doubleSided=True))),
        solid("Cream", CREAM_F, cream, rough=0.85),
        solid("Concrete", GREY, grey, rough=0.9),
        solid("Dark", (0.32, 0.33, 0.34), dark, metal=0.2, rough=0.6),
        solid("Alu", (0.72, 0.74, 0.76), alu, metal=0.5, rough=0.4),
        solid("Green", (0.22, 0.42, 0.3), green, metal=0.3, rough=0.55),
    ]
    export(parts, "school_main")


# ================================================================ playground equipment


def net_texture():
    """White goal net, alpha-scissor (64 px tile = two 10 cm cells)."""
    col = (236, 236, 232)
    img = Image.new("RGBA", (64, 64), col + (0,))
    d = ImageDraw.Draw(img)
    for i in range(0, 64, 32):
        d.rectangle([i, 0, i + 6, 63], fill=col + (255,))
        d.rectangle([0, i, 63, i + 6], fill=col + (255,))
    return img


def shifted(meshes, dz):
    for m in meshes:
        m.vertices = np.asarray(m.vertices) + [0.0, 0.0, dz]
    return meshes


def make_goal():
    W, H, DEP, TOP = 5.0, 2.0, 1.5, 0.8
    hw = W / 2
    white = []
    for sx in (-1, 1):
        x = sx * hw
        white.append(bar((x, 0, 0), (x, H + 0.04, 0), 0.045, 8))
        white.append(bar((x, H, 0), (x, H, -TOP), 0.025, 6))
        white.append(bar((x, H, -TOP), (x, 0.03, -DEP), 0.025, 6))
        white.append(bar((x, 0.03, 0), (x, 0.03, -DEP), 0.025, 6))
    white.append(bar((-hw - 0.045, H, 0), (hw + 0.045, H, 0), 0.045, 8))
    white.append(bar((-hw, H, -TOP), (hw, H, -TOP), 0.025, 6))
    white.append(bar((-hw, 0.03, -DEP), (hw, 0.03, -DEP), 0.025, 6))
    t = 0.2
    sl = math.hypot(DEP - TOP, H)
    nets = [
        quad((-hw, H, 0), (hw, H, 0), (hw, H, -TOP), (-hw, H, -TOP), uv=((0, 0), (W / t, 0), (W / t, TOP / t), (0, TOP / t))),
        quad((-hw, 0.03, -DEP), (hw, 0.03, -DEP), (hw, H, -TOP), (-hw, H, -TOP), uv=((0, 0), (W / t, 0), (W / t, sl / t), (0, sl / t))),
    ]
    for sx in (-1, 1):
        x = sx * hw
        pts = [(x, 0.03, 0), (x, 0.03, -DEP), (x, H, -TOP), (x, H, 0)]
        uv = [(0, 0), (DEP / t, 0), (TOP / t, H / t), (0, H / t)]
        nets.append(mesh(pts, [(0, 1, 2), (0, 2, 3)], uv))
    shifted(white + nets, DEP / 2)
    netm = trimesh.visual.material.PBRMaterial(
        name="Net", baseColorTexture=net_texture(), baseColorFactor=[1.0, 1.0, 1.0, 1.0],
        metallicFactor=0.0, roughnessFactor=0.8, alphaMode="MASK", alphaCutoff=0.5, doubleSided=True)
    parts = [
        ("Net", with_material(merge(nets), netm)),
        solid("White", (0.92, 0.92, 0.9), white, metal=0.3, rough=0.45),
    ]
    export(parts, "school_goal")


def make_tetsubo():
    xs = [-2.25, -0.75, 0.75, 2.25]
    heights = [0.9, 1.1, 1.3]
    cols = [(0.16, 0.36, 0.72), (0.92, 0.76, 0.12), (0.8, 0.16, 0.14), (0.16, 0.36, 0.72)]
    parts = []
    for i, x in enumerate(xs):
        top = max(heights[max(0, i - 1)], heights[min(2, i)]) + 0.07
        post = [bar((x, 0, 0), (x, top, 0), 0.038, 8),
                bar((x, top, 0), (x, top + 0.03, 0), 0.044, 8),
                box((0.16, 0.04, 0.16), (x, 0.02, 0))]
        parts.append(solid("Post%d" % i, cols[i], post, metal=0.3, rough=0.5))
    steel = [bar((xs[i] - 0.03, h, 0), (xs[i + 1] + 0.03, h, 0), 0.0135, 8) for i, h in enumerate(heights)]
    parts.append(solid("Bar", (0.72, 0.73, 0.74), steel, metal=0.8, rough=0.3))
    export(parts, "school_tetsubo")


def make_choreidai():
    W, DP, H = 2.0, 1.2, 1.2
    hw, hd = W / 2, DP / 2
    frame, deck = [], []
    deck.append(box((W, 0.05, DP), (0, H - 0.025, 0)))
    frame.append(box((W + 0.04, 0.12, 0.04), (0, H - 0.08, hd)))           # skirt
    frame.append(box((W + 0.04, 0.12, 0.04), (0, H - 0.08, -hd)))
    for sx in (-1, 1):
        frame.append(box((0.04, 0.12, DP), (sx * hw, H - 0.08, 0)))
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.append(box((0.06, H - 0.05, 0.06), (sx * (hw - 0.03), (H - 0.05) / 2, sz * (hd - 0.03))))
            frame.append(box((0.14, 0.02, 0.14), (sx * (hw - 0.03), 0.01, sz * (hd - 0.03))))
    for y in (0.25,):
        for sz in (-1, 1):
            frame.append(box((W - 0.1, 0.04, 0.04), (0, y, sz * (hd - 0.03))))
        for sx in (-1, 1):
            frame.append(box((0.04, 0.04, DP - 0.1), (sx * (hw - 0.03), y, 0)))
    for sz in (-1, 1):                                                     # X braces on the long sides
        for sx in (-1, 1):
            frame.append(bar((sx * (hw - 0.05), 0.27, sz * (hd - 0.03)), (0, H - 0.14, sz * (hd - 0.03)), 0.015, 4))
    frame.append(box((0.04, H - 0.4, 0.04), (0, (H - 0.4) / 2 + 0.27, hd - 0.03)))
    # steps at the back (-Z): four treads with stringers and handrails
    sw, run, rise = 0.8, 0.25, H / 5
    for i in range(4):
        y = rise * (i + 1)
        z = -hd - run * (4 - i) + run / 2
        deck.append(box((sw, 0.04, run - 0.02), (0, y - 0.02, z)))
    z0, z1 = -hd - 4 * run, -hd
    for sx in (-1, 1):
        x = sx * (sw / 2 + 0.02)
        frame.append(bar((x, 0.03, z0), (x, H - 0.1, z1), 0.025, 4))
        frame.append(box((0.04, 0.08, 0.04), (x, 0.04, z0 + 0.02)))
        frame.append(bar((x, 0.0, z0 + 0.04), (x, 0.9, z0 + 0.04), 0.018, 6))
        frame.append(bar((x, 0.9, z0 + 0.04), (x, H + 0.75, z1 - 0.05), 0.018, 6))
        frame.append(bar((x, H + 0.75, z1 - 0.05), (x, H, z1 - 0.05), 0.018, 6))
    dz = -(z0 + hd) / 2
    shifted(frame + deck, dz)
    parts = [
        solid("Frame", (0.55, 0.74, 0.6), frame, metal=0.3, rough=0.55),
        solid("Deck", (0.6, 0.62, 0.6), deck, metal=0.4, rough=0.6),
    ]
    export(parts, "school_choreidai")


def make_flagpole():
    concrete = [box((0.8, 0.25, 0.8), (0, 0.125, 0)), box((0.6, 0.06, 0.6), (0, 0.28, 0))]
    pole = []
    segs = [(0.31, 3.0, 0.06), (3.0, 6.0, 0.048), (6.0, 9.0, 0.036)]
    for y0, y1, r in segs:
        pole.append(bar((0, y0, 0), (0, y1, 0), r, 10))
    pole.append(bar((0, 0.31, 0), (0, 0.5, 0), 0.075, 10))     # base collar
    pole.append(box((0.04, 0.12, 0.1), (0.07, 1.2, 0)))          # rope cleat
    pole.append(box((0.1, 0.06, 0.06), (0.04, 8.85, 0)))         # pulley housing
    ball = trimesh.creation.icosphere(subdivisions=1, radius=0.09)
    pole.append(mesh(ball.vertices + [0, 9.07, 0], ball.faces))
    rope = [bar((0.06, 1.25, 0.0), (0.06, 8.85, 0.0), 0.005, 3)]
    parts = [
        solid("Concrete", (0.62, 0.61, 0.58), concrete, rough=0.9),
        solid("Pole", (0.86, 0.87, 0.88), pole, metal=0.3, rough=0.4),
        solid("Rope", (0.85, 0.84, 0.8), rope, rough=0.9),
    ]
    export(parts, "school_flagpole")


def make_junglegym():
    g = [-1.5, -0.5, 0.5, 1.5]
    levels = [0.55, 1.2, 1.85, 2.5]
    lvl_cols = [(0.82, 0.16, 0.14), (0.94, 0.74, 0.1), (0.16, 0.42, 0.78), (0.18, 0.6, 0.32)]
    parts = []
    r = 0.022
    for li, y in enumerate(levels):
        bars = []
        for c in g:
            bars.append(bar((g[0] - 0.02, y, c), (g[-1] + 0.02, y, c), r, 6))
            bars.append(bar((c, y, g[0] - 0.02), (c, y, g[-1] + 0.02), r, 6))
        parts.append(solid("Level%d" % li, lvl_cols[li], bars, metal=0.3, rough=0.5))
    verts = []
    for x in g:
        for z in g:
            verts.append(bar((x, 0, z), (x, levels[-1] + 0.03, z), r + 0.004, 6))
    parts.append(solid("Uprights", (0.9, 0.9, 0.88), verts, metal=0.3, rough=0.5))
    export(parts, "school_junglegym")


def main():
    make_main()
    make_goal()
    make_tetsubo()
    make_choreidai()
    make_flagpole()
    make_junglegym()
    print("COLLISION_GROUNDS =", COLLISION_GROUNDS)


if __name__ == "__main__":
    main()
