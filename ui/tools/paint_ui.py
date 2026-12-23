"""Makes the pictures of the interface that are not drawn: things that are frozen over, and frost.

    python ui/tools/paint_ui.py            all of them
    python ui/tools/paint_ui.py frost      only the frost

What is frozen is made from the picture of the same thing cold, so run it after baking those.
Needs numpy, scipy and pillow.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

PICTURES = Path(__file__).resolve().parent.parent / "pictures"
# The picture that freezes, the result, and how far the ice reaches in, in pixels.
FREEZING = [
    ("menu_plank_1", "menu_plank_iced", 25.0),
    ("plank", "plank_iced", 15.0),
    ("tile", "tile_iced", 12.0),
    ("rune", "rune_iced", 18.0),
]
# From the edge inward: how much of the reach, and the color.
RIME = [(1.0, (44, 84, 124)), (0.74, (92, 154, 198)), (0.5, (164, 214, 240)), (0.24, (244, 252, 255))]
INK = 1.6
FROST_SIZE = (1280, 720)


def make_noise(shape, scale, seed):
    """Smooth noise from 0 to 1 with blobs of about `scale` pixels."""
    dice = np.random.default_rng(seed)
    noise = ndimage.gaussian_filter(dice.random(shape), scale / 2.5, mode="wrap")
    low, high = np.percentile(noise, [2, 98])
    return np.clip((noise - low) / (high - low), 0, 1)


def freeze(source, target, reach):
    picture = np.asarray(Image.open(PICTURES / f"{source}.png").convert("RGBA")).astype(float)
    solid = picture[..., 3] > 128
    inside = ndimage.distance_transform_edt(np.pad(solid, 1))[1:-1, 1:-1]
    shape = solid.shape
    ragged = 0.25 + 0.55 * make_noise(shape, 26, 3) + 0.35 * make_noise(shape, 7, 4)
    colors = picture[..., :3] * 1.12
    for share, color in RIME:
        lit = solid & (inside > INK) & (inside < INK + reach * share * ragged)
        colors[lit] = color
    # The rest gets paler and colder.
    gray = colors.mean(axis=2, keepdims=True)
    colors[...] = np.where(inside[..., None] > INK, colors * 0.62 + gray * (0.36, 0.42, 0.52), colors)
    outside = ndimage.distance_transform_edt(~solid)
    glow = np.clip(1.0 - outside / 8.0, 0, 1) ** 1.6 * 0.75
    alpha = np.where(solid, picture[..., 3] / 255.0, glow)
    colors[~solid] = (150, 212, 246)
    save(colors, alpha, target)


def paint_frost():
    """Ice ferns that grow in from the edges of the screen."""
    width, height = FROST_SIZE
    dice = np.random.default_rng(11)
    ice = np.zeros((height, width))

    def grow(x, y, angle, length, strength):
        side = 1
        steps = int(length / 3)
        for step in range(steps):
            left = 1.0 - step / steps
            x, y = x + np.cos(angle) * 3, y + np.sin(angle) * 3
            angle += dice.normal(0, 0.045)
            draw_dot(x, y, 0.6 + 1.3 * left * strength, strength * (0.45 + 0.55 * left))
            if step % 3 == 1 and length > 14:
                side = -side
                grow(x, y, angle + side * dice.uniform(0.75, 1.05), length * left * 0.42, strength * 0.8)

    def draw_dot(x, y, radius, strength):
        for row in range(int(y - 2), int(y + 4)):
            for column in range(int(x - 2), int(x + 4)):
                if 0 <= row < height and 0 <= column < width:
                    near = radius + 0.5 - np.hypot(column - x, row - y)
                    ice[row, column] = max(ice[row, column], min(max(near, 0), 1) * strength)

    border = 2 * (width + height)
    for start in np.arange(0, border, 21):
        along = start + dice.uniform(-8, 8)
        if along < width:
            place = (along, 0, np.pi / 2)
        elif along < width + height:
            place = (width, along - width, np.pi)
        elif along < 2 * width + height:
            place = (along - width - height, height, -np.pi / 2)
        else:
            place = (0, along - 2 * width - height, 0)
        corner = min(abs(place[0]), abs(width - place[0])) + min(abs(place[1]), abs(height - place[1]))
        length = dice.uniform(34, 100) + max(0, 260 - corner) * 0.42
        grow(place[0], place[1], place[2] + dice.normal(0, 0.35), length, dice.uniform(0.6, 1.0))
    rows, columns = np.mgrid[0:height, 0:width]
    edge = np.minimum(np.minimum(columns, width - 1 - columns), np.minimum(rows, height - 1 - rows))
    haze = np.clip(1 - edge / (70 + 70 * make_noise(ice.shape, 90, 5)), 0, 1) ** 1.7
    haze *= 0.55 + 0.45 * make_noise(ice.shape, 5, 6)
    alpha = np.clip(haze * 0.62 + ice * 0.8, 0, 0.95)
    colors = np.zeros((height, width, 3)) + (176, 198, 222)
    colors[ice > 0.5] = (232, 240, 248)
    save(colors, alpha, "frost")


def save(colors, alpha, name):
    pixels = np.dstack([np.clip(colors, 0, 255), alpha * 255]).round().astype(np.uint8)
    Image.fromarray(pixels, "RGBA").save(PICTURES / f"{name}.png")
    print(name)


def main():
    chosen = sys.argv[1:]
    for source, target, reach in FREEZING:
        if not chosen or target in chosen:
            freeze(source, target, reach)
    if not chosen or "frost" in chosen:
        paint_frost()


if __name__ == "__main__":
    main()
