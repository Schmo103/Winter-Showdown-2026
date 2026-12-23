"""Paints the land of Wyrm's Rest with the tools of the Bell Gate map: the mountains and the woods
behind it, and the rock that fighters stand on.

Needs numpy, scipy and pillow. Name what to paint, or nothing for all of it:

    python map/tools/paint_wyrms_rest.py woods ground

The rock follows the collision in the scene. After moving ground there, change GROUND too.
"""

import math
import sys
from pathlib import Path

from PIL import Image

import paint_mountains as painter

painter.OUT = Path(__file__).parent.parent / "wyrms_rest" / "textures"
# The backdrop is far away and a bit hazy, so it does not need as many pixels.
painter.SCALE = 1.2
painter.INK = painter.np.array((0.10, 0.085, 0.13), painter.np.float32)

BACKDROP = {
    # Broken peaks against the evening sky.
    "peaks": {
        "seed": 41, "area": (-1260, -500, 2520, 600), "depth": 420, "tilt": 0.14, "rough": 72, "scree": 320,
        "peaks": [(-1130, 240, 300, 380), (-860, 180, 215, 300), (-640, 260, 385, 420), (-400, 170, 210, 260),
                  (-210, 230, 250, 280), (-20, 330, 170, 260), (220, 300, 215, 260), (430, 200, 300, 340),
                  (640, 260, 440, 440), (880, 180, 250, 320), (1090, 250, 335, 400)],
        "rock": [(.24, .23, .32), (.31, .30, .39), (.41, .38, .45), (.62, .50, .50), (.80, .63, .55)],
        "white": [(.35, .36, .47), (.45, .44, .54), (.58, .54, .61), (.88, .72, .68), (.99, .84, .74)],
        "cuts": (28, 62, 82, 94), "snow": 0.36, "haze": 0.24, "haze_far": 0.22, "mist": (-170, 60), "mist_most": 0.95,
        "air": ((.60, .54, .60), (.74, .62, .62)),
    },
    # Wooded hills that close the pass.
    "woods": {
        "seed": 52, "area": (-1260, -330, 2520, 780), "depth": 460, "tilt": 0.27, "rough": 46, "scree": 420,
        "peaks": [(-1120, 260, 205, 420), (-760, 170, 100, 340), (-380, 300, 20, 340), (0, 340, 0, 360),
                  (380, 240, 30, 320), (760, 200, 120, 360), (1130, 260, 215, 420)],
        "rock": [(.13, .135, .20), (.19, .20, .27), (.28, .28, .35), (.46, .40, .42), (.66, .52, .47)],
        "white": [(.25, .27, .37), (.34, .36, .46), (.47, .46, .55), (.76, .64, .62), (.92, .77, .69)],
        "cuts": (24, 62, 90, 97.5), "snow": 0.16, "haze": 0.16, "haze_far": 0.34, "mist": (-130, 200), "mist_most": 0.93,
        "air": ((.47, .46, .54), (.58, .53, .58)),
        "pines": 330, "pine_size": (46, 104),
    },
}

DEEP = 400


def soften(line, reach=70, steps=7):
    """Rounds the bends of a surface, as they are in the scene."""
    out = [line[0]]
    for before, bend, after in zip(line, line[1:], line[2:]):
        ends = []
        for other in (before, after):
            far = math.dist(other, bend)
            share = min(reach, far * 0.48) / far
            ends.append([b + (o - b) * share for o, b in zip(other, bend)])
        for i in range(steps + 1):
            t = i / steps
            out.append(tuple(u * (1 - t) ** 2 + 2 * b * t * (1 - t) + v * t * t for u, b, v in zip(ends[0], bend, ends[1])))
    return out + [line[-1]]


def face(x, top, foot, out, seed):
    """An upright face from top to foot. It bulges out by a few pixels here and there, so that it looks like rock."""
    rng = painter.np.random.default_rng(seed)
    line, y = [(x, top)], top + 12
    while y < foot - 8:
        line.append((x + out * rng.uniform(0, 9), y))
        y += rng.uniform(9, 26)
    return line + [(x, foot)]


