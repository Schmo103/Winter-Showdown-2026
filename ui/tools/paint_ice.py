"""Paints the ice that grows around a player who is ready, and when each spot of it freezes.

    python ui/tools/paint_ice.py

Nothing in it is straight: every spike is an icicle that bends, bulges and tapers, and has younger
ones at its foot, which have younger ones again. ice.png is how it looks when all of it has grown.
ice_growth.png says when, from black (at once) to white (last), and ice.gdshader plays that.
Needs numpy, scipy and pillow.
"""
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree

from forge import PICTURES, make_noise

# As it is shown. The ground is a bit above the bottom edge, so that the hoar can end unevenly.
SIZE = (330, 244)
GROUND = 232
SHOWN = 2
FINER = 2
SCALE = SHOWN * FINER
INK = np.array((16, 26, 48))
GLASS = np.array([(26, 52, 88), (46, 92, 136), (84, 142, 182), (134, 188, 216), (190, 226, 242), (246, 253, 255)], float)
FROST = np.array([(120, 150, 190), (176, 204, 228), (222, 238, 248), (255, 255, 255)], float)

rng = np.random.default_rng(23)


class Ice:
    def __init__(self):
        self.shape = (SIZE[1] * SCALE, SIZE[0] * SCALE)
        self.color = np.zeros((*self.shape, 3))
        self.alpha = np.zeros(self.shape)
        self.born = np.ones(self.shape)
        self.streaks = make_noise((700, 1400), 60, 3)
        self.blotches = make_noise((700, 1400), 34, 22)

    def grow(self, spike):
        """Adds one spike in front of what is there."""
        x, y, angle, long, wide, bend, start, time, frosty = spike
        count = max(int(long * SCALE / 3), 8)
        part = np.linspace(0, 1, count)
        turned = angle + bend * part**1.4 + 0.05 * np.interp(part, np.linspace(0, 1, 6), rng.normal(size=6))
        step = long * SCALE / count
        xs = x * SCALE + np.cumsum(np.sin(turned)) * step
        ys = y * SCALE - np.cumsum(np.cos(turned)) * step
        bulge = 1 + 0.20 * np.interp(part, np.linspace(0, 1, 9), rng.normal(size=9))
        half = wide * SCALE / 2 * np.clip(1 - part, 0, 1) ** 0.72 * np.clip(bulge, 0.6, 1.5)
        half = np.maximum(ndimage.gaussian_filter1d(half, 2), 0.5 * SCALE * (1 - part) + 0.2)
        room = int(half.max()) + 14
        left, right = int(max(xs.min() - room, 0)), int(min(xs.max() + room, self.shape[1]))
        top, low = int(max(ys.min() - room, 0)), int(min(ys.max() + room, self.shape[0]))
        if left >= right or top >= low:
            return
        area = np.s_[top:low, left:right]
        down, across = np.mgrid[area].astype(float)
        far, near = cKDTree(np.c_[xs, ys]).query(np.c_[across.ravel(), down.ravel()], workers=-1)
        far, near = far.reshape(down.shape), near.reshape(down.shape)
        way = np.stack([np.sin(turned), -np.cos(turned)], -1)[near]
        off = (across - xs[near]) * -way[..., 1] + (down - ys[near]) * way[..., 0]
        side = off / half[near]
        body = far < half[near]
        along = near / count

        # A round, wet surface lit from the upper right, with the threads and bubbles of ice inside.
        sheet = int(rng.integers(0, 500))
        spots = [np.clip(off * 1.6 + 250 + sheet / 4, 0, 699), (near * 3.0 + sheet * 3) % 1399]
        threads = ndimage.map_coordinates(self.streaks, spots, order=1)
        blotch = ndimage.map_coordinates(self.blotches, spots, order=1)
        height = np.sqrt(np.clip(1 - side**2, 0, 1))
        facing = side * np.cos(angle) * 0.75 + height * 0.35 + np.sin(angle) * 0.15
        tone = 0.36 + facing * 0.34 + threads * 0.12 + blotch * 0.10 + along * 0.20
        # Light gathers at the far edge of clear ice, and there is a dark line before it.
        tone += 0.42 * np.exp(-(((side - 0.80) / 0.13) ** 2)) + 0.20 * np.exp(-(((side + 0.84) / 0.10) ** 2))
        tone -= 0.20 * np.exp(-(((side + 0.35) / 0.28) ** 2)) * (1 - along)
        glint = np.exp(-(((side - 0.38 - blotch * 0.12) / 0.10) ** 2)) * (threads > 0.0) * (blotch > -0.35)
        tone = np.clip(tone + glint * 0.55, 0, 0.999)
        smooth = np.stack([np.interp(tone * 6 - 0.5, range(6), GLASS[:, i]) for i in range(3)], -1)
        color = GLASS[(tone * 6).astype(int)] * 0.55 + smooth * 0.45
        # Rime on the lower part.
        rime = np.clip((frosty - along + blotch * 0.22 + threads * 0.12) / 0.16, 0, 1)
        white = FROST[np.clip(((0.45 + side * 0.32 + threads * 0.22) * 4).astype(int), 0, 3)]
        color += (white - color) * (rime * 0.85)[..., None]

        line = (far < half[near] + (1.1 + 0.6 * blotch) * FINER * 1.3) & ~body
        tip = 1 - np.clip(near == count - 1, 0, 1) * (far > half[near] + 2)
        solid = np.clip(body + line * tip * (frosty < 1), 0, 1)
        color = np.where(body[..., None], color, INK)
        before = np.where(self.alpha[area] > 0, self.born[area], 1.0)
        if frosty >= 1:  # hoar, brighter toward the light and lost in the snow below
            shine = np.clip(0.40 + side * 0.25 + along * 0.45 + 0.25 * np.sin(sheet), 0, 0.999)
            color = FROST[(shine * 4).astype(int)]
        self.color[area] = np.where(solid[..., None] > 0, color, self.color[area])
        self.alpha[area] = np.maximum(self.alpha[area], solid)
        # The middle freezes first, so a growing spike always has a point.
        born = start + time * (along * 0.80 + np.abs(side).clip(0, 1.2) * 0.16 + threads * 0.03)
        # Where older ice stands behind it nothing may be missing until then, or its tip would float.
        self.born[area] = np.where(solid > 0, np.minimum(born, before), self.born[area])

    def save(self):
        rows, columns = SIZE[1] * SHOWN, SIZE[0] * SHOWN
        weighed = np.dstack([self.color * self.alpha[..., None], self.alpha * 255, self.born * self.alpha * 255])
        small = weighed.reshape(rows, FINER, columns, FINER, 5).mean((1, 3))
        cover = np.maximum(small[..., 3:4] / 255, 1e-3)
        picture = np.dstack([small[..., :3] / cover, small[..., 3]])
        Image.fromarray(picture.clip(0, 255).round().astype(np.uint8), "RGBA").save(PICTURES / "ice.png")
        born = np.where(small[..., 3] > 0, small[..., 4] / cover[..., 0], 255)
        Image.fromarray(born.clip(0, 255).round().astype(np.uint8), "L").save(PICTURES / "ice_growth.png")
        print("ice", (columns, rows))


