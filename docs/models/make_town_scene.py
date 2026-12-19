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
import sys

sys.path.insert(0, os.path.dirname(__file__))
import gym_shelter_layout as SHELTER  # noqa: E402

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
    "shop_ramen": [((7.0, 9.7, 10.0), (0, 4.85, 0))],
    "shop_pharmacy": [((8.5, 12.5, 11.0), (0, 6.25, 0)), ((8.5, 1.2, 0.9), (0, 0.6, 5.95))],
    "shop_laundry": [((6.5, 9.7, 10.0), (0, 4.85, 0))],
    "shop_izakaya": [((7.5, 9.7, 11.0), (0, 4.85, 0))],
    "shop_closed": [((6.0, 9.7, 9.5), (0, 4.85, 0))],
    # Evacuation guide signs and the area map (docs/models/make_town_evac.py).
    "evac_sign_left": [((0.08, 3.0, 0.08), (0, 1.5, 0))],
    "evac_sign_right": [((0.08, 3.0, 0.08), (0, 1.5, 0))],
    "evac_sign_up": [((0.08, 3.0, 0.08), (0, 1.5, 0))],
    # The primary school (docs/models/make_town_school.py). The gym is hollow so the player
    # can walk in: outer walls (the hall's inner walls are 0.3 m inside, x +-16.7,
    # z -10.7 .. 10.75), the front wall either side of the 4 m doorway (x -2..2, 2.7 m high;
    # GymDoor stands open in it), a lintel over it, the roof space above the 9 m
    # ceiling, the stage at the -X end (solid up to the ceiling, so it stays a backdrop),
    # the stacks of supply boxes, and the canopy posts. The floor is the town ground.
    "school_gym": [((34.0, 9.5, 0.3), (0, 4.75, -10.85)),
                   ((0.3, 9.5, 22.0), (-16.85, 4.75, 0)), ((0.3, 9.5, 22.0), (16.85, 4.75, 0)),
                   ((15.0, 9.5, 0.25), (-9.5, 4.75, 10.875)), ((15.0, 9.5, 0.25), (9.5, 4.75, 10.875)),
                   ((4.0, 6.8, 0.25), (0, 6.1, 10.875)),
                   ((34.0, 4.0, 22.0), (0, 11.0, 0)),
                   ((4.5, 9.0, 21.45), (-14.45, 4.5, 0.025)),
                   ((0.9, 1.3, 3.8), (16.25, 0.65, -8.3)), ((0.9, 1.3, 2.5), (16.25, 0.65, -0.35)),
                   ((0.9, 1.3, 3.8), (16.25, 0.65, 7.5)),
                   ((2.5, 1.3, 0.9), (5.65, 0.65, 10.25)), ((3.8, 1.3, 0.9), (-6.5, 0.65, 10.25)),
                   ((0.14, 2.8, 0.14), (-2.85, 1.4, 13.85)), ((0.14, 2.8, 0.14), (2.85, 1.4, 13.85))],
    "school_gate": [((0.6, 1.8, 0.6), (-2.3, 0.9, 0)), ((0.6, 1.8, 0.6), (2.3, 0.9, 0)),
                    ((4.1, 1.45, 0.12), (4.72, 0.725, -0.5))],
    "school_fence": [((10.0, 2.0, 0.2), (0, 1.0, 0))],
    # The main building and the school ground equipment (docs/models/make_town_school_grounds.py).
    "school_main": [((40.0, 15.6, 10.0), (0, 7.8, 0)), ((8.0, 18.6, 10.6), (0, 9.3, 0))],
    "school_goal": [((0.1, 2.0, 0.1), (-2.5, 1.0, 0.75)), ((0.1, 2.0, 0.1), (2.5, 1.0, 0.75)),
                    ((5.1, 2.0, 0.7), (0, 1.0, -0.4))],
    "school_tetsubo": [((4.6, 1.4, 0.12), (0, 0.7, 0))],
    "school_choreidai": [((2.0, 1.25, 1.2), (0, 0.625, 0.5)), ((0.9, 1.0, 1.0), (0, 0.5, -0.6))],
    "school_flagpole": [((0.8, 0.25, 0.8), (0, 0.125, 0)), ((0.14, 9.2, 0.14), (0, 4.6, 0))],
    "school_junglegym": [((3.1, 2.55, 3.1), (0, 1.275, 0))],
    "evac_map_board": [((0.08, 2.2, 0.08), (-0.93, 1.1, 0)), ((0.08, 2.2, 0.08), (0.93, 1.1, 0)),
                       ((1.9, 1.3, 0.12), (0, 1.5, 0.03))],
}
PROPS = {
    "street_lamp": [((0.25, 6.0, 0.25), (0, 3.0, 0))],
    "utility_pole": [((0.46, 10.0, 0.46), (0, 5.0, 0))],
    "vending_machine": [((1.0, 1.85, 0.8), (0, 0.925, 0))],
    "car_kei": [((3.5, 1.7, 1.5), (0, 0.85, 0))],
    "car_sedan": [((4.7, 1.45, 1.8), (0, 0.72, 0))],
    "bicycle_rack": [((3.1, 1.0, 1.2), (0, 0.5, 0))],
    "traffic_light": [((0.25, 5.2, 0.25), (0, 2.6, 0))],
    "curve_mirror": [((0.12, 2.9, 0.12), (0, 1.45, 0))],
    "guardrail": [((4.0, 0.8, 0.25), (0, 0.4, -0.03))],
    "garbage_station": [((2.0, 1.2, 1.0), (0, 0.6, 0))],
}
# Draw distance (#perf, found in the repo audit): the web build is draw-call bound, so small and
# medium town props switch off beyond `end` metres (fading over the last `margin`); a mesh is one
# draw call and the town has ~260 of them. Big landmarks the player navigates by (the apartment
# building, the school and gym, the convenience store, the mansions and the guide signs) are not
# listed and stay visible. The player camera's far plane is 150 m, so the ranges stay well inside it.
# model: (end, margin). Set on every MeshInstance3D of the model (and its light pool).
DRAW_DISTANCE = {
    "street_lamp": (50, 8), "utility_pole": (65, 10), "traffic_light": (45, 8),
    "curve_mirror": (35, 6), "guardrail": (40, 6), "vending_machine": (40, 6),
    "bicycle_rack": (35, 6), "garbage_station": (35, 6),
    "car_kei": (55, 8), "car_sedan": (55, 8),
    "house_a": (80, 12), "house_b": (80, 12), "house_c": (80, 12),
    "shop_ramen": (80, 12), "shop_pharmacy": (80, 12), "shop_laundry": (80, 12),
    "shop_izakaya": (80, 12), "shop_closed": (80, 12),
    "school_fence": (85, 10), "school_choreidai": (70, 10), "school_flagpole": (70, 10),
    "school_goal": (70, 10), "school_tetsubo": (70, 10), "school_junglegym": (70, 10),
}
# Fake light pools added to a prop scene: (quad size, centre, colour, strength).
LIGHT_POOLS = {
    "street_lamp": ((10.0, 10.0), (0, 0.03, 1.45), (1.0, 0.95, 0.85), 0.6),
    "vending_machine": ((3.2, 3.2), (0, 0.03, 1.0), (0.8, 0.9, 1.0), 0.4),
}
# Models placed straight from the glb: no collision (markings, wires, the far skyline).
DECOR = ["road_markings_crossing", "power_lines", "skyline_a", "skyline_b", "skyline_c", "skyline_d"]

# Main road z -16.1 .. -23.1. A lot on the apartment side has its front at z = -16.0 and
# turns 180 (faces -Z); a lot across the road has its front at z = -23.3 (yaw 0).
NEAR_FRONT, FAR_FRONT = -16.0, -23.3
DEPTH = {"house_a": 10, "house_b": 10, "house_c": 10, "shop_ramen": 10, "shop_pharmacy": 11,
         "shop_laundry": 10, "shop_izakaya": 11, "shop_closed": 9.5}
# Awnings, eaves and goods stands in front of a shop: keep them off the road.
OVERHANG = {"shop_ramen": 0.9, "shop_pharmacy": 1.0, "shop_laundry": 0.9, "shop_izakaya": 0.9, "shop_closed": 0.9}


