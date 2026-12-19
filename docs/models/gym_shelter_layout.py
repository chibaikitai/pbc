"""The evacuation shelter laid out on the floor of the school gym hall: family spaces of
2.3 x 2.3 m (blue mats, pillows, blankets, bags, low cardboard partitions).

Pure Python (no numpy / trimesh), shared by
  docs/models/make_town_school.py   builds the meshes of school_gym.glb from it
  docs/models/make_town_scene.py    sends the evacuees to their own mat inside the hall

Coordinates are the gym model's own (metres): the hall is x -16.7 .. 16.7 (stage at the -X
end, front at x -12.2), z -10.7 .. 10.75, floor y 0.03; the 4 m doorway is x -2 .. 2 in the
+Z wall. The family spaces stand in three pairs of rows (ROWS) along x (COLS) with a 3.2 m
centre aisle (x -1.6 .. 1.6) from the doors to the back wall. Each pair has a cardboard
partition along its middle (the backs of the two rows), so a family space is open towards
the cross aisle in front of it: AISLE_Z gives that aisle's centre line per row. The first
row of the first pair faces the back wall (0.3 m away): its spaces are only reachable from
the centre aisle.
"""

import random

BLK = 2.3                                   # family space, x and z
COLS = [-10.25, -7.75, -5.25, -2.75, 2.75, 5.25, 7.75, 10.25, 12.75]
ROWS = [(-9.25, -6.85), (-3.15, -0.75), (2.95, 5.35)]
CENTRE_COLS = (-2.75, 2.75)                 # the spaces either side of the centre aisle
PARTITION_H = 0.9
FLOOR_Y = 0.03
# Centre line (z) of the aisle each row opens onto, by (pair, row in pair); None: the wall.
AISLE_Z = {(0, 0): None, (0, 1): -5.0, (1, 0): -5.0, (1, 1): 1.1, (2, 0): 1.1, (2, 1): 7.3}


def layout(seed=5):
    """The family spaces, in the order the meshes are built (the same random draws as
    the original inline layout, so school_gym.glb does not change). Each space is a dict:
      pair, row: indices into ROWS; cx, cz: centre; head: +1 pillows towards +z, -1 towards -z
      mats: [(mx, mz, mat_texture_index, pillow_dx or None, blanket_index or None)]
      bag: (x, z, bag_index) or None
      back_partition, side_partition: bool (back: along the pair's middle; side: at cx + 1.25)
    """
    rng = random.Random(seed)
    spaces = []
    for pi, pair in enumerate(ROWS):
        for ri, cz in enumerate(pair):
            head = 1 if ri == 0 else -1              # pillows towards the shared partition
            for cx in COLS:
                if rng.random() < 0.1:
                    continue
                n = 2 if rng.random() < 0.75 else 1
                offs = (-0.5, 0.5) if n == 2 else (rng.choice((-0.5, 0.5)),)
                mats = []
                for ox in offs:
                    mx, mz = cx + ox + rng.uniform(-0.04, 0.04), cz + rng.uniform(-0.08, 0.08)
                    mi = rng.randrange(4) + (0 if head > 0 else 4)
                    pillow = rng.uniform(-0.05, 0.05) if rng.random() < 0.85 else None
                    blanket = rng.randrange(5) if (mi % 4 == 3 or rng.random() < 0.2) else None
                    mats.append((mx, mz, mi, pillow, blanket))
                bag = None
                if rng.random() < 0.45:
                    k = rng.randrange(4)
                    bx = cx + rng.choice((-1, 1)) * 0.95
                    bag = (bx, cz + rng.uniform(-0.6, 0.6), k)
                back = ri == 0 and rng.random() < 0.8
                side = cx not in (-2.75, 12.75) and rng.random() < 0.5
                spaces.append(dict(pair=pi, row=ri, cx=cx, cz=cz, head=head, mats=mats, bag=bag,
                                   back_partition=back, side_partition=side))
    return spaces
