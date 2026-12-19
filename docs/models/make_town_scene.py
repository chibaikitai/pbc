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
    # shut by GymDoor until it opens), a lintel over it, the roof space above the 9 m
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
# The end of the game: the gym's sliding doors (scenes/props/gym_door.tscn, GymDoor) sit
# in its doorway, GYM_DOOR_Z in front of the gym's centre in the gym's own coordinates
# (see make_town_school.py). Shut until the quake; after it [E] opens them.
GYM_DOOR_Z = 10.9
GYM_DOOR = (SHELTER_X - GYM_DOOR_Z, SHELTER_Z, -90)   # world x, z, yaw
# Game Clear: walking into the hall once the doors are open. The goal
# (scenes/world/gym_shelter_goal.tscn, GymShelterGoal) sits at the gym's origin and yaw;
# its trigger box (in the gym's own coordinates) starts 8 m inside the doorway.
GYM_GOAL = (SHELTER_X, SHELTER_Z, -90)                # world x, z, yaw
# The school gate on the back street (z 40 .. 45): a 4 m opening at x = GATE_X.
GATE_X = 0.0
# The burning house seen from the balcony (scenes/props/fire_flames.tscn, FireFlames, #97):
# flames and smoke on the roof of HouseC7 (world x, y, z).
FIRE_FLAMES = (8.9, 6.4, 13.0)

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
    (-21.5, -16.45, 90, (-1, 0)),    # first sign, a short walk west of the entrance
    (17.0, -22.75, 0, (-1, 0)),      # across the road to the east: turn back west
    (-33.0, -14.7, 90, (0, 1)),      # corner of the west side road: turn north
    (-33.2, 20.0, 180, (0, 1)),      # half way up the side road: straight on
    (-33.0, 38.3, 180, (1, 0)),      # corner of the back street: turn east
    (GATE_X + 3.2, 46.0, -90, (0, 1)),   # at the school gate: turn in
]
EVAC_MAP_BOARD = (-24.5, -16.6, 180)   # area map on the sidewalk, facing the main road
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
# Variants: 0 office man, 1 office woman, 2 grandma, 3 high school student, 4 parka.
# The routes keep to the white-line walking strips at the road edges (clear of the lamp
# and pole line at z -16.35 / -22.85 and of the evacuation signs), the 1019 store's
# forecourt, the side roads (strips x +-34.4 / +-37.6) and the back street (z 41.3 /
# 43.7); a loop of two points walks there and back. Lines on the main road may cross
# x = 0 (the apartment entrance): after the quake everyone stands still until the player
# comes out, then runs off within a few seconds.
PEDESTRIANS = [
    # Main road, apartment side (z -16.95 / -17.55 / -18.15).
    (0, [(-30.0, -16.95), (28.0, -16.95)], 1.4, 5.0),
    (3, [(26.0, -17.55), (-22.0, -17.55)], 1.3, 30.0),
    (2, [(-31.3, -18.15), (-1.5, -18.15), (-1.5, -21.65), (-31.3, -21.65)], 1.05, 30.0),  # round the crossings
    (2, [(4.0, -18.15), (24.0, -18.15)], 0.95, 9.0),
    (1, [(-60.0, -16.95), (-40.0, -16.95)], 1.2, 4.0),
    (4, [(-34.0, -17.55), (-8.0, -17.55)], 1.35, 10.0),
    (0, [(40.0, -17.55), (65.0, -17.55)], 1.4, 7.0),
    (3, [(-12.0, -16.95), (12.0, -16.95)], 1.45, 15.0),
    (1, [(10.0, -18.15), (30.0, -18.15)], 1.2, 2.0),
    (4, [(-55.0, -18.15), (-38.0, -18.15)], 1.3, 6.0),
    (2, [(45.0, -16.95), (60.0, -16.95)], 0.9, 3.0),
    (0, [(15.0, -16.95), (35.0, -16.95)], 1.3, 9.0),
    (4, [(-50.0, -17.55), (-65.0, -17.55)], 1.25, 3.0),
    (3, [(-14.0, -18.15), (-28.0, -18.15)], 1.4, 4.0),
    (1, [(-24.0, -16.95), (-4.0, -16.95)], 1.15, 17.0),
    (0, [(-18.0, -17.55), (6.0, -17.55)], 1.4, 21.0),
    (4, [(9.0, -16.95), (-15.0, -16.95)], 1.3, 6.0),
    (2, [(-8.0, -18.15), (-26.0, -18.15)], 0.9, 7.0),
    # Main road, far side (z -21.65 / -22.3), past the shops.
    (1, [(30.0, -22.3), (-27.0, -22.3)], 1.25, 20.0),
    (4, [(2.0, -21.7), (30.0, -21.7)], 1.3, 14.0),
    (0, [(-60.0, -22.3), (-40.0, -22.3)], 1.35, 8.0),
    (2, [(-30.0, -21.65), (-10.0, -21.65)], 1.0, 12.0),
    (3, [(40.0, -21.65), (68.0, -21.65)], 1.5, 11.0),
    (4, [(-24.0, -22.3), (-4.0, -22.3)], 1.3, 2.0),
    (1, [(50.0, -22.3), (36.0, -22.3)], 1.15, 4.0),
    (1, [(-45.0, -21.65), (-70.0, -21.65)], 1.2, 9.0),
    (2, [(20.0, -21.65), (5.0, -21.65)], 0.85, 2.0),
    (0, [(-6.0, -22.3), (14.0, -22.3)], 1.35, 13.0),
    (3, [(-16.0, -21.65), (6.0, -21.65)], 1.5, 5.0),
    (1, [(8.0, -22.3), (-12.0, -22.3)], 1.2, 16.0),
    # In front of the 1019 store (its forecourt, z -24 .. -29).
    (1, [(-4.0, -24.3), (10.0, -24.3)], 1.15, 3.0),
    (3, [(4.0, -28.6), (9.0, -28.6)], 0.8, 1.0),
    (3, [(9.5, -27.2), (5.5, -27.2)], 0.75, 2.5),
    # West side road (x = -36).
    (3, [(-37.6, -14.0), (-37.6, 36.0)], 1.35, 12.0),
    (0, [(-34.4, 30.0), (-34.4, -12.0)], 1.4, 20.0),
    (2, [(-37.6, 0.0), (-37.6, 25.0)], 0.9, 5.0),
    (1, [(-34.4, 5.0), (-34.4, 38.0)], 1.2, 15.0),
    # East side road (x = +36).
    (4, [(37.6, 34.0), (37.6, -14.0)], 1.3, 8.0),
    (1, [(34.4, -12.0), (34.4, 30.0)], 1.2, 25.0),
    (3, [(37.6, 0.0), (37.6, 38.0)], 1.45, 3.0),
    # Back street, school side (z 40 .. 45).
    (0, [(-30.0, 41.3), (30.0, 41.3)], 1.4, 40.0),
    (2, [(25.0, 43.7), (-25.0, 43.7)], 0.95, 20.0),
    (1, [(-28.0, 43.7), (-5.0, 43.7)], 1.2, 10.0),
    (4, [(5.0, 41.3), (28.0, 41.3)], 1.3, 6.0),
    (0, [(-20.0, 41.3), (-8.0, 41.3)], 1.25, 3.0),
]
PEDESTRIAN_SCENE = "res://scenes/props/pedestrian.tscn"
TOWN_EVACUATION_SCENE = "res://scenes/world/town_evacuation.tscn"

