"""Paints the magic of the finishers into combat/finishers/pictures/, with the rough ink and the few flat tones of
paint_effects.py, in the dull colors of the maps. Run it from the project folder:
python3 combat/tools/paint_finishers.py

What is solid (the bell, the wolf, the ice) is drawn in the fighters' ink instead, see bake_props.gd."""
import numpy as np

import paint_effects as paint
from paint_effects import GRAY, INK, Sheet, arc, lump, spikes

paint.OUT = "combat/finishers/pictures/"
SMOKE = ((94, 88, 102), (52, 48, 61), (28, 25, 35))
DUST = ((204, 207, 208), (146, 152, 161), (88, 92, 106))
FIRE = ((250, 212, 138), (212, 118, 46), (138, 48, 28))
SOUL = ((198, 230, 204), (92, 160, 134), (36, 78, 76))
STORM = ((238, 243, 242), (146, 180, 205), (62, 84, 126))
FROST = ((232, 240, 238), (140, 180, 197), (60, 90, 118))


def size(pixels):
    paint.SIZE = pixels
    paint.FULL = pixels * paint.SHARP


def paint_bolt():
    """Lengths of lightning that are laid end to end. All of them cross both edges at the same height."""
    size(192)
    frames = []
    for index in range(5):
        frame = Sheet(200 + index)
        rng = np.random.default_rng(10 + index)
        bends = [(-110, 0.0), (-88, 0.0)]
        at = -88 + rng.uniform(14, 26)
        side = 1 if index % 2 else -1
        while at < 66:
            bends.append((at, side * rng.uniform(7, 24)))
            side = -side
            at += rng.uniform(13, 38)
        bends += [(88, 0.0), (110, 0.0)]
        half = [6.0] + [rng.uniform(3.2, 9.0) for _ in bends[2:]] + [6.0]
        half[1] = half[-2] = 6.0
        upper = [(x + 2, y - w) for (x, y), w in zip(bends, half)]
        lower = [(x - 2, y + w) for (x, y), w in zip(bends, half)]
        shapes = [upper + lower[::-1]]
        for x, y in bends[2:-2]:
            if rng.random() < 0.55:
                way = np.sign(y) or 1
                out = rng.uniform(18, 40)
                run = rng.uniform(8, 30)
                shapes.append([(x - 7, y - way * 3), (x + run * 0.5, y + way * out * 0.42), (x + run * 0.35, y + way * out * 0.5),
                               (x + run, y + way * out), (x + run * 0.62, y + way * out * 0.36), (x + 8, y - way * 3)])
        frame.lay(shapes, STORM, ink=6.0, rough=1.5, shade=0.05)
        frames.append(frame)
    paint.strip("bolt", frames)


def paint_burst():
    """Where lightning strikes."""
    size(192)
    frames = []
    for index, (long, thick, hollow) in enumerate([(66, 14, 0), (84, 11, 14), (86, 6, 40)]):
        frame = Sheet(215 + index)
        rng = np.random.default_rng(44)
        shapes = spikes(rng, 15, long, long * 0.5, thick, 0.3, None, hollow)
        if hollow == 0:
            shapes.append(lump(rng, 26))
        frame.lay(shapes, STORM, ink=5.0, rough=1.6, shade=0.2)
        frames.append(frame)
    paint.strip("burst", frames)


def paint_stroke():
    """One stroke of a dry brush, thick in the middle, that fades from its start. Gray."""
    size(192)
    frames = []
    for index, (start, thick, dry) in enumerate([(-92, 1.0, 0.0), (-70, 0.86, 0.3), (-26, 0.62, 0.5), (24, 0.4, 0.62)]):
        frame = Sheet(230 + index)
        share = np.linspace(0, 1, 12)
        along = start + (92 - start) * share
        wide = np.sin(np.pi * share ** 0.8) ** 0.8 * 15 * thick
        rng = np.random.default_rng(6)
        upper = [(x, -w + rng.uniform(-1, 1)) for x, w in zip(along, wide)]
        lower = [(x, w * 0.8 + rng.uniform(-1, 1)) for x, w in zip(along, wide)]
        frame.lay([upper + lower[::-1]], GRAY, ink=4.0, rough=1.8, shade=0.3, dry=dry)
        frames.append(frame)
    paint.strip("stroke", frames)


