"""Town models: the "1019" convenience store and street props.

    python3 -B docs/models/make_town_store.py

Writes assets/models/town/{convenience_store,street_lamp,utility_pole,vending_machine}.glb.
Branding of "1019" is original: deep teal band, warm yellow stripe, white lettering.
"""

import math
import os
import random
import sys

import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export, merge, new_image, plain, srgb, textured, with_material  # noqa: E402

TEAL = (0, 104, 112)
TEAL_DARK = (0, 70, 78)
YELLOW = (255, 196, 48)
WHITE = (255, 255, 255)

FONT_PATHS = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
]


def font(size):
    for p in FONT_PATHS:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return None


# Block digits used only when no font is installed (5 x 7 grid).
_DIGITS = {
    "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
}


def draw_text(img, text, box_xywh, colour, size):
    """Draw text centred in box (x, y, w, h)."""
    d = ImageDraw.Draw(img)
    x, y, w, h = box_xywh
    f = font(size)
    if f is not None:
        l, t, r, b = d.textbbox((0, 0), text, font=f)
        d.text((x + (w - (r - l)) / 2 - l, y + (h - (b - t)) / 2 - t), text, font=f, fill=colour)
        return
    cell = size / 7
    tw = len(text) * 6 * cell
    ox, oy = x + (w - tw) / 2, y + (h - size) / 2
    for i, ch in enumerate(text):
        for row, bits in enumerate(_DIGITS.get(ch, _DIGITS["0"])):
            for col, bit in enumerate(bits):
                if bit == "1":
                    px = ox + (i * 6 + col) * cell
                    py = oy + row * cell
                    d.rectangle([px, py, px + cell, py + cell], fill=colour)


def logo(img, rect, size):
    """The 1019 mark: white digits with a small yellow dot after them."""
    draw_text(img, "1019", rect, WHITE, size)


def lit(name, image, strength=0.3, rough=0.4):
    """Textured material with a subtle glow of the same texture (looks lit)."""
    m = textured(name, image, rough=rough)
    m.emissiveTexture = image.convert("RGB")
    m.emissiveFactor = [strength] * 3
    return m


def glow(name, image, emission, strength=1.0, rough=0.4):
    """Textured material with its own emission image (black = no glow)."""
    m = textured(name, image, rough=rough)
    m.emissiveTexture = emission.convert("RGB")
    m.emissiveFactor = [strength] * 3
    return m


def uv_to(mesh, u, v):
    """Pin every UV of a mesh to one texel (a flat colour taken from an atlas)."""
    mesh.metadata["uv"] = np.tile([u, v], (len(mesh.vertices), 1)).astype(float)
    return mesh


def cyl(r0, r1, h, center=(0, 0, 0), n=8, caps=True, tile=(1.0, 1.0)):
    """Tapered cylinder along Y with UVs (u around, v up), smooth sides, flat caps.

    center is the middle of the bottom face."""
    cx, cy, cz = center
    verts, uvs, faces = [], [], []
    circ = 2 * math.pi * max(r0, r1)
    for i in range(n + 1):
        a = 2 * math.pi * i / n
        for r, y in ((r0, 0.0), (r1, h)):
            verts.append((cx + r * math.sin(a), cy + y, cz + r * math.cos(a)))
            uvs.append((circ * i / n / tile[0], y / tile[1]))
    for i in range(n):
        a, b, c, d = 2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1
        faces += [(a, b, c), (a, c, d)]
    if caps:
        for r, y, up in ((r1, h, True), (r0, 0.0, False)):
            if r <= 0:
                continue
            base = len(verts)
            verts.append((cx, cy + y, cz))
            uvs.append((0.5, 0.5))
            for i in range(n):
                a = 2 * math.pi * i / n
                verts.append((cx + r * math.sin(a), cy + y, cz + r * math.cos(a)))
                uvs.append((0.5 + 0.5 * math.sin(a), 0.5 + 0.5 * math.cos(a)))
            for i in range(n):
                p, q = base + 1 + i, base + 1 + (i + 1) % n
                faces.append((base, p, q) if up else (base, q, p))
    m = trimesh.Trimesh(np.array(verts, float), np.array(faces), process=False)
    m.metadata["uv"] = np.array(uvs, float)
    return m