def near(model, x):
    """A lot on the apartment side of the main road, front on the road."""
    return (model, x, NEAR_FRONT + DEPTH[model] / 2 + OVERHANG.get(model, 0.0), 180)


def far(model, x):
    """A lot across the main road, front on the road."""
    return (model, x, FAR_FRONT - DEPTH[model] / 2 - OVERHANG.get(model, 0.0), 0)


# The school gym (34 x 22 m), the evacuation shelter, turned -90 so its doors face west
# onto the school ground (the gym's +Z front becomes world -X).
SHELTER_X, SHELTER_Z = 21.5, 66.0
# The gym's sliding doors (scenes/props/gym_door.tscn, GymDoor) sit in its doorway,
# GYM_DOOR_Z in front of the gym's centre in the gym's own coordinates (see
# make_town_school.py). They stand open (start_open in gym_door.tscn).
GYM_DOOR_Z = 10.9
GYM_DOOR = (SHELTER_X - GYM_DOOR_Z, SHELTER_Z, -90)   # world x, z, yaw
# Game Clear: walking into the hall after the quake. The goal
# (scenes/world/gym_shelter_goal.tscn, GymShelterGoal) sits at the gym's origin and yaw;
# its trigger box (in the gym's own coordinates) starts 8 m inside the doorway.
GYM_GOAL = (SHELTER_X, SHELTER_Z, -90)                # world x, z, yaw
# The school gate on the back street (z 40 .. 45): a 4 m opening at x = GATE_X.
GATE_X = 0.0
# The burning house seen from the balcony (scenes/props/fire_flames.tscn, FireFlames, #97):
# flames and smoke on the roof of HouseC7 (world x, y, z).
FIRE_FLAMES = (8.9, 6.4, 13.0)
# The player's own apartment burning when they left with the gas or breaker on
# (HomeFireFlames, group home_fire, ScreenFlow / HomeFire): on the apartment roof, at 0.6 scale.
HOME_FIRE_FLAMES = (0.5, 15.6, -4.8)

# (model, x, z, yaw degrees)
BUILDINGS = [
    # Apartment side of the main road, between the side roads.
    near("house_a", -13.0), near("shop_laundry", -21.25), near("shop_closed", -28.0),
    near("house_b", 14.0), near("shop_pharmacy", 23.5),
    # Across the road: the 1019 store, a little shopping street and houses.
    ("convenience_store", 1.0, -31.8, 0),
    far("shop_ramen", -11.0), far("shop_izakaya", -18.5), far("house_a", -28.0),
    far("house_c", 15.5), far("house_b", 26.5),
    # The main road beyond the side roads (x = +-36), both sides.
    near("shop_izakaya", -42.5), near("house_b", -52.0), near("house_c", -63.5), near("house_a", -74.5),
    far("shop_closed", -42.0), far("shop_laundry", -49.5), far("house_a", -59.5), far("house_b", -70.0),
    near("shop_ramen", 42.0), near("shop_laundry", 49.5), near("house_a", 59.0), near("house_c", 70.5),
    far("shop_izakaya", 42.5), far("house_b", 51.5), far("house_c", 62.5), far("shop_pharmacy", 73.0),
    # Second row on the apartment side.
    ("house_c", -14.0, 1.5, 180), ("house_b", -25.0, 1.5, 180),
    ("house_a", 14.0, 1.5, 180), ("house_c", 25.5, 1.5, 180),
    ("house_a", -62.0, 1.5, 180), ("house_b", 59.0, 1.5, 180),
    # Third row, behind the apartment (seen from the balcony).
    ("house_a", -14.0, 14.0, 0), ("house_b", -2.0, 14.0, 0),
    ("house_c", 10.5, 14.0, 0), ("house_b", 24.0, 14.0, 0),
    ("house_c", -62.0, 14.0, 0), ("house_a", 59.0, 14.0, 0),
    # Apartment buildings behind the store row and further back.
    ("mansion_mid_a", -20.0, -47.0, 0), ("mansion_tall", 4.0, -49.0, 0), ("mansion_mid_b", 25.0, -47.0, 0),
    ("mansion_low", -52.0, -45.0, 0), ("mansion_mid_a", 54.0, -46.0, 0),
    ("mansion_mid_b", -22.0, -68.0, 0), ("mansion_low", 0.0, -67.0, 0), ("mansion_mid_a", 22.0, -69.0, 0),
    ("mansion_tall", 48.0, -70.0, 0), ("mansion_tall", -56.0, -70.0, 0),
    # Beside the side roads.
    ("mansion_low", -46.0, 8.0, 90), ("mansion_mid_a", -47.0, 30.0, 90),
    ("mansion_mid_b", 47.0, 4.0, -90), ("mansion_tall", 48.0, 30.0, -90),
    # Behind the apartment (the balcony view).
    ("mansion_low", -12.0, 31.0, 180), ("mansion_mid_a", 14.0, 33.0, 180),
    ("mansion_mid_b", -60.0, 50.0, 90), ("mansion_low", 60.0, 52.0, -90),
    ("mansion_tall", -50.0, 72.0, 180), ("mansion_low", 52.0, 76.0, 180),
    # Sakura Elementary School (the school ground fills x -33.3 .. 33.3, z 47 .. 85
    # between the side roads, see make_town_ground.py): the main building at the back
    # facing the ground, the gym on the east side with its doors towards the ground,
    # and the gate on the back street (z 40 .. 45).
    ("school_main", -12.7, 77.0, 180),
    ("school_gym", SHELTER_X, SHELTER_Z, -90), ("school_gate", GATE_X, 47.0, 180),
    ("school_choreidai", -11.0, 67.3, 180), ("school_flagpole", -17.0, 68.0, 0),
    ("school_goal", -29.0, 57.0, 90), ("school_goal", 3.0, 57.0, -90),
    ("school_tetsubo", -25.0, 50.0, 0), ("school_junglegym", -29.0, 66.0, 0),
]
# The school fence: 10 m segments along the back street (with the gate opening at
# GATE_X +- 2) and down both side roads. Where a run does not divide into 10 m, the
# last segment overlaps the one before and sits 4 cm back so the two never z-fight.
FENCE_RUNS = [((-33.3, GATE_X - 2.0), 47.0, 0), ((GATE_X + 2.0, 33.3), 47.0, 0),
              ((47.0, 77.0), -33.0, 90), ((47.0, 77.0), 33.0, 90)]
