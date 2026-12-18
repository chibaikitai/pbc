"""Generate assets/models/backpack.glb, the emergency bag backpack.

Run from the project folder:
    pip install numpy trimesh scikit-image fast-simplification pillow
    python3 docs/models/make_backpack.py

The bag is modelled with signed distance functions (soft, padded fabric
shapes), turned into a mesh with marching cubes and decimated for WebGL.
Zippers are rows of small metal teeth on a fabric tape, with metal sliders
and pull tabs. Units are metres; the bag stands on y = 0 and its front
faces +Z. About 0.31 m wide, 0.49 m tall and 0.21 m deep.
"""

import io
import os
import sys

import fast_simplification
import numpy as np
import trimesh
from PIL import Image
from skimage import measure

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/models/backpack.glb"
RNG = np.random.default_rng(7)
USE_NORMAL_MAP = os.environ.get("BACKPACK_NORMAL_MAP", "0") == "1"

def srgb(r, g, b):
    """glTF colour factors are linear: convert from the sRGB picked off the photo."""
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (r, g, b)]
    return lin + [1.0]


# Colours from the reference photo (sRGB 0..1).
MINT = srgb(0.66, 0.85, 0.77)
MINT_DARK = srgb(0.55, 0.74, 0.66)
OLIVE = srgb(0.45, 0.53, 0.30)
METAL = srgb(0.80, 0.80, 0.78)

# ---------------------------------------------------------------- shapes --

ARCH_R = 0.15        # half width; the top is a half circle of this radius
ARCH_CY = 0.33       # centre of the top half circle
BODY_BOTTOM = 0.0


def sd_arch2(x, y, half_w, bottom, cy, corner):
    """2D distance to a 'tombstone' (rectangle with a half-circle top)."""
    # rounded rectangle part (below cy)
    hx = half_w - corner
    hy = (cy - bottom) / 2.0 - corner
    ry = y - (bottom + (cy - bottom) / 2.0)
    qx = np.abs(x) - hx
    qy = np.abs(ry) - hy
    rect = (np.minimum(np.maximum(qx, qy), 0.0)
            + np.hypot(np.maximum(qx, 0.0), np.maximum(qy, 0.0)) - corner)
    circ = np.hypot(x, y - cy) - half_w
    return np.minimum(rect, circ)


def extrude(d2, z, z0, half_t, round_r):
    """Extrude a 2D distance along z with rounded edges."""
    wx = d2 + round_r
    wz = np.abs(z - z0) - half_t + round_r
    return (np.minimum(np.maximum(wx, wz), 0.0)
            + np.hypot(np.maximum(wx, 0.0), np.maximum(wz, 0.0)) - round_r)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1 - h) + a * h - k * h * (1 - h)


def body_sdf(x, y, z):
    d2 = sd_arch2(x, y, ARCH_R, BODY_BOTTOM, ARCH_CY, 0.05)
    # Padded: thicker in the middle, like a filled fabric bag. A smooth
    # function of x and y (an inner distance would leave creases).
    u = np.clip(x / ARCH_R, -1, 1)
    v = np.clip(y / (ARCH_CY + ARCH_R), 0, 1)
    puff = (1 - u * u) * np.sin(np.pi * v) ** 0.7
    half_t = 0.052 + 0.022 * puff
    return extrude(d2, z, 0.0, half_t, 0.04)


def pocket_sdf(x, y, z):
    hx, y0, y1, c = 0.125, 0.025, 0.215, 0.035
    cx = np.abs(x) - (hx - c)
    cyv = np.abs(y - (y0 + y1) / 2) - ((y1 - y0) / 2 - c)
    d2 = (np.minimum(np.maximum(cx, cyv), 0.0)
          + np.hypot(np.maximum(cx, 0.0), np.maximum(cyv, 0.0)) - c)
    u = np.clip(x / hx, -1, 1)
    v = np.clip((y - y0) / (y1 - y0), 0, 1)
    puff = (1 - u * u) * np.sin(np.pi * v) ** 0.7
    half_t = 0.018 + 0.012 * puff
    return extrude(d2, z, 0.072, half_t, 0.016)


