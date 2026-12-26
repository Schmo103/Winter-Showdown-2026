"""Paints the round stone of the buttons on a phone or tablet.

    python ui/tools/paint_button.py        then paint_ui.py button_iced for the frozen one

Needs numpy, scipy and pillow.
"""
import numpy as np

from forge import FINER, INK, Canvas, make_noise, outline, shade

SIZE = 240
RADIUS = 107
# From dark to light, like the slabs and tiles.
STONE = [(15, 15, 21), (25, 26, 34), (35, 36, 47), (45, 47, 60), (68, 72, 88), (106, 112, 130)]
# Where a piece broke off: the angle in degrees, how wide and how deep.
CHIPS = [(24, 7, 5), (118, 9, 4), (201, 6, 6), (287, 8, 4), (330, 4, 3)]

canvas = Canvas(SIZE, SIZE)
down, across = np.mgrid[: SIZE * FINER, : SIZE * FINER] / FINER - SIZE / 2 + 0.25
angle = np.degrees(np.arctan2(down, across)) % 360
edge = RADIUS + make_noise(down.shape, 30 * FINER) * 1.6
for at, wide, deep in CHIPS:
    edge = edge - np.clip(1 - np.abs(angle - at) / wide, 0, 1) * deep
stone = np.hypot(across, down) < edge
colors, _, _ = shade(stone, 11 * FINER, STONE, make_noise(stone.shape, 20 * FINER) * 0.6)
canvas.put(np.array(INK, float), outline(stone, 2.6))
canvas.put(colors, stone)
canvas.save("button")
