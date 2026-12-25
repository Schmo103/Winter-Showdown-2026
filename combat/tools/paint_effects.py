"""Paints the marks that a fight leaves in the air, into combat/effects/: thick rough ink around few flat tones, like
the maps and the menus. Run it from the project folder: python3 combat/tools/paint_effects.py

A strip holds the frames of one effect side by side, each SIZE pixels wide. What is painted gray gets its color in the
game. Everything is made of rough shapes: a mask, its distance to the edge, and noise that eats into that."""
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, zoom

OUT = "combat/effects/"
SIZE = 192
SHARP = 3  # painted this much bigger
FULL = SIZE * SHARP
INK = (13, 11, 16)
BONE = ((240, 226, 190), (205, 164, 92), (112, 78, 46))
FROST = ((245, 252, 255), (150, 214, 240), (52, 92, 132))
GARNET = ((246, 214, 200), (190, 40, 58), (92, 16, 30))
GOLD = ((255, 240, 190), (240, 200, 90), (170, 122, 48))
GRAY = ((255, 255, 255), (214, 214, 214), (128, 128, 128))


INK_BLACK = (8, 8, 13, 255)
POINTER_GOLD = (244, 208, 74, 255)
POINTER_LIGHT = (255, 250, 232, 255)
POINTER_STEEL = (240, 243, 248, 255)
POINTER_SHADE = (166, 178, 198, 255)

def noise(rng, grain, stretch=1.0):
    """Clouds from -1 to 1, GRAIN pixels big, drawn out sideways STRETCH times."""
    rough = rng.standard_normal((FULL, FULL))
    cloud = gaussian_filter(rough, (grain * SHARP, grain * SHARP * stretch), mode="wrap")
    return cloud / np.abs(cloud).max()


class Sheet:
    """One frame. Shapes are given in pixels from the middle of it."""

    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)
        self.color = np.zeros((FULL, FULL, 3), np.uint8)
        self.alpha = np.zeros((FULL, FULL), bool)
        self.fine = noise(self.rng, 1.1)
        self.wide = noise(self.rng, 4.5)
        self.brush = noise(self.rng, 1.2, 7.0)

    def lay(self, shapes, tones, ink=5.0, rough=2.2, shade=0.42, dry=0.0):
        """Inks SHAPES as one piece and fills it with TONES: light in the middle, then color, then shade below."""
        picture = Image.new("L", (FULL, FULL))
        draw = ImageDraw.Draw(picture)
        for shape in shapes:
            draw.polygon([tuple((np.array(p) + SIZE / 2) * SHARP) for p in shape], fill=255)
        mask = np.array(picture) > 0
        if not mask.any():
            return
        far = distance_transform_edt(mask) - distance_transform_edt(~mask)
        far = far / SHARP + self.fine * rough + self.wide * rough * 1.4
        if dry > 0.0:
            far = np.where(self.brush > 1.0 - dry, -99.0, far)
        whole = far > -ink * 0.55
        inside = far > ink * 0.45
        deep = distance_transform_edt(inside) / SHARP
        most = max(deep.max(), 0.01)
        height = np.linspace(-1, 1, FULL)[:, None]
        low = height * 1.1 + self.wide * 1.1 + self.brush * 0.5 > 1.0 - shade * 1.6
        self.color[whole] = INK
        self.color[inside] = tones[1]
        self.color[inside & low] = tones[2]
        self.color[inside & (deep > most * 0.42 + self.fine * 2.0) & ~low] = tones[0]
        self.alpha |= whole

    def drops(self, tones, count, near, far, size, way=None, spread=np.pi):
        """Throws drops off the middle, drawn out the way they fly."""
        for _ in range(count):
            angle = self.rng.uniform(-spread, spread) + (way or 0.0)
            out = self.rng.uniform(near, far)
            big = size * self.rng.uniform(0.35, 1.0)
            along = np.array([np.cos(angle), np.sin(angle)])
            side = np.array([-along[1], along[0]])
            at = along * out
            shape = [at + along * big * 2.2, at + side * big * 0.7, at - along * big, at - side * big * 0.7]
            self.lay([shape], tones, ink=2.2, rough=0.8)

    def done(self):
        cover = Image.fromarray((self.alpha * 255).astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS)
        # Clear pixels keep the color of the ink, so that no light rim shows at the edges.
        color = np.where(self.alpha[..., None], self.color, np.array(INK, np.uint8))
        picture = Image.fromarray(color.astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS).convert("RGBA")
        picture.putalpha(cover)
        return picture


