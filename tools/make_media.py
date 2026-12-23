"""Build the wheel textures (TGA) for the add-on.

Usage, from the repo root:
    pip install pillow
    python3 tools/make_media.py textures   # everything
    python3 tools/make_media.py cancel     # cancel ring only
    python3 tools/make_media.py ring       # ring around the icons only

Writes CommandAndConquer/Media/:
    sector3_fill.tga, sector3_border.tga   one sector of a 3-part wheel, pointing up
    sector5_fill.tga, sector5_border.tga   one sector of a 5-part wheel (step 1, v0.8)
    sector6_fill.tga, sector6_border.tga   one sector of a 6-part wheel, pointing up
    center.tga                              center disc with its border
    cancel_ring.tga                         red cancel ring around the wheel (v0.9)
    icon_ring.tga                           ring around the wheel's icons (v0.11)
The icons are not here: they are the game's own (ns.ICONS in Data.lua).

Sector textures span the whole wheel (the wheel center is the texture
center) so the add-on rotates one texture per sector. Everything stays
inside the inscribed circle, so rotation never clips.
"""

import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "CommandAndConquer", "Media")

SIZE = 512          # final texture size
SS = 4              # supersampling
OUTER = 0.48        # outer radius, fraction of texture size (inside inscribed circle)
INNER = OUTER * 0.32  # inner radius (hollow center / center disc)
GAP = 0.011         # gap between sectors, fraction of texture size
BORDER = 0.0055     # border thickness, fraction of texture size
BORDER_RGBA = (166, 138, 98, 235)


def save_tga(img, name):
    path = os.path.join(OUT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, format="TGA")
    return path


def sector_mask(n):
    big = SIZE * SS
    c = big / 2
    r_out, r_in = OUTER * big, INNER * big
    half = math.pi / n
    pts = []
    steps = 96
    for i in range(steps + 1):  # outer arc, left to right (bearing from -half to +half)
        a = -half + 2 * half * i / steps
        pts.append((c + r_out * math.sin(a), c - r_out * math.cos(a)))
    for i in range(steps + 1):  # inner arc, back
        a = half - 2 * half * i / steps
        pts.append((c + r_in * math.sin(a), c - r_in * math.cos(a)))
    mask = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(mask)
    d.polygon(pts, fill=255)
    # Constant-width gaps along the two sector edges, and around the center.
    gap = GAP * big
    for a in (-half, half):
        d.line([(c, c), (c + 2 * r_out * math.sin(a), c - 2 * r_out * math.cos(a))], fill=0, width=int(gap))
    d.ellipse([c - r_in - gap / 2, c - r_in - gap / 2, c + r_in + gap / 2, c + r_in + gap / 2], fill=0)
    # Slightly rounded corners.
    mask = mask.filter(ImageFilter.GaussianBlur(SS * 2)).point(lambda v: 255 if v > 128 else 0)
    return mask


def ring_border(mask, width_px):
    k = int(width_px) | 1
    eroded = mask.filter(ImageFilter.MinFilter(k))
    return ImageChops.subtract(mask, eroded)


def colorize(alpha_big, rgba):
    alpha = alpha_big.resize((SIZE, SIZE), Image.LANCZOS)
    r, g, b, a = rgba
    img = Image.new("RGBA", (SIZE, SIZE), (r, g, b, 0))
    img.putalpha(alpha.point(lambda v: v * a // 255))
    return img


def make_sectors(n):
    mask = sector_mask(n)
    border = ring_border(mask, BORDER * SIZE * SS * 2)
    save_tga(colorize(mask, (255, 255, 255, 255)), f"sector{n}_fill.tga")
    save_tga(colorize(border, BORDER_RGBA), f"sector{n}_border.tga")


def make_center():
    size = 256
    big = size * SS
    c = big / 2
    r = 0.47 * big
    disc = Image.new("L", (big, big), 0)
    ImageDraw.Draw(disc).ellipse([c - r, c - r, c + r, c + r], fill=255)
    border = ring_border(disc, 0.022 * big)
    fill = disc.resize((size, size), Image.LANCZOS)
    edge = border.resize((size, size), Image.LANCZOS)
    img = Image.new("RGBA", (size, size), (18, 16, 14, 0))
    img.putalpha(fill.point(lambda v: v * 200 // 255))
    rim = Image.new("RGBA", (size, size), BORDER_RGBA[:3] + (0,))
    rim.putalpha(edge.point(lambda v: v * BORDER_RGBA[3] // 255))
    img = Image.alpha_composite(img, rim)
    save_tga(img, "center.tga")


# Ring around an icon (v0.11). The add-on shows it ICON_RING_RATIO (1.22)
# times as large as the icon, whose edge falls under the ring. White, tinted
# by the add-on, with a dark line on both sides (black stays black).
def make_icon_ring():
    size = 128
    big = size * SS
    c = big / 2
    icon = big / 1.22 / 2   # radius of the icon under it
    def band(r0, r1):
        m = Image.new("L", (big, big), 0)
        d = ImageDraw.Draw(m)
        d.ellipse([c - r1, c - r1, c + r1, c + r1], fill=255)
        d.ellipse([c - r0, c - r0, c + r0, c + r0], fill=0)
        return m
    dark = band(icon * 0.93, icon * 1.16).resize((size, size), Image.LANCZOS)
    light = band(icon * 0.97, icon * 1.115).resize((size, size), Image.LANCZOS)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img.putalpha(dark.point(lambda v: v * 215 // 255))
    rim = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    rim.putalpha(light)
    save_tga(Image.alpha_composite(img, rim), "icon_ring.tga")


# Cancel ring (v0.9): inner radius CANCEL_INNER of the texture size (the
# add-on sizes the texture so that this edge sits a small gap outside the
# wheel), sharp inner edge, fading out toward the outside. White: the add-on
# tints it red and sets its strength.
CANCEL_INNER = 0.40
CANCEL_OUTER = 0.495


def make_cancel_ring():
    size = 512
    big = size * SS
    c = big / 2
    r_in, r_out = CANCEL_INNER * big, CANCEL_OUTER * big
    alpha = Image.new("L", (big, big), 0)
    px = alpha.load()
    # Radial profile: full at the inner edge, then a smooth fade to 0.
    lut = []
    steps = 1024
    for i in range(steps + 1):
        t = i / steps
        lut.append(int(255 * (1 - t) ** 1.6))
    r_in2, r_out2 = r_in * r_in, r_out * r_out
    for y in range(big):
        dy = y + 0.5 - c
        dy2 = dy * dy
        if dy2 > r_out2:
            continue
        for x in range(big):
            dx = x + 0.5 - c
            d2 = dx * dx + dy2
            if r_in2 <= d2 <= r_out2:
                t = (math.sqrt(d2) - r_in) / (r_out - r_in)
                px[x, y] = lut[int(t * steps)]
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    img.putalpha(alpha.resize((size, size), Image.LANCZOS))
    save_tga(img, "cancel_ring.tga")


def main():
    args = sys.argv[1:]
    if args == ["textures"]:
        for n in (3, 5, 6):
            make_sectors(n)
        make_center()
        make_icon_ring()
        make_cancel_ring()
    elif args == ["ring"]:
        make_icon_ring()
    elif args == ["cancel"]:
        make_cancel_ring()
    else:
        sys.exit(__doc__)
    print("Media written to", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
