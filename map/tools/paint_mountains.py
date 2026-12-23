"""Paints the land of the Bell Gate map: the mountain layers and the crag under the floor.

Every layer is a small landscape: a height map, seen from the side and lit by a low sun on the
right. The light is cut into a few flat tones with brushed edges, hatching and ink lines, the
way the Character Designer's Heavy Ink shader does it, and then sinks into the air.

Needs numpy, scipy and pillow. Run from the project folder:
    python map/tools/paint_mountains.py [layer ...]
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

OUT = Path("map/bell_gate/textures")
# Picture pixels per map pixel.
SCALE = 1.5
INK = np.array([0.045, 0.04, 0.055])
SUN = np.array([0.86, 0.30, 0.34])  # right, up, toward the viewer


def value_noise(shape, cell, rng):
    """Smooth noise from 0 to 1 with a feature size of cell = (rows, columns)."""
    rows, cols = (int(shape[i] / cell[i]) + 4 for i in (0, 1))
    grid = rng.random((rows, cols), dtype=np.float32)
    y = np.arange(shape[0], dtype=np.float32)[:, None] / cell[0] + 1
    x = np.arange(shape[1], dtype=np.float32)[None, :] / cell[1] + 1
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = y - yi, x - xi
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    top = grid[yi, xi] * (1 - fx) + grid[yi, xi + 1] * fx
    low = grid[yi + 1, xi] * (1 - fx) + grid[yi + 1, xi + 1] * fx
    return top * (1 - fy) + low * fy


def fbm(shape, cell, rng, octaves=5, gain=0.5, ridged=False):
    total, weight, amount = np.zeros(shape, np.float32), 0.0, 1.0
    for _ in range(octaves):
        layer = value_noise(shape, cell, rng)
        if ridged:
            layer = (1 - np.abs(layer * 2 - 1)) ** 1.6
        total += layer * amount
        weight += amount
        amount *= gain
        cell = (max(cell[0] / 2, 1.5), max(cell[1] / 2, 1.5))
    return total / weight


def land(width, depth, peaks, rough, rng, scree):
    """Height map. peaks are (x, z, height, radius) in map pixels, x from the left edge."""
    shape = (depth, width)
    z, x = np.mgrid[0:depth, 0:width].astype(np.float32)
    warp = 46
    x = x + (fbm(shape, (90, 90), rng, 4) - 0.5) * 2 * warp
    z = z + (fbm(shape, (90, 90), rng, 4) - 0.5) * 2 * warp
    height = np.full(shape, -400, np.float32)
    for px, pz, top, radius in peaks:
        dx, dz = (x - px) / radius, (z - pz) / radius
        far = np.hypot(dx, dz)
        # Spurs run down from the summit, and split on the way.
        angle = np.arctan2(dz, dx)
        phase = rng.random(3) * 6.28
        spurs = np.zeros(shape, np.float32)
        for count, share, k in ((3, 0.5, 0), (7, 0.32, 1), (15, 0.18, 2)):
            swing = count * angle + phase[k] + 2.2 * np.sin(far * 4 + phase[k])
            spurs += share * (1 - np.abs(np.sin(swing / 2)))
        fall = far**0.93 * (1.24 - 0.5 * spurs * np.minimum(far * 3.5, 1))
        height = np.maximum(height, top - fall * top * 1.25)
    height += (fbm(shape, (70, 70), rng, 6, 0.55, True) - 0.45) * rough
    # The nearest ground drops away, so that the slopes run on down into the mist.
    near = np.clip(1 - np.mgrid[0:depth, 0:width][0] / (depth * 0.45), 0, 1)
    height -= near**1.5 * scree
    return height


def view(height, tilt, rows, base):
    """Looks at the land from the side. Returns the nearest z behind each pixel, or -1."""
    depth, width = height.shape
    # z = 0 is nearest. The ground rises with distance as if seen from a little above.
    raised = height + np.arange(depth, dtype=np.float32)[:, None] * tilt
    skyline = np.maximum.accumulate(raised, axis=0)
    levels = base - np.arange(rows, dtype=np.float32)
    seen = np.full((rows, width), -1, np.int32)
    for column in range(width):
        at = np.searchsorted(skyline[:, column], levels)
        at[at == depth] = -1
        seen[:, column] = at
    return seen


def brushed(shape, rng):
    """The streaky noise that roughens the edges of the shadows."""
    return value_noise(shape, (4.6, 1.9), rng) * 0.55 + value_noise(shape, (13, 5), rng) * 0.45 - 0.5


def paint(name, spec):
    rng = np.random.default_rng(spec["seed"])
    s = SCALE
    left, top, w, h = spec["area"]
    width, rows = int(w * s), int(h * s)
    peaks = [((x - left) * s, z * s, t * s, r * s) for x, z, t, r in spec["peaks"]]
    depth = int(spec["depth"] * s)
    height = land(width, depth, peaks, spec["rough"] * s, rng, spec["scree"] * s)
    seen = view(height, spec["tilt"], rows, -top * s)
    solid = seen >= 0
    z = np.maximum(seen, 0)
    column = np.broadcast_to(np.arange(width), z.shape)

    # Light on the slopes: mostly from their big shapes, with some chips.
    planes, chips = (np.gradient(ndimage.gaussian_filter(height, r * s)) for r in (7.0, 1.6))
    dz, dx = (planes[i] * 0.72 + chips[i] * 0.28 for i in (0, 1))
    normal = np.stack([-dx, np.ones_like(dx), -dz], -1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    sun = SUN / np.linalg.norm(SUN)
    # z grows away from the viewer.
    lit = normal[..., 0] * sun[0] + normal[..., 1] * sun[1] - normal[..., 2] * sun[2]
    # Long shadows, thrown to the left by whatever stands to the right.
    fall = 0.75
    slant = height + np.arange(width)[None, :] * fall
    shade = np.maximum.accumulate(slant[:, ::-1], axis=1)[:, ::-1] - slant
    lit = lit - np.clip(shade / (26 * s), 0, 1) * 0.3
    flat = normal[..., 1]

    streaks = brushed(z.shape, rng)
    level = height[z, column] / (max(p[2] for p in peaks))
    # The sun is low, so it only reaches the upper slopes.
    light = lit[z, column] + streaks * 0.16 + np.clip(level, -0.6, 1) * spec.get("reach", 0.45)
    # The same share of every layer is in shadow and in the sun.
    cuts = np.percentile(light[solid], spec["cuts"])
    tone = np.digitize(light, cuts)
    tone = ndimage.median_filter(tone, size=(7, 6))
    patches = fbm(z.shape, (60, 46), rng, 4)
    snow = flat[z, column] * 0.9 + level * spec["snow"] + (patches - 0.5) * 0.7 + streaks * 0.3 > 0.86
    snow = ndimage.median_filter(snow.astype(np.uint8), size=(4, 5)) > 0

    rock = np.array(spec["rock"], np.float32)
    white = np.array(spec["white"], np.float32)
    color = np.where(snow[..., None], white[tone], rock[tone])

    # Scratches and stains.
    y, x = np.mgrid[0:rows, 0:width].astype(np.float32) / s
    stains = value_noise(z.shape, (9, 7), rng) - 0.5
    color = color * (1 + (stains * 0.16 + streaks * 0.20)[..., None])
    # Hatching where light turns into shadow.
    stroke = np.abs(((x + y * 0.45) * 0.3 + value_noise(z.shape, (8, 8), rng) * 0.35) % 1 - 0.5) * 2
    turning = np.exp(-(((light - cuts[0]) / 0.09) ** 2))
    hatch = (stroke < 0.42 * turning) * 0.45
    # Ink where one slope ends in front of another, heavier on the side away from the sun.
    near = np.where(solid, z, depth * 2).astype(np.float32)
    jump = np.zeros(z.shape, np.float32)
    for dy, dxs, weight in ((-1, 0, 1.0), (-1, -1, 1.0), (0, -1, 1.0), (-2, -1, 0.8), (-1, 1, 0.7), (0, 1, 0.5)):
        beyond = np.roll(near, (-dy, -dxs), (0, 1)) - near
        jump = np.maximum(jump, np.clip((beyond - 9 * s) / (22 * s), 0, 1) * weight)
    line = np.clip(jump, 0, 1) * 0.8
    ink = np.clip(np.maximum(hatch, line), 0, 1)[..., None]
    color = color * (1 - ink) + INK * ink

    alpha = solid.astype(np.float32)
    far = z / depth
    trees = plant(spec, seen, height, rng) if "pines" in spec else None

    amount = np.clip(spec["haze"] + far * spec["haze_far"], 0, 1)
    amount, air = mist(spec, amount, y + top, streaks, rng)
    save(name, color * (1 - amount) + air * amount, alpha)
    if trees is not None:
        # Trees get a picture of their own, so that the wind can move them, and a map of how
        # far each spot swings (red) and when (green). See trees.gdshader.
        picture, sway = trees
        color = picture[..., :3] * (1 - amount) + air * amount
        save(f"{name}_trees", color, picture[..., 3])
        small = Image.fromarray((sway * 255).astype(np.uint8), "RGB")
        small.resize((small.width // 2, small.height // 2), Image.BOX).save(OUT / f"{name}_sway.png")


def mist(spec, amount, y, streaks, rng):
    """Returns how much air covers each spot, with the mist that pools further down, and its color."""
    air_top, air_low = np.array(spec["air"][0]), np.array(spec["air"][1])
    down = np.clip((y - spec["mist"][0]) / (spec["mist"][1] - spec["mist"][0]), 0, 1)
    wisps = fbm(y.shape, (34, 150), rng, 4) - 0.5
    pool = np.clip(down + wisps * 0.7 * np.clip(down * 4, 0, 1), 0, 1)
    pool = pool * pool * (3 - 2 * pool)
    # A few flat steps, so the mist looks painted too.
    pool = pool * 0.35 + np.clip(np.round(pool * 7 + streaks * 0.9) / 7, 0, 1) * 0.65
    amount = amount + (spec["mist_most"] - amount) * pool
    air = air_top + (air_low - air_top) * down[..., None]
    return amount[..., None], air


def save(name, color, alpha):
    soft_edge = ndimage.gaussian_filter(alpha, 0.55)
    # Keep the color of the land under the softened edge.
    index = ndimage.distance_transform_edt(alpha < 0.5, return_distances=False, return_indices=True)
    color = color[index[0], index[1]]
    picture = np.dstack([np.clip(color, 0, 1), np.clip(soft_edge, 0, 1)])
    Image.fromarray((picture * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / f"{name}.png")
    print(name, picture.shape[1], "x", picture.shape[0])


def facets(x, y, cell, tilt, rng):
    """Splits the plane into angular stones. Returns each pixel's stone, and how far out it is."""
    rows, cols = int(y.max() / cell[0]) + 3, int(x.max() / cell[1]) + 3
    grid = np.mgrid[-1 : rows - 1, -1 : cols - 1].astype(np.float32)
    seed_y = (grid[0] + 0.5 + rng.uniform(-0.42, 0.42, grid[0].shape)) * cell[0]
    seed_x = (grid[1] + 0.5 + rng.uniform(-0.42, 0.42, grid[0].shape)) * cell[1]
    near_y, near_x = (y / cell[0]).astype(int) + 1, (x / cell[1]).astype(int) + 1
    best, stone = np.full(x.shape, np.inf, np.float32), np.zeros(x.shape, np.int32)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            r, c = np.clip(near_y + dy, 0, rows - 1), np.clip(near_x + dx, 0, cols - 1)
            far = np.abs(y - seed_y[r, c]) / cell[0] + np.abs(x - seed_x[r, c]) / cell[1] * 1.15
            closer = far < best
            best, stone = np.where(closer, far, best), np.where(closer, r * cols + c, stone)
    count = rows * cols
    lean_x, lean_y = rng.normal(0, tilt, count), rng.normal(-tilt * 0.15, tilt * 0.8, count)
    out = rng.random(count) * cell[1] * 0.42
    ox, oy = x - seed_x.ravel()[stone], y - seed_y.ravel()[stone]
    height = out[stone] + lean_x[stone] * ox + lean_y[stone] * oy
    return stone, height, seed_x.ravel(), seed_y.ravel()


