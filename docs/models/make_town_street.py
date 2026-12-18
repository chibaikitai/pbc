"""Town models: small street details for the night town.

    python3 -B docs/models/make_town_street.py

Writes assets/models/town/{car_kei,car_sedan,bicycle_rack,traffic_light,curve_mirror,
guardrail,garbage_station,road_markings_crossing,power_lines}.glb.
Conventions as in town_common.py (metres, y = 0 ground, front +Z, centred on 0,0),
except power_lines, which runs from x = 0 to x = 25 (pole tops).
"""

import math
import os
import sys

import numpy as np
import trimesh
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export, merge, new_image, plain, srgb, textured, with_material  # noqa: E402


# ---------------------------------------------------------------- geometry helpers


def mesh(verts, faces, uvs=None):
    m = trimesh.Trimesh(np.asarray(verts, float), np.asarray(faces, int), process=False)
    m.metadata["uv"] = np.zeros((len(verts), 2)) if uvs is None else np.asarray(uvs, float)
    return m


def transformed(m, rot=None, move=(0, 0, 0)):
    """Rotate (3x3) then translate a mesh, keeping its UVs."""
    v = np.asarray(m.vertices, float)
    f = np.asarray(m.faces)
    if rot is not None:
        v = v @ np.asarray(rot, float).T
        if np.linalg.det(rot) < 0:
            f = f[:, ::-1]
    return mesh(v + np.asarray(move, float), f, m.metadata["uv"])


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def cyl(r, h, center=(0, 0, 0), n=8, top=True, bottom=True, r_top=None):
    """Cylinder along Y; center = middle of the bottom face."""
    r1 = r if r_top is None else r_top
    cx, cy, cz = center
    v, f = [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        v.append((cx + r * math.sin(a), cy, cz + r * math.cos(a)))
        v.append((cx + r1 * math.sin(a), cy + h, cz + r1 * math.cos(a)))
    for i in range(n):
        a, b = 2 * i, 2 * ((i + 1) % n)
        f += [(a, b, b + 1), (a, b + 1, a + 1)]
    if top:
        for i in range(1, n - 1):
            f.append((1, 2 * i + 1, 2 * (i + 1) + 1))
    if bottom:
        for i in range(1, n - 1):
            f.append((0, 2 * (i + 1), 2 * i))
    m = mesh(v, f)
    m.fix_normals()
    return m


def disc(r, n=12, uv_center=(0.5, 0.5), uv_r=0.5):
    """Flat n-gon facing +Z at the origin, UVs mapped into a circle of the texture."""
    v = [(0, 0, 0)] + [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), 0) for i in range(n)]
    uv = [uv_center] + [(uv_center[0] + uv_r * math.cos(2 * math.pi * i / n),
                         uv_center[1] + uv_r * math.sin(2 * math.pi * i / n)) for i in range(n)]
    f = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    return mesh(v, f, uv)


def quad(p0, p1, p2, p3, uv=((0, 0), (1, 0), (1, 1), (0, 1))):
    """Quad p0..p3 counter-clockwise seen from the front."""
    return mesh([p0, p1, p2, p3], [(0, 1, 2), (0, 2, 3)], uv)


