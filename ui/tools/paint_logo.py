"""Paints the icon of the game: the B of the title, blood that freezes from below, on two crossed swords.

    python ui/tools/paint_logo.py

It writes windows/icon.ico, which has nothing behind it, and icon.png with the mountain of the main menu behind it,
for browsers and the Home Screen of phones. The logo of the itch.io page is the same with flatter swords, which here
have to fit into a square. Needs numpy, scipy and pillow.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

import paint_title
from forge import FINER, GARNET, INK, PICTURES, STEEL, Canvas, make_noise, outline, shade
from paint_title import draw_cracks, set_word, sink, wear

GAME = Path(__file__).resolve().parents[2]
SWORD = Path(__file__).with_name("weapons") / "greatsword.png"
SIZE = (1100, 1100)
LETTER_WIDTH = 500
LETTER_HEIGHT = 860
TOP = 120
SWORD_LENGTH = 1300
SWORD_THICKER = 1.3
SWORD_ANGLE = 48
# How much of the letter is frozen.
FROZEN = 0.3
# Windows shows the smallest in lists and window titles, where swords would only be specks beside a tiny letter.
SIZES = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
WITHOUT_SWORDS = 20
PICTURE_SIZE = 512
PICTURE_SHARE = 0.9
SKY = (850, 40, 800)  # Left, top and side in menu_valley.png.


def lay_sword(flipped):
    """Returns the sword across the whole picture, as big as it is painted."""
    sword = Image.open(SWORD).convert("RGBA")
    sword = sword.crop(sword.getbbox())
    # Its longest direction, to lay it flat first.
    down, across = np.nonzero(np.asarray(sword)[..., 3] > 128)
    along = np.linalg.eigh(np.cov(across, down))[1][:, 1]
    along *= np.sign(along[0])
    sword = sword.rotate(np.degrees(np.arctan2(along[1], along[0])), Image.BICUBIC, expand=True)
    sword = sword.crop(sword.getbbox())
    thick = round(sword.height * SWORD_LENGTH / sword.width * SWORD_THICKER)
    sword = sword.resize((SWORD_LENGTH, thick), Image.LANCZOS).rotate(SWORD_ANGLE, Image.BICUBIC, expand=True)
    if flipped:
        sword = sword.transpose(Image.FLIP_LEFT_RIGHT)
    page = Image.new("RGBA", SIZE)
    page.paste(sword, ((SIZE[0] - sword.width) // 2, (SIZE[1] - sword.height) // 2 - 10), sword)
    return np.asarray(page.resize((SIZE[0] * FINER, SIZE[1] * FINER), Image.LANCZOS)).astype(float)


def paint_swords(canvas):
    for flipped in (True, False):
        sword = lay_sword(flipped)
        canvas.put(INK, outline(sword[..., 3] > 128, 9))
        # Brighter and colder than in the snow of the menu, with the leather still brown.
        colors = np.clip((sword[..., :3] / 255) ** 0.62 * 1.22, 0, 1)
        gray = colors.mean(-1, keepdims=True)
        leather = (sword[..., 0] - sword[..., 2] > 28)[..., None]
        steel = (gray + (colors - gray) * 0.4) * np.array((0.90, 0.98, 1.12))
        colors = np.where(leather, colors * np.array((0.80, 0.66, 0.62)), steel)
        canvas.put(np.clip(colors, 0, 1) * 255, sword[..., 3] / 255)


def paint_letter(canvas):
    paint_title.SIZE, paint_title.WIDTH = SIZE, LETTER_WIDTH
    letter = wear(set_word("B", TOP, LETTER_HEIGHT, 0))
    side = sink(letter, -14, 20)
    height = (TOP + LETTER_HEIGHT - np.arange(letter.shape[0])[:, None] / FINER) / LETTER_HEIGHT
    ragged = make_noise(letter.shape, 9 * FINER, 80 * FINER) * 0.10 + make_noise(letter.shape, 70 * FINER) * 0.06
    cold = FROZEN - height + ragged
    ice = cold > 0
    canvas.put(INK, ndimage.gaussian_filter(outline(side, 17).astype(float), 0.8 * FINER))
    brushed = make_noise(letter.shape, 90 * FINER, 3.4 * FINER, 58) > 0.35
    for where, dark, light in (
        (side & ~ice, (20, 6, 14), GARNET[1]),
        (side & ice, (30, 36, 56), (58, 70, 98)),
    ):
        canvas.put(dark, where)
        canvas.put(light, where & brushed)
    canvas.put(INK, outline(letter, 4))
    blotches = make_noise(letter.shape, 70 * FINER)
    canvas.put(shade(letter, 50 * FINER, GARNET, blotches)[0], letter)
    canvas.put((214, 232, 246), letter & (cold > -0.016))
    canvas.put(shade(letter, 50 * FINER, STEEL, blotches)[0], letter & ice)
    cracks = ndimage.binary_dilation(draw_cracks(letter, 9, 150), iterations=2) & letter
    edge = np.roll(cracks, (-2 * FINER, 3 * FINER), (0, 1)) & letter
    canvas.put(GARNET[-2], edge & ~ice)
    canvas.put(STEEL[-2], edge & ice)
    canvas.put(INK, cracks)


def finish(canvas):
    """Returns the picture in a square without empty edges."""
    colors = np.dstack([canvas.colors, canvas.alpha * 255]).clip(0, 255).round().astype(np.uint8)
    picture = Image.fromarray(colors, "RGBA")
    picture = picture.crop(picture.getchannel("A").point(lambda alpha: 255 if alpha > 8 else 0).getbbox())
    side = max(picture.size)
    square = Image.new("RGBA", (side, side))
    square.paste(picture, ((side - picture.width) // 2, (side - picture.height) // 2))
    return square


def paint_mountain():
    left, top, side = SKY
    valley = Image.open(PICTURES / "menu_valley.png").convert("RGBA")
    sky = Image.open(PICTURES / "menu_sky.jpg").convert("RGBA").resize(valley.size, Image.LANCZOS)
    sky.alpha_composite(valley)
    return sky.crop((left, top, left + side, top + side)).resize((PICTURE_SIZE, PICTURE_SIZE), Image.LANCZOS)


def main():
    letter, whole = Canvas(*SIZE), Canvas(*SIZE)
    paint_letter(letter)
    paint_swords(whole)
    whole.put(letter.colors, letter.alpha)
    letter, whole = finish(letter), finish(whole)
    icons = [
        (letter if size <= WITHOUT_SWORDS else whole).resize((size, size), Image.LANCZOS) for size in SIZES
    ]
    icons[-1].save(
        GAME / "windows" / "icon.ico", sizes=[(size, size) for size in SIZES], append_images=icons[:-1],
        bitmap_format="bmp",
    )
    side = round(PICTURE_SIZE * PICTURE_SHARE)
    picture = paint_mountain()
    picture.alpha_composite(whole.resize((side, side), Image.LANCZOS), ((PICTURE_SIZE - side) // 2,) * 2)
    picture.convert("RGB").save(GAME / "icon.png")


if __name__ == "__main__":
    main()