for (a, b), line, yaw in FENCE_RUNS:
    starts = [a + 10.0 * i for i in range(int((b - a) // 10.0))]
    if not starts or starts[-1] + 10.0 < b - 0.01:
        starts.append(b - 10.0)
    for i, start in enumerate(starts):
        back = 0.04 if i and start < starts[i - 1] + 10.0 - 0.01 else 0.0
        centre = start + 5.0
        if yaw == 0:
            BUILDINGS.append(("school_fence", centre, line + back, 0))
        else:
            BUILDINGS.append(("school_fence", line - back * (1 if line > 0 else -1), centre, 90))

# The evacuation route from the entrance to the school gym, about 170 m with three turns:
# west along the main road, north up the west side road (x = -36), east along the back
# street (z 40 .. 45) and in through the school gate at x = 12. The guide signs face the
# player coming along the route; the arrow is chosen from the sign's yaw and the way on
# (see sign_arrow), so a sign keeps pointing the right way if it is moved or turned.
# (x, z, yaw, the way on as a world direction (dx, dz))
EVAC_SIGNS = [
    (-1.8, -15.55, 0, (-1, 0)),      # right in front of the entrance, facing people walking out
    (-21.5, -16.45, 90, (-1, 0)),    # a short walk west of the entrance
    (17.0, -22.75, 0, (-1, 0)),      # across the road to the east: turn back west
    (-33.0, -14.7, 90, (0, 1)),      # corner of the west side road: turn north
    (-33.2, 20.0, 180, (0, 1)),      # half way up the side road: straight on
    (-33.0, 38.3, 180, (1, 0)),      # corner of the back street: turn east
    (GATE_X + 3.2, 46.0, -90, (0, 1)),   # at the school gate: turn in
]
EVAC_MAP_BOARD = (-24.5, -16.25, 180)   # area map on the sidewalk, facing the main road
# The route as a line (x, z) from the entrance to the gym doors, for the phone map
# (make_phone_map.py) and walk tests.
EVAC_ROUTE = [(0.0, -14.0), (0.0, -18.0), (-36.0, -18.0), (-36.0, 42.5), (GATE_X, 42.5),
              (GATE_X, 47.0), (GATE_X, SHELTER_Z), (GYM_DOOR[0] - 1.2, SHELTER_Z)]


def sign_arrow(yaw, way):
    """The arrow a sign must show: the way on in the sign's own frame (viewer at +Z)."""
    a = math.radians(yaw)
    right = (math.cos(a), -math.sin(a))      # model +X in world (x, z)
    front = (math.sin(a), math.cos(a))       # model +Z in world
    lx = way[0] * right[0] + way[1] * right[1]
    lz = way[0] * front[0] + way[1] * front[1]
    if abs(lx) >= abs(lz):
        return "evac_sign_right" if lx > 0 else "evac_sign_left"
    if lz < 0:
        return "evac_sign_up"
    raise ValueError("a sign cannot point back at the viewer: turn it")


BUILDINGS += [(sign_arrow(yaw, way), x, z, yaw) for x, z, yaw, way in EVAC_SIGNS]
BUILDINGS.append(("evac_map_board",) + EVAC_MAP_BOARD)

STREET_PROPS = [
    # Street lamps: the arm points +Z, so the apartment side turns 180 to reach over the road.
    ("street_lamp", -62.0, -16.35, 180), ("street_lamp", -45.0, -16.35, 180),
    ("street_lamp", -28.0, -16.35, 180), ("street_lamp", -11.0, -16.35, 180),
    ("street_lamp", 12.0, -16.35, 180), ("street_lamp", 29.0, -16.35, 180),
    ("street_lamp", 46.0, -16.35, 180), ("street_lamp", 63.0, -16.35, 180),
    ("street_lamp", -62.5, -22.85, 0), ("street_lamp", -19.0, -22.85, 0),
    ("street_lamp", 13.0, -22.85, 0), ("street_lamp", 56.0, -22.85, 0),
    # Street lamps along the side roads (arm towards the road).
    ("street_lamp", -33.3, 6.0, -90), ("street_lamp", -33.3, 26.0, -90), ("street_lamp", -33.3, -40.0, -90),
    ("street_lamp", -22.0, 39.65, 0), ("street_lamp", -6.0, 45.35, 180),
    ("street_lamp", 8.0, 39.65, 0), ("street_lamp", 24.0, 45.35, 180),
    ("street_lamp", 33.3, 6.0, 90), ("street_lamp", 33.3, 26.0, 90), ("street_lamp", 33.3, -40.0, 90),
    # Utility poles every 25 m on both sides, with wires between them on the far side.
    ("utility_pole", -55.0, -22.85, 0), ("utility_pole", -30.0, -22.85, 0), ("utility_pole", -5.0, -22.85, 0),
    ("utility_pole", 20.0, -22.85, 0), ("utility_pole", 45.0, -22.85, 0), ("utility_pole", 70.0, -22.85, 0),
    ("utility_pole", -42.5, -16.35, 180), ("utility_pole", -17.5, -16.35, 180), ("utility_pole", 7.5, -16.35, 180),
    ("utility_pole", 32.5, -16.35, 180), ("utility_pole", 57.5, -16.35, 180),
    # Traffic lights at the two crossings with the side roads, and zebra crossings.
    ("traffic_light", -33.2, -23.4, 0), ("traffic_light", 38.7, -16.3, 180),
    # Curve mirrors and guard rails at the crossings.
    ("curve_mirror", -33.4, -15.6, 225), ("curve_mirror", 33.4, -15.6, 135),
    ("curve_mirror", -38.7, -23.7, 315), ("curve_mirror", 38.7, -23.7, 45),
    ("guardrail", -33.35, 10.0, -90), ("guardrail", -33.35, 14.0, -90),
    ("guardrail", 33.35, 10.0, 90), ("guardrail", 33.35, 14.0, 90),
    # Vending machines: by the apartment approach, beside the store and by the shops.
    ("vending_machine", -4.9, -15.4, 180), ("vending_machine", -6.9, -25.4, 0),
    ("vending_machine", -32.3, -15.7, 180), ("vending_machine", 32.8, -24.0, 0),
    # Bicycles, parked cars and a garbage station.
    ("bicycle_rack", -4.2, -12.3, 90),
    ("car_kei", -1.8, -26.8, 90), ("car_sedan", 1.0, -26.8, 90),
    ("car_sedan", 19.7, -27.5, 90), ("car_kei", -67.7, -11.8, 90),
    ("car_sedan", 31.0, -11.0, 90),
    ("garbage_station", 29.8, -15.5, 180),
]

DECOR_PLACES = [
    # Zebra crossings: in front of the apartment and at the two side-road crossings.
    ("road_markings_crossing", -1.5, -19.6, 0),
    ("road_markings_crossing", -31.3, -19.6, 0), ("road_markings_crossing", 31.3, -19.6, 180),
    # Wires between the far-side utility poles (origin = the first pole, span 25 m along +X).
    ("power_lines", -55.0, -22.85, 0), ("power_lines", -30.0, -22.85, 0), ("power_lines", -5.0, -22.85, 0),
    ("power_lines", 20.0, -22.85, 0), ("power_lines", 45.0, -22.85, 0),
    ("power_lines", -42.5, -16.35, 0), ("power_lines", -17.5, -16.35, 0), ("power_lines", 7.5, -16.35, 0),
    ("power_lines", 32.5, -16.35, 0),
]

# The far skyline: a ring of cheap towers outside the playable area, facing the town,
# so there is no empty horizon in any direction.
SKYLINE_RING = []
for i in range(22):
    ang = i * 360.0 / 22 + 7.0
    r = 100.0 + (i % 3) * 9.0
    x = r * math.sin(math.radians(ang))
    z = r * math.cos(math.radians(ang))
    SKYLINE_RING.append(("skyline_" + "abcd"[(i * 3) % 4], round(x, 1), round(z, 1), round(ang + 180.0, 1)))
DECOR_PLACES += SKYLINE_RING

# People walking around the town at night (scenes/props/pedestrian.tscn, Pedestrian):
# (variant, loop of waypoints (x, z), speed m/s, start offset m along the loop).
# Variants (Pedestrian.MODELS, docs/models/make_people.py): 0 office man, 1 office woman,
# 2 grandma, 3 high school boy, 4 parka, 5 office man B (grey suit), 6 office woman B,
# 7 high school girl (sailor uniform), 8 dad, 9 mom, 10 child boy, 11 child girl,
# 12 grandpa (cane), 13 young woman, 14 worker (hi-vis vest).
# The routes keep to the white-line walking strips at the road edges (z -16.85 / -17.05 and
# -22.1 / -22.35, clear of the car lanes at z -18.6 / -20.6, the lamp
# and pole line at z -16.35 / -22.85 and of the evacuation signs), the 1019 store's
# forecourt, the side roads (strips x +-36.95 / +-37.6, clear of the car lanes at
# x -34.75 / 34.75) and the back street (z 41.3 / 43.7); a loop of two points walks there and back. Lines on the main road may cross
# x = 0 (the apartment entrance): after the quake everyone stands still until the player
# comes out, then runs off within a few seconds.
PEDESTRIANS = [
    # Main road, apartment side (z -16.8 / -17.05).
    (5, [(-30.0, -16.85), (28.0, -16.85)], 1.4, 5.0),
    (7, [(26.0, -17.05), (-22.0, -17.05)], 1.3, 30.0),
    (2, [(-31.3, -16.85), (-1.5, -16.85), (-1.5, -22.1), (-31.3, -22.1)], 1.05, 30.0),  # round the crossings
    (12, [(4.0, -16.85), (24.0, -16.85)], 0.95, 9.0),
    (13, [(-60.0, -16.85), (-40.0, -16.85)], 1.2, 4.0),
    (4, [(-34.0, -17.05), (-8.0, -17.05)], 1.35, 10.0),
    (14, [(40.0, -17.05), (65.0, -17.05)], 1.4, 7.0),
    (3, [(-12.0, -16.85), (12.0, -16.85)], 1.45, 15.0),
    (6, [(10.0, -16.85), (30.0, -16.85)], 1.2, 2.0),
    (2, [(45.0, -16.85), (60.0, -16.85)], 0.9, 3.0),
    (8, [(15.0, -16.85), (35.0, -16.85)], 1.3, 9.0),
    (4, [(-50.0, -17.05), (-65.0, -17.05)], 1.25, 3.0),
    (7, [(-14.0, -16.85), (-28.0, -16.85)], 1.4, 4.0),
    # Main road, far side (z -22.0 / -22.35), past the shops.
    (13, [(30.0, -22.35), (-27.0, -22.35)], 1.25, 20.0),
    (14, [(2.0, -22.1), (30.0, -22.1)], 1.3, 14.0),
    (5, [(-60.0, -22.35), (-40.0, -22.35)], 1.35, 8.0),
    (2, [(-30.0, -22.1), (-10.0, -22.1)], 1.0, 12.0),
    (7, [(40.0, -22.1), (68.0, -22.1)], 1.5, 11.0),
    (4, [(-24.0, -22.35), (-4.0, -22.35)], 1.3, 2.0),
    (6, [(50.0, -22.35), (36.0, -22.35)], 1.15, 4.0),
    (1, [(-45.0, -22.1), (-70.0, -22.1)], 1.2, 9.0),
    (12, [(20.0, -22.1), (5.0, -22.1)], 0.85, 2.0),
    (0, [(-6.0, -22.35), (14.0, -22.35)], 1.35, 13.0),
    (3, [(-16.0, -22.1), (6.0, -22.1)], 1.5, 5.0),
    (13, [(8.0, -22.35), (-12.0, -22.35)], 1.2, 16.0),
    # In front of the 1019 store (its forecourt, z -24 .. -29).
    (1, [(-4.0, -24.3), (10.0, -24.3)], 1.15, 3.0),
    (10, [(4.0, -28.6), (9.0, -28.6)], 0.8, 1.0),
    (9, [(9.5, -27.2), (5.5, -27.2)], 0.75, 2.5),
    # West side road (x = -36).
    (3, [(-37.6, -14.0), (-37.6, 36.0)], 1.35, 12.0),
    (14, [(-36.95, 30.0), (-36.95, -12.0)], 1.4, 20.0),
    (2, [(-37.6, 0.0), (-37.6, 25.0)], 0.9, 5.0),
    (13, [(-36.95, 5.0), (-36.95, 38.0)], 1.2, 15.0),
    # East side road (x = +36).
    (4, [(37.6, 34.0), (37.6, -14.0)], 1.3, 8.0),
    (6, [(36.95, -12.0), (36.95, 30.0)], 1.2, 25.0),
    (7, [(37.6, 0.0), (37.6, 38.0)], 1.45, 3.0),
    # Back street, school side (z 40 .. 45).
    (0, [(-30.0, 41.3), (30.0, 41.3)], 1.4, 40.0),
    (12, [(25.0, 43.7), (-25.0, 43.7)], 0.95, 20.0),
    (1, [(-28.0, 43.7), (-5.0, 43.7)], 1.2, 10.0),
    (5, [(5.0, 41.3), (28.0, 41.3)], 1.3, 6.0),
    (0, [(-20.0, 41.3), (-8.0, 41.3)], 1.25, 3.0),
]
# Friends and families walking together: (variants, loop of waypoints (x, z), speed, start
# offset, spacing, people per row). Each member walks the same loop shifted sideways
# (`spacing` apart, `per_row` side by side; further rows follow ROW_GAP behind) and, after
# the quake, runs the leader's evacuation route side by side with the others (same
# reaction delay, the group's slowest pace). On the main road the walking strips are
# narrow (z -16.85 .. -17.05 and -22.1 .. -22.35, clear of the car lanes), so groups there
# walk in single file (per_row 1). Appended to PEDESTRIANS; PEDESTRIAN_GROUPS lists the
# indices.
WALKING_GROUPS = [
    ((0, 1), [(-22.0, -16.95), (8.0, -16.95)], 1.2, 12.0, 0.0, 1),       # a couple, apartment side
    ((3, 3, 3), [(-26.0, -22.22), (2.0, -22.22)], 1.4, 6.0, 0.0, 1),     # students, far side
    ((4, 1), [(-37.0, 30.0), (-37.0, -8.0)], 1.25, 9.0, 0.7, 2),          # west side road
    ((3, 3), [(-24.0, 42.5), (22.0, 42.5)], 1.45, 18.0, 0.7, 2),          # back street
    ((0, 4, 1), [(18.0, -16.95), (44.0, -16.95)], 1.25, 4.0, 0.0, 1),    # three office workers, east
    # Families: each child walks beside a parent (pairs side by side, rows one behind the
    # other) and they run together at the child's pace after the quake.
    ((8, 10, 9, 11), [(-14.0, -16.97), (20.0, -16.97)], 1.1, 8.0, 0.35, 2),   # family of four, apartment side
    ((9, 11), [(-28.0, -22.25), (-2.0, -22.25)], 1.0, 3.0, 0.3, 2),          # mother and daughter, far side
    ((8, 9, 11, 10), [(-37.0, -6.0), (-37.0, 34.0)], 1.1, 14.0, 0.7, 2),    # family of four, west side road
    ((12, 2), [(20.0, 42.5), (-18.0, 42.5)], 0.85, 6.0, 0.7, 2),            # grandparents, back street
]
GROUP_SPACING = 0.7
ROW_GAP = 0.9                  # metres between the rows of a group (single file: between people)
GROUP_SQUEEZE = 0.35           # their spacing through the gate, on the school ground
PEDESTRIAN_GROUPS = []
for _variants, _loop, _speed, _offset, _spacing, _per_row in WALKING_GROUPS:
    _dx, _dz = _loop[1][0] - _loop[0][0], _loop[1][1] - _loop[0][1]
    _n = math.hypot(_dx, _dz)
    _px, _pz = -_dz / _n, _dx / _n
    _members = []
    for _k, _v in enumerate(_variants):
        _row, _col = divmod(_k, _per_row)
        _in_row = min(_per_row, len(_variants) - _row * _per_row)
        _lat = (_col - (_in_row - 1) / 2.0) * _spacing
        _members.append((len(PEDESTRIANS), _lat, (_px * _lat, _pz * _lat)))
        PEDESTRIANS.append((_v, [(round(x + _px * _lat, 2), round(z + _pz * _lat, 2)) for x, z in _loop], _speed,
                            round(_offset - _row * ROW_GAP, 2)))
    PEDESTRIAN_GROUPS.append(_members)
GROUP_OF = {m[0]: members[0][0] for members in PEDESTRIAN_GROUPS for m in members}

PEDESTRIAN_SCENE = "res://scenes/props/pedestrian.tscn"
TOWN_EVACUATION_SCENE = "res://scenes/world/town_evacuation.tscn"

# After the quake everyone stands still where they are. When the player reaches the ground
# floor of the apartment building, TownEvacuation (scripts/world/town_evacuation.gd) calls
# start_evacuation() on the group "town_evacuees" and, after a reaction delay each
# (0 .. 5 s, so they set off spread out), they RUN to the school gym and straight in: along
# the main road to a side road (main-road people west of x = 14 take the west one, like the
# player), up it to the back street, along it to the school gate, through it, across the
# school ground to the open gym doors, in through the doorway and on to their own mat.
# The crowd is scattered, not a column: every route point is drawn at random (seeded per
# person) across the usable width of the street there, so people drift across the road,
# cut the corners differently and overtake each other (different speeds); friends
# (WALKING_GROUPS) run side by side. Each choice is checked against the building, fence and
# street-prop footprints (route_is_clear) and drawn again if it would touch one.
# Bands (world metres) they may run in, clear of walls, fences, lamp posts and sign posts.
# Cars stop in their lanes during the quake (main road lanes z -18.6 / -20.6, side road
# lanes x -34.75 / 34.75, pulled 0.3 m to the left) wherever they happen to be; a running
# Pedestrian steps round a stopped car it meets (Pedestrian._avoid_cars), and the bands
# keep most of the crowd off the lanes: the main road band is centred between them.
MAIN_ROAD_RUN_Z = -19.6       # the middle of the main road, between the car lanes
MAIN_ROAD_BAND = 2.2          # +- around MAIN_ROAD_RUN_Z (the road is z -23.1 .. -16.1)
SIDE_BAND_WEST = (-40.0, -34.0)    # west side road (x -38.5 .. -33.5) and its paved edge
SIDE_BAND_EAST = (34.0, 40.0)      # east side road
SIDE_BAND_CORNER_Z = -3.0     # south of this the corner shops stand 1.5 m closer
SIDE_BAND_CORNER_EDGE = 38.4
BACK_BAND = (40.4, 44.6)      # the back street (z 40 .. 45), inside the lamp line
EVAC_SIDE_SPLIT_X = 14.0      # main-road people west of this run to the west side road
RUN_SPEEDS = {0: (3.8, 5.0), 1: (3.8, 4.8), 2: (2.2, 2.6), 3: (4.5, 5.5), 4: (3.8, 5.0),   # by variant
              5: (3.8, 5.0), 6: (3.8, 4.8), 7: (4.2, 5.2), 8: (4.0, 5.0), 9: (3.5, 4.5),
              10: (2.8, 3.6), 11: (2.6, 3.4), 12: (2.0, 2.4), 13: (3.8, 4.8), 14: (4.2, 5.2)}
REACTION_DELAY = (0.0, 5.0)
BODY_CLEARANCE = 0.45         # body radius plus a margin, kept from every footprint
GATE_Z = 47.0
# The 4 m gate opening is x GATE_X -2 .. 2; its posts stand at +-2.3 (0.6 m thick).
GATE_LANE = 1.3


def _jitter(i, salt, lo, hi):
    """A fixed pseudo-random number in lo .. hi for pedestrian i (no random module)."""
    v = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
    return lo + (v - math.floor(v)) * (hi - lo)


def _footprints():
    """Oriented boxes of everything solid on the ground: (cx, cz, ux, uz, hx, hz) with the
    box's local x axis (ux, uz) in world space and its half sizes."""
    out = []
    for model, x, z, yaw in BUILDINGS + STREET_PROPS:
        boxes = COLLISION.get(model) or PROPS.get(model) or []
        a = math.radians(yaw)
        ca, sa = math.cos(a), math.sin(a)
        for (sx, sy, sz), (bx, by, bz) in boxes:
            if by - sy / 2 > 1.5:          # high up (roof space, lintel): not in the way
                continue
            wx = x + bx * ca + bz * sa
            wz = z - bx * sa + bz * ca
            out.append((wx, wz, ca, -sa, sx / 2, sz / 2))
    return out


FOOTPRINTS = None
# While planning a group's shared route: how far the friends run either side of it. The
# bands shrink by this much and the footprints are kept this much further away.
_GROUP_HALF_WIDTH = 0.0
# Draws a group's route again (other random picks) when a friend's way would be blocked.
_REPLAN = 0


def point_is_clear(x, z, margin=BODY_CLEARANCE):
    global FOOTPRINTS
    if FOOTPRINTS is None:
        FOOTPRINTS = _footprints()
    for cx, cz, ux, uz, hx, hz in FOOTPRINTS:
        dx, dz = x - cx, z - cz
        lx = dx * ux + dz * uz
        lz = -dx * uz + dz * ux
        if abs(lx) < hx + margin and abs(lz) < hz + margin:
            return False
    return True


def route_is_clear(a, b, margin=None):
    """True if a body walking straight from a to b touches no footprint."""
    if margin is None:
        margin = BODY_CLEARANCE + _GROUP_HALF_WIDTH
    n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 0.15))
    return all(point_is_clear(a[0] + (b[0] - a[0]) * t / n, a[1] + (b[1] - a[1]) * t / n, margin)
               for t in range(n + 1))


def _pick(i, salt, prev, sample, tries=200):
    """The first sample(rand) whose straight way from prev is clear. rand(lo, hi) draws
    the next seeded number for pedestrian i. A sample may be a list of points (a chain)."""
    for k in range(tries):
        state = [0]

        def rand(lo, hi):
            state[0] += 1
            return _jitter(i, salt * 101 + k * 7 + state[0] * 13 + _REPLAN * 997, lo, hi)
        p = sample(rand)
        chain = list(p) if isinstance(p, list) else [p]
        if all(route_is_clear(a, b) for a, b in zip(([prev] if prev else [chain[0]]) + chain[:-1], chain)):
            return p
    raise SystemExit("pedestrian %d: no clear route point (salt %d) after %r" % (i, salt, prev))


def _side_band(side, z):
    lo, hi = SIDE_BAND_WEST if side < 0 else SIDE_BAND_EAST
    if z < SIDE_BAND_CORNER_Z:
        if side < 0:
            lo = -SIDE_BAND_CORNER_EDGE
        else:
            hi = SIDE_BAND_CORNER_EDGE
    return lo + _GROUP_HALF_WIDTH, hi - _GROUP_HALF_WIDTH


def _main_band():
    return MAIN_ROAD_BAND - _GROUP_HALF_WIDTH


def _back_band():
    return BACK_BAND[0] + _GROUP_HALF_WIDTH, BACK_BAND[1] - _GROUP_HALF_WIDTH


def _main_road_points(i, xs, side):
    """Drift points along the middle of the main road towards the side road `side` (-1 west,
    1 east) from the far end of the loop, then the turn into the side road.
    Returns (points, cross z)."""
    corner = 36.0 * side
    cross_z = round(MAIN_ROAD_RUN_Z + _jitter(i, 21, -_main_band(), _main_band()), 2)
    # Between the side roads they come from the corner's inner side and may cut it.
    inner = abs((min(xs) + max(xs)) / 2) < 36.0
    way = side if inner else -side
    x = min(xs) if way > 0 else max(xs)
    pts = []
    k = 0
    while True:
        x += way * _jitter(i, 30 + k, 7.0, 14.0)
        if (corner - x) * way <= 7.0:
            break
        pts.append((round(x, 2), round(MAIN_ROAD_RUN_Z + _jitter(i, 40 + k, -_main_band(), _main_band()), 2)))
        k += 1
    prev = pts[-1] if pts else None
    band = _main_band()
    if inner:
        # The last point on the main road, 1 .. 7 m before the side road's middle, then
        # diagonally onto the side road (some take the corner wide, some cut it).
        reach = 2.5 if _GROUP_HALF_WIDTH else 7.0
        turn = _pick(i, 50, prev, lambda r: [
            (round(corner - way * r(1.0, reach), 2), round(MAIN_ROAD_RUN_Z + r(-band, band), 2)),
            _side_point(side, r(-14.0, -7.0), r)])
    else:
        lo, hi = _side_band(side, MAIN_ROAD_RUN_Z)
        turn = _pick(i, 50, prev, lambda r: [
            (round(r(lo, hi), 2), round(MAIN_ROAD_RUN_Z + r(-band, band), 2)),
            _side_point(side, r(-14.0, -7.0), r)])
    pts += turn
    return pts, cross_z


def _side_point(side, z, r):
    lo, hi = _side_band(side, z)
    return (round(r(lo, hi), 2), round(z, 2))


def _side_road_points(i, side, z_from, prev):
    """Drift points up the side road from z_from, then round the corner into the back street."""
    pts = []
    z = z_from
    k = 0
    while True:
        z += _jitter(i, 60 + k, 8.0, 13.0)
        if z > 33.0:
            break
        p = _pick(i, 70 + k, prev, lambda r, zz=z: _side_point(side, zz, r))
        pts.append(p)
        prev = p
        k += 1
    # The corner: the last point on the side road (up to z 39), then into the back street.
    z0 = max(prev[1] + 2.0, 31.0)
    p = _pick(i, 90, prev, lambda r: _side_point(side, r(z0, 39.0), r))
    pts.append(p)
    q = _pick(i, 91, p, lambda r: (round(side * r(26.0, 34.5), 2), round(r(*_back_band()), 2)))
    pts.append(q)
    return pts


def _back_street_points(i, x_from, prev):
    """Drift points along the back street from x_from to just before the gate."""
    pts = []
    side = -1 if x_from < GATE_X else 1
    x = x_from
    k = 0
    while True:
        x -= side * _jitter(i, 100 + k, 7.0, 12.0)
        if (x - GATE_X) * side < 8.0:
            break
        p = _pick(i, 110 + k, prev, lambda r, xx=x: (round(xx, 2), round(r(*_back_band()), 2)))
        pts.append(p)
        prev = p
        k += 1
    return pts


def _school_points(i, prev, door_lane):
    """In front of the gate, through it, across the school ground to the gym doors.
    Returns (points, index of the gate point)."""
    pts = []
    # In front of the gate, on the side they come from (back-street people: anywhere).
    lo, hi = -4.0, 4.0
    if prev is not None:
        lo, hi = (-4.0, 1.5) if prev[0] < GATE_X else (-1.5, 4.0)
    p = _pick(i, 120, prev, lambda r: (round(GATE_X + r(lo, hi), 2), round(r(42.0, 45.4), 2)))
    pts.append(p)
    # Then past the football goal (x 2.25 .. 3.75, z 54.5 .. 59.5), west or east of it.
    west = _jitter(i, 125, 0.0, 1.0) < 0.4
    h = _GROUP_HALF_WIDTH
    g = _pick(i, 121, p, lambda r: (round(GATE_X + r(-GATE_LANE + h, (GATE_LANE if west else 0.6) - h), 2), GATE_Z))
    gate_index = len(pts)
    pts.append(g)
    a = _pick(i, 122, g, lambda r: (round(GATE_X + (r(-1.5, 1.0 - h) if west else r(4.5 + h, 6.8 + h)), 2),
                                    round(r(49.5 if west else 50.5, 53.0), 2)))
    pts.append(a)
    b = _pick(i, 123, a, lambda r: (round(r(0.0, 1.5), 2), round(r(60.5, 63.0), 2)) if west
              else (round(r(4.4 + h, 8.8), 2), round(r(57.0, 61.3), 2)))
    pts.append(b)
    out_x, out_z = gym_to_world(door_lane, GYM_OUT_Z)
    c = _pick(i, 124, b, lambda r: (round(out_x - r(1.0, 4.5), 2), round(out_z + r(-0.8, 0.8), 2)))
    if not route_is_clear(c, (out_x, out_z), BODY_CLEARANCE):
        raise SystemExit("pedestrian %d: blocked in front of the gym doors" % i)
    pts += [c, (out_x, out_z)]
    return pts, gate_index


def _shift_route(route, lateral, squeeze_from):
    """The route moved sideways by `lateral` metres (left of the way on), corner by corner;
    from point squeeze_from on (in front of the school gate) only by a third of that."""
    out = []
    for k, (x, z) in enumerate(route):
        lat = lateral if k < squeeze_from else lateral * GROUP_SQUEEZE
        a = route[max(0, k - 1)]
        b = route[min(len(route) - 1, k + 1)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        n = math.hypot(dx, dz) or 1.0
        out.append((round(x - dz / n * lat, 2), round(z + dx / n * lat, 2)))
    return out


def _evac_plan(i):
    """(evac route points, cross z or None, gate index, door lane) for a leader / single."""
    variant, points, _speed, _offset = PEDESTRIANS[i]
    xs = [p[0] for p in points]
    zs = [p[1] for p in points]
    door_lane = round(_jitter(i, 7, -GYM_LANE, GYM_LANE), 2)
    cross_z = None
    if max(zs) < 0:                       # main road: cross to its middle, along it, up a side road
        side = -1 if (min(xs) + max(xs)) / 2 < EVAC_SIDE_SPLIT_X else 1
        route, cross_z = _main_road_points(i, xs, side)
        route += _side_road_points(i, side, route[-1][1], route[-1])
        route += _back_street_points(i, route[-1][0], route[-1])
    elif max(zs) < 39.0:                  # a side road: along it, then the back street
        side = -1 if xs[0] < 0 else 1
        first = _pick(i, 59, None, lambda r: _side_point(side, min(zs), r))
        route = [first] + _side_road_points(i, side, min(zs), first)
        route += _back_street_points(i, route[-1][0], route[-1])
    else:                                 # the back street: straight on to the gate
        route = []
    # Friends squeeze together through the gate and across the school ground (_shift_route
    # narrows their spacing from the point before the gate on).
    global _GROUP_HALF_WIDTH
    half, _GROUP_HALF_WIDTH = _GROUP_HALF_WIDTH, 0.0
    school, gate_index = _school_points(i, route[-1] if route else None, door_lane)
    _GROUP_HALF_WIDTH = half
    gate_index += len(route)
    return route + school, cross_z, gate_index, door_lane


def _group_plans(group, attempt):
    """Plans for the friends in `group` (leader first), or None if a friend's way is blocked."""
    global _GROUP_HALF_WIDTH, _REPLAN
    i = group[0][0]
    _GROUP_HALF_WIDTH = max(abs(lat) for _m, lat, _o in group)
    _REPLAN = attempt
    try:
        route, cross_z, ghost, lane = _evac_plan(i)
    finally:
        _GROUP_HALF_WIDTH, _REPLAN = 0.0, 0
    run = min(_jitter(m, 5, *RUN_SPEEDS[PEDESTRIANS[m][0]]) for m, _lat, _off in group)
    delay = _jitter(i, 6, *REACTION_DELAY)
    plans = {}
    for m, lat, (ox, oz) in group:
        # Sideways the same way as on the walking loop (the first leg decides the side).
        (ax, az), (bx, bz) = route[0], route[1]
        left = (-(bz - az), bx - ax)
        sign = 1.0 if left[0] * ox + left[1] * oz >= 0 else -1.0
        moved = _shift_route(route, sign * math.hypot(ox, oz), ghost - 1)
        out_lane = round(max(-1.5, min(1.5, lane + lat * GROUP_SQUEEZE)), 2)
        moved[-1] = gym_to_world(out_lane, GYM_OUT_Z)
        for a, b in zip(moved, moved[1:]):
            if not route_is_clear(a, b, BODY_CLEARANCE - 0.1):
                return None
        plans[m] = dict(route=moved, cross_z=None if cross_z is None else round(cross_z + oz, 2),
                        ghost=ghost, lane=out_lane, run=run * _jitter(m, 12, 0.99, 1.01),
                        delay=delay + _jitter(m, 13, 0.0, 0.25))
    return plans


def evac_plans():
    """{pedestrian index: dict(route, cross_z, ghost, lane, run, delay)}: friends share the
    leader's route, moved sideways as they walked, and the slowest member's pace."""
    plans = {}
    for i, (variant, _points, _speed, _offset) in enumerate(PEDESTRIANS):
        if GROUP_OF.get(i, i) != i:
            continue
        group = [g for g in PEDESTRIAN_GROUPS if g[0][0] == i]
        if not group:
            route, cross_z, ghost, lane = _evac_plan(i)
            plans[i] = dict(route=route, cross_z=cross_z, ghost=ghost, lane=lane,
                            run=_jitter(i, 5, *RUN_SPEEDS[variant]), delay=_jitter(i, 6, *REACTION_DELAY))
            continue
        for attempt in range(20):
            members = _group_plans(group[0], attempt)
            if members:
                plans.update(members)
                break
        else:
            raise SystemExit("group of %d: no clear shared route" % i)
    return plans


# Into the gym, straight on from the run: through the open doorway (gym x -2 .. 2 at z 10.9,
# gym_shelter_layout.py) in the person's own lane (GYM_LANE metres either side of the
# middle), walking from the doorway on, down the centre aisle (x -1.6 .. 1.6) to the aisle
# in front of their row, along it and onto their own mat, where they sit facing the aisle.
# The first to arrive get the mats furthest in. Left free: the row against the back wall
# (reached only over the partitions) and the family spaces either side of the centre
# aisle just inside the doors (the player's way in).
GYM_DOOR_IN_Z = 10.9          # model z of the doorway (the door leaves)
GYM_IN_Z = 9.6                # model z just inside the doorway
GYM_OUT_Z = 12.1              # model z in front of the doors outside (world x 9.4)
GYM_LANE = 1.2
GYM_WALK_SPEEDS = {0: 1.9, 1: 1.8, 2: 1.5, 3: 2.0, 4: 1.9, 5: 1.9, 6: 1.8, 7: 2.0, 8: 1.9,   # by variant
                   9: 1.8, 10: 1.6, 11: 1.5, 12: 1.4, 13: 1.8, 14: 1.9}   # (elderly and children: slower)
GYM_SEAT_BACK = 0.3           # hips this far from the mat centre towards the pillow


def gym_to_world(x, z):
    """A point in the gym's own coordinates (x, z) in the neighbourhood (yaw -90)."""
    return (round(SHELTER_X - z, 3), round(SHELTER_Z + x, 3))


def gym_mats():
    """The mats the evacuees sit on: (mx, mz, head, aisle z) in gym coordinates."""
    mats = []
    for sp in SHELTER.layout():
        aisle = SHELTER.AISLE_Z[(sp["pair"], sp["row"])]
        if aisle is None:
            continue
        if sp["pair"] == len(SHELTER.ROWS) - 1 and sp["row"] == 1 and sp["cx"] in SHELTER.CENTRE_COLS:
            continue
        for mx, mz, _mi, _pillow, _blanket in sp["mats"]:
            mats.append((mx, mz, sp["head"], aisle))
    return mats


def _gym_inside_length(mat):
    mx, mz, head, aisle = mat
    return abs(GYM_IN_Z - aisle) + abs(mx) + abs(aisle - mz)


def _route_length(points):
    return sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(points, points[1:]))


def arrival_time(i, plan):
    """Rough seconds from start_evacuation() to the gym doors, starting from the middle
    of the walking loop (the points behind them are skipped as in Pedestrian)."""
    pts = PEDESTRIANS[i][1]
    mid = (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))
    route = plan["route"]
    start = mid if plan["cross_z"] is None else (mid[0], plan["cross_z"])
    first = 0
    while first + 1 < len(route) and math.dist(start, route[first + 1]) <= math.dist(route[first], route[first + 1]):
        first += 1
    return plan["delay"] + (math.dist(mid, start) + _route_length([start] + route[first:])) / plan["run"]


