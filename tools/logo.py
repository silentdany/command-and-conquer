#!/usr/bin/env python3
"""Draws our logo: the wheel, its top part lit, a call going out.

The same drawing as src/app/icon.svg on the website (scripts/make-icon.mjs),
on a dark ground: the icon of the list of add-ons.

    python3 tools/logo.py                          the logo of the add-on
    python3 tools/logo.py docs/curseforge/logo.png the square one CurseForge asks for
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

STORE = sys.argv[1] if len(sys.argv) > 1 else None
SIZE, FINE = (400, 4) if STORE else (64, 16)  # pixels of the image, and how much finer it is drawn
SHARE = 0.8 if STORE else 0.88  # of the image taken by the wheel
OUTER, INNER, GAP = 31, 11, 5  # in a box of 64, as on the website
GOLD = ((0, "#ffdf8a"), (1, "#d49a32"))
DARK = ((0, "#5f5447"), (1, "#5f5447"))
GROUND = ((0, "#241c14"), (1, "#0b0a09"))

side = SIZE * FINE


def rgb(color):
    return [int(color[i:i + 2], 16) for i in (1, 3, 5)]


def shade(stops, top, bottom):
    """A sheet of the whole image, its colours going from top to bottom."""
    column = Image.new("RGB", (1, side))
    for y in range(side):
        part = min(1, max(0, (y - top) / (bottom - top)))
        column.putpixel((0, y), tuple(round(p + (q - p) * part) for p, q in zip(rgb(stops[0][1]), rgb(stops[1][1]))))
    return column.resize((side, side))


def place(radius, angle):
    scale = side * SHARE / 64
    return side / 2 + radius * math.cos(angle) * scale, side / 2 - radius * math.sin(angle) * scale


def sector(index):
    """One of the five parts. The gap between two of them keeps the same width."""
    middle, half = math.radians(90 - 72 * index), math.radians(36)
    edge = lambda radius: half - math.asin(GAP / 2 / radius)
    arc = lambda radius, way: [place(radius, middle + way * edge(radius) * (step / 60 - 1)) for step in range(121)]
    return arc(OUTER, 1) + arc(INNER, -1)


image = shade(GROUND, 0, side)
tops = [y for _, y in sector(0)]
for index in range(5):
    mask = Image.new("L", (side, side))
    ImageDraw.Draw(mask).polygon(sector(index), fill=255)
    image.paste(shade(GOLD, min(tops), max(tops)) if index == 0 else shade(DARK, 0, side), (0, 0), mask)
image = image.resize((SIZE, SIZE), Image.LANCZOS)
if STORE:
    image.save(STORE, optimize=True)
else:
    image.convert("RGBA").save(Path(__file__).parent.parent / "CommandAndConquer/Media/Logo.tga")  # not compressed: what the game reads best
