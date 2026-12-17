#!/usr/bin/env python3
"""
png2sc8.py - converts an image (PNG, JPG, ...) into the magazine cover
in MSX2 SCREEN 8 (256x212, 256 fixed colors). It is the cover used by the
MSX2 version (V9938 VDP), which has no SCREEN 12.

Usage:
    python3 png2sc8.py cover.png COVER.SC8 [--mode crop|fit|stretch]
                                           [--no-dither] [--preview preview.png]

Each byte is a GGGRRRBB pixel (3 bits of green, 3 of red and 2 of
blue). So that gradients do not turn into bands, the error of each pixel
is spread over its neighbors (Floyd-Steinberg dithering).

The output is a BSAVE file (FEh header + 54,272 bytes), which can also
be loaded in BASIC with:  SCREEN 8: BLOAD"COVER.SC8",S
"""
import argparse

import numpy as np
from PIL import Image

from png2sc12 import HEIGHT, WIDTH, prepare

LEVELS = (np.arange(8) * 255 / 7, np.arange(8) * 255 / 7, np.arange(4) * 255 / 3)


def encode_screen(img, dither_img=True):
    px = np.asarray(img, dtype=np.float64).copy()          # HEIGHT x WIDTH x 3 (R, G, B)
    idx = np.zeros((HEIGHT, WIDTH, 3), dtype=np.int64)
    for y in range(HEIGHT):
        for x in range(WIDTH):
            for c, niv in enumerate(LEVELS):
                v = px[y, x, c]
                n = int(np.clip(round(v * (len(niv) - 1) / 255), 0, len(niv) - 1))
                idx[y, x, c] = n
                if not dither_img:
                    continue
                e = v - niv[n]
                if x + 1 < WIDTH:
                    px[y, x + 1, c] += e * 7 / 16
                if y + 1 < HEIGHT:
                    if x > 0:
                        px[y + 1, x - 1, c] += e * 3 / 16
                    px[y + 1, x, c] += e * 5 / 16
                    if x + 1 < WIDTH:
                        px[y + 1, x + 1, c] += e * 1 / 16
    r, g, b = idx[..., 0], idx[..., 1], idx[..., 2]
    out = ((g << 5) | (r << 2) | b).astype(np.uint8)
    rgb = np.stack([r * 255 // 7, g * 255 // 7, b * 255 // 3], -1).astype(np.uint8)
    return out.tobytes(), Image.fromarray(rgb, "RGB")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input_file")
    ap.add_argument("output")
    ap.add_argument("--mode", choices=["crop", "fit", "stretch"], default="crop")
    ap.add_argument("--no-dither", action="store_true")
    ap.add_argument("--preview", help="writes a PNG showing how it will look on the MSX")
    a = ap.parse_args()
    img = prepare(Image.open(a.input_file), a.mode)
    fdata, prev = encode_screen(img, not a.no_dither)
    end = len(fdata) - 1
    header = bytes([0xFE, 0, 0, end & 255, end >> 8, 0, 0])
    with open(a.output, "wb") as f:
        f.write(header + fdata)
    if a.preview:
        prev.resize((WIDTH * 2, HEIGHT * 2), Image.NEAREST).save(a.preview)
    print(f"{a.output}: {len(header) + len(fdata)} bytes (SCREEN 8)")


if __name__ == "__main__":
    main()
