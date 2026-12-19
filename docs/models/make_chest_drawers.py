"""Generate the chest of drawers (tansu) for the main room (rustic brown wood fronts, black side frame).

    pip install numpy trimesh pillow pygltflib
    python3 -B docs/models/make_chest_drawers.py

Writes assets/models/chest_drawers.glb: a light "shabby oak" chest, 0.80 m wide,
1.36 m tall and 0.40 m deep (top 0.82 x 0.415 with a small overhang), with two small
drawers in the top row and five full-width drawers below. The fronts have no handles;
a thin dark finger groove runs under each front.

Nodes (all under the glTF root):
  Carcass          sides, top, bottom, back, rails, plinth (oak) + CarcassGrooves (dark)
  Drawer0..Drawer6 one drawer each, an open-top box (front, sides, back, bottom).
                   The node origin is the centre of the bottom edge of the drawer FRONT
                   face, so the scene slides the node along +Z to open it.
    DrawerNContents  folded clothes inside (one vertex-coloured mesh per drawer)
Drawer0 / Drawer1 are the small top-left / top-right drawers, Drawer2..Drawer6 the
large ones from top to bottom (DRAWERS below has the exact positions).

Conventions as in town_common.py: metres, y = 0 is the floor, the front faces +Z, the
footprint is centred on x = 0, z = 0. One oak texture (512 px, tileable, grain along
X with a few knots) shared by every wooden part; the sampler asks for nearest filtering
with mipmaps (Godot: TEXTURE_FILTER_NEAREST_WITH_MIPMAPS). Clothes are plain vertex
colours, so each drawer costs two draw calls (oak + contents).
"""

import os
import sys

import numpy as np
import trimesh
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, dedupe_images, merge, srgb  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "models", "chest_drawers.glb")
RNG = np.random.default_rng(7)

W, H, D = 0.80, 1.36, 0.40          # carcass outside (as tall as the bookshelf next to it)
T = 0.018                            # side / front board thickness
TOP_T = 0.03                         # top board
PLINTH_H = 0.06
BOTTOM_T = 0.018
GROOVE = 0.016                       # dark finger groove under each front
GAP = 0.002                          # gap around each front
FRONT_Z = D / 2                      # front plane of the carcass
IN_X = W / 2 - T                     # inner half width (0.382)
BOX_LEN = 0.34                       # drawer box depth behind the front panel
WOOD_TILE = (0.85, 0.85)             # metres per texture tile

# Rows from the top: (front height, [(x0, x1) of each front]).
Y_TOP_IN = H - TOP_T                 # underside of the top (0.82)
Y_BOT_IN = PLINTH_H + BOTTOM_T       # top of the bottom board (0.078)
ROW_TOP_H = 0.148
N_LARGE = 5                          # full-width drawers below the small ones
ROW_H = (Y_TOP_IN - Y_BOT_IN - ROW_TOP_H - (N_LARGE + 1) * GROOVE) / N_LARGE   # 0.20


def _rows():
    """List of drawers: dict(name, x0, x1, y0, y1) for the FRONT panel, top row first."""
    out = []
    y1 = Y_TOP_IN
    heights = [ROW_TOP_H] + [ROW_H] * N_LARGE
    for r, h in enumerate(heights):
        y0 = y1 - h
        if r == 0:
            spans = [(-IN_X + GAP, -0.008 - GAP), (0.008 + GAP, IN_X - GAP)]
        else:
            spans = [(-IN_X + GAP, IN_X - GAP)]
        for x0, x1 in spans:
            out.append(dict(name="Drawer%d" % len(out), x0=x0, x1=x1, y0=y0, y1=y1 - GAP))
        y1 = y0 - GROOVE
    return out


DRAWERS = _rows()


# ---------------------------------------------------------------- texture --

def _noise(size, scale_u, scale_v, seed):
    """Tileable smooth noise in -1..1 (filtered white noise via FFT)."""
    rng = np.random.default_rng(seed)
    n = rng.normal(0, 1, (size, size))
    f = np.fft.fftfreq(size) * size
    fv, fu = np.meshgrid(f, f, indexing="ij")
    k = np.exp(-((fu / scale_u) ** 2 + (fv / scale_v) ** 2))
    out = np.real(np.fft.ifft2(np.fft.fft2(n) * k))
    return out / (np.abs(out).max() + 1e-9)


