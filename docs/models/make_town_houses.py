"""Generate the Japanese detached houses (ikkodate) for the town.

    pip install numpy trimesh pillow pygltflib
    python3 -B docs/models/make_town_houses.py

Writes assets/models/town/house_a.glb, house_b.glb, house_c.glb.

Each model is one house on its lot. The lot is centred on x = 0, z = 0, stands on
y = 0 and its front (street side, with a low wall and a gate gap) faces +Z.
  house_a: 2-storey, beige siding, dark grey gable roof (ridge along X), balcony.
           Lot 10 x 10 m.
  house_b: 2-storey, white siding with dark brown trim, brown hip roof (ridge along Z),
           bay window. Lot 10 x 10 m.
  house_c: modern cube house, charcoal metal siding with wood panels, flat roof with a
           parapet, carport on the right (+X). Lot 12 x 10 m (wider for the carport).
"""

import os
import sys

import numpy as np
import trimesh
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export, merge, new_image, plain, prism_roof, textured, with_material  # noqa: E402

RNG = np.random.default_rng(7)


# ---------------------------------------------------------------- textures --

def siding_image(colour, size=256, boards=10, joint=0.55):
    """Horizontal lap siding: one tile = 2 m x 2 m, `boards` boards high."""
    img = new_image(size, size, colour)
    d = ImageDraw.Draw(img)
    bh = size / boards
    c = np.array(colour, float)
    for i in range(boards):
        y0 = int(i * bh)
        y1 = int((i + 1) * bh)
        for y in range(y0, y1):
            t = (y - y0) / max(1, y1 - y0)
            col = c * (1.02 - 0.07 * t) * (1 + RNG.normal(0, 0.004))
            d.line([(0, y), (size, y)], fill=tuple(int(min(255, v)) for v in col))
        d.line([(0, y1 - 1), (size, y1 - 1)], fill=tuple(int(v * joint) for v in c))
        d.line([(0, y1 - 2), (size, y1 - 2)], fill=tuple(int(v * 0.8) for v in c))
        # Butt joints between board lengths.
        for _ in range(1):
            x = int(RNG.integers(0, size))
            d.line([(x, y0), (x, y1 - 2)], fill=tuple(int(v * 0.8) for v in c))
    return img


def rib_siding_image(colour, size=256, ribs=10):
    """Vertical ribbed metal siding (galvalume): one tile = 2 m x 2 m."""
    img = new_image(size, size, colour)
    d = ImageDraw.Draw(img)
    c = np.array(colour, float)
    w = size / ribs
    for i in range(ribs):
        x0 = int(i * w)
        d.rectangle([x0, 0, x0 + 3, size], fill=tuple(int(min(255, v * 1.35)) for v in c))
        d.rectangle([x0 + 4, 0, x0 + 5, size], fill=tuple(int(v * 0.6) for v in c))
    return img


def wood_image(size=256, boards=8):
    """Vertical wood-look panels: one tile = 1.6 m x 2 m."""
    img = new_image(size, size, (150, 100, 62))
    a = np.array(img, float)
    for i in range(boards):
        x0, x1 = int(i * size / boards), int((i + 1) * size / boards)
        tone = 1 + RNG.normal(0, 0.06)
        a[:, x0:x1] *= tone
        grain = np.sin(np.linspace(0, 40 + 10 * RNG.random(), size))[:, None, None] * 0.05
        a[:, x0:x1] *= 1 + grain
        a[:, x1 - 2:x1] *= 0.55
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def roof_image(colour, size=256, rows=4):
    """Slate shingles (colonial roof): one tile = 1 m x 1 m, rows run along the eave."""
    img = new_image(size, size, colour)
    d = ImageDraw.Draw(img)
    c = np.array(colour, float)
    rh = size / rows
    sw = size / 3
    for r in range(rows):
        y0 = int(r * rh)
        off = (r % 2) * sw / 2
        for k in range(-1, 4):
            x0 = int(k * sw + off)
            tone = 1 + RNG.normal(0, 0.06)
            d.rectangle([x0, y0, int(x0 + sw), int(y0 + rh)], fill=tuple(int(min(255, v * tone)) for v in c))
            d.line([(x0, y0), (x0, int(y0 + rh))], fill=tuple(int(v * 0.5) for v in c), width=2)
        # Shadow under the shingle above (lower edge of the row = top in v).
        d.rectangle([0, int(y0 + rh) - 5, size, int(y0 + rh) - 1], fill=tuple(int(v * 0.55) for v in c))
    return img