def spikes(rng, count, long, short, thick, turn=0.0, reach=None, hollow=0.0):
    """Uneven thorns around the middle. REACH says for each direction how much longer they get."""
    shapes = []
    for index in range(count):
        angle = turn + (index + rng.uniform(-0.28, 0.28)) * 2 * np.pi / count
        length = rng.uniform(0.78, 1.1) * (long if index % 2 == 0 else short)
        if reach is not None:
            length *= reach(angle)
        along = np.array([np.cos(angle), np.sin(angle)])
        side = np.array([-along[1], along[0]])
        wide = thick * rng.uniform(0.7, 1.2)
        root = along * hollow
        bend = side * rng.uniform(-0.09, 0.09) * length
        shapes.append([
            root + side * wide, root + along * (length - hollow) * 0.45 + side * wide * 0.62 + bend,
            along * length, root + along * (length - hollow) * 0.4 - side * wide * 0.55 + bend, root - side * wide,
        ])
    return shapes


def lump(rng, size, corners=9):
    angles = np.sort(rng.uniform(0, 2 * np.pi, corners))
    return [np.array([np.cos(a), np.sin(a)]) * size * rng.uniform(0.75, 1.15) for a in angles]


def arc(radius, thick, start, end, taper=True, middle=(0.0, 0.0), steps=18):
    outer, inner = [], []
    for step in range(steps + 1):
        share = step / steps
        angle = start + (end - start) * share
        half = thick * 0.5 * ((np.sin(np.pi * share) ** 0.6) if taper else 1.0)
        along = np.array([np.cos(angle), np.sin(angle)])
        outer.append(np.array(middle) + along * (radius + half))
        inner.append(np.array(middle) + along * (radius - half))
    return outer + inner[::-1]


def strip(name, frames):
    whole = Image.new("RGBA", (SIZE * len(frames), SIZE))
    for index, frame in enumerate(frames):
        whole.paste(frame.done(), (index * SIZE, 0))
    whole.save(OUT + name + ".png")


def paint_hit():
    """A wound torn open to the right, where the blow goes."""
    frames = []
    ahead = lambda angle: 0.62 + 0.5 * max(np.cos(angle), -0.3)
    for index, (long, thick, hollow) in enumerate([(52, 15, 0), (72, 13, 4), (78, 8, 26), (82, 4.5, 46)]):
        frame = Sheet(40 + index)
        rng = np.random.default_rng(7)
        shapes = spikes(rng, 11, long, long * 0.55, thick, 0.2, ahead, hollow)
        if hollow < 10:
            shapes.append(lump(rng, thick * 1.35))
        frame.lay(shapes, GARNET, ink=5.5 if index < 3 else 4.0, shade=0.3)
        if index > 0:
            frame.drops(GARNET, 5 + index * 2, 30 + index * 12, 52 + index * 12, 5.0, 0.0, 1.2)
        frames.append(frame)
    strip("hit", frames)


