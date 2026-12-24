#!/usr/bin/env python3
"""Builds the map's real grounds (assets/map/) from public-domain data; docs/map.md "Look".

Usage: tools/planet_maps.py <folder with the source files> [earth] [moon] [mars]
Sources and file names: assets/map/CREDITS.md. Needs Pillow only.

<body>_land.webp    ground colours (Earth's carried out over the sea so coasts don't bleed)
<body>_relief.webp  R, G: slope of the ground eastwards and northwards (128 = flat); B: land (Earth)
earth_lights.webp   city lights
All equirectangular, north up, 180 degrees W at the left edge.
"""
import io
import math
import os
import sys
import zipfile

from PIL import Image, ImageChops, ImageFilter, ImageMath

Image.MAX_IMAGE_PIXELS = None
W, H = 3072, 1536
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "map")


def calc(fn, **images):
    return ImageMath.lambda_eval(lambda a: fn(**{k: a[k] for k in images}), **images)


def shifted(im, dx, dy):
    return im.transform(im.size, Image.Transform.AFFINE, (1, 0, dx, 0, 1, dy))


def slopes(e, girth, steep):
    """The ground's slope east and north from heights `e` (metres) on a world `girth` metres round;
    `steep` is the slope stored as full scale."""
    cell = girth / W
    east = Image.new("F", (W, H))
    diffx = calc(lambda a, b: a - b, a=shifted(e, 1, 0), b=shifted(e, -1, 0))
    for y in range(H):
        c = max(0.15, math.cos((0.5 - (y + 0.5) / H) * math.pi))
        row = diffx.crop((0, y, W, y + 1))
        east.paste(row.point(lambda v, k=127 / steep / (2 * cell * c): v * k + 128), (0, y))
    north = calc(lambda a, b: a - b, a=shifted(e, 0, -1), b=shifted(e, 0, 1)).point(lambda v: v * (127 / steep / (2 * cell)) + 128)
    return [s.convert("L") for s in (east, north)]


def heights(path, size, mode, scale):
    """A raw 16-bit height grid starting at 0 E, turned to start at 180 W."""
    e = Image.frombytes("F", size, open(path, "rb").read(), "raw", mode)
    return _roll(e, size[0] // 2).point(lambda v: v * scale + 0.0).resize((W, H), Image.Resampling.BOX)


def bare(src, name, colours, grid, mode, scale, girth, steep):
    """A world without sea."""
    colours.save(os.path.join(OUT, name + "_land.webp"), quality=88, method=6)
    e = heights(os.path.join(src, grid), (5760, 2880), mode, scale)
    # Every second step only: a quarter smaller, and no difference to see.
    even = [s.point([v & ~1 for v in range(256)]) for s in slopes(e, girth, steep)]
    Image.merge("RGB", even + [Image.new("L", (W, H), 255)]).save(os.path.join(OUT, name + "_relief.webp"), lossless=True, method=6)


def moon(src):
    c = Image.open(os.path.join(src, "moon.tif")).convert("RGB").resize((W, H), Image.Resampling.BOX)
    bare(src, "moon", c, "ldem_16.img", "F;16S", 0.5, 10917e3, 0.40)


def mars(src):
    c = Image.open(os.path.join(src, "mars.jpg")).convert("RGB").resize((W, H), Image.Resampling.BOX)
    # The mosaic's dark ground is falsely blue: recoloured by its red channel, dark brown to rust.
    r, _, b = c.split()

    def ramp(lo, hi):
        return [int(lo + (hi - lo) * min(1.0, max(0.0, (v - 74) / 84.0)) ** 1.25) for v in range(256)]
    rust = Image.merge("RGB", [r.point(ramp(*k)) for k in ((52, 192), (42, 136), (36, 100))])
    ice = b.point([min(255, max(0, (v - 165) * 5)) for v in range(256)])
    bare(src, "mars", Image.composite(Image.new("RGB", (W, H), (225, 220, 214)), rust, ice), "megt90n000eb.img", "F;16BS", 1.0, 21339e3, 0.10)


def earth(src):
    # Heights: 5-minute cells, big-endian metres, from 90 N, 0 E eastwards.
    raw = open(os.path.join(src, "etopo5.dat"), "rb").read()
    e = Image.frombytes("F", (4320, 2160), raw, "raw", "F;16BS")
    e = _roll(e, 2160)
    e = calc(lambda e: (e + abs(e)) / 2, e=e).resize((W, H), Image.Resampling.BICUBIC)

    # Land colours and the coastline. The sea in this picture is one flat near-white, like
    # ice and bright sand, so anything well above sea level counts as land too.
    with zipfile.ZipFile(os.path.join(src, "ne1.zip")) as z:
        ne = Image.open(io.BytesIO(z.read("NE1_50M_SR/NE1_50M_SR.tif"))).convert("RGB")
    sea = ne.getpixel((ne.width // 12, ne.height // 2))  # mid Pacific
    print("sea colour", sea)
    r, g, b = ne.split()
    diff = ImageChops.lighter(ImageChops.lighter(*[c.point([min(255, abs(v - s) * 9) for v in range(256)]) for c, s in ((r, sea[0]), (g, sea[1]))]),
                              b.point([min(255, abs(v - sea[2]) * 9) for v in range(256)]))
    mask = diff.filter(ImageFilter.MedianFilter(3)).resize((W, H), Image.Resampling.BOX)
    mask = ImageChops.lighter(mask, e.point(lambda v: v * 8.0 - 200.0).convert("L"))
    small = ne.resize((W, H), Image.Resampling.BOX)
    solid = mask.point([0 if v < 200 else 255 for v in range(256)])
    # The picture has hill shading painted in, lit from one side; smooth most of it away, land only.
    out = Image.new("RGB", (W, H))
    land_only = Image.composite(small, out, solid)
    for radius in (24, 8, 1.6):
        w = solid.filter(ImageFilter.GaussianBlur(radius)).convert("F")
        parts = [calc(lambda c, w: c * 255.0 / (w + 0.01), c=c.convert("F"), w=w).convert("L") for c in land_only.filter(ImageFilter.GaussianBlur(radius)).split()]
        out = Image.composite(Image.merge("RGB", parts), out, w.convert("L").point([255 if v > 24 else 0 for v in range(256)]))
    out.save(os.path.join(OUT, "earth_land.webp"), quality=90, method=6)

    flat = Image.new("L", (W, H), 128)
    layers = [Image.composite(s, flat, mask) for s in slopes(e, 40030e3, 0.12)]
    Image.merge("RGB", layers + [mask]).save(os.path.join(OUT, "earth_relief.webp"), lossless=True, method=6)

    # City lights: the warm part of the night picture, without its blue moonlit ground.
    n = Image.open(os.path.join(src, "night.jpg")).convert("RGB")
    r, g, b = n.split()
    warm = ImageChops.subtract(r, b.point(lambda v: int(v * 0.35)), 1.0, -28)
    warm.resize((W, H), Image.Resampling.BOX).point([min(255, int(v * 1.7)) for v in range(256)]).save(os.path.join(OUT, "earth_lights.webp"), quality=85, method=6)


def _roll(im, dx):
    out = Image.new(im.mode, im.size)
    out.paste(im.crop((dx, 0, im.width, im.height)), (0, 0))
    out.paste(im.crop((0, 0, dx, im.height)), (im.width - dx, 0))
    return out


if __name__ == "__main__":
    for world in sys.argv[2:] or ["earth", "moon", "mars"]:
        {"earth": earth, "moon": moon, "mars": mars}[world](sys.argv[1])
