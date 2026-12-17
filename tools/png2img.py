#!/usr/bin/env python3
"""
png2img.py - converts an image to the .IMG format used inside the
magazine articles (SCREEN 7, 16 colors of the fixed magazine palette).

Usage:
    python3 png2img.py photo.png PHOTO.IMG [--width 240] [--max-height 184]
                                           [--no-dither] [--preview p.png]

Useful widths:  240 = one column (2-column mode)
                492 = full page (1-column mode)
If the image is wider than the column, the MSX crops the sides.

File format:
    2 bytes  width in pixels (little-endian, even)
    2 bytes  height in pixels
    height x (width/2) bytes: 2 pixels per byte (high nibble = left)

Note: on the 512-dot screen each pixel is narrow (ratio ~1:2), so the
image is stretched horizontally so it does not look "thin".
"""
import argparse

from PIL import Image

from msxpal import RGB_PALETTE


def convert_image(img, width, max_height, dither_mode, fix_aspect=True):
    img = img.convert("RGB")
    w, h = img.size
    h_factor = 0.5 if fix_aspect else 1.0   # a SCREEN 7 pixel is 2x taller
    nh = round(h * width / w * h_factor)
    if nh > max_height:
        nh = max_height
        width = round(w * nh / (h * h_factor))
    width = max(2, width - (width & 1))
    nh = max(1, nh)
    img = img.resize((width, nh), Image.LANCZOS)
    pal = Image.new("P", (1, 1))
    flat = [c for rgb in RGB_PALETTE for c in rgb]
    pal.putpalette(flat + flat[:3] * (256 - len(RGB_PALETTE)))
    q = img.quantize(palette=pal, dither=Image.FLOYDSTEINBERG if dither_mode else Image.NONE)
    px = q.tobytes()
    fdata = bytearray()
    for y in range(nh):
        row = px[y * width:(y + 1) * width]
        for x in range(0, width, 2):
            fdata.append(((row[x] & 15) << 4) | (row[x + 1] & 15))
    header = bytes([width & 255, width >> 8, nh & 255, nh >> 8])
    return header + bytes(fdata), q


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input_file")
    ap.add_argument("output")
    ap.add_argument("--width", type=int, default=240)
    ap.add_argument("--max-height", type=int, default=184)
    ap.add_argument("--no-dither", action="store_true")
    ap.add_argument("--no-aspect", action="store_true", help="do not correct the pixel aspect ratio")
    ap.add_argument("--preview", help="writes a PNG showing how it will look on the MSX")
    a = ap.parse_args()
    fdata, q = convert_image(Image.open(a.input_file), min(a.width, 512), min(a.max_height, 212),
                         not a.no_dither, not a.no_aspect)
    open(a.output, "wb").write(fdata)
    if a.preview:
        q.convert("RGB").resize((q.width, q.height * 2), Image.NEAREST).save(a.preview)
    print(f"{a.output}: {q.width}x{q.height}, {len(fdata)} bytes")


if __name__ == "__main__":
    main()
