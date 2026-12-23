"""Paints the name of the game: WINTER as cold steel with snow on it, SHOWDOWN as steel in the red of
garnets with frost climbing up it, and the sword between them.

    python ui/tools/paint_title.py

The letters are those of the font of the game, cut like the edge of a blade: every stroke rises to a
ridge in its middle and is lit from the upper right. Needs numpy, scipy and pillow.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

from forge import (
    FINER, GARNET, INK, PICTURES, SNOW, STEEL, Canvas, dice, find_facets, make_noise, measure,
    outline, pick, shade,
)

FONT = PICTURES.parent / "fonts" / "grenze.ttf"
WEIGHT = 900
SIZE = (1320, 640)
WIDTH = 1236


def set_word(text, top, height, spacing):
    """Returns where the letters are, stretched over the width of the title."""
    font = ImageFont.truetype(str(FONT), 700)
    font.set_variation_by_axes([WEIGHT])
    letters = []
    for letter in text:
        box = font.getbbox(letter)
        cut = Image.new("L", (box[2] - box[0] + 8, box[3] - box[1] + 8))
        ImageDraw.Draw(cut).text((4 - box[0], 4 - box[1]), letter, font=font, fill=255)
        letters.append(cut.crop(cut.getbbox()))
    high = height * FINER
    tallest = max(cut.height for cut in letters)
    total = sum(cut.width for cut in letters)
    gap = spacing * FINER
    stretch = (WIDTH * FINER - gap * (len(text) - 1)) / total
    page = Image.new("L", (SIZE[0] * FINER, SIZE[1] * FINER))
    x = (SIZE[0] - WIDTH) / 2 * FINER
    for cut in letters:
        wide, tall = round(cut.width * stretch), round(high * cut.height / tallest)
        page.paste(255, (round(x), round(top * FINER + (high - tall) / 2)), cut.resize((wide, tall), Image.LANCZOS))
        x += wide + gap
    return np.asarray(page) > 128


def wear(mask):
    """Makes the straight edges of the font look forged, with a few chips out of them."""
    depth = measure(mask)
    depth += make_noise(mask.shape, 60) * 1.6 * FINER + make_noise(mask.shape, 16) * 0.4 * FINER
    chips = np.clip(make_noise(mask.shape, 34) - 0.62, 0, 1) * 22 * FINER
    return depth - chips > 0


def draw_cracks(mask, count, length):
    """Returns thin lines that run into the letters from their edges."""
    page = Image.new("L", (mask.shape[1], mask.shape[0]))
    pen = ImageDraw.Draw(page)
    depth = ndimage.distance_transform_edt(mask)
    rows, columns = np.nonzero((depth > 0) & (depth < 3))
    down, across = np.gradient(ndimage.gaussian_filter(depth, 6))
    for start in dice.integers(0, len(rows), count):
        x, y = float(columns[start]), float(rows[start])
        angle = np.arctan2(down[int(y), int(x)], across[int(y), int(x)])
        steps = int(length * dice.uniform(0.5, 1.2) / 9)
        for step in range(steps):
            turn = angle + dice.normal(0, 0.55)
            to = (x + np.cos(turn) * 9 * FINER, y + np.sin(turn) * 9 * FINER)
            width = max(1, round((1 - step / steps) * 2.6 * FINER))
            pen.line([(x, y), to], fill=255, width=width)
            x, y = to
    return (np.asarray(page) > 0) & mask


def lay_snow(mask):
    """Returns the snow that lies on every flat top of the letters."""
    drift = np.zeros(mask.shape, bool)
    wander = make_noise((1, mask.shape[1]), 30 * FINER)[0]
    drips = make_noise((1, mask.shape[1]), 11 * FINER)[0]
    above = np.vstack([np.zeros((1, mask.shape[1]), bool), mask[:-1]])
    tops = mask & ~above
    labels, count = ndimage.label(tops, np.ones((3, 3)))
    for index, place in enumerate(ndimage.find_objects(labels), 1):
        rows, columns = np.nonzero(labels[place] == index)
        order = np.argsort(columns)
        columns, rows = columns[order] + place[1].start, rows[order] + place[0].start
        if len(columns) < 26 * FINER:
            continue
        slope = np.abs(np.gradient(ndimage.gaussian_filter1d(rows.astype(float), 5)))
        flat = ndimage.gaussian_filter1d((slope < 0.8).astype(float), 5)
        from_end = np.minimum(np.arange(len(columns)), np.arange(len(columns))[::-1])
        pile = np.minimum(np.sqrt(from_end / FINER) * 2.6, 13) * FINER * flat
        for at, (x, y) in enumerate(zip(columns, rows)):
            up = pile[at] * (0.62 + 0.12 * wander[x])
            low = pile[at] * (0.75 + 0.35 * wander[x] + 0.75 * max(drips[x], 0) ** 1.5)
            drift[max(0, int(y - up)) : int(y + low), x] = True
    return ndimage.gaussian_filter(drift.astype(float), 1.3 * FINER) > 0.5


def hang_ice(mask, snow, count):
    """Returns icicles under the letters."""
    page = Image.new("L", (mask.shape[1], mask.shape[0]))
    pen = ImageDraw.Draw(page)
    below = np.vstack([mask[1:], np.zeros((1, mask.shape[1]), bool)])
    rows, columns = np.nonzero(mask & ~below)
    for start in dice.integers(0, len(rows), count):
        x, y = columns[start], rows[start]
        for step in range(-2, 3):
            at = x + step * 6 * FINER
            if not (0 <= at < mask.shape[1] and mask[y - 3 * FINER, at] and not mask[min(y + 5, mask.shape[0] - 1), at]):
                continue
            long = dice.uniform(9, 26) * FINER * (1 - abs(step) * 0.25)
            wide = dice.uniform(2.4, 3.6) * FINER
            pen.polygon([(at - wide, y - 3), (at + wide, y - 3), (at + 1, y + long)], fill=255)
    return (np.asarray(page) > 0) & ~mask


def sink(mask, across, down):
    """Returns the side of letters that are as thick as this many pixels."""
    side = mask.copy()
    steps = int(max(abs(across), abs(down)) * FINER)
    for step in range(1, steps + 1):
        side |= np.roll(mask, (round(down * FINER * step / steps), round(across * FINER * step / steps)), (0, 1))
    return side


def main():
    canvas = Canvas(*SIZE)
    winter = wear(set_word("WINTER", 34, 268, 9))
    showdown = wear(set_word("SHOWDOWN", 408, 196, 7))
    winter_side, showdown_side = sink(winter, -7, 10), sink(showdown, -6, 9)

    everything = winter_side | showdown_side
    canvas.put(INK, ndimage.gaussian_filter(outline(everything, 5.5).astype(float), 0.8 * FINER))

    streaks = make_noise(winter.shape, 60 * FINER, 2.0 * FINER, 58) > 0.35
    for side, low, high in ((winter_side, (30, 36, 56), (58, 70, 98)), (showdown_side, (20, 6, 14), GARNET[1])):
        canvas.put(low, side)
        canvas.put(high, side & streaks)

    blotches = make_noise(winter.shape, 40 * FINER)
    for mask, bevel, colors in ((winter, 30 * FINER, STEEL), (showdown, 24 * FINER, GARNET)):
        canvas.put(INK, outline(mask, 1.6))
        painted, tone, depth = shade(mask, bevel, colors, blotches)
        canvas.put(painted, mask)
        cracks = draw_cracks(mask, 17, 62 if mask is winter else 44)
        canvas.put(colors[-2], np.roll(cracks, (-FINER, FINER * 2), (0, 1)) & mask)
        canvas.put(INK, cracks)
    # Frost climbs up the lower word, and turns it into the same steel.
    frozen, _, _ = shade(showdown, 24 * FINER, STEEL, blotches)
    rows = np.arange(showdown.shape[0])[:, None] / FINER
    ferns = make_noise(showdown.shape, 5 * FINER, 34 * FINER) * 0.16 + make_noise(showdown.shape, 34 * FINER) * 0.14
    cold = (rows - 408) / 196 + ferns
    canvas.put((214, 232, 246), showdown & (cold > 0.8))
    canvas.put(frozen, showdown & (cold > 0.83))

    ice = hang_ice(winter_side, None, 9)
    canvas.put(INK, outline(ice, 1.8) & ~winter)
    canvas.put((206, 224, 242), ice)
    canvas.put((120, 146, 190), ice & np.roll(ice, 2 * FINER, 1) & ~np.roll(ice, -2 * FINER, 1))
    snow = lay_snow(winter)
    canvas.put(INK, outline(snow, 2.0))
    light, depth = find_facets(snow, 9 * FINER)
    tone = 0.62 + light * 0.42 + make_noise(snow.shape, 24 * FINER, 2 * FINER, 20) * 0.1
    canvas.put(pick(SNOW, np.clip(tone, 0, 0.999)), snow)

    sword = Image.open(PICTURES / "title_sword.png").convert("RGBA")
    page = Image.new("RGBA", SIZE)
    page.paste(sword, ((SIZE[0] - sword.width) // 2, 356 - sword.height // 2))
    page = np.asarray(page.resize((SIZE[0] * FINER, SIZE[1] * FINER), Image.LANCZOS)).astype(float)
    solid = page[..., 3] > 128
    canvas.put(INK, outline(solid, 2.5))
    canvas.put(page[..., :3], page[..., 3] / 255)

    canvas.save("title")


if __name__ == "__main__":
    main()
