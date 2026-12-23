"""What the painted pictures of the interface have in common: metal and ice with flat tones, hatching
and ink lines, lit from the upper right like the fighters. Needs numpy, scipy and pillow.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

PICTURES = Path(__file__).resolve().parent.parent / "pictures"
# Painted this much bigger than it is saved, which is again twice as big as it is shown.
FINER = 2
LIGHT = np.array([0.62, -0.78])
INK = (13, 11, 16)

# From dark to light.
STEEL = [(28, 32, 48), (54, 64, 88), (92, 108, 136), (142, 162, 188), (196, 214, 230), (240, 247, 252)]
GARNET = [(28, 8, 18), (62, 13, 30), (102, 22, 41), (142, 36, 53), (184, 68, 78), (232, 160, 160)]
ICE = [(22, 62, 108), (36, 104, 156), (64, 156, 206), (112, 204, 240), (186, 238, 253), (250, 255, 255)]
SNOW = [(116, 136, 176), (176, 194, 222), (226, 236, 247), (255, 255, 255)]

dice = np.random.default_rng(5)


def make_noise(shape, across, down=None, angle=0.0):
    """Noise from -1 to 1 with blobs of the given size, turned by `angle` degrees."""
    down = down or across
    big = int(np.hypot(*shape)) + 8 if angle else 0
    raw = dice.random((big, big) if angle else shape)
    raw = ndimage.gaussian_filter(raw, (down / 2.5, across / 2.5), mode="wrap")
    if angle:
        raw = ndimage.rotate(raw, angle, reshape=False, order=1, mode="wrap")
        top, left = (big - shape[0]) // 2, (big - shape[1]) // 2
        raw = raw[top : top + shape[0], left : left + shape[1]]
    low, high = np.percentile(raw, [1, 99])
    return np.clip((raw - low) / (high - low), 0, 1) * 2 - 1


def measure(mask):
    return ndimage.distance_transform_edt(mask) - ndimage.distance_transform_edt(~mask)


def find_facets(mask, bevel):
    """Returns how much light falls on each spot, from about -1 to 1, and how deep inside it is."""
    depth = ndimage.distance_transform_edt(mask)
    height = np.minimum(depth, bevel)
    height = ndimage.gaussian_filter(height, 1.6 * FINER)
    down, across = np.gradient(height)
    # Across a letter the slope is 1, on the flat top it is 0.
    return -(across * LIGHT[0] + down * LIGHT[1]), depth


def pick(colors, tone):
    steps = np.clip((tone * len(colors)).astype(int), 0, len(colors) - 1)
    return np.array(colors, float)[steps]


def shade(mask, bevel, colors, noise):
    light, depth = find_facets(mask, bevel)
    tone = 0.47 + light * 0.42
    hatching = make_noise(mask.shape, 46 * FINER, 1.7 * FINER, 58)
    tone += hatching * 0.1 + noise * 0.1
    tone += np.clip(1 - depth / (3.2 * FINER), 0, 1) * np.sign(light) * 0.16
    return pick(colors, np.clip(tone, 0, 0.999)), tone, depth


def outline(mask, width):
    return ndimage.distance_transform_edt(~mask) <= width * FINER


class Canvas:
    """A picture that is painted in layers, finer than it is saved."""

    def __init__(self, width, height):
        self.size = (width, height)
        self.colors = np.zeros((height * FINER, width * FINER, 3))
        self.alpha = np.zeros(self.colors.shape[:2])

    def put(self, colors, where):
        where = where.astype(float)
        over = where + self.alpha * (1 - where)
        part = np.divide(where, over, out=np.zeros_like(where), where=over > 0)[..., None]
        self.colors = np.broadcast_to(colors, self.colors.shape) * part + self.colors * (1 - part)
        self.alpha = over


    def save(self, name):
        """Shrinks it with the colors weighed by how solid they are, so that no dark edge appears."""
        width, height = self.size
        weighed = np.dstack([self.colors * self.alpha[..., None], self.alpha * 255])
        small = weighed.reshape(height, FINER, width, FINER, 4).mean((1, 3))
        small[..., :3] /= np.maximum(small[..., 3:] / 255, 1e-3)
        picture = Image.fromarray(np.clip(small, 0, 255).round().astype(np.uint8), "RGBA")
        picture.save(PICTURES / f"{name}.png")
        print(name, picture.size)
