#!/usr/bin/env python3
"""Draw the Rescue Linux wallpaper (needs Pillow and DejaVu fonts). Output path is the first argument."""
import sys, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 2560, 1440
img = Image.new("RGB", (W, H))
px = img.load()
# Diagonal gradient: charcoal (Arc-Dark) with a faint dark-green tint towards the lower right.
for y in range(H):
    for x in range(0, W):
        t = (x / W) * 0.55 + (y / H) * 0.45
        px[x, y] = (int(28 + 4 * t), int(31 + 14 * t), int(37 + 2 * t))
# Faint grid.
grid = Image.new("RGBA", (W, H), (0, 0, 0, 0)); g = ImageDraw.Draw(grid)
for x in range(0, W, 80): g.line([(x, 0), (x, H)], fill=(150, 200, 140, 7))
for y in range(0, H, 80): g.line([(0, y), (W, y)], fill=(150, 200, 140, 7))
img = Image.alpha_composite(img.convert("RGBA"), grid)
# Glowing ring (a "lifebuoy") behind the title.
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0)); gd = ImageDraw.Draw(glow)
cx, cy, r = int(W * 0.36), int(H * 0.56), 120
gd.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(119, 169, 91, 150), width=22)
for a in range(4):
    ang = math.radians(45 + 90 * a)
    x0, y0 = cx + (r - 11) * math.cos(ang), cy + (r - 11) * math.sin(ang)
    gd.line([(x0 - 14 * math.cos(ang + math.pi / 2), y0 - 14 * math.sin(ang + math.pi / 2)),
             (x0 + 14 * math.cos(ang + math.pi / 2), y0 + 14 * math.sin(ang + math.pi / 2))], fill=(230, 234, 238, 170), width=24)
img = Image.alpha_composite(img, glow.filter(ImageFilter.GaussianBlur(18)))
img = Image.alpha_composite(img, glow)
d = ImageDraw.Draw(img)
bold = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
reg = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
f1, f2, f3 = ImageFont.truetype(bold, 150), ImageFont.truetype(reg, 46), ImageFont.truetype(reg, 30)
tx = cx + r + 60
d.text((tx, cy - 110), "RESCUE LINUX", font=f1, fill=(232, 236, 241, 255))
d.text((tx + 6, cy + 60), "Scan  ·  Repair  ·  Recover  —  Windows and Linux", font=f2, fill=(135, 177, 104, 255))
hint = "Open the Rescue Center (icon on the left)   ·   Stuck? Run the Self-test"
# xfdesktop zooms the picture to fill the screen: on a 16:10 screen the outer 128 px each side are cut off.
assert tx + 6 + d.textlength(hint, font=f3) < W - (W - H * 16 / 10) / 2 - 20, "hint line too long for 16:10"
d.text((tx + 6, cy + 140), hint, font=f3, fill=(150, 160, 170, 255))
img.convert("RGB").save(sys.argv[1], optimize=True)