def paint_cliff(name, spec):
    """A rock face seen head on: big angular stones, broken into smaller ones, with snowy tops."""
    rng = np.random.default_rng(spec["seed"])
    s = spec["scale"]
    left, top, w, h = spec["area"]
    shape = (int(h * s), int(w * s))
    y, x = np.mgrid[0 : shape[0], 0 : shape[1]].astype(np.float32) / s
    bend_x = (fbm(shape, (60 * s, 60 * s), rng, 5) - 0.5) * 18
    bend_y = (fbm(shape, (60 * s, 60 * s), rng, 5) - 0.5) * 18
    wx, wy = np.clip(x + bend_x, 0, None), np.clip(y + bend_y, 0, None)
    big, relief, seeds_x, seeds_y = facets(wx, wy, (84, 62), 0.30, rng)
    _, chips, _, _ = facets(wx, wy, (32, 24), 0.34, rng)
    relief = relief + chips * 0.55 + fbm(shape, (15 * s, 14 * s), rng, 5, 0.6, True) * 3.5
    relief += value_noise(shape, (300 * s, 120 * s), rng) * 26

    # Whole stones are in or out, so the outline is as angular as the rest.
    down = seeds_y + top
    outline = spec.get("outline", [(0, 1)])
    reach = np.interp(down, [p[0] for p in outline], [p[1] for p in outline])
    stands = np.abs(seeds_x + left) < reach + rng.uniform(-16, 16, down.size)
    solid = ndimage.binary_fill_holes(stands[big])
    solid = ndimage.binary_opening(solid, iterations=int(3 * s))
    if "shape" in spec:
        # Ground that fighters stand on has to be just where its collision is.
        plan = Image.new("1", (shape[1], shape[0]))
        for corners in spec["shape"]:
            ImageDraw.Draw(plan).polygon([((x - left) * s, (y - top) * s) for x, y in corners], fill=1)
        solid = np.array(plan)
    relief = np.where(solid, relief, -60)

    dy, dx = np.gradient(ndimage.gaussian_filter(relief, 1.3 * s), 1 / s)
    fy, fx = np.gradient(ndimage.gaussian_filter(relief, 0.5 * s), 1 / s)
    normal = np.stack([-(dx * 0.75 + fx * 0.25), dy * 0.75 + fy * 0.25, np.full(shape, 0.8)], -1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    light = normal @ (SUN / np.linalg.norm(SUN))
    # Shadows of the stones to the upper right.
    dark = np.zeros(shape, np.float32)
    for i in range(1, 13):
        rise = np.roll(relief, (int(i * 1.5 * s), int(-i * 1.9 * s)), (0, 1)) - relief - i * 2.3
        dark = np.maximum(dark, np.clip(rise / 5, 0, 1) * (1 - i / 16))
    streaks = brushed(shape, rng)
    light = light - dark * 0.55 + streaks * 0.13

    cuts = np.percentile(light[solid], spec["cuts"])
    tone = ndimage.median_filter(np.digitize(light, cuts), size=(6, 5))
    # Snow settles on edges that are level for a while, and hangs over them unevenly.
    k = int(3 * s)
    step = ndimage.uniform_filter1d(np.roll(relief, -k, 0) - np.roll(relief, k, 0), int(17 * s), axis=1)
    edge = step + (fbm(shape, (40 * s, 70 * s), rng, 3) - 0.5) * 12 > spec["snow_above"]
    if "bare_below" in spec:
        # The ground gets its snow from the foreground pieces.
        edge &= (y + top < spec["bare_below"]) | ndimage.binary_erosion(solid, iterations=int(26 * s))
    names, count = ndimage.label(edge)
    wide = [part[1].stop - part[1].start > 24 * s for part in ndimage.find_objects(names)]
    edge = np.array([False] + wide)[names]
    hang = 2 + 11 * value_noise(shape, (300 * s, 7 * s), rng) ** 2 + 4 * value_noise(shape, (90 * s, 30 * s), rng)
    snow = edge.copy()
    for i in range(1, int(15 * s)):
        snow[i:] |= edge[:-i] & (hang[i:] * s > i)
    snow = ndimage.median_filter(snow.astype(np.uint8), size=(5, 7)).astype(bool) & solid
    rock, white = np.array(spec["rock"], np.float32), np.array(spec["white"], np.float32)
    lip = ndimage.binary_erosion(snow, np.ones((int(3 * s), 1)), origin=(int(-1.4 * s), 0))
    snow_tone = np.where(lip, np.clip(tone + 2, 2, 4), np.clip(tone, 0, 1))
    color = np.where(snow[..., None], white[snow_tone], rock[tone])

    stains = value_noise(shape, (5 * s, 4 * s), rng) - 0.5
    color = color * (1 + (stains * 0.18 + streaks * 0.24)[..., None])
    stroke = np.abs(((x + y * 0.45) * 0.55 + value_noise(shape, (5 * s, 5 * s), rng) * 0.35) % 1 - 0.5) * 2
    hatch = (stroke < 0.5 * np.exp(-(((light - cuts[0]) / 0.10) ** 2))) & ~snow
    # Ink in the joints, heavier under a stone than beside it.
    edge = np.zeros(shape, np.float32)
    for oy, ox, weight in ((-2, 0, 1.0), (-1, 0, 1.0), (0, 1, 0.8), (-1, 1, 1.0), (0, -1, 0.45), (1, 0, 0.35)):
        beyond = np.roll(relief, (-oy, -ox), (0, 1)) - relief
        edge = np.maximum(edge, np.clip((beyond - 3.0) / 5, 0, 1) * weight)
    rim = solid & ~ndimage.binary_erosion(solid, iterations=max(1, int(0.7 * s)))
    ink = np.clip(np.maximum(np.maximum(hatch * 0.7, edge * 0.95 * ~lip), rim * 0.95), 0, 1)[..., None]
    color = color * (1 - ink) + INK * ink
    amount, air = mist(spec, np.zeros(shape), y + top, streaks, rng)
    color = color * (1 - amount) + air * amount
    # One big painting can be saved as several pictures, so nothing shows where they meet.
    for part, (at_x, at_y, wide, high) in spec.get("parts", {name: spec["area"]}).items():
        cut = np.s_[int((at_y - top) * s) : int((at_y + high - top) * s), int((at_x - left) * s) : int((at_x + wide - left) * s)]
        save(part, color[cut], solid[cut].astype(np.float32))


def plant(spec, seen, height, rng):
    """Stands pines on the slopes, the farthest first. Returns their picture and sway map."""
    s = SCALE
    depth, width = height.shape
    kinds = [Image.open(p).convert("RGBA") for p in sorted(OUT.glob("pine_*.png"))]
    raised = height + np.arange(depth)[:, None] * spec["tilt"]
    skyline = np.maximum.accumulate(raised, axis=0)
    slope = np.abs(np.gradient(ndimage.gaussian_filter(height, 5), axis=1))
    clumps = value_noise(height.shape, (60 * s, 110 * s), rng)
    low, high = spec["pine_size"]
    spots = []
    while len(spots) < spec["pines"]:
        z, x = rng.integers(2, depth - 2), rng.integers(0, width)
        hidden = skyline[z, x] - raised[z, x]
        if hidden < 26 * s and slope[z, x] < 1.5 and clumps[z, x] > rng.uniform(0.3, 0.62):
            size = (high + (low - high) * z / depth) * rng.uniform(0.62, 1.15)
            spots.append((z, x, raised[z, x], size * s))
    canvas = Image.new("RGBA", (width, seen.shape[0]))
    sway = np.zeros((seen.shape[0], width, 3), np.float32)
    top = -spec["area"][1] * s
    for z, x, level, size in sorted(spots, reverse=True):
        tree = kinds[rng.integers(len(kinds))]
        tree = tree.resize((max(3, int(tree.width * size / tree.height)), int(size)), Image.LANCZOS)
        data = np.asarray(tree).astype(np.float32)
        # Far trees are fainter than near ones.
        fade = z / depth * 0.45
        data[..., :3] = data[..., :3] * (1 - fade) + np.array(spec["rock"][2]) * 255 * fade
        left, up = int(x - tree.width / 2), int(top - level - size + 5 * s)
        # Slopes in front of the tree cover its foot.
        ys, xs = np.mgrid[0 : tree.height, 0 : tree.width]
        ys, xs = ys + up, xs + left
        inside = (ys >= 0) & (ys < seen.shape[0]) & (xs >= 0) & (xs < width)
        front = np.zeros(inside.shape, bool)
        nearest = seen[ys[inside], xs[inside]]
        front[inside] = (nearest >= 0) & (nearest < z - 3)
        data[front, 3] = 0
        layer = Image.new("RGBA", canvas.size)
        layer.paste(Image.fromarray(data.astype(np.uint8), "RGBA"), (left, up))
        box = (max(left, 0), max(up, 0), min(left + tree.width, width), min(up + tree.height, seen.shape[0]))
        canvas.paste(Image.alpha_composite(canvas.crop(box), layer.crop(box)), box)
        rows = np.arange(box[1], box[3])
        swing = np.clip((up + size - rows) / size, 0, 1) ** 1.5 * size / (high * 1.15 * s)
        side = 3
        sway[box[1] : box[3], max(box[0] - side, 0) : box[2] + side, 0] = swing[:, None]
        sway[box[1] : box[3], max(box[0] - side, 0) : box[2] + side, 1] = rng.random()
    return np.asarray(canvas).astype(np.float32) / 255, sway


# Tones run from the deepest shadow to the brightest light.
LAYERS = {
    # A jagged range on the horizon.
    "range_far": {
        "seed": 3, "area": (-1000, -400, 2000, 520), "depth": 300, "tilt": 0.10, "rough": 60, "scree": 260,
        "peaks": [(-960, 190, 200, 330), (-760, 230, 235, 300), (-600, 170, 190, 260), (-440, 220, 225, 280),
                  (-290, 180, 180, 240), (-175, 210, 262, 270), (-60, 240, 318, 290), (35, 190, 290, 240),
                  (130, 220, 262, 260), (270, 180, 205, 280), (420, 220, 215, 260), (560, 200, 270, 270),
                  (690, 230, 340, 320), (830, 180, 270, 280), (980, 220, 240, 300)],
        "rock": [(.27, .33, .38), (.34, .41, .46), (.44, .50, .53), (.68, .62, .55), (.82, .73, .61)],
        "white": [(.38, .45, .52), (.47, .54, .59), (.60, .64, .67), (.92, .81, .68), (1.0, .90, .75)],
        "cuts": (26, 62, 82, 94), "snow": 0.34, "haze": 0.40, "haze_far": 0.16, "mist": (-210, 0), "mist_most": 0.97,
        "air": ((.66, .69, .69), (.80, .74, .66)),
    },
    # The great mountain on the left and the long shoulder on the right.
    "range_near": {
        "seed": 12, "area": (-1000, -430, 2000, 680), "depth": 460, "tilt": 0.16, "rough": 64, "scree": 420,
        "peaks": [(-385, 320, 330, 480), (-820, 260, 260, 380), (-205, 180, 165, 260), (-560, 150, 180, 260),
                  (600, 330, 290, 460), (930, 240, 380, 480), (430, 170, 150, 260), (120, 380, 70, 280)],
        "rock": [(.15, .21, .26), (.21, .29, .34), (.30, .38, .42), (.56, .52, .46), (.78, .67, .53)],
        "white": [(.27, .36, .44), (.36, .46, .53), (.50, .57, .62), (.90, .78, .63), (1.0, .89, .73)],
        "cuts": (26, 64, 85, 95), "snow": 0.34, "haze": 0.18, "haze_far": 0.24, "mist": (-150, 120), "mist_most": 0.94,
        "air": ((.54, .61, .64), (.68, .70, .68)),
    },
    # Wooded hills in the valley.
    "valley": {
        "seed": 27, "area": (-1050, -290, 2100, 700), "depth": 520, "tilt": 0.27, "rough": 44, "scree": 460,
        "peaks": [(-960, 260, 200, 440), (-640, 150, 70, 320), (-300, 290, -10, 320), (60, 360, 20, 360),
                  (380, 220, 10, 320), (700, 190, 90, 340), (1000, 270, 220, 420)],
        "rock": [(.13, .18, .21), (.19, .26, .29), (.27, .35, .37), (.48, .47, .42), (.70, .62, .49)],
        "white": [(.24, .32, .39), (.33, .42, .48), (.46, .54, .58), (.80, .72, .60), (.96, .86, .70)],
        "cuts": (24, 62, 91, 98), "snow": 0.14, "haze": 0.20, "haze_far": 0.38, "mist": (-150, 190), "mist_most": 0.92,
        "air": ((.50, .57, .60), (.62, .67, .68)),
        "pines": 260, "pine_size": (40, 92),
    },
    # Dark cliffs that close the view on both sides.
    "cliffs": {
        "seed": 8, "area": (-1200, -440, 2400, 980), "depth": 300, "tilt": 0.25, "rough": 80, "scree": 700,
        "peaks": [(-1130, 170, 330, 470), (-840, 110, 90, 270), (1120, 180, 300, 480), (850, 110, 60, 260)],
        "rock": [(.07, .10, .13), (.11, .15, .19), (.17, .22, .25), (.38, .35, .30), (.62, .52, .38)],
        "white": [(.20, .27, .34), (.28, .36, .42), (.40, .47, .51), (.74, .65, .52), (.95, .84, .66)],
        "cuts": (30, 72, 94, 98.6), "snow": 0.10, "haze": 0.03, "haze_far": 0.12, "mist": (60, 520), "mist_most": 0.80,
        "air": ((.42, .50, .54), (.58, .64, .66)),
    },
}


# The rock the arena stands on. The outline is half its width at each height.
CRAG = {
    "seed": 19, "scale": 2.0, "area": (-780, 20, 1560, 560),
    "outline": [(0, 625), (90, 600), (160, 560), (240, 525), (330, 520), (430, 545), (580, 610)],
    "rock": [(.075, .08, .10), (.17, .18, .205), (.285, .295, .315), (.43, .425, .41), (.62, .58, .51)],
    "white": [(.27, .31, .39), (.42, .46, .54), (.60, .63, .67), (.78, .77, .74), (.93, .88, .78)],
    "cuts": (24, 54, 82, 95), "snow_above": 9.5,
    "mist": (210, 540), "mist_most": 0.88, "air": ((.42, .50, .54), (.58, .64, .66)),
}


def paint_sky_noise():
    """Noise that repeats without a seam, so the sky shader needs only a few lookups."""
    rng, size = np.random.default_rng(5), 256
    fy, fx = np.meshgrid(np.fft.fftfreq(size) * size, np.fft.fftfreq(size) * size, indexing="ij")

    def cloud(power, stretch=1.0, least=1.0):
        far = np.hypot(fy, fx * stretch)
        spectrum = np.where(far >= least, np.maximum(far, 1.0) ** -power, 0)
        wave = np.fft.ifft2(np.fft.fft2(rng.standard_normal((size, size))) * spectrum).real
        ranks = np.argsort(np.argsort(wave, axis=None)).reshape(wave.shape)
        return ranks / (size * size - 1)

    channels = [cloud(2.5), cloud(2.1, 1.0, 3.0), cloud(0.9, 4.0, 8.0)]
    data = (np.stack(channels, -1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(data, "RGB").save(OUT / "sky_noise.png")


if __name__ == "__main__":
    if len(sys.argv) == 1 or "sky_noise" in sys.argv:
        paint_sky_noise()
    if len(sys.argv) == 1 or "crag" in sys.argv:
        paint_cliff("crag", CRAG)
    for layer in [name for name in sys.argv[1:] if name in LAYERS] or (LAYERS if len(sys.argv) == 1 else []):
        paint(layer, LAYERS[layer])
