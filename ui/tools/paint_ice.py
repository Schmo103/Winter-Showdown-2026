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
SIZE = (330, 152)
GROUND = 140
SHOWN = 2
FINER = 2
SCALE = SHOWN * FINER
INK = np.array((13, 11, 18))
# Few and muted, like the steel of the fighters.
GLASS = np.array([(18, 26, 46), (40, 64, 98), (74, 114, 150), (118, 162, 192), (172, 208, 224), (230, 243, 247)], float)
FROST = np.array([(92, 108, 146), (146, 164, 194), (196, 208, 224), (236, 238, 242)], float)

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
        bulge = 1 + 0.13 * np.interp(part, np.linspace(0, 1, 9), rng.normal(size=9))
        half = wide * SCALE / 2 * np.clip(1 - part, 0, 1) ** 0.80 * np.clip(bulge, 0.6, 1.5)
        half = np.maximum(ndimage.gaussian_filter1d(half, 2), 0.5 * SCALE * (1 - part) + 0.2)
        room = int(half.max()) + 20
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

        # Broken sides instead of a round one, lit from the upper right in flat tones. Where light
        # turns into shadow it is hatched, like everything that is inked in the game.
        sheet = int(rng.integers(0, 500))
        spots = [np.clip(off * 1.6 + 250 + sheet / 4, 0, 699), (near * 3.0 + sheet * 3) % 1399]
        threads = ndimage.map_coordinates(self.streaks, spots, order=1)
        blotch = ndimage.map_coordinates(self.blotches, spots, order=1)
        ridge = rng.uniform(-0.25, 0.10) + 0.22 * np.interp(along, np.linspace(0, 1, 7), rng.normal(size=7))
        second = ridge + rng.uniform(0.38, 0.62)
        tone = np.where(side < ridge, 0.17, np.where(side < second, 0.56, 0.80))
        tone = tone + np.sin(angle) * 0.10 + along * 0.13 + blotch * 0.12 + threads * 0.05
        tone -= 0.22 * np.clip(1 - along * 3.2, 0, 1) * (side < second)
        hatch = np.abs(((across - down * 0.55) / (2.3 * SCALE) + blotch * 0.3) % 1 - 0.5) * 2
        turning = np.clip(1 - np.abs(side - ridge - 0.10) / 0.26, 0, 1) * (side > ridge)
        tone = np.where(hatch < turning * 0.75, 0.20, tone)
        crack = (np.abs(side - ridge) < 0.05 + 0.03 * blotch) & (threads > -0.5)
        tone = np.where(crack, 0.93, tone)
        color = GLASS[(np.clip(tone, 0, 0.999) * 6).astype(int)]
        # Rime on the lower part.
        rime = np.clip((frosty - along + blotch * 0.22 + threads * 0.12) / 0.16, 0, 1)
        white = FROST[np.clip(((0.45 + side * 0.32 + threads * 0.22) * 4).astype(int), 0, 3)]
        color += (white - color) * (rime * 0.85)[..., None]

        line = (far < half[near] + (2.0 + 0.7 * blotch + 0.7 * (side < 0)) * FINER * 1.3) & ~body
        tip = 1 - np.clip(near == count - 1, 0, 1) * (far > half[near] + 2)
        solid = np.clip(body + line * tip, 0, 1)
        color = np.where(body[..., None], color, INK)
        before = np.where(self.alpha[area] > 0, self.born[area], 1.0)
        self.color[area] = np.where(solid[..., None] > 0, color, self.color[area])
        self.alpha[area] = np.maximum(self.alpha[area], solid)
        # The middle freezes first, so a growing spike always has a point.
        born = start + time * (along * 0.80 + np.abs(side).clip(0, 1.2) * 0.16 + threads * 0.03)
        # Where older ice stands behind it nothing may be missing until then, or its tip would float.
        self.born[area] = np.where(solid > 0, np.minimum(born, before), self.born[area])

    def bank(self):
        """Snow that the ice pushed up, in front of everything, which creeps out from the middle."""
        down, across = np.mgrid[: self.shape[0], : self.shape[1]] / SCALE
        away = across - SIZE[0] / 2
        lumps = make_noise((1, self.shape[1]), 15 * SCALE, 0.1)[0]
        crumbs = make_noise((1, self.shape[1]), 4 * SCALE, 0.1)[0]
        ends = np.clip((139 - np.abs(away[0]) + lumps * 3) / 14, 0, 1) ** 0.6
        high = (5.5 + 5.5 * np.exp(-(((np.abs(away[0]) - 96) / 32) ** 2)) + lumps * 2.4 + crumbs * 0.9) * ends
        low = (4.0 + lumps[::-1] * 2.0 + crumbs[::-1] * 1.0) * ends
        level = down - GROUND
        snow = (level > -high) & (level < low) & (ends > 0)
        edge = (ndimage.distance_transform_edt(~snow) < 1.0 * SCALE) & ~snow
        part = (level + high) / np.maximum(high + low, 1)
        slope = np.gradient(ndimage.gaussian_filter1d(high, 2 * SCALE)) * SCALE
        grain = make_noise(self.shape, 9 * FINER, 3 * FINER)
        tone = 0.92 - part * 0.62 - slope * 0.35 + grain * 0.10
        color = FROST[(np.clip(tone, 0, 0.999) * 4).astype(int)]
        born = np.abs(away) / 139 * 0.42 + lumps * 0.03 + np.clip(1 - part, 0, 1) * 0.08
        for where, paint in ((edge, INK), (snow, color)):
            self.born = np.where(where, np.minimum(born, np.where(self.alpha > 0, self.born, 1)), self.born)
            self.color = np.where(where[..., None], paint, self.color)
            self.alpha = np.maximum(self.alpha, where)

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
    time = 0.24 + long / 300
    for _ in range(rng.integers(1, 4) if depth else 0):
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
    clumps = [(-92, 84, 2), (-62, 48, 2), (-118, 52, 2), (88, 70, 2), (114, 56, 2), (64, 36, 1), (127, 26, 1), (-129, 24, 1)]
    found = []
    for at, high, count in clumps:
        for i in range(count):
            x = at + rng.normal(0, 7)
            long = high * (1 if i == 0 else rng.uniform(0.35, 0.8))
            angle = x / 400 + rng.normal(0, 0.13)
            start = 0.03 + abs(at) / 130 * 0.16 + rng.uniform(0, 0.14) + (0.05 * i)
            sprout(middle + x, ground - 4, angle, long, 9 + long * 0.17, start, 1, found)
    # Low ice in front of the feet and all along the ground.
    for x in np.concatenate([rng.normal(0, 75, 20), rng.uniform(-132, 132, 14)]):
        if abs(x) > 134:
            continue
        long = rng.gamma(3.0, 2.2) + 5
        if abs(x) < 45:
            long = min(long, 13)
        found.append((middle + x, ground - rng.uniform(0, 5), x / 260 + rng.normal(0, 0.38), long, 5 + long * 0.34,
                      rng.normal(0, 0.3), abs(x) / 135 * 0.30, 0.16, 0.5))
    last = max(spike[6] + spike[7] for spike in found)
    for spike in found:
        ice.grow((*spike[:6], spike[6] / last * 0.97, spike[7] / last * 0.97, spike[8]))
    ice.bank()
    ice.save()


if __name__ == "__main__":
    paint()
