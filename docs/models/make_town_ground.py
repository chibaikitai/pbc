"""Generate the town ground: roads and the ground around them.

    python3 -B docs/models/make_town_ground.py

Writes assets/models/town/town_ground.glb. Origin = the street level in front of the
apartment entrance (the town scene sits at y = -14.9 in apartment_1k.tscn). Everything
is flat (a Japanese residential street has white side lines but no raised kerb), so the
player can walk anywhere without steps.

Layout (x along the main road, -z away from the apartment entrance):
  main road   z -16.1 .. -23.1 (7 m), x -80 .. 80
  side roads  x = -36 and x = +36 (5 m wide), z -80 .. 80
  back street z = 40 .. 45 between the side roads; the school ground x -33.3 .. 33.3, z 47 .. 85
"""

import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export, merge, new_image, textured, with_material  # noqa: E402

RNG = np.random.default_rng(3)

MAIN_Z0, MAIN_Z1 = -23.1, -16.1
SIDE_X = (-36.0, 36.0)
SIDE_W = 5.0
BACK_Z0, BACK_Z1 = 40.0, 45.0   # the back street behind the apartment, between the side roads
YARD = (-33.3, 47.0, 33.3, 85.0)  # the primary school's ground (x0, z0, x1, z1), dirt
TRACK = (-11.0, 58.5, 30.0, 14.0)  # running track on the school ground: centre x, z, length, width
EXTENT = 80.0
GROUND_Y = -0.06   # the ground sits under the roads (gap avoids z-fighting far away)
ROAD_Y = 0.0


def speckle(img, amount, spread):
    a = np.asarray(img).astype(np.int16)
    n = RNG.integers(-spread, spread + 1, a.shape[:2])[..., None]
    mask = RNG.random(a.shape[:2])[..., None] < amount
    a = np.clip(a + n * mask, 0, 255).astype(np.uint8)
    return Image.fromarray(a)


def asphalt(size=256):
    img = new_image(size, size, (78, 80, 84))
    img = speckle(img, 0.9, 14).filter(ImageFilter.GaussianBlur(0.6))
    return speckle(img, 0.15, 25)


def main_road_texture():
    """One tile = the 7 m road width (u) x 6 m along the road (v)."""
    w, h = 448, 384               # 64 px per metre
    img = asphalt(512).resize((w, h))
    d = ImageDraw.Draw(img)
    px = w / 7.0
    # White side lines 0.75 m in from each edge (the walking strip, rokutai).
    for x in (0.75, 7.0 - 0.75):
        d.rectangle([x * px - 6, 0, x * px + 6, h], fill=(232, 232, 226))
    # Dashed centre line: 3 m paint, 3 m gap.
    cx = 3.5 * px
    d.rectangle([cx - 6, 0, cx + 6, h / 2], fill=(236, 236, 230))
    return img.filter(ImageFilter.GaussianBlur(0.4))


def side_road_texture():
    """One tile = the 5 m road width (u) x 5 m along the road (v)."""
    w = 320
    img = asphalt(512).resize((w, w))
    d = ImageDraw.Draw(img)
    px = w / 5.0
    for x in (0.6, 5.0 - 0.6):
        d.rectangle([x * px - 5, 0, x * px + 5, w], fill=(232, 232, 226))
    return img.filter(ImageFilter.GaussianBlur(0.4))


def crossing_texture():
    """Plain asphalt for the crossings (no lines)."""
    return asphalt(256)


def yard_texture():
    """The whole school ground in one image (not tiled): packed dirt with a white
    running track (an oval of two lines) and a start line, 10 px per metre."""
    x0, z0, x1, z1 = YARD
    ppm = 10
    w, h = int((x1 - x0) * ppm), int((z1 - z0) * ppm)
    img = new_image(w, h, (150, 128, 98))
    img = speckle(img, 1.0, 14).filter(ImageFilter.GaussianBlur(1.0))
    d = ImageDraw.Draw(img)
    cx, cz, length, width = TRACK

    def px(x, z):
        return ((x - x0) * ppm, (z - z0) * ppm)

    for inset in (0.0, 1.2):
        r = width / 2 - inset
        half = length / 2 - width / 2
        line = (226, 222, 210)
        for sx in (-1, 1):
            # the two bends
            bx = cx + sx * half
            a, b = px(bx - r, cz - r), px(bx + r, cz + r)
            d.arc([a, b], 90 if sx < 0 else 270, 270 if sx < 0 else 450, fill=line, width=3)
        for sz in (-1, 1):
            d.line([px(cx - half, cz + sz * r), px(cx + half, cz + sz * r)], fill=line, width=3)
    d.line([px(cx, cz + width / 2 - 1.2), px(cx, cz + width / 2)], fill=(226, 222, 210), width=3)
    return img.filter(ImageFilter.GaussianBlur(0.6))


