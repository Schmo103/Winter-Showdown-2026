"""Paints the valley behind the main menu: mountains around a frozen lake, and in front of it the
snow where a fight was lost long ago.

    python ui/tools/paint_menu_scene.py [valley] [snow] [clean] [heaps]

`clean` is the snow again without any blood, for players who turned that off. `heaps` are the snow
around the feet of the two ribs beside the menu, which ui/planted_rib.gd draws.

The land is a real height map. Peaks are set by hand, then thousands of drops of water run down and
carve their gullies. It is looked at from the shore and lit by a low sun on the right, and the light
is cut into flat tones with brushed edges like everything else in the game. The things in the snow
stand in the same kind of land, so that it covers their feet and takes their shadows.

Needs numpy, scipy and pillow, and the weapons that bake_weapons.gd makes. Takes about a minute.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "map" / "tools"))
from paint_mountains import brushed, fbm, value_noise  # noqa: E402

PICTURES = ROOT / "ui" / "pictures"
WEAPONS = ROOT / "ui" / "tools" / "weapons"
BONES = ROOT / "map" / "wyrms_rest" / "textures"
# The screen, how strongly things shrink with distance, and how high the horizon is on it.
SCREEN = (1280, 720)
FOCUS = 900
HORIZON = 440
INK = (0.10, 0.09, 0.16)


def dice(seed):
    return np.random.default_rng(seed)


def ease(low, high, value):
    part = np.clip((value - low) / (high - low), 0, 1)
    return part * part * (3 - 2 * part)


def blend(under, color, amount):
    return under + (np.asarray(color) - under) * amount[..., None]


def ramp(value, stops, colors):
    """The color at each value, blending from one stop to the next."""
    return np.stack([np.interp(value, stops, [color[i] for color in colors]) for i in range(3)], -1)


def flat_steps(value, steps, rough, share):
    """Pulls a value toward flat steps, so that it looks brushed instead of airbrushed."""
    return np.clip(np.round(value * steps + rough) / steps * share + value * (1 - share), 0, 1)


class Land:
    """A height map on a grid, x to the right and z away from the viewer, and how it looks."""

    def __init__(self, cell, across, away):
        self.cell, self.left, self.near, self.far = cell, across[0], away[0], away[1]
        shape = (int((away[1] - away[0]) / cell), int((across[1] - across[0]) / cell))
        z, x = np.mgrid[0 : shape[0], 0 : shape[1]].astype(np.float32)
        self.x, self.z = x * cell + across[0], z * cell + away[0]
        self.height = np.zeros(shape, np.float32)

    def noise(self, size, seed, octaves=4, gain=0.5, ridged=False):
        """Noise from 0 to 1, with blobs of `size` (away, across) in the units of the land."""
        cells = (size[0] / self.cell, size[1] / self.cell)
        return fbm(self.height.shape, cells, dice(seed), octaves, gain, ridged)

    def at(self, values, x, z):
        spots = [(z - self.near) / self.cell, (x - self.left) / self.cell]
        return ndimage.map_coordinates(values, spots, order=1, mode="nearest")

    def stands_at(self, x, z):
        return float(self.at(self.height, np.array([x]), np.array([z]))[0])

    def look(self, scale, eye, steps=1700):
        """Finds what is behind every pixel: self.shown, and where it is: self.px, self.pz."""
        self.scale, self.eye, self.focus = scale, eye, FOCUS * scale
        self.middle, self.horizon = SCREEN[0] / 2 * scale, HORIZON * scale
        width, height = (int(side * scale) for side in SCREEN)
        columns = (np.arange(width) + 0.5 - self.middle) / self.focus
        depths = np.geomspace(self.near + 0.1, self.far - 0.2, steps)
        rise = np.empty((steps, width), np.float32)
        for i, depth in enumerate(depths):
            row = self.at(self.height, columns * depth, np.full(width, depth))
            rise[i] = (row - eye) / depth * self.focus
        skyline = np.maximum.accumulate(rise, axis=0)
        rows = self.horizon - np.arange(height)
        seen = np.stack([np.searchsorted(skyline[:, i], rows) for i in range(width)], 1)
        self.shown = seen < steps
        seen = np.clip(seen, 1, steps - 1)
        low, high = (np.take_along_axis(skyline, i, 0) for i in (seen - 1, seen))
        part = np.clip((rows[:, None] - low) / np.maximum(high - low, 1e-4), 0, 1)
        self.pz = depths[seen - 1] * (1 - part) + depths[seen] * part
        self.px = columns * self.pz
        self.ph = self.at(self.height, self.px, self.pz)

    def on_screen(self, x, height, z):
        return (self.middle + x / z * self.focus, self.horizon - (height - self.eye) / z * self.focus)

    def facing(self, direction, blur):
        """How much each pixel's ground faces a direction (right, up, away), and how level it is."""
        direction = np.array(direction) / np.linalg.norm(direction)
        away, across = np.gradient(ndimage.gaussian_filter(self.height, blur), self.cell)
        long = np.sqrt(across**2 + away**2 + 1)
        facing = (-across * direction[0] + direction[1] - away * direction[2]) / long
        return self.at(facing, self.px, self.pz), self.at(1 / long, self.px, self.pz)

    def shadow(self, slope, soft):
        """Where something to the right stands in the light, which rises by `slope`."""
        level = self.height - np.arange(self.height.shape[1]) * self.cell * slope
        above = np.maximum.accumulate((level)[:, ::-1], axis=1)[:, ::-1] - level
        return self.at(np.clip(ndimage.gaussian_filter(above, 1.5) / soft, 0, 1), self.px, self.pz)


# ---- The valley

# x, z, height and radius. The first is the great mountain on the right, the last ones are hills.
PEAKS = [
    (2.75, 10.2, 3.75, 3.1), (4.6, 10.8, 2.5, 2.4), (6.6, 10.4, 2.95, 2.8), (1.0, 10.9, 2.25, 2.0),
    (-1.0, 11.6, 2.1, 2.3), (-3.4, 11.2, 2.7, 2.8), (-6.2, 11.0, 2.9, 3.0), (8.8, 10.5, 2.6, 2.6),
    (-4.6, 6.6, 1.15, 2.5), (-6.4, 5.6, 1.7, 2.8), (5.2, 6.4, 0.95, 2.0), (6.6, 5.4, 1.55, 2.5),
    (-2.9, 8.2, 0.55, 1.5), (3.4, 7.9, 0.5, 1.4),
]
VALLEY_SCALE = 1.5
SUN = (0.80, 0.42, -0.42)
SHADED_SNOW = [(.30, .35, .52), (.38, .43, .60), (.50, .53, .68), (.72, .66, .75), (.93, .80, .82), (1, .92, .90)]
ROCK = [(.13, .14, .23), (.18, .19, .29), (.26, .26, .36), (.40, .35, .43), (.60, .48, .52), (.78, .64, .65)]
# The air in front of what is far away, high up and near the ground, and the mist between the pines.
AIR = [(.56, .56, .70), (.80, .70, .78)]
MIST = (150, 146, 182)


