"""Town models: evacuation guide signs and an evacuation map board (night scene).

    python3 -B docs/models/make_town_evac.py

Writes assets/models/town/{evac_sign_left,evac_sign_right,evac_sign_up,evac_map_board}.glb.

Conventions: Y up, metres, origin at the foot of the pole (y = 0). The printed face looks
toward +Z (a viewer stands at +Z looking -Z; the viewer's right is +X). The backs are plain
grey metal. The prints glow a little (emissive at modest strength, like retro-reflective
film catching street light) so they read at night without looking like a light box.

The sign is a free-standing "一時避難場所" guide sign: an orange pole, an orange U bracket
holding a white trapezoid panel (narrower at the top, rounded corners) and a small yellow
warning plate under it. The school name is fictional (さくら小学校).

The map board shows the route as the viewer sees it (top of the map = straight ahead):
from "現在地" on the main road go right ~12 m, up the side road ~60 m, left along the back
street ~48 m and up ~3 m into the school gate; the school and its gym are at the top left.
"""

import math
import os
import sys

import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export, merge, new_image, plain, textured, with_material  # noqa: E402

# Collision boxes in model coordinates: name -> [((sx, sy, sz), (cx, cy, cz)), ...].
# The sign panel is above head height, so only the pole collides.
COLLISION_EVAC = {
    "evac_sign_left": [((0.08, 3.0, 0.08), (0.0, 1.5, 0.0))],
    "evac_sign_right": [((0.08, 3.0, 0.08), (0.0, 1.5, 0.0))],
    "evac_sign_up": [((0.08, 3.0, 0.08), (0.0, 1.5, 0.0))],
    "evac_map_board": [
        ((0.08, 2.2, 0.08), (-0.93, 1.1, 0.0)),
        ((0.08, 2.2, 0.08), (0.93, 1.1, 0.0)),
        ((1.9, 1.3, 0.12), (0.0, 1.5, 0.03)),
    ],
}

FONT_JP = "/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf"

ORANGE = (232, 96, 28)          # print orange
POLE_ORANGE = (214, 92, 40)     # painted steel
GREEN = (0, 150, 72)            # JIS safety green
GREEN_LIGHT = (70, 178, 110)
WHITE = (250, 250, 248)
METAL = (0.55, 0.56, 0.57)

SIGN_EMISSION = 0.42            # print glow strength (white -> light grey-white)
MAP_EMISSION = 0.40

# Panel shape (metres): trapezoid, bottom 0.75 wide, top 0.58 wide, 1.0 tall.
PANEL_W, PANEL_H = 0.75, 1.0
PANEL_TOP_HW = 0.29
PANEL_BOTTOM_Y = 1.95           # panel centre at 2.45 m
PANEL_Z = 0.06                  # in front of the pole
PANEL_T = 0.012

SS = 2                          # supersampling for the drawn textures


def font(size):
    return ImageFont.truetype(FONT_JP, int(size))


def text_c(d, xy, text, size, colour, bold=0, anchor="mm"):
    """Text at xy (centred by default); bold = stroke width in pixels (same colour)."""
    d.text(xy, text, font=font(size), fill=colour, anchor=anchor,
           stroke_width=int(bold), stroke_fill=colour)


def fit_size(text, max_w, size):
    """Shrink a font size until the text fits max_w pixels."""
    while size > 6 and font(size).getlength(text) > max_w:
        size -= 1
    return size


# ---------------------------------------------------------------- geometry helpers

def seg(p0, p1, r, n=8):
    """Cylinder (for a plain material, no UVs) between two points."""
    m = trimesh.creation.cylinder(radius=r, segment=[np.asarray(p0, float), np.asarray(p1, float)], sections=n)
    m.metadata["uv"] = np.zeros((len(m.vertices), 2))
    return m


def joint(p, r):
    m = trimesh.creation.icosphere(subdivisions=1, radius=r)
    m.apply_translation(p)
    m.metadata["uv"] = np.zeros((len(m.vertices), 2))
    return m


