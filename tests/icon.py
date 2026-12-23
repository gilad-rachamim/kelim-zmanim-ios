# אייקון: שמש על קשת מעל האופק, טורקיז וחרדל. הרצה: python tests/icon.py
from PIL import Image, ImageDraw
import math
S = 2048
img = Image.new('RGB', (S, S))
d = ImageDraw.Draw(img)
for y in range(S):
    t = y / S
    d.line([(0, y), (S, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip((5, 62, 80), (22, 140, 146))))
cx, cy, r = 1024, 1440, 720
for k in range(0, 37):
    a = math.pi * k / 36
    x, y = cx + r * math.cos(a), cy - r * math.sin(a)
    d.ellipse((x - 20, y - 20, x + 20, y + 20), fill=(236, 248, 246))
d.rectangle((0, 1440, S, S), fill=(246, 241, 231))
a = math.pi * 0.63
x, y = cx + r * math.cos(a), cy - r * math.sin(a)
d.ellipse((x - 250, y - 250, x + 250, y + 250), fill=(255, 189, 56))
d.rounded_rectangle((540, 1570, 1508, 1640), radius=35, fill=(11, 102, 112))
d.rounded_rectangle((740, 1730, 1308, 1800), radius=35, fill=(11, 102, 112))
img.resize((1024, 1024), Image.LANCZOS).save('Assets.xcassets/AppIcon.appiconset/icon.png')
