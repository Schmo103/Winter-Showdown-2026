"""Paints ice: what grows around a player who is ready, what closes in on the screen while the game is
paused, and the painter for all other ice.

    python ui/tools/paint_ice.py [ready] [pause]

Ice is water that ran and froze, so it is see-through, deep blue where it is thick and pale at its
edges, with cracks, cloudy patches and hard gleams in it. All of that is painted in flat tones with
thick ink, like the fighters. ice.png is how it looks when all of it has grown. ice_growth.png says
when each spot freezes, from black (at once) to white (last), and ice.gdshader plays that.
Needs numpy, scipy and pillow.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from forge import PICTURES, make_noise

SHOWN = 2
FINER = 2
SCALE = SHOWN * FINER
INK = np.array((13, 11, 18), float)
# From the thickest part to the edge.
DEEP = np.array([(26, 48, 74), (44, 78, 106), (76, 116, 142), (118, 158, 178)], float)
EDGE = np.array((178, 206, 216), float)
GLEAM = np.array((232, 243, 245), float)
CLOUD = np.array((134, 166, 184), float)


class Ice:
    """A picture of ice in the making. Places are given as they are shown, from the upper left."""

    def __init__(self, size, seed):
        self.size, self.rng = size, np.random.default_rng(seed)
        self.shape = (size[1] * SCALE, size[0] * SCALE)
        self.y, self.x = np.mgrid[: self.shape[0], : self.shape[1]].astype(np.float32) / SCALE
        self.color = np.zeros((*self.shape, 3))
        self.alpha = np.zeros(self.shape)
        self.born = np.ones(self.shape)

    def put(self, color, where):
        where = np.asarray(where, float)[..., None]
        old = self.alpha[..., None]
        over = where + old * (1 - where)
        self.color = np.where(over > 0, (color * where + self.color * old * (1 - where)) / np.maximum(over, 1e-4), 0)
        self.alpha = over[..., 0]

    def lines(self, paths, width):
        page = Image.new("L", self.shape[::-1])
        pen = ImageDraw.Draw(page)
        for path in paths:
            for i in range(len(path) - 1):
                thick = width * SCALE * (1 - i / len(path) * 0.7)
                pen.line([(x * SCALE, y * SCALE) for x, y in path[i : i + 2]], fill=255, width=max(int(thick), 2))
        return np.asarray(page) > 0

    def crack(self, x, y, angle, long):
        """A crack in straight pieces with one or two branches."""
        paths, path = [], [(x, y)]
        for i in range(4):
            angle += self.rng.uniform(-0.55, 0.55)
            x, y = x + np.cos(angle) * long / 4, y + np.sin(angle) * long / 4
            path.append((x, y))
            if i in (1, 2):
                turned = angle + self.rng.choice([-1, 1]) * self.rng.uniform(0.6, 1.0)
                paths.append([(x, y), (x + np.cos(turned) * long * 0.22, y + np.sin(turned) * long * 0.22)])
        return [path, *paths]

    def freeze(self, mask, born, thick=9.0, clear=0.62, cracks=(), gleams=(), clouds=0.45, line=1.8, frost=0.0):
        """Fills a shape with ice. `clear` is how solid its middle is, `thick` how far in from the
        edge it gets deeper. Cracks are x, y, angle and length. Gleams are x, y, width and height.
        `frost` is how white and closed the ice is at each spot, from 0 to 1."""
        inside = ndimage.distance_transform_edt(mask) / SCALE
        # The edge is bent like a lens: a pale rim, then a dark line, then the clear middle.
        soft = ndimage.gaussian_filter(np.minimum(inside, thick), 1.0 * SCALE)
        down, across = np.gradient(soft, 1 / SCALE)
        lit = down * 0.70 - across * 0.55
        grain = make_noise(self.shape, 30 * FINER, 22 * FINER)
        strokes = make_noise(self.shape, 26 * FINER, 1.8 * FINER, 62)
        tone = 1 - np.clip(inside / thick, 0, 1) * 0.75 + lit * 0.30 + strokes * 0.13
        color = DEEP[np.clip((tone * 4).astype(int), 0, 3)]
        solid = np.where(tone > 0.75, 0.92, np.where(tone > 0.5, clear + (0.92 - clear) * 0.55, clear))
        cloudy = (grain + frost + strokes * 0.12 > 1 - clouds) & (inside > 2.2)
        color = np.where(cloudy[..., None], color * 0.45 + CLOUD * 0.55, color)
        solid = np.where(cloudy, np.maximum(solid, clear + 0.18), solid)
        rim = inside < np.where(lit > 0.12, 2.3, np.where(lit < -0.30, 0.0, 1.0))
        color, solid = np.where(rim[..., None], EDGE, color), np.where(rim, 1.0, solid)
        for x, y, wide, high in gleams:
            # Short brushed gleams that follow the bend of the ice.
            bend = ((self.x - x) / wide) ** 2 * high * 0.8
            away = np.abs(self.y - y - bend + strokes * 1.2) / (high * np.clip(1 - ((self.x - x) / wide) ** 2, 0, 1) + 1e-3)
            gleam = (away < 1) & (np.abs(self.x - x) < wide) & (inside > 2.4)
            color, solid = np.where(gleam[..., None], GLEAM, color), np.where(gleam, 0.95, solid)
        paths = [path for spot in cracks for path in self.crack(*spot)]
        if paths:
            split = self.lines(paths, 1.1) & (inside > 0.8)
            shade = np.roll(split, (int(0.9 * SCALE), -int(0.7 * SCALE)), (0, 1)) & mask & ~split
            color, solid = np.where(shade[..., None], DEEP[0], color), np.where(shade, 0.85, solid)
            color, solid = np.where(split[..., None], GLEAM, color), np.where(split, 1.0, solid)
        outside = ndimage.distance_transform_edt(~mask) / SCALE
        edge = (outside < line) & ~mask
        self.born = np.where(mask | edge, np.where(self.alpha > 0, np.minimum(born, self.born), born), self.born)
        self.put(INK, edge)
        self.put(color, solid * mask)

    def save(self, name):
        rows, columns = self.size[1] * SHOWN, self.size[0] * SHOWN

        def shrink(values):
            return values.reshape(rows, FINER, columns, FINER, -1).mean((1, 3))

        small = shrink(np.dstack([self.color * self.alpha[..., None], self.alpha * 255]))
        small[..., :3] /= np.maximum(small[..., 3:] / 255, 1e-3)
        Image.fromarray(small.clip(0, 255).round().astype(np.uint8), "RGBA").save(PICTURES / f"{name}.png")
        born = shrink(np.clip(self.born, 0, 0.98) * 255)[..., 0].round().astype(np.uint8)
        Image.fromarray(born, "L").save(PICTURES / f"{name}_growth.png")
        print(name, (columns, rows))


def hang(x, icicles):
    """How far down ice hangs at each x. An icicle is x, length and width: it has a broad foot that
    runs into what it hangs from."""
    low = np.zeros_like(x)
    for at, long, wide in icicles:
        away = np.clip(np.abs(x - at) / wide, 0, 1)
        low = np.maximum(low, long * (0.72 * np.clip(1 - away * 2.6, 0, 1) ** 0.8 + 0.28 * (1 - away) ** 2))
    return low


# ---- Around who is ready

# As it is shown. The top of the ledge is at GROUND, the ice runs down over its front from there.
SIZE = (330, 116)
GROUND = 76


def paint_ready():
    ice = Ice(SIZE, 31)
    middle, rng = SIZE[0] / 2, ice.rng
    x, y = ice.x - middle, ice.y - GROUND
    # Plates that broke when the ice pushed up. Each has its corners as it stands, from the lower left
    # around its broken top to the lower right, and how thick it is.
    plates = [
        ([(-121, 6), (-137, -20), (-128, -31), (-119, -27), (-108, -36), (-92, 6)], (-6, 3)),
        ([(121, 6), (139, -17), (133, -29), (122, -25), (112, -38), (103, -33), (90, 6)], (-6, 2)),
        ([(-100, 6), (-103, -34), (-96, -52), (-87, -45), (-78, -57), (-66, -40), (-61, 6)], (-7, 3)),
        ([(68, 6), (71, -27), (80, -44), (88, -38), (99, -47), (105, -24), (103, 6)], (-7, 3)),
        ([(-116, 6), (-108, -17), (-97, -24), (-86, -17), (-76, -20), (-70, 6)], (-5, 3)),
        ([(76, 6), (80, -13), (91, -22), (101, -16), (113, -19), (119, 6)], (-5, 3)),
    ]
    above = ice.y < GROUND + 1
    for i, (corners, side) in enumerate(plates):
        corners = np.array(corners, float)
        high = -corners[:, 1].min()

        def fill(points):
            page = Image.new("L", ice.shape[::-1])
            ImageDraw.Draw(page).polygon([((px + middle) * SCALE, (py + GROUND) * SCALE) for px, py in points], fill=255)
            # The breaks are chipped, and water has rounded them.
            rough = make_noise(ice.shape, 5 * SCALE) * 46
            return (ndimage.gaussian_filter(np.asarray(page, float), 1.5 * SCALE) + rough > 127) & above

        born = 0.12 + i * 0.05 + np.clip(-y / high, 0, 1) * 0.42 + make_noise(ice.shape, 9 * SCALE) * 0.03
        ice.freeze(fill(corners + side), born, 4, 0.94, clouds=0.1)
        at = corners[:, 0].mean() + middle
        snowed = np.clip(1 - (y + high) / high * 1.5, 0, 1) * 0.35
        cracks = [(at + rng.uniform(-6, 6), GROUND - high * 0.92, 1.5 + rng.uniform(-0.3, 0.3), high * 0.6)] if high > 30 else []
        ice.freeze(fill(corners), born, 9, 0.60, cracks, [(at - 7, GROUND - high * 0.55, 5, 1.6)], 0.32, frost=snowed)
    # The crust: it creeps out from the middle and runs down over the edge of the ledge.
    lumps = np.interp(x[0], np.linspace(-140, 140, 17), rng.uniform(-1.5, 2.6, 17))
    lumps = ndimage.gaussian_filter1d(lumps, 2.5 * SCALE)
    ends = np.clip((141 - np.abs(x[0])) / 10, 0, 1) ** 0.5
    top = -(5.0 + lumps + 6 * np.exp(-(((np.abs(x[0]) - 95) / 30) ** 2))) * ends
    icicles = [(-126, 21, 10), (-112, 12, 8), (-84, 29, 12), (-69, 15, 9), (-28, 11, 9), (-13, 19, 10), (34, 13, 9), (62, 24, 11), (76, 14, 8), (104, 30, 12), (119, 17, 9), (131, 10, 7)]
    low = (4.0 + lumps[::-1] * 0.7 + hang(x[0], icicles)) * ends
    crust = (y > top) & (y < low) & (ends > 0)
    crust = ndimage.gaussian_filter(crust.astype(np.float32), 0.6 * SCALE) > 0.5
    born = np.abs(x) / 140 * 0.40 + np.clip(y / 30, 0, 1) * 0.45 + make_noise(ice.shape, 12 * SCALE) * 0.03
    gleams = [(middle + at, GROUND - 1 - (abs(at) > 70) * 4, wide, 1.3) for at, wide in ((-104, 13), (-88, 4), (-40, 10), (22, 14), (40, 4), (94, 12))]
    ice.freeze(crust, born, 6, 0.74, [(middle - 52, GROUND, 0.1, 24), (middle + 44, GROUND - 1, 3.0, 22)], gleams, 0.35)
    ice.save("ice")


# ---- Around the paused game

SCREEN = (1280, 720)


def paint_pause():
    """Thick ice that closes in from the corners and leaves gaps along the edges. It has few big shapes,
    so that the fight stays readable. The bars and the help text lie on top of it."""
    ice = Ice(SCREEN, 47)
    wide, high = SCREEN
    x, y = ice.x, ice.y
    across, down = np.minimum(x, wide - x), np.minimum(y, high - y)
    side = np.minimum(across, down)

    def broad(size):
        """Noise with big blobs, which is made small and then enlarged."""
        small = make_noise((high // 8 + 1, wide // 8 + 1), size / 8)
        return ndimage.map_coordinates(small, [y / 8, x / 8], order=1)

    # How far the ice reaches in: a different amount in each corner, along both of its edges, and a few
    # lumps between them.
    def reach(corners, lumps):
        far = np.full(ice.shape, -14.0, np.float32)
        for (cx, cy), (deep, long, tall) in zip(((0, 0), (wide, 0), (0, high), (wide, high)), corners):
            far = np.maximum(far, deep * np.exp(-((x - cx) / long) ** 2 - ((y - cy) / tall) ** 2) - 6)
        for lx, ly, deep, long in lumps:
            far = np.maximum(far, deep * np.exp(-(np.hypot(x - lx, y - ly) / long) ** 2) - 6)
        return far

    def rounded(mask, soft):
        return ndimage.gaussian_filter(mask.astype(np.float32), soft * SCALE) > 0.5

    dents, chips = broad(90), broad(34)
    behind = reach(
        [(128, 330, 250), (112, 250, 330), (104, 250, 210), (142, 390, 270)],
        [(520, 0, 34, 150), (0, 420, 44, 120), (640, high, 40, 170), (wide, 350, 40, 130)],
    )
    front = reach(
        [(74, 270, 170), (88, 190, 210), (82, 170, 230), (84, 270, 160)],
        [(760, 0, 26, 120), (wide, 420, 28, 90), (470, high, 24, 110)],
    )
    # It comes from the corners along the edges, and inwards last.
    corner = np.hypot(across, down)
    born = np.clip(corner / 640, 0, 1) * 0.42 + np.clip(side / 130, 0, 1) * 0.40 + dents * 0.03 + 0.03
    ice.freeze(rounded(side < behind + dents * 13 + chips * 5, 1.6), born + 0.12, 20, 0.34, clouds=0.10)
    icicles = [(70, 46, 20), (128, 78, 24), (170, 38, 16), (286, 30, 16), (736, 44, 18), (772, 26, 13),
               (1034, 30, 15), (1112, 50, 19), (1160, 88, 25), (1206, 42, 17)]
    hung = (y < 9 + hang(x[0], icicles)) & (hang(x[0], icicles) > 1)
    crust = rounded((side < front + dents * 9 + chips * 5) | hung, 1.2)
    cracks = [(26, 150, 1.2, 80), (1244, 560, -1.9, 90), (1190, 34, 2.7, 80), (110, 694, -0.3, 80)]
    ice.freeze(crust, born, 15, 0.70, cracks, clouds=0.2, line=2.2)
    ice.save("frost")


if __name__ == "__main__":
    if len(sys.argv) == 1 or "ready" in sys.argv:
        paint_ready()
    if len(sys.argv) == 1 or "pause" in sys.argv:
        paint_pause()