def raise_mountains():
    rng = dice(7)
    land = Land(0.0125, (-10, 10), (1.0, 14.5))
    shape = land.height.shape
    x = land.x + (fbm(shape, (144, 144), rng, 4) - 0.5) * 1.3
    z = land.z + (fbm(shape, (144, 144), rng, 4) - 0.5) * 1.3
    height = np.full(shape, -0.5, np.float32)
    for at_x, at_z, top, radius in PEAKS:
        dx, dz = (x - at_x) / radius, (z - at_z) / radius
        far, angle, phase = np.hypot(dx, dz), np.arctan2(dz, dx), rng.random(3) * 6.28
        spurs = 0
        for count, share, i in ((3, 0.5, 0), (5, 0.3, 1), (11, 0.2, 2)):
            turn = count * angle + phase[i] + 1.8 * np.sin(far * 3 + phase[i])
            spurs = spurs + share * (1 - np.abs(np.sin(turn / 2)))
        fall = (far * 0.9 + 0.1 * far**0.7) * (1.25 - 0.62 * spurs * np.minimum(far * 3, 1))
        if top < 1.9:
            fall = far**1.3
        height = np.maximum(height, (top + 0.35) * (1 - fall) - 0.35)
    high = np.clip((height - 0.2) / 1.5, 0, 1)
    height += (fbm(shape, (100, 100), rng, 7, 0.5, True) - 0.42) * (0.10 + 0.95 * high)
    height = height.astype(np.float64)
    for _ in range(34):
        carve(height, rng, 22000, 100)
    height += (fbm(shape, (16, 16), rng, 4, 0.6, True) - 0.45) * 0.075 * np.clip((height - 0.1) / 0.8, 0, 1)
    # Whatever lies below zero is under the ice.
    land.height = np.maximum(height, 0).astype(np.float32)
    return land


def carve(height, rng, drops, steps):
    """Lets drops of water run down, which take rock along where they are fast and drop it later."""
    rows, columns = height.shape
    z, x = rng.random(drops) * (rows - 3) + 1, rng.random(drops) * (columns - 3) + 1
    move_z, move_x, load = np.zeros(drops), np.zeros(drops), np.zeros(drops)
    water, speed = np.ones(drops), np.ones(drops)

    def corners(z, x):
        i, j = z.astype(int), x.astype(int)
        down, right = z - i, x - j
        shares = ((1 - down) * (1 - right), (1 - down) * right, down * (1 - right), down * right)
        return ((i, j), (i, j + 1), (i + 1, j), (i + 1, j + 1)), shares, down, right

    for _ in range(steps):
        spots, shares, down, right = corners(z, x)
        a, b, c, d = (height[spot] for spot in spots)
        old = sum(height[spot] * share for spot, share in zip(spots, shares))
        move_x = move_x * 0.25 - ((b - a) * (1 - down) + (d - c) * down) * 0.75
        move_z = move_z * 0.25 - ((c - a) * (1 - right) + (d - b) * right) * 0.75
        long = np.hypot(move_x, move_z) + 1e-9
        move_x, move_z = move_x / long, move_z / long
        z = np.clip(z + move_z, 1, rows - 2.01)
        x = np.clip(x + move_x, 1, columns - 2.01)
        next_spots, next_shares, _, _ = corners(z, x)
        rise = sum(height[spot] * share for spot, share in zip(next_spots, next_shares)) - old
        most = np.maximum(-rise, 0.0004) * speed * water * 5
        taken = -np.minimum((most - load) * 0.25, np.maximum(-rise, 0))
        left = np.where(rise > 0, np.minimum(rise, load), np.where(load > most, (load - most) * 0.3, taken))
        load -= left
        for spot, share in zip(spots, shares):
            np.add.at(height, spot, left * share)
        speed = np.sqrt(np.clip(speed * speed - rise * 8, 0.01, 9))
        water *= 0.975


def paint_mountains(land):
    rng = dice(3)
    shape = land.shown.shape
    fine, fine_level = land.facing(SUN, 0.9)
    broad, broad_level = land.facing(SUN, 6)
    sky_fine, _ = land.facing((-0.75, 0.60, -0.30), 0.9)
    sky_broad, _ = land.facing((-0.75, 0.60, -0.30), 6)
    streaks = brushed(shape, rng)
    level = fine_level * 0.6 + broad_level * 0.4 + (fbm(shape, (40, 30), rng, 4) - 0.5) * 0.30
    snow = level + streaks * 0.10 + np.clip(land.ph - 1, 0, 2) * 0.03 > 0.60
    snow = ndimage.median_filter(snow.astype(np.uint8), 5) > 0
    # What the sun misses still gets some light from the sky on the left.
    direct = np.clip(fine * 0.65 + broad * 0.35, 0, 1) * (1 - land.shadow(0.42, 0.10))
    sky = np.clip(sky_fine * 0.75 + sky_broad * 0.25, 0, 1) ** 1.3 * 0.34
    light = np.where(direct > 0.10, 0.36 + direct * 0.62, sky)
    light += streaks * 0.09 + (fbm(shape, (22, 9), rng, 4, 0.6, True) - 0.5) * 0.10
    light = np.clip(ndimage.median_filter(light, 5), 0, 1)
    on_snow = np.array(SHADED_SNOW)[np.digitize(light, [0.10, 0.22, 0.40, 0.58, 0.80])]
    on_rock = np.array(ROCK)[np.digitize(light, [0.08, 0.20, 0.36, 0.52, 0.72])]
    color = np.where(snow[..., None], on_snow, on_rock) * (1 + streaks * 0.10)[..., None]
    # Ink where one slope ends in front of another.
    near, ink = np.where(land.shown, land.pz, 40), np.zeros(shape)
    for down, right, weight in ((-1, 0, 1), (-1, -1, 1), (0, -1, 0.8), (-1, 1, 0.7)):
        beyond = np.roll(near, (-down, -right), (0, 1)) / near
        ink = np.maximum(ink, np.clip((beyond - 1.03) / 0.10, 0, 1) * weight)
    color = blend(color, INK, ink * 0.55)
    far, low = np.clip((land.pz - 3) / 9, 0, 1), np.exp(-np.maximum(land.ph, 0) / 0.55)
    wisps = fbm(shape, (26, 150), rng, 4) - 0.5
    air = np.clip(0.50 * far**1.2 + low * far * 0.75 + wisps * 0.70 * far * low, 0, 0.96)
    return color + (ramp(low, [0, 1], AIR) - color) * air[..., None]