# After the quake everyone stands still where they are. When the player steps out of the
# apartment building, TownEvacuation (scripts/world/town_evacuation.gd) calls
# start_evacuation() on the group "town_evacuees" and, after a short reaction delay each,
# they run to the school ground (the evacuation site): along their own line to a side
# road (main-road people west of x = 14 take the west one, like the player), up it to
# the back street, through the school gate and to a waiting spot. Each runs in their own
# lane so the crowd does not move in single file.
# Waiting spots on the school ground (free ground x -33 .. 10.5, z 47 .. 72: the gym is
# east of x 10.5, the main building north of z 72). They leave the player's way from the
# gate to the doors clear (x -1.5 .. 1.5 for z 47 .. 66, then z 64 .. 68 for x 0 .. 10.5)
# and keep off the goals, the tetsubo, the junglegym, the flagpole and the choreidai.
# (x, z, group): "door_s" / "door_n" beside the gym doors, "track" west of the gate path.
def _evac_wait_spots():
    spots = []
    for row, z in enumerate((60.6, 61.8, 63.0)):            # south of the doors' approach
        for col, x in enumerate((4.9, 6.0, 7.1, 8.2, 9.3)):
            spots.append((x + 0.3 * (row % 2), z, "door_s"))
    for row, z in enumerate((69.2, 70.4, 71.4)):             # north of it, before the main building
        for col, x in enumerate((3.2, 4.4, 5.6, 6.8, 8.0, 9.2)):
            spots.append((x + 0.3 * (row % 2), z, "door_n"))
    for row, z in enumerate((51.2, 52.6, 54.0, 55.4, 56.8, 58.2)):   # the track, west of the path
        for col, x in enumerate((-3.2, -4.5, -5.8, -7.1, -8.4)):
            spots.append((x - 0.4 * (row % 2), z, "track"))
    return spots


