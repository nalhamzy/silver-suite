"""Play icon (512x512) and feature graphic (1024x500) for Silver Suite.

    python tools/play_graphics.py
Writes store/icon-512.png and store/feature-graphic.png. No price or "free" wording.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FONTS = Path(r"C:/dev/flutter/bin/cache/artifacts/material_fonts")
TOP, BOTTOM = (0x1B, 0x4F, 0x9C), (0x0A, 0x16, 0x2E)

icon = Image.open(ROOT / "assets/icon/icon.png").convert("RGBA").resize((512, 512), Image.LANCZOS)
icon.save(ROOT / "store/icon-512.png")

W, H = 1024, 500
fg = Image.new("RGB", (W, H))
d = ImageDraw.Draw(fg)
for y in range(H):
    t = y / (H - 1)
    d.line([(0, y), (W, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
ic = Image.open(ROOT / "assets/icon/icon.png").convert("RGBA").resize((280, 280), Image.LANCZOS)
mask = Image.new("L", ic.size, 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, 279, 279], radius=62, fill=255)
fg.paste(ic, (70, 110), Image.composite(ic.split()[3], mask, mask))
big = ImageFont.truetype(str(FONTS / "roboto-black.ttf"), 76)
mid = ImageFont.truetype(str(FONTS / "roboto-bold.ttf"), 36)
d.text((395, 135), "Silver Suite", font=big, fill="white")
for i, line in enumerate(["Pill reminders, SOS and", "one-tap family calls"]):
    d.text((398, 245 + i * 48), line, font=mid, fill=(0xDC, 0xE7, 0xF7))
fg.save(ROOT / "store/feature-graphic.png")
print("wrote store/icon-512.png and store/feature-graphic.png")