def paint_sky(rng):
    """Returns the bare sky, and the clouds with how thick they are, which repeat sideways."""
    scale = VALLEY_SCALE
    width, height = int(SCREEN[0] * scale), int(SCREEN[1] * scale)
    y, x = np.mgrid[0:height, 0:width].astype(np.float32)
    streaks = brushed((height, width), rng)
    down = np.clip(y / (HORIZON * scale), 0, 1) + (fbm(y.shape, (200, 500), rng, 4) - 0.5) * 0.22
    down = flat_steps(np.clip(down, 0, 1), 16, streaks * 0.7, 0.65)
    colors = [(.25, .29, .47), (.38, .40, .60), (.60, .53, .70), (.84, .68, .76), (.97, .86, .84)]
    sky = ramp(down, [0, 0.3, 0.55, 0.78, 1], colors)
    glow = np.exp(-(((x / scale - 1010) / 520) ** 2 + ((y / scale - 330) / 190) ** 2) * 1.6)
    sky = blend(sky, (1, 0.90, 0.86), flat_steps(glow, 9, streaks * 0.8, 0.6) * 0.62)

    # The clouds are painted wider, and the extra part is laid over the start.
    extra = 420
    full = (height, width + extra)
    y, x = np.mgrid[0 : full[0], 0 : full[1]].astype(np.float32)
    bend_y, bend_x = ((fbm(full, (70, 160), rng, 4) - 0.5) * most for most in (70, 140))
    cloud = fbm(full, (75, 330), rng, 7, 0.52)
    cloud = ndimage.map_coordinates(cloud, [y + bend_y, x + bend_x], order=1, mode="reflect")
    part = ease(0, 1, x[:, :extra] / extra)
    cloud[:, :extra] = cloud[:, :extra] * part + cloud[:, width:] * (1 - part)
    cloud = cloud[:, :width]
    inside = np.clip((y - 10) / 60, 0, 1) * np.clip((640 - y) / 160, 0, 1)
    thick = cloud - 0.50 - (1 - inside[:, :width]) * 0.35
    slope_y, slope_x = np.gradient(ndimage.gaussian_filter(thick, 3, mode=("nearest", "wrap")))
    # The sun stands low, so it lights the clouds from below.
    light = np.clip(0.5 + (slope_x * 0.55 - slope_y) * 70 + (0.10 - thick) * 1.6 + streaks * 0.18 + glow * 0.35, 0, 1)
    colors = [(.33, .33, .50), (.50, .45, .62), (.82, .64, .74), (1, .86, .85)]
    clouds = ramp(np.round(light * 5) / 5, [0, 0.35, 0.7, 1], colors)
    cover = flat_steps(np.clip(thick / 0.05, 0, 1), 4, streaks * 0.6, 0.6)
    cover *= np.clip(1.1 - y[:, :width] / (HORIZON * scale) * 0.55, 0, 1) * 0.92
    return sky, clouds, cover


def paint_mist(rng):
    """Wisps that repeat sideways."""
    width, extra, height = 1024, 256, 160
    wisps = fbm((height, width + extra), (20, 150), rng, 5)
    part = ease(0, 1, np.arange(extra) / extra)
    wisps[:, :extra] = wisps[:, :extra] * part + wisps[:, width:] * (1 - part)
    middle = np.sin(np.linspace(0, np.pi, height))[:, None]
    cover = np.clip((wisps[:, :width] - 0.40) * 3.2, 0, 1) * middle**1.5
    return np.full((height, width, 3), (0.93, 0.87, 0.93)), flat_steps(cover, 7, 0, 0.35)