def glass_image(frame, mullion=True, size=256):
    """Window: aluminium frame, dark blue-grey glass with a soft sky reflection."""
    a = np.zeros((size, size, 3), float)
    yy, xx = np.mgrid[0:size, 0:size] / size
    base = np.array([52, 64, 78], float)
    sky = np.array([150, 170, 190], float)
    t = np.clip(1 - yy * 1.3, 0, 1)[..., None] * 0.35          # lighter towards the top
    streak = np.exp(-((xx + yy * 0.7 - 0.55) / 0.12) ** 2)[..., None] * 0.35
    streak2 = np.exp(-((xx + yy * 0.7 - 0.95) / 0.05) ** 2)[..., None] * 0.25
    a[:] = base + (sky - base) * np.clip(t + streak + streak2, 0, 1)
    img = Image.fromarray(a.astype(np.uint8))
    d = ImageDraw.Draw(img)
    f = tuple(frame)
    fd = tuple(int(v * 0.7) for v in frame)
    b = 10
    d.rectangle([0, 0, size - 1, b], fill=f)
    d.rectangle([0, size - b - 1, size - 1, size - 1], fill=f)
    d.rectangle([0, 0, b, size - 1], fill=f)
    d.rectangle([size - b - 1, 0, size - 1, size - 1], fill=f)
    d.line([(b, size - b - 2), (size - b, size - b - 2)], fill=fd, width=2)
    if mullion:
        m = size // 2
        d.rectangle([m - 6, 0, m + 6, size - 1], fill=f)
        d.line([(m, b), (m, size - b)], fill=fd, width=2)
    return img


GLASS_COLS, GLASS_ROWS = 4, 2
# Cells of the glass atlas (column, row from the top). Each window box samples one cell.
DARK, DARK_CURTAIN, LIT_WARM, LIT_LACE, LIT_DIM, PORCH, INTERCOM, PLATE = range(8)


def _soft_box(size, x0, y0, x1, y1, blur):
    """0..1 mask of a rectangle (pixels) with soft edges."""
    yy, xx = np.mgrid[0:size, 0:size].astype(float)
    mx = np.clip((xx - x0) / blur, 0, 1) * np.clip((x1 - xx) / blur, 0, 1)
    my = np.clip((yy - y0) / blur, 0, 1) * np.clip((y1 - yy) / blur, 0, 1)
    return mx * my


def _curtain(size, colour, glow, seed, gap=None, lace=False):
    """Drawn curtain lit from inside: (base, emission) float arrays, soft gradient.

    The room light is near the ceiling, so the curtain is brightest high up and in the
    middle, with soft vertical folds. gap = (x0, x1) fraction of a lit gap between the two
    curtains (the bare room light shows through brighter there)."""
    r = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:size, 0:size] / size
    light = 0.55 + 0.45 * np.exp(-((xx - 0.5) / 0.55) ** 2) * np.clip(1.15 - yy * 0.9, 0, 1)
    folds = 1 + 0.10 * np.sin(xx * np.pi * (14 + 4 * r.random()) + r.random() * 6)
    if lace:
        folds += 0.05 * np.sin(xx * 120) * np.sin(yy * 90)
    k = (light * folds)[..., None]
    if gap is not None:
        g = np.exp(-((xx - (gap[0] + gap[1]) / 2) / ((gap[1] - gap[0]) / 2 + 1e-3)) ** 6)[..., None]
        k = k + g * 0.45
    base = np.clip(np.array(colour, float) * (0.6 + 0.4 * k), 0, 255)
    emis = np.clip(np.array(glow, float) * k, 0, 255)
    return base, emis