def quad(x0, x1, y0, y1, z):
    """+Z facing rectangle with UVs 0..1."""
    v = np.array([[x0, y0, z], [x1, y0, z], [x1, y1, z], [x0, y1, z]], float)
    m = trimesh.Trimesh(v, np.array([[0, 1, 2], [0, 2, 3]]), process=False)
    m.metadata["uv"] = np.array([[0, 0], [1, 0], [1, 1], [0, 1]], float)
    return m


def panel_outline(r=0.05, n=6):
    """Rounded trapezoid outline (counter-clockwise seen from +Z), panel-local metres."""
    b, t, h = PANEL_W / 2, PANEL_TOP_HW, PANEL_H
    corners = [(-b, 0.0), (b, 0.0), (t, h), (-t, h)]
    pts = []
    for i, c in enumerate(corners):
        c = np.array(c)
        a = np.array(corners[i - 1]) - c
        bb = np.array(corners[(i + 1) % 4]) - c
        a /= np.linalg.norm(a)
        bb /= np.linalg.norm(bb)
        half = math.acos(np.clip(np.dot(a, bb), -1, 1)) / 2
        dist = r / math.tan(half)
        p_in, p_out = c + a * dist, c + bb * dist
        centre = c + (a + bb) / np.linalg.norm(a + bb) * (r / math.sin(half))
        a0 = math.atan2(p_in[1] - centre[1], p_in[0] - centre[0])
        a1 = math.atan2(p_out[1] - centre[1], p_out[0] - centre[0])
        while a1 < a0:
            a1 += 2 * math.pi
        for k in range(n + 1):
            ang = a0 + (a1 - a0) * k / n
            pts.append(centre + r * np.array([math.cos(ang), math.sin(ang)]))
    return np.array(pts)


def panel_meshes():
    """Front face (UV over the 0.75 x 1.0 rectangle) and the grey back + rim."""
    pts = panel_outline()
    n = len(pts)
    zf, zb = PANEL_Z + PANEL_T / 2, PANEL_Z - PANEL_T / 2
    y0 = PANEL_BOTTOM_Y

    def fan(z, front):
        v = [(0.0, y0 + PANEL_H / 2, z)] + [(x, y0 + y, z) for x, y in pts]
        f = [(0, 1 + i, 1 + (i + 1) % n) if front else (0, 1 + (i + 1) % n, 1 + i) for i in range(n)]
        m = trimesh.Trimesh(np.array(v), np.array(f), process=False)
        m.metadata["uv"] = np.array([((x + PANEL_W / 2) / PANEL_W, (y - y0) / PANEL_H) for x, y, _ in v])
        return m

    v, f = [], []
    for i in range(n):
        (xa, ya), (xb, yb) = pts[i], pts[(i + 1) % n]
        k = len(v)
        v += [(xa, y0 + ya, zb), (xb, y0 + yb, zb), (xb, y0 + yb, zf), (xa, y0 + ya, zf)]
        f += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
    rim = trimesh.Trimesh(np.array(v), np.array(f), process=False)
    rim.fix_normals()
    rim.metadata["uv"] = np.zeros((len(v), 2))
    return fan(zf, True), merge([fan(zb, False), rim])


def lit(name, image, strength):
    """Printed material that glows faintly with its own texture."""
    m = textured(name, image, rough=0.5)
    m.emissiveTexture = image.convert("RGB")
    m.emissiveFactor = [float(strength)] * 3
    return m


# ---------------------------------------------------------------- drawing