def gym_assignments(plans):
    """{pedestrian index: mat}: the first to arrive get the mats furthest in."""
    mats = sorted(gym_mats(), key=_gym_inside_length)
    if len(mats) < len(PEDESTRIANS):
        raise SystemExit("not enough gym mats: %d for %d people" % (len(mats), len(PEDESTRIANS)))
    mats = mats[:len(PEDESTRIANS)][::-1]          # the nearest ones, furthest first
    order = sorted(range(len(PEDESTRIANS)), key=lambda i: arrival_time(i, plans[i]))
    return {i: mats[rank] for rank, i in enumerate(order)}


def pedestrian_gym_route(i, lane, mat):
    """(world points from the doorway to the seat, seat yaw)."""
    mx, mz, head, aisle = mat
    seat_z = mz + head * GYM_SEAT_BACK
    inside = [(lane, GYM_DOOR_IN_Z), (lane, GYM_IN_Z)]
    if aisle > GYM_IN_Z - 3.0:            # the open floor just inside the doors
        inside.append((mx, aisle))
    else:                                 # down the centre aisle, then along the row's aisle
        inside += [(max(-1.0, min(1.0, lane * 0.8)), aisle), (mx, aisle)]
    inside.append((mx, seat_z))
    route = [gym_to_world(px, pz) for px, pz in inside]
    # Facing the aisle (away from the pillow): model yaw 0 is +z; the gym is turned -90.
    model_yaw = 0.0 if head < 0 else math.pi
    seat_yaw = math.atan2(math.sin(model_yaw - math.pi / 2), math.cos(model_yaw - math.pi / 2))
    return route, seat_yaw + _jitter(i, 8, -0.3, 0.3)


