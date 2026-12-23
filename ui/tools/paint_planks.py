"""Paints the planks of the main menu, and the frost that grows on the one that is chosen.

    python ui/tools/paint_planks.py [name ...]

Every plank is another old piece of wood with something of the fight still on it. The wood is a
relief of grain that flows around knots, with cracks and splintered ends, lit from the upper right.
menu_plank_*.png is the plank, menu_frost_*.png the frost on it, and menu_frost_*_growth.png says
when each spot of it freezes, which ice.gdshader plays.
Needs numpy, scipy and pillow, and the weapons that bake_weapons.gd makes.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from forge import FINER, PICTURES, make_noise
from paint_menu_scene import WEAPONS, draw_arrow, turn

BONES = Path(__file__).resolve().parents[2] / "map" / "wyrms_rest" / "textures"
SHOWN = 2
SCALE = SHOWN * FINER
# As it is shown: the wood, and the room around it for what sticks out.
WOOD = (460, 54)
ROOM = (56, 38, 60, 40)
INK = np.array((13, 11, 16), float)
BROWN = np.array([(22, 16, 20), (42, 31, 32), (62, 46, 43), (84, 63, 55), (110, 85, 72), (146, 118, 100)], float)
IRON = np.array([(18, 18, 27), (36, 38, 52), (58, 62, 80), (88, 95, 114), (134, 144, 160), (196, 206, 214)], float)
GARNET = np.array([(34, 10, 18), (66, 16, 29), (100, 25, 39), (134, 38, 50), (164, 62, 68), (196, 104, 100)], float)
SNOW = np.array([(92, 108, 146), (146, 162, 194), (198, 206, 224), (236, 234, 240), (252, 248, 248)], float)
RIME = np.array([(84, 122, 160), (134, 178, 208), (190, 222, 236), (236, 247, 250)], float)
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
        self.inked(board, color, 1.6)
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

    def place(self, picture, x, y, shadow=0.55):
        """Puts a picture with its middle at a place, and its shadow on what is there."""
        full = np.zeros((*self.shape, 4))
        data = np.asarray(picture).astype(float) / 255
        left, top = int((x + self.room[0]) * SCALE - data.shape[1] / 2), int((y + self.room[1]) * SCALE - data.shape[0] / 2)
        a, b = max(top, 0), min(top + data.shape[0], self.shape[0])
        c, d = max(left, 0), min(left + data.shape[1], self.shape[1])
        full[a:b, c:d] = data[a - top : b - top, c - left : d - left]
        solid = full[..., 3]
        if shadow:
            fallen = np.roll(solid, (int(2.2 * SCALE), -int(3 * SCALE)), (0, 1))
            self.put(INK, ndimage.gaussian_filter(fallen, 1.2 * SCALE) * shadow * (self.alpha > 0.5))
        colors = full[..., :3] * 255
        gray = colors.mean(-1, keepdims=True)
        self.put((gray + (colors - gray) * 0.85) * np.array((0.96, 0.95, 1.04)), solid)
        return solid > 0.5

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
        wide = [part[1].stop - part[1].start > 16 * SCALE for part in ndimage.find_objects(names)]
        snow = np.array([False] + wide)[names]
        self.snowed |= snow
        inner = np.minimum(ndimage.distance_transform_edt(snow) / SCALE, 4.0)
        down, across = np.gradient(ndimage.gaussian_filter(inner, 0.8 * SCALE), 1 / SCALE)
        tone = 0.66 + down * 0.42 - across * 0.22 + self.noise(9, 4) * 0.07
        self.inked(snow, self.paint(tone, SNOW), 1.1)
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
            self.inked(drop, self.paint(tone, RIME), 0.9)
            self.mask = self.mask | drop

    def frost(self, name, grows=True):
        """Frost for the same piece: ferns of ice that grow in from its edges, short needles that stand
        out from them, and a cold skin over the rest."""
        rng, solid = self.rng, self.alpha > 0.5
        solid = ndimage.binary_opening(solid, iterations=SCALE)
        inside = ndimage.distance_transform_edt(solid) / SCALE
        down, across = np.gradient(ndimage.gaussian_filter(solid.astype(np.float32), 2 * SCALE))
        wood = (self.x > -8) & (self.x < self.wood[0] + 6) & (self.y > -7) & (self.y < self.wood[1] + 7)
        near_snow = ndimage.binary_dilation(self.snowed, iterations=int(1.5 * SCALE))
        ys, xs = np.nonzero(solid & (inside < 0.6) & wood & ~near_snow)
        # It gathers in places, and leaves others almost bare.
        crowd = np.clip(0.5 + self.noise(24, 24)[ys, xs] * 0.7, 0.12, 1)
        # It starts at the left strap and at the right one, and runs along the edges from there.
        def late(x):
            return np.minimum(np.abs(x - 26), np.abs(x - self.wood[0] + 26)) / (self.wood[0] / 2) * 0.55

        back, front, times = (Image.new("L", self.shape[::-1]) for _ in range(3))
        times.paste(255, (0, 0, *times.size))
        pens = [ImageDraw.Draw(page) for page in (back, front, times)]

        def stroke(x, y, angle, long, wide, tone, start, depth):
            count = max(int(long / 1.2), 3)
            for i in range(count):
                part = i / count
                nx, ny = x + np.cos(angle) * long / count, y + np.sin(angle) * long / count
                line = [((a + self.room[0]) * SCALE, (b + self.room[1]) * SCALE) for a, b in ((x, y), (nx, ny))]
                thick = max(1, int(wide * SCALE * (1 - part * 0.75)))
                born = int(min(start + long / 60 * part, 0.97) * 255)
                pens[0].line(line, fill=255, width=thick + int(0.9 * SCALE))
                pens[1].line(line, fill=int(255 * tone), width=thick)
                pens[2].line(line, fill=born, width=thick + int(0.9 * SCALE))
                if depth and i % 2 == 1:
                    side = 1 if i % 4 == 1 else -1
                    stroke(nx, ny, angle + side * rng.uniform(0.7, 1.1), long * (1 - part) * 0.45, wide * 0.65, tone * 0.92, start + long / 60 * part, depth - 1)
                x, y, angle = nx, ny, angle + rng.normal(0, 0.09)

        for i in rng.choice(len(ys), int(self.wood[0] * 1.9), p=crowd / crowd.sum()):
            x, y = xs[i] / SCALE - self.room[0], ys[i] / SCALE - self.room[1]
            angle = np.arctan2(down[ys[i], xs[i]], across[ys[i], xs[i]])
            start = late(x) + rng.uniform(0, 0.12)
            if rng.random() < 0.62:
                near_strap = np.exp(-late(x) * 7)
                long = rng.gamma(2.0, 3.0) + 3 + near_strap * 7
                stroke(x, y, angle + rng.normal(0, 0.55), min(long, 15 + near_strap * 9), rng.uniform(0.8, 1.5), rng.uniform(0.62, 1.0), start, 1)
            else:
                stroke(x, y, angle + np.pi + rng.normal(0, 0.5), rng.uniform(2.0, 4.6), rng.uniform(1.0, 1.6), rng.uniform(0.7, 1.0), start + 0.08, 0)
        back, front, born = (np.asarray(page) / 255 for page in (back, front, times))
        ragged = 3.2 + self.noise(9) * 2.4 + self.noise(2.5) * 1.0
        skin = np.clip((ragged - inside) / 0.7, 0, 1) * solid * ~self.snowed * wood
        back, front = back * ~self.snowed, front * ~self.snowed
        wash = solid * ~self.snowed * np.where(wood, 1, 0.5) * (0.24 + 0.22 * np.clip(1 - inside / 16, 0, 1))
        color = np.full((*self.shape, 3), (120.0, 178.0, 222.0))
        alpha = wash.copy()
        grain = 0.62 + self.noise(5, 2) * 0.25 - np.clip((self.y - self.wood[1] + 14) / 14, 0, 1) * 0.30
        for paint, where in ((self.paint(grain, RIME), skin * 0.92), (np.array((38, 62, 96.0)), back * 0.80), (self.paint(front * 0.99 + grain * 0.15 - 0.09, RIME), front > 0.02)):
            where = where.astype(float)
            over = where + alpha * (1 - where)
            color = np.where(over[..., None] > 0, (paint * where[..., None] + color * (alpha * (1 - where))[..., None]) / np.maximum(over, 1e-4)[..., None], 0)
            alpha = over
        slow = late(self.x) + np.clip(inside / 27, 0, 1) * 0.25 + self.noise(6) * 0.03
        born = np.where(back > 0, born, slow)
        Image.fromarray(self.shrink(color, alpha), "RGBA").save(PICTURES / f"{name}.png")
        if not grows:
            return
        born = np.clip(born * 255 / max(born[alpha > 0.05].max(), 0.01) * 0.98, 0, 255)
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


def weapon(name, long, slant):
    """A weapon with its handle at the upper left, `long` as it is shown, turned until its handle
    points left and its head right, and then by `slant`."""
    picture = Image.open(WEAPONS / f"{name}.png").convert("RGBA")
    down, across = np.nonzero(np.asarray(picture)[..., 3] > 128)
    axis = np.linalg.eigh(np.cov(across, down))[1][:, 1]
    angle = 40.6 if name == "bearded_axe" else np.degrees(np.arctan2(*(axis * np.sign(axis[0]))[::-1]))
    picture = turn(picture, slant - angle)
    size = long * SCALE / picture.width
    return picture.resize((int(picture.width * size), int(picture.height * size)), Image.LANCZOS)


# ---- The five of them

def paint_versus():
    """Laid across a greatsword."""
    piece = Piece(3)
    sword = piece.place(weapon("greatsword", 556, 1.2), 228, 27, 0)
    # Only its two ends show, or the guard would hang over the planks above and below.
    piece.alpha *= (piece.x < 10) | (piece.x > 440)
    piece.board((15, 22), knots=2, cracks=5)
    piece.strap(28)
    piece.strap(431)
    piece.mask |= sword & ((piece.x < 0) | (piece.x > 440))
    piece.snow(piece.mask, 6.5, share=-0.12)
    piece.icicles([(62, 55, 11), (69, 55, 17), (76, 56, 8), (300, 56, 10), (306, 56, 6)])
    return piece


def paint_endless():
    """A flail is wound around it."""
    piece = Piece(14)
    piece.board((8, 26), wavy=2.4, knots=4, cracks=4)
    piece.strap(24, 11)
    piece.strap(433, 15)
    flail = Image.open(WEAPONS / "flail.png").convert("RGBA")
    # Only its chain and its head, which hang over the right end.
    solid = np.asarray(flail)
    cut = int(solid.shape[0] * 0.38)
    flail = flail.crop((0, cut, flail.width, flail.height))
    flail = flail.crop(flail.getbbox())
    flail = flail.resize((int(flail.width * 76 * SCALE / flail.height), 76 * SCALE), Image.LANCZOS)
    piece.place(flail, 463, 43)
    nail = np.hypot(piece.x - 456, piece.y - 8)
    piece.inked(nail < 4, piece.paint(0.75 - (piece.y - 8) * 0.1 + (piece.x - 456) * 0.06, IRON), 1.4)
    piece.snow(piece.mask, 7.0, share=-0.1)
    piece.icicles([(140, 56, 8), (147, 56, 14), (238, 55, 16), (245, 55, 9), (251, 55, 6)])
    return piece


def paint_waves():
    """Something large clawed it, and left a tooth or two."""
    piece = Piece(25)
    piece.board((24, 12), wavy=2.0, knots=2, cracks=6)
    piece.strap(27, 14)
    piece.strap(432, 11)
    for i, start in enumerate((352, 365, 378, 390)):
        part = (piece.y + 4) / (47 + i * 3)
        bend = start + 36 * (1 - part).clip(0) ** 1.5 + np.sin(part * 5 + i) * 1.2
        half = 3.4 * np.sin(np.clip(part, 0, 0.999) * np.pi) ** 0.7 + 0.2
        gash = (np.abs(piece.x - bend) < half) & (part > 0.02) & (part < 1) & piece.mask
        lip = (np.abs(piece.x - bend + 0.4) < half + 1.5) & (part > 0) & (part < 1.03) & piece.mask
        piece.put(BROWN[5] * np.array((1.05, 0.98, 0.95)), lip * (piece.x > bend))
        piece.put(INK * 1.2 + np.array((16, 2, 5)), gash)
        piece.put(np.array((92, 18, 32)), gash & (np.abs(piece.x - bend + half * 0.45) < half * 0.28))
    skull = Image.open(BONES / "skull.png").convert("RGBA").crop((0, 0, 840, 400)).transpose(Image.FLIP_LEFT_RIGHT)
    skull = Image.merge("RGBA", [Image.fromarray(ndimage.median_filter(np.asarray(band), 7)) if i < 3 else band for i, band in enumerate(skull.split())])
    skull = turn(skull, -6)
    skull = skull.resize((92 * SCALE, int(92 * SCALE * skull.height / skull.width)), Image.LANCZOS)
    solid = piece.place(skull, 1, 20)
    wood = piece.mask.copy()
    piece.snow(solid & (piece.y < 8) & (piece.x < 24), 4.5, share=0.3)
    piece.mask = wood
    piece.snow(piece.mask, 6.5, share=-0.2)
    piece.icicles([(110, 56, 15), (117, 56, 8), (212, 56, 6), (218, 56, 11)])
    return piece


def paint_practice():
    """Used as a target."""
    piece = Piece(36)
    piece.board((12, 10), wavy=1.2, knots=3, cracks=4)
    chipped = piece.noise(5, 2) * 0.5 + piece.noise(1.6) * 0.5 > -0.25
    far = np.hypot(piece.x - 392, piece.y - 27)
    for near, wide in ((5.0, 5.0), (14.0, 1.9), (23.0, 1.9)):
        ring = np.abs(far - near) < wide if near > 5 else far < 5
        piece.put(GARNET[3], ring & chipped & piece.mask & (piece.y > 2) & (piece.y < 52))
    piece.strap(26, 12)
    piece.strap(435, 12)
    piece.snow(piece.mask, 6.5, share=-0.1)
    for x, y, long, lean in ((404, 4, 62, 33), (378, 1, 56, 14), (420, 13, 54, 52)):
        arrow = turn(draw_arrow(int(long * SCALE)), lean)
        piece.place(arrow, x, y)
    piece.icicles([(88, 55, 7), (180, 56, 17), (187, 56, 10), (193, 56, 6), (345, 56, 9)])
    return piece


def paint_creator():
    """A scrap of somebody's cloak is tied around it."""
    piece = Piece(47)
    piece.board((18, 14), wavy=2.2, knots=3, cracks=5)
    piece.strap(27, 12)
    piece.strap(432, 13)
    # The cloth: a band around the wood, a knot, and two ends that hang down.
    fold = piece.noise(3.2, 26, 8)
    x = piece.x - 394 - np.interp(piece.y, [-3, 27, 58], [5, 0, -4])
    band = (np.abs(x + piece.wander(9, 1.3, 0)[:, None]) < 15) & (piece.y > -3.5) & (piece.y < 57.5)
    height = np.sin(x * 0.75 + fold * 1.5 + piece.y * 0.05) * 1.2 + np.minimum(ndimage.distance_transform_edt(band) / SCALE, 3) * 0.6
    for part, bend, wide, long in ((None, 0, 0, 0), (-1, -12, 7.5, 42), (1, 9, 8.5, 34)):
        if part is None:
            shape, relief = band, height
        else:
            down = (piece.y - 26) / long
            middle = 394 + bend * down + np.sin(down * 4 + part) * 2.5
            tear = piece.wander(1.6, 5)[None, :]
            shape = (np.abs(piece.x - middle) < wide * (0.45 + down * 0.65)) & (down > 0) & (piece.y < 26 + long + tear)
            relief = np.sin((piece.x - middle) * 0.8 / (0.5 + down * 0.6).clip(0.4) + part + fold) * 1.3 + np.minimum(ndimage.distance_transform_edt(shape) / SCALE, 2.5) * 0.6
        fallen = np.roll(shape, (int(1.5 * SCALE), -int(2.5 * SCALE)), (0, 1)).astype(float)
        piece.put(INK, ndimage.gaussian_filter(fallen, 1.1 * SCALE) * 0.6 * piece.mask)
        tone = piece.relief(relief, GARNET, 0.48, 0.26) + piece.noise(1.0, 1.0) * 0.03
        piece.inked(shape, piece.paint(tone, GARNET), 1.4)
        piece.mask |= shape
    knot = np.hypot((piece.x - 394) / 9.5, (piece.y - 25) / 7.0) + piece.noise(7) * 0.07 < 1
    relief = np.sqrt(np.clip(1 - ((piece.x - 394) / 10) ** 2 - ((piece.y - 25) / 7.5) ** 2, 0, 1)) * 7 + np.sin((piece.y - piece.x * 0.5) * 1.1) * 0.9
    piece.inked(knot, piece.paint(piece.relief(relief, GARNET, 0.46, 0.24), GARNET), 1.4)
    piece.snow(piece.mask, 7.0, share=0.0)
    piece.icicles([(96, 56, 6), (102, 56, 12), (228, 56, 9), (290, 56, 14), (297, 56, 7)])
    return piece


