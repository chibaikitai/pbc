"""Town models: small shop-front buildings along the street (shown at night).

    python3 -B docs/models/make_town_shops.py

Writes assets/models/town/{shop_ramen,shop_pharmacy,shop_laundry,shop_izakaya,shop_closed}.glb.

Each building is a narrow Japanese neighbourhood block: a shop on the ground floor and two or
three floors of small flats above. Front faces +Z, footprint centred on (0, 0), base at y = 0.

Every painted surface (shop window, upper facade, side walls, signs, lanterns, noren) comes
from one texture atlas per building. The same atlas, multiplied by a "lit" mask, is the
emissive texture, so lit windows and signs glow and everything else does not: one textured
material + the merged plain-colour mesh per building (two draw calls).
All shop names are invented; text is plain ASCII and reads correctly from the front.
"""

import math
import os
import random
import sys

import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export, merge, plain, srgb, with_material  # noqa: E402

FONT_PATHS = [
    "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
]
SERIF_PATHS = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
] + FONT_PATHS


def font(size, serif=False):
    for p in (SERIF_PATHS if serif else FONT_PATHS):
        if os.path.exists(p):
            return ImageFont.truetype(p, max(6, int(size)))
    return ImageFont.load_default()


GF = 3.6     # ground floor height
UF = 2.8     # upper floor height
PARA = 0.5   # parapet above the top floor


# ------------------------------------------------------------------ painting helper


class Tex:
    """A painted region measured in metres: (0, 0) is the bottom-left of the surface.

    img is the base colour; mask (L) says how much each pixel glows (0 = not at all)."""

    def __init__(self, w_m, h_m, ppm, colour=(128, 128, 128), glow=0):
        self.w_m, self.h_m, self.ppm = w_m, h_m, ppm
        self.W, self.H = max(4, int(round(w_m * ppm))), max(4, int(round(h_m * ppm)))
        self.img = Image.new("RGB", (self.W, self.H), tuple(colour))
        self.mask = Image.new("L", (self.W, self.H), glow)
        self.d = ImageDraw.Draw(self.img)
        self.m = ImageDraw.Draw(self.mask)

    def px(self, x0, y0, x1, y1):
        p = self.ppm
        a, b = x0 * p, self.H - y1 * p
        return [a, b, max(a, x1 * p - 1), max(b, self.H - y0 * p - 1)]

    def rect(self, x0, y0, x1, y1, colour, glow=None, outline=None, width=1):
        r = self.px(x0, y0, x1, y1)
        self.d.rectangle(r, fill=tuple(colour), outline=outline, width=width)
        if glow is not None:
            self.m.rectangle(r, fill=glow)

    def ellipse(self, x0, y0, x1, y1, colour, glow=None, outline=None, width=1):
        r = self.px(x0, y0, x1, y1)
        self.d.ellipse(r, fill=tuple(colour) if colour else None, outline=outline, width=width)
        if glow is not None:
            self.m.ellipse(r, fill=glow)

    def vgrad(self, x0, y0, x1, y1, top, bottom, glow=None):
        r = [int(v) for v in self.px(x0, y0, x1, y1)]
        h = max(1, r[3] - r[1])
        for i in range(r[1], r[3] + 1):
            t = (i - r[1]) / h
            c = tuple(int(top[k] * (1 - t) + bottom[k] * t) for k in range(3))
            self.d.line([r[0], i, r[2], i], fill=c)
        if glow is not None:
            self.m.rectangle(r, fill=glow)

    def text(self, s, x0, y0, x1, y1, colour, size_m, glow=None, serif=False):
        """Text centred in the box (metres)."""
        f = font(size_m * self.ppm, serif)
        r = self.px(x0, y0, x1, y1)
        l, t, rr, b = self.d.textbbox((0, 0), s, font=f)
        x = r[0] + (r[2] - r[0] - (rr - l)) / 2 - l
        y = r[1] + (r[3] - r[1] - (b - t)) / 2 - t
        self.d.text((x, y), s, font=f, fill=tuple(colour))
        if glow is not None:
            self.m.text((x, y), s, font=f, fill=glow)

    def vtext(self, s, x0, y0, x1, y1, colour, size_m, glow=None, serif=False):
        """Letters stacked top to bottom (a vertical sign), each one upright."""
        n = len(s)
        step = (y1 - y0) / n
        for i, ch in enumerate(s):
            top = y1 - i * step
            self.text(ch, x0, top - step, x1, top, colour, size_m, glow, serif)

    def noise(self, amount, seed):
        rnd = np.random.default_rng(seed)
        a = np.asarray(self.img).astype(np.int16)
        n = rnd.integers(-amount, amount + 1, size=a.shape[:2])[..., None]
        self.img = Image.fromarray(np.clip(a + n, 0, 255).astype(np.uint8))
        self.d = ImageDraw.Draw(self.img)


class Atlas:
    """Shelf-packs Tex regions into one square texture; hands out UV rectangles."""

    PAD = 4

    def __init__(self, size=1024):
        self.S = size
        self.items = []

    def add(self, tex):
        self.items.append(tex)
        return tex

    def build(self):
        S, P = self.S, self.PAD
        x = y = shelf = 0
        order = sorted(self.items, key=lambda t: -t.H)
        for t in order:
            w, h = t.W + 2 * P, t.H + 2 * P
            if x + w > S:
                x, y, shelf = 0, y + shelf, 0
            t.pos = (x + P, y + P)
            x += w
            shelf = max(shelf, h)
        used = y + shelf
        assert used <= S, "atlas overflow: %d > %d" % (used, S)
        H = S if used > S // 2 else S // 2
        self.H = H
        base = Image.new("RGB", (S, H), (0, 0, 0))
        mask = Image.new("L", (S, H), 0)
        for t in order:
            px_, py_ = t.pos
            base.paste(t.img.resize((t.W + 2 * P, t.H + 2 * P)), (px_ - P, py_ - P))
            mask.paste(t.mask.resize((t.W + 2 * P, t.H + 2 * P)), (px_ - P, py_ - P))
            base.paste(t.img, (px_, py_))
            mask.paste(t.mask, (px_, py_))
        a = np.asarray(base).astype(np.float32)
        k = np.asarray(mask).astype(np.float32)[..., None] / 255.0
        self.base = base
        self.emit = Image.fromarray((a * k).astype(np.uint8))

    def uv(self, t, u, v):
        """u, v in 0..1 over region t (v = 0 at its bottom) -> atlas UV (glTF-style v up)."""
        x = t.pos[0] + 0.5 + u * (t.W - 1)
        y = t.pos[1] + 0.5 + (1 - v) * (t.H - 1)
        return x / self.S, 1 - y / self.H