def side_pocket_sdf(x, y, z, side):
    # Lies in the ZY plane on the side of the bag.
    z0, z1, y0, y1, c = -0.05, 0.06, 0.02, 0.17, 0.025
    cz = np.abs(z - (z0 + z1) / 2) - ((z1 - z0) / 2 - c)
    cyv = np.abs(y - (y0 + y1) / 2) - ((y1 - y0) / 2 - c)
    d2 = (np.minimum(np.maximum(cz, cyv), 0.0)
          + np.hypot(np.maximum(cz, 0.0), np.maximum(cyv, 0.0)) - c)
    u = np.clip((z - (z0 + z1) / 2) / ((z1 - z0) / 2), -1, 1)
    v = np.clip((y - y0) / (y1 - y0), 0, 1)
    puff = (1 - u * u) * np.sin(np.pi * v) ** 0.7
    half_t = 0.012 + 0.008 * puff
    return extrude(d2, x, side * 0.148, half_t, 0.01)


def bag_sdf(x, y, z):
    d = body_sdf(x, y, z)
    d = smin(d, pocket_sdf(x, y, z), 0.012)
    d = smin(d, side_pocket_sdf(x, y, z, 1), 0.01)
    d = smin(d, side_pocket_sdf(x, y, z, -1), 0.01)
    return np.maximum(d, -y)  # flat base


def sdf_point(p):
    return float(bag_sdf(np.array(p[0]), np.array(p[1]), np.array(p[2])))


def sdf_normal(p, e=1e-4):
    g = np.array([
        sdf_point(p + [e, 0, 0]) - sdf_point(p - [e, 0, 0]),
        sdf_point(p + [0, e, 0]) - sdf_point(p - [0, e, 0]),
        sdf_point(p + [0, 0, e]) - sdf_point(p - [0, 0, e]),
    ])
    return g / (np.linalg.norm(g) + 1e-12)


def project_front(x, y):
    """Point on the bag surface seen from the front (+Z) at (x, y)."""
    lo, hi = -0.15, 0.2
    for _ in range(40):
        mid = (lo + hi) / 2
        if sdf_point(np.array([x, y, mid])) < 0:
            lo = mid
        else:
            hi = mid
    return np.array([x, y, lo])


def project_dir(p, n, steps=40):
    """Move p along n onto the surface (bisection on the SDF)."""
    lo, hi = -0.08, 0.08
    for _ in range(steps):
        mid = (lo + hi) / 2
        if sdf_point(p + n * mid) < 0:
            lo = mid
        else:
            hi = mid
    return p + n * lo


# --------------------------------------------------------------- texture --

def weave_textures(size=256):
    """Tileable nylon weave: albedo (grey, multiplied by the colour) + normal."""
    u = np.arange(size) / size
    U, V = np.meshgrid(u, u)
    threads = 64
    warp = np.sin(2 * np.pi * threads * U)
    weft = np.sin(2 * np.pi * threads * V)
    checker = np.sign(np.sin(np.pi * threads * U) * np.sin(np.pi * threads * V))
    height = 0.5 * (np.abs(warp) * (checker > 0) + np.abs(weft) * (checker <= 0))
    noise = RNG.normal(0, 1, (size, size))
    noise = np.real(np.fft.ifft2(np.fft.fft2(noise) * np.exp(-((np.fft.fftfreq(size)[:, None] ** 2
                                                                + np.fft.fftfreq(size)[None, :] ** 2) * 400))))
    noise /= np.abs(noise).max() + 1e-9
    height = height + 0.15 * noise
    gy, gx = np.gradient(height)
    strength = 1.2
    nx, ny, nz = -gx * strength, -gy * strength, np.ones_like(height)
    ln = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
    normal = np.stack([nx / ln, -ny / ln, nz / ln], -1) * 0.5 + 0.5
    albedo = 0.93 + 0.05 * (height - height.mean()) + 0.03 * noise
    albedo = np.clip(albedo, 0, 1)
    alb_img = Image.fromarray((np.stack([albedo] * 3, -1) * 255).astype(np.uint8))
    nrm_img = Image.fromarray((normal * 255).astype(np.uint8))
    return alb_img, nrm_img