def paint_puff(name, tones, seed):
    """A cloud that is torn into shreds."""
    size(128)
    frames = []
    for index, (out, big, dry) in enumerate([(8, 17, 0.0), (19, 19, 0.0), (28, 15, 0.12), (37, 9.5, 0.3), (43, 5.5, 0.42)]):
        frame = Sheet(seed + index)
        rng = np.random.default_rng(seed)
        clouds = []
        for angle in np.linspace(0, 2 * np.pi, 7, endpoint=False):
            at = np.array([np.cos(angle), np.sin(angle) * 0.8]) * out + np.array([0, -index * 2.0])
            clouds.append([at + point for point in lump(rng, big * rng.uniform(0.7, 1.2))])
        if index < 2:
            clouds.append(lump(rng, out + 7))
        if index < 3:
            frame.lay(clouds, tones, ink=3.6, rough=2.4, shade=0.42, dry=dry)
        else:
            for cloud in clouds:
                frame.lay([cloud], tones, ink=3.0, rough=2.0, shade=0.42, dry=dry)
        frames.append(frame)
    paint.strip(name, frames)


def paint_flame(name, tones):
    """A tongue of fire that stands on the lower edge, torn at the top. Its drawings can go round."""
    size(128)
    frames = []
    for index in range(6):
        frame = Sheet(300 + index)
        turn = index * 2 * np.pi / 6
        sway = np.sin(turn) * 8
        high = [1.0, 1.1, 0.94, 1.12, 0.9, 1.04][index]
        body = [(0, 56), (-20, 46), (-29, 24), (-24, 6), (-30 + sway * 0.4, -10), (-18 + sway * 0.5, -6), (-22 + sway, -36 * high),
                (-8 + sway * 0.6, -18), (sway * 1.5, -60 * high), (7 + sway * 0.6, -22), (21 + sway * 1.2, -42 * high),
                (17 + sway * 0.4, -10), (31 + sway * 0.3, -14), (24, 8), (28, 28), (16, 48)]
        frame.lay([body], (tones[1], tones[1], tones[2]), ink=4.4, rough=2.4, shade=0.3)
        heart = [(0, 48), (-13, 36), (-12, 16), (-5 + sway * 0.3, 8), (sway * 0.7, -24 * high), (6 + sway * 0.3, 6), (13, 18), (13, 36)]
        frame.lay([heart], (tones[0],) * 3, ink=0.01, rough=2.0, shade=0.0)
        # A few sparks that have come loose.
        rng = np.random.default_rng(60 + index)
        for _ in range(3):
            at = np.array([rng.uniform(-24, 24) + sway, rng.uniform(-58, -34)])
            frame.lay([[at + (0, -5), at + (2.4, 0), at + (0, 4), at + (-2.4, 0)]], (tones[0],) * 3, ink=2.0, rough=0.6)
        frames.append(frame)
    paint.strip(name, frames)


def paint_orb():
    """A ball of frost with thorns that crawl around it."""
    size(128)
    frames = []
    for index in range(3):
        frame = Sheet(320 + index)
        rng = np.random.default_rng(70 + index)
        shapes = spikes(rng, 14, 56, 32, 8, index * 0.3, None, 0)
        frame.lay(shapes + [lump(rng, 27, 12)], FROST, ink=4.6, rough=1.6, shade=0.35)
        frame.lay([arc(18, 6, 0.4 + index, 2.6 + index)], (FROST[2],) * 3, ink=0.01, rough=1.0, shade=0.0)
        frames.append(frame)
    paint.strip("orb", frames)


def paint_muzzle():
    """What a pistol spits out to the right. It starts at the left edge."""
    size(192)
    frames = []
    for index, (long, thick) in enumerate([(120, 26), (176, 30), (150, 15)]):
        frame = Sheet(330 + index)
        rng = np.random.default_rng(80 + index)
        upper, lower = [(-92, -4)], [(-92, 4)]
        for step in range(1, 6):
            x = -92 + long * step / 6
            wide = thick * np.sin(np.pi * min(step / 5.2, 1.0)) ** 0.7 + 2
            upper += [(x, -wide * 0.62), (x + 15, -wide * rng.uniform(1.0, 1.5))]
            lower += [(x, wide * 0.62), (x + 15, wide * rng.uniform(1.0, 1.5))]
        frame.lay([upper + [(-92 + long, 0)] + lower[::-1]], FIRE, ink=5.0, rough=2.2, shade=0.15)
        frames.append(frame)
    paint.strip("muzzle", frames)


if __name__ == "__main__":
    paint_bolt()
    paint_burst()
    paint_stroke()
    for number, (name, tones) in enumerate(
        {"smoke": SMOKE, "dust": DUST, "soul_puff": SOUL, "storm_puff": STORM, "fire_puff": FIRE, "frost_puff": FROST}.items()
    ):
        paint_puff(name, tones, 240 + number * 10)
    paint_flame("flame", FIRE)
    paint_flame("soul_flame", SOUL)
    paint_orb()
    paint_muzzle()
