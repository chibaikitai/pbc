"""Town models: the cars that drive through the night town (scenes/props/moving_car.tscn).

    python3 -B docs/models/make_town_traffic.py

Writes assets/models/town/{car_drive_kei,car_drive_sedan,car_drive_taxi,car_drive_van}.glb.
Same build as the parked cars in make_town_street.py (make_car), with the front at +X
(the car's own forward direction), and three nodes so a car costs about three draw calls:
  Plain       every plain-colour part merged into one vertex-coloured mesh (body, glass,
              tyres, the unlit amber indicator lenses, ...)
  Lamps       head lights (white), tail lights (red) and the taxi's roof sign, vertex-
              coloured; MovingCar draws them with assets/shaders/car_lamp.gdshader
              (unshaded, bright enough to glow), so no Light3D is needed
  Indicators  the lit amber indicators (front, rear and on the front wings), shown and
              hidden by MovingCar to blink the hazard lights
"""

import os
import sys

import numpy as np
import trimesh

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export  # noqa: E402
from make_town_street import mesh, quad, solid, wheel_set  # noqa: E402


def coloured(meshes, rgb):
    """Merge meshes into one mesh with a plain vertex colour (sRGB 0..1 written unconverted)."""
    m = trimesh.util.concatenate([trimesh.Trimesh(x.vertices, x.faces, process=False) for x in meshes])
    c = np.array([int(v * 255) for v in rgb] + [255], np.uint8)
    m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=np.tile(c, (len(m.vertices), 1)))
    return m