def solid(name, colour, meshes, metal=0.0, rough=0.7):
    return (name, with_material(merge(meshes), plain(name, colour, metal, rough)))


# ---------------------------------------------------------------- textures


def tex_interior():
    """Shop window: what you see through the glass, 14 m x 2.8 m (y 0.25..3.05)."""
    W, H = 1024, 208
    pxm_x, pxm_y = W / 14.0, H / 2.8
    img = new_image(W, H, (236, 238, 236))
    d = ImageDraw.Draw(img)
    rnd = random.Random(1019)

    def Y(m):  # height above the window bottom (m) -> pixel row
        return int(H - m * pxm_y)

    # Ceiling with light panels.
    d.rectangle([0, 0, W, Y(2.2)], fill=(244, 246, 248))
    for x in range(10, W, 64):
        d.rectangle([x, 6, x + 44, 14], fill=(255, 255, 255), outline=(220, 228, 236))
        d.rectangle([x + 6, 24, x + 38, 30], fill=(255, 255, 255), outline=(225, 230, 236))
    # Back wall band and refrigerated drinks case on the right.
    d.rectangle([0, Y(2.2), W, Y(1.95)], fill=TEAL)
    d.rectangle([0, Y(1.95) + 1, W, Y(1.88)], fill=YELLOW)
    # Shelves of goods.
    for row in range(4):
        y0 = Y(1.85 - row * 0.32)
        y1 = Y(1.85 - (row + 1) * 0.32) - 4
        x = 0
        while x < W:
            w = rnd.randint(4, 9)
            hgt = rnd.randint(int((y1 - y0) * 0.55), int(y1 - y0))
            col = rnd.choice([(230, 60, 60), (255, 170, 40), (250, 220, 60), (70, 170, 80),
                              (60, 120, 220), (240, 240, 240), (200, 80, 160), (255, 120, 90),
                              (120, 200, 230), (150, 90, 50)])
            d.rectangle([x, y1 - hgt, x + w - 1, y1], fill=col)
            x += w + 1
        d.rectangle([0, y1, W, y1 + 3], fill=(170, 176, 180))
    # Drinks fridge (right-hand back wall) with glass doors.
    fx0 = int(10.2 * pxm_x)
    d.rectangle([fx0, Y(2.2), W, Y(0.55)], fill=(210, 226, 236))
    for x in range(fx0, W, 36):
        d.rectangle([x, Y(2.15), x + 34, Y(0.6)], outline=(150, 160, 170), width=2)
        for yy in np.linspace(Y(2.05), Y(0.75), 5):
            yy = int(yy)
            for bx in range(x + 4, x + 30, 5):
                d.rectangle([bx, yy - 12, bx + 3, yy], fill=rnd.choice(
                    [(230, 60, 60), (60, 140, 230), (250, 220, 60), (90, 190, 90), (240, 240, 240)]))
            d.line([x + 2, yy + 1, x + 32, yy + 1], fill=(170, 178, 186))
    # Floor.
    d.rectangle([0, Y(0.55), W, H], fill=(214, 216, 214))
    # Door (x = 3.1 .. 4.9 m in the model -> 10.1 .. 11.9 m across the window).
    dx0, dx1 = int(10.1 * pxm_x), int(11.9 * pxm_x)
    d.rectangle([dx0, Y(2.2), dx1, H], fill=(226, 230, 228))
    d.rectangle([dx0, Y(0.5), dx1, H], fill=(205, 208, 206))
    d.rectangle([dx0 + 20, Y(1.9), dx1 - 20, Y(0.6)], fill=(250, 220, 80))  # display stand
    d.rectangle([dx0 + 24, Y(1.6), dx1 - 24, Y(0.9)], fill=(230, 80, 70))
    d.rectangle([dx0, Y(2.25), dx1, H], outline=(90, 96, 100), width=3)
    mid = (dx0 + dx1) // 2
    d.line([mid, Y(2.25), mid, H], fill=(90, 96, 100), width=3)
    d.rectangle([mid - 8, Y(1.15), mid - 5, Y(0.8)], fill=(120, 126, 130))
    d.rectangle([mid + 5, Y(1.15), mid + 8, Y(0.8)], fill=(120, 126, 130))
    # Magazine rack along the window (left of the door).
    mx1 = int(9.7 * pxm_x)
    d.rectangle([4, Y(1.0), mx1, H], fill=(190, 196, 200))
    x = 8
    while x < mx1 - 14:
        for tier, (ya, yb) in enumerate(((0.95, 0.62), (0.58, 0.25))):
            col = rnd.choice([(250, 90, 110), (80, 170, 240), (255, 210, 60), (120, 210, 120),
                              (250, 250, 250), (240, 140, 60), (180, 120, 230)])
            d.rectangle([x, Y(ya), x + 11, Y(yb)], fill=col)
            d.rectangle([x + 2, Y(ya) + 3, x + 9, Y(ya) + 7], fill=(40, 40, 40) if tier else WHITE)
        x += 14
    # Teal safety band on the glass and a soft reflection.
    d.rectangle([0, Y(1.25), W, Y(1.18)], fill=TEAL)
    d.rectangle([dx0, Y(1.27), dx1, Y(1.16)], fill=YELLOW)
    over = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    for x in range(-200, W, 260):
        od.polygon([(x, H), (x + 60, H), (x + 60 + H, 0), (x + H, 0)], fill=(255, 255, 255, 28))
    img = Image.alpha_composite(img.convert("RGBA"), over).convert("RGB")
    return img