def pictogram(d, x, y, s, person=GREEN, disc=GREEN_LIGHT, bg=WHITE):
    """JIS evacuation-area symbol: a person running into a green disc, in an s x s box."""
    P = lambda u, v: (x + u * s, y + v * s)  # noqa: E731
    cx, cy, rx, ry = 0.60, 0.84, 0.36, 0.14
    d.ellipse([P(cx - rx, cy - ry), P(cx + rx, cy + ry)], fill=disc)
    w = max(2, int(s * 0.10))
    head = (0.60, 0.11, 0.085)
    limbs = [
        [(0.53, 0.26), (0.40, 0.52)],                    # torso
        [(0.53, 0.28), (0.68, 0.38), (0.82, 0.28)],      # front arm
        [(0.53, 0.28), (0.36, 0.34), (0.24, 0.46)],      # back arm
        [(0.40, 0.52), (0.58, 0.64), (0.60, 0.86)],      # front leg (into the disc)
        [(0.40, 0.52), (0.28, 0.70), (0.08, 0.72)],      # back leg
    ]

    def stroke(colour, width):
        for line in limbs:
            pts = [P(*p) for p in line]
            d.line(pts, fill=colour, width=width)
            for p in pts:
                d.ellipse([p[0] - width / 2, p[1] - width / 2, p[0] + width / 2, p[1] + width / 2], fill=colour)
        hr = head[2] * s + (width - w) / 2
        hx, hy = P(head[0], head[1])
        d.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=colour)

    stroke(bg, w + max(2, int(s * 0.05)))   # halo where the figure crosses the disc
    stroke(person, w)


def arrow(d, kind, cx, cy, colour, k):
    """Bold arrow centred at cx, cy. kind: left / right / up. k = pixels per metre."""
    if kind == "up":
        L, shaft, head_w, head_l = 0.20, 0.08, 0.22, 0.10
        top, bot = cy - L / 2 * k, cy + L / 2 * k
        d.rectangle([cx - shaft / 2 * k, top + head_l * k * 0.9, cx + shaft / 2 * k, bot], fill=colour)
        d.polygon([(cx, top), (cx + head_w / 2 * k, top + head_l * k), (cx - head_w / 2 * k, top + head_l * k)],
                  fill=colour)
        return
    L, shaft, head_w, head_l = 0.56, 0.065, 0.17, 0.15
    sgn = 1 if kind == "right" else -1
    tip = cx + sgn * L / 2 * k
    tail = cx - sgn * L / 2 * k
    neck = tip - sgn * head_l * k
    x0, x1 = sorted((tail, neck + sgn * 2))
    d.rectangle([x0, cy - shaft / 2 * k, x1, cy + shaft / 2 * k], fill=colour)
    d.polygon([(tip, cy), (neck, cy - head_w / 2 * k), (neck, cy + head_w / 2 * k)], fill=colour)


def tex_panel_base():
    """Panel print without the arrow, at SS x resolution. Returns (image, px per metre)."""
    W, H = 384 * SS, 512 * SS
    k = W / PANEL_W
    img = new_image(W, H, WHITE)
    d = ImageDraw.Draw(img)
    mid = W / 2
    text_c(d, (mid, 0.085 * k), "一時避難場所", 0.088 * k, ORANGE, bold=0.004 * k)
    small, grey = 0.026 * k, (60, 60, 60)
    text_c(d, (mid - 0.12 * k, 0.160 * k), "ひなんばしょ", small, grey)
    text_c(d, (mid - 0.12 * k, 0.195 * k), "避難場所", small, grey)
    text_c(d, (mid + 0.13 * k, 0.178 * k), "Evacuation Area", small, grey)
    s = 0.33 * k
    pictogram(d, mid - s / 2, 0.235 * k, s)
    name_px = fit_size("さくら小学校", 0.64 * k, int(0.098 * k))
    text_c(d, (mid, 0.655 * k), "さくら小学校", name_px, ORANGE, bold=0.004 * k)
    text_c(d, (mid, 0.730 * k), "Sakura Elementary School", 0.033 * k, ORANGE, bold=0.0012 * k)
    return img, k