def tube(points, r, sides=4, closed=False, ref=(0, 1, 0), caps=False):
    """Sweep an n-sided tube along a polyline (no UVs)."""
    p = np.asarray(points, float)
    n = len(p)
    ref = np.asarray(ref, float)
    v = []
    for i in range(n):
        if closed:
            t = p[(i + 1) % n] - p[(i - 1) % n]
        else:
            t = p[min(i + 1, n - 1)] - p[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        a = np.cross(t, ref)
        if np.linalg.norm(a) < 1e-6:
            a = np.cross(t, [1, 0, 0])
        a /= np.linalg.norm(a)
        b = np.cross(t, a)
        for k in range(sides):
            ang = 2 * math.pi * (k + 0.5) / sides
            v.append(p[i] + r * (math.cos(ang) * a + math.sin(ang) * b))
    f = []
    segs = n if closed else n - 1
    for i in range(segs):
        j = (i + 1) % n
        for k in range(sides):
            k2 = (k + 1) % sides
            a, b, c, d = i * sides + k, i * sides + k2, j * sides + k2, j * sides + k
            f += [(a, b, c), (a, c, d)]
    if caps and not closed:
        for i0, flip in ((0, True), ((n - 1) * sides, False)):
            for k in range(1, sides - 1):
                tri = (i0, i0 + k, i0 + k + 1)
                f.append(tri[::-1] if flip else tri)
    m = mesh(v, f)
    m.fix_normals()
    return m


def bar(p0, p1, r, sides=4, caps=True):
    return tube([p0, p1], r, sides, ref=(0, 1, 0) if abs(np.subtract(p1, p0)[1]) < 0.9 * np.linalg.norm(np.subtract(p1, p0)) else (1, 0, 0), caps=caps)


def open_box(size, center=(0, 0, 0)):
    """Box without its bottom face (things that sit on the ground)."""
    m = box(size, center)
    keep = [i for i in range(12) if i not in (10, 11)]  # faces 10, 11 = bottom (-Y)
    return mesh(m.vertices, np.asarray(m.faces)[keep], m.metadata["uv"])


def solid(name, colour, meshes, metal=0.0, rough=0.7):
    return (name, with_material(merge(meshes), plain(name, colour, metal, rough)))


def glow(name, colour, strength=1.0):
    m = plain(name, colour, rough=0.5)
    m.emissiveFactor = [c * strength for c in srgb(*colour)[:3]]
    return m


# ---------------------------------------------------------------- cars


def wheel_set(length, width, r, xs, tyre=0.2):
    """Four wheels (8-sided, axle along Z) at x positions xs, flush with the body sides."""
    tyres, hubs = [], []
    for x in xs:
        for side in (-1, 1):
            z = side * (width / 2 - tyre / 2 + 0.01)
            w = cyl(r, tyre, n=8, top=True, bottom=False)
            # Rotate so the cylinder axis is Z, outer face toward +-Z.
            w = transformed(w, rot_x(side * math.pi / 2), (x, r, z - side * tyre / 2))
            tyres.append(w)
            hubs.append(box((r * 0.9, r * 0.9, 0.01), (x, r, z + side * (tyre / 2 + 0.005))))
    return tyres, hubs


def make_car(name, L, W, H, body_col, kei):
    parts = []
    clear = 0.18
    wr = 0.28 if kei else 0.32
    glass = []
    trim = []
    if kei:
        # Tall boxy kei: short hood, near-vertical cabin.
        body_h = 0.72
        cab_box = (-L / 2 + 0.04, L / 2 - 0.6, -L / 2 + 0.08, L / 2 - 0.95, W - 0.06, W - 0.16)
        wheels_x = (-L / 2 + 0.5, L / 2 - 0.5)
        splits = (0.5,)
    else:
        body_h = 0.55
        cab_box = (-1.55, 1.2, -0.95, 0.4, W - 0.12, W - 0.3)
        wheels_x = (-L / 2 + 0.8, L / 2 - 0.85)
        splits = (0.52,)
    yb = clear + body_h
    lower = box((L, body_h, W), (0, clear + body_h / 2, 0))
    xb0, xb1, xt0, xt1, wb, wt = cab_box
    P = {  # cabin corners: (front/back, bottom/top, side)
        (fb, bt, sd): (((xb1 if fb else xb0) if bt == 0 else (xt1 if fb else xt0)),
                       yb if bt == 0 else H, sd * (wb if bt == 0 else wt) / 2)
        for fb in (0, 1) for bt in (0, 1) for sd in (-1, 1)}
    cab = trimesh.convex.convex_hull(np.array(list(P.values())))
    cab = mesh(cab.vertices[cab.faces].reshape(-1, 3), np.arange(len(cab.faces) * 3).reshape(-1, 3))  # flat
    body = [lower, cab]
    centre = np.array([(xb0 + xb1) / 2, (yb + H) / 2, 0])

    def panel(c00, c10, c11, c01, u0, u1, v0, v1):
        c00, c10, c11, c01 = map(np.asarray, (c00, c10, c11, c01))
        pt = lambda u, v: (c00 * (1 - u) + c10 * u) * (1 - v) + (c01 * (1 - u) + c11 * u) * v
        q = [pt(u0, v0), pt(u1, v0), pt(u1, v1), pt(u0, v1)]
        n = np.cross(q[1] - q[0], q[3] - q[0])
        n /= np.linalg.norm(n)
        if np.dot(n, np.mean(q, axis=0) - centre) < 0:
            q, n = q[::-1], -n
        return quad(*[p + n * 0.008 for p in q])

    # Windscreen (front face), rear window, side windows split into front/rear panes.
    glass.append(panel(P[1, 0, 1], P[1, 0, -1], P[1, 1, -1], P[1, 1, 1], 0.05, 0.95, 0.1, 0.92))
    glass.append(panel(P[0, 0, -1], P[0, 0, 1], P[0, 1, 1], P[0, 1, -1], 0.08, 0.92, 0.18, 0.9))
    for sd in (-1, 1):
        c = (P[0, 0, sd], P[1, 0, sd], P[1, 1, sd], P[0, 1, sd])
        edges = (0.05,) + splits + (0.95,)
        for i in range(len(edges) - 1):
            glass.append(panel(*c, edges[i] + (0.015 if i else 0), edges[i + 1] - 0.015, 0.1, 0.9))
    cx1 = xb1
    # Bumpers (dark grey), lights.
    trim.append(box((0.1, 0.18, W - 0.02), (L / 2 + 0.02, clear + 0.12, 0)))
    trim.append(box((0.1, 0.18, W - 0.02), (-L / 2 - 0.02, clear + 0.12, 0)))
    trim.append(box((0.02, 0.1, W * 0.5), (L / 2 + 0.01, clear + body_h - 0.2, 0)))  # grille
    heads = [box((0.02, 0.12, 0.28), (L / 2 + 0.01, clear + body_h - 0.15, s * (W / 2 - 0.22))) for s in (-1, 1)]
    tails = [box((0.02, 0.2 if kei else 0.12, 0.2), (-L / 2 - 0.01, clear + body_h - 0.17, s * (W / 2 - 0.17)))
             for s in (-1, 1)]
    plate = [box((0.02, 0.15, 0.33), (s * (L / 2 + 0.075), clear + 0.12, 0)) for s in (-1, 1)]
    mirrors = [box((0.1, 0.1, 0.12), (cx1 - 0.1, clear + body_h + 0.1, s * (W / 2 + 0.03))) for s in (-1, 1)]
    tyres, hubs = wheel_set(L, W, wr, wheels_x)
    # Dark wheel wells behind the tyres.
    wells = []
    for x in wheels_x:
        for s in (-1, 1):
            z = s * (W / 2 + 0.004)
            x0, x1, y0, y1 = x - wr * 1.15, x + wr * 1.15, clear + 0.02, clear + wr * 1.3
            q = [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]
            wells.append(quad(*(q if s > 0 else q[::-1])))
    parts.append(solid("Body", body_col, body + mirrors, metal=0.3, rough=0.35))
    parts.append(solid("Glass", (0.08, 0.1, 0.13), glass, metal=0.4, rough=0.15))
    parts.append(solid("Trim", (0.12, 0.12, 0.13), trim + wells))
    parts.append(solid("Tyre", (0.05, 0.05, 0.05), tyres, rough=0.9))
    parts.append(solid("Hub", (0.6, 0.62, 0.64), hubs, metal=0.6, rough=0.4))
    parts.append(solid("Head", (0.85, 0.86, 0.82), heads, rough=0.3))
    parts.append(solid("Plate", (0.95, 0.95, 0.9) if not kei else (0.95, 0.85, 0.2), plate))
    parts.append(("Tail", with_material(merge(tails), glow("Tail", (0.75, 0.05, 0.04), 0.25))))
    export(parts, name)


# ---------------------------------------------------------------- bicycles


def bicycle(x, colour_idx, lean=0.0):
    """One bicycle along Z (front wheel toward +Z), at x. Returns (frame, tyres, seat)."""
    r = 0.33
    wb = 1.02
    zr, zf = -wb / 2, wb / 2
    ring = lambda z: tube([(x, r + 0.025 + r * math.sin(2 * math.pi * i / 8), z + r * math.cos(2 * math.pi * i / 8))
                           for i in range(8)], 0.025, sides=3, closed=True, ref=(1, 0, 0))
    tyres = [ring(zr), ring(zf)]
    bb = (x, 0.3, zr + 0.45)          # bottom bracket
    seat = (x, 0.82, zr + 0.3)
    head = (x, 0.86, zf - 0.22)
    rear = (x, r, zr)
    front = (x, r, zf)
    frame = [bar(rear, bb, 0.015, 3, False), bar(bb, seat, 0.018, 3, False), bar(bb, head, 0.02, 3, False),
             bar(seat, head, 0.018, 3, False), bar(rear, seat, 0.013, 3, False), bar(head, front, 0.016, 3, False),
             bar((x, 0.98, zf - 0.27), head, 0.016, 3, False)]
    bars = [bar((x - 0.27, 1.0, zf - 0.3), (x + 0.27, 1.0, zf - 0.3), 0.014, 3, True)]
    basket = [box((0.32, 0.22, 0.26), (x, 0.82, zf - 0.05))] if colour_idx % 2 == 0 else []
    saddle = [box((0.12, 0.05, 0.24), (x, 0.88, zr + 0.28))]
    return frame, bars + saddle, tyres, basket


def make_bicycle_rack():
    frames = {i: [] for i in range(4)}
    black, tyres, baskets, rack = [], [], [], []
    xs = [-1.05, -0.35, 0.35, 1.05]
    for i, x in enumerate(xs):
        fr, bk, ty, bs = bicycle(x + (0.03 if i % 2 else -0.03), i)
        frames[i % 4] += fr
        black += bk
        tyres += ty
        baskets += bs
    # Rack: a low steel rail along X with wheel slots, behind the front wheels.
    rack.append(box((3.0, 0.04, 0.04), (0, 0.45, 0.25)))
    rack.append(box((3.0, 0.04, 0.04), (0, 0.06, 0.25)))
    for x in xs:
        rack.append(box((0.16, 0.42, 0.025), (x, 0.24, 0.25)))
    rack.append(box((0.05, 0.45, 0.05), (-1.5, 0.225, 0.25)))
    rack.append(box((0.05, 0.45, 0.05), (1.5, 0.225, 0.25)))
    cols = [(0.75, 0.75, 0.78), (0.15, 0.3, 0.55), (0.6, 0.12, 0.12), (0.85, 0.85, 0.82)]
    parts = [solid("Frame%d" % i, cols[i], frames[i], metal=0.4, rough=0.4) for i in range(4) if frames[i]]
    parts.append(solid("Black", (0.06, 0.06, 0.06), black + tyres, rough=0.8))
    parts.append(solid("Basket", (0.55, 0.57, 0.6), baskets, metal=0.5, rough=0.5))
    parts.append(solid("Rack", (0.45, 0.47, 0.5), rack, metal=0.6, rough=0.4))
    export(parts, "bicycle_rack")


# ---------------------------------------------------------------- traffic light


def signal_atlas():
    """128 x 64: left half a glowing green lamp, right half the green walking figure."""
    img = Image.new("RGB", (128, 64), (0, 0, 0))
    d = ImageDraw.Draw(img)
    for r, c in ((31, (20, 120, 110)), (26, (40, 200, 170)), (18, (120, 255, 220)), (8, (220, 255, 245))):
        d.ellipse([32 - r, 32 - r, 32 + r, 32 + r], fill=c)
    # Walking figure on a dark panel (64..128).
    d.rectangle([64, 0, 127, 63], fill=(4, 18, 14))
    g = (60, 240, 170)
    d.ellipse([92, 6, 102, 16], fill=g)                          # head
    d.polygon([(91, 18), (101, 18), (104, 38), (90, 38)], fill=g)  # body
    d.line([(93, 21), (84, 33)], fill=g, width=4)                # back arm
    d.line([(100, 21), (108, 31)], fill=g, width=4)              # front arm
    d.line([(93, 37), (85, 58)], fill=g, width=5)                # back leg
    d.line([(100, 37), (109, 57)], fill=g, width=5)              # front leg
    return img


def make_traffic_light():
    grey = []
    pole_h = 5.2
    grey.append(cyl(0.11, pole_h, n=8, bottom=False, r_top=0.09))
    arm_y = 5.0
    grey.append(bar((0, arm_y, 0.05), (0, arm_y, 3.6), 0.05, 4, True))
    grey.append(bar((0, arm_y - 0.6, 0.05), (0, arm_y, 1.2), 0.03, 4, False))  # strut
    # Signal head: horizontal box along Z, lamps facing +X (toward traffic coming from +X).
    hz = 2.9
    head_c = (0.0, arm_y - 0.35, hz)
    housing = [box((0.3, 0.45, 1.3), head_c), box((0.06, 0.25, 0.06), (0, arm_y - 0.09, hz))]
    # Backplate-ish visors over each lamp.
    lamp_z = [hz - 0.42, hz, hz + 0.42]   # red (near the pole), yellow, green (far end)
    visors = [box((0.18, 0.02, 0.34), (0.24, head_c[1] + 0.18, z)) for z in lamp_z]
    lit_meshes, dark = [], []
    for z, colour in zip(lamp_z, ("red", "yellow", "green")):
        d = transformed(disc(0.15, n=10, uv_center=(0.25, 0.5), uv_r=0.25), rot_y(math.pi / 2),
                        (0.153, head_c[1], z))
        if colour == "green":
            lit_meshes.append(d)
        else:
            dark.append((colour, d))
    # Pedestrian signal on the pole, facing +Z: red figure (dark) above, walking figure (lit) below.
    ped = [box((0.32, 0.72, 0.18), (0, 2.75, 0.2)), box((0.05, 0.3, 0.1), (0, 2.75, 0.08))]
    lit_meshes.append(quad((-0.13, 2.43, 0.292), (0.13, 2.43, 0.292), (0.13, 2.73, 0.292), (-0.13, 2.73, 0.292),
                           uv=((0.5, 0), (1, 0), (1, 1), (0.5, 1))))
    ped_red_dark = box((0.26, 0.3, 0.01), (0, 2.93, 0.295))
    lit = textured("SignalLit", signal_atlas(), rough=0.4)
    lit.emissiveTexture = signal_atlas()
    lit.emissiveFactor = [1.6, 1.6, 1.6]
    parts = [
        solid("Pole", (0.62, 0.64, 0.62), grey, metal=0.5, rough=0.5),
        solid("Housing", (0.55, 0.57, 0.55), housing + ped, metal=0.3, rough=0.5),
        solid("Visor", (0.15, 0.15, 0.15), visors),
        solid("LampRedOff", (0.22, 0.03, 0.03), [dark[0][1]], rough=0.3),
        solid("LampYellowOff", (0.25, 0.16, 0.02), [dark[1][1]], rough=0.3),
        solid("PedRedOff", (0.14, 0.03, 0.03), [ped_red_dark], rough=0.3),
        ("SignalLit", with_material(merge(lit_meshes), lit)),
    ]
    export(parts, "traffic_light")


# ---------------------------------------------------------------- curve mirror


def make_curve_mirror():
    orange = [cyl(0.04, 2.55, n=6, bottom=False)]
    my = 2.55
    orange.append(box((0.06, 0.06, 0.26), (0, my, 0.12)))
    rim = transformed(cyl(0.34, 0.08, n=12, bottom=True), rot_x(math.pi / 2), (0, 0, 0))
    face = disc(0.3, n=12)
    tilt = rot_x(math.radians(8))
    rim = transformed(rim, tilt, (0, my, 0.24))
    face = transformed(face, tilt, (0, my - 0.011, 0.24 + 0.085))
    # Rim's +Z end is at z = 0 after rot_x(+90)? recentre: rotate puts axis along -Z..0; shift face to its front.
    parts = [
        solid("Orange", (0.95, 0.42, 0.08), orange + [rim], rough=0.5),
        solid("Mirror", (0.75, 0.8, 0.85), [face], metal=0.9, rough=0.08),
    ]
    export(parts, "curve_mirror")


# ---------------------------------------------------------------- guard rail


def make_guardrail():
    white = []
    for x in (-1.0, 1.0):
        white.append(cyl(0.07, 0.8, center=(x, 0, -0.08), n=6, bottom=False))
        white.append(box((0.08, 0.2, 0.12), (x, 0.62, -0.02)))   # bracket
    # W-beam: zig-zag profile in (z, y), extruded along X.
    prof = [(0.0, 0.48), (0.05, 0.53), (0.03, 0.6), (0.05, 0.67), (0.0, 0.72)]
    v = [(x, y, z + 0.04) for x in (-2.0, 2.0) for z, y in prof]
    n = len(prof)
    front, back = [], []
    for k in range(n - 1):
        a, b, c, d = k, k + 1, n + k + 1, n + k
        front += [(a, c, b), (a, d, c)]
        back += [(a, b, c), (a, c, d)]
    # Separate vertices for each side, so the normals do not cancel out.
    beam = merge([mesh(v, front), mesh(v, back)])
    white.append(beam)
    parts = [solid("White", (0.92, 0.92, 0.9), white, metal=0.3, rough=0.45)]
    export(parts, "guardrail")


# ---------------------------------------------------------------- garbage station


def net_texture():
    # Transparent texels keep the net colour so mipmaps do not darken; thick strands keep
    # the averaged alpha above the cutoff so the net does not vanish in the distance.
    img = Image.new("RGBA", (64, 64), (40, 150, 70, 0))
    d = ImageDraw.Draw(img)
    c = (40, 150, 70, 255)
    for i in range(0, 64, 32):
        d.rectangle([i, 0, i + 7, 63], fill=c)
        d.rectangle([0, i, 63, i + 7], fill=c)
    return img


def make_garbage_station():
    W, D, H = 2.0, 1.0, 1.2
    frame = []
    corners = [(sx * W / 2, sz * D / 2) for sx in (-1, 1) for sz in (-1, 1)]
    for x, z in corners:
        frame.append(bar((x, 0, z), (x, H, z), 0.02, 4, False))
    for y in (0.02, H):
        for sz in (-1, 1):
            frame.append(bar((-W / 2, y, sz * D / 2), (W / 2, y, sz * D / 2), 0.02, 4, False))
        for sx in (-1, 1):
            frame.append(bar((sx * W / 2, y, -D / 2), (sx * W / 2, y, D / 2), 0.02, 4, False))
    t = 0.2  # metres per texture tile (two 10 cm net cells)
    w2, d2 = W / 2, D / 2
    nets = [
        quad((-w2, 0, d2), (w2, 0, d2), (w2, H, d2), (-w2, H, d2), uv=((0, 0), (W / t, 0), (W / t, H / t), (0, H / t))),
        quad((w2, 0, -d2), (-w2, 0, -d2), (-w2, H, -d2), (w2, H, -d2), uv=((0, 0), (W / t, 0), (W / t, H / t), (0, H / t))),
        quad((w2, 0, d2), (w2, 0, -d2), (w2, H, -d2), (w2, H, d2), uv=((0, 0), (D / t, 0), (D / t, H / t), (0, H / t))),
        quad((-w2, 0, -d2), (-w2, 0, d2), (-w2, H, d2), (-w2, H, -d2), uv=((0, 0), (D / t, 0), (D / t, H / t), (0, H / t))),
        quad((-w2, H, d2), (w2, H, d2), (w2, H, -d2), (-w2, H, -d2), uv=((0, 0), (W / t, 0), (W / t, D / t), (0, D / t))),
    ]
    netm = trimesh.visual.material.PBRMaterial(
        name="Net", baseColorTexture=net_texture(), baseColorFactor=[1.0, 1.0, 1.0, 1.0],
        metallicFactor=0.0, roughnessFactor=0.8, alphaMode="MASK", alphaCutoff=0.5, doubleSided=True)
    # Garbage bags: squashed octahedra-ish (icosphere level 0), semi-white and pale blue.
    bags_w, bags_b = [], []
    spots = [(-0.6, 0.0, 0.32), (-0.1, 0.15, 0.3), (0.45, -0.1, 0.34), (0.75, 0.2, 0.26), (-0.3, -0.25, 0.27),
             (0.15, -0.05, 0.25)]
    for i, (x, z, r) in enumerate(spots):
        s = trimesh.creation.icosphere(subdivisions=0, radius=1.0)
        v = s.vertices * [r, r * 0.85, r * 0.9]
        y = r * 0.8 if i < 5 else 0.42 + r * 0.7
        ball = mesh(transformed(mesh(v, s.faces), rot_y(i * 0.9), (x, y, z)).vertices, s.faces)
        knot = box((0.07, 0.1, 0.07), (x, y + r * 0.85 + 0.03, z))
        (bags_w if i % 2 == 0 else bags_b).extend([ball, knot])
    parts = [
        solid("Frame", (0.2, 0.45, 0.25), frame, metal=0.3, rough=0.6),
        ("Net", with_material(merge(nets), netm)),
        solid("BagWhite", (0.88, 0.9, 0.88), bags_w, rough=0.4),
        solid("BagBlue", (0.62, 0.74, 0.86), bags_b, rough=0.4),
    ]
    export(parts, "garbage_station")


# ---------------------------------------------------------------- road markings


def make_crossing():
    h = 0.01
    stripes = []
    n = 8
    pitch = 0.9
    z0 = -(n - 1) * pitch / 2
    for i in range(n):
        stripes.append(open_box((3.5, h, 0.45), (0, h / 2, z0 + i * pitch)))
    # Stop line for the left-hand lane of traffic coming from +X (lane z = 0 .. 3.5),
    # 2 m before the crosswalk.
    stripes.append(open_box((0.45, h, 3.4), (1.75 + 2.0 + 0.225, h / 2, 1.75)))
    m = plain("Paint", (0.9, 0.9, 0.88), rough=0.6)
    export([("Paint", with_material(merge(stripes), m))], "road_markings_crossing")


# ---------------------------------------------------------------- power lines


def make_power_lines():
    span = 25.0
    cables = []
    specs = [(-0.55, 9.5, 0.9), (0.0, 9.5, 0.9), (0.55, 9.5, 0.9), (-0.3, 8.9, 0.8)]
    for z, y0, sag in specs:
        pts = []
        for i in range(9):
            t = i / 8
            pts.append((span * t, y0 - sag * 4 * t * (1 - t), z))
        cables.append(tube(pts, 0.018, sides=3, ref=(0, 0, 1)))
    export([solid("Cable", (0.03, 0.03, 0.03), cables, rough=0.8)], "power_lines")


if __name__ == "__main__":
    make_car("car_kei", 3.4, 1.48, 1.7, (0.93, 0.93, 0.92), kei=True)
    make_car("car_sedan", 4.6, 1.8, 1.45, (0.12, 0.17, 0.32), kei=False)
    make_bicycle_rack()
    make_traffic_light()
    make_curve_mirror()
    make_guardrail()
    make_garbage_station()
    make_crossing()
    make_power_lines()