def tex_sign_band(w_m, h_m, W=1024):
    H = int(round(W * h_m / w_m))
    img = new_image(W, H, TEAL)
    d = ImageDraw.Draw(img)
    d.rectangle([0, H - int(H * 0.2), W, H], fill=YELLOW)
    d.rectangle([0, 0, W, int(H * 0.06)], fill=TEAL_DARK)
    # Logo in the centre, with a yellow badge behind the left of it.
    logo(img, (0, 0, W, int(H * 0.8)), int(H * 0.68))
    # Small "OPEN 24H" tags at both ends.
    for x in (int(W * 0.06), int(W * 0.84)):
        d.rounded_rectangle([x, int(H * 0.22), x + int(W * 0.1), int(H * 0.58)], radius=6, fill=YELLOW)
        draw_text(img, "24H", (x, int(H * 0.22), int(W * 0.1), int(H * 0.36)), TEAL_DARK, int(H * 0.28))
    return img


def tex_square_sign(W=256):
    img = new_image(W, W, WHITE)
    d = ImageDraw.Draw(img)
    m = int(W * 0.05)
    d.rectangle([m, m, W - m, W - m], fill=TEAL)
    d.rectangle([m, int(W * 0.66), W - m, int(W * 0.76)], fill=YELLOW)
    logo(img, (m, m, W - 2 * m, int(W * 0.6)), int(W * 0.3))
    draw_text(img, "OPEN 24H", (m, int(W * 0.78), W - 2 * m, int(W * 0.15)), WHITE, int(W * 0.1))
    return img


def tex_wall():
    """One wall panel: 1.2 m wide, 4.2 m high (full wall height)."""
    W, H = 64, 224
    img = new_image(W, H, (238, 236, 230))
    d = ImageDraw.Draw(img)
    d.line([0, 0, 0, H], fill=(214, 212, 206), width=2)
    d.rectangle([0, int(H * 0.04), W, int(H * 0.08)], fill=YELLOW)
    d.rectangle([0, int(H * 0.92), W, H], fill=TEAL_DARK)
    return img