def tex_panel(kind, base):
    """Add one arrow to the shared panel print and downsample."""
    img, k = base
    img = img.copy()
    arrow(ImageDraw.Draw(img), kind, img.width / 2, (PANEL_H - 0.13) * k, ORANGE, k)
    return img.resize((img.width // SS, img.height // SS), Image.LANCZOS)


def flood_icon(d, x, y, s):
    """Small pictogram: a person in rain over flood water, crossed out."""
    d.rectangle([x, y, x + s, y + s], fill=(255, 255, 255), outline=(40, 40, 40), width=max(1, int(s * 0.03)))
    w = max(2, int(s * 0.07))
    blue, ink, red = (30, 90, 200), (20, 20, 20), (220, 30, 30)
    for i, yy in enumerate((0.70, 0.84)):
        pts = [(x + s * (0.08 + 0.84 * t / 20), y + s * (yy + 0.05 * math.sin(t / 20 * 4 * math.pi + i)))
               for t in range(21)]
        d.line(pts, fill=blue, width=w)
    for u in (0.15, 0.3, 0.45, 0.62, 0.78):
        d.line([(x + s * u, y + s * 0.10), (x + s * (u - 0.05), y + s * 0.24)], fill=blue, width=max(1, w // 2))
    hx, hy = x + s * 0.5, y + s * 0.33
    d.ellipse([hx - s * 0.06, hy - s * 0.06, hx + s * 0.06, hy + s * 0.06], fill=ink)
    d.line([(hx, hy + s * 0.06), (hx - s * 0.03, y + s * 0.56)], fill=ink, width=w)
    d.line([(hx - s * 0.03, y + s * 0.56), (hx + s * 0.08, y + s * 0.68)], fill=ink, width=w)
    d.line([(hx - s * 0.03, y + s * 0.56), (hx - s * 0.12, y + s * 0.68)], fill=ink, width=w)
    d.line([(hx - s * 0.12, y + s * 0.45), (hx + s * 0.12, y + s * 0.42)], fill=ink, width=w)
    r = s * 0.44
    d.ellipse([x + s / 2 - r, y + s / 2 - r, x + s / 2 + r, y + s / 2 + r], outline=red, width=w)
    o = r * 0.707
    d.line([(x + s / 2 - o, y + s / 2 - o), (x + s / 2 + o, y + s / 2 + o)], fill=red, width=w)


SUB_W, SUB_H = 0.60, 0.20


def tex_subplate():
    W, H = 384 * SS, 128 * SS
    k = W / SUB_W
    img = new_image(W, H, (250, 214, 30))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, W - 3, H - 3], outline=(40, 40, 40), width=int(0.004 * k))
    s = 0.15 * k
    flood_icon(d, 0.022 * k, (H - s) / 2, s)
    x0 = 0.19 * k
    ink = (20, 20, 20)
    lines = ["台風や大雨による洪水のときは", "屋外に避難できません。"]
    sz = fit_size(lines[0], W - x0 - 0.02 * k, int(0.040 * k))
    d.text((x0, 0.025 * k), lines[0], font=font(sz), fill=ink, stroke_width=1, stroke_fill=ink)
    d.text((x0, 0.075 * k), lines[1], font=font(sz), fill=ink, stroke_width=1, stroke_fill=ink)
    d.text((x0, 0.135 * k), "Not for use in floods", font=font(int(0.032 * k)), fill=ink)
    return img.resize((W // SS, H // SS), Image.LANCZOS)


# ---------------------------------------------------------------- the sign

def sign_static():
    """Everything but the printed faces: pole, bracket, clamps, grey backs."""
    orange = [seg((0, 0, 0), (0, 3.0, 0), 0.030, n=10), joint((0, 3.0, 0), 0.030)]
    # U bracket: bottom bar with rounded bends, side posts flaring a little outward.
    zb = PANEL_Z - 0.03
    yb = PANEL_BOTTOM_Y - 0.09
    r = 0.016
    path = [(-0.47, 3.0), (-0.44, 2.30), (-0.42, yb + 0.07), (-0.36, yb), (0.36, yb), (0.42, yb + 0.07),
            (0.44, 2.30), (0.47, 3.0)]
    for (xa, ya), (xb, yb2) in zip(path, path[1:]):
        orange.append(seg((xa, ya, zb), (xb, yb2, zb), r))
    for x, y in path:
        orange.append(joint((x, y, zb), r))
    orange.append(seg((0, yb - 0.05, 0), (0, yb + 0.05, 0), 0.042, n=10))   # collar on the pole
    orange.append(seg((0, yb, 0), (0, yb, zb), 0.02))
    # clamp tabs from the posts to the panel edge (4 points)
    for y in (0.20, 0.86):
        yy = PANEL_BOTTOM_Y + y
        hw = PANEL_W / 2 - (PANEL_W / 2 - PANEL_TOP_HW) * y
        post_x = float(np.interp(yy, [yb + 0.07, 2.30, 3.0], [0.42, 0.44, 0.47]))
        for sgn in (-1, 1):
            x0, x1 = sgn * (hw - 0.035), sgn * (post_x + 0.01)
            for dz in (PANEL_T / 2 + 0.004, -PANEL_T / 2 - 0.004):
                orange.append(box((abs(x1 - x0), 0.035, 0.008), ((x0 + x1) / 2, yy, PANEL_Z + dz)))
            orange.append(box((0.025, 0.04, 0.04), (sgn * post_x, yy, zb + 0.005)))
    # pole-to-panel back brackets
    for y in (2.15, 2.75):
        orange.append(box((0.10, 0.04, PANEL_Z - PANEL_T / 2), (0, y, (PANEL_Z - PANEL_T / 2) / 2)))

    front, back = panel_meshes()
    # sub-plate under the bracket, on the front of the pole
    sy, sz = PANEL_BOTTOM_Y - 0.25, 0.040
    sub_back = box((SUB_W, SUB_H, 0.006), (0, sy, sz))
    sub_front = quad(-SUB_W / 2, SUB_W / 2, sy - SUB_H / 2, sy + SUB_H / 2, sz + 0.0031)
    for dy in (0.05, -0.05):
        orange.append(box((0.08, 0.03, sz - 0.003), (0, sy + dy, (sz - 0.003) / 2)))
    parts = [
        ("pole", with_material(merge(orange), plain("evac_orange", [c / 255 for c in POLE_ORANGE], 0.3, 0.55))),
        ("back", with_material(merge([back, sub_back]), plain("evac_back", METAL, 0.6, 0.5))),
    ]
    return parts, front, sub_front


def evac_signs():
    base = tex_panel_base()
    sub_img = tex_subplate()
    for kind in ("left", "right", "up"):
        parts, front, sub_front = sign_static()
        parts.append(("panel", with_material(front, lit("evac_panel", tex_panel(kind, base), SIGN_EMISSION))))
        parts.append(("subplate", with_material(sub_front, lit("evac_subplate", sub_img, SIGN_EMISSION))))
        export(parts, "evac_sign_" + kind)


# ---------------------------------------------------------------- the map board

BOARD_W, BOARD_H, BOARD_Y = 1.8, 1.2, 0.9


def tex_map():
    """Map print, 512 x 342 (1.8 x 1.2 m). Pixel coordinates below are in final pixels."""
    W, H = 512, 342
    S = SS
    img = new_image(W * S, H * S, (236, 236, 230))
    d = ImageDraw.Draw(img)
    R = lambda x0, y0, x1, y1: [x0 * S, y0 * S, x1 * S, y1 * S]  # noqa: E731
    ink, red, rc = (30, 30, 30), (220, 20, 20), (0, 160, 60)

    # header
    d.rectangle(R(0, 0, W, 40), fill=GREEN)
    text_c(d, (14 * S, 21 * S), "周辺避難場所案内図", 24 * S, (255, 255, 255), bold=S // 2, anchor="lm")
    text_c(d, ((W - 14) * S, 21 * S), "Evacuation Area Map", 17 * S, (255, 255, 255), bold=S // 2, anchor="rm")

    # map area: blocks between roads
    mx0, my0, mx1, my1 = 6, 44, W - 6, H - 6
    road = (252, 252, 250)
    d.rectangle(R(mx0, my0, mx1, my1), fill=road)
    yah = (282, 262)                     # you are here, on the main road
    side_x = yah[0] + 31                 # ~12 m to the right
    back_y = 107                         # ~60 m up
    gate_x = side_x - 124                # ~48 m to the left
    xs = [mx0, 62, side_x, 410, mx1]
    ys = [my0, back_y, 196, yah[1], 306, my1]
    cols = [(214, 206, 186), (206, 206, 204), (220, 212, 192), (200, 200, 198)]
    i = 0
    for xa, xb in zip(xs, xs[1:]):
        for ya, yb in zip(ys, ys[1:]):
            i += 1
            n = max(1, int((xb - xa) / 42))
            for j in range(n):
                x0 = xa + (xb - xa) * j / n
                x1 = xa + (xb - xa) * (j + 1) / n
                d.rectangle(R(x0 + 2, ya + 2, x1 - 2, yb - 2), fill=cols[(i + j) % 4])
    roads = [  # (x0, y0, x1, y1, width)
        (mx0, yah[1], mx1, yah[1], 16),      # main road
        (side_x, my0, side_x, my1, 9),       # side road
        (mx0, back_y, mx1, back_y, 8),       # back street
        (62, my0, 62, my1, 7),
        (410, my0, 410, my1, 8),
        (side_x, 196, mx1, 196, 7),
        (mx0, 196, side_x, 196, 6),
        (mx0, 306, mx1, 306, 6),
        (150, back_y, 150, yah[1], 5),
    ]
    for x0, y0, x1, y1, w in roads:
        h = w / 2
        d.rectangle(R(min(x0, x1) - h, min(y0, y1) - h, max(x0, x1) + h, max(y0, y1) + h), fill=road)
    for dy in (-8, 8):
        d.line([(mx0 * S, (yah[1] + dy) * S), (mx1 * S, (yah[1] + dy) * S)], fill=(170, 170, 170), width=S)

    # school lot (top left of the route) with the gym
    lot = (70, my0 + 4, 304, back_y - 6)
    d.rectangle(R(*lot), fill=(170, 214, 160), outline=GREEN, width=2 * S)
    gym = (76, my0 + 9, 186, back_y - 30)
    d.rectangle(R(*gym), fill=(50, 140, 80), outline=(20, 90, 50), width=S)
    gx = (gym[0] + gym[2]) / 2 * S
    text_c(d, (gx, (gym[1] + 10) * S), "体育館", 13 * S, (255, 255, 255), bold=S // 2)
    text_c(d, (gx, (gym[1] + 24) * S), "(指定避難所)", 11 * S, (255, 255, 255))
    d.rectangle(R(236, my0 + 9, 298, my0 + 28), fill=(150, 190, 145), outline=(90, 140, 90), width=S)
    text_c(d, (232 * S, (back_y - 18) * S), "さくら小学校", 14 * S, (0, 90, 40), bold=S // 2)
    pictogram(d, 196 * S, (my0 + 6) * S, 30 * S, bg=(170, 214, 160))
    d.rectangle(R(gate_x - 9, back_y - 8, gate_x + 9, back_y - 5), fill=(90, 90, 90))   # gate

    # route: right, up, left, up into the gate
    route = [(yah[0] - 2, yah[1]), (side_x, yah[1]), (side_x, back_y), (gate_x, back_y), (gate_x, back_y - 14)]
    d.line([(x * S, y * S) for x, y in route], fill=rc, width=7 * S, joint="curve")
    for (xa, ya), (xb, yb) in zip(route, route[1:]):
        L = math.hypot(xb - xa, yb - ya)
        ux, uy = (xb - xa) / L, (yb - ya) / L
        marks = [1.0] if L < 20 else ([0.55] if L < 60 else [0.3, 0.7])
        for t in marks:
            px, py = xa + (xb - xa) * t, ya + (yb - ya) * t
            if L < 20:   # last leg: a solid green arrowhead at the gate
                tri = [(px + ux * 6, py + uy * 6), (px - uy * 9, py + ux * 9), (px + uy * 9, py - ux * 9)]
                d.polygon([(a * S, b * S) for a, b in tri], fill=rc)
                continue
            tri = [(px + ux * 6, py + uy * 6), (px - ux * 4 - uy * 5, py - uy * 4 + ux * 5),
                   (px - ux * 4 + uy * 5, py - uy * 4 - ux * 5)]
            d.polygon([(a * S, b * S) for a, b in tri], fill=rc)
            tri = [(px + ux * 4, py + uy * 4), (px - ux * 2 - uy * 3, py - uy * 2 + ux * 3),
                   (px - ux * 2 + uy * 3, py - uy * 2 - ux * 3)]
            d.polygon([(a * S, b * S) for a, b in tri], fill=(255, 255, 255))

    # you are here
    x, y = yah
    d.ellipse(R(x - 9, y - 9, x + 9, y + 9), fill=(255, 255, 255))
    d.ellipse(R(x - 7, y - 7, x + 7, y + 7), fill=red)
    d.rectangle(R(x - 50, y + 12, x + 26, y + 42), fill=(255, 255, 255), outline=red, width=S)
    text_c(d, ((x - 12) * S, (y + 21) * S), "現在地", 13 * S, red, bold=S // 2)
    text_c(d, ((x - 12) * S, (y + 35) * S), "You are here", 10 * S, red)

    # legend (bottom left)
    d.rectangle(R(10, 276, 222, 334), fill=(255, 255, 255), outline=(80, 80, 80), width=S)
    pictogram(d, 14 * S, 279 * S, 24 * S, bg=(255, 255, 255))
    d.text((42 * S, 280 * S), "避難場所", font=font(11 * S), fill=ink)
    d.text((42 * S, 293 * S), "Evacuation Area", font=font(9 * S), fill=ink)
    d.line(R(124, 287, 144, 287), fill=rc, width=5 * S)
    d.text((148 * S, 280 * S), "避難経路", font=font(11 * S), fill=ink)
    d.text((148 * S, 293 * S), "Route", font=font(9 * S), fill=ink)
    d.line(R(14, 312, 218, 312), fill=(200, 200, 200), width=S)
    d.text((16 * S, 316 * S), "避難場所まで 約170m / approx. 170 m", font=font(11 * S), fill=ink,
           stroke_width=S // 2, stroke_fill=ink)
    d.rectangle(R(mx0, my0, mx1, my1), outline=(90, 90, 90), width=S)
    return img.resize((W, H), Image.LANCZOS)


def evac_map_board():
    legs = [box((0.06, 2.2, 0.06), (sx, 1.1, 0.0)) for sx in (-0.93, 0.93)]
    zf = 0.05
    cap_y = BOARD_Y + BOARD_H + 0.04
    frame = [
        box((BOARD_W + 0.08, BOARD_H + 0.08, 0.04), (0, BOARD_Y + BOARD_H / 2, zf - 0.02)),
        box((BOARD_W + 0.22, 0.04, 0.24), (0, cap_y + 0.06, 0.02)),     # roof cap
        box((BOARD_W + 0.12, 0.06, 0.12), (0, cap_y + 0.02, 0.0)),
        box((1.86, 0.05, 0.03), (0, 0.45, 0.0)),                        # low crossbar
    ]
    face = quad(-BOARD_W / 2, BOARD_W / 2, BOARD_Y, BOARD_Y + BOARD_H, zf + 0.001)
    parts = [
        ("frame", with_material(merge(legs + frame), plain("map_frame", (0.38, 0.40, 0.42), 0.5, 0.5))),
        ("map", with_material(face, lit("evac_map", tex_map(), MAP_EMISSION))),
    ]
    export(parts, "evac_map_board")


if __name__ == "__main__":
    evac_signs()
    evac_map_board()