def glass_atlas(frame, mullion=True, number="1", seed=0):
    """Glass atlas for one house: base colour and emission (night), 4 x 2 cells of 256 px.

    Row 0: dark glass, dark glass with a closed curtain, warm lit curtain, lit lace curtain.
    Row 1: dimly lit window, porch light, intercom pad, house-number plate.
    The emission is black everywhere except the lit parts (frames stay black)."""
    S = 256
    base = Image.new("RGB", (S * GLASS_COLS, S * GLASS_ROWS))
    emis = Image.new("RGB", (S * GLASS_COLS, S * GLASS_ROWS))
    dark = glass_image(frame, mullion, S)
    da = np.array(dark, float)
    # Mask of the glass area inside the frame (1 = pane).
    b = 11
    pane = np.zeros((S, S), bool)
    pane[b:S - b - 1, b:S - b - 1] = True
    if mullion:
        pane[:, S // 2 - 7:S // 2 + 7] = False
    pane3 = pane[..., None]

    def put(cell, img_b, img_e=None):
        c, r = cell % GLASS_COLS, cell // GLASS_COLS
        base.paste(Image.fromarray(np.clip(img_b, 0, 255).astype(np.uint8)), (c * S, r * S))
        if img_e is not None:
            emis.paste(Image.fromarray(np.clip(img_e, 0, 255).astype(np.uint8)), (c * S, r * S))

    zero = np.zeros((S, S, 3))
    put(DARK, da, zero)
    # Closed curtain in a dark room: the glass reflection over a muted curtain.
    cb, _ = _curtain(S, (120, 112, 100), (0, 0, 0), seed + 1)
    put(DARK_CURTAIN, np.where(pane3, da * 0.6 + cb * 0.25, da), zero)
    # Warm lit curtains (beige / cream), each house a slightly different tint.
    tints = [((214, 190, 150), (255, 178, 98)), ((206, 196, 170), (255, 196, 122)),
             ((220, 178, 140), (255, 162, 84))]
    col, glow = tints[seed % 3]
    cb, ce = _curtain(S, col, glow, seed + 2, gap=(0.46, 0.54) if seed % 2 else None)
    put(LIT_WARM, np.where(pane3, cb * 0.75 + da * 0.25, da), np.where(pane3, ce, 0))
    cb, ce = _curtain(S, (236, 226, 204), (255, 206, 140), seed + 3, lace=True)
    put(LIT_LACE, np.where(pane3, cb * 0.75 + da * 0.25, da), np.where(pane3, ce, 0))
    cb, ce = _curtain(S, (190, 170, 140), (112, 74, 40), seed + 4)
    put(LIT_DIM, np.where(pane3, cb * 0.6 + da * 0.4, da), np.where(pane3, ce, 0))
    # Porch light: frosted warm-white shade on a dark metal base.
    lamp = np.zeros((S, S, 3)) + (60, 58, 56)
    m = _soft_box(S, 24, 24, S - 24, S - 24, 40)[..., None]
    lamp_b = lamp * (1 - m) + np.array((250, 240, 220)) * m
    lamp_e = np.array((255, 214, 150)) * (0.35 + 0.65 * m)
    lamp_e[:16] = lamp_e[-16:] = 0
    lamp_e[:, :16] = lamp_e[:, -16:] = 0
    put(PORCH, lamp_b, lamp_e)
    # Intercom: grey pad, camera lens on top, lit call button and a faint name strip.
    ib = Image.new("RGB", (S, S), (70, 72, 76))
    ie = Image.new("RGB", (S, S), (0, 0, 0))
    d, e = ImageDraw.Draw(ib), ImageDraw.Draw(ie)
    d.rounded_rectangle([14, 14, S - 14, S - 14], radius=24, fill=(196, 198, 200))
    d.ellipse([S / 2 - 22, 40, S / 2 + 22, 84], fill=(20, 22, 26))
    for y in range(104, 146, 10):
        d.line([(80, y), (S - 80, y)], fill=(120, 122, 126), width=4)
    d.ellipse([S / 2 - 36, 160, S / 2 + 36, 232], fill=(240, 244, 250))
    e.ellipse([S / 2 - 36, 160, S / 2 + 36, 232], fill=(150, 200, 255))
    e.ellipse([S / 2 - 26, 170, S / 2 + 26, 222], fill=(220, 240, 255))
    e.ellipse([S / 2 - 8, 56, S / 2 + 8, 70], fill=(40, 70, 40))     # standby LED
    put(INTERCOM, np.array(ib, float), np.array(ie, float))
    # House-number plate: cream plate, dark digits, dimly backlit.
    pb = Image.new("RGB", (S, S), (64, 60, 56))
    pe = Image.new("RGB", (S, S), (0, 0, 0))
    d, e = ImageDraw.Draw(pb), ImageDraw.Draw(pe)
    d.rectangle([12, 12, S - 12, S - 12], fill=(236, 228, 206))
    e.rectangle([12, 12, S - 12, S - 12], fill=(120, 104, 76))
    try:
        from PIL import ImageFont
        f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 150)
    except OSError:
        f = None
    for dd in (d, e):
        l, t, rr, bb = dd.textbbox((0, 0), number, font=f)
        dd.text(((S - (rr - l)) / 2 - l, (S - (bb - t)) / 2 - t), number, font=f, fill=(40, 34, 30))
    put(PLATE, np.array(pb, float), np.array(pe, float))
    return base, emis


def atlas_uv(mesh, cell, eps=3.0 / 256):
    """Point a box's UVs (0..1 per pane) at one cell of the glass atlas."""
    c, r = cell % GLASS_COLS, cell // GLASS_COLS
    uv = np.clip(mesh.metadata["uv"], 0, 1) * (1 - 2 * eps) + eps
    uv[:, 0] = (uv[:, 0] + c) / GLASS_COLS
    uv[:, 1] = (uv[:, 1] + (GLASS_ROWS - 1 - r)) / GLASS_ROWS
    mesh.metadata["uv"] = uv
    return mesh


def glass_material(base, emis):
    m = textured("glass", base, metal=0.2, rough=0.15)
    m.emissiveTexture = emis.convert("RGB")
    m.emissiveFactor = [1.0, 1.0, 1.0]
    return m


