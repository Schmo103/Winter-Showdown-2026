"""Makes the pictures of the interface that are frozen over.

    python ui/tools/paint_ui.py                all of them
    python ui/tools/paint_ui.py plank_iced     only one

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
    ("tile", "tile_iced", 12.0),
    ("rune", "rune_iced", 18.0),
    ("button", "button_iced", 13.0),
]
# From the edge inward: how much of the reach, and the color.
RIME = [(1.0, (44, 84, 124)), (0.74, (92, 154, 198)), (0.5, (164, 214, 240)), (0.24, (244, 252, 255))]
INK = 1.6
# The ice of the main menu and the paused screen, see paint_ice.py: from the edge inward.
SHELL = [(1.0, (44, 78, 106)), (0.72, (76, 116, 142)), (0.44, (118, 158, 178)), (0.2, (178, 206, 216))]
SHELL_REACH = 15.0
SHELL_DEEP = np.array((40, 70, 98), float)
SHELL_INK = (13, 11, 18)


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


def freeze_plank():
    """The chosen button: a calm shell of ice over the wood, with an ink line and no glow."""
    picture = np.asarray(Image.open(PICTURES / "plank.png").convert("RGBA")).astype(float)
    solid = picture[..., 3] > 128
    # The shell is a little bigger than the wood, and its corners are round.
    shell = ndimage.gaussian_filter(np.pad(ndimage.binary_dilation(solid, iterations=1), 12).astype(float), 2.2)[12:-12, 12:-12] > 0.5
    inside = ndimage.distance_transform_edt(np.pad(shell, 1))[1:-1, 1:-1]
    ragged = 0.4 + 0.75 * make_noise(solid.shape, 44, 3)
    # Through the ice the wood is dark and blue.
    gray = picture[..., :3].mean(axis=2, keepdims=True)
    colors = np.where(solid[..., None], gray * (0.62, 0.78, 0.92), 0) * 0.62 + SHELL_DEEP * 0.52
    for share, color in SHELL:
        lit = shell & (inside < 1.5 + SHELL_REACH * share * ragged)
        colors[lit] = np.array(color) if share < 0.5 else colors[lit] * 0.35 + np.array(color) * 0.65
    line = ~shell & (ndimage.distance_transform_edt(~shell) < 3.2)
    colors[line] = SHELL_INK
    save(colors, (shell | line).astype(float), "plank_iced")


def save(colors, alpha, name):
    pixels = np.dstack([np.clip(colors, 0, 255), alpha * 255]).round().astype(np.uint8)
    Image.fromarray(pixels, "RGBA").save(PICTURES / f"{name}.png")
    print(name)


def main():
    chosen = sys.argv[1:]
    if not chosen or "plank_iced" in chosen:
        freeze_plank()
    for source, target, reach in FREEZING:
        if not chosen or target in chosen:
            freeze(source, target, reach)


if __name__ == "__main__":
    main()