def drive_car(name, L, W, H, body_col, kind):
    """kind: "kei" (tall one-box), "sedan", "taxi" (sedan + roof sign) or "van" (one-box van)."""
    clear = 0.18
    one_box = kind in ("kei", "van")
    wr = 0.28 if kind == "kei" else 0.32
    glass, trim = [], []
    if one_box:
        body_h = 0.72 if kind == "kei" else 0.75
        cab_box = (-L / 2 + 0.04, L / 2 - 0.6, -L / 2 + 0.08, L / 2 - 0.95, W - 0.06, W - 0.16)
        wheels_x = (-L / 2 + 0.5, L / 2 - 0.5) if kind == "kei" else (-L / 2 + 0.75, L / 2 - 0.7)
        splits = (0.5,) if kind == "kei" else (0.25,)
    else:
        body_h = 0.55
        cab_box = (-1.55, 1.2, -0.95, 0.4, W - 0.12, W - 0.3)
        wheels_x = (-L / 2 + 0.8, L / 2 - 0.85)
        splits = (0.52,)
    yb = clear + body_h
    lower = box((L, body_h, W), (0, clear + body_h / 2, 0))
    xb0, xb1, xt0, xt1, wb, wt = cab_box
    P = {(fb, bt, sd): (((xb1 if fb else xb0) if bt == 0 else (xt1 if fb else xt0)),
                        yb if bt == 0 else H, sd * (wb if bt == 0 else wt) / 2)
         for fb in (0, 1) for bt in (0, 1) for sd in (-1, 1)}
    cab = trimesh.convex.convex_hull(np.array(list(P.values())))
    cab = mesh(cab.vertices[cab.faces].reshape(-1, 3), np.arange(len(cab.faces) * 3).reshape(-1, 3))
    centre = np.array([(xb0 + xb1) / 2, (yb + H) / 2, 0])

    def panel(c00, c10, c11, c01, u0, u1, v0, v1):
        c00, c10, c11, c01 = map(np.asarray, (c00, c10, c11, c01))
        pt = lambda u, v: (c00 * (1 - u) + c10 * u) * (1 - v) + (c01 * (1 - u) + c11 * u) * v  # noqa: E731
        q = [pt(u0, v0), pt(u1, v0), pt(u1, v1), pt(u0, v1)]
        n = np.cross(q[1] - q[0], q[3] - q[0])
        n /= np.linalg.norm(n)
        if np.dot(n, np.mean(q, axis=0) - centre) < 0:
            q, n = q[::-1], -n
        return quad(*[p + n * 0.008 for p in q])

    glass.append(panel(P[1, 0, 1], P[1, 0, -1], P[1, 1, -1], P[1, 1, 1], 0.05, 0.95, 0.1, 0.92))
    glass.append(panel(P[0, 0, -1], P[0, 0, 1], P[0, 1, 1], P[0, 1, -1], 0.08, 0.92, 0.18, 0.9))
    for sd in (-1, 1):
        c = (P[0, 0, sd], P[1, 0, sd], P[1, 1, sd], P[0, 1, sd])
        if kind == "van":
            # Delivery van: windows only beside the driver, a closed cargo box behind.
            glass.append(panel(*c, 0.74, 0.95, 0.1, 0.9))
            continue
        edges = (0.05,) + splits + (0.95,)
        for i in range(len(edges) - 1):
            glass.append(panel(*c, edges[i] + (0.015 if i else 0), edges[i + 1] - 0.015, 0.1, 0.9))
    trim.append(box((0.1, 0.18, W - 0.02), (L / 2 + 0.02, clear + 0.12, 0)))
    trim.append(box((0.1, 0.18, W - 0.02), (-L / 2 - 0.02, clear + 0.12, 0)))
    trim.append(box((0.02, 0.1, W * 0.5), (L / 2 + 0.01, clear + body_h - 0.2, 0)))  # grille
    plate = [box((0.02, 0.15, 0.33), (s * (L / 2 + 0.075), clear + 0.12, 0)) for s in (-1, 1)]
    mirrors = [box((0.1, 0.1, 0.12), (xb1 - 0.1, clear + body_h + 0.1, s * (W / 2 + 0.03))) for s in (-1, 1)]
    tyres, hubs = wheel_set(L, W, wr, wheels_x)
    wells = []
    for x in wheels_x:
        for s in (-1, 1):
            z = s * (W / 2 + 0.004)
            x0, x1, y0, y1 = x - wr * 1.15, x + wr * 1.15, clear + 0.02, clear + wr * 1.3
            q = [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]
            wells.append(quad(*(q if s > 0 else q[::-1])))

    # Lamps (Lamps node) and indicators: lenses on the body faces.
    head_y = clear + body_h - 0.15
    tail_y = clear + body_h - 0.17
    tail_h = 0.2 if one_box else 0.12
    heads = [box((0.02, 0.15, 0.28), (L / 2 + 0.012, head_y, s * (W / 2 - 0.27))) for s in (-1, 1)]
    tails = [box((0.02, tail_h, 0.22), (-L / 2 - 0.012, tail_y, s * (W / 2 - 0.18))) for s in (-1, 1)]
    roof = []
    if kind == "taxi":
        roof.append(box((0.22, 0.16, 0.5), ((xt0 + xt1) / 2, H + 0.08, 0)))
    ind_pos = []   # (centre, size): front corners, rear (under the tails), front wings
    for s in (-1, 1):
        ind_pos.append(((L / 2 + 0.012, head_y, s * (W / 2 - 0.065)), (0.02, 0.13, 0.1)))
        ind_pos.append(((-L / 2 - 0.012, tail_y - tail_h / 2 - 0.05, s * (W / 2 - 0.18)), (0.02, 0.07, 0.2)))
        ind_pos.append(((L / 2 - 0.35, clear + body_h - 0.12, s * (W / 2 + 0.012)), (0.12, 0.05, 0.02)))
    lenses = [box(size, c) for c, size in ind_pos]
    lit = [box(tuple(v + 0.008 for v in size), c) for c, size in ind_pos]

    parts = [
        solid("Body", body_col, [lower, cab] + mirrors, metal=0.3, rough=0.35),
        solid("Glass", (0.08, 0.1, 0.13), glass, metal=0.4, rough=0.15),
        solid("Trim", (0.12, 0.12, 0.13), trim + wells),
        solid("Tyre", (0.05, 0.05, 0.05), tyres, rough=0.9),
        solid("Hub", (0.6, 0.62, 0.64), hubs, metal=0.6, rough=0.4),
        solid("Lens", (0.45, 0.25, 0.05), lenses, rough=0.3),
        solid("Plate", (0.95, 0.85, 0.2) if kind == "kei" else (0.95, 0.95, 0.9), plate),
    ]
    lamps = [coloured(heads, (1.0, 0.97, 0.9)), coloured(tails, (1.0, 0.04, 0.03))]
    if roof:
        lamps.append(coloured(roof, (1.0, 0.8, 0.35)))
    parts += [("Lamps", trimesh.util.concatenate(lamps)), ("Indicators", coloured(lit, (1.0, 0.5, 0.05)))]
    export(parts, name)


if __name__ == "__main__":
    drive_car("car_drive_kei", 3.4, 1.48, 1.7, (0.55, 0.78, 0.72), "kei")
    drive_car("car_drive_sedan", 4.6, 1.8, 1.45, (0.72, 0.74, 0.76), "sedan")
    drive_car("car_drive_taxi", 4.6, 1.75, 1.5, (0.95, 0.68, 0.12), "taxi")
    drive_car("car_drive_van", 4.6, 1.75, 1.95, (0.94, 0.94, 0.93), "van")