def draw_pine(rng, height):
    """A spruce, branch by branch, with snow on the branches."""
    finer = 3
    tall = height * finer
    wide = int(tall * 0.62)
    picture = Image.new("RGBA", (wide, tall))
    pen = ImageDraw.Draw(picture)
    lean, fullness = rng.uniform(-0.03, 0.03), rng.uniform(0.17, 0.25)

    def trunk(part):
        return wide / 2 + lean * tall * (1 - part) + np.sin(part * 3) * tall * 0.004

    thick = tall * 0.012
    foot = trunk(1)
    pen.polygon([(trunk(0) - 1, 0), (trunk(0) + 1, 0), (foot + thick, tall), (foot - thick, tall)], fill=(36, 30, 42))
    count = int(rng.integers(34, 44))
    branches = []
    for i in range(count):
        part = 0.03 + 0.90 * (i / count) ** 0.92
        for side in (-1, 1):
            if rng.random() > 0.07 or i < 5:
                long = (fullness * part**0.86 * rng.uniform(0.62, 1.18) + 0.012) * tall
                branches.append((part + rng.uniform(-0.01, 0.01), side, long))
        toward_viewer = rng.choice([-1, 1]) * rng.uniform(0.1, 0.45)
        branches.append((part + 0.006, toward_viewer, fullness * part**0.86 * tall * 0.9))
    for part, side, long in sorted(branches, key=lambda branch: branch[0]):
        drop = rng.uniform(0.30, 0.55) * long * (0.55 + part * 0.5)
        thick = max(2, tall * 0.011 * (0.5 + part))
        out = np.linspace(0, 1, 9)
        xs = trunk(part) + side * long * out
        ys = part * tall + drop * out**1.25 - 0.05 * long * np.sin(out * 3.1) - 0.12 * long * out**4

        def along(at):
            return np.interp(at, out, xs), np.interp(at, out, ys)

        for _ in range(int(long / (tall * 0.0042)) + 2):
            at = rng.uniform(0.05, 1)
            x, y = along(at)
            hang = rng.uniform(0.5, 1.25) * tall * 0.026 * (1.15 - at * 0.75) * (0.5 + 0.7 * part)
            swing = np.sign(side) * hang * 0.55 * at + rng.uniform(-0.2, 0.2) * hang
            needles = (24, 33, 46) if rng.random() < 0.6 else (36, 48, 62)
            if side > 0 and rng.random() < 0.3:
                needles = (58, 64, 80)
            half = thick * 0.55
            pen.polygon([(x - half, y - 1), (x + half, y - 1), (x + swing, y + hang)], fill=needles)
        pen.line(list(zip(xs, ys)), fill=(26, 33, 46), width=int(thick))
        if rng.random() < 0.72:
            start, end = rng.uniform(0, 0.35), rng.uniform(0.65, 1.0)
            above, below = [], []
            for at in np.linspace(start, end, 8):
                x, y = along(at)
                bulge = max(np.sin((at - start) / (end - start) * np.pi), 0) ** 0.6
                above.append((x, y - thick * rng.uniform(0.7, 1.35) * bulge - thick * 0.2))
                below.append((x, y + thick * rng.uniform(0.2, 0.9) * bulge))
            snow = (222, 196, 212) if side > 0 else (132, 142, 180)
            pen.polygon(above + below[::-1], fill=(176, 170, 200) if abs(side) < 0.5 else snow)
    return picture.resize((wide // finer, height), Image.LANCZOS)


def plant_forest(picture, land, rng):
    """Stands thousands of pines on the lower slopes, the farthest first."""
    kinds = [draw_pine(rng, 170) for _ in range(14)]
    away, across = np.gradient(ndimage.gaussian_filter(land.height, 3), land.cell)
    steep, clumps = np.hypot(across, away), fbm(land.height.shape, (60, 90), rng, 3)
    count = 60000
    x, z = rng.uniform(-8, 8, count), rng.uniform(2.2, 10.5, count)
    spots = ((z - land.near) / land.cell).astype(int), ((x - land.left) / land.cell).astype(int)
    height = land.height[spots]
    dense = np.clip((clumps[spots] - 0.36) * 5, 0, 1) * np.clip(1.6 - height * 1.05, 0, 1)
    grows = (rng.random(count) < dense * 0.42) & (steep[spots] < 1.1) & (height > 0.006)
    canvas = Image.fromarray((np.clip(picture, 0, 1) * 255).astype(np.uint8))
    rows, columns = land.shown.shape
    for i in np.nonzero(grows)[0][np.argsort(-z[grows])]:
        across, down = land.on_screen(x[i], height[i], z[i])
        size = rng.uniform(0.10, 0.20) / z[i] * land.focus
        if size < 5 or not -40 < across < columns + 40:
            continue
        spot = int(np.clip(down - 2, 0, rows - 1)), int(np.clip(across, 0, columns - 1))
        if land.shown[spot] and land.pz[spot] < z[i] - 0.12:
            continue  # behind a nearer hill
        tree = kinds[rng.integers(len(kinds))]
        small = size / tree.height
        tree = tree.resize((max(3, int(tree.width * small)), int(size)), Image.LANCZOS)
        far = np.clip((z[i] - 2.2) / 9, 0, 1)
        # The mist around their feet, and the air in front of all of them.
        feet = np.linspace(0, 0.35, tree.height)[:, None, None] * np.clip(far * 2, 0.15, 1)
        data = np.asarray(tree).astype(np.float32)
        data[..., :3] += (np.array(MIST) - data[..., :3]) * np.clip(far * 0.85 + feet * 0.5, 0, 0.9)
        tree = Image.fromarray(data.astype(np.uint8), "RGBA")
        canvas.paste(tree, (int(across - tree.width / 2), int(down - tree.height + 2)), tree)
    return np.asarray(canvas).astype(np.float32) / 255


def freeze_lake(picture, land, rng):
    rows, columns = land.shown.shape
    y, x = np.mgrid[0:rows, 0:columns].astype(np.float32)
    ice = land.shown & (land.ph < 0.004)
    shore = np.where(ice.any(0), np.argmax(ice, 0), rows).astype(float)
    shore = ndimage.gaussian_filter1d(ndimage.median_filter(shore, 9), 2)
    below = y - shore
    wobble = (fbm(y.shape, (5, 60), rng, 3) - 0.5) * np.clip(below / 60, 0, 1) * 26
    source = [np.clip(shore - below * 1.35 - 1 + wobble, 0, rows - 1), x + wobble * 0.25]
    mirrored = np.stack([ndimage.map_coordinates(picture[..., i], source, order=1, mode="nearest") for i in range(3)], -1)
    mirrored = ndimage.gaussian_filter(mirrored, (3.0, 1.2, 0))
    z = land.eye * land.focus / np.maximum(y - land.horizon, 1)
    across = (x - land.middle) / land.focus * z

    def on_ice(size, seed, octaves=5):
        noise = fbm((900, 900), (size, size), dice(seed), octaves, 0.55)
        return ndimage.map_coordinates(noise, [(z * 110) % 899, (across * 110 + 4000) % 899], order=1, mode="wrap")

    def crack(count, wide, seed, share):
        """The borders between the regions around random points, bent and of uneven width."""
        rng = dice(seed)
        points = np.c_[rng.uniform(-9, 9, count), rng.uniform(0, 15, count)]
        spots = [np.clip(across, -9, 9) + (on_ice(40, seed) - 0.5) * 0.5, np.clip(z, 0, 15) + (on_ice(40, seed + 1) - 0.5) * 0.5]
        near, _ = cKDTree(points).query(np.c_[spots[0].ravel(), spots[1].ravel()], k=2, workers=-1)
        gap = (near[:, 1] - near[:, 0]).reshape(y.shape)
        wide = wide * (0.4 + on_ice(12, seed + 2) * 1.6) * (z * 0.35 + 0.4)
        return np.clip(1.4 - gap / wide, 0, 1) * (on_ice(150, seed + 3) > share)

    glare = 0.50 + 0.30 * np.clip(1 - below / 330, 0.25, 1)
    deep = ramp(np.clip(below / 330, 0, 1), [0, 0.4, 1], [(.62, .62, .78), (.40, .50, .68), (.24, .34, .52)])
    lake = mirrored * glare[..., None] + deep * (1 - glare)[..., None]
    cracks = np.clip(crack(170, 0.018, 40, 0.44) + crack(700, 0.007, 50, 0.52) * 0.5, 0, 1)
    lake = blend(lake, (0.86, 0.92, 1.0), cracks * np.clip(below / 25, 0, 1) * 0.62)
    # Snow that the wind left on the ice.
    blown = on_ice(90, 9, 6) + (on_ice(30, 10) - 0.5) * 0.25 + np.clip(1 - below / 14, 0, 1) * 0.4
    blown += (value_noise(y.shape, (2.2, 16), rng) - 0.5) * 0.05
    lake = blend(lake, (0.62, 0.62, 0.80), np.clip((blown - 0.56) / 0.03, 0, 1) * 0.85)
    lake = blend(lake, (0.88, 0.78, 0.85), np.clip((blown - 0.63) / 0.02, 0, 1) * 0.9)
    picture = np.where((below >= 0)[..., None], lake, picture)
    wisps = np.clip((fbm(y.shape, (16, 210), rng, 5) - 0.33) * 3, 0, 1)
    mist = np.exp(-(((y - land.horizon - 34) / 30) ** 2)) * wisps
    return blend(picture, (0.88, 0.80, 0.88), flat_steps(mist, 6, brushed(y.shape, rng) * 0.6, 0.5) * 0.72)


def paint_valley():
    rng = dice(11)
    land = raise_mountains()
    land.look(VALLEY_SCALE, 0.42)
    sky, clouds, cover = paint_sky(rng)
    picture = np.where(land.shown[..., None], paint_mountains(land), blend(sky, clouds, cover))
    picture = plant_forest(picture, land, rng)
    trees = np.abs(picture - np.where(land.shown[..., None], picture, blend(sky, clouds, cover))).sum(-1) > 0.02
    # Evening on the left, behind the buttons.
    y, x = np.mgrid[0 : picture.shape[0], 0 : picture.shape[1]] / VALLEY_SCALE
    solid = land.shown | trees
    dusk = ease(0, 1, np.clip((620 - x) / 420, 0, 1) * np.clip((y - 300) / 60, 0, 1)) * (land.pz < 9.5) * land.shown
    picture = picture * (1 - dusk[..., None] * np.array((0.50, 0.44, 0.27)))
    picture = freeze_lake(picture, land, rng)
    save_picture("menu_mist", *paint_mist(rng))
    save_picture("menu_sky", sky[: int(500 * VALLEY_SCALE)], half=True)
    save_picture("menu_clouds", clouds[: int(440 * VALLEY_SCALE)], cover[: int(440 * VALLEY_SCALE)])
    save_picture("menu_valley", picture, ndimage.gaussian_filter(solid.astype(np.float32), 0.5))


def save_picture(name, color, alpha=None, half=False):
    color = (np.clip(color, 0, 1) * 255 + 0.5).astype(np.uint8)
    if alpha is None:
        picture = Image.fromarray(color)
        if half:
            picture = picture.resize((picture.width // 2, picture.height // 2), Image.LANCZOS)
        picture.save(PICTURES / f"{name}.jpg", quality=95)
    else:
        solid = (np.clip(alpha, 0, 1) * 255 + 0.5).astype(np.uint8)
        picture = Image.fromarray(np.dstack([color, solid]), "RGBA")
        top = picture.getbbox()[1] if name != "menu_mist" else 0
        picture = picture.crop((0, top, picture.width, picture.height))
        picture.save(PICTURES / f"{name}.png")
        print("  its top is at", top)
    print(name, picture.size)


# ---- The snow in front

SNOW_SCALE = 2.0
LOW_SUN = (0.80, 0.40, -0.30)
# Where the light of the shadows on the snow comes from. More from behind, so that they are seen.
BACK_SUN = (0.80, 0.46, 0.34)
SNOW = [(.22, .26, .44), (.31, .36, .55), (.42, .46, .65), (.58, .57, .73), (.80, .70, .79), (.95, .85, .87), (1, .95, .93)]
BLOOD, OLD_BLOOD = (0.60, 0.09, 0.16), (0.34, 0.035, 0.085)
# Each weapon: x, z, length, lean to the right in degrees, which end is up, how much is in the snow.
STUCK = {
    "greatsword": (1.66, 5.0, 2.10, -8, "handle", 0.36),
    "spear": (3.30, 5.9, 2.75, 11, "head", 0.10),
    "bearded_axe": (0.66, 5.5, 1.35, -24, "handle", 0.20),
    "round_shield": (2.42, 5.0, 0.86, -16, "", 0.26),
    "sword": (2.72, 6.5, 1.35, 14, "handle", 0.30),
}
SKULL = (2.36, 4.25, 1.55)
# Which rib of the picture, then x, z, length and lean.
RIBS = [(1, 3.62, 5.15, 1.75, -4), (2, 3.98, 5.6, 1.7, -2), (3, 3.02, 5.45, 1.25, 8)]
ARROWS = [(1.12, 5.75, 0.72, -28), (1.26, 5.35, 0.66, -17), (0.10, 4.65, 0.60, 21)]
# x, z, height and number of stalks.
GRASS = [
    (0.30, 5.9, 0.42, 14), (0.42, 5.7, 0.30, 9), (2.02, 5.75, 0.42, 13), (2.15, 5.6, 0.28, 8), (3.3, 4.75, 0.45, 16),
    (-0.4, 4.9, 0.34, 10), (0.55, 4.1, 0.26, 9), (1.35, 3.85, 0.22, 8), (3.05, 3.85, 0.30, 11), (1.0, 6.3, 0.35, 9),
    (-1.2, 5.6, 0.35, 10), (-2.0, 4.8, 0.40, 12), (2.9, 6.4, 0.40, 10),
]
# Pools of blood: x, z, radius, and how much wider than deep.
POOLS = [(1.58, 4.80, 0.30, 1.5), (1.10, 5.02, 0.13, 1.8)]


class Thing:
    """Something that stands in the snow: its picture, and where that is on the screen."""

    def __init__(self, kind, picture, land, x, z, sunk, foot=None):
        self.kind, self.z = kind, z
        self.colors = np.asarray(picture).astype(np.float32) / 255
        rows, columns = self.colors.shape[:2]
        across, down = land.on_screen(x, land.stands_at(x, z), z)
        cut = min(int(rows * (1 - sunk)), rows - 1)
        solid = np.nonzero(self.colors[cut, :, 3] > 0.5)[0]
        if foot is None:
            foot = solid.mean() / columns if len(solid) else 0.5
        self.left, self.top, self.ground = int(across - foot * columns), int(down - cut), down


def turn(picture, degrees):
    """Turns a picture clockwise and cuts off what is empty."""
    picture = picture.rotate(-degrees, Image.BICUBIC, expand=True)
    return picture.crop(picture.getbbox())


def fit(picture, height):
    return picture.resize((max(1, int(picture.width * height / picture.height)), int(height)), Image.LANCZOS)


def lay_ground():
    land = Land(0.01, (-6, 6), (1.6, 9.5))
    height = (land.noise((2.3, 4.2), 1, 3, 0.35) - 0.5) + (land.noise((0.9, 1.7), 2, 3, 0.35) - 0.5) * 0.24
    height += np.exp(-(((land.x - 2.0) / 2.3) ** 2 + ((land.z - 5.6) / 1.6) ** 2)) * 0.42
    # Ripples that the wind cut.
    height += (1 - np.abs(2 * land.noise((0.2, 0.7), 3, 3) - 1)) ** 2 * 0.030
    height += (land.noise((0.12, 0.16), 4, 3) - 0.5) * 0.02
    edge = 6.9 + (land.noise((3.0, 1.5), 5) - 0.5) * 1.4 + 0.25 * np.sin(land.x * 0.9)
    height -= ease(0, 1.7, land.z - edge) * 2.2
    lumps = 1 + (land.noise((0.09, 0.09), 6, 3) - 0.5) * 1.2
    for x, z, long, *_ in STUCK.values():
        wide = 0.10 + 0.10 * long
        height += np.exp(-(((land.x - x - 0.05) / wide) ** 2 + ((land.z - z + 0.05) / 0.17) ** 2)) * 0.085 * lumps
    x, z, _ = SKULL
    height += np.exp(-(((land.x - x - 0.35) / 0.75) ** 2 + ((land.z - z + 0.16) / 0.16) ** 2)) * 0.16 * lumps
    land.height = height.astype(np.float32)
    return land


def gather_things(land):
    things = []
    for name, (x, z, long, lean, up, sunk) in STUCK.items():
        picture = Image.open(WEAPONS / f"{name}.png").convert("RGBA")
        picture = picture.crop(picture.getbbox())
        if up:
            # All of them are drawn with the handle at the upper left.
            down, across = np.nonzero(np.asarray(picture)[..., 3] > 128)
            axis = np.linalg.eigh(np.cov(across, down))[1][:, 1]
            slant = 40.6 if name == "bearded_axe" else np.degrees(np.arctan2(*(axis * np.sign(axis[0]))[::-1]))
            picture = turn(picture, 90 - slant + lean if up == "handle" else -90 - slant + lean)
        else:
            picture = turn(picture, lean)
        things.append(Thing(name, fit(picture, long * land.focus / z), land, x, z, sunk))
    x, z, long = SKULL
    skull = Image.open(BONES / "skull.png").convert("RGBA").crop((0, 0, 840, 400)).transpose(Image.FLIP_LEFT_RIGHT)
    # Fewer scratches: it is seen from closer than on the map.
    skull = Image.merge("RGBA", [Image.fromarray(ndimage.median_filter(np.asarray(band), (7, 5))) if i < 3 else band
                                 for i, band in enumerate(skull.split())])
    skull = turn(skull, -8)
    skull = fit(skull, long * land.focus / z * skull.height / skull.width)
    things.append(Thing("bone", skull, land, x, z, 0.24, 0.40))
    ribs = Image.open(BONES / "ribs.png").convert("RGBA")
    found = [part for part in ndimage.find_objects(ndimage.label(np.asarray(ribs)[..., 3] > 40)[0]) if part[0].stop - part[0].start > 300]
    for which, x, z, long, lean in RIBS:
        rows, columns = found[which]
        rib = ribs.crop((columns.start, rows.start, columns.stop, rows.stop)).transpose(Image.FLIP_LEFT_RIGHT)
        things.append(Thing("rib", fit(turn(rib, lean), long * land.focus / z), land, x, z, 0.14))
    rng = dice(12)
    for x, z, high, stalks in GRASS:
        things.append(Thing("grass", draw_grass(rng, int(high * land.focus / z), stalks), land, x, z, 0.07, 0.5))
    for x, z, long, lean in ARROWS:
        things.append(Thing("arrow", turn(draw_arrow(int(long * land.focus / z)), lean), land, x, z, 0.15))
    return sorted(things, key=lambda thing: -thing.z)


def draw_grass(rng, height, stalks):
    finer = 2
    wide, tall = int(height * 1.5), int(height * 1.15)
    picture = Image.new("RGBA", (wide * finer, tall * finer))
    pen = ImageDraw.Draw(picture)
    part = np.linspace(0, 1, 12)
    for _ in range(stalks):
        foot = wide * finer * (0.5 + rng.normal(0, 0.07))
        long, bend = height * finer * rng.uniform(0.45, 1.05), rng.normal(0.12, 0.32)
        xs = foot + bend * long * part**2.1
        ys = height * 1.12 * finer - long * (part - 0.16 * abs(bend) * part**3)
        color = [(66, 54, 72), (98, 80, 92), (150, 122, 126), (44, 38, 56)][rng.integers(4)]
        for i in range(11):
            pen.line([xs[i], ys[i], xs[i + 1], ys[i + 1]], fill=color, width=max(1, int(finer * 2.1 * (1 - i / 13))))
        if rng.random() < 0.45:  # seeds
            for i in range(6, 12):
                for side in (-1, 1):
                    seed = (xs[i] + side * height * 0.02 * finer + bend * 4, ys[i] - height * 0.05 * finer)
                    pen.line([(xs[i], ys[i]), seed], fill=(168, 140, 142), width=finer + 1)
    return picture.resize((wide, tall), Image.LANCZOS)


def draw_arrow(long):
    finer, ink = 3, (16, 13, 20)
    wide = int(long * 0.12)
    tall, middle, half = long * finer, wide * finer / 2, long * 0.018 * finer
    picture = Image.new("RGBA", (wide * finer, tall))
    pen = ImageDraw.Draw(picture)
    pen.rectangle([middle - half - 3, 0, middle + half + 3, tall], fill=ink)
    pen.rectangle([middle - half, 4, middle + half, tall], fill=(112, 80, 66))
    pen.rectangle([middle + half * 0.2, 4, middle + half, tall], fill=(168, 128, 104))
    for side, color in ((-1, (74, 70, 92)), (1, (196, 188, 204))):
        inner, outer = middle + side * half, middle + side * wide * finer * 0.45
        feather = [(inner, tall * 0.03), (outer, 6), (outer, tall * 0.17), (middle + side * wide * finer * 0.30, tall * 0.20), (inner, tall * 0.25)]
        pen.polygon(feather, fill=color)
        pen.line(feather, fill=ink, width=5)
        for down in (0.06, 0.11, 0.15):
            pen.line([(inner, tall * (down + 0.05)), (outer, tall * down)], fill=ink, width=2)
    return picture.resize((wide, long), Image.LANCZOS)


def spill_blood(land, color, light):
    """Old blood: pools that soaked into the snow, drops around them, and a trail that leads away."""
    def on_snow(size, seed):
        noise = fbm((1000, 1400), (size, size), dice(seed), 5, 0.6)
        return ndimage.map_coordinates(noise, [(land.pz * 170) % 999, (land.px * 170 + 3000) % 1399], order=1, mode="wrap") - 0.5

    rough, grain = on_snow(26, 31), on_snow(9, 32)
    blood = np.full(land.shown.shape, -9.0)
    for x, z, radius, wide in POOLS:
        far = np.hypot((land.px - x) / wide, land.pz - z) / radius
        blood = np.maximum(blood, 1 - far + rough * 1.9 + grain * 0.8)
    rng = dice(8)
    drops = []
    for _ in range(95):
        angle, far = rng.normal(3.3, 0.5), abs(rng.normal(0, 0.62)) + 0.2
        drops.append((1.6 + np.cos(angle) * far * 1.2, 4.8 + np.sin(angle) * far * 0.7, 0.007 + 0.026 * rng.random() ** 4))
    for part in np.linspace(0, 1, 24):
        spot = 0.95 - 1.9 * part + rng.normal(0, 0.07), 5.05 + 1.3 * part**1.2 + rng.normal(0, 0.05)
        drops.append((*spot, 0.018 + 0.035 * rng.random()))
    for x, z, radius in drops:
        far = np.hypot((land.px - x) / 1.8, land.pz - z - (land.px - x) * 0.2) / radius
        blood = np.where(far < 2, np.maximum(blood, 1.1 - far + grain * 1.6), blood)
    light = np.clip(light * 1.3, 0.25, 1)[..., None]
    soaked, wet = np.clip((blood + 0.2) / 0.25, 0, 1), np.clip(blood / 0.05, 0, 1)
    deep = np.clip((blood - 0.40 - rough * 0.5) / 0.10, 0, 1)
    color = color * (1 - soaked[..., None] * np.array((0.08, 0.36, 0.30)))
    color = color + (np.array(BLOOD) * light - color) * (wet * 0.92)[..., None]
    return color + (np.array(OLD_BLOOD) * light - color) * (deep * 0.8)[..., None]


def weather(thing, seed, has_blood):
    """Cools a thing's colors, puts blood on the weapons, and lays snow on whatever faces up."""
    color, solid = thing.colors[..., :3].copy(), thing.colors[..., 3]
    rows = np.arange(color.shape[0])[:, None] + thing.top
    gray = color.mean(-1, keepdims=True)
    if thing.kind == "spear":  # its green stone would be the only green in the picture
        color = np.where(color[..., 1:2] > color[..., :1] * 1.08, gray, color)
    color = gray + (color - gray) * 0.80
    color = color * np.array((1.04, 0.96, 0.94) if thing.kind in ("bone", "rib") else (0.96, 0.95, 1.07))
    if has_blood and thing.kind in ("greatsword", "bearded_axe", "sword", "spear"):
        near = (rows - thing.top if thing.kind == "spear" else thing.ground - rows) / SNOW_SCALE
        stains = fbm(solid.shape, (60, 26), dice(len(thing.kind)), 4) - 0.5
        bloody = np.clip(((40 - near) / 70 + stains * 3.0) * 3, 0, 1) * (near < 130)
        color = blend(color, 0, bloody * 0.88) + np.array((0.60, 0.07, 0.13)) * (0.35 + gray) * (bloody * 0.88)[..., None]
    if thing.kind in ("grass", "arrow", "rib"):
        return np.dstack([color, solid])
    # Where the top of its outline is level, snow stays: as thick as the place is wide.
    pad = 24
    body = np.pad(solid > 0.5, pad)
    away = ndimage.gaussian_filter(body.astype(np.float32), 4)
    down, across = np.gradient(away)
    level = down / (np.hypot(down, across) + 1e-6)
    top = body & ~np.roll(body, 1, 0) & (level > 0.78)
    top = ndimage.binary_closing(top, np.ones((5, 9)))
    broad = ndimage.uniform_filter(top.astype(np.float32), (15, 41)) * 15
    thick = np.clip(broad, 0, 1) * (5 + 9 * value_noise(body.shape, (400, 22), dice(seed)))
    reach = ndimage.distance_transform_edt(~top, return_indices=True)
    snow = reach[0] < thick[reach[1][0], reach[1][1]] * np.where(level > 0, 0.8, 1.0)
    snow = ndimage.gaussian_filter(snow.astype(np.float32), 1.8) > 0.5
    snow = ndimage.binary_opening(snow, iterations=2)
    inner = np.clip(ndimage.gaussian_filter(snow.astype(np.float32), 3), 0, 1)
    slope, side = np.gradient(inner)
    light = np.clip(0.62 + slope * 4.5 - side * 3.0, 0, 1)
    paint = np.array(SNOW)[np.clip((light * 7).astype(int), 1, 6)]
    full = np.pad(np.dstack([color, solid]), ((pad, pad), (pad, pad), (0, 0)))
    edge = ndimage.gaussian_filter(snow.astype(np.float32), 0.7)
    full[..., :3] = full[..., :3] + (paint - full[..., :3]) * edge[..., None]
    full[..., 3] = np.maximum(full[..., 3], edge)
    thing.left, thing.top = thing.left - pad, thing.top - pad
    return full


def light_snow(land, thrown, rng):
    """Returns the color of the snow, and how much light falls on it."""
    light, _ = land.facing(LOW_SUN, 1.8)
    light = light * (1 - land.shadow(LOW_SUN[1] / LOW_SUN[0], 0.05) * 0.75) * (1 - thrown * 0.62)
    shape = land.shown.shape
    grain = value_noise(shape, (2.2, 13), rng) * 0.5 + value_noise(shape, (5, 34), rng) * 0.5 - 0.5
    light = ndimage.median_filter(light + grain * 0.06, 5)
    color = np.array(SNOW)[np.digitize(light, [0.05, 0.14, 0.25, 0.36, 0.47, 0.62])] * 0.38
    color = color + ramp(light, [0, 0.1, 0.2, 0.3, 0.42, 0.55, 0.75], SNOW) * 0.62
    near = np.clip((5.2 - land.pz) / 2.6, 0, 1)
    return color * (1 - near * 0.42)[..., None] + near[..., None] * np.array((0.02, 0.03, 0.07)), light


# On the screen: where the ribs of the menu go into the ground, left and right, and how high they stand.
RIB_FEET = {"left": (24, 652), "right": (566, 652)}
RIB_TOP = 252
# How far a heap's picture reaches from the foot: left, up, right and down.
HEAP_REACH = (118, 44, 92, 68)


def paint_heaps():
    """The snow that piled up around the ribs, with their shadows. It is painted on the same ground as
    everything else and cut out with a soft edge, so it also fits where a window shows more of the snow."""
    land = lay_ground()
    land.look(SNOW_SCALE, 1.0, 1500)
    flat = land.height
    spots = {}
    for side, (x, y) in RIB_FEET.items():
        row, column = int(y * SNOW_SCALE), int(x * SNOW_SCALE)
        spots[side] = land.px[row, column], land.pz[row, column]
    heap = np.zeros_like(flat)
    lumps = 1 + (land.noise((0.09, 0.09), 6, 3) - 0.5) * 1.3
    for x, z in spots.values():
        heap += np.exp(-(((land.x - x - 0.02) / 0.17) ** 2 + ((land.z - z + 0.07) / 0.12) ** 2)) * 0.105 * lumps
        heap += np.exp(-(((land.x - x - 0.17) / 0.10) ** 2 + ((land.z - z + 0.12) / 0.08) ** 2)) * 0.045 * lumps
    land.height = (flat + heap).astype(np.float32)
    land.look(SNOW_SCALE, 1.0, 1500)
    sun = np.array(BACK_SUN) / np.linalg.norm(BACK_SUN)
    thrown = np.zeros(land.shown.shape)
    rib = np.asarray(Image.open(PICTURES / "rib.png"))[..., 3].astype(np.float32) / 255
    for side, (x, z) in spots.items():
        far = (z - land.pz) / sun[2]
        across, y = land.on_screen(land.px + sun[0] * far, land.ph + sun[1] * far, z)
        left = (2 if side == "left" else 398) * SNOW_SCALE
        shape = rib if side == "left" else rib[:, ::-1]
        covered = ndimage.map_coordinates(shape, [y - RIB_TOP * SNOW_SCALE, across - left], order=1)
        thrown = np.maximum(thrown, np.where(far > -0.02, covered, 0) * np.exp(-np.maximum(far, 0) * 0.35))
    thrown = ndimage.gaussian_filter(thrown, (1.4, 2.4))
    color, _ = light_snow(land, thrown, dice(21))
    piled = land.at(heap.astype(np.float32), land.px, land.pz)
    ragged = value_noise(piled.shape, (5, 34), dice(9)) - 0.5
    for side, (x, y) in RIB_FEET.items():
        z = spots[side][1]
        solid = np.maximum(ease(0.010, 0.022, piled + ragged * 0.012), ease(0.1, 0.5, thrown))
        # What lies behind the rib can't be in front of it.
        bank = value_noise((1, piled.shape[1]), (1, 24), dice(4)) - 0.5
        solid = solid * (land.pz < z + bank * 0.05)
        solid = ndimage.gaussian_filter(solid, 0.7)
        left, up, right, down = (int(reach * SNOW_SCALE) for reach in HEAP_REACH)
        row, column = int(y * SNOW_SCALE), int(x * SNOW_SCALE)
        page = np.zeros((up + down, left + right, 4))
        first = max(column - left, 0)
        area = np.s_[row - up : row + down, first : column + right]
        page[:, first - column + left :, :3] = color[area]
        page[:, first - column + left :, 3] = solid[area]
        rows, columns = np.mgrid[0 : up + down, 0 : left + right]
        page[..., 3] *= ease(0, 30, up + down - rows) * ease(0, 40, columns) * ease(0, 40, left + right - columns)
        picture = Image.fromarray((np.clip(page, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
        picture.save(PICTURES / f"menu_heap_{side}.png")
        print("menu_heap_" + side, picture.size)


def paint_snow(name, has_blood):
    land = lay_ground()
    land.look(SNOW_SCALE, 1.0, 1500)
    shape, rng = land.shown.shape, dice(21)
    things = gather_things(land)
    sun = np.array(BACK_SUN) / np.linalg.norm(BACK_SUN)
    thrown = np.zeros(shape)
    for thing in things:
        # Follows the light from the ground back to the plane that the thing stands in.
        far = (thing.z - land.pz) / sun[2]
        x, y = land.on_screen(land.px + sun[0] * far, land.ph + sun[1] * far, thing.z)
        covered = ndimage.map_coordinates(thing.colors[..., 3], [y - thing.top, x - thing.left], order=1)
        thrown = np.maximum(thrown, np.where(far > -0.02, covered, 0) * np.exp(-np.maximum(far, 0) * 0.35))
    thrown = ndimage.gaussian_filter(thrown, (1.4, 2.4))
    color, light = light_snow(land, thrown, rng)
    if has_blood:
        color = spill_blood(land, color, light)
    alpha = land.shown.astype(np.float32)
    color = color * alpha[..., None]
    for number, thing in enumerate(things):
        picture = weather(thing, number, has_blood)
        rows, columns = picture.shape[:2]
        top, low = max(thing.top, 0), min(thing.top + rows, shape[0])
        left, right = max(thing.left, 0), min(thing.left + columns, shape[1])
        if top >= low or left >= right:
            continue
        picture = picture[top - thing.top : low - thing.top, left - thing.left : right - thing.left]
        area = np.s_[top:low, left:right]
        # The snow in front hides its foot, along an uneven line.
        bank = value_noise((1, right - left), (1, 30), dice(number + 50)) - 0.42
        hidden = land.shown[area] & (land.pz[area] < thing.z + bank * (0.35 if thing.kind == "bone" else 0.2))
        solid = picture[..., 3] * (1 - ndimage.gaussian_filter(hidden.astype(np.float32), 0.7))
        color[area] = color[area] * (1 - solid[..., None]) + picture[..., :3] * solid[..., None]
        alpha[area] = alpha[area] * (1 - solid) + solid
    save_picture(name, color / np.maximum(alpha, 1e-3)[..., None], alpha)


if __name__ == "__main__":
    if len(sys.argv) == 1 or "valley" in sys.argv:
        paint_valley()
    if len(sys.argv) == 1 or "snow" in sys.argv:
        paint_snow("menu_snow", True)
    if len(sys.argv) == 1 or "clean" in sys.argv:
        paint_snow("menu_snow_clean", False)
    if len(sys.argv) == 1 or "heaps" in sys.argv:
        paint_heaps()
