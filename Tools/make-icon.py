#!/usr/bin/env python3
"""Draws the AMS Quick Mark app icon: flat calm light-green square, white hand-drawn arrow pointing into a box
(the two marks of the app). 24-point grid, one stroke weight, round line ends, no fill. 1024 x 1024 RGB, opaque (no alpha).
Writes Docs/icon-1024.png and every size of the asset catalog App/Resources/Assets.xcassets/AppIcon.appiconset."""
import math, os, json, random
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SS = 4
S = 1024 * SS
BLUE = (round(0.50 * 255), round(0.78 * 255), round(0.32 * 255))   # light green, the app's colour since 0.2
WHITE = (255, 255, 255)

def render(stroke):
    random.seed(11)
    img = Image.new("RGB", (S, S), BLUE)
    d = ImageDraw.Draw(img)
    scale = 700 * SS / 24
    ox, oy = S / 2 - 12.0 * scale, S / 2 - 12.0 * scale
    P = lambda x, y: (ox + x * scale, oy + y * scale)
    r = stroke * scale / 2
    step = 1.5 * SS

    def dab(pt):
        d.ellipse([pt[0] - r, pt[1] - r, pt[0] + r, pt[1] + r], fill=WHITE)

    def line(a, b):
        (ax, ay), (bx, by) = P(*a), P(*b)
        n = max(1, int(math.hypot(bx - ax, by - ay) / step))
        nx, ny = -(by - ay), (bx - ax)
        ln = math.hypot(nx, ny) or 1
        amp = 0.05 * scale * random.choice((-1, 1))
        for i in range(n + 1):
            t = i / n
            w = amp * math.sin(math.pi * t)
            dab((ax + (bx - ax) * t + nx / ln * w, ay + (by - ay) * t + ny / ln * w))

    line((3.0, 3.0), (16.0, 3.0))
    line((16.0, 3.0), (16.0, 10.5))
    line((16.0, 10.5), (3.0, 10.5))
    line((3.0, 10.5), (3.0, 3.0))
    line((21.0, 21.0), (13.5, 13.5))
    line((13.5, 13.5), (18.3, 15.2))
    line((13.5, 13.5), (15.2, 18.3))
    return img.resize((1024, 1024), Image.LANCZOS)

img = render(1.9)
heavy = render(2.5)
os.makedirs(os.path.join(ROOT, "Docs"), exist_ok=True)
img.save(os.path.join(ROOT, "Docs", "icon-1024.png"))
catalog = os.path.join(ROOT, "App", "Resources", "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(catalog, exist_ok=True)
images = []
for base in (16, 32, 128, 256, 512):
    for mult, suffix in ((1, ""), (2, "@2x")):
        px = base * mult
        name = f"icon_{base}x{base}{suffix}.png"
        (heavy if px <= 64 else img).resize((px, px), Image.LANCZOS).convert("RGB").save(os.path.join(catalog, name))
        images.append({"filename": name, "idiom": "mac", "scale": f"{mult}x", "size": f"{base}x{base}"})
with open(os.path.join(catalog, "Contents.json"), "w") as f:
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
print("ok", Image.open(os.path.join(ROOT, "Docs", "icon-1024.png")).mode)