def block_image(colour=(178, 176, 170), size=256):
    """Concrete block wall: one tile = 1.6 m x 0.8 m (blocks 0.4 x 0.2 m)."""
    img = new_image(size, size // 2, colour)
    d = ImageDraw.Draw(img)
    c = np.array(colour, float)
    bw, bh = size / 4, size / 8
    for r in range(4):
        off = (r % 2) * bw / 2
        for k in range(-1, 5):
            x0 = int(k * bw + off)
            tone = 1 + RNG.normal(0, 0.03)
            d.rectangle([x0 + 1, int(r * bh) + 1, int(x0 + bw) - 1, int((r + 1) * bh) - 1],
                        fill=tuple(int(min(255, v * tone)) for v in c))
    return img


# ------------------------------------------------------------------ helpers --

class Parts:
    """Collects meshes per material and merges them at the end (one mesh per material)."""

    def __init__(self):
        self.mats = {}
        self.meshes = {}

    def mat(self, key, material):
        self.mats[key] = material
        self.meshes.setdefault(key, [])

    def add(self, key, mesh):
        self.meshes[key].append(mesh)

    def box(self, key, size, center, tile=(1.0, 1.0), cell=None):
        if key == "glass":
            if cell is None:
                cell = self.next_cell()
            self.add(key, atlas_uv(box(size, center, tile), cell))
            return
        self.add(key, box(size, center, tile))

    lit_pattern = None

    def next_cell(self):
        """Lit or dark for the next window, from the house's own pattern (cycled)."""
        self._i = getattr(self, "_i", -1) + 1
        return self.lit_pattern[self._i % len(self.lit_pattern)]

    def result(self):
        out = []
        for key, ms in self.meshes.items():
            if ms:
                out.append((key, with_material(merge(ms), self.mats[key])))
        return out


def _mesh(verts, faces, uv):
    m = trimesh.Trimesh(np.array(verts, float), np.array(faces), process=False)
    m.metadata["uv"] = np.array(uv, float)
    return m


def roof_slab(parts, poly, thick, top_key, under_key, edge_key, side_edges, tile=(1.0, 1.0)):
    """A planar roof face given by its top outline `poly` (convex, eave edge first),
    with a vertical thickness: textured top, soffit underneath, fascia on `side_edges`."""
    p = np.array(poly, float)
    e = p[1] - p[0]
    U = e / np.linalg.norm(e)
    n = np.cross(p[1] - p[0], p[2] - p[0])
    n /= np.linalg.norm(n)
    if n[1] < 0:
        n = -n
    V = np.cross(n, U)
    if np.dot(V, p.mean(0) - p[0]) < 0:
        V = -V
    uv = [(np.dot(q - p[0], U) / tile[0], np.dot(q - p[0], V) / tile[1]) for q in p]
    k = len(p)
    tri = [(0, i, i + 1) for i in range(1, k - 1)]

    def wind(verts, faces, want):
        out = []
        for f in faces:
            a, b, c = (np.array(verts[i]) for i in f)
            if np.dot(np.cross(b - a, c - a), want) < 0:
                f = (f[0], f[2], f[1])
            out.append(f)
        return out

    parts.add(top_key, _mesh(p, wind(p, tri, n), uv))
    q = p - [0, thick, 0]
    parts.add(under_key, _mesh(q, wind(q, tri, -n), uv))
    cen = p.mean(0)
    for i in side_edges:
        a, b = p[i], p[(i + 1) % k]
        v = [a, b, b - [0, thick, 0], a - [0, thick, 0]]
        mid = (a + b) / 2
        out = mid - cen
        out[1] = 0
        L = float(np.linalg.norm(b - a))
        parts.add(edge_key, _mesh(v, wind(v, [(0, 1, 2), (0, 2, 3)], out),
                                  [(0, 0), (L, 0), (L, thick), (0, thick)]))


def gable_roof_x(parts, half_w, half_d, wall_top, slope, ov, thick, keys, tile):
    """Gable roof, ridge along X, its underside meets the wall top at the wall plane."""
    eave = wall_top - ov * slope + thick
    W, D = half_w + ov, half_d + ov
    ridge = eave + D * slope
    top, under, edge = keys
    roof_slab(parts, [(-W, eave, D), (W, eave, D), (W, ridge, 0), (-W, ridge, 0)],
              thick, top, under, edge, [0, 1, 3], tile)
    roof_slab(parts, [(W, eave, -D), (-W, eave, -D), (-W, ridge, 0), (W, ridge, 0)],
              thick, top, under, edge, [0, 1, 3], tile)
    return ridge


def hip_roof_z(parts, half_w, half_d, wall_top, slope, ov, thick, keys, tile):
    """Hip roof with a short ridge along Z (half_d >= half_w)."""
    eave = wall_top - ov * slope + thick
    A, B = half_w + ov, half_d + ov
    r = B - A
    H = eave + A * slope
    top, under, edge = keys
    faces = [
        [(-A, eave, B), (A, eave, B), (0, H, r)],                       # front
        [(A, eave, -B), (-A, eave, -B), (0, H, -r)],                    # back
        [(A, eave, B), (A, eave, -B), (0, H, -r), (0, H, r)],           # right
        [(-A, eave, -B), (-A, eave, B), (0, H, r), (0, H, -r)],         # left
    ]
    for f in faces:
        roof_slab(parts, f, thick, top, under, edge, [0], tile)
    return H


def translate(mesh, d):
    uv = mesh.metadata["uv"]
    mesh.apply_translation(d)
    mesh.metadata["uv"] = uv
    return mesh


class Body:
    """House body walls with helpers to put windows on its faces."""

    def __init__(self, parts, w, d, cz, glass_key, trim_key):
        self.p = parts
        self.w, self.d, self.cz = w, d, cz
        self.glass, self.trim = glass_key, trim_key

    def window(self, face, c, bottom, w, h, shutter=True, sill=True, glass=None):
        g = glass or self.glass
        x1, z1 = self.w / 2, self.cz + self.d / 2
        z0 = self.cz - self.d / 2
        y = bottom + h / 2
        if face in ("front", "back"):
            zf = z1 if face == "front" else z0
            s = 1 if face == "front" else -1
            self.p.box(g, (w, h, 0.08), (c, y, zf + s * 0.02), tile=(w, h))
            if shutter:
                self.p.box(self.trim, (w + 0.12, 0.24, 0.22), (c, bottom + h + 0.12, zf + s * 0.11))
            if sill:
                self.p.box(self.trim, (w + 0.08, 0.04, 0.12), (c, bottom - 0.02, zf + s * 0.06))
        else:
            xf = x1 if face == "right" else -x1
            s = 1 if face == "right" else -1
            self.p.box(g, (0.08, h, w), (xf + s * 0.02, y, c), tile=(w, h))
            if shutter:
                self.p.box(self.trim, (0.22, 0.24, w + 0.12), (xf + s * 0.11, bottom + h + 0.12, c))
            if sill:
                self.p.box(self.trim, (0.12, 0.04, w + 0.08), (xf + s * 0.06, bottom - 0.02, c))


def lot(parts, half_x, gate_x, gate_w, wall_key, cap_key, front_z=4.9, height=1.0, hedge=None,
        extra_gaps=()):
    """Lot ground, low front wall with a gate gap (and gate posts)."""
    parts.box("ground", (2 * half_x, 0.02, 10.0), (0, 0.01, 0))
    gaps = sorted([(gate_x - gate_w / 2, gate_x + gate_w / 2)] + list(extra_gaps))
    segs, x = [], -half_x
    for g0, g1 in gaps:
        segs.append((x, g0))
        x = g1
    segs.append((x, half_x))
    t = 0.15
    wall_h = height if hedge is None else 0.45
    out = []
    for a, b in segs:
        if b - a < 0.05:
            continue
        cx, L = (a + b) / 2, b - a
        parts.box(wall_key, (L, wall_h, t), (cx, wall_h / 2, front_z), tile=(1.6, 0.8))
        parts.box(cap_key, (L, 0.05, t + 0.04), (cx, wall_h + 0.025, front_z))
        if hedge is not None:
            parts.box(hedge, (L - 0.1, height - wall_h, 0.5), (cx, wall_h + (height - wall_h) / 2 + 0.05, front_z - 0.3))
        out.append(((round(L, 2), height, t), (round(cx, 2), height / 2, front_z)))
    # Gate posts with a mailbox / intercom on the right post.
    for sx in (-1, 1):
        px = gate_x + sx * (gate_w / 2 + 0.15)
        parts.box(cap_key, (0.3, 1.25, 0.3), (px, 0.625, front_z))
    parts.box("metal", (0.28, 0.3, 0.12), (gate_x + gate_w / 2 + 0.15, 0.95, front_z + 0.2))
    # Night: lit intercom pad and a dimly lit house-number plate on the left post.
    lx = gate_x - gate_w / 2 - 0.15
    parts.box("glass", (0.12, 0.18, 0.03), (lx, 0.92, front_z + 0.165), tile=(0.12, 0.18), cell=INTERCOM)
    parts.box("glass", (0.2, 0.16, 0.02), (lx, 1.14, front_z + 0.16), tile=(0.2, 0.16), cell=PLATE)
    return out


def porch_light(parts, x, y, z):
    """Small warm wall light beside the front door (wall face at z)."""
    parts.box("metal", (0.12, 0.06, 0.12), (x, y - 0.17, z + 0.06))
    parts.box("glass", (0.18, 0.26, 0.14), (x, y, z + 0.08), tile=(0.18, 0.26), cell=PORCH)


def path(parts, x, z0, z1, w=1.1):
    parts.box("paving", (w, 0.04, z1 - z0), (x, 0.03, (z0 + z1) / 2))


def ac_unit(parts, x, z, face="right"):
    """Outdoor AC unit on the ground beside the wall, fan facing out."""
    s = 1 if face == "right" else -1
    parts.box("ac", (0.3, 0.62, 0.8), (x, 0.41, z))
    parts.box("metal", (0.02, 0.44, 0.44), (x + s * 0.16, 0.42, z - 0.1))
    parts.box("ac", (0.34, 0.1, 0.9), (x, 0.05, z))                 # base blocks


def common_mats(parts, glass_imgs, wall_img, pattern):
    parts.mat("glass", glass_material(*glass_imgs))
    parts.lit_pattern = pattern
    parts.mat("blockwall", textured("blockwall", wall_img, rough=0.95))
    parts.mat("ground", plain("lot_gravel", (0.62, 0.60, 0.55), rough=1.0))
    parts.mat("paving", plain("paving", (0.75, 0.73, 0.69), rough=0.9))
    parts.mat("concrete", plain("foundation", (0.58, 0.58, 0.56), rough=0.95))
    parts.mat("metal", plain("metal_dark", (0.22, 0.23, 0.24), metal=0.5, rough=0.5))
    parts.mat("ac", plain("ac_unit", (0.86, 0.86, 0.83), rough=0.6))


# ------------------------------------------------------------------- houses --

def house_a():
    p = Parts()
    common_mats(p, glass_atlas((185, 188, 190), number="3", seed=0), block_image(),
                [LIT_WARM, DARK, DARK_CURTAIN, LIT_LACE,
                 LIT_DIM, DARK, DARK, LIT_WARM, DARK_CURTAIN, DARK,
                 LIT_WARM, DARK, DARK, DARK_CURTAIN, LIT_DIM, DARK])
    p.mat("siding", textured("siding_beige", siding_image((222, 206, 178)), rough=0.85))
    p.mat("roof", textured("roof_slate_grey", roof_image((72, 74, 78)), rough=0.8))
    p.mat("trim", plain("trim_grey", (0.55, 0.56, 0.57), rough=0.6))
    p.mat("soffit", plain("soffit_white", (0.92, 0.91, 0.88), rough=0.8))
    p.mat("door", plain("door_brown", (0.36, 0.25, 0.17), rough=0.6))
    p.mat("cap", plain("wall_cap", (0.42, 0.42, 0.42), rough=0.8))

    W, D, cz, H = 8.0, 7.0, -1.2, 5.8           # body x -4..4, z -4.7..2.3
    zf = cz + D / 2
    p.box("siding", (W, H, D), (0, H / 2, cz), tile=(2, 2))
    p.box("concrete", (W + 0.04, 0.4, D + 0.04), (0, 0.2, cz))
    # Siding gable ends (under the roof).
    g = prism_roof(W, D, 0.5 * D / 2, center=(0, H, cz), overhang=0.0, tile=(2, 2))
    p.add("siding", g)
    gable_roof_x(p, W / 2, D / 2, H, 0.5, 0.55, 0.14, ("roof", "soffit", "soffit"), (1, 1))
    # The gable roof helper is built around z = 0: shift those meshes to cz.
    for k in ("roof", "soffit"):
        for m in p.meshes[k]:
            translate(m, (0, 0, cz))
    # Ridge cap.
    ridge_y = H + 0.14 + (D / 2) * 0.5
    p.box("trim", (W + 1.1, 0.1, 0.25), (0, ridge_y + 0.02, cz))
    # Floor band.
    p.box("trim", (W + 0.06, 0.08, D + 0.06), (0, 2.9, cz))

    b = Body(p, W, D, cz, "glass", "trim")
    # Front: living room sliding window (1F), balcony window (2F), small windows.
    b.window("front", -1.6, 0.45, 2.6, 2.0, sill=False)
    b.window("front", 0.8, 1.0, 0.6, 1.1)
    b.window("front", -1.6, 3.15, 2.4, 1.9, sill=False)
    b.window("front", 2.3, 3.75, 1.4, 1.1)
    # Sides and back.
    for face, cs in (("right", (-2.5, 0.5)), ("left", (-2.0, 1.0)), ("back", (-2.0, 1.5))):
        for c in cs:
            b.window(face, c, 1.0, 1.2, 1.1)
            b.window(face, c, 3.8, 1.2, 1.0)
    # Door with porch roof and step.
    dx = 2.6
    p.box("door", (0.95, 2.15, 0.08), (dx, 0.4 + 1.075, zf + 0.03))
    p.box("glass", (0.3, 1.6, 0.06), (dx + 0.65, 0.4 + 1.0, zf + 0.03), tile=(0.3, 1.6), cell=LIT_DIM)
    porch_light(p, dx - 0.72, 2.25, zf)
    p.box("metal", (0.04, 0.6, 0.06), (dx - 0.33, 1.5, zf + 0.09))
    p.box("trim", (2.0, 0.12, 1.1), (dx + 0.15, 2.85, zf + 0.55))
    p.box("concrete", (1.8, 0.4, 1.1), (dx + 0.15, 0.2, zf + 0.55))
    # Balcony (2F front).
    bz0, bz1 = zf, zf + 1.0
    p.box("soffit", (3.4, 0.18, 1.0), (-1.6, 2.95, (bz0 + bz1) / 2))
    p.box("siding", (3.4, 1.0, 0.1), (-1.6, 3.54, bz1 - 0.05), tile=(2, 2))
    for sx in (-1, 1):
        p.box("siding", (0.1, 1.0, 0.9), (-1.6 + sx * 1.65, 3.54, bz0 + 0.45), tile=(2, 2))
    p.box("trim", (3.5, 0.05, 1.05), (-1.6, 4.06, (bz0 + bz1) / 2))
    # Gutter down pipe.
    p.box("trim", (0.08, H, 0.08), (W / 2 + 0.05, H / 2, zf - 0.1))

    walls = lot(p, 5.0, dx + 0.15, 1.2, "blockwall", "cap")
    path(p, dx + 0.15, zf + 1.1, 4.82)
    ac_unit(p, W / 2 + 0.3, cz - 1.5)
    return p.result(), walls, (W, H, D, cz), dx + 0.15


def house_b():
    p = Parts()
    common_mats(p, glass_atlas((88, 64, 48), number="5", seed=1), block_image((190, 186, 178)),
                [LIT_WARM, DARK_CURTAIN, LIT_DIM, DARK,
                 DARK, LIT_LACE, LIT_WARM, DARK, DARK, DARK_CURTAIN,
                 LIT_DIM, DARK, DARK, LIT_WARM, DARK_CURTAIN, DARK])
    p.mat("siding", textured("siding_white", siding_image((238, 236, 230), joint=0.7), rough=0.85))
    p.mat("roof", textured("roof_slate_brown", roof_image((82, 56, 44)), rough=0.8))
    p.mat("trim", plain("trim_brown", (0.30, 0.20, 0.14), rough=0.6))
    p.mat("soffit", plain("soffit_white", (0.92, 0.91, 0.88), rough=0.8))
    p.mat("door", plain("door_brown", (0.30, 0.20, 0.14), rough=0.5))
    p.mat("cap", plain("wall_cap", (0.45, 0.42, 0.40), rough=0.8))
    p.mat("hedge", plain("hedge", (0.24, 0.40, 0.20), rough=1.0))

    W, D, cz, H = 7.5, 8.0, -0.8, 5.8           # body x -3.75..3.75, z -4.8..3.2
    zf = cz + D / 2
    p.box("siding", (W, H, D), (0, H / 2, cz), tile=(2, 2))
    p.box("concrete", (W + 0.04, 0.4, D + 0.04), (0, 0.2, cz))
    n0 = {k: len(v) for k, v in p.meshes.items()}
    hip_roof_z(p, W / 2, D / 2, H, 0.45, 0.6, 0.14, ("roof", "soffit", "trim"), (1, 1))
    for k in ("roof", "soffit", "trim"):
        for m in p.meshes[k][n0[k]:]:
            translate(m, (0, 0, cz))
    # Brown accents: corner boards and floor band.
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box("trim", (0.14, H - 0.4, 0.14), (sx * W / 2, 0.4 + (H - 0.4) / 2, cz + sz * D / 2))
    p.box("trim", (W + 0.08, 0.16, D + 0.08), (0, 2.9, cz))

    b = Body(p, W, D, cz, "glass", "trim")
    # Bay window (1F front, right).
    bx, bw, bd = 1.3, 2.6, 0.55
    p.box("glass", (bw, 1.5, bd), (bx, 0.8 + 0.75, zf + bd / 2), tile=(bw, 1.5))
    p.box("trim", (bw + 0.2, 0.14, bd + 0.12), (bx, 2.37, zf + bd / 2 + 0.03))
    p.box("trim", (bw + 0.1, 0.25, bd + 0.05), (bx, 0.68, zf + bd / 2))
    # 2F front: two windows, small door window.
    b.window("front", 1.3, 3.5, 1.7, 1.3, shutter=True)
    b.window("front", -2.2, 3.6, 0.9, 1.2, shutter=False)
    b.window("front", -0.6, 3.6, 0.9, 1.2, shutter=False)
    # Sides and back.
    for face, cs in (("right", (-3.0, 0.8)), ("left", (-2.0, 1.2)), ("back", (-1.6, 1.4))):
        for c in cs:
            b.window(face, c, 1.0, 1.3, 1.2)
            b.window(face, c, 3.7, 0.9, 1.1, shutter=False)
    # Door (left) with porch roof, door frame and step.
    dx = -2.2
    p.box("door", (1.0, 2.2, 0.08), (dx, 0.4 + 1.1, zf + 0.03))
    p.box("trim", (1.25, 2.4, 0.04), (dx, 0.4 + 1.2, zf + 0.01))
    p.box("metal", (0.04, 0.7, 0.06), (dx + 0.35, 1.5, zf + 0.09))
    p.box("glass", (0.22, 1.7, 0.06), (dx - 0.35, 1.5, zf + 0.08), tile=(0.22, 1.7), cell=LIT_DIM)
    porch_light(p, dx + 0.82, 2.2, zf)
    p.box("soffit", (1.9, 0.14, 1.0), (dx, 2.95, zf + 0.5))
    p.box("trim", (1.94, 0.06, 1.04), (dx, 3.05, zf + 0.5))
    p.box("concrete", (1.8, 0.36, 1.0), (dx, 0.18, zf + 0.5))
    p.box("trim", (0.08, H, 0.08), (-W / 2 - 0.05, H / 2, zf - 0.2))

    walls = lot(p, 5.0, dx, 1.2, "blockwall", "cap", hedge="hedge", height=1.1)
    path(p, dx, zf + 1.0, 4.82)
    ac_unit(p, W / 2 + 0.3, cz + 0.5)
    return p.result(), walls, (W, H, D, cz), dx


def house_c():
    p = Parts()
    common_mats(p, glass_atlas((40, 40, 42), mullion=False, number="8", seed=2), block_image((150, 150, 148)),
                [LIT_DIM, LIT_WARM, DARK, LIT_LACE,
                 DARK, DARK_CURTAIN, LIT_WARM, DARK, DARK, LIT_DIM, DARK, DARK_CURTAIN,
                 DARK, LIT_WARM, DARK, DARK])
    p.mat("siding", textured("siding_charcoal", rib_siding_image((70, 72, 74)), metal=0.3, rough=0.55))
    p.mat("wood", textured("wood_panel", wood_image(), rough=0.7))
    p.mat("trim", plain("trim_black", (0.16, 0.16, 0.17), metal=0.4, rough=0.5))
    p.mat("roofdeck", plain("roof_membrane", (0.45, 0.45, 0.45), rough=0.9))
    p.mat("cap", plain("wall_cap", (0.30, 0.30, 0.31), rough=0.8))
    p.mat("door", plain("door_wood", (0.45, 0.30, 0.18), rough=0.6))
    p.mat("soffit", plain("soffit_light", (0.85, 0.85, 0.84), rough=0.8))
    p.mat("carport", plain("carport_alu", (0.62, 0.63, 0.64), metal=0.4, rough=0.5))

    W, D, H = 8.0, 7.5, 6.3                     # walls incl. parapet
    cx, cz = -1.6, -1.0                         # body x -5.6..2.4, z -4.75..2.75
    zf = cz + D / 2
    x0, x1 = cx - W / 2, cx + W / 2
    p.box("siding", (W, H, D), (cx, H / 2, cz), tile=(2, 2))
    p.box("concrete", (W + 0.04, 0.35, D + 0.04), (cx, 0.175, cz))
    # Roof deck and parapet coping.
    p.box("roofdeck", (W - 0.3, 0.02, D - 0.3), (cx, H + 0.01, cz))
    for sz in (-1, 1):
        p.box("trim", (W + 0.06, 0.08, 0.2), (cx, H + 0.04, cz + sz * (D / 2 - 0.07)))
    for sx in (-1, 1):
        p.box("trim", (0.2, 0.08, D + 0.06), (cx + sx * (W / 2 - 0.07), H + 0.04, cz))
    # Wood-look accent: left part of the front, full height, slightly proud.
    p.box("wood", (3.0, H - 0.35, 0.06), (x0 + 1.5, 0.35 + (H - 0.35) / 2, zf + 0.03), tile=(1.6, 2))

    b = Body(p, W, D, cz, "glass", "trim")
    b.w = W
    # Body helper assumes x centred on 0: place front/back windows with the offset.
    # Front: tall entrance slit in wood, horizontal slit windows on the charcoal part.
    p.box("glass", (0.35, 1.9, 0.08), (x0 + 2.3, 0.35 + 0.95 + 0.1, zf + 0.08), tile=(0.35, 1.9))
    b.window("front", cx + 2.0, 1.2, 2.6, 0.6, shutter=False)
    b.window("front", cx + 2.0, 4.0, 2.6, 0.6, shutter=False)
    p.box("glass", (1.4, 2.0, 0.08), (x0 + 1.3, 3.4 + 1.0, zf + 0.08), tile=(1.4, 2.0))
    p.box("trim", (1.5, 0.05, 0.16), (x0 + 1.3, 3.38, zf + 0.1))
    # Sides: the helper uses +-W/2 for x, so add the side windows directly.
    for xf, s in ((x1, 1), (x0, -1)):
        for c in (cz - 2.0, cz + 1.2):
            p.box("glass", (0.08, 0.8, 1.6), (xf + s * 0.02, 1.4, c), tile=(1.6, 0.8))
            p.box("glass", (0.08, 0.8, 1.6), (xf + s * 0.02, 4.2, c), tile=(1.6, 0.8))
    for c in (cx - 2.0, cx + 1.8):
        p.box("glass", (1.8, 1.0, 0.08), (c, 1.2, cz - D / 2 - 0.02), tile=(1.8, 1.0))
        p.box("glass", (1.8, 1.0, 0.08), (c, 4.0, cz - D / 2 - 0.02), tile=(1.8, 1.0))
    # Door in the wood panel with a flat canopy.
    dx = x0 + 1.4
    p.box("door", (1.0, 2.3, 0.06), (dx, 0.35 + 1.15, zf + 0.07))
    p.box("metal", (0.04, 1.0, 0.06), (dx + 0.38, 1.5, zf + 0.12))
    p.box("trim", (2.2, 0.1, 1.2), (dx + 0.3, 2.85, zf + 0.6))
    p.box("concrete", (1.8, 0.3, 1.1), (dx + 0.2, 0.15, zf + 0.55))
    porch_light(p, dx - 0.7, 2.2, zf + 0.06)
    # Carport on the right: thin roof on posts, concrete slab.
    c0, c1 = x1 + 0.1, 5.85
    cw = c1 - c0
    cz0, cz1 = cz - 2.0, 4.7
    p.box("paving", (cw, 0.06, cz1 - cz0 + 0.2), ((c0 + c1) / 2, 0.03, (cz0 + cz1) / 2 + 0.1))
    p.box("carport", (cw + 0.2, 0.12, cz1 - cz0), ((c0 + c1) / 2, 2.55, (cz0 + cz1) / 2))
    p.box("soffit", (cw + 0.1, 0.02, cz1 - cz0 - 0.1), ((c0 + c1) / 2, 2.485, (cz0 + cz1) / 2))
    for z in (cz0 + 0.3, cz1 - 0.3):
        p.box("carport", (0.1, 2.5, 0.1), (c1 - 0.1, 1.25, z))

    gate_x = dx + 0.2
    walls = lot(p, 6.0, gate_x, 1.2, "blockwall", "cap", extra_gaps=[(c0, 6.0)])
    path(p, gate_x, zf + 1.1, 4.82)
    ac_unit(p, x0 - 0.2, cz - 1.0, face="left")
    return p.result(), walls, (W, H, D, cz, cx), gate_x


if __name__ == "__main__":
    for name, fn in (("house_a", house_a), ("house_b", house_b), ("house_c", house_c)):
        parts, walls, body, gate = fn()
        export(parts, name)
        print("  body", body, "gate x", round(gate, 2))
        for w in walls:
            print("  wall", w)
