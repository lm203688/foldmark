#!/usr/bin/env python3
"""Compose App Store frames for Foldmark.

Usage: make_store_shots.py <raw-shots-dir> <out-dir>

Raw captures are 360x640. Outputs eight iPhone 6.9" frames (1320x2868) in the
game's own paper palette: warm paper ground, ink type, vermilion accent, and the
capture inside a thin ink bezel. No gradients, no glow, no fake UI — the shot is
the product.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_BOLD = os.path.join(ROOT, "assets", "fonts", "DejaVuSans-Bold.ttf")
FONT_SERIF = os.path.join(ROOT, "assets", "fonts", "DejaVuSerif.ttf")
FONT_SANS = os.path.join(ROOT, "assets", "fonts", "DejaVuSans.ttf")

PAPER = (244, 235, 221)
PAPER_LIGHT = (255, 249, 239)
PAPER_EDGE = (228, 214, 195)
CREASE = (201, 185, 163)
INK = (28, 36, 48)
MUTED = (108, 100, 88)
VERMILION = (214, 75, 50)
INDIGO = (53, 92, 125)

W, H = 1320, 2868

FRAMES = [
    ("01_menu.png", "A FOLDING PUZZLE · ONE RULE", "NO GUESSING.\nJUST PAPER.", VERMILION),
    ("04_level01.png", "TAP A CREASE TO FOLD", "SHORT SIDE\nOVER SHORT SIDE.", INDIGO),
    ("07_solved.png", "EVERY HOLE MUST AGREE", "ALIGN. THREAD.\nFOLDED.", VERMILION),
    ("05_hint.png", "HINTS NAME A SAFE MOVE", "NEVER A GUESS.\nALWAYS A PROOF.", INDIGO),
    ("06_long_strip_mid.png", "STRIPS UP TO 14 PANELS", "THE LONG\nFOLD.", VERMILION),
    ("08_longest_solved.png", "90 LETTERS · 6 CHAPTERS", "FROM FOUR PANELS\nTO FOURTEEN.", INDIGO),
    ("09_daily_solved.png", "DAILY FOLD · SAME STRIP FOR ALL", "ONE STRIP.\nONE DAY.", VERMILION),
    ("10_menu_progress.png", "UNDO IS ALWAYS FREE", "NO TIMERS.\nNO ADS. NO IAP.", INDIGO),
]

FOOTER = "PREMIUM  ·  PLAYS OFFLINE  ·  NO ADS  ·  NO ACCOUNTS"


def font(path, size):
    return ImageFont.truetype(path, size)


def paper_ground():
    img = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(img)
    # fibre grain: horizontal lines, denser toward the edges
    for y in range(0, H, 4):
        k = min(1.0, abs(y - H / 2) / (H / 2))
        c = (int(244 - 8 * k), int(235 - 9 * k), int(221 - 10 * k))
        d.line([(0, y), (W, y)], fill=c, width=1)
    # faint deckle edge top and bottom
    d.rectangle([0, 0, W, 6], fill=PAPER_EDGE)
    d.rectangle([0, H - 6, W, H], fill=PAPER_EDGE)
    return img


def wrap(draw, text, fnt, max_w):
    out = []
    for line in text.split("\n"):
        if not line:
            out.append("")
            continue
        words = line.split(" ")
        cur = ""
        for wd in words:
            test = (cur + " " + wd).strip()
            if draw.textlength(test, font=fnt) <= max_w or not cur:
                cur = test
            else:
                out.append(cur)
                cur = wd
        if cur:
            out.append(cur)
    return out


def compose(shot_path, kicker, headline, accent, out_path):
    img = paper_ground()
    d = ImageDraw.Draw(img, "RGBA")

    f_kick = font(FONT_BOLD, 34)
    f_head = font(FONT_SERIF, 116)
    f_foot = font(FONT_SANS, 30)

    margin = 96
    cx = W // 2

    # kicker with hairline rules either side
    ky = 150
    kw = d.textlength(kicker, font=f_kick)
    d.text(((W - kw) / 2, ky), kicker, font=f_kick, fill=accent)
    rule = max(0, (W - kw) / 2 - margin - 40)
    for side in (-1, 1):
        x0 = cx + side * (kw / 2 + 40)
        d.line([x0, ky + 22, x0 + side * rule, ky + 22], fill=accent + (150,), width=2)

    # headline
    lines = wrap(d, headline, f_head, W - margin * 2)
    y = 240
    for i, line in enumerate(lines):
        lw = d.textlength(line, font=f_head)
        d.text(((W - lw) / 2, y), line, font=f_head, fill=INK if i == 0 else accent)
        y += 128

    # a small folded-paper crease mark under the headline
    dy = y + 34
    d.line([cx - 120, dy, cx + 120, dy], fill=CREASE, width=3)
    for px in (cx - 132, cx + 132):
        d.polygon([(px, dy - 8), (px + 8, dy), (px, dy + 8), (px - 8, dy)], fill=VERMILION)

    # the capture, inside a thin ink bezel with a real shadow
    shot = Image.open(shot_path).convert("RGB")
    sw, sh = 980, 1742
    shot = shot.resize((sw, sh), Image.LANCZOS)
    x = (W - sw) // 2
    sy = dy + 120
    bezel = 12

    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [x - bezel + 10, sy + 26, x + sw + bezel + 10, sy + sh + bezel + 26],
        radius=44, fill=(70, 52, 34, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(26))
    img = Image.alpha_composite(img.convert("RGBA"), shadow).convert("RGB")
    d = ImageDraw.Draw(img, "RGBA")

    d.rounded_rectangle([x - bezel, sy - bezel, x + sw + bezel, sy + sh + bezel],
                        radius=44, fill=INK)
    img.paste(shot, (x, sy))
    d = ImageDraw.Draw(img, "RGBA")

    # footer
    fy = H - 150
    d.line([margin, fy - 46, W - margin, fy - 46], fill=CREASE, width=2)
    fw = d.textlength(FOOTER, font=f_foot)
    d.text(((W - fw) / 2, fy), FOOTER, font=f_foot, fill=MUTED)

    img.save(out_path, optimize=True)
    return out_path


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        raise SystemExit(2)
    shots_dir, out_dir = sys.argv[1], sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    made = 0
    for i, (name, kicker, headline, accent) in enumerate(FRAMES, start=1):
        src = os.path.join(shots_dir, name)
        if not os.path.exists(src):
            raise SystemExit("missing capture: " + src)
        out = os.path.join(out_dir, "iphone-%02d.png" % i)
        compose(src, kicker, headline, accent, out)
        made += 1
        print("wrote", out)
    print("frames:", made)


if __name__ == "__main__":
    main()