def oak_texture(size=512):
    """Light greyish-beige oak: long grain lines along u (x), fine fibres and knots."""
    v, u = np.meshgrid(np.arange(size) / size, np.arange(size) / size, indexing="ij")
    warp = 0.9 * _noise(size, 2.0, 4.0, 1) + 0.25 * _noise(size, 5.0, 10.0, 2)
    t = v * 34 + warp * 2.2
    # Knots: rings around a few centres, pushing the grain aside.
    knots = [(0.22, 0.31, 0.018), (0.71, 0.74, 0.013), (0.48, 0.08, 0.009)]
    knot_dark = np.zeros_like(u)
    for ku, kv, kr in knots:
        du = (u - ku + 0.5) % 1.0 - 0.5
        dv = (v - kv + 0.5) % 1.0 - 0.5
        d = np.sqrt((du / 3.2) ** 2 + dv ** 2)          # stretched along the grain
        bump = np.exp(-(d / (kr * 2.6)) ** 2)
        t += 3.0 * bump * np.sign(dv + 1e-6) * 0.5 + 6.0 * np.exp(-(d / kr) ** 2) * d / kr
        knot_dark = np.maximum(knot_dark, np.exp(-(d / (kr * 0.75)) ** 2))
        knot_dark = np.maximum(knot_dark, 0.45 * np.exp(-(d / (kr * 1.3)) ** 2))
    ring = (t % 1.0)
    lines = np.exp(-((ring - 0.5) / 0.07) ** 2)          # thin dark late-wood lines
    lines2 = np.exp(-(((t * 2.0) % 1.0 - 0.5) / 0.05) ** 2) * 0.35
    fibre = _noise(size, 64.0, 2.0, 3) * 0.5 + _noise(size, 128.0, 4.0, 4) * 0.5   # streaks
    blotch = _noise(size, 3.0, 3.0, 5)
    shade = (1.0 - 0.18 * lines - 0.07 * lines2 + 0.05 * fibre + 0.04 * blotch)
    base = np.array([158, 104, 62], float)               # rustic brown wood (sRGB)
    grey = np.array([128, 84, 52], float)                # darker brown streaks
    g = np.clip(0.5 + 0.5 * _noise(size, 6.0, 1.5, 6), 0, 1)[..., None] * 0.35
    rgb = base * (1 - g) + grey * g
    rgb = rgb * shade[..., None]
    knot_col = np.array([78, 48, 28], float)
    kd = np.clip(knot_dark, 0, 1)[..., None]
    rgb = rgb * (1 - kd) + knot_col * kd
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))


OAK_IMAGE = oak_texture()


def oak_material():
    return trimesh.visual.material.PBRMaterial(
        name="ShabbyOak", baseColorTexture=OAK_IMAGE, baseColorFactor=[1.0, 1.0, 1.0, 1.0],
        metallicFactor=0.0, roughnessFactor=0.78)


# ---------------------------------------------------------------- helpers --

def wbox(size, center, uv_shift=None):
    """Oak box with UVs in metres / WOOD_TILE, shifted so boards do not repeat."""
    m = box(size, center, tile=WOOD_TILE)
    shift = RNG.random(2) if uv_shift is None else np.asarray(uv_shift, float)
    m.metadata["uv"] = m.metadata["uv"] + shift
    return m


def textured_mesh(parts, material):
    m = merge(parts)
    out = trimesh.Trimesh(m.vertices, m.faces, process=False)
    out.visual = trimesh.visual.TextureVisuals(uv=m.metadata["uv"], material=material)
    return out


def coloured_mesh(parts):
    """parts: list of (mesh, sRGB colour). One mesh with vertex colours (linear)."""
    meshes = []
    for mesh, colour in parts:
        m = trimesh.Trimesh(mesh.vertices.copy(), mesh.faces.copy(), process=False)
        lin = np.round(np.array(srgb(*colour)) * 255).astype(np.uint8)
        m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=np.tile(lin, (len(m.vertices), 1)))
        meshes.append(m)
    return trimesh.util.concatenate(meshes)


def rounded_box(size, radius, center, subdiv=1):
    """Soft box (folded cloth). Smooth normals from shared vertices."""
    s = trimesh.creation.icosphere(subdivisions=subdiv, radius=1.0)
    v = np.sign(s.vertices) * np.abs(s.vertices) ** 0.25
    v = v / np.abs(v).max(axis=1, keepdims=True)
    half = np.array(size, float) / 2
    r = np.minimum(radius, half * 0.95)
    verts = v * (half - r) + s.vertices * r
    m = trimesh.Trimesh(verts + np.asarray(center, float), s.faces, process=True)
    return m


def plain_box(size, center):
    m = trimesh.creation.box(extents=size)
    m.apply_translation(center)
    return m