def tex_lot():
    """Parking lot, 14 m x 7 m, image bottom = shop side (z = 1.5)."""
    W, H = 512, 256
    pxm = W / 14.0
    rnd = np.random.RandomState(7)
    base = 72 + rnd.randint(-6, 7, (H // 2, W // 2)).astype(np.uint8)
    a = np.kron(base, np.ones((2, 2), np.uint8))
    img = Image.fromarray(np.stack([a, a, a + 2], -1).astype(np.uint8))
    d = ImageDraw.Draw(img)

    def Y(z):  # metres from the shop front -> row
        return int(H - z * pxm)
    # Walkway apron in front of the shop.
    d.rectangle([0, Y(1.2), W, H], fill=(168, 166, 160))
    d.line([0, Y(1.2), W, Y(1.2)], fill=(230, 230, 225), width=3)
    # Five bays, 2.5 m wide, 5 m long, from x = -6.25.
    for i in range(6):
        x = int((0.75 + i * 2.5) * pxm)
        d.line([x, Y(1.3), x, Y(6.2)], fill=(240, 240, 236), width=4)
    d.line([int(0.75 * pxm), Y(6.2), int(13.25 * pxm), Y(6.2)], fill=(240, 240, 236), width=3)
    # Night: light from the shop spills onto the apron and the front of the lot.
    yy, xx = np.mgrid[0:H, 0:W]
    z = (H - yy) / pxm                                  # metres from the shop front
    x = xx / pxm
    fall = np.exp(-z / 2.2) * np.clip(np.minimum(x - 0.3, 13.7 - x) / 1.2, 0, 1)
    tint = np.array([1.0, 1.0, 0.95])
    em = np.array(img, float) * (fall[..., None] * 0.9) * tint + fall[..., None] * np.array([28, 30, 30])
    em[-4:] = 0     # the texture repeats: keep the bright apron from bleeding onto the far edge
    return img, Image.fromarray(np.clip(em, 0, 255).astype(np.uint8))


def tex_vending():
    """Vending machine front panel, 1.0 m x 1.85 m."""
    W, H = 128, 236
    img = new_image(W, H, (245, 247, 250))
    d = ImageDraw.Draw(img)
    rnd = random.Random(3)
    d.rectangle([0, 0, W, 22], fill=(30, 90, 190))
    d.rectangle([0, 22, W, 26], fill=(250, 250, 250))
    # Display window with 4 rows of drinks.
    d.rectangle([8, 30, 92, 150], fill=(200, 222, 240))
    for r in range(4):
        y = 34 + r * 29
        for c in range(6):
            x = 11 + c * 13.5
            col = rnd.choice([(220, 50, 50), (40, 120, 220), (250, 200, 40), (60, 170, 80),
                              (240, 240, 240), (120, 70, 40), (250, 130, 40)])
            d.rounded_rectangle([x, y, x + 9, y + 19], radius=3, fill=col)
            d.rectangle([x + 1, y + 21, x + 8, y + 24], fill=(60, 60, 60))
            d.rectangle([x + 3, y + 25, x + 6, y + 26], fill=(80, 200, 255))
    # Side controls: coin slot, note slot, small screen.
    d.rectangle([98, 34, 122, 46], fill=(40, 60, 80))
    d.rectangle([100, 56, 120, 60], fill=(60, 60, 60))
    d.rectangle([104, 70, 116, 84], fill=(160, 165, 170))
    d.rectangle([98, 96, 122, 120], fill=(30, 90, 190))
    # Lower blue panel and pickup slot.
    d.rectangle([0, 158, W, H], fill=(30, 90, 190))
    d.rectangle([14, 176, 90, 204], fill=(25, 30, 40))
    d.rectangle([98, 176, 120, 194], fill=(20, 25, 30))
    d.rectangle([0, 226, W, H], fill=(40, 44, 50))
    # Night glow: the drinks display, header and buttons are lit, the rest stays dark.
    e = Image.new("RGB", (W, H), (0, 0, 0))
    a = np.array(img, float)
    em = np.zeros_like(a)
    em[0:158] = a[0:158] * 0.8                       # the whole upper front is backlit
    em[0:27] = a[0:27]                               # header
    em[30:151, 8:93] = a[30:151, 8:93]               # display window with drinks
    em[34:47, 98:123] = a[34:47, 98:123] * 0.6       # small screen
    em[96:121, 98:123] = a[96:121, 98:123] * 0.8     # side panel
    em[158:226] = a[158:226] * 0.3                  # lower panel, dim
    em[176:205, 14:91] = 0                           # pickup slot
    em[176:195, 98:121] = 0
    btn = (a[..., 0] < 100) & (a[..., 1] > 180) & (a[..., 2] > 240)   # selection buttons
    em[btn] = (150, 230, 255)
    e = Image.fromarray(np.clip(em, 0, 255).astype(np.uint8))
    return img, e


def tex_guard():
    """Yellow-black diagonal stripes for the pole guard sleeve."""
    W = 64
    img = new_image(W, W, YELLOW[:2] + (0,))
    img = new_image(W, W, (250, 205, 20))
    d = ImageDraw.Draw(img)
    for k in range(-2, 3):
        o = k * W // 2
        d.polygon([(o, W), (o + W // 4, W), (o + W // 4 + W, 0), (o + W, 0)], fill=(25, 25, 25))
    return img


# ---------------------------------------------------------------- models


def convenience_store():
    BW, BD, BH = 14.0, 10.0, 4.2      # building body
    ZF = 1.5                           # shop front (z); building from -8.5 to 1.5
    ZB = ZF - BD
    parts = []

    # Walls (white panels with yellow top stripe and teal skirt).
    wall = [box((BW, BH, BD), (0, BH / 2, ZF - BD / 2), tile=(1.2, BH))]
    # Parapet.
    pt = 0.2
    py = BH + 0.15
    wall += [box((BW, 0.3, pt), (0, py, ZF - pt / 2), tile=(1.2, BH)),
             box((BW, 0.3, pt), (0, py, ZB + pt / 2), tile=(1.2, BH)),
             box((pt, 0.3, BD), (-BW / 2 + pt / 2, py, ZF - BD / 2), tile=(1.2, BH)),
             box((pt, 0.3, BD), (BW / 2 - pt / 2, py, ZF - BD / 2), tile=(1.2, BH))]
    parts.append(("walls", with_material(merge(wall), textured("store_wall", tex_wall()))))
    # Roof membrane and roof units.
    parts.append(solid("store_roof", (0.55, 0.57, 0.58), [
        box((BW - 0.4, 0.04, BD - 0.4), (0, BH + 0.02, ZF - BD / 2))]))
    parts.append(solid("store_units", (0.78, 0.79, 0.78), [
        box((1.6, 0.9, 1.0), (-3.5, BH + 0.45, -5.0)),
        box((1.6, 0.9, 1.0), (-1.4, BH + 0.45, -5.0)),
        box((2.4, 0.6, 1.2), (3.5, BH + 0.3, -6.5))]))

    # Shop window (interior seen through glass), y 0.25..3.05, x -6.7..6.7 -> 14 m texture
    # wide spans -7..7 so the door sits at x 3.1..4.9.
    gy0, gy1 = 0.25, 3.05
    glass = box((BW - 0.02, gy1 - gy0, 0.04), (0, (gy0 + gy1) / 2, ZF + 0.02), tile=(BW - 0.02, gy1 - gy0))
    parts.append(("shop_window", with_material(glass, lit("store_interior", tex_interior(), 0.95, 0.15))))

    # Window frame: mullions, transom, door frame, sill.
    fz = ZF + 0.07
    frame = [box((BW, 0.12, 0.1), (0, gy0 - 0.06 + 0.06, fz)),
             box((BW, 0.12, 0.1), (0, gy1, fz)),
             box((10.1, 0.08, 0.1), (-1.95, 2.45, fz)),
             box((2.1, 0.08, 0.1), (5.95, 2.45, fz))]
    for x in (-6.95, -4.9, -2.85, -0.8, 1.25, 3.1, 4.9, 6.95):
        frame.append(box((0.1, gy1 - gy0, 0.1), (x, (gy0 + gy1) / 2, fz)))
    frame.append(box((1.8, 0.08, 0.1), (4.0, 2.33, fz)))   # door head
    frame.append(box((0.9, 0.12, 0.16), (4.0, 2.55, fz + 0.04)))  # door sensor housing
    parts.append(solid("store_frame", (0.34, 0.36, 0.38), frame, metal=0.6, rough=0.4))

    # Sign band across the front (teal box + printed face).
    band_y0, band_y1 = 3.12, 4.42
    bh = band_y1 - band_y0
    parts.append(solid("store_band", (TEAL[0] / 255, TEAL[1] / 255, TEAL[2] / 255), [
        box((BW + 0.2, bh, 0.5), (0, (band_y0 + band_y1) / 2, ZF + 0.2)),
        # Little eave under the band.
        box((BW + 0.2, 0.08, 0.9), (0, band_y0 - 0.04, ZF + 0.4))]))
    face = box((BW + 0.2, bh, 0.02), (0, (band_y0 + band_y1) / 2, ZF + 0.46), tile=(BW + 0.2, bh))
    parts.append(("sign_band", with_material(face, lit("store_sign", tex_sign_band(BW + 0.2, bh), 1.0, 0.3))))

    # Side sign on the right (+X) wall, and the pole sign at the front-left of the lot.
    sq = tex_square_sign()
    sign_mat = lit("store_logo", sq, 1.0, 0.3)
    side = box((0.12, 1.6, 1.6), (BW / 2 + 0.06, 3.1, -1.2), tile=(1.6, 1.6))
    px, pz = -6.4, 7.9
    pole_faces = [box((1.8, 1.8, 0.02), (px, 5.1, pz + s * 0.17), tile=(1.8, 1.8)) for s in (1, -1)]
    # Night: a lit downlight strip under the little eave over the glass front, a 1019
    # label on the ice chest and the kiosk screen. They share the logo material (the strip
    # samples the sign's white border, so it glows white): no extra draw call.
    strip = [uv_to(box((BW - 0.2, 0.02, 0.1), (0, band_y0 - 0.09, ZF + 0.62)), 0.02, 0.5),
             uv_to(box((BW - 0.2, 0.02, 0.06), (0, band_y0 - 0.09, ZF + 0.2)), 0.02, 0.5)]
    label = box((0.5, 0.5, 0.02), (5.75, 0.5, ZF + 0.76), tile=(0.5, 0.5))
    bin_labels = [box((0.3, 0.3, 0.02), (1.85 + i * 0.6, 0.72, ZF + 0.61), tile=(0.3, 0.3)) for i in range(3)]
    screen = box((0.5, 0.45, 0.02), (-6.2, 1.25, ZF + 0.6), tile=(0.5, 0.45))
    parts.append(("logo_signs", with_material(merge([side] + pole_faces + strip + [label, screen] + bin_labels), sign_mat)))
    parts.append(solid("pole", (0.62, 0.64, 0.66), [
        box((0.28, 4.2, 0.28), (px, 2.1, pz)),
        box((1.9, 0.12, 0.46), (px, 6.06, pz)),
        box((0.6, 0.3, 0.6), (px, 0.15, pz))], metal=0.5, rough=0.5))
    parts.append(solid("pole_sign_body", (TEAL[0] / 255, TEAL[1] / 255, TEAL[2] / 255), [
        box((1.84, 1.84, 0.32), (px, 5.1, pz))]))

    # Parking lot: 14 x 7 m from the shop front.
    lot = box((BW, 0.04, 7.0), (0, 0.02, ZF + 3.5), tile=(BW, 7.0))
    # Plan-view UVs on every face, so the thin edges take the colour of the lot beside
    # them (the street-side edge stays dark at night instead of a bright line).
    lot.metadata["uv"] = np.c_[(lot.vertices[:, 0] + BW / 2) / BW, (lot.vertices[:, 2] - ZF) / 7.0]
    parts.append(("parking_lot", with_material(lot, glow("store_lot", *tex_lot(), 1.0, 0.95))))
    stops = [box((1.6, 0.12, 0.18), (-5.0 + i * 2.5, 0.1, ZF + 1.9)) for i in range(5)]
    parts.append(solid("wheel_stops", (0.78, 0.77, 0.74), stops))

    # By the door (x 3.1..4.9): bins on the left of it, ice chest and ATM-like kiosk to the right.
    parts.append(solid("bins", (0.85, 0.86, 0.86), [
        box((0.55, 0.95, 0.5), (1.85 + i * 0.6, 0.515, ZF + 0.35)) for i in range(3)]))
    lids = [(0.15, 0.55, 0.85), (0.95, 0.78, 0.2), (0.25, 0.6, 0.3)]
    for i, c in enumerate(lids):
        parts.append(solid("bin_lid_%d" % i, c, [box((0.57, 0.1, 0.52), (1.85 + i * 0.6, 1.04, ZF + 0.35))]))
    parts.append(solid("ice_chest", (0.95, 0.96, 0.97), [box((1.3, 0.9, 0.7), (5.75, 0.49, ZF + 0.4))]))
    parts.append(solid("ice_lid", (0.2, 0.5, 0.85), [box((1.32, 0.12, 0.72), (5.75, 0.98, ZF + 0.4))]))
    parts.append(solid("kiosk", (0.45, 0.48, 0.52), [box((0.7, 1.6, 0.55), (-6.2, 0.82, ZF + 0.32))],
                       metal=0.4, rough=0.5))
    # Door mat.
    parts.append(solid("door_mat", (0.2, 0.22, 0.24), [box((1.8, 0.02, 1.0), (4.0, 0.05, ZF + 0.5))]))
    return parts


def street_lamp():
    grey = (0.6, 0.62, 0.63)
    pole = [cyl(0.09, 0.07, 6.0, (0, 0, 0), n=8),
            cyl(0.14, 0.14, 0.5, (0, 0, 0), n=8, caps=False),
            box((0.1, 0.1, 1.3), (0, 5.85, 0.6))]
    # Tilted arm end and head.
    head = box((0.3, 0.12, 0.7), (0, 5.85, 1.45))
    lens = box((0.24, 0.02, 0.6), (0, 5.78, 1.45))
    lens_mat = plain("lamp_lens", (0.95, 0.96, 0.92), 0.0, 0.2)
    lens_mat.emissiveFactor = [1.0, 1.0, 0.96]       # LED: bright white at night
    return [("pole", with_material(merge(pole), plain("lamp_pole", grey, 0.6, 0.4))),
            ("head", with_material(head, plain("lamp_head", (0.5, 0.52, 0.54), 0.5, 0.4))),
            ("lens", with_material(lens, lens_mat))]


def utility_pole():
    concrete = (0.68, 0.67, 0.64)
    pole = [cyl(0.19, 0.12, 10.0, (0, 0, 0), n=10, tile=(1.0, 1.0))]
    arms = [box((1.9, 0.1, 0.1), (0, 9.5, 0.15)), box((1.5, 0.1, 0.1), (0, 8.8, 0.15)),
            box((0.12, 0.6, 0.1), (0, 6.9, -0.22))]       # transformer bracket
    steps = [box((0.25, 0.04, 0.04), (0.13 if i % 2 else -0.13, 2.6 + i * 0.45, 0)) for i in range(10)]
    ins = []
    for y, xs in ((9.55, (-0.85, -0.3, 0.3, 0.85)), (8.85, (-0.65, 0.65))):
        for x in xs:
            ins.append(cyl(0.05, 0.035, 0.18, (x, y, 0.15), n=6))
    trans = [cyl(0.3, 0.3, 0.95, (0, 6.5, -0.55), n=10), cyl(0.32, 0.2, 0.1, (0, 7.45, -0.55), n=10)]
    guard = cyl(0.23, 0.23, 1.8, (0, 0, 0), n=10, caps=False, tile=(0.5, 0.5))
    return [("pole", with_material(merge(pole), plain("upole_concrete", concrete, 0.0, 0.9))),
            ("arms", with_material(merge(arms + steps), plain("upole_steel", (0.4, 0.41, 0.42), 0.6, 0.5))),
            ("insulators", with_material(merge(ins), plain("upole_insulator", (0.85, 0.85, 0.82), 0.0, 0.3))),
            ("transformer", with_material(merge(trans), plain("upole_transformer", (0.58, 0.62, 0.62), 0.4, 0.5))),
            ("guard", with_material(guard, textured("upole_guard", tex_guard(), rough=0.6)))]


def vending_machine():
    W, D, H = 1.0, 0.8, 1.85
    body = box((W, H - 0.05, D - 0.04), (0, 0.05 + (H - 0.05) / 2, -0.02))
    base = box((W - 0.04, 0.05, D - 0.1), (0, 0.025, -0.02))
    top = box((W + 0.02, 0.04, D - 0.02), (0, H - 0.02, -0.02))
    front = box((W - 0.02, H - 0.1, 0.04), (0, 0.05 + (H - 0.1) / 2, D / 2 - 0.02), tile=(W - 0.02, H - 0.1))
    return [("body", with_material(merge([body, top]), plain("vend_body", (0.92, 0.94, 0.96), 0.2, 0.4))),
            ("base", with_material(base, plain("vend_base", (0.15, 0.16, 0.18)))),
            ("front", with_material(front, glow("vend_front", *tex_vending(), 1.0, 0.3)))]


if __name__ == "__main__":
    export(convenience_store(), "convenience_store")
    export(street_lamp(), "street_lamp")
    export(utility_pole(), "utility_pole")
    export(vending_machine(), "vending_machine")
