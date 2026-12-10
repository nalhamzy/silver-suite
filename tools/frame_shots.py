"""Frames the raw widget-test renders with a caption for the stores.

    flutter test test/render/store_shots.dart --run-skipped --update-goldens
    python tools/frame_shots.py

Raw 1290x2796 renders (store/screenshots/raw) become Google Play 1080x2400
(store/screenshots/android) and App Store 6.7" 1290x2796 (store/screenshots/ios67).
Captions never name a price or say "free", "trial" or "no subscription" (Apple 2.3.7).
"""
import os
import shutil
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
RAWDIR = ROOT / 'store' / 'screenshots' / 'raw'

# Store order (docs/store/APP_STORE.md "Screenshot captions").
SHOTS = [
    ('01_home', '01_home', 'The senior phone kit for Mom & Dad'),
    ('02_pills', '02_pills', 'Pill reminders that ring on time'),
    ('03_contacts', '03_contacts', 'Call family with one big tap'),
    ('04_sos', '04_sos', 'SOS: call for help, text your family'),
    ('05_magnifier', '05_magnifier', 'Read labels with your camera'),
    ('06_tools', '06_more', 'Flashlight, notes and a big calculator'),
    ('07_dark', '07_dark', 'Big text, dark mode, calm screens'),
    ('08_private', '08_private', 'Private: no account, no cloud'),
]
# Theme colours (lib/core/constants/theme.dart): blue 1864C0, ink 101623.
TOP, BOTTOM = (0x1B, 0x4F, 0x9C), (0x0A, 0x16, 0x2E)
WHITE = (0xFF, 0xFF, 0xFF)


def font_path():
    roots = [os.environ.get('FLUTTER_ROOT')]
    exe = shutil.which('flutter')
    if exe:
        roots.append(str(Path(exe).resolve().parent.parent))
    roots.append('C:/dev/flutter')
    for r in roots:
        if r:
            p = Path(r) / 'bin/cache/artifacts/material_fonts/roboto-black.ttf'
            if p.exists():
                return str(p)
    return 'C:/Windows/Fonts/arialbd.ttf'


def wrap(d, text, font, maxw):
    """One line if it fits, else two lines split to be as even as possible."""
    if d.textlength(text, font=font) <= maxw:
        return [text]
    words = text.split(' ')
    best = None
    for i in range(1, len(words)):
        l1, l2 = ' '.join(words[:i]), ' '.join(words[i:])
        m = max(d.textlength(l1, font=font), d.textlength(l2, font=font))
        if best is None or m < best[0]:
            best = (m, [l1, l2])
    return best[1]


def frame(raw, text, size, width=0.80):
    W, H = size
    out = Image.new('RGB', size)
    d = ImageDraw.Draw(out)
    for yy in range(H):
        t = yy / (H - 1)
        d.line([(0, yy), (W, yy)], fill=tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    f = ImageFont.truetype(font_path(), int(W * 0.082))
    lines = wrap(d, text, f, W * 0.88)
    line_h = int(f.size * 1.18)
    y = int(H * 0.05)
    for line in lines:
        w = d.textlength(line, font=f)
        d.text(((W - w) / 2, y), line, font=f, fill=WHITE)
        y += line_h
    top = y + int(H * 0.035)
    shot_w = int(W * width)
    shot_h = int(raw.height * shot_w / raw.width)
    shot = raw.resize((shot_w, shot_h), Image.LANCZOS)
    if top + shot_h > H:  # Taller than the space left: crop the bottom edge.
        shot = shot.crop((0, 0, shot_w, H - top))
    r = int(W * 0.05)
    mask = Image.new('L', shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, shot.width, shot.height + r * 3], r, fill=255)
    pad = max(6, int(W * 0.010))
    d.rounded_rectangle([(W - shot_w) / 2 - pad, top - pad, (W + shot_w) / 2 + pad, top + shot.height + pad + r * 3],
                        r + pad, fill=(0x06, 0x0F, 0x1F), outline=WHITE, width=max(3, W // 360))
    out.paste(shot, ((W - shot_w) // 2, top), mask)
    return out


def main():
    for name, rawname, text in SHOTS:
        raw = Image.open(RAWDIR / f'{rawname}.png').convert('RGB')
        for folder, size in (('android', (1080, 2400)), ('ios67', (1290, 2796))):
            p = ROOT / 'store' / 'screenshots' / folder
            p.mkdir(parents=True, exist_ok=True)
            frame(raw, text, size).save(p / f'{name}.png')
    print('framed', len(SHOTS), 'shots x 2 sizes')


if __name__ == '__main__':
    main()
