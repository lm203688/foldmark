#!/usr/bin/env python3
"""Render the Foldmark 1024x1024 app icon with Pillow.

Motif: one strip of paper folded twice, so three layers sit in a slightly
staggered stack. Every layer's hole ends up on the same centre line, and one
vermilion thread runs straight through the stack. Two colours plus ink, so the
mark still reads at 60 px.
"""
import os

from PIL import Image, ImageDraw, ImageFilter

S = 2048
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "icon.png")

PAPER = (244, 235, 221)
PAPER_LIGHT = (255, 249, 239)
CREASE = (201, 185, 163)
INK = (28, 36, 48)
VERMILION = (214, 75, 50)


def lerp(a, b, k):
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


def main():
    img = Image.new("RGBA", (S, S), PAPER + (255,))
    d = ImageDraw.Draw(img)

    # paper grain
    for y in range(0, S, 4):
        k = abs(y - S / 2) / (S / 2)
        d.line([(0, y), (S, y)], fill=lerp(PAPER, (236, 226, 210), 0.5 * k) + (255,), width=1)

    bands = [
        (286, 1110, 1734, 1432),
        (330, 838, 1778, 1160),
        (286, 566, 1734, 888),
    ]

    for i, (x0, y0, x1, y1) in enumerate(bands):
        lift = 1.0 - i * 0.08
        sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh)
        sd.rounded_rectangle([x0 + 10, y0 + 18, x1 - 10, y1 + 18], radius=22, fill=(64, 46, 30, 70))
        sh = sh.filter(ImageFilter.GaussianBlur(20))
        img = Image.alpha_composite(img, sh)
        d = ImageDraw.Draw(img)

        fill = lerp((245, 235, 221), PAPER_LIGHT, lift)
        d.rounded_rectangle([x0, y0, x1, y1], radius=22, fill=fill, outline=CREASE, width=6)

    cx = 1024
    hole_y = [1270, 998, 726]
    hole_r = 88

    # thread through the stack: one continuous vermilion line, knots at both ends
    d.line([(cx, 380), (cx, 1630)], fill=VERMILION, width=34)
    for ky in (380, 1630):
        d.ellipse([cx - 34, ky - 34, cx + 34, ky + 34], fill=VERMILION)

    # holes: ink rim on each layer, thread showing inside
    for hy in hole_y:
        d.ellipse([cx - hole_r, hy - hole_r, cx + hole_r, hy + hole_r], fill=PAPER_LIGHT, outline=INK, width=14)
        d.line([(cx, hy - hole_r - 6), (cx, hy + hole_r + 6)], fill=VERMILION, width=34)
        d.ellipse([cx - hole_r, hy - hole_r, cx + hole_r, hy + hole_r], outline=INK, width=14)

    # faint crease marks so the strip still reads as folded paper
    for x in (470, 1584):
        d.line([(x, 586), (x, 866)], fill=(231, 219, 201), width=8)
        d.line([(x, 1128), (x, 1412)], fill=(231, 219, 201), width=8)

    # vignette
    vig = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    for r in range(5):
        inset = 80 + r * 80
        vd.rectangle([inset, inset, S - inset, S - inset], outline=(150, 124, 96, 8), width=80)
    vig = vig.filter(ImageFilter.GaussianBlur(70))
    img = Image.alpha_composite(img, vig)

    out = img.convert("RGB").resize((1024, 1024), Image.LANCZOS)
    out.save(OUT)
    print("wrote", os.path.normpath(OUT), out.size)


if __name__ == "__main__":
    main()