"""Write the Godot scenes for the town around the apartment.

    python3 -B docs/models/make_town_scene.py

Writes:
  scenes/world/town/<model>.tscn     one StaticBody3D per building model (layer 1) with the
                                     glb and its collision boxes
  scenes/props/street_lamp.tscn, utility_pole.tscn, vending_machine.tscn
  scenes/world/neighborhood.tscn     the town: ground, roads, buildings and street props

The models come from docs/models/make_town_*.py (assets/models/town/*.glb). The
neighbourhood's origin is the street level in front of the apartment entrance:
apartment_1k.tscn places it at (0, -14.9, 0). The main road runs along X at
z -16.1 .. -23.1, side roads at x = -36 and x = +36 (see make_town_ground.py).
Every model faces +Z; YAW turns it (180 = faces -Z, towards the apartment's road side).
Only the large bodies collide; porch steps, canopies, lots and parking are walk-through
and flat, so the player never meets a step.
"""

import math
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# Collision boxes per model: (size, centre) in the model's own coordinates.
COLLISION = {
    "mansion_tall": [((18, 37.6, 12), (0, 18.8, 0))],
    "mansion_mid_a": [((20, 25.4, 11), (0, 12.7, 0))],
    "mansion_mid_b": [((16, 18.4, 12), (0, 9.2, 0)), ((14.8, 4, 8.5), (0, 20.4, -1.75))],
    "mansion_low": [((22, 15.6, 10), (0, 7.8, 0))],
    "house_a": [((8.0, 7.7, 7.0), (0, 3.85, -1.2)),
                ((7.15, 1.0, 0.15), (-1.43, 0.5, 4.9)), ((1.65, 1.0, 0.15), (4.17, 0.5, 4.9))],
    "house_b": [((7.5, 7.6, 8.0), (0, 3.8, -0.8)),
                ((2.2, 1.1, 0.7), (-3.9, 0.55, 4.65)), ((6.6, 1.1, 0.7), (1.7, 0.55, 4.65))],
    "house_c": [((8.0, 6.4, 7.5), (-1.6, 3.2, -1.0)),
                ((1.4, 1.0, 0.15), (-5.3, 0.5, 4.9)), ((5.9, 1.0, 0.15), (-0.45, 0.5, 4.9)),
                ((0.1, 2.5, 0.1), (5.75, 1.25, -2.7)), ((0.1, 2.5, 0.1), (5.75, 1.25, 4.4))],
    "convenience_store": [((14.0, 4.5, 10.0), (0, 2.25, -3.5)),
                          ((0.3, 6.1, 0.3), (-6.4, 3.05, 7.9)),
                          ((1.8, 1.1, 0.5), (2.45, 0.55, 1.85)),
                          ((1.32, 1.04, 0.72), (5.75, 0.52, 1.9)),
                          ((0.7, 1.6, 0.6), (-6.2, 0.8, 1.84))],
}
PROPS = {
    "street_lamp": [((0.25, 6.0, 0.25), (0, 3.0, 0))],
    "utility_pole": [((0.46, 10.0, 0.46), (0, 5.0, 0))],
    "vending_machine": [((1.0, 1.85, 0.8), (0, 0.925, 0))],
}

# (model, x, z, yaw degrees)
BUILDINGS = [
    # The apartment's side of the main road (lots face the road: yaw 180).
    ("house_a", -13.0, -11.0, 180), ("house_c", -25.0, -11.0, 180),
    ("house_b", 14.0, -11.0, 180), ("house_a", 25.0, -11.0, 180),
    # Second row behind them.
    ("house_c", -14.0, 1.0, 180), ("house_b", -25.0, 1.0, 180),
    ("house_a", 14.0, 1.0, 180), ("house_c", 25.5, 1.0, 180),
    # Third row, behind the apartment (seen from the balcony).
    ("house_a", -14.0, 14.0, 0), ("house_b", -2.0, 14.0, 0),
    ("house_c", 10.5, 14.0, 0), ("house_b", 24.0, 14.0, 0),
    # Across the main road: the 1019 convenience store and houses (yaw 0, face the road).
    ("convenience_store", 1.0, -31.8, 0),
    ("house_b", -13.0, -28.3, 0), ("house_a", -24.0, -28.3, 0),
    ("house_c", 15.0, -28.3, 0), ("house_b", 26.5, -28.3, 0),
    # Apartment buildings: behind the store row...
    ("mansion_mid_a", -20.0, -47.0, 0), ("mansion_tall", 4.0, -49.0, 0), ("mansion_mid_b", 25.0, -47.0, 0),
    # ...beyond the side roads...
    ("mansion_low", -46.0, 0.0, 90), ("mansion_mid_a", -47.0, 26.0, 90), ("mansion_tall", -48.0, -38.0, 90),
    ("mansion_mid_b", 47.0, 2.0, -90), ("mansion_tall", 48.0, 28.0, -90), ("mansion_low", 46.0, -36.0, -90),
    # ...and behind the apartment (the balcony view).
    ("mansion_low", -12.0, 31.0, 180), ("mansion_mid_a", 14.0, 33.0, 180),
    ("mansion_tall", -2.0, 56.0, 180), ("mansion_mid_b", 24.0, 58.0, 180), ("mansion_mid_a", -26.0, 57.0, 180),
]

