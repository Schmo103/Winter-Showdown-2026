"""Paints the parts of the fight display that are not drawn: the blade of ice that is stamina, and the
steel and skin of the small figures.

    python ui/tools/paint_hud.py
"""
import numpy as np
from PIL import Image, ImageDraw

from forge import FINER, INK, STEEL, Canvas, make_noise, outline, pick, shade

SHOWN = 2 * FINER
ICE = [(22, 62, 108), (36, 104, 156), (64, 156, 206), (112, 204, 240), (186, 238, 253), (250, 255, 255)]
SKIN = [(70, 40, 34), (112, 70, 54), (150, 100, 74), (184, 132, 98), (212, 166, 126), (236, 200, 160)]
DARK_STEEL = [tuple(round(part * 0.62) for part in color) for color in STEEL]
BAR = (248, 22)
FIGURE = (46, 82)


def cut(size, points):
    page = Image.new("L", (size[0] * SHOWN, size[1] * SHOWN))
    ImageDraw.Draw(page).polygon([(x * SHOWN, y * SHOWN) for x, y in points], fill=255)
    return np.asarray(page) > 0


def paint_stamina():
    # Both run out of the picture on the left, where they are cut to the length that is needed.
    case = cut(BAR, [(-4, 3), (229, 3), (244, 10.5), (229, 18), (-4, 18)])
    ice = cut(BAR, [(-4, 5.4), (228, 5.4), (238.5, 10.5), (228, 15.6), (-4, 15.6)])
    blotches = make_noise(case.shape, 30 * FINER)
    canvas = Canvas(BAR[0] * 2, BAR[1] * 2)
    canvas.put(INK, outline(case, 3.2))
    canvas.put(shade(case, 5 * FINER, DARK_STEEL, blotches)[0], case)
    canvas.put(INK, outline(ice, 1.4))
    canvas.put((25, 26, 38), ice)
    rows = np.arange(case.shape[0])[:, None] / SHOWN
    canvas.put((15, 15, 24), ice & (rows < 8))
    canvas.save("stamina_case")
    canvas = Canvas(BAR[0] * 2, BAR[1] * 2)
    streaks = make_noise(case.shape, 40 * FINER, 2 * FINER, 58)
    tone = np.where(rows < 10.2, 0.72, 0.4) + streaks * 0.12 + blotches * 0.07
    tone = tone + np.clip(1 - np.abs(rows - 9.6) / 0.9, 0, 1) * 0.3
    canvas.put(pick(ICE, np.clip(tone, 0, 0.999)), ice)
    canvas.save("stamina_ice")


def paint_figure():
    """Two plates of material, that [BodyFigure] cuts the parts of the body out of."""
    whole = np.ones((FIGURE[1] * SHOWN, FIGURE[0] * SHOWN), bool)
    streaks = make_noise(whole.shape, 40 * FINER, 1.7 * FINER, 58)
    for name, colors, strength in (("figure_steel", STEEL, 0.16), ("figure_skin", SKIN, 0.1)):
        canvas = Canvas(FIGURE[0] * 2, FIGURE[1] * 2)
        tone = 0.6 + streaks * strength + make_noise(whole.shape, 22 * FINER) * 0.08
        canvas.put(pick(colors, np.clip(tone, 0, 0.999)), whole)
        canvas.save(name)


if __name__ == "__main__":
    paint_stamina()
    paint_figure()