def sprout(x, y, angle, long, wide, start, depth, found):
    """A spike with younger ones at its foot. Those come first in the list, so they are behind it."""
    time = 0.20 + long / 400
    for _ in range(rng.integers(2, 5) if depth else 0):
        part = rng.uniform(0.0, 0.30)
        side = rng.choice([-1, 1])
        smaller = rng.uniform(0.28, 0.62)
        sprout(
            x + np.sin(angle) * long * part + side * wide * rng.uniform(0.1, 0.5), y - np.cos(angle) * long * part,
            angle + side * rng.uniform(0.16, 0.62), long * smaller, wide * rng.uniform(0.45, 0.75),
            start + time * (part + rng.uniform(0.15, 0.45)), depth - 1, found,
        )
    found.append((x, y, angle, long, wide, rng.normal(0, 0.16) - angle * 0.15, start, time, rng.uniform(0.12, 0.40)))


def paint():
    ice = Ice()
    middle, ground = SIZE[0] / 2, GROUND
    # Clumps to both sides of the player: where, how high at most, and how many. No two are alike.
    clumps = [(-88, 158, 4), (-56, 92, 2), (-116, 82, 3), (84, 134, 3), (113, 104, 3), (58, 70, 2), (124, 44, 2), (-126, 40, 2)]
    found = []
    for at, high, count in clumps:
        for i in range(count):
            x = at + rng.normal(0, 7)
            long = high * (1 if i == 0 else rng.uniform(0.35, 0.8))
            angle = x / 400 + rng.normal(0, 0.13)
            start = 0.03 + abs(at) / 130 * 0.16 + rng.uniform(0, 0.14) + (0.05 * i)
            sprout(middle + x, ground - 4, angle, long, 6 + long * 0.105, start, 2, found)
    # Low ice in front of the feet and all along the ground.
    for x in np.concatenate([rng.normal(0, 75, 46), rng.uniform(-132, 132, 26)]):
        if abs(x) > 134:
            continue
        long = rng.gamma(3.0, 3.4) + 4
        if abs(x) < 45:
            long = min(long, 13)
        found.append((middle + x, ground - rng.uniform(0, 5), x / 260 + rng.normal(0, 0.38), long, 3.5 + long * 0.22,
                      rng.normal(0, 0.3), abs(x) / 135 * 0.30, 0.16, 0.5))
    # Hoar: short white needles that cover where it all comes out of the snow.
    for x in rng.normal(0, 1, 900):
        x = x * 76
        if abs(x) < 137:
            high = 9 * np.exp(-((abs(x) - 88) / 38) ** 2) + 3
            found.append((middle + x, ground + rng.uniform(-high, 5), rng.normal(x / 300, 0.75), rng.uniform(4, 12), 2.2,
                          rng.normal(0, 0.4), abs(x) / 135 * 0.34 + rng.uniform(0, 0.12), 0.10, 1.3))
    last = max(spike[6] + spike[7] for spike in found)
    for spike in found:
        ice.grow((*spike[:6], spike[6] / last * 0.97, spike[7] / last * 0.97, spike[8]))
    ice.save()


if __name__ == "__main__":
    paint()
