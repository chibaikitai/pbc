"""Shared helpers for the town models (docs/models/make_town_*.py).

    pip install numpy trimesh pillow pygltflib

Conventions for every town model:
  - Units are metres. The model stands on y = 0 (the street level).
  - The front (the side with the door or the shop window) faces +Z.
  - The model is centred on x = 0, z = 0 (its footprint centre), so the town scene can
    place and rotate it without knowing its size.
  - Low poly: plain boxes and a few prisms, a few hundred to a few thousand triangles.
    Windows, tiles and siding are textures that repeat (one texture tile = one window bay
    and one floor), not separate geometry.
  - Textures are small (128-512 px) PNGs drawn with PIL. Colours in glTF factors are
    linear, so pass sRGB colours through srgb().
  - Daytime look: windows are dark glass with a light sky reflection, no glow.
"""

import os

import numpy as np
import trimesh
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "models", "town")


def srgb(r, g, b, a=1.0):
    """glTF colour factors are linear: convert from sRGB (0..1)."""
    return [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (r, g, b)] + [a]


def plain(name, colour, metal=0.0, rough=0.7):
    """Untextured material. colour is an sRGB tuple (0..1)."""
    return trimesh.visual.material.PBRMaterial(
        name=name, baseColorFactor=srgb(*colour), metallicFactor=metal, roughnessFactor=rough)


def textured(name, image, metal=0.0, rough=0.8):
    """Material with a PIL image as its base colour (repeats over the UVs)."""
    return trimesh.visual.material.PBRMaterial(
        name=name, baseColorTexture=image.convert("RGB"), baseColorFactor=[1.0, 1.0, 1.0, 1.0],
        metallicFactor=metal, roughnessFactor=rough)


# Each face of a box: (normal axis, sign, the two axes used for (u, v)).
_FACES = [
    (2, +1, 0, 1), (2, -1, 0, 1),   # front / back: u along x, v along y
    (0, +1, 2, 1), (0, -1, 2, 1),   # right / left: u along z, v along y
    (1, +1, 0, 2), (1, -1, 0, 2),   # top / bottom: u along x, v along z
]


def box(size, center=(0, 0, 0), tile=(1.0, 1.0), uv_origin="corner"):
    """Box with its own UVs on every face, measured in metres / tile.

    tile = (width of one texture tile in metres, height of one tile in metres).
    With uv_origin="corner" the texture starts at the bottom-left corner of each face,
    so a facade texture of one window bay x one floor lines up with the floors.
    Returns a trimesh.Trimesh (no material yet: use with_material()).
    """
    size = np.asarray(size, float)
    center = np.asarray(center, float)
    h = size / 2
    verts, uvs, faces = [], [], []
    for axis, sign, ua, va in _FACES:
        corners = []
        for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            p = np.zeros(3)
            p[axis] = sign * h[axis]
            p[ua] = su * h[ua]
            p[va] = sv * h[va]
            corners.append(p)
        # Make u run left -> right when looking at the face from outside.
        flip = (axis == 2 and sign < 0) or (axis == 0 and sign > 0) or (axis == 1 and sign < 0)
        base = len(verts)
        for p in corners:
            u = p[ua] + h[ua]
            v = p[va] + h[va]
            if flip:
                u = 2 * h[ua] - u
            if uv_origin == "center":
                u -= h[ua]
                v -= h[va]
            verts.append(p + center)
            uvs.append((u / tile[0], v / tile[1]))
        n = np.zeros(3)
        n[axis] = sign
        a, b, c, d = base, base + 1, base + 2, base + 3
        tri = [(a, b, c), (a, c, d)]
        # Wind so the face points outward.
        e1 = verts[b] - verts[a]
        e2 = verts[c] - verts[a]
        if np.dot(np.cross(e1, e2), n) < 0:
            tri = [(a, c, b), (a, d, c)]
        faces.extend(tri)
    m = trimesh.Trimesh(np.array(verts), np.array(faces), process=False)
    m.metadata["uv"] = np.array(uvs)
    return m


def prism_roof(width, depth, rise, center=(0, 0, 0), overhang=0.4, tile=(1.0, 1.0)):
    """Gable roof: ridge along X, slopes down to the front (+Z) and back (-Z).

    width/depth are the wall footprint; the roof overhangs by `overhang` on every side.
    center is the middle of the roof base (the top of the walls).
    """
    cx, cy, cz = center
    w = width / 2 + overhang
    d = depth / 2 + overhang
    p = np.array([
        [-w, 0, d], [w, 0, d], [w, rise, 0], [-w, rise, 0],      # front slope
        [w, 0, -d], [-w, 0, -d], [-w, rise, 0], [w, rise, 0],    # back slope
        [-w, 0, -d], [-w, 0, d], [-w, rise, 0],                   # left gable
        [w, 0, d], [w, 0, -d], [w, rise, 0],                      # right gable
    ], float) + [cx, cy, cz]
    slope = float(np.hypot(d, rise))
    uv = [(0, 0), (2 * w, 0), (2 * w, slope), (0, slope),
          (0, 0), (2 * w, 0), (2 * w, slope), (0, slope),
          (0, 0), (2 * d, 0), (d, rise),
          (0, 0), (2 * d, 0), (d, rise)]
    uv = np.array(uv) / np.array(tile)
    f = [(0, 1, 2), (0, 2, 3), (4, 5, 6), (4, 6, 7), (8, 9, 10), (11, 12, 13)]
    m = trimesh.Trimesh(p, np.array(f), process=False)
    m.fix_normals()
    m.metadata["uv"] = uv
    return m