def _vec3s(points):
    return "PackedVector3Array(%s)" % ", ".join("%g, 0, %g" % p for p in points)


def pedestrian_nodes():
    """Nodes for the Pedestrians group (the ext_resource id is "1_pedestrian")."""
    lines = ['[node name="Pedestrians" type="Node3D" parent="."]', ""]
    plans = evac_plans()
    mats = gym_assignments(plans)
    for i, (variant, points, speed, offset) in enumerate(PEDESTRIANS):
        plan = plans[i]
        gym_route, seat_yaw = pedestrian_gym_route(i, plan["lane"], mats[i])
        lines += ['[node name="Pedestrian%d" parent="Pedestrians" instance=ExtResource("1_pedestrian")]' % (i + 1),
                  "transform = %s" % xform(0, points[0][0], 0, points[0][1]),
                  "variant = %d" % variant,
                  "waypoints = %s" % _vec3s(points),
                  "walk_speed = %g" % speed,
                  "start_offset = %g" % offset,
                  "evac_route = %s" % _vec3s(plan["route"]),
                  "run_speed = %.2f" % plan["run"]]
        if plan["cross_z"] is not None:
            lines += ["evac_cross = true", "evac_cross_z = %g" % plan["cross_z"]]
        lines += ["reaction_delay = %.2f" % plan["delay"],
                  "evac_ghost_index = %d" % plan["ghost"],
                  "gym_route = %s" % _vec3s(gym_route),
                  "gym_walk_speed = %.2f" % (GYM_WALK_SPEEDS[variant] * _jitter(i, 10, 0.92, 1.05)),
                  "seat_yaw = %.3f" % seat_yaw,
                  "sit_style = %d" % (1 if _jitter(i, 11, 0.0, 1.0) < 0.35 else 0), ""]
    return lines


