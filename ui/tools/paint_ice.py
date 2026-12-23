"""Paints the ice that grows around a player who is ready, and when each spot of it freezes.

    python ui/tools/paint_ice.py

A few heavy icicles, bent and uneven, in the flat dark tones and thick ink of the fighters. ice.png
is how it looks when all of it has grown. ice_growth.png says when, from black (at once) to white
(last), and ice.gdshader plays that.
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
GLASS = np.array([(28, 38, 60), (62, 86, 114), (118, 150, 174), (188, 208, 218)], float)
FROST = np.array([(70, 78, 104), (118, 130, 158), (166, 176, 196), (208, 212, 220)], float)

rng = np.random.default_rng(23)


class Ice:
    def __init__(self, size=SIZE):
        self.shape = (size[1] * SCALE, size[0] * SCALE)
        self.color = np.zeros((*self.shape, 3))
        self.alpha = np.zeros(self.shape)
        self.born = np.ones(self.shape)

    def grow(self, spike):
        """Adds one spike in front of what is there."""
        x, y, angle, long, wide, bend, start, time = spike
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

        # Two broken sides, lit from the upper right in flat tones, with a few strokes of ink where
        # light turns into shadow. That is all: small things are lost at the size it is seen.
        ridge = rng.uniform(-0.22, 0.08) + 0.12 * np.interp(along, np.linspace(0, 1, 5), rng.normal(size=5))
        strokes = np.abs(((across - down * 0.55) / (4.2 * SCALE)) % 1 - 0.5) * 2
        shaded = (side < ridge) | ((side < ridge + 0.42) & (strokes < 0.42 * (1 - along)))
        tone = np.where(shaded, 1, np.where(side > ridge + 0.55, 3, 2))
        tone = np.where((side < ridge) & (along < 0.42 + side * 0.25), 0, tone)
        color = GLASS[tone]
        line = (far < half[near] + (3.0 + 1.2 * (side < 0)) * FINER * 1.3) & ~body
        tip = 1 - np.clip(near == count - 1, 0, 1) * (far > half[near] + 2)
        solid = np.clip(body + line * tip, 0, 1)
        color = np.where(body[..., None], color, INK)
        before = np.where(self.alpha[area] > 0, self.born[area], 1.0)
        self.color[area] = np.where(solid[..., None] > 0, color, self.color[area])
        self.alpha[area] = np.maximum(self.alpha[area], solid)
        # The middle freezes first, so a growing spike always has a point.
        born = start + time * (along * 0.80 + np.abs(side).clip(0, 1.2) * 0.16)
        # Where older ice stands behind it nothing may be missing until then, or its tip would float.
        self.born[area] = np.where(solid > 0, np.minimum(born, before), self.born[area])

    def bank(self):
        """Snow that the ice pushed up, in front of everything, which creeps out from the middle."""
        down, across = np.mgrid[: self.shape[0], : self.shape[1]] / SCALE
        away = across - SIZE[0] / 2
        lumps = make_noise((1, self.shape[1]), 15 * SCALE, 0.1)[0]
        ends = np.clip((139 - np.abs(away[0]) + lumps * 3) / 14, 0, 1) ** 0.6
        high = (5.5 + 5.5 * np.exp(-(((np.abs(away[0]) - 96) / 32) ** 2)) + lumps * 2.8) * ends
        low = (4.0 + lumps[::-1] * 2.0) * ends
        level = down - GROUND
        snow = (level > -high) & (level < low) & (ends > 0)
        edge = (ndimage.distance_transform_edt(~snow) < 1.6 * SCALE) & ~snow
        part = (level + high) / np.maximum(high + low, 1)
        slope = np.gradient(ndimage.gaussian_filter1d(high, 2 * SCALE)) * SCALE
        grain = make_noise(self.shape, 26 * FINER, 1.8 * FINER, 62)
        tone = 0.95 - part * 0.80 - slope * 0.35 + grain * 0.10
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


def paint():
    ice = Ice()
    middle, ground = SIZE[0] / 2, GROUND
    # Clumps to both sides of the player: where, how high at most, and how many. No two are alike.
    # x, height, width and lean of each, the ones behind first.
    spikes = [
        (-94, 80, 25, -0.10), (90, 68, 23, 0.10), (-117, 46, 20, -0.34), (115, 50, 20, 0.30),
        (-68, 44, 18, 0.10), (66, 34, 17, -0.06), (-103, 27, 16, -0.12), (100, 25, 15, 0.16), (-132, 20, 12, -0.50),
    ]
    found = []
    for i, (x, long, wide, lean) in enumerate(spikes):
        start = 0.10 + rng.uniform(0, 0.10) + 0.035 * i
        found.append((middle + x, ground - 2, lean, long, wide, rng.normal(0, 0.10) - lean * 0.25, start, 0.24 + long / 300))
    last = max(spike[6] + spike[7] for spike in found)
    for spike in found:
        ice.grow((*spike[:6], spike[6] / last * 0.97, spike[7] / last * 0.97))
    ice.bank()
    ice.save()


if __name__ == "__main__":
    paint()