# ---------------------------------------------------------------- carcass --

def carcass():
    wood = []
    hx = W / 2
    # Sides.
    dark = []
    frame_col = (0.13, 0.13, 0.14)       # black fabric / metal frame of the side panels
    for sx in (-1, 1):
        dark.append((plain_box([T, Y_TOP_IN, D], [sx * (hx - T / 2), Y_TOP_IN / 2, 0]), frame_col))
    # Top with a small overhang at the front and the sides.
    wood.append(wbox([W + 0.02, TOP_T, D + 0.015], [0, H - TOP_T / 2, 0.0075]))
    # Bottom board, plinth (recessed 12 mm), back.
    wood.append(wbox([2 * IN_X, BOTTOM_T, D - 0.01], [0, PLINTH_H + BOTTOM_T / 2, 0.005]))
    wood.append(wbox([2 * IN_X, PLINTH_H, T], [0, PLINTH_H / 2, FRONT_Z - 0.012 - T / 2]))
    wood.append(wbox([2 * IN_X, Y_TOP_IN - PLINTH_H, 0.008], [0, (Y_TOP_IN + PLINTH_H) / 2, -D / 2 + 0.004]))
    groove_col = (0.07, 0.06, 0.05)
    # Rails between the rows (dust boards) and the dark groove under each front row.
    for d in DRAWERS:
        if d["x0"] > 0:
            continue  # one rail per row
        y_g1 = d["y0"]
        y_g0 = d["y0"] - GROOVE
        wood.append(wbox([2 * IN_X, 0.012, D - 0.04], [0, y_g0 + 0.006, -0.01]))
        dark.append((plain_box([2 * IN_X, GROOVE, 0.03], [0, (y_g0 + y_g1) / 2, FRONT_Z - 0.004 - 0.015]), groove_col))
    # Vertical divider between the two small drawers (dark front edge).
    top = DRAWERS[0]
    wood.append(wbox([0.016, top["y1"] - top["y0"] + GAP, D - 0.04], [0, (top["y0"] + top["y1"] + GAP) / 2, -0.01]))
    dark.append((plain_box([0.016, top["y1"] - top["y0"] + GAP, 0.012], [0, (top["y0"] + top["y1"] + GAP) / 2, FRONT_Z - 0.004 - 0.006]), groove_col))
    # Dark shadow line under the top board (gap above the top fronts).
    dark.append((plain_box([2 * IN_X, GAP + 0.001, 0.01], [0, Y_TOP_IN - GAP / 2, FRONT_Z - 0.01]), groove_col))
    return wood, dark


# ----------------------------------------------------------------- drawers --

def drawer_box(d):
    """Open-top drawer in node space (origin: bottom centre of the front face)."""
    w = d["x1"] - d["x0"]
    h = d["y1"] - d["y0"]
    wall = 0.012
    box_w = w - 0.02                 # the box is a little narrower than the front
    box_h = h - 0.025                # and lower, so it clears the rail above
    z_back_of_front = -T
    parts = [wbox([w, h, T], [0, h / 2, -T / 2])]
    zc = z_back_of_front - BOX_LEN / 2
    for sx in (-1, 1):
        parts.append(wbox([wall, box_h, BOX_LEN], [sx * (box_w / 2 - wall / 2), 0.004 + box_h / 2, zc]))
    parts.append(wbox([box_w - 2 * wall, box_h, wall], [0, 0.004 + box_h / 2, z_back_of_front - BOX_LEN + wall / 2]))
    parts.append(wbox([box_w, 0.008, BOX_LEN], [0, 0.004 + 0.004, zc]))
    inner = dict(x=(box_w / 2 - wall), y=0.012, z0=z_back_of_front - 0.004, z1=z_back_of_front - BOX_LEN + wall + 0.004,
                 h=box_h - 0.008)
    return parts, inner