class Builder:
    def __init__(self, name, atlas_size=1024):
        self.name = name
        self.atlas = Atlas(atlas_size)
        self.quads = []        # (corners[4], tex, (u0, v0, u1, v1))
        self.meshes = []       # (mesh with 0..1 uv, tex)
        self.solids = {}       # colour -> [meshes]

    # --- painted geometry
    def quad(self, tex, center, w, h, facing="+z", sub=(0, 0, 1, 1)):
        """Flat painted rectangle. facing: which way its front points. The texture reads
        correctly (not mirrored) for someone looking at the front."""
        cx, cy, cz = center
        hw, hh = w / 2, h / 2
        if facing == "+z":
            right = np.array([1, 0, 0.0])
        elif facing == "-z":
            right = np.array([-1, 0, 0.0])
        elif facing == "+x":
            right = np.array([0, 0, -1.0])
        elif facing == "-x":
            right = np.array([0, 0, 1.0])
        elif facing == "+y":   # lying flat, top of texture towards -z
            c = np.array(center, float)
            corners = [c + [-hw, 0, hh], c + [hw, 0, hh], c + [hw, 0, -hh], c + [-hw, 0, -hh]]
            self.quads.append((corners, tex, sub))
            return
        up = np.array([0, 1, 0.0])
        c = np.array(center, float)
        corners = [c - right * hw - up * hh, c + right * hw - up * hh,
                   c + right * hw + up * hh, c - right * hw + up * hh]
        self.quads.append((corners, tex, sub))

    def painted_mesh(self, mesh, tex):
        """A mesh whose metadata['uv'] runs 0..1 over the whole tex region."""
        self.meshes.append((mesh, tex))

    def solid(self, colour, meshes):
        self.solids.setdefault(tuple(colour), []).extend(meshes if isinstance(meshes, list) else [meshes])

    def export(self):
        self.atlas.build()
        A = self.atlas
        verts, uvs, faces = [], [], []
        for corners, tex, (u0, v0, u1, v1) in self.quads:
            b = len(verts)
            verts += [list(p) for p in corners]
            uvs += [A.uv(tex, u0, v0), A.uv(tex, u1, v0), A.uv(tex, u1, v1), A.uv(tex, u0, v1)]
            faces += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
        quads = trimesh.Trimesh(np.array(verts, float), np.array(faces), process=False)
        quads.metadata["uv"] = np.array(uvs)
        pm = [quads]
        for mesh, tex in self.meshes:
            uv = mesh.metadata["uv"]
            mesh.metadata["uv"] = np.array([A.uv(tex, min(max(u, 0), 1), min(max(v, 0), 1)) for u, v in uv])
            pm.append(mesh)
        mat = trimesh.visual.material.PBRMaterial(
            name=self.name + "_atlas", baseColorTexture=A.base, baseColorFactor=[1.0, 1.0, 1.0, 1.0],
            emissiveTexture=A.emit, emissiveFactor=[1.0, 1.0, 1.0], metallicFactor=0.0, roughnessFactor=0.7)
        parts = [("painted", with_material(merge(pm), mat))]
        for i, (col, ms) in enumerate(self.solids.items()):
            nm = "%s_solid_%d" % (self.name, i)
            parts.append((nm, with_material(merge(ms), plain(nm, [c / 255 for c in col]))))
        return export(parts, self.name)


def cyl(r, h, center, n=8, top_r=None, caps=True):
    """Cylinder along Y (bottom centre given), uv 0..1 around/up; caps use the middle of the
    region. top_r lets it taper (a lantern is two of these)."""
    cx, cy, cz = center
    tr = r if top_r is None else top_r
    verts, uvs, faces = [], [], []
    for i in range(n + 1):
        a = 2 * math.pi * i / n - math.pi / 2   # u = 0.25 and 0.75 face +z and -z
        for rr, y in ((r, 0.0), (tr, h)):
            verts.append((cx + rr * math.sin(a), cy + y, cz + rr * math.cos(a)))
            uvs.append((i / n, y / h))
    for i in range(n):
        a, b, c, d = 2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1
        faces += [(a, b, c), (a, c, d)]
    for rr, y, up in ((tr, h, True), (r, 0.0, False)) if caps else ():
        base = len(verts)
        verts.append((cx, cy + y, cz))
        uvs.append((0.5, 0.0 if not up else 1.0))
        for i in range(n):
            a = 2 * math.pi * i / n
            verts.append((cx + rr * math.sin(a), cy + y, cz + rr * math.cos(a)))
            uvs.append((0.5, 0.0 if not up else 1.0))
        for i in range(n):
            p, q = base + 1 + i, base + 1 + (i + 1) % n
            faces.append((base, p, q) if up else (base, q, p))
    m = trimesh.Trimesh(np.array(verts, float), np.array(faces), process=False)
    m.metadata["uv"] = np.array(uvs, float)
    return m


def lantern(b, tex, x, y, z, r=0.2, h=0.55):
    """Paper lantern hanging with its bottom at y: a bulging 8-sided barrel + black caps."""
    n = 8 if r > 0.15 else 6
    lo = cyl(r * 0.75, h * 0.5, (x, y, z), n=n, top_r=r, caps=False)
    hi = cyl(r, h * 0.5, (x, y + h * 0.5, z), n=n, top_r=r * 0.75, caps=False)
    lo.metadata["uv"][:, 1] *= 0.5
    hi.metadata["uv"][:, 1] = 0.5 + hi.metadata["uv"][:, 1] * 0.5
    b.painted_mesh(lo, tex)
    b.painted_mesh(hi, tex)
    b.solid((25, 22, 20), [box((r * 1.4, 0.06, r * 1.4), (x, y - 0.02, z)),
                           box((r * 1.4, 0.06, r * 1.4), (x, y + h + 0.02, z)),
                           box((0.02, 0.25, 0.02), (x, y + h + 0.17, z))])


# ------------------------------------------------------------------ shared painting


WARM = (255, 206, 140)
WARM2 = (255, 228, 176)
COOL = (226, 238, 255)


def window(t, x0, y0, x1, y1, state, rnd, frame=(170, 172, 176), kind="slide"):
    """A flat's window. state: 'warm', 'warm_curtain', 'cool', 'tv', 'dark'."""
    t.rect(x0 - 0.06, y0 - 0.06, x1 + 0.06, y1 + 0.06, frame)
    if state == "dark":
        t.vgrad(x0, y0, x1, y1, (40, 48, 62), (18, 22, 30), glow=0)
        # faint reflection streak
        t.rect(x0 + (x1 - x0) * 0.15, y0 + 0.1, x0 + (x1 - x0) * 0.22, y1 - 0.1, (52, 60, 76))
    elif state == "tv":
        t.vgrad(x0, y0, x1, y1, (70, 92, 150), (30, 40, 80), glow=150)
    else:
        top, bot = {"warm": (WARM2, WARM), "warm_curtain": ((250, 196, 120), (214, 140, 70)),
                    "cool": ((240, 246, 255), (200, 214, 232))}[state]
        t.vgrad(x0, y0, x1, y1, top, bot, glow=235)
        if state == "warm_curtain":
            cw = (x1 - x0) * 0.22
            t.rect(x0, y0, x0 + cw, y1, (198, 120, 60), glow=200)
            t.rect(x1 - cw, y0, x1, y1, (198, 120, 60), glow=200)
        elif state == "warm" and rnd.random() < 0.6:
            # a lamp shade / shelf silhouette
            cx = x0 + (x1 - x0) * rnd.uniform(0.3, 0.7)
            t.rect(cx - 0.15, y0, cx + 0.15, y0 + 0.5, (150, 100, 60), glow=160)
        elif state == "cool":
            t.rect(x0, y1 - 0.12, x1, y1 - 0.06, (255, 255, 255), glow=255)
    if kind == "slide":
        mx = (x0 + x1) / 2
        t.rect(mx - 0.025, y0, mx + 0.025, y1, frame)
    elif kind == "office":
        for k in range(1, 3):
            mx = x0 + (x1 - x0) * k / 3
            t.rect(mx - 0.025, y0, mx + 0.025, y1, frame)


