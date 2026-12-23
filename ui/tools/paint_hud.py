"""Paints the parts of the fight display that are not drawn: the blade of ice that is stamina, the
steel and skin of the small figures, and the crystals of who is ready.

    python ui/tools/paint_hud.py
"""
import numpy as np
from PIL import Image, ImageDraw

from forge import FINER, ICE, INK, STEEL, Canvas, make_noise, outline, pick, shade

SHOWN = 2 * FINER
# Deeper in color than the ice of the stamina, and grayer, so that it stands behind a fighter.
CRYSTAL = [(24, 44, 72), (44, 84, 122), (82, 132, 168), (130, 180, 208), (190, 224, 240), (244, 251, 255)]
SKIN = [(56, 40, 42), (92, 68, 64), (126, 98, 88), (160, 128, 112), (190, 158, 138), (220, 194, 172)]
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


def paint_crystals():
    """Ice that grows out of the ground around a player who is ready."""
    size = (300, 190)
    canvas = Canvas(size[0] * 2, size[1] * 2)
    # Where each stands, how far it leans, how high and how wide it is. The last ones are in front.
    shards = [
        (46, -26, 128, 17), (254, 24, 134, 18), (78, -14, 168, 19), (222, 13, 160, 19),
        (22, -30, 84, 15), (278, 30, 90, 15), (102, -8, 92, 14), (198, 8, 88, 14),
        (60, -10, 66, 14), (240, 9, 62, 14), (38, -18, 44, 11), (262, 16, 46, 11), (88, 4, 36, 10),
        (212, -5, 34, 10),
    ]
    blotches = make_noise((size[1] * SHOWN, size[0] * SHOWN), 26 * FINER)
    streaks = make_noise(blotches.shape, 40 * FINER, 2 * FINER, 72)
    for x, lean, high, wide in shards:
        ground, tip = size[1], (x + lean, size[1] - high)
        shoulder = high * 0.72
        across = lean * 0.72
        left = (x + across - wide * 0.62, ground - shoulder)
        right = (x + across + wide * 0.62, ground - shoulder - high * 0.05)
        ridge = (x + across + wide * 0.1, ground - shoulder + high * 0.07)
        foot = (x + wide * 0.06, ground)
        whole = cut(size, [(x - wide * 0.5, ground), left, tip, right, (x + wide * 0.5, ground)])
        canvas.put(INK, outline(whole, 2.6))
        for points, light in (
            ([(x - wide * 0.5, ground), left, ridge, foot], 0.3),
            ([foot, ridge, right, (x + wide * 0.5, ground)], 0.62),
            ([left, tip, ridge], 0.5), ([ridge, tip, right], 0.88),
        ):
            face = cut(size, points)
            tone = light + streaks * 0.13 + blotches * 0.1
            canvas.put(pick(CRYSTAL, np.clip(tone, 0, 0.999)), face & whole)
        edge = whole & ~np.roll(whole, (2 * FINER, -2 * FINER), (0, 1))
        canvas.put(ICE[-1], edge)
    canvas.save("crystals")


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
    paint_crystals()