def paint_block():
    """A slab of old brass that stands against the blow, then cracks and drops apart. It bulges to the right."""
    frames = []
    for index, apart in enumerate([0.0, 0.0, 5.0, 13.0]):
        frame = Sheet(60 + index)
        rng = np.random.default_rng(11)
        cuts = [-1.12, -0.62, -0.18, 0.3, 0.72, 1.12]
        pieces = []
        for part, (start, end) in enumerate(zip(cuts, cuts[1:])):
            gap = 0.0 if index == 0 else 0.03 + index * 0.028
            middle = (start + end) * 0.5
            push = np.array([np.cos(middle), np.sin(middle)]) * apart * rng.uniform(0.5, 1.4)
            push[1] += apart * 0.5
            thick = [17, 27, 32, 27, 17][part] * [0.95, 1.08, 0.86, 0.55][index]
            pieces.append(arc(66, thick, start + gap, end - gap, False, np.array([-42.0, 0.0]) + push))
        if index == 0:
            frame.lay(pieces, BONE, ink=6.5, rough=2.4, shade=0.4)
        else:
            for piece in pieces:
                frame.lay([piece], BONE, ink=5.5 - index * 0.6, rough=2.2, shade=0.4)
            frame.drops(BONE, 5 + index * 2, 44 + index * 8, 60 + index * 9, 4.5, 0.0, 1.0)
        frames.append(frame)
    strip("block", frames)


def paint_parry():
    """A star of ice that bursts into long splinters."""
    frames = []
    for index, (long, thick, hollow) in enumerate([(56, 15, 0), (80, 13, 0), (83, 9, 24), (84, 6, 44), (85, 3.5, 60)]):
        frame = Sheet(80 + index)
        rng = np.random.default_rng(23)
        cross = lambda angle: 1.0 + 0.08 * np.cos(2 * angle)
        shapes = spikes(rng, 14, long, long * 0.58, thick, 0.1, cross, hollow)
        if hollow == 0:
            frame.lay(shapes + [lump(rng, thick * 1.6)], FROST, ink=6.0, rough=1.5, shade=0.22)
        else:
            for shape in shapes:
                frame.lay([shape], FROST, ink=4.4 - index * 0.5, rough=1.2, shade=0.25)
        if 0 < index < 4:
            cuts = np.random.default_rng(5).uniform(0.0, 0.5, 7)
            ring = 38 + index * 14
            for part in range(7):
                start = part * 2 * np.pi / 7 + cuts[part] * 0.5
                frame.lay([arc(ring, 9 - index * 1.8, start, start + 0.62)], FROST, ink=3.4, rough=1.4)
        frames.append(frame)
    strip("parry", frames)


def paint_finish():
    """The last blow of a full combo: two torn strokes across each other and everything they throw up."""
    frames = []
    for index, (long, thick, hollow) in enumerate([(60, 19, 0), (80, 18, 0), (83, 13, 20), (85, 8, 42), (85, 4, 58)]):
        frame = Sheet(100 + index)
        rng = np.random.default_rng(31)
        slant = lambda angle: 0.5 + 0.62 * abs(np.cos(2 * (angle - 0.62))) ** 2.5
        back = spikes(rng, 15, long, long * 0.8, thick * 0.9, 0.0, lambda a: 0.86, hollow)
        frame.lay(back, (INK, INK, INK), ink=6.0, rough=3.0)
        front = spikes(rng, 16, long, long * 0.72, thick * 0.8, 0.62, slant, hollow)
        if hollow == 0:
            front.append(lump(rng, thick * 1.5))
        frame.lay(front, GARNET, ink=5.0, rough=2.0, shade=0.26)
        if index > 0:
            frame.drops(GARNET, 8 + index * 2, 48 + index * 8, 66 + index * 7, 5.5)
        frames.append(frame)
    strip("finish", frames)


def paint_ring():
    """A ring drawn with one dry stroke of a brush, thinner in every frame. Gray."""
    frames = []
    for index, (radius, thick, dry) in enumerate([(44, 24, 0.0), (66, 18, 0.0), (80, 12, 0.35), (87, 7, 0.55)]):
        frame = Sheet(120 + index)
        frame.lay([arc(radius, thick, 0.5, 0.5 + np.pi * 1.93, steps=60)], GRAY, ink=5.0, rough=2.4, dry=dry)
        frames.append(frame)
    strip("ring", frames)