# Cars driving through the town (scenes/props/moving_car.tscn, MovingCar). Japan drives on
# the LEFT: on the main road (z -16.1 .. -23.1, centre -19.6) a car heading +X keeps to the
# lane at z -20.6 and one heading -X to z -18.6 (the lanes keep to the middle of the road so
# the white-line walking strips at its edges, z -16.85 / -17.05 and -22.1 / -22.35, stay clear,
# also once they pull over 0.3 m in the quake; stopped cars side by side leave 0.6 m between them); on the side roads (x = +-36, 5 m wide) a
# car heading +Z keeps to x = centre + 1.25, one heading -Z to x = centre - 1.25. Only the
# west side road's northbound lane (x -34.75) and the east side road's southbound lane
# (x 34.75) are used: the pedestrians walk the other edge (x -37.6 / 37.6). Every route
# starts and ends at the end of a road (+-80), outside the boundary walls, where the car
# is hidden and jumps back to the start. Corners are rounded (CAR_CORNER_RADIUS).
# Lanes are clear of the parked cars, lamps, poles and signs in STREET_PROPS.
CAR_LANE_EAST, CAR_LANE_WEST = -20.6, -18.6      # main road lanes (z), heading +X / -X
CAR_LANE_NORTH, CAR_LANE_SOUTH = -34.75, 34.75     # side road lanes (x), heading +Z / -Z
CAR_END = 80.0
CAR_CORNER_RADIUS = 3.0
CAR_ROUTES = {
    "east": [(-CAR_END, CAR_LANE_EAST), (CAR_END, CAR_LANE_EAST)],
    "west": [(CAR_END, CAR_LANE_WEST), (-CAR_END, CAR_LANE_WEST)],
    # Left turns off the main road onto a side road.
    "east_then_south": [(-CAR_END, CAR_LANE_EAST), (CAR_LANE_SOUTH, CAR_LANE_EAST), (CAR_LANE_SOUTH, -CAR_END)],
    "west_then_north": [(CAR_END, CAR_LANE_WEST), (CAR_LANE_NORTH, CAR_LANE_WEST), (CAR_LANE_NORTH, CAR_END)],
    # Down the east side road, left onto the main road past the apartment.
    "south_then_west": [(CAR_LANE_SOUTH, CAR_END), (CAR_LANE_SOUTH, CAR_LANE_WEST), (-CAR_END, CAR_LANE_WEST)],
    # Straight up the west side road, across the main road.
    "north": [(CAR_LANE_NORTH, -CAR_END), (CAR_LANE_NORTH, CAR_END)],
}
# (variant, route, speed km/h, start offset m along the route). Variants: 0 kei, 1 sedan,
# 2 taxi, 3 delivery van. Offsets keep cars sharing a lane at least 25 m apart.
CARS = [
    (1, "east", 32, 10.0), (0, "east", 28, 70.0), (3, "east", 30, 125.0), (2, "east_then_south", 30, 40.0),
    (2, "west", 34, 20.0), (1, "west", 30, 85.0), (0, "west", 27, 140.0), (3, "west_then_north", 28, 50.0),
    (0, "south_then_west", 25, 20.0), (1, "south_then_west", 26, 70.0),
    (1, "north", 26, 30.0), (0, "north", 24, 100.0),
]
CAR_SCENE = "res://scenes/props/moving_car.tscn"


