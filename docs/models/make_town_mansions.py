"""Generate the town's apartment buildings ("mansions").

    pip install numpy trimesh pillow pygltflib
    python3 -B docs/models/make_town_mansions.py

Writes (assets/models/town/):
  mansion_tall.glb  - 12 floors, 18 x 12 m, white / light grey tile, frosted glass rails
  mansion_mid_a.glb - 8 floors, 20 x 11 m, warm beige tile
  mansion_mid_b.glb - 7 floors, 16 x 12 m, brown brick-style tile, set-back top floor
  mansion_low.glb   - 5 floors, 22 x 10 m, light grey, open corridors on the back
  skyline_a..d.glb  - far backdrop blocks (night skyline), see skylines()

Night look: the facade materials carry an emissive texture (lit windows, corridor lights);
lobby glass, lamps and the red aircraft lights share one small glow atlas material.

Every building: front (+Z) has a balcony on every upper floor (slab + railing panels +
unit dividers, framed by end walls), sliding windows drawn in the front texture, a stone
ground floor with a glass entrance and canopy at the front centre, a roof parapet,
an elevator machine room and a water tank. Sides are tile with small windows; the back is
the corridor side (bands, doors, small windows). Footprints include the balconies.
"""

import os
import sys

import numpy as np
import trimesh
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from town_common import box, export, merge, new_image, plain, with_material  # noqa: E402

TEX = 256


# ---------------------------------------------------------------- textures --