def paint_small(seed, wide, ends, icicles):
    """The lesser ones are only nailed to something."""
    piece = Piece(seed, (wide, 40), (16, 14, 16, 20))
    piece.board(ends, wavy=1.4, knots=1 + wide // 200, cracks=3 + wide // 150)
    for x in (22, wide - 22):
        for y in (12, 29):
            nail = np.hypot(piece.x - x - piece.rng.uniform(-2, 2), piece.y - y)
            piece.inked(nail < 2.6, piece.paint(0.72 - (piece.y - y) * 0.12 + (piece.x - x) * 0.08, IRON), 1.1)
    piece.snow(piece.mask, 5.0, share=-0.15)
    piece.icicles(icicles)
    return piece


PLANKS = {
    "online": lambda: paint_small(58, 226, (10, 16), [(150, 41, 9), (156, 41, 5)]),
    "quit": lambda: paint_small(69, 226, (18, 8), [(64, 41, 6), (70, 41, 12)]),
    "aim": lambda: paint_small(71, 460, (12, 14), [(120, 41, 8), (300, 41, 13), (306, 41, 7)]),
    "versus": paint_versus, "endless": paint_endless, "waves": paint_waves,
    "practice": paint_practice, "creator": paint_creator,
}

if __name__ == "__main__":
    for name, paint in PLANKS.items():
        if len(sys.argv) == 1 or name in sys.argv:
            piece = paint()
            piece.save(f"menu_plank_{name}")
            piece.frost(f"menu_frost_{name}", name not in ("online", "quit", "aim"))