def paint_splinter():
    """One of the splinters of ice that count down how long someone is open. It points up."""
    frame = Sheet(140)
    frame.lay([[(-6, 74), (-27, 16), (-15, -40), (5, -78), (22, -30), (24, 22), (8, 70)]], FROST, 11, 3.2, 0.35)
    strip("splinter", [frame])


def paint_bar():
    """A stroke of a brush, for what a block covers. Gray."""
    frame = Sheet(150)
    shape = [(-84, 6), (-70, -13), (-20, -17), (40, -14), (78, -9), (87, 2), (74, 13), (20, 17), (-40, 14), (-76, 14)]
    frame.lay([shape], GRAY, ink=7.0, rough=3.0, shade=0.2)
    strip("bar", [frame])


def paint_aim():
    """Where a blow will land: in reach, too far away, and a claw that shows from where a heavy one comes. Gray."""
    near, far, claw = Sheet(160), Sheet(161), Sheet(162)
    rng = np.random.default_rng(3)
    near.lay([arc(56, 25, 0.9, 0.9 + np.pi * 2, False, steps=40)], GRAY, ink=11.0, rough=2.6, shade=0.25)
    near.lay([lump(rng, 27, 12)], (GRAY[0],) * 3, ink=10.0, rough=2.0)
    for part in range(4):
        start = part * np.pi / 2 + 0.3
        far.lay([arc(60, 22, start, start + 0.98, False)], GRAY, ink=10.0, rough=2.6, shade=0.25)
    claw.lay([[(-62, -46), (-20, -30), (0, -34), (24, -31), (60, -48), (22, 20), (2, 60), (-20, 18)]], GRAY, 12, 3.0, 0.3)
    strip("aim", [near, far, claw])


def paint_cursors():
    """What the mouse looks like: an arrow in the menus, and with a free mouse in a fight a dot when a blow would
    reach and only a ring when it would not. They are 32 pixels wide, so they have clean edges instead of
    painted ones, which would only look like a blob."""
    much = 16

    def save(name, draw):
        big = Image.new("RGBA", (32 * much, 32 * much))
        draw(ImageDraw.Draw(big))
        big.resize((32, 32), Image.LANCZOS).save("ui/%s.png" % name)

    def ball(pen, radius, color):
        pen.ellipse([(16 - radius) * much, (16 - radius) * much, (16 + radius) * much, (16 + radius) * much], color)

    def dot(pen):
        for radius, color in (9.5, INK_BLACK), (7.2, POINTER_GOLD), (3.0, POINTER_LIGHT):
            ball(pen, radius, color)

    def ring(pen):
        for radius, color in (11.5, INK_BLACK), (9.4, POINTER_GOLD), (6.6, INK_BLACK), (4.6, (0, 0, 0, 0)):
            ball(pen, radius, color)

    def arrow(pen):
        shape = [(4, 3), (4, 25), (9.4, 20.2), (13, 28.4), (17.2, 26.5), (13.7, 18.6), (20.8, 18.2)]
        shape = [(x * much, y * much) for x, y in shape]
        pen.line(shape + shape[:2], INK_BLACK, 4 * much, "curve")
        for x, y in shape:
            pen.ellipse([x - 2 * much, y - 2 * much, x + 2 * much, y + 2 * much], INK_BLACK)
        pen.polygon(shape, POINTER_STEEL)
        # The side away from the light.
        pen.polygon([shape[0], shape[6], shape[5], shape[4], (11.2 * much, 19.4 * much)], POINTER_SHADE)

    save("cursor_dot", dot)
    save("cursor_far", ring)
    save("pointer", arrow)


if __name__ == "__main__":
    for paint in (
        paint_hit, paint_block, paint_parry, paint_finish, paint_ring, paint_splinter, paint_bar, paint_aim, paint_cursors
    ):
        paint()