ALBEDO_TEX, NORMAL_TEX = weave_textures()


def fabric_material(name, colour):
    return trimesh.visual.material.PBRMaterial(
        name=name, baseColorFactor=colour, baseColorTexture=ALBEDO_TEX,
        normalTexture=NORMAL_TEX if USE_NORMAL_MAP else None, metallicFactor=0.0, roughnessFactor=0.95)


def metal_material():
    return trimesh.visual.material.PBRMaterial(
        name="ZipperMetal", baseColorFactor=METAL, metallicFactor=1.0, roughnessFactor=0.28)


# ------------------------------------------------------------ mesh tools --

def sdf_normals(v, e=2e-4):
    g = np.stack([
        bag_sdf(v[:, 0] + e, v[:, 1], v[:, 2]) - bag_sdf(v[:, 0] - e, v[:, 1], v[:, 2]),
        bag_sdf(v[:, 0], v[:, 1] + e, v[:, 2]) - bag_sdf(v[:, 0], v[:, 1] - e, v[:, 2]),
        bag_sdf(v[:, 0], v[:, 1], v[:, 2] + e) - bag_sdf(v[:, 0], v[:, 1], v[:, 2] - e),
    ], 1)
    return g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-12)


def box_uv_mesh(mesh, tile=0.04, vn=None):
    """Split vertices per face and give box-projected UVs, keeping smooth normals."""
    if vn is None:
        vn = mesh.vertex_normals
    f = mesh.faces
    pos = mesh.vertices[f].reshape(-1, 3)
    nrm = vn[f].reshape(-1, 3)
    fn = mesh.face_normals
    axis = np.argmax(np.abs(fn), axis=1)
    uv = np.zeros((len(f), 3, 2))
    for a, (i, j) in enumerate([(2, 1), (0, 2), (0, 1)]):
        m = axis == a
        uv[m, :, 0] = mesh.vertices[f[m]][:, :, i] / tile
        uv[m, :, 1] = mesh.vertices[f[m]][:, :, j] / tile
    faces = np.arange(len(pos)).reshape(-1, 3)
    out = trimesh.Trimesh(pos, faces, vertex_normals=nrm, process=False)
    return out, uv.reshape(-1, 2)


def textured(mesh, material, tile=0.04, uv=None, vn=None):
    if uv is None:
        mesh, uv = box_uv_mesh(mesh, tile, vn)
    mesh.visual = trimesh.visual.TextureVisuals(uv=uv, material=material)
    return mesh