STREET_PROPS = [
    # Street lamps: the arm points +Z, so the apartment side turns 180 to reach over the road.
    ("street_lamp", -28.0, -16.35, 180), ("street_lamp", -11.0, -16.35, 180),
    ("street_lamp", 12.0, -16.35, 180), ("street_lamp", 29.0, -16.35, 180),
    ("street_lamp", -19.0, -22.85, 0), ("street_lamp", 21.0, -22.85, 0),
    # Utility poles along the far side of the road.
    ("utility_pole", -30.0, -22.85, 0), ("utility_pole", -8.5, -22.85, 0), ("utility_pole", 20.0, -22.85, 0),
    ("utility_pole", -19.5, -16.35, 180), ("utility_pole", 32.0, -16.35, 180),
    # Vending machines: by the apartment approach and beside the store.
    ("vending_machine", -4.9, -15.4, 180), ("vending_machine", -6.9, -25.4, 0),
]

BOUNDARY = 75.0      # invisible walls keep the player inside the town


def basis(yaw):
    a = math.radians(yaw)
    c, s = round(math.cos(a), 6), round(math.sin(a), 6)
    c = 0.0 if abs(c) < 1e-9 else c
    s = 0.0 if abs(s) < 1e-9 else s
    # Godot writes the basis rows: Ry(a) = [[c, 0, s], [0, 1, 0], [-s, 0, c]].
    return "%g, 0, %g, 0, 1, 0, %g, 0, %g" % (c, s, (-s) + 0.0, c)


def xform(yaw, x, y, z):
    return "Transform3D(%s, %g, %g, %g)" % (basis(yaw), x, y, z)


def fmt_v(v):
    return "Vector3(%s)" % ", ".join("%g" % c for c in v)


def write(path, text):
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w", newline="\n") as f:
        f.write(text)
    print("wrote", path)


def body_scene(name, boxes):
    """StaticBody3D on layer 1 with the glb and its collision boxes."""
    lines = ["[gd_scene format=3]", "",
             '[ext_resource type="PackedScene" path="res://assets/models/town/%s.glb" id="1_model"]' % name, ""]
    shapes = []
    for size, _ in boxes:
        if size not in shapes:
            shapes.append(size)
    for i, size in enumerate(shapes):
        lines += ['[sub_resource type="BoxShape3D" id="Box_%d"]' % i, "size = %s" % fmt_v(size), ""]
    root = "".join(p.capitalize() for p in name.split("_"))
    lines += ['[node name="%s" type="StaticBody3D"]' % root, "",
              '[node name="Model" parent="." instance=ExtResource("1_model")]', ""]
    for i, (size, centre) in enumerate(boxes):
        lines += ['[node name="Collision%d" type="CollisionShape3D" parent="."]' % i,
                  "transform = %s" % xform(0, *centre),
                  'shape = SubResource("Box_%d")' % shapes.index(size), ""]
    return "\n".join(lines).rstrip() + "\n"


def neighborhood(scene_paths):
    used = []
    for model, *_ in BUILDINGS + STREET_PROPS:
        if model not in used:
            used.append(model)
    lines = ["[gd_scene format=3]", "",
             '[ext_resource type="PackedScene" path="res://assets/models/town/town_ground.glb" id="1_ground"]']
    for i, model in enumerate(used):
        lines.append('[ext_resource type="PackedScene" path="%s" id="%d_%s"]' % (scene_paths[model], i + 2, model))
    lines += ["",
              '[sub_resource type="BoxShape3D" id="Box_floor"]', "size = %s" % fmt_v((2 * BOUNDARY + 10, 0.2, 2 * BOUNDARY + 10)), "",
              '[sub_resource type="BoxShape3D" id="Box_wall_x"]', "size = %s" % fmt_v((0.5, 12, 2 * BOUNDARY)), "",
              '[sub_resource type="BoxShape3D" id="Box_wall_z"]', "size = %s" % fmt_v((2 * BOUNDARY, 12, 0.5)), "",
              '[node name="Neighborhood" type="Node3D"]', "",
              '[node name="Ground" parent="." instance=ExtResource("1_ground")]', "",
              '[node name="GroundBody" type="StaticBody3D" parent="."]', "",
              '[node name="Floor" type="CollisionShape3D" parent="GroundBody"]',
              "transform = %s" % xform(0, 0, -0.1, 0), 'shape = SubResource("Box_floor")', ""]
    for i, (shape, x, z) in enumerate([("x", -BOUNDARY, 0), ("x", BOUNDARY, 0), ("z", 0, -BOUNDARY), ("z", 0, BOUNDARY)]):
        lines += ['[node name="Boundary%d" type="CollisionShape3D" parent="GroundBody"]' % i,
                  "transform = %s" % xform(0, x, 6, z), 'shape = SubResource("Box_wall_%s")' % shape, ""]
    for group, items in (("Buildings", BUILDINGS), ("StreetProps", STREET_PROPS)):
        lines += ['[node name="%s" type="Node3D" parent="."]' % group, ""]
        count = {}
        for model, x, z, yaw in items:
            count[model] = count.get(model, 0) + 1
            name = "".join(p.capitalize() for p in model.split("_")) + str(count[model])
            lines += ['[node name="%s" parent="%s" instance=ExtResource("%d_%s")]' % (name, group, used.index(model) + 2, model),
                      "transform = %s" % xform(yaw, x, 0, z), ""]
    return "\n".join(lines).rstrip() + "\n"


def main():
    paths = {}
    for name, boxes in COLLISION.items():
        path = "scenes/world/town/%s.tscn" % name
        write(path, body_scene(name, boxes))
        paths[name] = "res://" + path
    for name, boxes in PROPS.items():
        path = "scenes/props/%s.tscn" % name
        write(path, body_scene(name, boxes))
        paths[name] = "res://" + path
    write("scenes/world/neighborhood.tscn", neighborhood(paths))


if __name__ == "__main__":
    main()