EVAC_WAIT_SPOTS = _evac_wait_spots()
PEDESTRIAN_RUN_SPEEDS = {0: 3.4, 1: 3.0, 2: 1.8, 3: 3.9, 4: 3.4}   # by variant (grandma: slow)
GYM_DOORS_XZ = (GYM_DOOR[0], GYM_DOOR[1])
EVAC_SIDE_SPLIT_X = 14.0      # main-road people west of this run to the west side road
# Main-road people run along the middle of the road (z -16.1 .. -23.1): stopped cars sit in
# the lanes at about z -17.6 and -21.6.
MAIN_ROAD_RUN_Z = -19.6


def _jitter(i, salt, lo, hi):
    """A fixed pseudo-random number in lo .. hi for pedestrian i (no random module)."""
    v = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
    return lo + (v - math.floor(v)) * (hi - lo)


def pedestrian_spot(i):
    """Waiting spot for pedestrian i: spread over the three groups, never shared."""
    order = sorted(range(len(EVAC_WAIT_SPOTS)), key=lambda k: _jitter(k, 9, 0.0, 1.0))
    return EVAC_WAIT_SPOTS[order[i % len(order)]]


def pedestrian_evac_route(i, points, spot):
    xs = [p[0] for p in points]
    zs = [p[1] for p in points]
    mx, mz = sum(xs) / len(xs), sum(zs) / len(zs)
    side_lane = round(_jitter(i, 1, -1.8, 1.8), 2)     # across a side road
    back_lane = round(_jitter(i, 2, -1.6, 1.6), 2)     # across the back street
    gate_lane = round(_jitter(i, 3, -1.2, 1.2), 2)     # through the 4 m gate
    back_z = 42.5 + back_lane
    if max(zs) < 0:                       # main road: cross to its middle, then along it
        # Pedestrian.evac_cross puts a first point at their own x on MAIN_ROAD_RUN_Z (the
        # middle of the road, between the lanes where the cars stop after the quake).
        side = (-36.0 if mx < EVAC_SIDE_SPLIT_X else 36.0) + side_lane
        route = [(side, MAIN_ROAD_RUN_Z), (side, back_z)]
    elif len(set(xs)) == 1:               # a side road: straight along it
        route = [(xs[0], back_z)]
    else:                                 # the back street: along it to the gate
        route, back_z = [], mz
    route += [(GATE_X + gate_lane, back_z), (GATE_X + gate_lane, 47.0), (GATE_X + gate_lane, 51.0)]
    x, z, group = spot
    if group != "track":                  # beside the gym doors: up the path, then across
        route.append((GATE_X + gate_lane, z))
    route.append((x, z))
    return route


def pedestrian_wait_yaw(i, spot):
    """Yaw (radians) a waiting pedestrian faces: towards the gym doors, a little off."""
    x, z, _ = spot
    dx, dz = GYM_DOORS_XZ[0] - x, GYM_DOORS_XZ[1] - z
    return math.atan2(dx, dz) + _jitter(i, 4, -0.35, 0.35)


