#!/usr/bin/env python3
"""Draw the Rescue Linux wallpaper (needs Pillow and DejaVu fonts). Output path is the first argument."""
import sys, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 2560, 1440
img = Image.new("RGB", (W, H))
px = img.load()
# Diagonal gradient: deep navy to dark teal.
for y in range(H):
    for x in range(0, W):
        t = (x / W) * 0.55 + (y / H) * 0.45
        px[x, y] = (int(10 + 6 * t), int(16 + 34 * t), int(30 + 40 * t))
# Faint grid.
grid = Image.new("RGBA", (W, H), (0, 0, 0, 0)); g = ImageDraw.Draw(grid)
for x in range(0, W, 80): g.line([(x, 0), (x, H)], fill=(120, 200, 255, 10))
for y in range(0, H, 80): g.line([(0, y), (W, y)], fill=(120, 200, 255, 10))
img = Image.alpha_composite(img.convert("RGBA"), grid)
# Glowing ring (a "lifebuoy") behind the title.
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0)); gd = ImageDraw.Draw(glow)
cx, cy, r = int(W * 0.36), int(H * 0.56), 120
gd.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(0, 200, 170, 150), width=22)
for a in range(4):
    ang = math.radians(45 + 90 * a)
    x0, y0 = cx + (r - 11) * math.cos(ang), cy + (r - 11) * math.sin(ang)
    gd.line([(x0 - 14 * math.cos(ang + math.pi / 2), y0 - 14 * math.sin(ang + math.pi / 2)),
             (x0 + 14 * math.cos(ang + math.pi / 2), y0 + 14 * math.sin(ang + math.pi / 2))], fill=(240, 90, 60, 200), width=24)
img = Image.alpha_composite(img, glow.filter(ImageFilter.GaussianBlur(18)))
img = Image.alpha_composite(img, glow)
d = ImageDraw.Draw(img)
bold = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
reg = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
f1, f2, f3 = ImageFont.truetype(bold, 150), ImageFont.truetype(reg, 46), ImageFont.truetype(reg, 30)
tx = cx + r + 60
d.text((tx, cy - 110), "RESCUE LINUX", font=f1, fill=(235, 245, 250, 255))
d.text((tx + 6, cy + 60), "Scan  ·  Repair  ·  Recover  —  Windows and Linux", font=f2, fill=(0, 210, 180, 255))
d.text((tx + 6, cy + 140), "Rescue Toolkit: double-click it on the left    Self-test: send the report for fixes", font=f3, fill=(150, 175, 190, 255))
img.convert("RGB").save(sys.argv[1], optimize=True)