def upper_facade(b, W, floors, wall, wins, states, seed, ppm=48, trim=(90, 92, 96)):
    """Front wall above the shop: wins = list of (x0, x1, sill, top, kind) per floor
    (x measured from the left edge). states: per floor a list of window states."""
    H = floors * UF + PARA
    t = b.atlas.add(Tex(W, H, ppm, wall))
    rnd = random.Random(seed)
    # floor bands
    for f in range(floors + 1):
        y = f * UF
        t.rect(0, y - 0.06 if f else 0, W, y + 0.06, tuple(max(0, c - 22) for c in wall))
    t.rect(0, H - 0.12, W, H, trim)
    for f in range(floors):
        for k, (x0, x1, s, top, kind) in enumerate(wins):
            st = states[f][k % len(states[f])]
            window(t, x0, f * UF + s, x1, f * UF + top, st, rnd, kind=kind)
    t.noise(5, seed)
    return t


def side_wall(b, D, H, wall, seed, lit_list, ppm=20):
    """Side wall: mostly blank, a few small frosted windows (bathrooms, stairs)."""
    t = b.atlas.add(Tex(D, H, ppm, wall))
    rnd = random.Random(seed)
    floors = int((H - GF) // UF)
    i = 0
    for f in range(floors):
        y = GF + f * UF
        t.rect(0, y - 0.05, D, y + 0.05, tuple(max(0, c - 20) for c in wall))
        for xx in (D * 0.3, D * 0.68):
            on = lit_list[i % len(lit_list)]
            i += 1
            c = (235, 214, 170) if on else (54, 60, 70)
            t.rect(xx - 0.06, y + 1.24, xx + 0.66, y + 2.06, (150, 150, 150))
            t.rect(xx, y + 1.3, xx + 0.6, y + 2.0, c, glow=200 if on else 0)
    t.rect(0, 0, D, 0.5, tuple(max(0, c - 40) for c in wall))
    t.noise(4, seed + 1)
    return t


def body(b, W, D, floors, wall, front_tex, side_tex, roof=(110, 112, 114), extras=True):
    """Plain box body + painted upper front and sides. Returns total height."""
    H = GF + floors * UF + PARA
    zf = D / 2
    b.solid(wall, [box((W, H, D), (0, H / 2, 0))])
    b.solid(roof, [box((W - 0.3, 0.05, D - 0.3), (0, H - PARA + 0.05, 0))])
    b.quad(front_tex, (0, GF + (H - GF) / 2, zf + 0.012), W, H - GF)
    b.quad(side_tex, (W / 2 + 0.012, H / 2, 0), D, H, "+x")
    b.quad(side_tex, (-W / 2 - 0.012, H / 2, 0), D, H, "-x")
    if extras:
        # roof water tank / stair hut, drain pipe on the side, electric meter
        b.solid((150, 152, 150), [box((2.0, 2.2, 2.4), (-W / 2 + 1.3, H + 1.1 - PARA, -D / 2 + 1.6))])
        b.solid((180, 182, 184), [box((1.4, 1.0, 1.0), (W / 2 - 1.2, H - PARA + 0.5, -D / 2 + 1.0)),
                                  box((1.2, 1.0, 1.0), (W / 2 - 1.2, H - PARA + 0.5, -D / 2 + 2.4))])
        b.solid((120, 120, 118), [box((0.1, H - 0.2, 0.1), (W / 2 - 0.08, (H - 0.2) / 2, zf + 0.07))])
    return H


def balcony(b, W, floors, zf, depth=0.9, colour=(206, 208, 204), panel=(170, 186, 196), skip=()):
    for f in range(floors):
        if f in skip:
            continue
        y = GF + f * UF
        b.solid(colour, [box((W - 0.6, 0.14, depth), (0, y + 0.07, zf + depth / 2))])
        # parapet panel (frosted glass look), with a top rail
        b.solid(panel, [box((W - 0.6, 0.95, 0.05), (0, y + 0.14 + 0.475, zf + depth - 0.03)),
                         box((0.05, 0.95, depth - 0.05), (-(W - 0.6) / 2 + 0.03, y + 0.61, zf + depth / 2)),
                         box((0.05, 0.95, depth - 0.05), ((W - 0.6) / 2 - 0.03, y + 0.61, zf + depth / 2))])
        b.solid((150, 152, 156), [box((W - 0.6, 0.05, 0.08), (0, y + 1.12, zf + depth - 0.03))])


def ac_unit(b, x, y, z, face=(220, 222, 220)):
    b.solid(face, [box((0.78, 0.56, 0.28), (x, y + 0.28, z))])
    b.solid((70, 72, 76), [box((0.36, 0.36, 0.02), (x - 0.12, y + 0.28, z + 0.145))])


def signboard(b, tex, W, zf, y0=GF - 0.75, y1=GF - 0.05, depth=0.3, colour=(40, 40, 40)):
    """Fascia sign box across the top of the shopfront with a painted face."""
    h = y1 - y0
    b.solid(colour, [box((W - 0.1, h, depth), (0, (y0 + y1) / 2, zf + depth / 2))])
    b.quad(tex, (0, (y0 + y1) / 2, zf + depth + 0.01), W - 0.2, h - 0.06)


def blade_sign(b, tex_l, tex_r, x, y0, y1, zf, out=0.75, thick=0.18, colour=(235, 235, 235)):
    """Vertical projecting sign on the front corner, sticking out of the facade."""
    h = y1 - y0
    zc = zf + 0.1 + out / 2
    b.solid(colour, [box((thick, h + 0.08, out + 0.06), (x, (y0 + y1) / 2, zc))])
    b.solid((110, 110, 110), [box((0.06, 0.06, 0.3), (x, y1 - 0.2, zf + 0.12)),
                              box((0.06, 0.06, 0.3), (x, y0 + 0.2, zf + 0.12))])
    b.quad(tex_r, (x + thick / 2 + 0.01, (y0 + y1) / 2, zc), out - 0.06, h - 0.06, "+x")
    b.quad(tex_l, (x - thick / 2 - 0.01, (y0 + y1) / 2, zc), out - 0.06, h - 0.06, "-x")


def blade_tex(b, text, bg, fg, glow, w=0.7, h=3.0, ppm=64, serif=False, border=None):
    t = b.atlas.add(Tex(w, h, ppm, bg, glow=glow))
    if border:
        t.rect(0, 0, w, 0.05, border)
        t.rect(0, h - 0.05, w, h, border)
        t.rect(0, 0, 0.05, h, border)
        t.rect(w - 0.05, 0, w, h, border)
    t.vtext(text, 0, 0.1, w, h - 0.1, fg, min(w * 0.62, (h - 0.2) / len(text) * 0.82), glow, serif)
    return t


def awning(b, W, zf, y_top, out, drop, tex=None, colour=(200, 40, 40)):
    """Sloped canvas awning: a tilted thin box (+ painted front valance if tex)."""
    L = math.hypot(out, drop)
    a = math.atan2(drop, out)
    m = box((W, 0.04, L), (0, 0, 0))
    m.apply_transform(trimesh.transformations.rotation_matrix(a, [1, 0, 0]))
    m.apply_translation((0, y_top - drop / 2, zf + out / 2))
    b.solid(colour, [m])
    if tex is not None:
        b.quad(tex, (0, y_top - drop - 0.13, zf + out + 0.01), W, 0.26)
    else:
        b.solid(colour, [box((W, 0.26, 0.03), (0, y_top - drop - 0.13, zf + out))])


def shop_base(b, W, zf, colour):
    """Pilaster frame around the shopfront + kerb step."""
    b.solid(colour, [box((0.3, GF, 0.12), (-W / 2 + 0.15, GF / 2, zf + 0.06)),
                     box((0.3, GF, 0.12), (W / 2 - 0.15, GF / 2, zf + 0.06))])
    b.solid((120, 120, 118), [box((W, 0.08, 0.5), (0, 0.04, zf + 0.25))])


# ------------------------------------------------------------------ the five shops


def shop_ramen():
    b = Builder("shop_ramen")
    W, D, floors = 7.0, 10.0, 2
    zf = D / 2
    wall = (196, 186, 170)
    rnd = random.Random(11)

    # Ground floor shopfront (W x GF): dark wood, window on the left, door with noren right.
    t = b.atlas.add(Tex(W, GF, 64, (58, 40, 28)))
    for i in range(int(W / 0.12)):
        x = i * 0.12
        t.rect(x, 0, x + 0.02, GF, (44, 30, 20))
    t.rect(0, 0, W, 0.35, (70, 70, 72))
    # window: warm interior, counter, stools, steam
    wx0, wx1, wy0, wy1 = 0.4, 4.2, 0.9, 2.75
    t.vgrad(wx0, wy0, wx1, wy1, (255, 222, 160), (232, 168, 92), glow=240)
    t.rect(wx0, wy0, wx1, wy0 + 0.25, (150, 90, 45), glow=200)              # counter
    t.rect(wx0, wy0 + 0.25, wx1, wy0 + 0.33, (200, 150, 90), glow=220)
    for k in range(6):                                                        # menu tags on wall
        x = wx0 + 0.3 + k * 0.6
        t.rect(x, wy1 - 0.55, x + 0.4, wy1 - 0.12, (250, 244, 228), glow=240)
        t.rect(x + 0.08, wy1 - 0.5, x + 0.13, wy1 - 0.18, (40, 30, 30), glow=240)
        t.rect(x + 0.2, wy1 - 0.42, x + 0.25, wy1 - 0.18, (160, 30, 30), glow=240)
    for k in range(3):                                                        # customers' backs
        x = wx0 + 0.6 + k * 1.2
        t.ellipse(x, wy0 + 0.55, x + 0.5, wy0 + 0.95, (60, 50, 50), glow=120)
        t.rect(x - 0.05, wy0, x + 0.55, wy0 + 0.6, (70, 60, 90), glow=120)
    for k in range(4):                                                        # window mullions
        x = wx0 + k * (wx1 - wx0) / 3
        t.rect(x - 0.03, wy0, x + 0.03, wy1, (30, 22, 16))
    t.rect(wx0 - 0.05, wy0 - 0.08, wx1 + 0.05, wy0, (30, 22, 16))
    t.rect(wx0 - 0.05, wy1, wx1 + 0.05, wy1 + 0.08, (30, 22, 16))
    # door (glass sliding, warm)
    dx0, dx1 = 4.7, 6.5
    t.rect(dx0 - 0.08, 0.35, dx1 + 0.08, 2.55, (30, 22, 16))
    t.vgrad(dx0, 0.4, dx1, 2.5, (255, 214, 150), (220, 150, 80), glow=230)
    t.rect((dx0 + dx1) / 2 - 0.03, 0.4, (dx0 + dx1) / 2 + 0.03, 2.5, (30, 22, 16))
    t.rect(dx0, 1.1, dx1, 1.16, (30, 22, 16))
    t.noise(4, 1)
    b.quad(t, (0, GF / 2, zf + 0.012), W, GF)

    # Sign band: red, "RAMEN KAZE" in white, glowing.
    sg = b.atlas.add(Tex(W - 0.2, 0.64, 96, (176, 24, 24), glow=210))
    sg.rect(0, 0, W, 0.05, (250, 200, 60), glow=230)
    sg.rect(0, 0.59, W, 0.64, (250, 200, 60), glow=230)
    sg.text("RAMEN KAZE", 0, 0.05, W - 0.2, 0.59, (255, 255, 255), 0.4, glow=255)
    signboard(b, sg, W, zf, colour=(150, 20, 20))

    # Noren over the door: navy cloth, 3 flaps, white "KAZE" letters.
    nt = b.atlas.add(Tex(1.8, 0.75, 96, (40, 56, 120), glow=90))
    nt.rect(0, 0.6, 1.8, 0.75, (30, 40, 90), glow=70)
    nt.text("KAZE", 0, 0.05, 1.8, 0.55, (255, 255, 255), 0.36, glow=230, serif=True)
    for k in range(3):
        cx = 4.7 + 0.3 + k * 0.6 - W / 2
        b.quad(nt, (cx, 2.55 - 0.375 + 0.05, zf + 0.12), 0.58, 0.75, sub=(k / 3, 0, (k + 1) / 3, 1))
    b.solid((60, 40, 25), [box((2.0, 0.05, 0.05), (5.6 - W / 2, 2.62, zf + 0.12))])

    # Red lanterns either side of the door, hung from small brackets.
    lt = b.atlas.add(Tex(1.0, 0.6, 128, (215, 40, 30), glow=230))
    for k in range(7):
        y = 0.05 + k * 0.085
        lt.rect(0, y, 1.0, y + 0.012, (150, 20, 15), glow=170)
    lt.text("RAMEN", 0, 0.12, 0.5, 0.48, (30, 20, 20), 0.12, glow=160)
    lt.text("RAMEN", 0.5, 0.12, 1.0, 0.48, (30, 20, 20), 0.12, glow=160)
    for x in (4.45 - W / 2, 6.75 - W / 2):
        lantern(b, lt, x, 1.95, zf + 0.35, r=0.2, h=0.55)
        b.solid((30, 25, 20), [box((0.04, 0.04, 0.3), (x, 2.75, zf + 0.2))])

    # Standing lit menu board by the door.
    mt = b.atlas.add(Tex(0.6, 0.9, 128, (250, 246, 232), glow=220))
    mt.rect(0, 0.75, 0.6, 0.9, (176, 24, 24), glow=220)
    mt.text("MENU", 0, 0.75, 0.6, 0.9, (255, 255, 255), 0.1, glow=255)
    items = ["SHOYU 780", "MISO 880", "SHIO 780", "GYOZA 380", "RICE 150"]
    for k, s in enumerate(items):
        mt.text(s, 0, 0.62 - k * 0.12, 0.6, 0.72 - k * 0.12, (40, 30, 30), 0.065, glow=220)
    mt.ellipse(0.12, 0.03, 0.48, 0.14, (200, 120, 50), glow=220)
    b.solid((40, 30, 24), [box((0.68, 1.02, 0.1), (-W / 2 + 0.5 + 3.9, 0.71, zf + 0.75)),
                           box((0.05, 0.25, 0.05), (-W / 2 + 0.2 + 3.9, 0.12, zf + 0.75)),
                           box((0.05, 0.25, 0.05), (-W / 2 + 0.8 + 3.9, 0.12, zf + 0.75))])
    b.quad(mt, (-W / 2 + 0.5 + 3.9, 0.71, zf + 0.81), 0.6, 0.9)

    # Vertical blade sign at the left corner (reads top to bottom).
    bl = blade_tex(b, "RAMEN", (250, 246, 236), (176, 24, 24), 220, serif=True, border=(176, 24, 24))
    blade_sign(b, bl, bl, -W / 2 + 0.25, 4.2, 7.2, zf)

    shop_base(b, W, zf, (40, 28, 20))
    # Small eave over the shopfront.
    b.solid((50, 50, 54), [box((W, 0.1, 0.8), (0, GF - 0.82, zf + 0.4))])

    # Upper floors: flats with balconies.
    wins = [(0.6, 3.1, 0.15, 2.15, "slide"), (3.9, 6.4, 0.15, 2.15, "slide")]
    states = [["warm_curtain", "dark"], ["tv", "warm"]]
    ft = upper_facade(b, W, floors, wall, wins, states, 12)
    st = side_wall(b, D, GF + floors * UF + PARA, wall, 13, [True, False, False, True])
    H = body(b, W, D, floors, wall, ft, st)
    balcony(b, W, floors, zf)
    for f in range(floors):
        ac_unit(b, 1.0 if f == 0 else -2.0, GF + f * UF + 0.14, zf + 0.45)
    # Exhaust duct on the right side (kitchen).
    b.solid((150, 150, 152), [box((0.35, H - 1.0, 0.35), (W / 2 - 1.0, (H - 1.0) / 2 + 1.0, -D / 2 - 0.2)),
                              box((0.6, 0.6, 0.5), (W / 2 - 1.0, 1.8, -D / 2 - 0.25))])
    return b.export(), (W, D, H)


def shop_pharmacy():
    b = Builder("shop_pharmacy")
    W, D, floors = 8.5, 11.0, 3
    zf = D / 2
    wall = (214, 214, 210)
    BLUE, GREEN = (20, 92, 170), (40, 170, 90)

    # Shopfront: full glass, bright white interior with shelves of goods, auto door centre.
    t = b.atlas.add(Tex(W, GF, 64, (200, 202, 204)))
    gx0, gx1, gy0, gy1 = 0.3, W - 0.3, 0.2, 2.75
    t.vgrad(gx0, gy0, gx1, gy1, (252, 253, 255), (228, 234, 240), glow=245)
    t.rect(gx0, gy1 - 0.15, gx1, gy1 - 0.08, (255, 255, 255), glow=255)  # ceiling lights
    rnd = random.Random(21)
    cols = [(240, 90, 90), (90, 160, 230), (250, 200, 70), (120, 200, 120), (230, 130, 200), (255, 255, 255)]
    for x0 in np.arange(gx0 + 0.2, gx1 - 0.8, 1.6):
        if 3.3 < x0 + 0.6 < 5.3:
            continue
        t.rect(x0, gy0, x0 + 1.3, 1.9, (238, 240, 242), glow=235)
        for row in range(5):
            y = gy0 + 0.1 + row * 0.33
            t.rect(x0, y - 0.02, x0 + 1.3, y, (170, 175, 180), glow=200)
            x = x0 + 0.03
            while x < x0 + 1.25:
                w = rnd.uniform(0.06, 0.14)
                h = rnd.uniform(0.12, 0.26)
                t.rect(x, y, min(x + w, x0 + 1.27), y + h, rnd.choice(cols), glow=230)
                x += w + 0.02
        t.rect(x0 + 0.2, 2.1, x0 + 1.1, 2.35, (250, 220, 60), glow=250)     # price banners
        t.text("SALE", x0 + 0.2, 2.1, x0 + 1.1, 2.35, (200, 30, 30), 0.17, glow=250)
    # Auto door in the middle.
    dx0, dx1 = W / 2 - 0.9, W / 2 + 0.9
    t.rect(dx0 - 0.06, 0.1, dx1 + 0.06, 2.4, (150, 152, 156))
    t.vgrad(dx0, 0.12, dx1, 2.36, (246, 250, 255), (220, 228, 236), glow=240)
    t.rect(W / 2 - 0.03, 0.12, W / 2 + 0.03, 2.36, (150, 152, 156))
    t.text("AUTO DOOR", dx0, 1.2, dx1, 1.4, (30, 80, 150), 0.12, glow=240)
    for x in (gx0, 1.9, dx0 - 0.06, dx1 + 0.06, W - 1.9, gx1):
        t.rect(x - 0.04, gy0, x + 0.04, gy1, (150, 152, 156))
    t.rect(0, 0, W, gy0, (90, 92, 96))
    t.rect(0, gy1, W, GF, (150, 152, 156))
    b.quad(t, (0, GF / 2, zf + 0.012), W, GF)

    # Sign: blue band with white "KUSURI PLUS" and a green cross-shaped plus mark.
    sg = b.atlas.add(Tex(W - 0.2, 0.75, 96, BLUE, glow=220))
    sg.rect(0, 0, W, 0.08, (255, 210, 40), glow=240)
    px = 0.55
    sg.rect(px - 0.08, 0.18, px + 0.08, 0.64, GREEN, glow=240)
    sg.rect(px - 0.23, 0.33, px + 0.23, 0.49, GREEN, glow=240)
    sg.rect(px - 0.04, 0.22, px + 0.04, 0.6, (255, 255, 255), glow=255)
    sg.rect(px - 0.19, 0.37, px + 0.19, 0.45, (255, 255, 255), glow=255)
    sg.text("KUSURI PLUS", 1.0, 0.1, W - 0.4, 0.73, (255, 255, 255), 0.42, glow=255)
    signboard(b, sg, W, zf, y0=GF - 0.85, colour=BLUE)
    # Second sign on the first-floor facade face: "DRUG & COSMETICS" banner.
    bn = b.atlas.add(Tex(W - 1.0, 0.55, 80, (255, 255, 255), glow=200))
    bn.text("DRUG  COSMETICS  DAILY GOODS", 0, 0, W - 1.0, 0.55, BLUE, 0.28, glow=230)
    b.solid((230, 230, 230), [box((W - 0.9, 0.62, 0.12), (0, GF + 0.42, zf + 0.06))])
    b.quad(bn, (0, GF + 0.42, zf + 0.13), W - 1.0, 0.55)

    # Goods stand outside (left of door) + a basket wagon on the right, with painted fronts.
    gs = b.atlas.add(Tex(1.6, 1.1, 96, (240, 240, 240), glow=90))
    for row in range(3):
        y = 0.05 + row * 0.36
        gs.rect(0, y, 1.6, y + 0.03, (120, 120, 125), glow=60)
        x = 0.04
        while x < 1.55:
            w = rnd.uniform(0.1, 0.2)
            gs.rect(x, y + 0.03, min(x + w, 1.56), y + rnd.uniform(0.2, 0.32), rnd.choice(cols), glow=110)
            x += w + 0.02
        gs.rect(0.1, y + 0.03, 0.4, y + 0.12, (250, 220, 60), glow=160)
    for xc in (-W / 2 + 1.5, W / 2 - 1.5):
        b.solid((150, 152, 156), [box((1.7, 1.2, 0.55), (xc, 0.62, zf + 0.45))])
        b.quad(gs, (xc, 0.62, zf + 0.73), 1.6, 1.1)
        b.solid((250, 220, 60), [box((0.6, 0.35, 0.03), (xc + 0.4, 1.45, zf + 0.7))])

    shop_base(b, W, zf, (150, 152, 156))
    b.solid((230, 230, 232), [box((W, 0.1, 1.0), (0, GF - 0.9, zf + 0.5))])   # canopy

    # Upper floors: office on F2 (cool light), flats F3-F4 with windows + small rails.
    wins = [(0.5, 2.5, 0.85, 2.25, "office"), (3.25, 5.25, 0.85, 2.25, "office"),
            (6.0, 8.0, 0.85, 2.25, "office")]
    states = [["cool", "cool", "dark"], ["dark", "warm_curtain", "warm"], ["warm", "dark", "dark"]]
    ft = upper_facade(b, W, floors, wall, wins, states, 22)
    st = side_wall(b, D, GF + floors * UF + PARA, wall, 23, [False, True, True, False, False, True])
    H = body(b, W, D, floors, wall, ft, st)
    for f in (1, 2):
        y = GF + f * UF
        for x0, x1, s, top, k in wins:
            cx = x0 + (x1 - x0) / 2 - W / 2
            b.solid((80, 82, 86), [box((2.1, 0.05, 0.05), (cx, y + 1.25, zf + 0.25)),
                                   box((2.1, 0.05, 0.05), (cx, y + 0.95, zf + 0.25))])
            b.solid((80, 82, 86), [box((0.05, 0.5, 0.28), (cx - 1.03, y + 1.0, zf + 0.13)),
                                   box((0.05, 0.5, 0.28), (cx + 1.03, y + 1.0, zf + 0.13))])
    for f, x in ((1, -3.6), (2, 1.4)):
        ac_unit(b, x, GF + f * UF + 0.3, zf + 0.15)
        b.solid((90, 92, 96), [box((0.9, 0.04, 0.4), (x, GF + f * UF + 0.28, zf + 0.15))])
    # Blade sign on the right corner: green with white "DRUG".
    bl = blade_tex(b, "DRUG", GREEN, (255, 255, 255), 230, w=0.7, h=2.6)
    blade_sign(b, bl, bl, W / 2 - 0.3, 4.8, 7.4, zf, colour=(240, 240, 240))
    return b.export(), (W, D, H)


def shop_laundry():
    b = Builder("shop_laundry")
    W, D, floors = 6.5, 10.0, 2
    zf = D / 2
    wall = (176, 160, 140)
    SKY = (40, 150, 210)

    # Shopfront: one big lit window showing two rows of washers / dryers; door at right.
    t = b.atlas.add(Tex(W, GF, 72, (220, 222, 224)))
    gx0, gx1, gy0, gy1 = 0.25, W - 0.25, 0.15, 2.85
    t.vgrad(gx0, gy0, gx1, gy1, (246, 250, 255), (214, 226, 236), glow=245)
    t.rect(gx0, 0.15, gx1, 0.3, (170, 180, 188), glow=200)                      # floor
    t.rect(gx0, gy1 - 0.12, gx1, gy1 - 0.06, (255, 255, 255), glow=255)
    # dryers stacked on top (back wall), washers in front (bottom)
    x = gx0 + 0.15
    while x < 4.4:
        for y0, h, r, col in ((0.3, 0.95, 0.3, (250, 250, 250)), (1.35, 0.75, 0.24, (236, 238, 240))):
            t.rect(x, y0, x + 0.82, y0 + h, col, glow=235, outline=(150, 156, 160), width=2)
            cx, cy = x + 0.41, y0 + h * 0.45
            t.ellipse(cx - r, cy - r, cx + r, cy + r, (120, 130, 140), glow=200)
            t.ellipse(cx - r * 0.75, cy - r * 0.75, cx + r * 0.75, cy + r * 0.75, (70, 110, 150), glow=200)
            t.rect(x + 0.08, y0 + h - 0.14, x + 0.3, y0 + h - 0.05, (60, 200, 120), glow=255)
        x += 0.9
    t.rect(gx0, 2.25, 4.4, 2.6, SKY, glow=240)
    t.text("WASH 400   DRY 100 / 10MIN", gx0, 2.25, 4.4, 2.6, (255, 255, 255), 0.17, glow=255)
    # bench and a person waiting
    t.rect(4.55, 0.3, W - 0.3, 0.75, (180, 130, 80), glow=200)
    # door
    dx0, dx1 = 4.6, W - 0.35
    t.rect(dx0 - 0.06, 0.1, dx1 + 0.06, 2.45, (150, 152, 156))
    t.vgrad(dx0, 0.12, dx1, 2.4, (250, 252, 255), (220, 230, 240), glow=240)
    t.text("OPEN 24H", dx0, 1.4, dx1, 1.7, SKY, 0.15, glow=250)
    for xx in (gx0, 2.3, dx0 - 0.06, gx1):
        t.rect(xx - 0.04, gy0, xx + 0.04, gy1, (150, 152, 156))
    t.rect(0, 0, W, gy0, (90, 92, 96))
    t.rect(0, gy1, W, GF, (150, 152, 156))
    b.quad(t, (0, GF / 2, zf + 0.012), W, GF)

    sg = b.atlas.add(Tex(W - 0.2, 0.6, 96, (255, 255, 255), glow=220))
    sg.rect(0, 0, W, 0.08, SKY, glow=240)
    for k in range(4):   # bubbles
        sg.ellipse(0.15 + k * 0.12, 0.2 + (k % 2) * 0.12, 0.27 + k * 0.12, 0.32 + (k % 2) * 0.12,
                   None, glow=None, outline=SKY, width=3)
    sg.text("COIN LAUNDRY", 0.6, 0.08, W - 0.2, 0.6, SKY, 0.36, glow=255)
    signboard(b, sg, W, zf, y0=GF - 0.7, colour=(240, 240, 240))
    shop_base(b, W, zf, (150, 152, 156))
    awning(b, W, zf, GF - 0.72, 0.8, 0.35, colour=SKY)

    # Upper flats with balconies.
    wins = [(0.5, 2.9, 0.15, 2.15, "slide"), (3.6, 6.0, 0.15, 2.15, "slide")]
    states = [["dark", "warm"], ["warm_curtain", "warm_curtain"]]
    ft = upper_facade(b, W, floors, wall, wins, states, 32)
    st = side_wall(b, D, GF + floors * UF + PARA, wall, 33, [True, True, False, False])
    H = body(b, W, D, floors, wall, ft, st)
    balcony(b, W, floors, zf, colour=(190, 186, 180), panel=(120, 110, 100))
    ac_unit(b, -2.0, GF + 0.14, zf + 0.45)
    ac_unit(b, 1.6, GF + UF + 0.14, zf + 0.45)
    # laundry pole with a towel on the top balcony
    y = GF + UF
    b.solid((200, 200, 200), [box((W - 1.0, 0.03, 0.03), (0, y + 1.75, zf + 0.6))])
    b.solid((230, 120, 130), [box((0.5, 0.6, 0.02), (-1.5, y + 1.45, zf + 0.6))])
    # Small lit wall sign on the side (sticking out).
    bl = blade_tex(b, "LAUNDRY", (255, 255, 255), SKY, 230, w=0.6, h=2.8)
    blade_sign(b, bl, bl, W / 2 - 0.25, 4.1, 6.9, zf, out=0.65, colour=(240, 240, 240))
    return b.export(), (W, D, H)


def shop_izakaya():
    b = Builder("shop_izakaya")
    W, D, floors = 7.5, 11.0, 2
    zf = D / 2
    wall = (120, 110, 100)
    RED = (200, 30, 26)

    # Shopfront: dark wood slats, a lattice window and a sliding door with warm glow.
    t = b.atlas.add(Tex(W, GF, 64, (44, 30, 22)))
    for i in range(int(W / 0.1)):
        x = i * 0.1
        t.rect(x, 0, x + 0.015, GF, (30, 20, 14))
    t.rect(0, 0, W, 0.4, (90, 88, 84))                               # stone base
    for i in range(8):
        t.rect(i * W / 8, 0, i * W / 8 + 0.02, 0.4, (60, 58, 56))
    # lattice window (left)
    wx0, wx1, wy0, wy1 = 0.4, 3.2, 1.0, 2.6
    t.vgrad(wx0, wy0, wx1, wy1, (255, 200, 130), (210, 120, 60), glow=220)
    for k in range(3):
        x = wx0 + 0.3 + k * 0.9
        t.ellipse(x, wy0 + 0.35, x + 0.4, wy0 + 0.75, (90, 50, 30), glow=110)
        t.rect(x - 0.05, wy0, x + 0.45, wy0 + 0.4, (110, 60, 35), glow=110)
    for k in range(15):
        x = wx0 + k * (wx1 - wx0) / 14
        t.rect(x - 0.02, wy0, x + 0.02, wy1, (36, 24, 16))
    for k in range(5):
        y = wy0 + k * (wy1 - wy0) / 4
        t.rect(wx0, y - 0.02, wx1, y + 0.02, (36, 24, 16))
    # sliding door (right) with warm paper panels
    dx0, dx1 = 4.3, 6.9
    t.rect(dx0 - 0.08, 0.4, dx1 + 0.08, 2.5, (26, 18, 12))
    t.vgrad(dx0, 0.45, dx1, 2.45, (255, 214, 150), (230, 150, 80), glow=235)
    for k in range(1, 4):
        x = dx0 + k * (dx1 - dx0) / 4
        t.rect(x - 0.025, 0.45, x + 0.025, 2.45, (36, 24, 16))
    for y in (0.9, 1.4, 1.95):
        t.rect(dx0, y - 0.02, dx1, y + 0.02, (36, 24, 16))
    t.rect((dx0 + dx1) / 2 - 0.05, 0.45, (dx0 + dx1) / 2 + 0.05, 2.45, (26, 18, 12))
    # menu sheets pasted by the door
    for k, s in enumerate(["BEER 500", "SAKE 600", "YAKITORI"]):
        y = 2.0 - k * 0.32
        t.rect(3.45, y, 4.05, y + 0.28, (246, 238, 214), glow=150)
        t.text(s, 3.45, y, 4.05, y + 0.28, (40, 20, 10), 0.075, glow=150)
    t.noise(5, 41)
    b.quad(t, (0, GF / 2, zf + 0.012), W, GF)

    # Wooden plank sign with "IZAKAYA TORI", lit from below by spotlights.
    sg = b.atlas.add(Tex(4.6, 0.7, 96, (120, 80, 46), glow=150))
    for k in range(6):
        y = 0.05 + k * 0.11
        sg.rect(0, y, 4.6, y + 0.015, (100, 64, 36), glow=130)
    sg.rect(0, 0, 4.6, 0.05, (60, 40, 24), glow=100)
    sg.rect(0, 0.65, 4.6, 0.7, (60, 40, 24), glow=100)
    sg.text("IZAKAYA TORI", 0, 0.06, 4.6, 0.64, (250, 244, 228), 0.4, glow=255, serif=True)
    b.solid((40, 28, 18), [box((4.8, 0.82, 0.14), (0, GF - 0.55, zf + 0.07))])
    b.quad(sg, (0, GF - 0.55, zf + 0.15), 4.6, 0.7)
    b.solid((30, 30, 30), [box((0.08, 0.08, 0.4), (x, GF - 0.1, zf + 0.25)) for x in (-1.6, 0, 1.6)])

    # Short tiled eave (hisashi) above the door / window.
    m = box((W + 0.1, 0.08, 0.95), (0, 0, 0))
    m.apply_transform(trimesh.transformations.rotation_matrix(math.radians(18), [1, 0, 0]))
    m.apply_translation((0, 2.66, zf + 0.45))
    b.solid((50, 52, 58), [m])

    # Noren on the door (dark indigo, white "TORI").
    nt = b.atlas.add(Tex(2.4, 0.7, 96, (48, 50, 96), glow=90))
    nt.text("TORI", 0, 0.05, 2.4, 0.6, (255, 255, 255), 0.34, glow=230, serif=True)
    for k in range(4):
        cx = 4.3 + 0.3 + k * 0.6 + 0.0 - W / 2
        b.quad(nt, (cx, 2.15, zf + 0.12), 0.58, 0.7, sub=(k / 4, 0, (k + 1) / 4, 1))
    b.solid((60, 40, 25), [box((2.6, 0.05, 0.05), (5.6 - W / 2, 2.52, zf + 0.12))])

    # Lanterns: two big red ones by the door, a string of small white ones along the eave.
    rl = b.atlas.add(Tex(1.0, 0.6, 128, RED, glow=235))
    for k in range(8):
        y = 0.04 + k * 0.075
        rl.rect(0, y, 1.0, y + 0.01, (140, 20, 15), glow=170)
    rl.text("SAKE", 0, 0.12, 0.5, 0.48, (20, 16, 14), 0.13, glow=170)
    rl.text("SAKE", 0.5, 0.12, 1.0, 0.48, (20, 16, 14), 0.13, glow=170)
    for x in (4.05 - W / 2, 7.15 - W / 2):
        lantern(b, rl, x, 1.6, zf + 0.4, r=0.26, h=0.7)
        b.solid((30, 25, 20), [box((0.04, 0.04, 0.35), (x, 2.6, zf + 0.22))])
    wl = b.atlas.add(Tex(1.0, 0.4, 96, (250, 244, 226), glow=230))
    for k in range(5):
        y = 0.04 + k * 0.08
        wl.rect(0, y, 1.0, y + 0.01, (200, 180, 150), glow=200)
    wl.text("TORI", 0, 0.08, 0.5, 0.32, (200, 30, 26), 0.1, glow=230)
    wl.text("TORI", 0.5, 0.08, 1.0, 0.32, (200, 30, 26), 0.1, glow=230)
    for k in range(6):
        x = -W / 2 + 0.6 + k * 0.5
        lantern(b, wl, x, 2.35, zf + 0.78, r=0.11, h=0.28)
    b.solid((20, 20, 20), [box((3.0, 0.02, 0.02), (-W / 2 + 1.85, 2.92, zf + 0.78))])

    # Beer crates and a potted plant by the wall.
    b.solid((200, 160, 40), [box((0.45, 0.32, 0.35), (-W / 2 + 0.5, 0.16, zf + 0.3)),
                             box((0.45, 0.32, 0.35), (-W / 2 + 0.5, 0.48, zf + 0.3))])
    b.solid((60, 120, 50), [box((0.45, 0.8, 0.45), (-0.25, 0.6, zf + 0.3))])
    b.solid((90, 60, 40), [box((0.4, 0.35, 0.4), (-0.25, 0.18, zf + 0.3))])
    shop_base(b, W, zf, (30, 20, 14))

    # Upper floors: flats with small iron-railed windows (no balcony), one unit with a sign.
    wins = [(0.6, 2.4, 0.9, 2.3, "slide"), (2.85, 4.65, 0.9, 2.3, "slide"), (5.1, 6.9, 0.9, 2.3, "slide")]
    states = [["warm", "dark", "warm_curtain"], ["dark", "tv", "dark"]]
    ft = upper_facade(b, W, floors, wall, wins, states, 42, trim=(70, 64, 58))
    st = side_wall(b, D, GF + floors * UF + PARA, wall, 43, [False, True, False, True])
    H = body(b, W, D, floors, wall, ft, st)
    for f in range(floors):
        y = GF + f * UF
        for x0, x1, s, top, k in wins:
            cx = x0 + (x1 - x0) / 2 - W / 2
            b.solid((40, 40, 44), [box((1.9, 0.05, 0.05), (cx, y + 1.3, zf + 0.22)),
                                   box((1.9, 0.04, 0.04), (cx, y + 1.0, zf + 0.22)),
                                   box((0.04, 0.5, 0.24), (cx - 0.93, y + 1.05, zf + 0.12)),
                                   box((0.04, 0.5, 0.24), (cx + 0.93, y + 1.05, zf + 0.12))])
    for f, x in ((0, -1.1), (1, 2.3)):
        ac_unit(b, x, GF + f * UF + 0.25, zf + 0.15, face=(200, 200, 196))
        b.solid((60, 60, 64), [box((0.9, 0.04, 0.4), (x, GF + f * UF + 0.23, zf + 0.15))])
    # Vertical red blade sign.
    bl = blade_tex(b, "TORI", RED, (255, 255, 255), 230, w=0.7, h=2.4, serif=True)
    blade_sign(b, bl, bl, -W / 2 + 0.3, 3.9, 6.3, zf, colour=(40, 28, 18))
    return b.export(), (W, D, H)


def shop_closed():
    b = Builder("shop_closed")
    W, D, floors = 6.0, 9.5, 2
    zf = D / 2
    wall = (222, 210, 190)

    # Shopfront: steel roller shutter (down), a side door and a notice taped on it.
    t = b.atlas.add(Tex(W, GF, 64, (150, 152, 150)))
    sx0, sx1 = 0.25, 4.55
    t.rect(sx0, 0.05, sx1, 2.75, (160, 162, 160))
    for k in range(int(2.7 / 0.06)):
        y = 0.05 + k * 0.06
        t.rect(sx0, y, sx1, y + 0.012, (120, 122, 122))
        t.rect(sx0, y + 0.03, sx1, y + 0.035, (184, 186, 184))
    t.rect(sx0, 0.05, sx1, 0.14, (90, 92, 92))                           # bottom bar
    t.rect(2.2, 0.08, 2.6, 0.12, (60, 60, 60))                           # handle
    t.rect(sx0, 2.75, sx1, 3.05, (120, 122, 122))                        # shutter box
    t.rect(3.2, 1.2, 3.7, 1.8, (250, 250, 246))                          # notice paper
    t.text("CLOSED", 3.2, 1.55, 3.7, 1.75, (40, 40, 40), 0.07)
    t.text("7:00-19:00", 3.2, 1.3, 3.7, 1.5, (60, 60, 60), 0.05)
    # side door to the flats upstairs: glass with dim stair light
    dx0, dx1 = 4.85, 5.75
    t.rect(dx0 - 0.06, 0.05, dx1 + 0.06, 2.3, (90, 80, 70))
    t.vgrad(dx0, 0.1, dx1, 2.25, (210, 200, 170), (140, 130, 110), glow=140)
    t.rect(dx0 + 0.1, 2.35, dx1 - 0.1, 2.55, (240, 236, 220), glow=170)  # door number plate
    t.text("201-202", dx0 + 0.1, 2.35, dx1 - 0.1, 2.55, (40, 40, 40), 0.08, glow=170)
    t.noise(6, 51)
    b.quad(t, (0, GF / 2, zf + 0.012), W, GF)

    # Unlit wooden-look sign "BAKERY MUGI" with a faint glow from a small lamp.
    sg = b.atlas.add(Tex(W - 0.2, 0.62, 96, (236, 222, 196), glow=28))
    sg.rect(0, 0, W, 0.05, (150, 100, 60), glow=20)
    sg.ellipse(0.25, 0.14, 0.65, 0.48, (200, 150, 80), glow=30)        # loaf-shaped mark
    sg.rect(0.33, 0.28, 0.57, 0.31, (150, 100, 60), glow=30)
    sg.text("BAKERY MUGI", 0.7, 0.06, W - 0.3, 0.6, (120, 70, 40), 0.38, glow=40, serif=True)
    signboard(b, sg, W, zf, y0=GF - 0.66, colour=(150, 100, 60))
    # striped awning, rolled half up
    aw = b.atlas.add(Tex(W, 0.26, 64, (240, 236, 226), glow=0))
    for k in range(int(W / 0.4)):
        aw.rect(k * 0.4, 0, k * 0.4 + 0.2, 0.26, (150, 60, 40))
    awning(b, W, zf, GF - 0.68, 0.55, 0.25, tex=aw, colour=(150, 60, 40))
    shop_base(b, W, zf, (130, 110, 90))

    # Lit drinks vending machine in front of the shutter (right of the door, by the wall).
    vt = b.atlas.add(Tex(0.96, 1.75, 96, (240, 244, 248), glow=240))
    vt.rect(0, 1.45, 0.96, 1.75, (40, 120, 200), glow=240)
    vt.text("DRINKS", 0, 1.45, 0.96, 1.75, (255, 255, 255), 0.13, glow=255)
    rnd = random.Random(52)
    cols = [(220, 40, 40), (40, 140, 220), (250, 200, 40), (60, 170, 80), (240, 240, 240), (120, 70, 40)]
    for row in range(3):
        y = 0.95 + row * 0.165
        vt.rect(0.04, y - 0.01, 0.92, y + 0.15, (210, 220, 230), glow=240)
        for k in range(7):
            x = 0.07 + k * 0.122
            vt.rect(x, y + 0.02, x + 0.08, y + 0.13, rnd.choice(cols), glow=245)
            vt.rect(x + 0.02, y - 0.005, x + 0.06, y + 0.01, (255, 80, 60), glow=255)
    vt.rect(0.05, 0.2, 0.6, 0.85, (190, 196, 204), glow=120)
    vt.rect(0.68, 0.55, 0.88, 0.8, (60, 60, 64), glow=60)
    vt.rect(0.1, 0.25, 0.55, 0.4, (40, 40, 44), glow=40)
    vx = -W / 2 + 0.9
    b.solid((236, 240, 244), [box((1.0, 1.85, 0.75), (vx, 0.925, zf + 0.42))])
    b.quad(vt, (vx, 0.95, zf + 0.8), 0.96, 1.75)
    b.solid((90, 92, 96), [box((0.5, 0.75, 0.3), (vx + 0.8, 0.375, zf + 0.25))])   # bottle bin

    # Upper floors: flats with balconies, one lit, one with TV glow.
    wins = [(0.5, 2.7, 0.15, 2.15, "slide"), (3.3, 5.5, 0.15, 2.15, "slide")]
    states = [["warm", "dark"], ["dark", "warm_curtain"]]
    ft = upper_facade(b, W, floors, wall, wins, states, 53)
    st = side_wall(b, D, GF + floors * UF + PARA, wall, 54, [True, False, True, False])
    H = body(b, W, D, floors, wall, ft, st)
    balcony(b, W, floors, zf, colour=(230, 222, 206), panel=(140, 120, 100))
    ac_unit(b, 1.3, GF + 0.14, zf + 0.45)
    ac_unit(b, -1.5, GF + UF + 0.14, zf + 0.45)
    # Gable roof sign? keep a simple flat roof; a TV antenna mast on top.
    b.solid((150, 150, 150), [box((0.05, 2.0, 0.05), (W / 2 - 1.0, H + 1.0, -1.0)),
                              box((1.2, 0.04, 0.04), (W / 2 - 1.0, H + 1.7, -1.0)),
                              box((0.9, 0.04, 0.04), (W / 2 - 1.0, H + 1.4, -1.0))])
    return b.export(), (W, D, H)


if __name__ == "__main__":
    for fn in (shop_ramen, shop_pharmacy, shop_laundry, shop_izakaya, shop_closed):
        path, (W, D, H) = fn()
        print("   size %.1f x %.1f x %.1f m, %d KB" % (W, D, H, os.path.getsize(path) // 1024))
