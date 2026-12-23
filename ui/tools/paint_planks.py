"""Paints the planks of the main menu, and the ice that grows on the one that is chosen.

    python ui/tools/paint_planks.py [number ...]

Every plank is another old piece of wood. It is a relief of grain that flows around knots, with
cracks, splintered ends and beaten iron, lit from the upper right, and its shadows are eaten black
by the brush like those of the fighters.
menu_plank_*.png is the plank, menu_frost_*.png the ice on it, and menu_frost_*_growth.png says
when each spot of it freezes, which ice.gdshader plays.
Needs numpy, scipy and pillow.
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

from forge import FINER, PICTURES, make_noise
from paint_ice import Ice

SHOWN = 2
SCALE = SHOWN * FINER
# As it is shown: the wood, and the room around it for what sticks out.
WOOD = (460, 48)
ROOM = (40, 16, 40, 30)
INK = np.array((13, 11, 16), float)
BROWN = np.array([(19, 14, 17), (38, 28, 28), (60, 44, 38), (86, 63, 51), (116, 87, 68), (152, 120, 96)], float)
IRON = np.array([(18, 18, 27), (36, 38, 52), (58, 62, 80), (88, 95, 114), (134, 144, 160), (196, 206, 214)], float)
SNOW = np.array([(52, 58, 80), (96, 106, 134), (146, 156, 180), (190, 196, 210), (224, 224, 228)], float)
RIME = np.array([(44, 62, 90), (88, 118, 146), (138, 168, 188), (198, 214, 222)], float)
LIGHT = np.array((0.55, -0.70))


class Piece:
    """A picture in the making, in the finer pixels. Places are given as they are shown."""

    def __init__(self, seed, wood=WOOD, room=ROOM):
        self.rng = np.random.default_rng(seed)
        self.wood, self.room = wood, room
        self.size = (room[0] + wood[0] + room[2], room[1] + wood[1] + room[3])
        self.shape = (self.size[1] * SCALE, self.size[0] * SCALE)
        self.y, self.x = np.mgrid[: self.shape[0], : self.shape[1]].astype(np.float32) / SCALE
        self.x -= room[0]
        self.y -= room[1]
        self.color = np.zeros((*self.shape, 3))
        self.alpha = np.zeros(self.shape)
        self.snowed = np.zeros(self.shape, bool)

    def put(self, color, where):
        where = np.asarray(where, float)[..., None]
        old = self.alpha[..., None]
        over = where + old * (1 - where)
        self.color = np.where(over > 0, (color * where + self.color * old * (1 - where)) / np.maximum(over, 1e-4), 0)
        self.alpha = over[..., 0]

    def noise(self, across, down=None, angle=0.0):
        """From -1 to 1, with blobs of a size as it is shown."""
        return make_noise(self.shape, across * SCALE, (down or across) * SCALE, angle)

    def wander(self, size, most, along=1):
        """A line that wanders, one value for each column or row."""
        count = self.shape[1] if along else self.shape[0]
        raw = ndimage.gaussian_filter1d(self.rng.normal(size=count + 400), size * SCALE)[200:-200]
        return raw / (np.abs(raw).max() + 1e-9) * most

    def inked(self, mask, color, line=1.5):
        """Puts something with an outline, which is heavier below and on the left."""
        away = ndimage.distance_transform_edt(~mask)
        moved = np.roll(mask, (int(0.7 * SCALE), -int(0.5 * SCALE)), (0, 1))
        self.put(INK, (away < line * SCALE) | (ndimage.distance_transform_edt(~moved) < line * SCALE * 0.8))
        self.put(color, mask)

    def relief(self, height, colors, middle=0.46, strength=0.30, hatch=True):
        """Turns a height, in shown pixels, into flat tones with hatching where it turns dark."""
        down, across = np.gradient(ndimage.gaussian_filter(height, 0.35 * SCALE), 1 / SCALE)
        light = -(across * LIGHT[0] + down * LIGHT[1])
        tone = middle + np.clip(light, -1.4, 1.4) * strength
        if hatch:
            lines = np.abs(((self.x + self.y * 0.5) / 2.6 + self.noise(9) * 0.25) % 1 - 0.5) * 2
            tone = np.where((lines < 0.42) & (np.abs(tone - 0.34) < 0.07), 0.16, tone)
        return tone

    def paint(self, tone, colors):
        steps = np.clip(tone, 0, 0.999) * len(colors)
        flat = colors[steps.astype(int)]
        smooth = np.stack([np.interp(steps - 0.5, range(len(colors)), colors[:, i]) for i in range(3)], -1)
        return flat * 0.75 + smooth * 0.25

    def board(self, ends=(10, 10), wavy=1.6, knots=3, cracks=5, dark=0.0):
        """The wood. Its ends are broken off along the grain."""
        wide, high = self.wood
        top, low = self.wander(38, wavy) + self.wander(6, 0.6), high + self.wander(30, wavy) + self.wander(5, 0.8)
        # Splinters: every strand of the wood ends somewhere else.
        rows = self.shape[0]
        strands = self.wander(1.6, 1.0, 0) * 0.6 + self.wander(0.5, 1.0, 0) * 0.4
        other = self.wander(1.4, 1.0, 0) * 0.6 + self.wander(0.5, 1.0, 0) * 0.4
        left = (strands[:rows, None] * 0.9 + 0.5) * ends[0]
        right = wide - (other[:rows, None] * 0.9 + 0.5) * ends[1]
        board = (self.y > top) & (self.y < low) & (self.x > left) & (self.x < right)
        board = ndimage.binary_opening(board, iterations=int(0.5 * SCALE))
        # Grain lines are the heights of a slope across the board, pushed aside by knots.
        across = self.y + self.noise(120, 14) * 3.0 + self.noise(34, 6) * 0.8
        height = np.zeros(self.shape)
        for _ in range(knots):
            at_x, at_y = self.rng.uniform(70, wide - 60), self.rng.uniform(8, high - 8)
            size = self.rng.uniform(2.6, 5.0)
            far = np.hypot((self.x - at_x) / 2.4, self.y - at_y)
            across += np.sign(self.y - at_y) * size * 1.6 * np.exp(-((far / (size * 1.7)) ** 2)) * -1
            rings = np.hypot((self.x - at_x) / 1.5, self.y - at_y)
            height -= np.clip(1 - rings / size, 0, 1) * 2.6
            height += np.exp(-(((rings - size) / 1.0) ** 2)) * 0.8
        fine = np.sin(across * 2.3 + self.noise(60, 4) * 2.2)
        broad = np.sin(across * 0.72 + 1.0 + self.noise(90, 9) * 1.4)
        height += fine * 0.24 + broad * 0.65 + self.noise(26, 0.7) * 0.30
        split = np.zeros(self.shape, bool)
        for i in range(cracks):
            at = self.rng.uniform(4, high - 4)
            long = self.rng.uniform(30, 120)
            start = [ends[0] * 0.5, wide - ends[1] * 0.5 - long, self.rng.uniform(40, wide - 160)][min(i, 2)]
            part = (self.x - start) / long
            thick = self.rng.uniform(0.6, 1.2) * np.clip(np.minimum(part, 1 - part) * 6 if i > 1 else (1 - part if i == 0 else part) * 2.2, 0, 1)
            thick = np.where((part > 0) & (part < 1), thick, 0)
            split |= np.abs(across - at - np.interp(self.x, np.linspace(start, start + long, 8), self.rng.normal(0, 0.5, 8))) < thick
        inside = ndimage.distance_transform_edt(board) / SCALE
        height += np.minimum(inside, 4.0) * 0.55
        height -= ndimage.gaussian_filter(split.astype(float), 0.5 * SCALE) * 2.6
        tone = self.relief(height, BROWN, 0.48 - dark, 0.27, False)
        # A few long strokes of ink along the grain.
        strokes = self.noise(46, 0.9)
        tone = np.where((strokes > 0.62) & (tone < 0.52), 0.14, tone)
        tone += self.noise(110, 20) * 0.07 + self.noise(12, 1.0) * 0.05
        # The lower edge lies in its own shadow, and light catches on the upper one.
        tone -= np.clip((self.y - high + 13) / 13, 0, 1) * 0.20
        color = self.paint(tone, BROWN)
        # Where it is worn it is gray, like all wood that stood in the weather.
        gray = color.mean(-1, keepdims=True) * np.array((1.02, 0.98, 1.06))
        worn = np.clip(0.45 + self.noise(80, 12) * 0.6, 0, 0.9)[..., None]
        color = color * (1 - worn * 0.65) + gray * worn * 0.65
        color[split] = INK
        self.inked(board, color, 2.0)
        self.mask = board
        return board

    def strap(self, at, wide=13, over=3.0):
        """An iron band around the wood, beaten and riveted."""
        high = self.wood[1]
        lean = self.rng.uniform(-0.03, 0.03)
        x = self.x - at - self.y * lean
        edge = self.wander(7, 0.7, 0)[:, None]
        band = (np.abs(x + edge) < wide / 2) & (self.y > -over) & (self.y < high + over)
        height = np.minimum(ndimage.distance_transform_edt(band) / SCALE, 1.8) * 1.1 + self.noise(4) * 0.5
        rivets = np.zeros(self.shape, bool)
        for y in (9, high - 10):
            far = np.hypot(x, self.y - y)
            height += np.sqrt(np.clip(1 - (far / 3.2) ** 2, 0, 1)) * 2.6
            rivets |= np.abs(far - 3.5) < 0.5
        tone = self.relief(height, IRON, 0.40, 0.30) - np.clip((self.y - high + 12) / 14, 0, 1) * 0.18
        color = self.paint(tone, IRON)
        rust = np.clip(self.noise(7, 11) * 1.6 - 0.5, 0, 1)[..., None] * 0.5
        color = color * (1 - rust) + color.mean(-1, keepdims=True) * np.array((1.35, 0.85, 0.75)) * rust
        color[rivets & band] = INK
        # Its shadow on the wood
        self.put(INK, ndimage.gaussian_filter(np.roll(band, (int(1.5 * SCALE), -int(2.2 * SCALE)), (0, 1)).astype(float), SCALE) * self.mask * 0.6)
        self.inked(band, color, 1.4)
        self.mask = self.mask | band

    def grit(self, mask):
        """The dark side of everything in the game: black that eats in from below and from the left with
        a ragged, brushed edge, and strokes of ink all over."""
        strokes = self.noise(20, 0.75, 62)
        fine = self.noise(8, 0.45, 62)
        filled = ndimage.binary_closing(mask, iterations=SCALE)
        below = np.where(filled, filled[::-1].cumsum(0)[::-1], 0) / SCALE
        beside = np.where(filled, filled.cumsum(1), 0) / SCALE
        rough = strokes * 0.65 + fine * 0.35
        swell = self.noise(70, 70) * 3.0
        black = (below < 8.5 + rough * 7.5 + swell) | (beside < 7 + rough * 7.0)
        dusk = (below < 17 + rough * 9 + swell * 1.5) | (beside < 15 + rough * 12)
        dark = np.where(dusk, 0.56, 1.0) * (1 + rough * 0.20)
        dark = np.where((strokes > 0.80) & (fine > -0.2), dark * 0.45, dark)
        color = self.color * dark[..., None]
        color = np.where(black[..., None], INK + self.color * 0.10, color)
        self.color = np.where(mask[..., None], color, self.color)

    def snow(self, mask, most=7.0, least=0.0, share=0.0):
        """Snow on whatever faces up, in heaps with bare places between them."""
        above = np.roll(mask, 1, 0)
        above[0] = False
        soft = ndimage.gaussian_filter(mask.astype(np.float32), 1.6 * SCALE)
        down, across = np.gradient(soft)
        level = down / (np.hypot(down, across) + 1e-6)
        top = mask & ~above & (level > 0.70)
        spread = ndimage.uniform_filter1d(top.any(0).astype(np.float32), int(12 * SCALE))
        heap = self.wander(26, 1.0) * 0.7 + self.wander(8, 1.0) * 0.4 + share
        thick = np.clip(least + (most - least) * np.clip(heap + 0.35, 0, 1), 0, most) * np.clip(spread * 1.4 - 0.2, 0, 1)
        far, near = ndimage.distance_transform_edt(~top, return_indices=True)
        reach = thick[near[1]] * SCALE
        snow = far < reach * np.where(self.y * SCALE + self.room[1] * SCALE < near[0], 0.75, 1.0)
        snow = ndimage.gaussian_filter(snow.astype(np.float32), 0.9 * SCALE) > 0.5
        snow = ndimage.binary_opening(snow, iterations=int(0.6 * SCALE))
        # Crumbs on the splinters would only be dots.
        names, count = ndimage.label(snow)
        wide = [
            part[1].stop - part[1].start > 16 * SCALE and part[0].start < (self.room[1] + 4) * SCALE for part in ndimage.find_objects(names)
        ]
        snow = np.array([False] + wide)[names]
        self.snowed |= snow
        inner = np.minimum(ndimage.distance_transform_edt(snow) / SCALE, 4.0)
        down, across = np.gradient(ndimage.gaussian_filter(inner, 0.8 * SCALE), 1 / SCALE)
        tone = 0.66 + down * 0.42 - across * 0.22 + self.noise(9, 4) * 0.05 + self.noise(16, 0.8, 62) * 0.15
        self.inked(snow, self.paint(tone, SNOW), 1.5)
        self.mask = self.mask | snow

    def icicles(self, spots):
        """Each is x, y and length."""
        for x, y, long in spots:
            bend = self.rng.normal(0, 0.05)
            part = (self.y - y) / long
            half = (0.9 + long * 0.10) * np.clip(1 - part, 0, 1) ** 0.8 * (1 + 0.16 * np.sin(part * 14 + x))
            side = (self.x - x - bend * (self.y - y)) / np.maximum(half, 0.05)
            drop = (np.abs(side) < 1) & (part > -0.12) & (part < 1)
            tone = np.where(side < -0.2, 0.18, np.where(side < 0.35, 0.55, 0.9)) - part * 0.12
            self.inked(drop, self.paint(tone, RIME), 1.2)
            self.mask = self.mask | drop

    def frost(self, name):
        """The ice for the same piece, made of the same heavy icicles as those around who is ready: they
        break out of both ends and hang from the lower edge, under a rough crust of snow. The wood only
        gets colder."""
        wide, high = self.wood
        x, y, rng = self.x, self.y, self.rng
        ice = Ice(self.size)
        spikes = []
        for side, end in ((-1, 0), (1, wide)):
            # Where on the end, which way (0 is up, 90 is out), how long and how thick.
            for down, way, long, thick in ((12, 62, 26, 13), (40, 116, 27, 13), (27, 90, 36, 16)):
                angle = np.radians(way + rng.uniform(-9, 9)) * side
                spikes.append((end - side * 9, down + rng.uniform(-2, 2), angle, long * rng.uniform(0.8, 1.15) + 6, thick, 0.05))
        at = rng.uniform(14, 26)
        while at < wide - 14:
            near = min(at, wide - at) / (wide / 2)
            spikes.append((at, high, np.pi + rng.uniform(-0.10, 0.10), rng.uniform(11, 23) - near * 4, rng.uniform(8, 12), 0.12 + near * 0.5))
            at += rng.choice([rng.uniform(9, 13), rng.uniform(30, 58)])
        for at_x, at_y, angle, long, thick, start in spikes:
            ice.grow((at_x + self.room[0], at_y + self.room[1], angle, long, thick, rng.normal(0, 0.12), start, 0.30))

        def broken(count, most):
            """A line of straight pieces, like snow that broke off."""
            spots = np.sort(np.r_[0, wide, rng.uniform(0, wide, count)])
            return np.interp(x[0], spots, rng.uniform(-most, most, len(spots)))

        # Heavier toward the ends, where it all comes from, and thin at the very tips.
        away = np.minimum(x[0], wide - x[0])
        tips = np.clip((away + 7) / 12, 0, 1) ** 0.5
        top = high - (4.5 + 6 * np.exp(-((away / 45) ** 2)) + broken(34, 2.2)) * tips
        low = high + (3.0 + broken(46, 2.6)) * tips
        crust = (y > top) & (y < low) & (x > -7) & (x < wide + 7)
        outline = (ndimage.distance_transform_edt(~crust) < 1.7 * SCALE) & ~crust
        part = np.clip((y - top) / np.maximum(low - top, 1), 0, 1)
        tone = 0.98 - part * 0.95 + self.noise(16, 0.8, 62) * 0.24
        shades = SNOW[(np.clip(tone, 0, 0.999) * len(SNOW)).astype(int)]
        # The cold spreads unevenly, along the grain.
        born = np.clip(np.minimum(x, wide - x) / (wide / 2), 0, 1) * 0.55
        born = np.clip(born + self.noise(60, 9) * 0.10 + self.noise(30, 2.5) * 0.06, 0, 1)
        for where, paint in ((outline, INK), (crust, shades)):
            ice.born = np.where(where, np.minimum(born, np.where(ice.alpha > 0, ice.born, 1)), ice.born)
            ice.color = np.where(where[..., None], paint, ice.color)
            ice.alpha = np.maximum(ice.alpha, where)
        solid = ndimage.binary_closing(self.alpha > 0.5, iterations=SCALE)
        cold = solid & ~self.snowed & (ice.alpha <= 0)
        ice.born = np.where(cold, born + 0.05, ice.born)
        color = np.where(cold[..., None], np.array((66.0, 96, 130)), ice.color)
        Image.fromarray(self.shrink(color, np.where(cold, 0.32, ice.alpha)), "RGBA").save(PICTURES / f"{name}.png")
        born = np.clip(ice.born, 0, 0.98) * 255
        born = born.reshape(self.size[1] * SHOWN, FINER, -1, FINER).mean((1, 3)).round().astype(np.uint8)
        Image.fromarray(born, "L").save(PICTURES / f"{name}_growth.png")

    def shrink(self, color, alpha):
        rows, columns = self.size[1] * SHOWN, self.size[0] * SHOWN
        weighed = np.dstack([color * alpha[..., None], alpha * 255])
        small = weighed.reshape(rows, FINER, columns, FINER, -1).mean((1, 3))
        small[..., :-1] /= np.maximum(small[..., -1:] / 255, 1e-3)
        return small.clip(0, 255).round().astype(np.uint8)

    def save(self, name):
        Image.fromarray(self.shrink(self.color, self.alpha), "RGBA").save(PICTURES / f"{name}.png")
        print(name, (self.size[0] * SHOWN, self.size[1] * SHOWN))


def paint_plank(seed, ends, icicles, snow, straps):
    piece = Piece(seed)
    piece.board(ends, wavy=1.4 + seed % 3 * 0.5, knots=2 + seed % 3, cracks=4 + seed % 3)
    for at, wide in zip((27, WOOD[0] - 27), straps):
        piece.strap(at + piece.rng.uniform(-3, 3), wide)
    piece.grit(piece.mask)
    piece.snow(piece.mask, snow[0], share=snow[1])
    piece.icicles([(x, WOOD[1] + 1, long) for x, long in icicles])
    return piece


# Each has its own wood: the seed, how far the ends are broken off, its icicles, the snow on it (how
# thick, how much), and how wide the iron is. The menu has them in this order.
PLANKS = [
    (3, (12, 20), [(64, 9), (71, 14), (302, 8)], (6.0, -0.15), (13, 13)),
    (14, (8, 24), [(147, 12), (238, 7), (245, 13)], (6.5, -0.25), (11, 15)),
    (25, (22, 10), [(112, 12), (330, 9), (336, 5)], (5.5, -0.10), (14, 11)),
    (36, (12, 10), [(188, 13), (194, 7)], (6.5, -0.20), (12, 12)),
    (47, (18, 14), [(98, 6), (290, 12), (297, 6)], (6.0, -0.30), (12, 14)),
    (58, (9, 18), [(214, 11), (220, 6), (380, 8)], (5.5, -0.15), (15, 12)),
    (69, (16, 9), [(84, 11), (262, 7)], (6.0, -0.25), (12, 13)),
]

if __name__ == "__main__":
    for number, plan in enumerate(PLANKS, 1):
        if len(sys.argv) == 1 or str(number) in sys.argv:
            piece = paint_plank(*plan)
            piece.save(f"menu_plank_{number}")
            piece.frost(f"menu_frost_{number}")