def _tile_noise(img, rng, tile_px, grout, amount=6):
    """Draw a tile grid with slight per-tile shade changes."""
    d = ImageDraw.Draw(img)
    w, h = img.size
    tw, th = tile_px
    for y in range(0, h, th):
        off = (tw // 2) if (y // th) % 2 else 0
        for x in range(-off, w, tw):
            dv = int(rng.integers(-amount, amount + 1))
            c = img.getpixel((min(max(x + 2, 0), w - 1), min(y + 1, h - 1)))
            d.rectangle([x, y, x + tw - 1, y + th - 1], fill=tuple(max(0, min(255, v + dv)) for v in c))
    for y in range(0, h, th):
        d.line([0, y, w, y], fill=grout)
        off = (tw // 2) if (y // th) % 2 else 0
        for x in range(-off, w, tw):
            d.line([x, y, x, y + th], fill=grout)


def _glass(d, x0, y0, x1, y1, tint=(0, 0, 0)):
    """Dark blue-grey glass with a soft lighter sky reflection toward the top."""
    for y in range(y0, y1 + 1):
        t = (y - y0) / max(1, y1 - y0)          # 0 top -> 1 bottom
        k = (1 - t) ** 1.6
        c = (int(52 + 70 * k), int(64 + 76 * k), int(78 + 82 * k))
        c = tuple(max(0, min(255, a + b)) for a, b in zip(c, tint))
        d.line([x0, y, x1, y], fill=c)
    # diagonal reflection streak
    for i in range(6):
        xs = x0 + (x1 - x0) * (0.15 + 0.08 * i / 6)
        d.line([xs, y0, xs + (y1 - y0) * 0.35, y1], fill=(120, 136, 152))


# Night lighting: every facade texture is drawn twice, as a base colour (daytime colours,
# still seen under moonlight) and as an emissive image that is black except for the lit
# windows, corridor lights and lamps. One texture covers CELLS_X bays x CELLS_Y floors with
# a random lit pattern, so the pattern only repeats every CELLS_Y floors (cells are drawn
# at TEX x TEX, then the sheet is scaled to the output size, so cells may end up non-square).
CELLS_X, CELLS_Y = 4, 8
WARM = [(255, 200, 130), (255, 186, 112), (250, 210, 150), (255, 196, 140)]
COOL = [(220, 230, 255), (232, 238, 250)]


def _light_colour(rng):
    c = COOL[int(rng.integers(0, len(COOL)))] if rng.random() < 0.25 else WARM[int(rng.integers(0, len(WARM)))]
    k = float(rng.uniform(0.7, 1.0))
    return tuple(int(v * k) for v in c)


def _scale(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def _lit_window(e, b, x0, y0, x1, y1, rng, big=True):
    """Draw a lit window into the emissive image e (and a warm tint into the base b).

    Styles: curtains open at the sides, curtains closed (soft glow), lace curtain,
    or blinds. A dark furniture silhouette sometimes sits at the bottom."""
    col = _light_colour(rng)
    style = ["open", "open", "closed", "lace", "blind"][int(rng.integers(0, 5))]
    h = max(1, y1 - y0)
    for y in range(y0, y1 + 1):
        t = (y - y0) / h
        k = 1.0 - 0.35 * t                     # ceiling light: brighter at the top
        if style == "closed":
            k *= 0.45
        elif style == "lace":
            k *= 0.7
        e.line([x0, y, x1, y], fill=_scale(col, k))
        b.line([x0, y, x1, y], fill=_scale(col, 0.55 * k + 0.25))
    w = x1 - x0
    if style == "blind":
        for y in range(y0 + 3, y1, 7):
            e.line([x0, y, x1, y], fill=_scale(col, 0.35))
    fold = 9 if big else 5
    if style in ("closed", "lace"):
        for x in range(x0 + fold // 2, x1, fold):
            e.line([x, y0, x, y1], fill=_scale(col, 0.32 if style == "closed" else 0.5))
    if style == "open":
        cw = int(w * rng.uniform(0.14, 0.26))
        for (a, z) in ((x0, x0 + cw), (x1 - cw, x1)):
            e.rectangle([a, y0, z, y1], fill=_scale(col, 0.42))
            for x in range(a + 2, z, fold):
                e.line([x, y0, x, y1], fill=_scale(col, 0.3))
        if big and rng.random() < 0.6:          # sofa / shelf silhouette
            sx = int(x0 + w * rng.uniform(0.25, 0.5))
            sw = int(w * rng.uniform(0.18, 0.35))
            sh = int(h * rng.uniform(0.12, 0.3))
            e.rectangle([sx, y1 - sh, sx + sw, y1], fill=_scale(col, 0.12))
        if big and rng.random() < 0.3:          # hanging lamp
            lx = int(x0 + w * rng.uniform(0.35, 0.65))
            e.line([lx, y0, lx, y0 + 18], fill=_scale(col, 0.5))
            e.ellipse([lx - 9, y0 + 16, lx + 9, y0 + 28], fill=(255, 240, 210))


def front_cell(wall, grout, rng, lit, frame=(200, 202, 205)):
    """One bay x one floor seen from the balcony: tall sliding windows to the floor."""
    img = new_image(TEX, TEX, wall)
    emi = new_image(TEX, TEX, (0, 0, 0))
    _tile_noise(img, rng, (32, 16), grout, 4)
    d = ImageDraw.Draw(img)
    de = ImageDraw.Draw(emi)
    d.rectangle([0, 0, TEX, 18], fill=tuple(min(255, c + 12) for c in wall))
    d.line([0, 18, TEX, 18], fill=grout)
    x0, x1, y0, y1 = 22, TEX - 22, 34, TEX - 1
    d.rectangle([x0 - 4, y0 - 4, x1 + 4, y1], fill=frame)
    if lit:
        _lit_window(de, d, x0, y0, x1, y1, rng)
    else:
        _glass(d, x0, y0, x1, y1, tint=(-20, -22, -20))
        cur = [(214, 206, 190), (196, 204, 210), (220, 214, 204), (188, 182, 170)][int(rng.integers(0, 4))]
        cw = int(rng.integers(18, 34))
        d.rectangle([x0, y0, x0 + cw, y1], fill=_scale(cur, 0.6))
        d.rectangle([x1 - cw, y0, x1, y1], fill=_scale(cur, 0.56))
    for fx in (0.25, 0.5, 0.75):
        x = int(x0 + (x1 - x0) * fx)
        d.rectangle([x - 2, y0, x + 2, y1], fill=frame)
        de.rectangle([x - 2, y0, x + 2, y1], fill=(0, 0, 0))
    d.rectangle([x0, y0 + 46, x1, y0 + 49], fill=frame)   # transom
    de.rectangle([x0, y0 + 46, x1, y0 + 49], fill=(0, 0, 0))
    return img, emi


def side_cell(wall, grout, rng, lit, frame=(196, 198, 200)):
    """Plain tile with a small window in the middle of the bay."""
    img = new_image(TEX, TEX, wall)
    emi = new_image(TEX, TEX, (0, 0, 0))
    _tile_noise(img, rng, (32, 16), grout, 5)
    d = ImageDraw.Draw(img)
    de = ImageDraw.Draw(emi)
    d.rectangle([0, 0, TEX, 10], fill=tuple(max(0, c - 10) for c in wall))
    x0, x1, y0, y1 = 100, 156, 70, 150
    d.rectangle([x0 - 4, y0 - 4, x1 + 4, y1 + 4], fill=frame)
    if lit:
        _lit_window(de, d, x0, y0, x1, y1, rng, big=False)
    else:
        _glass(d, x0, y0, x1, y1, tint=(-10, -10, -10))
    d.rectangle([x0, (y0 + y1) // 2 - 1, x1, (y0 + y1) // 2 + 1], fill=frame)
    de.rectangle([x0, (y0 + y1) // 2 - 1, x1, (y0 + y1) // 2 + 1], fill=(0, 0, 0))
    return img, emi


def back_cell(wall, grout, door, shadow, rng, lit):
    """Corridor side: slab band, recessed corridor with a door and a small barred window,
    a ceiling light in every bay (always on), parapet band. lit = the kitchen window."""
    img = new_image(TEX, TEX, wall)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 22, TEX, 160], fill=shadow)
    for y in range(22, 60):     # darker under the slab above
        k = (60 - y) / 38 * 0.6
        d.line([0, y, TEX, y], fill=tuple(int(c * (1 - 0.35 * k)) for c in shadow))
    d.rectangle([30, 50, 98, 160], fill=door)
    d.rectangle([30, 50, 98, 54], fill=tuple(c - 20 for c in door))
    d.rectangle([86, 104, 92, 110], fill=(190, 180, 150))
    d.rectangle([140, 66, 214, 112], fill=(176, 178, 180))
    _glass(d, 144, 70, 210, 108, tint=(20, 20, 20))
    d.rectangle([110, 70, 128, 100], fill=(170, 172, 168))
    # corridor light: lights the corridor wall around it (emissive = albedo x light)
    a = np.asarray(img, np.float32)
    yy, xx = np.mgrid[0:TEX, 0:TEX].astype(np.float32)
    lx, ly = 122.0, 26.0
    r2 = ((xx - lx) / 120.0) ** 2 + ((yy - ly) / 150.0) ** 2
    light = 0.08 + 0.62 * np.exp(-r2 * 1.6)
    light[(yy < 22) | (yy > 160)] = 0.0
    tone = np.array([1.0, 0.98, 0.92], np.float32)     # slightly warm white LED
    e = np.clip(a * light[..., None] * tone, 0, 255).astype(np.uint8)
    emi = Image.fromarray(e, "RGB")
    de = ImageDraw.Draw(emi)
    # the fixture itself
    d.rectangle([106, 22, 138, 28], fill=(236, 236, 230))
    de.rectangle([106, 22, 138, 28], fill=(255, 252, 240))
    if lit:   # kitchen / bathroom window behind the bars
        _lit_window(de, d, 144, 70, 210, 108, rng, big=False)
    for x in range(146, 212, 9):
        d.line([x, 66, x, 112], fill=(176, 178, 180), width=2)
        de.line([x, 66, x, 112], fill=(40, 40, 38), width=2)
    band = tuple(min(255, c + 6) for c in wall)
    d.rectangle([0, 0, TEX, 22], fill=band)
    d.rectangle([0, 160, TEX, TEX], fill=wall)
    for y in range(176, TEX, 16):
        d.line([0, y, TEX, y], fill=grout)
    d.line([0, 160, TEX, 160], fill=tuple(max(0, c - 30) for c in wall), width=3)
    d.line([0, 22, TEX, 22], fill=tuple(max(0, c - 30) for c in wall), width=2)
    de.rectangle([0, 0, TEX, 21], fill=(0, 0, 0))
    de.rectangle([0, 160, TEX, TEX], fill=(0, 0, 0))
    return img, emi


def facade(cell, rng, p_lit, size, *args):
    """CELLS_X x CELLS_Y cells (bays x floors), each lit at random. Returns (base, emissive)."""
    big_b = new_image(CELLS_X * TEX, CELLS_Y * TEX, (0, 0, 0))
    big_e = new_image(CELLS_X * TEX, CELLS_Y * TEX, (0, 0, 0))
    lit = rng.random((CELLS_Y, CELLS_X)) < p_lit
    for j in range(CELLS_Y):
        for i in range(CELLS_X):
            b, e = cell(*args, rng, bool(lit[j, i]))
            big_b.paste(b, (i * TEX, j * TEX))
            big_e.paste(e, (i * TEX, j * TEX))
    return big_b.resize(size, Image.LANCZOS), big_e.resize(size, Image.LANCZOS)


def night_textured(name, base, emis, metal=0.0, rough=0.8):
    return trimesh.visual.material.PBRMaterial(
        name=name, baseColorTexture=base.convert("RGB"), baseColorFactor=[1.0, 1.0, 1.0, 1.0],
        emissiveTexture=emis.convert("RGB"), emissiveFactor=[1.0, 1.0, 1.0],
        metallicFactor=metal, roughnessFactor=rough)


# Small glow atlas shared by lobby glass, lit ground-floor windows, corridor lamps and the
# red aircraft lights: one material, each part's UVs point at one colour patch.
GLOW = {"lobby": (0.25, 0.75), "red": (0.75, 0.75), "lamp": (0.25, 0.25), "warm": (0.75, 0.25)}


def glow_material(name):
    img = new_image(16, 16, (0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 7, 7], fill=(250, 228, 180))     # lobby (top-left = v 0.75)
    d.rectangle([8, 0, 15, 7], fill=(255, 30, 20))      # red aircraft light
    d.rectangle([0, 8, 7, 15], fill=(240, 246, 255))    # corridor / stair lamp
    d.rectangle([8, 8, 15, 15], fill=(230, 160, 90))    # warm room window
    return trimesh.visual.material.PBRMaterial(
        name=name, baseColorTexture=img, baseColorFactor=[1.0, 1.0, 1.0, 1.0],
        emissiveTexture=img, emissiveFactor=[1.0, 1.0, 1.0], metallicFactor=0.0, roughnessFactor=0.3)


def glow_box(kind, size, center):
    m = box(size, center)
    m.metadata["uv"] = np.tile(np.array(GLOW[kind]), (len(m.vertices), 1))
    return m


# ---------------------------------------------------------------- building --

def build(name, *, W, D, floors, ground_h, fh, bay, wall, grout, stone, rail, rail_is_glass,
          trim, seed, setback=0.0, corridor=False, bal_d=1.5, unit_bays=2, roof_boxes=None,
          parapet_h=1.0, back_shadow=(132, 134, 138), door=(96, 90, 84), p_lit=0.42, beacons=False):
    rng = np.random.default_rng(seed)
    wall255 = tuple(int(c * 255) for c in wall)
    grout255 = tuple(int(c * 255) for c in grout)
    m_front = night_textured(name + "_front", *facade(front_cell, rng, p_lit, (1024, 1024), wall255, grout255), rough=0.6)
    m_side = night_textured(name + "_side", *facade(side_cell, rng, p_lit, (512, 512), wall255, grout255), rough=0.8)
    m_back = night_textured(name + "_back", *facade(back_cell, rng, 0.35, (512, 1024), wall255, grout255, door, back_shadow),
                            rough=0.8)
    # one facade texture = CELLS_X bays x CELLS_Y floors
    T = (CELLS_X * bay, CELLS_Y * fh)

    groups = {k: [] for k in ("front", "side", "back", "wall", "stone", "rail", "metal", "slab",
                              "roof", "glass", "tank", "canopy", "glow")}

    corr_d = 1.3 if corridor else 0.0
    z_back = -D / 2
    body_z0 = z_back + corr_d                 # back face of the body
    body_z1 = D / 2 - bal_d                   # front face of the body (balconies in front)
    body_d = body_z1 - body_z0
    zc = (body_z0 + body_z1) / 2
    H = ground_h + (floors - 1) * fh          # top of the roof slab
    main_top = H - fh if setback > 0 else H

    # ground floor: stone base
    groups["stone"].append(box((W, ground_h, body_d), (0, ground_h / 2, zc), tile=(1, 1)))

    # main body (upper floors): side texture on all faces, front/back skins on top
    up_h = main_top - ground_h
    groups["side"].append(box((W, up_h, body_d), (0, ground_h + up_h / 2, zc), tile=T))
    groups["front"].append(box((W, up_h, 0.04), (0, ground_h + up_h / 2, body_z1 + 0.02), tile=T))
    groups["back"].append(box((W, up_h, 0.04), (0, ground_h + up_h / 2, body_z0 - 0.02), tile=T))

    if setback > 0:
        # top floor set back from the front: its own body + front skin, terrace railing below
        t_z1 = body_z1 - setback
        t_d = t_z1 - body_z0
        t_c = (t_z1 + body_z0) / 2
        tw = W - 1.2
        groups["side"].append(box((tw, fh, t_d), (0, main_top + fh / 2, t_c), tile=T))
        groups["front"].append(box((tw, fh, 0.04), (0, main_top + fh / 2, t_z1 + 0.02), tile=T))
        groups["back"].append(box((tw, fh, 0.04), (0, main_top + fh / 2, body_z0 - 0.02), tile=T))
        # roof slab of main block (terrace) and terrace parapet
        groups["roof"].append(box((W, 0.2, body_d), (0, main_top + 0.1, zc)))
        groups["wall"].append(box((W + 0.1, 0.35, 0.25), (0, main_top + 0.17, body_z1 - 0.12)))
        groups["rail"].append(box((W - 0.6, 1.0, 0.05), (0, main_top + 0.5 + 0.35, body_z1 - 0.15)))
        groups["metal"].append(box((W - 0.6, 0.06, 0.08), (0, main_top + 1.37, body_z1 - 0.15)))
        # top slab edge of the top floor (cornice)
        groups["wall"].append(box((tw + 0.4, 0.4, t_d + 0.4), (0, H + 0.2, t_c)))
        roof_w, roof_d, roof_c = tw, t_d, t_c
    else:
        roof_w, roof_d, roof_c = W, body_d, zc

    # roof cap, parapet
    groups["roof"].append(box((roof_w - 0.1, 0.25, roof_d - 0.1), (0, H + 0.12, roof_c)))
    ph = parapet_h
    pt = 0.25
    for sx in (-1, 1):
        groups["wall"].append(box((pt, ph, roof_d), (sx * (roof_w / 2 - pt / 2), H + ph / 2, roof_c)))
    for sz in (-1, 1):
        groups["wall"].append(box((roof_w, ph, pt), (0, H + ph / 2, roof_c + sz * (roof_d / 2 - pt / 2))))
    groups["metal"].append(box((roof_w + 0.06, 0.06, roof_d + 0.06), (0, H + ph + 0.03, roof_c)))  # coping

    # roof boxes: elevator machine room + water tank (+ extras)
    mx = -roof_w / 2 + 3.0
    groups["wall"].append(box((3.0, 2.8, 3.2), (mx, H + 1.4, roof_c - 0.5)))
    groups["metal"].append(box((3.3, 0.15, 3.5), (mx, H + 2.87, roof_c - 0.5)))
    groups["metal"].append(box((0.9, 2.0, 0.05), (mx + 0.6, H + 1.0, roof_c - 0.5 + 1.62)))   # door
    tx = roof_w / 2 - 3.2
    for lx in (-0.9, 0.9):
        for lz in (-0.7, 0.7):
            groups["metal"].append(box((0.12, 1.2, 0.12), (tx + lx, H + 0.6, roof_c + lz)))
    groups["tank"].append(box((2.4, 1.8, 2.0), (tx, H + 1.2 + 0.9, roof_c)))
    if beacons:   # red aircraft-warning lights on the parapet corners and the machine room
        for sx in (-1, 1):
            for sz in (-1, 1):
                groups["glow"].append(glow_box("red", (0.22, 0.22, 0.22),
                                               (sx * (roof_w / 2 - 0.15), H + ph + 0.17, roof_c + sz * (roof_d / 2 - 0.15))))
        groups["glow"].append(glow_box("red", (0.25, 0.25, 0.25), (mx, H + 3.07, roof_c - 0.5)))
    for (bx, bz, bw, bh, bd2) in (roof_boxes or []):
        groups["metal"].append(box((bw, bh, bd2), (bx, H + bh / 2, roof_c + bz)))

    # balconies on every upper floor (front)
    n_bays = int(round(W / bay))
    slab_t = 0.2
    end_t = 0.35
    bz_mid = body_z1 + bal_d / 2
    upper = floors - 1 - (1 if setback > 0 else 0)
    for i in range(upper):
        y = ground_h + i * fh            # floor level of this storey
        groups["slab"].append(box((W, slab_t, bal_d), (0, y - slab_t / 2 + 0.05, bz_mid)))
        if rail_is_glass:
            groups["rail"].append(box((W - 2 * end_t, 1.0, 0.04), (0, y + 0.55, D / 2 - 0.1)))
            groups["metal"].append(box((W - 2 * end_t, 0.06, 0.07), (0, y + 1.08, D / 2 - 0.1)))
            groups["metal"].append(box((W - 2 * end_t, 0.05, 0.05), (0, y + 0.08, D / 2 - 0.1)))
        else:
            groups["rail"].append(box((W - 2 * end_t, 1.1, 0.14), (0, y + 0.6, D / 2 - 0.1)))
            groups["metal"].append(box((W - 2 * end_t, 0.05, 0.16), (0, y + 1.17, D / 2 - 0.1)))
        # unit dividers (fire-escape partition boards)
        for b in range(unit_bays, n_bays, unit_bays):
            x = -W / 2 + b * (W / n_bays)
            groups["canopy"].append(box((0.05, 2.2, bal_d - 0.2), (x, y + 1.15, bz_mid - 0.05)))
    # top balcony roof slab (the floor above the last balcony row)
    groups["slab"].append(box((W, slab_t + 0.1, bal_d), (0, ground_h + upper * fh, bz_mid)))
    # end walls framing the balconies
    bal_top = ground_h + upper * fh
    for sx in (-1, 1):
        groups["wall"].append(box((end_t, bal_top - ground_h + 0.3, bal_d),
                                  (sx * (W / 2 - end_t / 2), (ground_h + bal_top + 0.3) / 2, bz_mid)))
    # slab under the first balcony row = top of ground-floor front zone
    # ground floor front zone (under the balconies): planters + stone columns
    for sx in (-1, 1):
        groups["stone"].append(box((end_t, ground_h, bal_d), (sx * (W / 2 - end_t / 2), ground_h / 2, bz_mid)))
    groups["wall"].append(box((W / 2 - 4.0, 0.6, 0.9), (-(W / 4 + 2.0), 0.3, D / 2 - 0.55)))   # planter L
    groups["wall"].append(box((W / 2 - 4.0, 0.6, 0.9), ((W / 4 + 2.0), 0.3, D / 2 - 0.55)))    # planter R
    groups["tank"].append(box((W / 2 - 4.2, 0.35, 0.75), (-(W / 4 + 2.0), 0.72, D / 2 - 0.55)))
    groups["tank"].append(box((W / 2 - 4.2, 0.35, 0.75), ((W / 4 + 2.0), 0.72, D / 2 - 0.55)))
    # ground floor windows (common room / units) behind the planters
    for sx in (-1, 1):
        gw = ((W / 2 - 5.0, 1.8, 0.06), (sx * (W / 4 + 2.0), 1.6, body_z1 + 0.03))
        if (sx > 0) == bool(seed % 2):   # one side lit (common room), the other dark
            groups["glow"].append(glow_box("warm", *gw))
        else:
            groups["glass"].append(box(*gw))

    # entrance: glass doors + frame + canopy (front centre)
    ew = 3.6
    groups["glow"].append(glow_box("lobby", (ew, 2.6, 0.08), (0, 1.3, body_z1 + 0.04)))
    groups["metal"].append(box((0.08, 2.6, 0.12), (0, 1.3, body_z1 + 0.06)))           # door split
    groups["metal"].append(box((ew + 0.2, 0.12, 0.14), (0, 2.66, body_z1 + 0.07)))     # head
    for sx in (-1, 1):
        groups["metal"].append(box((0.1, 2.7, 0.14), (sx * (ew / 2 + 0.05), 1.35, body_z1 + 0.07)))
    groups["canopy"].append(box((ew + 2.4, 0.25, bal_d + 0.9), (0, ground_h - 0.35, body_z1 + (bal_d + 0.9) / 2)))
    groups["metal"].append(box((ew + 2.45, 0.08, 0.08), (0, ground_h - 0.47, body_z1 + bal_d + 0.9)))
    for lx in (-1.2, 1.2):   # downlights under the canopy
        groups["glow"].append(glow_box("lobby", (0.35, 0.03, 0.35), (lx, ground_h - 0.49, body_z1 + 1.4)))
    groups["stone"].append(box((ew + 2.4, 0.15, bal_d + 1.0), (0, 0.075, body_z1 + (bal_d + 1.0) / 2)))  # step
    # name plate beside the entrance (blank plate, no text)
    groups["metal"].append(box((1.2, 0.35, 0.04), (ew / 2 + 1.0, 2.2, body_z1 + 0.02)))

    # back: open corridors (low-rise) or plain corridor-side skin
    if corridor:
        for i in range(floors - 1):
            y = ground_h + i * fh
            groups["slab"].append(box((W - 3.0, 0.2, corr_d), (-1.5, y - 0.05, z_back + corr_d / 2)))
            groups["wall"].append(box((W - 3.0, 1.1, 0.14), (-1.5, y + 0.55, z_back + 0.07)))
            # corridor ceiling lamps (row) under the slab of the floor above
            ceil = y + fh - 0.16
            for bx in np.arange(-W / 2 + bay, W / 2 - 3.0, 2 * bay):
                groups["glow"].append(glow_box("lamp", (0.5, 0.06, 0.2), (bx, ceil, z_back + corr_d / 2 + 0.2)))
        groups["slab"].append(box((W - 3.0, 0.3, corr_d), (-1.5, H - 0.1, z_back + corr_d / 2)))
        # stair tower at the +X end of the corridor
        sw = 3.0
        groups["wall"].append(box((sw, H + 1.6, corr_d + 1.5), (W / 2 - sw / 2, (H + 1.6) / 2, z_back + (corr_d + 1.5) / 2)))
        for i in range(floors):
            groups["glow"].append(glow_box("lamp", (0.8, 1.6, 0.05), (W / 2 - sw / 2, 1.2 + i * fh + (ground_h - fh if i else 0), z_back - 0.02)))
        # ground-floor units also open onto the (covered) back walkway
        groups["back"].append(box((W - 3.0, ground_h, 0.04), (-1.5, ground_h / 2, body_z0 - 0.02), tile=(CELLS_X * bay, CELLS_Y * ground_h)))

    if not corridor:
        # back of the ground floor: service door, small windows, a short door canopy
        groups["metal"].append(box((1.0, 2.2, 0.06), (W / 4, 1.1, body_z0 - 0.03)))
        groups["canopy"].append(box((1.8, 0.12, 0.9), (W / 4, 2.5, body_z0 - 0.45)))
        for k, x in enumerate((-W / 4 - 2.0, -W / 4 + 1.0, W / 4 + 2.5)):
            if k == 1:
                groups["glow"].append(glow_box("warm", (1.2, 0.9, 0.06), (x, 1.9, body_z0 - 0.03)))
            else:
                groups["glass"].append(box((1.2, 0.9, 0.06), (x, 1.9, body_z0 - 0.03)))
        groups["glow"].append(glow_box("lamp", (0.3, 0.12, 0.12), (W / 4, 2.4, body_z0 - 0.08)))   # door lamp

    # small horizontal trim band at the ground-floor top (all around the body)
    groups["metal"].append(box((W + 0.08, 0.12, body_d + 0.08), (0, ground_h, zc)))

    mats = {
        "front": m_front, "side": m_side, "back": m_back,
        "wall": plain(name + "_wall", trim, rough=0.8),
        "stone": plain(name + "_stone", stone, rough=0.75),
        "rail": plain(name + "_rail", rail, rough=0.35 if rail_is_glass else 0.7),
        "metal": plain(name + "_metal", (0.32, 0.33, 0.35), metal=0.4, rough=0.45),
        "slab": plain(name + "_slab", tuple(min(1, c * 1.03) for c in trim), rough=0.85),
        "roof": plain(name + "_roof", (0.56, 0.57, 0.56), rough=0.95),
        "glass": plain(name + "_glass", (0.30, 0.36, 0.42), metal=0.1, rough=0.2),
        "tank": plain(name + "_tank", (0.80, 0.83, 0.82), rough=0.6),
        "canopy": plain(name + "_canopy", (0.90, 0.90, 0.88), rough=0.7),
        "glow": glow_material(name + "_glow"),
    }
    parts = []
    for k, ms in groups.items():
        if ms:
            parts.append((name + "_" + k, with_material(merge(ms), mats[k])))
    return export(parts, name)


# ------------------------------------------------------------- skyline ----
# Cheap backdrop buildings for the far distance (60-120 m away, no collision): 1-3 boxes
# with one facade texture (base + emissive lit windows) and one material for the red
# aircraft lights. Roof faces point their UVs at a dark spandrel pixel of the facade.

SKY_CELLS = 8          # the skyline texture is 8 bays x 8 floors
SKY_PX = 64            # pixels per cell (512 x 512 texture)


def skyline_texture(rng, style, wall, p_lit):
    n, c = SKY_CELLS, SKY_PX
    base = new_image(n * c, n * c, wall)
    emi = new_image(n * c, n * c, (0, 0, 0))
    d, de = ImageDraw.Draw(base), ImageDraw.Draw(emi)
    lit = rng.random((n, n)) < p_lit
    if style == "office":
        # whole floors tend to be lit together (offices / corridors)
        rows = rng.random(n) < 0.12
        lit |= rows[:, None] & (rng.random((n, n)) < 0.8)
    for j in range(n):
        for i in range(n):
            x, y = i * c, j * c
            if style == "office":       # ribbon windows, thin mullions
                x0, x1, y0, y1 = x, x + c - 1, y + 14, y + c - 6
            elif style == "slab":       # residential: wide balcony windows, slab band on top
                x0, x1, y0, y1 = x + 6, x + c - 7, y + 12, y + c - 4
            else:                       # punched windows
                x0, x1, y0, y1 = x + 14, x + c - 15, y + 16, y + c - 12
            d.rectangle([x0, y0, x1, y1], fill=(22, 26, 34))
            d.line([x0, y0, x1, y0], fill=(40, 46, 56))
            if lit[j, i]:
                col = _light_colour(rng)
                if style == "office" and rng.random() < 0.6:
                    col = _scale(COOL[0], rng.uniform(0.6, 0.95))
                k = float(rng.uniform(0.55, 1.0))
                for yy in range(y0, y1 + 1):
                    t = (yy - y0) / max(1, y1 - y0)
                    de.line([x0, yy, x1, yy], fill=_scale(col, k * (1.0 - 0.3 * t)))
                    d.line([x0, yy, x1, yy], fill=_scale(col, 0.4 * k))
                if rng.random() < 0.35:     # curtain half drawn
                    cx = x0 + int((x1 - x0) * rng.uniform(0.2, 0.7))
                    de.rectangle([cx, y0, x1, y1], fill=_scale(col, k * 0.4))
            if style == "office":
                for mx in (x, x + c // 2):
                    d.line([mx, y0, mx, y1], fill=wall, width=2)
                    de.line([mx, y0, mx, y1], fill=(0, 0, 0), width=2)
            elif style == "slab":      # balcony rail (frosted) over the lower window
                d.rectangle([x, y + c - 22, x + c - 1, y + c - 1], fill=_scale(wall, 1.5))
                de.rectangle([x, y + c - 22, x + c - 1, y + c - 1], fill=(0, 0, 0))
                if lit[j, i]:   # light spilling on the rail
                    de.rectangle([x0, y + c - 22, x1, y + c - 14], fill=(26, 20, 12))
    return base, emi


def _skyline_box(size, center, tile):
    """Box without its bottom face; the top face samples a dark spandrel pixel."""
    m = box(size, center, tile=tile)
    keep = np.ones(len(m.faces), bool)
    keep[10:12] = False                     # bottom (faces are 2 per side, bottom last)
    uv = m.metadata["uv"].copy()
    uv[16:20] = (2.0 / (SKY_CELLS * SKY_PX), 1.0 - 2.0 / (SKY_CELLS * SKY_PX))
    out = trimesh.Trimesh(m.vertices.copy(), m.faces[keep], process=False)
    out.metadata["uv"] = uv
    return out


def build_skyline(name, boxes, *, style, wall, p_lit, seed, bay=3.0, fh=3.2, beacons=()):
    """boxes: list of (w, h, d, x, z) stacked from y = 0 (each box starts at the ground)."""
    rng = np.random.default_rng(seed)
    base, emi = skyline_texture(rng, style, wall, p_lit)
    mat = night_textured(name + "_facade", base, emi, rough=0.7)
    tile = (SKY_CELLS * bay, SKY_CELLS * fh)
    body = merge([_skyline_box((w, h, d), (x, h / 2, z), tile) for (w, h, d, x, z) in boxes])
    parts = [(name + "_body", with_material(body, mat))]
    if beacons:
        red = trimesh.visual.material.PBRMaterial(
            name=name + "_beacon", baseColorFactor=[1.0, 0.05, 0.03, 1.0], emissiveFactor=[1.0, 0.08, 0.04],
            metallicFactor=0.0, roughnessFactor=0.5)
        lights = merge([box((0.8, 0.8, 0.8), (bx, by + 0.4, bz)) for (bx, by, bz) in beacons])
        parts.append((name + "_beacon", with_material(lights, red)))
    return export(parts, name)


def skylines():
    # tower ~18 x 18 x 60 m, office-like ribbon windows
    build_skyline("skyline_a", [(18, 60.8, 18, 0, 0)], style="office", wall=(26, 28, 34), p_lit=0.30,
                  seed=11, beacons=[(-8.6, 60.8, 8.6), (8.6, 60.8, 8.6), (8.6, 60.8, -8.6), (-8.6, 60.8, -8.6)])
    # residential slab ~30 x 14 x 40 m
    build_skyline("skyline_b", [(30, 40, 14, 0, 0)], style="slab", wall=(34, 33, 36), p_lit=0.42, seed=12,
                  bay=3.75, beacons=[(-14.6, 40, 0), (14.6, 40, 0)])
    # mid block ~20 x 16 x 28 m
    build_skyline("skyline_c", [(20, 28.8, 16, 0, 0), (5, 2.4, 4, -5, -2)], style="punched", wall=(38, 36, 34),
                  p_lit=0.40, seed=13, bay=2.5, beacons=[(-5, 31.2, -2)])
    # ~24 x 12 x 45 m with a stepped top
    build_skyline("skyline_d", [(24, 32, 12, 0, 0), (17, 38.4, 10, -1.5, -0.5), (10, 44.8, 7, -3, -1)],
                  style="punched", wall=(30, 31, 38), p_lit=0.38, seed=14,
                  beacons=[(-7.6, 44.8, 2.2), (1.6, 44.8, -4.2), (11.6, 32, 5.6)])


def main():
    # white / light grey high-rise, frosted glass rails
    build("mansion_tall", W=18, D=12, floors=12, ground_h=3.6, fh=3.0, bay=3.0,
          wall=(0.90, 0.90, 0.89), grout=(0.80, 0.80, 0.80), stone=(0.36, 0.35, 0.34),
          rail=(0.70, 0.77, 0.81), rail_is_glass=True, trim=(0.93, 0.93, 0.92), seed=1,
          beacons=True, p_lit=0.40,
          roof_boxes=[(0.5, 2.5, 1.6, 0.9, 0.8), (2.0, 2.5, 1.6, 0.9, 0.8)])
    # warm beige, solid panel rails in a darker beige
    build("mansion_mid_a", W=20, D=11, floors=8, ground_h=3.4, fh=3.0, bay=2.5,
          wall=(0.84, 0.76, 0.63), grout=(0.74, 0.66, 0.54), stone=(0.45, 0.40, 0.35),
          rail=(0.66, 0.58, 0.47), rail_is_glass=False, trim=(0.90, 0.85, 0.76), seed=2,
          back_shadow=(138, 130, 120), door=(110, 84, 66),
          roof_boxes=[(1.0, -2.0, 1.4, 0.9, 0.8)])
    # brown brick-style tile, frosted glass rails, set-back top floor
    build("mansion_mid_b", W=16, D=12, floors=7, ground_h=3.4, fh=3.0, bay=2.0,
          wall=(0.55, 0.36, 0.27), grout=(0.70, 0.64, 0.58), stone=(0.30, 0.27, 0.25),
          rail=(0.66, 0.72, 0.75), rail_is_glass=True, trim=(0.86, 0.83, 0.78), seed=3,
          setback=2.0, unit_bays=3, back_shadow=(126, 118, 112), door=(70, 62, 58))
    # light grey low-rise, open corridors on the back
    build("mansion_low", W=22, D=10, floors=5, ground_h=3.2, fh=2.9, bay=2.75,
          wall=(0.78, 0.79, 0.80), grout=(0.68, 0.69, 0.70), stone=(0.42, 0.42, 0.43),
          rail=(0.52, 0.55, 0.58), rail_is_glass=False, trim=(0.86, 0.87, 0.87), seed=4,
          corridor=True, bal_d=1.4, parapet_h=0.8)
    skylines()


if __name__ == "__main__":
    main()
