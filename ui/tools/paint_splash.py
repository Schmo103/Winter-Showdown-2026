"""Puts together what shows while the game starts: the logo over a sword that is red to its tip.

    python ui/tools/paint_splash.py

In a browser web/loading.html shows the same with a sword that fills up, so that one goes over into the other. Both
have the same places, which are given for a screen of 1920 by 1080. Needs pillow.
"""
from pathlib import Path

from PIL import Image

PICTURES = Path(__file__).resolve().parents[1] / "pictures"
LOADING = Path(__file__).resolve().parents[2] / "web" / "loading"
MIDDLE = 960
LOGO_TOP = 205
LOGO_WIDTH = 640
SWORD = (640, 730)
SWORD_WIDTH = 640
# Where the blade starts beside the hilt, as in HealthBlade, in pixels of its pictures.
BLADE = (104, 12)

splash = Image.open(LOADING / "background.webp").convert("RGBA")
logo = Image.open(LOADING / "logo.webp").convert("RGBA")
logo = logo.resize((LOGO_WIDTH, round(logo.height * LOGO_WIDTH / logo.width)), Image.LANCZOS)
splash.alpha_composite(logo, (MIDDLE - LOGO_WIDTH // 2, LOGO_TOP))
hilt = Image.open(PICTURES / "hilt.png").convert("RGBA")
blade = Image.open(PICTURES / "blade_blood.png").convert("RGBA")
sword = Image.new("RGBA", (BLADE[0] + blade.width, hilt.height))
sword.alpha_composite(blade, BLADE)
sword.alpha_composite(hilt)
sword = sword.resize((SWORD_WIDTH, round(sword.height * SWORD_WIDTH / sword.width)), Image.LANCZOS)
splash.alpha_composite(sword, SWORD)
splash.convert("RGB").save(PICTURES / "splash.png", optimize=True)
