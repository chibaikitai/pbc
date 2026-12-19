"""Draw the town map for the smartphone's Map app.

    python3 -B docs/models/make_phone_map.py

Writes assets/images/phone/town_map.png from the town layout in make_town_scene.py
(building footprints come from the glb bounds, so run the model generators first).
Like a street map: roads, buildings, the player's home (orange, with a pin and a
"YOUR HOME" tag, because the game starts outside), the store and the school's name. It does not
mark the shelter or the way there; the player finds that from the street signs.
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
HOME = (235, 95, 45)         # the player's apartment building: orange, not the blue of the player arrow
HOME_EDGE = (150, 45, 15)
SCHOOL_GROUND = (205, 224, 186)
SCHOOL_BUILDING = (190, 205, 175)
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


def home_marker(d, cx, cz, top_z):
    """The player's home: a map pin on the building and a "YOUR HOME" tag just north of it
    (up on the map), so the player can find which building is theirs (they start outside)."""
    x, y = px(cx, cz)
    r = 15
    # Pin: a round head with a point at the building's centre.
    head_y = y - r * 2.2
    d.polygon([(x - r * 0.8, head_y + r * 0.5), (x + r * 0.8, head_y + r * 0.5), (x, y)],
              fill=(255, 255, 255), outline=HOME_EDGE)
    d.ellipse([x - r - 3, head_y - r - 3, x + r + 3, head_y + r + 3], fill=(255, 255, 255))
    d.ellipse([x - r, head_y - r, x + r, head_y + r], fill=HOME_EDGE)
    d.ellipse([x - r * 0.4, head_y - r * 0.4, x + r * 0.4, head_y + r * 0.4], fill=(255, 255, 255))
    # Tag: white text on an orange box with a white border, above the building.
    font = ImageFont.truetype(FONT, 40)
    text = "YOUR HOME"
    _, ty = px(cx, top_z + 6.0)
    box = d.textbbox((x, ty), text, font=font, anchor="mm")
    pad = 8
    d.rounded_rectangle([box[0] - pad - 3, box[1] - pad - 3, box[2] + pad + 3, box[3] + pad + 3],
                        radius=10, fill=(255, 255, 255))
    d.rounded_rectangle([box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad], radius=8, fill=HOME_EDGE)
    d.text((x, ty), text, font=font, fill=(255, 255, 255), anchor="mm")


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
        elif model in ("school_main", "school_gym"):
            fill = SCHOOL_BUILDING
        rect(d, x0, z0, x1, z1, fill, BUILDING_EDGE, 2)
    (ax0, az0), (ax1, az1) = APARTMENT
    rect(d, ax0, az0, ax1, az1, HOME, HOME_EDGE, 4)

    # Labels.
    home_marker(d, (ax0 + ax1) / 2, (az0 + az1) / 2, az1)
    store = [p for p in town.BUILDINGS if p[0] == "convenience_store"][0]
    label(d, "1019", store[1], store[2] + 2.0, 26)
    label(d, "SAKURA", -12.0, 61.0, 24, fill=(40, 90, 50))
    label(d, "ELEMENTARY SCHOOL", -12.0, 56.5, 24, fill=(40, 90, 50))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT, optimize=True)
    print("wrote", os.path.relpath(OUT, ROOT), img.size)


if __name__ == "__main__":
    main()
