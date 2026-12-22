#!/usr/bin/env python3
"""Draw the images of the GRUB boot menu theme (needs Pillow and DejaVu fonts).

Writes into the folder given as the first argument (linux/config/grub-theme):
  background.png   charcoal with a faint dark-green tint, like the desktop wallpaper
  logo.png         the lifebuoy ring and "RESCUE LINUX"
  select_*.png     the green highlight bar behind the chosen entry (9-slice: corners, edges, centre)
  menu_*.png       the dark panel behind the menu (9-slice)
GRUB reads only plain 8-bit RGB/RGBA PNGs, so every image is saved as RGB or RGBA without a palette.
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
GREEN = (119, 169, 91)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def save(img, name):
    img.save(os.path.join(out, name), optimize=False)


# Background: same gradient as the wallpaper, no text (the menu goes on top).
W, H = 1920, 1080
bg = Image.new("RGB", (W, H))
px = bg.load()
for y in range(H):
    for x in range(W):
        t = (x / W) * 0.55 + (y / H) * 0.45
        px[x, y] = (int(26 + 4 * t), int(29 + 14 * t), int(35 + 2 * t))
save(bg, "background.png")

# Logo: ring + name, on transparent.
LW, LH = 680, 120
logo = Image.new("RGBA", (LW, LH), (0, 0, 0, 0))
ring = Image.new("RGBA", (LW, LH), (0, 0, 0, 0))
d = ImageDraw.Draw(ring)
cx, cy, r = 60, 60, 40
d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=GREEN + (255,), width=12)
for a in range(4):
    ang = math.radians(45 + 90 * a)
    x0, y0 = cx + (r - 6) * math.cos(ang), cy + (r - 6) * math.sin(ang)
    dx, dy = 6 * math.cos(ang + math.pi / 2), 6 * math.sin(ang + math.pi / 2)
    d.line([(x0 - dx, y0 - dy), (x0 + dx, y0 + dy)], fill=(230, 234, 238, 230), width=13)
logo = Image.alpha_composite(logo, ring.filter(ImageFilter.GaussianBlur(6)))
logo = Image.alpha_composite(logo, ring)
d = ImageDraw.Draw(logo)
d.text((128, 22), "RESCUE LINUX", font=ImageFont.truetype(BOLD, 64), fill=(232, 236, 241, 255))
save(logo, "logo.png")


def nine_slice(prefix, fill, radius, edge=None):
    """GRUB's styled box: prefix_{nw,n,ne,w,c,e,sw,s,se}.png, corners radius x radius."""
    size = radius * 2 + 1
    box = Image.new("RGBA", (size * 4, size * 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(box)
    d.rounded_rectangle([0, 0, size * 4 - 1, size * 4 - 1], radius=radius * 4, fill=fill,
                        outline=edge, width=4 if edge else 0)
    box = box.resize((size, size), Image.LANCZOS)  # drawn 4x larger, then shrunk: smooth corners
    r = radius
    parts = {"nw": (0, 0, r, r), "n": (r, 0, r + 1, r), "ne": (r + 1, 0, size, r),
             "w": (0, r, r, r + 1), "c": (r, r, r + 1, r + 1), "e": (r + 1, r, size, r + 1),
             "sw": (0, r + 1, r, size), "s": (r, r + 1, r + 1, size), "se": (r + 1, r + 1, size, size)}
    for k, b in parts.items():
        save(box.crop(b), f"{prefix}_{k}.png")


nine_slice("select", (74, 110, 60, 255), 6)                          # green highlight bar
nine_slice("menu", (36, 40, 48, 215), 12, edge=(60, 66, 78, 255))    # dark panel, thin border