# The rock is one painting, cut into the parts that can be on the screen at once. The outline follows
# the collision, apart from the bulges around the upper doorways, which fighters walk in front of.
GROUND = [
    [(-1640, -900), (-1628, -840), (-1602, -806), (-1597, -760), (-1570, -722), (-1573, -684), (-1540, -640), (-1537, -598),
     (-1502, -560), (-1498, -512), (-1470, -470), (-1474, -430), (-1440, -392), (-1436, -352), (-1410, -326),
     (-1376, -316), (-1352, -292), (-1346, -262), (-1326, -236), (-1320, -190), (-1308, -150)]
    + face(-1200, -150, 0, 1, 1)
    + soften([(-1200, 0), (-1020, 0), (-910, -38), (-790, -38), (-690, -12)])
    + face(-690, -92, -12, -1, 2)[::-1]
    + soften([(-690, -92), (-480, -92), (-350, -44), (-20, -44)])
    + face(-20, -44, 56, 1, 3)
    + soften([(-20, 56), (150, 56), (330, -14), (440, -14)])
    + face(440, -14, DEEP, 1, 4)
    + [(-1640, DEEP)],
    face(540, -14, DEEP, -1, 5)[::-1]
    + soften([(540, -14), (640, -14), (810, -76), (960, -76), (1060, -50), (1200, -50)])
    + face(1200, -220, -50, -1, 6)[::-1]
    + [(1308, -220), (1318, -262), (1326, -306), (1344, -334), (1352, -362), (1376, -386), (1410, -396), (1436, -430), (1444, -462),
       (1442, -508), (1474, -546), (1476, -590), (1510, -628), (1508, -672), (1542, -712), (1548, -756), (1580, -796),
       (1640, -900), (1640, DEEP)],
]
PARTS = {
    "rock_west": (-1640, -800, 452, 1200), "ground_west": (-1204, -96, 1196, 496), "ground_mid": (-22, -18, 474, 418),
    "ground_east": (528, -80, 674, 480), "rock_east": (1188, -800, 452, 1200),
}
ROCK = {
    "seed": 61, "scale": 1.5, "area": (-1640, -800, 3280, 1200), "shape": GROUND, "parts": PARTS, "bare_below": -330,
    "rock": [(.075, .07, .105), (.165, .16, .21), (.275, .265, .32), (.41, .375, .41), (.60, .52, .50)],
    "white": [(.27, .28, .39), (.42, .43, .54), (.60, .59, .66), (.80, .73, .74), (.94, .84, .79)],
    "cuts": (22, 56, 87, 98), "snow_above": 13,
    "mist": (120, 380), "mist_most": 0.9, "air": ((.40, .39, .47), (.55, .51, .56)),
}


def paint_backdrop(name):
    spec = BACKDROP[name]
    kinds = painter.OUT.parent.parent / "bell_gate" / "textures"
    own = painter.OUT
    if "pines" in spec:
        # The trees are those of the Bell Gate map. They stand still here, in the same picture.
        plant = painter.plant

        def plant_from_there(*args):
            painter.OUT = kinds
            try:
                return plant(*args)
            finally:
                painter.OUT = own

        painter.plant = plant_from_there
        painter.paint(name, spec)
        painter.plant = plant
        land = Image.open(own / f"{name}.png")
        land.alpha_composite(Image.open(own / f"{name}_trees.png"))
        land.save(own / f"{name}.png")
        (own / f"{name}_trees.png").unlink()
        (own / f"{name}_sway.png").unlink()
    else:
        painter.paint(name, spec)


if __name__ == "__main__":
    for layer in BACKDROP:
        if len(sys.argv) == 1 or layer in sys.argv:
            paint_backdrop(layer)
    if len(sys.argv) == 1 or "ground" in sys.argv:
        painter.paint_cliff("ground", ROCK)