def ground_texture():
    """Paved ground between buildings: worn concrete slabs, 2 m per tile."""
    s = 256
    img = new_image(s, s, (128, 126, 120))
    img = speckle(img, 0.8, 10).filter(ImageFilter.GaussianBlur(0.8))
    d = ImageDraw.Draw(img)
    for p in (0, s // 2):
        d.line([(p, 0), (p, s)], fill=(102, 100, 95), width=2)
        d.line([(0, p), (s, p)], fill=(102, 100, 95), width=2)
    return img


def main():
    main_road = []
    crossings = []
    # The main road in pieces so the crossings with the side roads stay line-free.
    xs = [-EXTENT] + [v for x in SIDE_X for v in (x - SIDE_W / 2, x + SIDE_W / 2)] + [EXTENT]
    width = MAIN_Z1 - MAIN_Z0
    zc = (MAIN_Z0 + MAIN_Z1) / 2
    for i in range(0, len(xs) - 1):
        x0, x1 = xs[i], xs[i + 1]
        if i % 2 == 1:
            crossings.append(box((x1 - x0, 0.02, width), ((x0 + x1) / 2, ROAD_Y - 0.01, zc), tile=(4, 4)))
            continue
        # The texture runs along v, so rotate it: build the box with u along z.
        b = box((x1 - x0, 0.02, width), ((x0 + x1) / 2, ROAD_Y - 0.01, zc), tile=(6.0, 7.0))
        uv = b.metadata["uv"]
        # Top face is vertices 16..19 (see town_common._FACES): u along x, v along z.
        # Swap so u runs across the road (z) and v along it (x), starting at the edge.
        top = slice(16, 20)
        verts = b.vertices[top]
        uv[top, 0] = (verts[:, 2] - MAIN_Z0) / 7.0
        uv[top, 1] = verts[:, 0] / 6.0
        main_road.append(b)

    side_roads = []
    for x in SIDE_X:
        crossings.append(box((SIDE_W, 0.02, BACK_Z1 - BACK_Z0), (x, ROAD_Y - 0.01, (BACK_Z0 + BACK_Z1) / 2), tile=(4, 4)))
        for z0, z1 in ((-EXTENT, MAIN_Z0), (MAIN_Z1, BACK_Z0), (BACK_Z1, EXTENT)):
            b = box((SIDE_W, 0.02, z1 - z0), (x, ROAD_Y - 0.01, (z0 + z1) / 2), tile=(SIDE_W, 5.0))
            uv = b.metadata["uv"]
            top = slice(16, 20)
            verts = b.vertices[top]
            uv[top, 0] = (verts[:, 0] - (x - SIDE_W / 2)) / SIDE_W
            uv[top, 1] = verts[:, 2] / 5.0
            side_roads.append(b)

    # The back street (same 5 m road as the side roads, running along X).
    x0, x1 = SIDE_X[0] + SIDE_W / 2, SIDE_X[1] - SIDE_W / 2
    back = box((x1 - x0, 0.02, BACK_Z1 - BACK_Z0), (0, ROAD_Y - 0.01, (BACK_Z0 + BACK_Z1) / 2), tile=(SIDE_W, 5.0))
    uv = back.metadata["uv"]
    top = slice(16, 20)
    verts = back.vertices[top]
    uv[top, 0] = (verts[:, 2] - BACK_Z0) / SIDE_W
    uv[top, 1] = verts[:, 0] / 5.0
    side_roads.append(back)

    yx0, yz0, yx1, yz1 = YARD
    yard = box((yx1 - yx0, 0.02, yz1 - yz0), ((yx0 + yx1) / 2, -0.04, (yz0 + yz1) / 2))
    uv = yard.metadata["uv"]
    verts = yard.vertices[top]
    uv[top, 0] = (verts[:, 0] - yx0) / (yx1 - yx0)
    uv[top, 1] = (verts[:, 2] - yz0) / (yz1 - yz0)

    ground = box((2 * EXTENT, 0.02, 2 * EXTENT), (0, GROUND_Y - 0.01, 0), tile=(2.0, 2.0))

    parts = [
        ("MainRoad", with_material(merge(main_road), textured("MainRoad", main_road_texture(), rough=0.95))),
        ("SideRoads", with_material(merge(side_roads), textured("SideRoad", side_road_texture(), rough=0.95))),
        ("Crossings", with_material(merge(crossings), textured("Crossing", crossing_texture(), rough=0.95))),
        ("SchoolYard", with_material(yard, textured("SchoolYard", yard_texture(), rough=1.0))),
        ("Ground", with_material(ground, textured("Ground", ground_texture(), rough=0.95))),
    ]
    export(parts, "town_ground")


if __name__ == "__main__":
    main()
