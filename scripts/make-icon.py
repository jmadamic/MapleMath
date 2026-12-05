"""Draws the 1024px app icon: maple-red tile with cream "1+2" sums. Run: python3 scripts/make-icon.py"""
from PIL import Image, ImageDraw, ImageFont
import os

S = 1024
RED, CREAM, AMBER = (179, 38, 30), (251, 246, 236), (242, 176, 76)
img = Image.new("RGB", (S, S), RED)
d = ImageDraw.Draw(img)

font_path = "/System/Library/Fonts/SFNSRounded.ttf"
def font(size, weight=800):
    f = ImageFont.truetype(font_path, size)
    try:
        f.set_variation_by_axes([weight])
    except Exception:
        pass
    return f

# Big multiplication sign, top-left-ish; plus and minus orbiting.
big = font(880, 900)
d.text((S * 0.44, S * 0.46), "×", font=big, fill=CREAM, anchor="mm")
small = font(400, 900)
d.text((S * 0.80, S * 0.19), "+", font=small, fill=AMBER, anchor="mm")
d.text((S * 0.79, S * 0.79), "−", font=small, fill=AMBER, anchor="mm")

out = os.path.join(os.path.dirname(__file__), "..", "MapleMath", "Assets.xcassets", "AppIcon.appiconset", "AppIcon.png")
img.save(out)
print("wrote", os.path.abspath(out))