def car_route(points, radius=CAR_CORNER_RADIUS):
    """The route with each corner rounded by a curve of about `radius` (x, z points)."""
    out = [points[0]]
    for a, c, b in zip(points, points[1:], points[2:]):
        din = (c[0] - a[0], c[1] - a[1])
        dout = (b[0] - c[0], b[1] - c[1])
        lin, lout = math.hypot(*din), math.hypot(*dout)
        r = min(radius, lin / 2, lout / 2)
        p0 = (c[0] - din[0] / lin * r, c[1] - din[1] / lin * r)
        p2 = (c[0] + dout[0] / lout * r, c[1] + dout[1] / lout * r)
        for i in range(6):
            t = i / 5
            out.append(tuple(round((1 - t) ** 2 * p0[k] + 2 * t * (1 - t) * c[k] + t * t * p2[k], 3) for k in (0, 1)))
    out.append(points[-1])
    return out


def car_nodes():
    """Nodes for the Cars group (the ext_resource id is "1_moving_car")."""
    lines = ['[node name="Cars" type="Node3D" parent="."]', ""]
    for i, (variant, route, speed, offset) in enumerate(CARS):
        pts = car_route(CAR_ROUTES[route])
        lines += ['[node name="Car%d" parent="Cars" instance=ExtResource("1_moving_car")]' % (i + 1),
                  "transform = %s" % xform(0, pts[0][0], 0, pts[0][1]),
                  "variant = %d" % variant,
                  "route = PackedVector3Array(%s)" % ", ".join("%g, 0, %g" % p for p in pts),
                  "speed_kmh = %g" % speed,
                  "start_offset = %g" % offset, ""]
    return lines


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


