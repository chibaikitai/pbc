"""Generate the clothes rack models.

    pip install numpy trimesh scikit-image fast-simplification pillow pygltflib
    python3 docs/models/make_clothes_rack.py

Writes:
  assets/models/clothes_rack.glb   - black A-frame rack, hangers, seven hanging
                                     clothes (not takeable) and items on the shelf
  assets/models/jacket_hanging.glb - the navy padded jacket on its hanger, which the
                                     player can take and put on (a separate model so the
                                     game can hide it)

Units are metres. The rack stands on y = 0, its bar runs along X and its front faces
+Z. The jacket's origin is the centre of the rack bar, so the scene places it at the
bar height (RACK_BAR_Y) and its slot position along X (JACKET_X).
Clothes are signed distance shapes turned into meshes with marching cubes.
"""

import os

import fast_simplification
import numpy as np
import trimesh
from PIL import Image
from skimage import measure

RNG = np.random.default_rng(11)

RACK_W = 0.94          # bar length
RACK_BAR_Y = 1.52      # bar height
RACK_FOOT_Z = 0.24     # legs reach the floor at z = +-0.24 (A-frame)
TUBE_R = 0.011
SHELF_Y = 0.13
SLOT_X = np.linspace(-0.35, 0.35, 8)
JACKET_SLOT = 5
JACKET_X = float(SLOT_X[JACKET_SLOT])


def srgb(r, g, b, a=1.0):
    """glTF colour factors are linear: convert from sRGB."""
    return [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (r, g, b)] + [a]


# ---------------------------------------------------------------- textures --

def weave_texture(size=256, threads=64):
    u = np.arange(size) / size
    U, V = np.meshgrid(u, u)
    checker = np.sign(np.sin(np.pi * threads * U) * np.sin(np.pi * threads * V))
    height = 0.5 * (np.abs(np.sin(2 * np.pi * threads * U)) * (checker > 0)
                    + np.abs(np.sin(2 * np.pi * threads * V)) * (checker <= 0))
    noise = RNG.normal(0, 1, (size, size))
    f = np.fft.fftfreq(size)
    noise = np.real(np.fft.ifft2(np.fft.fft2(noise) * np.exp(-(f[:, None] ** 2 + f[None, :] ** 2) * 400)))
    noise /= np.abs(noise).max() + 1e-9
    albedo = np.clip(0.93 + 0.05 * (height - height.mean()) + 0.03 * noise, 0, 1)
    return Image.fromarray((np.stack([albedo] * 3, -1) * 255).astype(np.uint8))


def knit_texture(size=256, rows=40):
    """Rows of V-shaped stitches for the knitted clothes."""
    u = np.arange(size) / size
    U, V = np.meshgrid(u, u)
    cols = rows
    cu = (U * cols) % 1.0
    cv = (V * rows + np.abs(cu - 0.5) * 0.8) % 1.0
    st = np.sin(np.pi * cv) ** 0.6
    albedo = np.clip(0.80 + 0.18 * st, 0, 1)
    return Image.fromarray((np.stack([albedo] * 3, -1) * 255).astype(np.uint8))


WEAVE = weave_texture()
KNIT = knit_texture()


def fabric(name, colour, tex=WEAVE, rough=0.95):
    return trimesh.visual.material.PBRMaterial(
        name=name, baseColorFactor=colour, baseColorTexture=tex,
        metallicFactor=0.0, roughnessFactor=rough)


def plain(name, colour, metal=0.0, rough=0.5):
    return trimesh.visual.material.PBRMaterial(
        name=name, baseColorFactor=colour, metallicFactor=metal, roughnessFactor=rough)


# ------------------------------------------------------------- mesh tools --

def box_uv(mesh, tile, vn=None):
    vn = mesh.vertex_normals if vn is None else vn
    f = mesh.faces
    pos = mesh.vertices[f].reshape(-1, 3)
    nrm = vn[f].reshape(-1, 3)
    axis = np.argmax(np.abs(mesh.face_normals), axis=1)
    uv = np.zeros((len(f), 3, 2))
    for a, (i, j) in enumerate([(2, 1), (0, 2), (0, 1)]):
        m = axis == a
        uv[m, :, 0] = mesh.vertices[f[m]][:, :, i] / tile
        uv[m, :, 1] = mesh.vertices[f[m]][:, :, j] / tile
    out = trimesh.Trimesh(pos, np.arange(len(pos)).reshape(-1, 3), vertex_normals=nrm, process=False)
    out.visual = trimesh.visual.TextureVisuals(uv=uv.reshape(-1, 2))
    return out