# Into the gym. Once the player opens the gym doors (GymDoor emits `opened`) everyone
# goes into the hall and sits down on their own mat of the shelter's family spaces
# (gym_shelter_layout.py, in the gym's own coordinates: doorway x -2 .. 2 at z 10.9, the
# centre aisle x -1.6 .. 1.6, the cross aisles in front of each row). Those waiting walk
# in one after another, nearest the doors first (GYM_ENTRY_DELAY_* seconds apart), those
# still running carry straight on. Each walks through the doorway in their own lane
# (GYM_LANE metres either side of the middle), down the centre aisle to the aisle in
# front of their row, along it and onto their mat, and sits facing the aisle. The first
# to arrive get the mats furthest in. Left free: the row against the back wall (reached
# only over the partitions) and the family spaces either side of the centre aisle just
# inside the doors (the player's way in).
GYM_DOOR_IN_Z = 10.9          # model z of the doorway (the door leaves)
GYM_IN_Z = 9.6                # model z just inside the doorway
GYM_OUT_Z = 12.1              # model z in front of the doors outside (world x 9.4)
GYM_LANE = 1.2
GYM_ENTRY_DELAY_FIRST, GYM_ENTRY_DELAY_STEP = 0.2, 0.1
GYM_WALK_SPEEDS = {0: 1.9, 1: 1.8, 2: 1.5, 3: 2.0, 4: 1.9}   # by variant (grandma: slow)
GYM_SEAT_BACK = 0.3           # hips this far from the mat centre towards the pillow


def gym_to_world(x, z):
    """A point in the gym's own coordinates (x, z) in the neighbourhood (yaw -90)."""
    return (round(SHELTER_X - z, 3), round(SHELTER_Z + x, 3))


def gym_mats():
    """The mats the evacuees sit on: (mx, mz, head, aisle z, centre aisle?) in gym coordinates."""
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


def gym_entry_order():
    """Pedestrian indices in the order they go in: nearest their waiting spot to the doors first."""
    def dist(i):
        x, z, _ = pedestrian_spot(i)
        return math.hypot(GYM_DOORS_XZ[0] - x, GYM_DOORS_XZ[1] - z)
    return sorted(range(len(PEDESTRIANS)), key=dist)


def gym_assignments():
    """{pedestrian index: (mat, entry delay seconds)}: the first in get the mats furthest in."""
    mats = sorted(gym_mats(), key=_gym_inside_length)
    if len(mats) < len(PEDESTRIANS):
        raise SystemExit("not enough gym mats: %d for %d people" % (len(mats), len(PEDESTRIANS)))
    mats = mats[:len(PEDESTRIANS)][::-1]          # the nearest ones, furthest first
    out = {}
    for rank, i in enumerate(gym_entry_order()):
        out[i] = (mats[rank], GYM_ENTRY_DELAY_FIRST + GYM_ENTRY_DELAY_STEP * rank)
    return out


def pedestrian_gym_route(i, spot, mat):
    """(world points from the waiting spot to the seat, index of the doorway point, seat yaw)."""
    x, z, group = spot
    lane = round(_jitter(i, 7, -GYM_LANE, GYM_LANE), 2)
    out_x, door_z = gym_to_world(lane, GYM_OUT_Z)
    route = []
    if group == "track":                  # north across the ground, then east to the doors
        route.append((x, door_z))
    route.append((out_x, door_z))
    door_index = len(route)
    mx, mz, head, aisle = mat
    seat_z = mz + head * GYM_SEAT_BACK
    inside = [(lane, GYM_DOOR_IN_Z), (lane, GYM_IN_Z)]
    if aisle > GYM_IN_Z - 3.0:            # the open floor just inside the doors
        inside.append((mx, aisle))
    else:                                 # down the centre aisle, then along the row's aisle
        inside += [(max(-1.0, min(1.0, lane * 0.8)), aisle), (mx, aisle)]
    inside.append((mx, seat_z))
    route += [gym_to_world(px, pz) for px, pz in inside]
    # Facing the aisle (away from the pillow): model yaw 0 is +z; the gym is turned -90.
    model_yaw = 0.0 if head < 0 else math.pi
    seat_yaw = math.atan2(math.sin(model_yaw - math.pi / 2), math.cos(model_yaw - math.pi / 2))
    return route, door_index, seat_yaw + _jitter(i, 8, -0.3, 0.3)