def glb_mesh_names(name):
    """Names of the mesh nodes in assets/models/town/<name>.glb (the instanced Model's children)."""
    import json
    import struct
    with open(os.path.join(ROOT, "assets", "models", "town", name + ".glb"), "rb") as f:
        data = f.read()
    length = struct.unpack("<I", data[12:16])[0]
    nodes = json.loads(data[20:20 + length])["nodes"]
    return [n["name"] for n in nodes if "mesh" in n]


def draw_distance_nodes(name, end, margin, has_pool):
    """Property overrides that give every mesh of the model a visibility range with fade."""
    props = ["visibility_range_end = %g" % end, "visibility_range_end_margin = %g" % margin,
             "visibility_range_fade_mode = 1"]
    lines = []
    for mesh in glb_mesh_names(name):
        lines += ['[node name="%s" parent="Model"]' % mesh] + props + [""]
    return lines


def body_scene(name, boxes):
    """StaticBody3D on layer 1 with the glb, its collision boxes and maybe a light pool."""
    pool = LIGHT_POOLS.get(name)
    lines = ["[gd_scene format=3]", "",
             '[ext_resource type="PackedScene" path="res://assets/models/town/%s.glb" id="1_model"]' % name]
    if pool:
        lines.append('[ext_resource type="Shader" path="res://assets/shaders/light_pool.gdshader" id="2_pool"]')
    lines.append("")
    if pool:
        (w, d), _, colour, strength = pool
        lines += ['[sub_resource type="PlaneMesh" id="Pool_mesh"]', "size = Vector2(%g, %g)" % (w, d), "",
                  '[sub_resource type="ShaderMaterial" id="Pool_mat"]', 'shader = ExtResource("2_pool")',
                  "shader_parameter/pool_color = Color(%g, %g, %g, 1)" % colour,
                  "shader_parameter/strength = %g" % strength, ""]
    shapes = []
    for size, _ in boxes:
        if size not in shapes:
            shapes.append(size)
    for i, size in enumerate(shapes):
        lines += ['[sub_resource type="BoxShape3D" id="Box_%d"]' % i, "size = %s" % fmt_v(size), ""]
    root = "".join(p.capitalize() for p in name.split("_"))
    lines += ['[node name="%s" type="StaticBody3D"]' % root, "",
              '[node name="Model" parent="." instance=ExtResource("1_model")]', ""]
    if pool:
        lines += ['[node name="LightPool" type="MeshInstance3D" parent="."]',
                  "transform = %s" % xform(0, *pool[1]), "cast_shadow = 0",
                  'mesh = SubResource("Pool_mesh")', 'surface_material_override/0 = SubResource("Pool_mat")']
        if name in DRAW_DISTANCE:
            lines += ["visibility_range_end = %g" % DRAW_DISTANCE[name][0],
                      "visibility_range_end_margin = %g" % DRAW_DISTANCE[name][1], "visibility_range_fade_mode = 1"]
        lines.append("")
    if name in DRAW_DISTANCE:
        end, margin = DRAW_DISTANCE[name]
        lines += draw_distance_nodes(name, end, margin, bool(pool))
    for i, (size, centre) in enumerate(boxes):
        lines += ['[node name="Collision%d" type="CollisionShape3D" parent="."]' % i,
                  "transform = %s" % xform(0, *centre),
                  'shape = SubResource("Box_%d")' % shapes.index(size), ""]
    return "\n".join(lines).rstrip() + "\n"


def neighborhood(scene_paths):
    used = []
    for model, *_ in BUILDINGS + STREET_PROPS + DECOR_PLACES:
        if model not in used:
            used.append(model)
    lines = ["[gd_scene format=3]", "",
             '[ext_resource type="PackedScene" path="res://assets/models/town/town_ground.glb" id="1_ground"]',
             '[ext_resource type="PackedScene" path="res://scenes/props/fire_flames.tscn" id="99_fire_flames"]',
             '[ext_resource type="PackedScene" path="res://scenes/props/gym_door.tscn" id="1_gym_door"]',
             '[ext_resource type="PackedScene" path="res://scenes/world/gym_shelter_goal.tscn" id="1_gym_goal"]',
             '[ext_resource type="PackedScene" path="%s" id="1_pedestrian"]' % PEDESTRIAN_SCENE,
             '[ext_resource type="PackedScene" path="%s" id="1_moving_car"]' % CAR_SCENE,
             '[ext_resource type="PackedScene" path="%s" id="1_town_evacuation"]' % TOWN_EVACUATION_SCENE]
    for i, model in enumerate(used):
        path = scene_paths.get(model, "res://assets/models/town/%s.glb" % model)
        lines.append('[ext_resource type="PackedScene" path="%s" id="%d_%s"]' % (path, i + 2, model))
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
    lines += ['[node name="GymDoor" parent="." instance=ExtResource("1_gym_door")]',
              "transform = %s" % xform(GYM_DOOR[2], GYM_DOOR[0], 0, GYM_DOOR[1]), "",
              '[node name="FireFlames" parent="." instance=ExtResource("99_fire_flames")]',
              "transform = %s" % xform(0, *FIRE_FLAMES), "",
              '[node name="HomeFireFlames" parent="." instance=ExtResource("99_fire_flames")]',
              "transform = Transform3D(0.6, 0, 0, 0, 0.6, 0, 0, 0, 0.6, %g, %g, %g)" % HOME_FIRE_FLAMES,
              'group_name = &"home_fire"', "",
              '[node name="GymShelterGoal" parent="." instance=ExtResource("1_gym_goal")]',
              "transform = %s" % xform(GYM_GOAL[2], GYM_GOAL[0], 0, GYM_GOAL[1]), ""]
    # The town crowd starts evacuating when the player reaches the ground floor of the apartment building
    # after the quake (scenes/world/town_evacuation.tscn, at the neighbourhood's origin).
    lines += ['[node name="TownEvacuation" parent="." instance=ExtResource("1_town_evacuation")]', ""]
    for group, items in (("Buildings", BUILDINGS), ("StreetProps", STREET_PROPS), ("Decor", DECOR_PLACES)):
        lines += ['[node name="%s" type="Node3D" parent="."]' % group, ""]
        count = {}
        for model, x, z, yaw in items:
            count[model] = count.get(model, 0) + 1
            name = "".join(p.capitalize() for p in model.split("_")) + str(count[model])
            lines += ['[node name="%s" parent="%s" instance=ExtResource("%d_%s")]' % (name, group, used.index(model) + 2, model),
                      "transform = %s" % xform(yaw, x, 0, z), ""]
    lines += pedestrian_nodes()
    lines += car_nodes()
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