def with_material(mesh, material, tile=0.05, vn=None):
    if isinstance(material.baseColorTexture, Image.Image):
        mesh = box_uv(mesh, tile, vn)
        mesh.visual = trimesh.visual.TextureVisuals(uv=mesh.visual.uv, material=material)
    else:
        mesh = mesh.copy()
        if vn is not None:
            mesh.vertex_normals = vn
        mesh.visual = trimesh.visual.TextureVisuals(uv=np.zeros((len(mesh.vertices), 2)), material=material)
    return mesh


def frames_along(points, up):
    t = np.gradient(points, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    n = np.tile(np.asarray(up, float), (len(points), 1))
    n -= (n * t).sum(1, keepdims=True) * t
    bad = np.linalg.norm(n, axis=1) < 1e-6
    n[bad] = np.cross(t[bad], [1, 0, 0])
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return t, n, np.cross(t, n)


def tube(points, radius, sides=10, up=(0, 1, 0), caps=True):
    points = np.asarray(points, float)
    _, n, b = frames_along(points, up)
    ang = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    verts = [points[i] + radius * (np.cos(a) * n[i] + np.sin(a) * b[i]) for i in range(len(points)) for a in ang]
    verts = np.array(verts)
    faces = []
    for i in range(len(points) - 1):
        for j in range(sides):
            a, c = i * sides + j, i * sides + (j + 1) % sides
            faces += [[a, a + sides, c], [c, a + sides, c + sides]]
    if caps:
        for end, flip in ((0, True), (len(points) - 1, False)):
            ci = len(verts)
            verts = np.vstack([verts, points[end]])
            for j in range(sides):
                a, c = end * sides + j, end * sides + (j + 1) % sides
                faces.append([ci, c, a] if flip else [ci, a, c])
    m = trimesh.Trimesh(verts, np.array(faces), process=True)
    m.fix_normals()
    return m


def resample(points, spacing):
    points = np.asarray(points, float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
    ts = np.linspace(0, s[-1], max(2, int(s[-1] / spacing) + 1))
    return np.stack([np.interp(ts, s, points[:, i]) for i in range(3)], 1)


def rounded_box(size, radius, subdiv=2):
    s = trimesh.creation.icosphere(subdivisions=subdiv, radius=1.0)
    v = np.sign(s.vertices) * np.abs(s.vertices) ** 0.3
    v = v / np.abs(v).max(axis=1, keepdims=True)
    half = np.array(size) / 2
    return trimesh.Trimesh(v * (half - radius) + s.vertices * radius, s.faces, process=True)


# ------------------------------------------------------------- garments --

def round_rect(a, b, ca, cb, ha, hb, r):
    qa = np.abs(a - ca) - (ha - r)
    qb = np.abs(b - cb) - (hb - r)
    return (np.minimum(np.maximum(qa, qb), 0.0)
            + np.hypot(np.maximum(qa, 0.0), np.maximum(qb, 0.0)) - r)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1 - h) + a * h - k * h * (1 - h)


def garment_sdf(u, y, v, g):
    """u: across the garment (world Z), y: up, v: thickness (world X)."""
    L, hw = g["length"], g["half_w"]
    top = -0.06
    ph = g.get("phase", 0.0)
    # Wavy hem: the cloth hangs in soft folds.
    hem = 0.012 * np.sin(u * 2 * np.pi / 0.11 + ph)
    body = round_rect(u, y - hem * np.clip((top - y) / L, 0, 1), 0.0, top - L / 2, hw, L / 2, 0.035)
    sl = g["sleeve"]
    sleeves = round_rect(np.abs(u), y, hw + 0.025, top - 0.02 - sl / 2, 0.045, sl / 2, 0.03)
    d2 = smin(body, sleeves, 0.03)
    # Sloping shoulders over the hanger.
    au = np.sqrt(u * u + 0.03 ** 2)  # rounded neck instead of a sharp peak
    roof = y - (-0.025 - 0.26 * au)
    d2 = -smin(-d2, -roof, 0.025)  # smooth intersection with the shoulder slope
    uu = np.clip(u / (hw + 0.07), -1, 1)
    yy = np.clip((top - y) / L, 0, 1)
    puff = (1 - uu * uu) * np.sin(np.pi * np.clip(yy * 0.9 + 0.1, 0, 1)) ** 0.5
    half_t = g["t0"] + g["t1"] * puff
    # Vertical drape folds, deeper towards the hem.
    if not g.get("quilt"):
        half_t = half_t + 0.007 * np.sin(u * 2 * np.pi / 0.11 + ph) * yy
    if g.get("quilt"):
        half_t = half_t * (0.72 + 0.28 * np.abs(np.cos(np.pi * (y - top) / 0.075)) ** 0.6)
    r = min(0.012, g["t0"] * 0.8)
    wx = d2 + r
    wz = np.abs(v) - half_t + r
    return (np.minimum(np.maximum(wx, wz), 0.0)
            + np.hypot(np.maximum(wx, 0.0), np.maximum(wz, 0.0)) - r)


def garment_mesh(g, step=0.005, keep=0.028):
    us = np.arange(-0.34, 0.34 + step, step)
    ys = np.arange(-g["length"] - 0.12, 0.0 + step, step)
    vs = np.arange(-0.1, 0.1 + step, step)
    U, Y, V = np.meshgrid(us, ys, vs, indexing="ij")
    vol = garment_sdf(U, Y, V, g)
    verts, faces, _, _ = measure.marching_cubes(vol, 0.0, spacing=(step, step, step))
    verts += [us[0], ys[0], vs[0]]
    v2, f2 = fast_simplification.simplify(verts.astype(np.float32), faces.astype(np.int32),
                                          target_reduction=1 - keep)
    m = trimesh.Trimesh(v2, f2, process=True)
    # Normals from the SDF; wind faces outwards.
    def grad(p, e=2e-4):
        gg = np.stack([
            garment_sdf(p[:, 0] + e, p[:, 1], p[:, 2], g) - garment_sdf(p[:, 0] - e, p[:, 1], p[:, 2], g),
            garment_sdf(p[:, 0], p[:, 1] + e, p[:, 2], g) - garment_sdf(p[:, 0], p[:, 1] - e, p[:, 2], g),
            garment_sdf(p[:, 0], p[:, 1], p[:, 2] + e, g) - garment_sdf(p[:, 0], p[:, 1], p[:, 2] - e, g),
        ], 1)
        return gg / (np.linalg.norm(gg, axis=1, keepdims=True) + 1e-12)
    flip = (m.face_normals * grad(m.triangles_center)).sum(1) < 0
    faces = m.faces.copy()
    faces[flip] = faces[flip][:, ::-1]
    m = trimesh.Trimesh(m.vertices, faces, process=False)
    vn = grad(m.vertices)
    # local (u, y, v) -> world (x = v, y, z = u)
    m.vertices = m.vertices[:, [2, 1, 0]]
    m.faces = m.faces[:, ::-1]  # swapping two axes mirrors: keep faces outward
    vn = vn[:, [2, 1, 0]]
    return m, vn


def hanger():
    """White plastic hanger, origin at the bar centre, in the YZ plane."""
    br = TUBE_R + 0.006
    hook = [[0, -0.05, 0], [0, -0.028, -0.004]]
    for a in np.linspace(np.pi * 1.15, -np.pi * 0.25, 20):
        hook.append([0, br * np.sin(a), br * np.cos(a)])
    hook = tube(resample(hook, 0.008), 0.0028, 6, up=(1, 0, 0))
    arms = tube([[0, -0.1, 0.19], [0, -0.05, 0.0], [0, -0.1, -0.19]], 0.006, 6, up=(1, 0, 0))
    return trimesh.util.concatenate([hook, arms])


def place(mesh, x, yaw_deg):
    m = mesh.copy()
    T = trimesh.transformations.rotation_matrix(np.radians(yaw_deg), [0, 1, 0])
    T[:3, 3] = [x, RACK_BAR_Y, 0]
    m.apply_transform(T)
    return m


def rotate_normals(vn, yaw_deg):
    R = trimesh.transformations.rotation_matrix(np.radians(yaw_deg), [0, 1, 0])[:3, :3]
    return vn @ R.T


GARMENTS = [
    dict(name="KnitCardigan", colour=srgb(0.72, 0.68, 0.62), tex=KNIT, length=0.62, half_w=0.21, sleeve=0.5, t0=0.018, t1=0.02),
    dict(name="WhiteShirt", colour=srgb(0.93, 0.92, 0.90), length=0.7, half_w=0.2, sleeve=0.55, t0=0.012, t1=0.012),
    dict(name="BlueShirt", colour=srgb(0.62, 0.71, 0.82), length=0.56, half_w=0.2, sleeve=0.5, t0=0.012, t1=0.012),
    dict(name="CreamKnit", colour=srgb(0.90, 0.86, 0.78), tex=KNIT, length=0.6, half_w=0.2, sleeve=0.5, t0=0.016, t1=0.016),
    dict(name="GreyShirt", colour=srgb(0.60, 0.60, 0.63), length=0.74, half_w=0.2, sleeve=0.55, t0=0.012, t1=0.012),
    None,  # the jacket slot
    dict(name="LongWhiteShirt", colour=srgb(0.90, 0.89, 0.86), length=0.95, half_w=0.2, sleeve=0.58, t0=0.012, t1=0.014),
    dict(name="CharcoalCoat", colour=srgb(0.27, 0.28, 0.30), length=0.92, half_w=0.22, sleeve=0.6, t0=0.02, t1=0.02),
]
JACKET = dict(name="NavyPaddedJacket", colour=srgb(0.17, 0.24, 0.42), length=0.6, half_w=0.22,
              sleeve=0.52, t0=0.034, t1=0.03, quilt=True)
YAWS = [8, -6, 10, -9, 5, -4, 7, -5]


# ------------------------------------------------------------------ rack --

def rack_frame():
    parts = []
    hx = RACK_W / 2
    parts.append(tube([[-hx, RACK_BAR_Y, 0], [hx, RACK_BAR_Y, 0]], TUBE_R, 12, up=(0, 1, 0)))
    for sx in (-1, 1):
        x_top, x_foot = sx * (hx - 0.03), sx * (hx - 0.06)
        for sz in (-1, 1):
            parts.append(tube([[x_top, RACK_BAR_Y + 0.01, 0], [x_foot, 0.008, sz * RACK_FOOT_Z]], TUBE_R, 10, up=(1, 0, 0)))
            foot = trimesh.creation.cylinder(radius=0.016, height=0.012, sections=12)
            foot.apply_translation([x_foot, 0.006, sz * RACK_FOOT_Z])
            parts.append(foot)
        cap = trimesh.creation.icosphere(subdivisions=1, radius=0.016)
        cap.apply_translation([sx * hx, RACK_BAR_Y, 0])
        parts.append(cap)
    # shelf: frame and slats between the legs
    zf = RACK_FOOT_Z * (1 - SHELF_Y / RACK_BAR_Y) - 0.015
    xs = hx - 0.06 - 0.01
    for sz in (-1, 1):
        parts.append(tube([[-xs, SHELF_Y, sz * zf], [xs, SHELF_Y, sz * zf]], 0.008, 8))
    for sx in (-1, 1):
        parts.append(tube([[sx * xs, SHELF_Y, -zf], [sx * xs, SHELF_Y, zf]], 0.008, 8, up=(1, 0, 0)))
    for z in np.linspace(-zf + 0.04, zf - 0.04, 6):
        slat = trimesh.creation.box([2 * xs, 0.006, 0.022])
        slat.apply_translation([0, SHELF_Y + 0.004, z])
        parts.append(slat)
    return trimesh.util.concatenate(parts)


def shelf_items():
    up = trimesh.transformations.rotation_matrix(np.pi / 2, [1, 0, 0])
    tin = trimesh.creation.cylinder(radius=0.09, height=0.17, sections=32)
    tin.apply_transform(up)
    tin.apply_translation([-0.22, SHELF_Y + 0.007 + 0.085, -0.02])
    lid = trimesh.creation.cylinder(radius=0.094, height=0.02, sections=32)
    lid.apply_transform(up)
    lid.apply_translation([-0.22, SHELF_Y + 0.007 + 0.17, -0.02])
    stacks = []
    y = SHELF_Y + 0.007
    for i, (h, col) in enumerate([(0.05, srgb(0.36, 0.37, 0.40)), (0.045, srgb(0.22, 0.22, 0.26)), (0.055, srgb(0.47, 0.48, 0.5))]):
        b = rounded_box([0.32, h, 0.24], 0.018, 2)
        b.apply_translation([0.15 + 0.01 * (i % 2), y + h / 2, 0.0])
        stacks.append((b, col))
        y += h
    return trimesh.util.concatenate([tin, lid]), stacks


# ----------------------------------------------------------------- export --

def dedupe_images(path):
    import pygltflib
    g = pygltflib.GLTF2().load(path)
    blob = g.binary_blob()

    def vb(i):
        v = g.bufferViews[i]
        return blob[(v.byteOffset or 0):(v.byteOffset or 0) + v.byteLength]

    keep, remap = [], {}
    for i, img in enumerate(g.images):
        d = vb(img.bufferView)
        hit = next((j for j, k in enumerate(keep) if vb(g.images[k].bufferView) == d), None)
        if hit is None:
            remap[i] = len(keep)
            keep.append(i)
        else:
            remap[i] = hit
    for t in g.textures:
        t.source = remap[t.source]
    g.images = [g.images[k] for k in keep]
    keys, tmap = [], {}
    for i, t in enumerate(g.textures):
        key = (t.source, t.sampler)
        if key not in keys:
            keys.append(key)
        tmap[i] = keys.index(key)
    newtex = []
    for key in keys:
        newtex.append(next(t for t in g.textures if (t.source, t.sampler) == key))
    for m in g.materials:
        info = m.pbrMetallicRoughness.baseColorTexture if m.pbrMetallicRoughness else None
        if info is not None:
            info.index = tmap[info.index]
    g.textures = newtex
    used = sorted({a.bufferView for a in g.accessors if a.bufferView is not None} | {i.bufferView for i in g.images})
    out, vmap, views = bytearray(), {}, []
    for old in used:
        while len(out) % 4:
            out += b"\0"
        v = g.bufferViews[old]
        d = vb(old)
        vmap[old] = len(views)
        v.byteOffset, v.buffer = len(out), 0
        views.append(v)
        out += d
    g.bufferViews = views
    for a in g.accessors:
        if a.bufferView is not None:
            a.bufferView = vmap[a.bufferView]
    for img in g.images:
        img.bufferView = vmap[img.bufferView]
    g.buffers[0].byteLength = len(out)
    g.set_binary_blob(bytes(out))
    g.save_binary(path)


def export(parts, path):
    scene = trimesh.Scene()
    tris = 0
    for name, mesh in parts:
        scene.add_geometry(mesh, node_name=name, geom_name=name)
        tris += len(mesh.faces)
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    scene.export(path)
    dedupe_images(path)
    print("wrote %s: %d triangles, bounds %s" % (path, tris, np.round(scene.bounds, 3).tolist()))


def main():
    black = plain("BlackMetal", srgb(0.06, 0.06, 0.065), metal=0.55, rough=0.42)
    white = plain("HangerPlastic", srgb(0.95, 0.95, 0.94), rough=0.35)
    tin_mat = plain("Tin", srgb(0.80, 0.80, 0.78), metal=0.6, rough=0.35)

    parts = [("Frame", with_material(rack_frame(), black))]
    hangers = []
    for i, g in enumerate(GARMENTS):
        if i != JACKET_SLOT:
            hangers.append(place(hanger(), SLOT_X[i], YAWS[i]))
    parts.append(("Hangers", with_material(trimesh.util.concatenate(hangers), white)))
    for i, g in enumerate(GARMENTS):
        if g is None:
            continue
        g["phase"] = 1.3 * i
        m, vn = garment_mesh(g)
        m = place(m, SLOT_X[i], YAWS[i])
        vn = rotate_normals(vn, YAWS[i])
        parts.append((g["name"], with_material(m, fabric(g["name"], g["colour"], g.get("tex", WEAVE)), 0.05, vn)))
    tin, stacks = shelf_items()
    parts.append(("Tin", with_material(tin, tin_mat)))
    for i, (b, col) in enumerate(stacks):
        parts.append(("FoldedClothes%d" % i, with_material(b, fabric("Folded%d" % i, col, KNIT), 0.04)))
    export(parts, "assets/models/clothes_rack.glb")

    # The jacket: origin at the bar centre (the scene moves it to the slot).
    m, vn = garment_mesh(JACKET, keep=0.045)
    yaw = YAWS[JACKET_SLOT]
    R = trimesh.transformations.rotation_matrix(np.radians(yaw), [0, 1, 0])
    m.apply_transform(R)
    vn = rotate_normals(vn, yaw)
    h = hanger()
    h.apply_transform(R)
    export([("Jacket", with_material(m, fabric("JacketFabric", JACKET["colour"]), 0.05, vn)),
            ("Hanger", with_material(h, white))], "assets/models/jacket_hanging.glb")
    print("jacket slot x = %.3f, bar y = %.2f" % (JACKET_X, RACK_BAR_Y))


if __name__ == "__main__":
    main()
