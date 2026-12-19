"""Draw the town map for the smartphone's Map app.

    python3 -B docs/models/make_phone_map.py

Writes assets/images/phone/town_map.png from the town layout in make_town_scene.py
(building footprints come from the glb bounds, so run the model generators first).
Re-run it whenever the town layout changes.

Orientation (keep in step with scripts/ui/phone_map_view.gd): up is world +Z (the school
side of the apartment), right is world -X. The image's top-left corner is the world
point (MAP_LEFT_X, MAP_TOP_Z), PIXELS_PER_METRE pixels per metre. All labels are English.
"""

import math
import os
import sys

import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
import make_town_ground as ground  # noqa: E402
import make_town_scene as town  # noqa: E402

ROOT = town.ROOT
OUT = os.path.join(ROOT, "assets", "images", "phone", "town_map.png")
MAP_LEFT_X, MAP_TOP_Z = 80.0, 85.0
MAP_RIGHT_X, MAP_BOTTOM_Z = -80.0, -80.0
PIXELS_PER_METRE = 6.0
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

LAND = (233, 229, 220)
OUTSIDE = (205, 202, 196)
ROAD = (255, 255, 255)
ROAD_EDGE = (190, 190, 196)
BUILDING = (214, 207, 194)
BUILDING_EDGE = (180, 172, 158)
SHOP = (240, 205, 160)
STORE = (120, 200, 190)
HOME = (90, 140, 235)
SCHOOL_GROUND = (205, 224, 186)
SCHOOL_BUILDING = (190, 205, 175)
SHELTER = (46, 170, 90)
ROUTE = (30, 160, 80)
TEXT = (60, 60, 66)

APARTMENT = ((-5.6, -9.8), (7.6, 3.7))   # the apartment's footprint (x0, z0), (x1, z1)
SKIP = ("evac_", "school_fence", "school_goal", "school_tetsubo", "school_choreidai",
        "school_flagpole", "school_junglegym", "school_gate")


def px(x, z):
    return ((MAP_LEFT_X - x) * PIXELS_PER_METRE, (MAP_TOP_Z - z) * PIXELS_PER_METRE)


def rect(d, x0, z0, x1, z1, fill, outline=None, width=1):
    a, b = px(x0, z0), px(x1, z1)
    d.rectangle([min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])],
                fill=fill, outline=outline, width=width)


_bounds = {}


def footprint(model, x, z, yaw):
    """The model's footprint in the world (x0, z0, x1, z1), from its glb bounds."""
    if model not in _bounds:
        _bounds[model] = trimesh.load(os.path.join(ROOT, "assets/models/town/%s.glb" % model)).bounds
    b = _bounds[model]
    a = math.radians(yaw)
    c, s = math.cos(a), math.sin(a)
    pts = [(c * px_ + s * pz + x, -s * px_ + c * pz + z)
           for px_ in (b[0][0], b[1][0]) for pz in (b[0][2], b[1][2])]
    xs, zs = [p[0] for p in pts], [p[1] for p in pts]
    return min(xs), min(zs), max(xs), max(zs)


def label(d, text, x, z, size, fill=TEXT, halo=(255, 255, 255)):
    font = ImageFont.truetype(FONT, size)
    cx, cy = px(x, z)
    d.text((cx, cy), text, font=font, fill=fill, anchor="mm", stroke_width=max(2, size // 6), stroke_fill=halo)


def main():
    w = int((MAP_LEFT_X - MAP_RIGHT_X) * PIXELS_PER_METRE)
    h = int((MAP_TOP_Z - MAP_BOTTOM_Z) * PIXELS_PER_METRE)
    img = Image.new("RGB", (w, h), OUTSIDE)
    d = ImageDraw.Draw(img)
    b = town.BOUNDARY
    rect(d, -b, -b, b, MAP_TOP_Z, LAND)

    # The school ground, then the roads.
    yx0, yz0, yx1, yz1 = ground.YARD
    rect(d, yx0, yz0, yx1, yz1, SCHOOL_GROUND)
    road_w = PIXELS_PER_METRE * 0.35
    roads = [(-80, ground.MAIN_Z0, 80, ground.MAIN_Z1), (ground.SIDE_X[0] + ground.SIDE_W / 2, ground.BACK_Z0,
             ground.SIDE_X[1] - ground.SIDE_W / 2, ground.BACK_Z1)]
    for x in ground.SIDE_X:
        roads.append((x - ground.SIDE_W / 2, -80, x + ground.SIDE_W / 2, MAP_TOP_Z))
    for r in roads:
        rect(d, *r, ROAD_EDGE)
    for r in roads:
        a, b2 = px(r[0], r[1]), px(r[2], r[3])
        d.rectangle([min(a[0], b2[0]) + road_w, min(a[1], b2[1]) + road_w,
                     max(a[0], b2[0]) - road_w, max(a[1], b2[1]) - road_w], fill=ROAD)

    # Buildings.
    for model, x, z, yaw in town.BUILDINGS:
        if model.startswith(SKIP):
            continue
        x0, z0, x1, z1 = footprint(model, x, z, yaw)
        fill = BUILDING
        if model.startswith("shop_"):
            fill = SHOP
        elif model == "convenience_store":
            fill = STORE
        elif model == "school_main":
            fill = SCHOOL_BUILDING
        elif model == "school_gym":
            fill = SHELTER
        rect(d, x0, z0, x1, z1, fill, BUILDING_EDGE, 2)
    (ax0, az0), (ax1, az1) = APARTMENT
    rect(d, ax0, az0, ax1, az1, HOME, (40, 80, 170), 3)

    # The evacuation route: a dashed green line with a dot at each end.
    pts = [px(x, z) for x, z in town.EVAC_ROUTE]
    dash, gap, lw = 18, 10, 9
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        length = math.hypot(x1 - x0, y1 - y0)
        t = 0.0
        while t < length:
            t1 = min(t + dash, length)
            d.line([(x0 + (x1 - x0) * t / length, y0 + (y1 - y0) * t / length),
                    (x0 + (x1 - x0) * t1 / length, y0 + (y1 - y0) * t1 / length)], fill=ROUTE, width=lw)
            t = t1 + gap
    ex, ey = pts[-1]
    d.ellipse([ex - 12, ey - 12, ex + 12, ey + 12], fill=ROUTE, outline=(255, 255, 255), width=3)

    # Labels.
    label(d, "HOME", (ax0 + ax1) / 2, (az0 + az1) / 2, 30, fill=(255, 255, 255), halo=(40, 80, 170))
    store = [p for p in town.BUILDINGS if p[0] == "convenience_store"][0]
    label(d, "1019", store[1], store[2] + 2.0, 26)
    gym = [p for p in town.BUILDINGS if p[0] == "school_gym"][0]
    label(d, "SHELTER", gym[1], gym[2] + 2.5, 34, fill=(255, 255, 255), halo=(20, 110, 55))
    label(d, "(GYM)", gym[1], gym[2] - 3.5, 24, fill=(255, 255, 255), halo=(20, 110, 55))
    label(d, "SAKURA", -12.0, 61.0, 24, fill=(40, 90, 50))
    label(d, "ELEMENTARY SCHOOL", -12.0, 56.5, 24, fill=(40, 90, 50))
    for x, z, yaw, _ in town.EVAC_SIGNS:
        sx, sy = px(x, z)
        d.ellipse([sx - 6, sy - 6, sx + 6, sy + 6], fill=(240, 120, 40), outline=(255, 255, 255), width=2)

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT, optimize=True)
    print("wrote", os.path.relpath(OUT, ROOT), img.size)


if __name__ == "__main__":
    main()