def folded_stack(x, z, y, size, colours, layer_h, jitter=0.006):
    """A stack of folded garments: one soft slab per garment, slightly offset."""
    out = []
    for i, c in enumerate(colours):
        dx, dz = RNG.uniform(-jitter, jitter, 2)
        sx = size[0] * RNG.uniform(0.97, 1.0)
        out.append((rounded_box([sx, layer_h, size[1]], layer_h * 0.45,
                                [x + dx, y + layer_h * (i + 0.5), z + dz]), c))
        # Fold line: a thin darker band across the front edge of the slab.
        fold = tuple(cc * 0.8 for cc in c)
        out.append((plain_box([sx * 0.9, layer_h * 0.3, 0.004],
                              [x + dx, y + layer_h * (i + 0.5), z + dz + size[1] / 2 + 0.0005]), fold))
    # Top garment: the folded-in middle panel and a collar / waistband line on top.
    top_y = y + layer_h * len(colours)
    c = colours[-1]
    out.append((plain_box([size[0] * 0.56, 0.004, size[1] * 0.9],
                          [x + dx, top_y + 0.0005, z + dz]), tuple(cc * 0.9 for cc in c)))
    out.append((plain_box([size[0] * 0.3, 0.004, 0.018],
                          [x + dx, top_y + 0.002, z + dz - size[1] * 0.36]), tuple(cc * 0.75 for cc in c)))
    return out


def sock_roll(x, z, y, colour, length=0.09, r=0.026):
    c = trimesh.creation.capsule(height=length - 2 * r, radius=r, count=[8, 6])
    c.apply_transform(trimesh.transformations.rotation_matrix(np.pi / 2, [0, 1, 0]))
    c.apply_translation([x, y + r, z])
    cuff = trimesh.creation.cylinder(radius=r * 1.04, height=0.02, sections=8)
    cuff.apply_transform(trimesh.transformations.rotation_matrix(np.pi / 2, [0, 1, 0]))
    cuff.apply_translation([x + length / 2 - r * 0.9, y + r, z])
    return [(c, colour), (cuff, tuple(cc * 0.85 for cc in colour))]


