"""The icon of the game: the first letter of the title in front of the sky of the main menu.

python ui/tools/paint_icon.py        writes icon.png
"""
from pathlib import Path

from PIL import Image, ImageFilter

PICTURES = Path(__file__).parents[1] / "pictures"
SIZE = 512
LETTER = (24, 32, 165, 418)  # In title.png, up to the next letter.
LETTER_HEIGHT = 440
SKY = (850, 40, 800)  # Left, top and side in menu_valley.png.

left, top, side = SKY
part = (left, top, left + side, top + side)
icon = Image.open(PICTURES / "menu_sky.jpg").convert("RGBA")
valley = Image.open(PICTURES / "menu_valley.png").convert("RGBA")
icon = icon.resize(valley.size, Image.LANCZOS)
icon.alpha_composite(valley)
icon = icon.crop(part).resize((SIZE, SIZE), Image.LANCZOS)
letter = Image.open(PICTURES / "title.png").convert("RGBA").crop(LETTER)
letter = letter.resize((round(letter.width * LETTER_HEIGHT / letter.height), LETTER_HEIGHT), Image.LANCZOS)
place = ((SIZE - letter.width) // 2, (SIZE - LETTER_HEIGHT) // 2)
# The next letter covers some of the black line around it, so it gets a new one.
shape = Image.new("L", icon.size)
shape.paste(letter.getchannel("A").point(lambda alpha: 255 if alpha > 200 else 0), place)
shape = shape.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(1))
icon.paste((13, 11, 16), mask=shape)
icon.alpha_composite(letter, place)
icon.convert("RGB").save(Path(__file__).parents[2] / "icon.png")