def with_material(mesh, material):
    """Attach a material, using the UVs stored by box() / prism_roof()."""
    uv = mesh.metadata.get("uv")
    if uv is None:
        uv = np.zeros((len(mesh.vertices), 2))
    mesh.visual = trimesh.visual.TextureVisuals(uv=uv, material=material)
    return mesh


def merge(meshes):
    """Merge meshes that share one material, keeping their UVs."""
    uv = np.vstack([m.metadata["uv"] for m in meshes])
    m = trimesh.util.concatenate(meshes)
    m.metadata["uv"] = uv
    return m


def dedupe_images(path):
    """trimesh writes one image per material: keep one copy of identical images."""
    import pygltflib
    g = pygltflib.GLTF2().load(path)
    if not g.images:
        return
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


def _is_plain(mesh):
    """True for an opaque, untextured, non-glowing material (see merge_plain)."""
    mat = getattr(mesh.visual, "material", None)
    if not isinstance(mat, trimesh.visual.material.PBRMaterial):
        return False
    if mat.baseColorTexture is not None or mat.emissiveTexture is not None:
        return False
    if mat.emissiveFactor is not None and np.any(np.asarray(mat.emissiveFactor) > 0):
        return False
    if mat.alphaMode not in (None, "OPAQUE"):
        return False
    factor = mat.baseColorFactor
    return factor is None or int(np.asarray(factor)[3]) >= 255


def merge_plain(parts):
    """Merge every plain-colour part into one mesh with vertex colours.

    Each separate material is its own draw call in Godot, and a building made of a dozen
    plain-colour pieces costs a dozen draw calls. Here they become one mesh ("Plain") whose
    colour comes from COLOR_0 (linear, as glTF expects), so a model costs one draw call
    plus one per textured or glowing material.
    """
    plain_meshes, rest = [], []
    for node, mesh in parts:
        (plain_meshes if _is_plain(mesh) else rest).append((node, mesh))
    if len(plain_meshes) < 2:
        return parts
    merged = []
    for _, mesh in plain_meshes:
        m = trimesh.Trimesh(mesh.vertices.copy(), mesh.faces.copy(), process=False)
        factor = mesh.visual.material.baseColorFactor
        colour = np.asarray(factor if factor is not None else [255, 255, 255, 255], np.uint8)
        m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=np.tile(colour, (len(m.vertices), 1)))
        merged.append(m)
    plain = trimesh.util.concatenate(merged)
    return rest + [("Plain", plain)]


def _plain_material(path):
    """Give the vertex-coloured "Plain" mesh a material (white base, so COLOR_0 shows)."""
    import pygltflib
    g = pygltflib.GLTF2().load(path)
    prims = [p for m in g.meshes for p in m.primitives if p.attributes.COLOR_0 is not None and p.material is None]
    if not prims:
        return
    g.materials.append(pygltflib.Material(
        name="Plain", pbrMetallicRoughness=pygltflib.PbrMetallicRoughness(
            baseColorFactor=[1.0, 1.0, 1.0, 1.0], metallicFactor=0.0, roughnessFactor=0.75)))
    for p in prims:
        p.material = len(g.materials) - 1
    g.save_binary(path)


def export(parts, name):
    """parts: list of (node name, mesh with material). Writes assets/models/town/<name>.glb.

    Plain-colour parts are merged into one vertex-coloured mesh first (merge_plain).
    """
    parts = merge_plain(parts)
    scene = trimesh.Scene()
    tris = 0
    for node, mesh in parts:
        scene.add_geometry(mesh, node_name=node, geom_name=node)
        tris += len(mesh.faces)
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".glb")
    scene.export(path, include_normals=True)
    dedupe_images(path)
    _plain_material(path)
    b = np.round(scene.bounds, 2).tolist()
    print("wrote %s: %d triangles, bounds %s" % (os.path.relpath(path, ROOT), tris, b))
    return path


def new_image(w, h, colour):
    """PIL RGB image filled with an sRGB 0..255 colour."""
    return Image.new("RGB", (w, h), tuple(int(c) for c in colour))