def pedestrian_nodes():
    """Nodes for the Pedestrians group (the ext_resource id is "1_pedestrian")."""
    lines = ['[node name="Pedestrians" type="Node3D" parent="."]', ""]
    gym = gym_assignments()
    for i, (variant, points, speed, offset) in enumerate(PEDESTRIANS):
        pts = ", ".join("%g, 0, %g" % (x, z) for x, z in points)
        spot = pedestrian_spot(i)
        mat, gym_delay = gym[i]
        gym_route, gym_door_index, seat_yaw = pedestrian_gym_route(i, spot, mat)
        run = PEDESTRIAN_RUN_SPEEDS[variant] * _jitter(i, 5, 0.9, 1.1)
        lines += ['[node name="Pedestrian%d" parent="Pedestrians" instance=ExtResource("1_pedestrian")]' % (i + 1),
                  "transform = %s" % xform(0, points[0][0], 0, points[0][1]),
                  "variant = %d" % variant,
                  "waypoints = PackedVector3Array(%s)" % pts,
                  "walk_speed = %g" % speed,
                  "start_offset = %g" % offset,
                  "evac_route = PackedVector3Array(%s)" % ", ".join(
                      "%g, 0, %g" % p for p in pedestrian_evac_route(i, points, spot)),
                  "run_speed = %.2f" % run] + (
                     ["evac_cross = true", "evac_cross_z = %g" % MAIN_ROAD_RUN_Z] if max(p[1] for p in points) < 0 else []) + [
                  "reaction_delay = %.2f" % _jitter(i, 6, 0.0, 3.0),
                  "wait_yaw = %.3f" % pedestrian_wait_yaw(i, spot),
                  "gym_route = PackedVector3Array(%s)" % ", ".join("%g, 0, %g" % p for p in gym_route),
                  "gym_door_index = %d" % gym_door_index,
                  "gym_entry_delay = %.2f" % gym_delay,
                  "gym_walk_speed = %.2f" % (GYM_WALK_SPEEDS[variant] * _jitter(i, 10, 0.92, 1.05)),
                  "seat_yaw = %.3f" % seat_yaw,
                  "sit_style = %d" % (1 if _jitter(i, 11, 0.0, 1.0) < 0.35 else 0), ""]
    return lines


# Cars driving through the town (scenes/props/moving_car.tscn, MovingCar). Japan drives on
# the LEFT: on the main road (z -16.1 .. -23.1, centre -19.6) a car heading +X keeps to the
# lane at z -21.35 and one heading -X to z -17.85; on the side roads (x = +-36, 5 m wide) a
# car heading +Z keeps to x = centre + 1.25, one heading -Z to x = centre - 1.25. Only the
# west side road's northbound lane (x -34.75) and the east side road's southbound lane
# (x 34.75) are used: the pedestrians walk the other edge (x -37.6 / 37.6). Every route
# starts and ends at the end of a road (+-80), outside the boundary walls, where the car
# is hidden and jumps back to the start. Corners are rounded (CAR_CORNER_RADIUS).
# Lanes are clear of the parked cars, lamps, poles and signs in STREET_PROPS.
CAR_LANE_EAST, CAR_LANE_WEST = -21.35, -17.85      # main road lanes (z), heading +X / -X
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
                  'mesh = SubResource("Pool_mesh")', 'surface_material_override/0 = SubResource("Pool_mat")', ""]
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
              '[node name="GymShelterGoal" parent="." node_paths=PackedStringArray("door") instance=ExtResource("1_gym_goal")]',
              "transform = %s" % xform(GYM_GOAL[2], GYM_GOAL[0], 0, GYM_GOAL[1]), 'door = NodePath("../GymDoor")', ""]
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