def contents(index, inner):
    """Clothes inside drawer `index` (node space)."""
    xi, y0 = inner["x"], inner["y"]
    z0, z1 = inner["z0"], inner["z1"]       # front (higher z) .. back
    zm = (z0 + z1) / 2
    depth = z0 - z1
    out = []
    if index >= 5:  # the two extra large drawers repeat the T-shirt and jeans drawers
        index -= 3
    if index == 0:  # small top-left: rolled socks in rows
        cols = [(0.15, 0.15, 0.17), (0.85, 0.85, 0.83), (0.42, 0.45, 0.52), (0.62, 0.28, 0.25),
                (0.25, 0.32, 0.45), (0.70, 0.66, 0.58), (0.20, 0.20, 0.22), (0.55, 0.62, 0.48)]
        k = 0
        for row in range(4):
            for col in range(3):
                x = -xi + 0.06 + col * 0.105
                z = z0 - 0.04 - row * 0.072
                out += sock_roll(x, z, y0, cols[k % len(cols)])
                k += 1
    elif index == 1:  # small top-right: folded underwear + a small pouch
        cols = [(0.92, 0.92, 0.90), (0.30, 0.34, 0.46), (0.68, 0.70, 0.74), (0.86, 0.74, 0.70)]
        for i, c in enumerate(cols):
            x = -xi + 0.085 + (i % 2) * 0.155
            z = z0 - 0.065 - (i // 2) * 0.13
            out += folded_stack(x, z, y0, [0.14, 0.11], [c, c, tuple(cc * 0.95 for cc in c)], 0.016)
        pouch = rounded_box([0.07, 0.05, 0.1], 0.022, [xi - 0.05, y0 + 0.025, z1 + 0.07])
        out.append((pouch, (0.55, 0.42, 0.30)))
        zip_ = plain_box([0.072, 0.006, 0.004], [xi - 0.05, y0 + 0.042, z1 + 0.07 + 0.048])
        out.append((zip_, (0.80, 0.78, 0.70)))
    elif index == 2:  # T-shirts: three stacks
        stacks = [
            [(0.93, 0.93, 0.91), (0.93, 0.93, 0.91), (0.20, 0.22, 0.26), (0.93, 0.93, 0.91)],
            [(0.35, 0.47, 0.64), (0.58, 0.60, 0.62), (0.35, 0.47, 0.64), (0.66, 0.36, 0.34)],
            [(0.22, 0.22, 0.24), (0.86, 0.80, 0.62), (0.48, 0.58, 0.44), (0.22, 0.22, 0.24)],
        ]
        for i, cols in enumerate(stacks):
            x = -xi + 0.12 + i * 0.235
            out += folded_stack(x, zm, y0, [0.21, 0.28], cols, 0.028)
    elif index == 3:  # jeans and a hoodie
        jeans = [(0.20, 0.28, 0.45), (0.27, 0.36, 0.55), (0.14, 0.18, 0.30)]
        out += folded_stack(-xi + 0.13, zm, y0, [0.24, 0.29], jeans, 0.034)
        out += folded_stack(-xi + 0.38, zm, y0, [0.22, 0.29],
                            [(0.40, 0.42, 0.40), (0.20, 0.28, 0.45)], 0.034)
        hoodie = [(0.62, 0.62, 0.60), (0.55, 0.20, 0.22)]
        out += folded_stack(xi - 0.115, zm, y0, [0.21, 0.29], hoodie, 0.04)
    else:  # towels (rolled + folded) and pyjamas
        towels = [(0.95, 0.94, 0.90), (0.62, 0.78, 0.82), (0.95, 0.94, 0.90)]
        out += folded_stack(-xi + 0.13, zm, y0, [0.24, 0.29], towels, 0.04)
        for i, c in enumerate([(0.98, 0.84, 0.70), (0.62, 0.78, 0.82), (0.80, 0.86, 0.74)]):
            roll = trimesh.creation.cylinder(radius=0.035, height=0.24, sections=10)
            roll.apply_translation([-xi + 0.31 + i * 0.075, y0 + 0.035, zm])
            out.append((roll, c))
            swirl = trimesh.creation.annulus(r_min=0.012, r_max=0.02, height=0.002, sections=10)
            swirl.apply_translation([-xi + 0.31 + i * 0.075, y0 + 0.035, zm + 0.121])
            out.append((swirl, tuple(cc * 0.8 for cc in c)))
        pj = [(0.70, 0.74, 0.86), (0.70, 0.74, 0.86)]
        out += folded_stack(xi - 0.11, zm, y0, [0.2, 0.27], pj, 0.03)
    # Keep everything inside the box.
    for m, _ in out:
        assert m.bounds[1][1] < inner["h"] + y0, ("too tall", index, m.bounds)
        assert m.bounds[0][2] > z1 - 1e-3 and m.bounds[1][2] < z0 + 1e-3, ("depth", index, m.bounds)
    return out


# ------------------------------------------------------------------ export --

def _set_samplers(path):
    """Nearest filtering with mipmaps, repeat wrap (Godot: NEAREST_WITH_MIPMAPS)."""
    import pygltflib
    g = pygltflib.GLTF2().load(path)
    g.samplers = [pygltflib.Sampler(magFilter=9728, minFilter=9986, wrapS=10497, wrapT=10497)]
    for t in g.textures:
        t.sampler = 0
    # Vertex-coloured meshes have no material: give them a plain white one.
    prims = [p for m in g.meshes for p in m.primitives if p.attributes.COLOR_0 is not None and p.material is None]
    if prims:
        g.materials.append(pygltflib.Material(
            name="Cloth", pbrMetallicRoughness=pygltflib.PbrMetallicRoughness(
                baseColorFactor=[1.0, 1.0, 1.0, 1.0], metallicFactor=0.0, roughnessFactor=0.95)))
        for p in prims:
            p.material = len(g.materials) - 1
    g.save_binary(path)


def main():
    oak = oak_material()
    scene = trimesh.Scene()
    tris = 0
    wood, dark = carcass()
    for name, mesh in (("Carcass", textured_mesh(wood, oak)), ("CarcassGrooves", coloured_mesh(dark))):
        scene.add_geometry(mesh, node_name=name, geom_name=name)
        tris += len(mesh.faces)
    for i, d in enumerate(DRAWERS):
        parts, inner = drawer_box(d)
        dm = textured_mesh(parts, oak)
        tf = trimesh.transformations.translation_matrix([(d["x0"] + d["x1"]) / 2, d["y0"], FRONT_Z])
        scene.add_geometry(dm, node_name=d["name"], geom_name=d["name"], transform=tf)
        cm = coloured_mesh(contents(i, inner))
        scene.add_geometry(cm, node_name=d["name"] + "Contents", geom_name=d["name"] + "Contents",
                           parent_node_name=d["name"])
        tris += len(dm.faces) + len(cm.faces)
        print("%s: front x %.3f..%.3f y %.4f..%.4f, node (%.3f, %.4f, %.2f), %d + %d tris" % (
            d["name"], d["x0"], d["x1"], d["y0"], d["y1"], (d["x0"] + d["x1"]) / 2, d["y0"], FRONT_Z,
            len(dm.faces), len(cm.faces)))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    scene.export(OUT, include_normals=True)
    dedupe_images(OUT)
    _set_samplers(OUT)
    print("wrote %s: %d triangles, bounds %s" % (os.path.relpath(OUT, ROOT), tris,
                                                  np.round(scene.bounds, 3).tolist()))


if __name__ == "__main__":
    main()
