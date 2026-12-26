"""Paints the night that some finishers bring, for map/red_moon:

    python map/tools/paint_red_moon.py

It is the valley of the main menu under a red moon, as on the pictures of the itch.io page. Four pictures
come out, which red_moon.gdshader lays over each other: the sky with its stars, the moon, clouds that repeat
sideways, and the land.

Needs numpy, scipy and pillow. Takes about a minute.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "ui" / "tools"))
import paint_menu_scene as menu  # noqa: E402
from paint_menu_scene import blend, brushed, dice, ease, fbm, flat_steps, ramp  # noqa: E402

TEXTURES = ROOT / "map" / "red_moon" / "textures"
# Pixels of the pictures for each pixel of SCREEN.
SCALE = 2
SCREEN = (960, 540)
# Where the moon stands and how large it is. red_moon.gdshader has the same place, as a share of the screen.
MOON = (480, 140)
MOON_RADIUS = 92
MOON_TONES = [(.30, .045, .10), (.44, .075, .135), (.58, .12, .17), (.71, .19, .22), (.83, .33, .32), (.93, .56, .50)]
# How wide the clouds are laid over their start, so that they repeat.
SEAM = 420

menu.SCREEN, menu.FOCUS, menu.HORIZON = SCREEN, 720, 352
menu.SHADED_SNOW = [(.10, .12, .25), (.14, .17, .32), (.21, .25, .42), (.34, .35, .53), (.60, .45, .57), (.86, .66, .70)]
menu.ROCK = [(.045, .05, .11), (.065, .07, .15), (.11, .105, .20), (.19, .155, .26), (.36, .23, .32), (.55, .34, .40)]
menu.AIR = [(.17, .18, .33), (.42, .25, .38)]
menu.MIST = (58, 50, 84)
ICE = np.array((.60, .52, .66))


def save(name, color, cover=None):
    parts = color if cover is None else np.dstack([color, cover])
    Image.fromarray((np.clip(parts, 0, 1) * 255 + 0.5).astype(np.uint8)).save(TEXTURES / f"{name}.png")


def paint_sky(rng):
    height, width = (side * SCALE for side in reversed(SCREEN))
    y, x = np.mgrid[0:height, 0:width].astype(np.float32)
    streaks = brushed((height, width), rng)
    down = np.clip(y / (menu.HORIZON * SCALE), 0, 1) + (fbm(y.shape, (200, 500), rng, 4) - 0.5) * 0.2
    down = flat_steps(np.clip(down, 0, 1), 16, streaks * 0.7, 0.65)
    colors = [(.055, .065, .15), (.10, .11, .24), (.21, .17, .34), (.38, .23, .38), (.56, .31, .40)]
    sky = ramp(down, [0, 0.35, 0.65, 0.85, 1], colors)
    far = np.hypot(x - MOON[0] * SCALE, y - MOON[1] * SCALE) / (MOON_RADIUS * SCALE)
    halo = np.exp(-np.maximum(far - 1, 0) * 1.15)
    sky = blend(sky, (.66, .20, .28), flat_steps(np.clip(halo, 0, 1), 9, streaks * 0.8, 0.65) * 0.62)
    for _ in range(width * height // 6000):
        column, row = rng.integers(4, width - 4), int(rng.random() ** 1.4 * menu.HORIZON * SCALE * 0.7) + 3
        if sky[row, column].sum() < 0.75:
            bright = rng.random()
            sky[row, column] += (0.35 + 0.4 * bright) * np.array((.85, .9, 1))
            if bright > 0.7:
                for i, j in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                    sky[row + i, column + j] += 0.22
    return sky


def paint_moon(rng):
    """Flat tones, darker seas, and more light on the upper right."""
    side = MOON_RADIUS * SCALE * 2 + 8
    y, x = (np.mgrid[0:side, 0:side].astype(np.float32) - side / 2) / (MOON_RADIUS * SCALE)
    far = np.hypot(x, y) + (fbm(x.shape, (14, 14), rng, 3) - 0.5) * 0.012
    size = MOON_RADIUS * SCALE
    seas = fbm(x.shape, (size * 0.42, size * 0.55), rng, 5, 0.55)
    seas += (fbm(x.shape, (size * 0.09, size * 0.12), rng, 4, 0.6) - 0.5) * 0.45
    tone = 0.66 + (x * 0.55 - y * 0.65) * 0.26 - np.clip((0.57 - seas) * 3.4, 0, 0.5)
    tone += brushed(x.shape, rng) * 0.10 - np.clip(far - 0.72, 0, 1) * 0.35
    color = np.array(MOON_TONES)[np.clip(tone * 6, 0, 5).astype(int)]
    return color, np.clip((1 - far) * size / 1.6, 0, 1)


def paint_clouds(rng):
    """Torn clouds that the moon lights from behind. They are brightest at their thin edges."""
    width, height = SCREEN[0] * SCALE, int(menu.HORIZON * SCALE)
    full = (height, width + SEAM)
    y, x = np.mgrid[0:height, 0 : width + SEAM].astype(np.float32)
    bend_y, bend_x = ((fbm(full, (70, 160), rng, 4) - 0.5) * most for most in (70, 140))
    cloud = fbm(full, (62, 330), rng, 7, 0.52)
    cloud = ndimage.map_coordinates(cloud, [y + bend_y, x + bend_x], order=1, mode="reflect")
    part = ease(0, 1, x[:, :SEAM] / SEAM)
    cloud[:, :SEAM] = cloud[:, :SEAM] * part + cloud[:, width:] * (1 - part)
    cloud, y = cloud[:, :width], y[:, :width]
    streaks = brushed((height, width), rng)
    thick = cloud - 0.53 - (1 - np.clip((height - y) / 160, 0, 1)) * 0.3
    slope_y, _ = np.gradient(ndimage.gaussian_filter(thick, 3, mode=("nearest", "wrap")))
    light = np.clip(0.34 - slope_y * 55 + (0.08 - thick) * 1.9 + streaks * 0.18, 0, 1)
    colors = [(.08, .085, .18), (.17, .14, .28), (.42, .20, .32), (.80, .42, .45)]
    return ramp(np.round(light * 5) / 5, [0, 0.35, 0.7, 1], colors), flat_steps(np.clip(thick / 0.05, 0, 1), 4, streaks * 0.6, 0.6) * 0.93


def paint_land():
    land = menu.raise_mountains()
    land.look(SCALE, 0.42)
    picture = np.clip(menu.plant_forest(menu.paint_mountains(land), land, dice(12)), 0, 1)
    ice = land.shown & (land.ph < 0.004)
    lake = np.clip(menu.freeze_lake(picture, land, dice(13)) * ICE, 0, 1)
    picture = np.where(ice[..., None], lake, picture)
    # Fighters have to stand out in front of the lower part.
    low = np.linspace(0, 1, len(picture))[:, None, None]
    picture = picture * (1 - ease(0.45, 1, low) * 0.5) * (1 - ease(0.45, 0.75, picture) * 0.2)
    cover = ndimage.gaussian_filter(land.shown.astype(np.float32), 0.6)
    # No dark or bright rim where the edge is half see-through.
    nearest = ndimage.distance_transform_edt(~land.shown, return_distances=False, return_indices=True)
    return picture[tuple(nearest)], cover


if __name__ == "__main__":
    TEXTURES.mkdir(parents=True, exist_ok=True)
    save("sky", paint_sky(dice(4)))
    save("moon", *paint_moon(dice(9)))
    save("clouds", *paint_clouds(dice(6)))
    save("land", *paint_land())