def frames_along(points, up_hint):
    """Tangent, normal and binormal for each point of a polyline."""
    t = np.gradient(points, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    n = np.array(up_hint, dtype=float)
    if n.ndim == 1:
        n = np.tile(n, (len(points), 1))
    n = n - (n * t).sum(1, keepdims=True) * t
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    b = np.cross(t, n)
    return t, n, b


def sweep(points, normals, profile):
    """Sweep a closed 2D profile (in the normal/binormal plane) along points."""
    t, n, b = frames_along(points, normals)
    k = len(profile)
    verts = []
    for i in range(len(points)):
        for (pn, pb) in profile:
            verts.append(points[i] + n[i] * pn + b[i] * pb)
    verts = np.array(verts)
    faces = []
    for i in range(len(points) - 1):
        for j in range(k):
            a = i * k + j
            c = i * k + (j + 1) % k
            faces += [[a, c, a + k], [c, c + k, a + k]]
    # caps
    for end, flip in ((0, True), (len(points) - 1, False)):
        centre = len(verts)
        verts = np.vstack([verts, points[end]])
        for j in range(k):
            a, c = end * k + j, end * k + (j + 1) % k
            faces.append([centre, a, c] if flip else [centre, c, a])
    m = trimesh.Trimesh(verts, np.array(faces), process=True)
    m.fix_normals()
    return m


def ribbon(points, normals, width, lift):
    """A flat strip lying on the surface (zipper tape)."""
    t, n, b = frames_along(points, normals)
    left = points + n * lift + b * width / 2
    right = points + n * lift - b * width / 2
    verts = np.vstack([left, right])
    L = len(points)
    faces = []
    for i in range(L - 1):
        faces += [[i, L + i, i + 1], [i + 1, L + i, L + i + 1]]
    m = trimesh.Trimesh(verts, np.array(faces), process=False)
    if (m.face_normals * n[:-1].mean(0)).sum(1).mean() < 0:
        m.invert()
    return m


def rounded_box(size, radius, subdiv=2):
    s = trimesh.creation.icosphere(subdivisions=subdiv, radius=1.0)
    v = s.vertices
    v = np.sign(v) * np.abs(v) ** 0.35  # push towards a cube
    v = v / np.abs(v).max(axis=1, keepdims=True)
    half = np.array(size) / 2
    v = v * (half - radius) + s.vertices * radius
    return trimesh.Trimesh(v, s.faces, process=True)


def place(mesh, origin, t, n, b):
    """Place a mesh whose local X/Y/Z map to t/b/n at origin."""
    R = np.eye(4)
    R[:3, 0], R[:3, 1], R[:3, 2], R[:3, 3] = t, b, n, origin
    m = mesh.copy()
    m.apply_transform(R)
    return m


def resample(points, spacing):
    seg = np.linalg.norm(np.diff(points, axis=0), axis=1)
    s = np.concatenate([[0], np.cumsum(seg)])
    ts = np.arange(0, s[-1], spacing)
    return np.stack([np.interp(ts, s, points[:, i]) for i in range(3)], 1)


# --------------------------------------------------------------- zippers --

def zipper(path_pts, slider_at, pull_dir):
    """Tape + metal teeth + slider + pull tab along a surface path."""
    pts = resample(path_pts, 0.002)
    nrm = np.array([sdf_normal(p) for p in pts])
    pts = np.array([project_dir(p, n) for p, n in zip(pts, nrm)])
    nrm = np.array([sdf_normal(p) for p in pts])
    tape = ribbon(pts, nrm, 0.016, 0.0012)

    teeth = []
    tooth = trimesh.creation.box([0.0028, 0.0045, 0.0022])
    tt, tn, tb = frames_along(pts, nrm)
    step = 2  # one tooth every 4 mm, alternating sides
    for idx, i in enumerate(range(0, len(pts), step)):
        off = 0.0013 if idx % 2 == 0 else -0.0013
        teeth.append(place(tooth, pts[i] + tn[i] * 0.0022 + tb[i] * off, tt[i], tn[i], tb[i]))
    teeth = trimesh.util.concatenate(teeth)

    i = int(slider_at * (len(pts) - 1))
    slider = place(rounded_box([0.016, 0.011, 0.006], 0.002, 2),
                   pts[i] + tn[i] * 0.0045, tt[i], tn[i], tb[i])
    # pull tab hangs from the slider
    d = np.array(pull_dir, dtype=float)
    d -= (d * tn[i]).sum() * tn[i]
    d /= np.linalg.norm(d)
    side = np.cross(tn[i], d)
    tab = place(rounded_box([0.007, 0.026, 0.0022], 0.001, 2),
                pts[i] + tn[i] * 0.007 + d * 0.016, side, tn[i], d)
    ring = trimesh.creation.torus(major_radius=0.0035, minor_radius=0.0011,
                                  major_sections=16, minor_sections=6)
    ring = place(ring, pts[i] + tn[i] * 0.007 + d * 0.004, side, d, np.cross(side, d))
    metal = trimesh.util.concatenate([teeth, slider, tab, ring])
    return tape, metal


def main_zipper_path():
    """Along the edge of the front panel: up the left side, over the top, down the right."""
    inset = 0.028
    r = ARCH_R - inset
    pts = []
    for y in np.linspace(0.05, ARCH_CY, 30):
        pts.append(project_front(-r, y))
    for a in np.linspace(np.pi, 0, 80):
        pts.append(project_front(r * np.cos(a), ARCH_CY + r * np.sin(a)))
    for y in np.linspace(ARCH_CY, 0.05, 30):
        pts.append(project_front(r, y))
    return np.array(pts)


def pocket_zipper_path():
    pts = [project_front(x, 0.195) for x in np.linspace(-0.105, 0.105, 50)]
    return np.array(pts)


# ------------------------------------------------------------ fabric bits --

def strap_profile(w, h, k=10):
    prof = []
    for a in np.linspace(0, 2 * np.pi, k, endpoint=False):
        c, s = np.cos(a), np.sin(a)
        prof.append((np.sign(c) * abs(c) ** 0.5 * h / 2, np.sign(s) * abs(s) ** 0.5 * w / 2))
    return prof


def shoulder_strap(xs):
    ys = np.linspace(0.44, 0.04, 40)
    pts = []
    for y in ys:
        u = (0.44 - y) / 0.40
        x = xs * (0.055 + 0.04 * u)
        z = -0.072 - 0.045 * np.sin(np.pi * min(u * 1.1, 1.0)) ** 0.8
        pts.append([x, y, z])
    pts = np.array(pts)
    return sweep(pts, [[0, 0, -1]] * len(pts), strap_profile(0.055, 0.016))


def top_handle():
    pts = []
    for a in np.linspace(np.pi * 1.05, -np.pi * 0.05, 30):
        pts.append([0.045 * np.cos(a), 0.462 + 0.04 * np.sin(a), -0.012])
    pts = np.array(pts)
    return sweep(pts, [[0, 0, 1]] * len(pts), strap_profile(0.022, 0.006, 8))


def webbing(xs):
    pts = np.array([[xs * 0.13, 0.09, -0.07], [xs * 0.15, 0.05, -0.065], [xs * 0.15, 0.012, -0.05]])
    pts = resample(pts, 0.005)
    return sweep(pts, [[xs, 0, 0]] * len(pts), strap_profile(0.024, 0.004, 8))


def patch():
    p = project_front(0.0, 0.405)
    n = sdf_normal(p)
    t = np.array([1.0, 0, 0])
    t -= (t * n).sum() * n
    t /= np.linalg.norm(t)
    b = np.cross(n, t)
    return place(rounded_box([0.075, 0.048, 0.006], 0.002, 2), p + n * 0.0015, t, n, b)


def dedupe_images(path):
    """trimesh stores one copy of each texture per material: keep one copy."""
    import pygltflib
    g = pygltflib.GLTF2().load(path)
    blob = g.binary_blob()

    def view_bytes(i):
        v = g.bufferViews[i]
        return blob[(v.byteOffset or 0):(v.byteOffset or 0) + v.byteLength]

    keep, remap = [], {}
    for i, img in enumerate(g.images):
        data = view_bytes(img.bufferView)
        for j, k in enumerate(keep):
            if view_bytes(g.images[k].bufferView) == data:
                remap[i] = j
                break
        else:
            remap[i] = len(keep)
            keep.append(i)
    for t in g.textures:
        t.source = remap[t.source]
    g.images = [g.images[k] for k in keep]
    tex_keep, tex_remap = [], {}
    for i, t in enumerate(g.textures):
        key = (t.source, t.sampler)
        if key not in [(g.textures[k].source, g.textures[k].sampler) for k in tex_keep]:
            tex_keep.append(i)
        tex_remap[i] = [(g.textures[k].source, g.textures[k].sampler) for k in tex_keep].index(key)
    for m in g.materials:
        for info in (m.pbrMetallicRoughness.baseColorTexture if m.pbrMetallicRoughness else None,
                     m.normalTexture):
            if info is not None:
                info.index = tex_remap[info.index]
    g.textures = [g.textures[k] for k in tex_keep]

    # Rebuild the binary buffer with only the views still in use.
    used = sorted({a.bufferView for a in g.accessors if a.bufferView is not None}
                  | {img.bufferView for img in g.images})
    new_blob, view_map, views = bytearray(), {}, []
    for old in used:
        while len(new_blob) % 4:
            new_blob += b"\0"
        v = g.bufferViews[old]
        data = view_bytes(old)
        view_map[old] = len(views)
        v.byteOffset = len(new_blob)
        v.buffer = 0
        views.append(v)
        new_blob += data
    g.bufferViews = views
    for a in g.accessors:
        if a.bufferView is not None:
            a.bufferView = view_map[a.bufferView]
    for img in g.images:
        img.bufferView = view_map[img.bufferView]
    g.buffers[0].byteLength = len(new_blob)
    g.set_binary_blob(bytes(new_blob))
    g.save_binary(path)


# ------------------------------------------------------------------ main --

def build_body():
    step = 0.003
    xs = np.arange(-0.19, 0.19 + step, step)
    ys = np.arange(-0.01, 0.50 + step, step)
    zs = np.arange(-0.13, 0.13 + step, step)
    X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
    vol = bag_sdf(X, Y, Z)
    verts, faces, _, _ = measure.marching_cubes(vol, 0.0, spacing=(step, step, step))
    verts += [xs[0], ys[0], zs[0]]
    v2, f2 = fast_simplification.simplify(verts.astype(np.float32), faces.astype(np.int32),
                                          target_reduction=0.93)
    m = trimesh.Trimesh(v2, f2, process=True)
    # Wind every face outwards, using the SDF gradient as the reference.
    fc = m.triangles_center
    flip = (m.face_normals * sdf_normals(fc)).sum(1) < 0
    faces = m.faces.copy()
    faces[flip] = faces[flip][:, ::-1]
    return trimesh.Trimesh(m.vertices, faces, process=False)


def main():
    mint = fabric_material("BagFabric", MINT)
    mint_dark = fabric_material("BagTrim", MINT_DARK)
    olive = fabric_material("Webbing", OLIVE)
    metal = metal_material()

    body = build_body()
    parts = {"Body": textured(body, mint, 0.03, vn=sdf_normals(body.vertices))}

    tape1, metal1 = zipper(main_zipper_path(), 0.86, [0, -1, 0])
    tape2, metal2 = zipper(pocket_zipper_path(), 0.88, [0, -1, 0])
    parts["ZipperTape"] = textured(trimesh.util.concatenate([tape1, tape2]), mint_dark, 0.03)
    zm = trimesh.util.concatenate([metal1, metal2])
    zm.visual = trimesh.visual.TextureVisuals(uv=np.zeros((len(zm.vertices), 2)), material=metal)
    parts["ZipperMetal"] = zm

    straps = trimesh.util.concatenate([shoulder_strap(1), shoulder_strap(-1)])
    parts["Straps"] = textured(straps, mint, 0.04)
    trim = trimesh.util.concatenate([top_handle(), webbing(1), webbing(-1)])
    parts["Handle"] = textured(trim, olive, 0.03)
    parts["Patch"] = textured(patch(), mint_dark, 0.03)

    scene = trimesh.Scene()
    total = 0
    for name, mesh in parts.items():
        scene.add_geometry(mesh, node_name=name, geom_name=name)
        total += len(mesh.faces)
    os.makedirs(os.path.dirname(OUT) or ".", exist_ok=True)
    scene.export(OUT)
    dedupe_images(OUT)
    print("wrote %s: %d triangles, bounds %s" % (OUT, total, np.round(scene.bounds, 3).tolist()))


if __name__ == "__main__":
    main()
