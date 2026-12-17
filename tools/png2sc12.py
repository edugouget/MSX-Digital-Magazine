#!/usr/bin/env python3
"""
png2sc12.py - converts an image (PNG, JPG, ...) into the magazine cover
in MSX2+ SCREEN 12 (256x212, YJK encoding, 19,268 colors).

Usage:
    python3 png2sc12.py cover.png COVER.SCC [--mode crop|fit|stretch]
                                            [--preview preview.png]

The output is a BSAVE file (FEh header + 54,272 bytes), which can also
be loaded in BASIC with:  SCREEN 12: BLOAD"COVER.SCC",S
"""
import argparse

import numpy as np
from PIL import Image

WIDTH, HEIGHT = 256, 212


def prepare(img, mode):
    img = img.convert("RGB")
    if mode == "stretch":
        return img.resize((WIDTH, HEIGHT), Image.LANCZOS)
    w, h = img.size
    if mode == "crop":
        scale = max(WIDTH / w, HEIGHT / h)
    else:
        scale = min(WIDTH / w, HEIGHT / h)
    nw, nh = max(1, round(w * scale)), max(1, round(h * scale))
    img = img.resize((nw, nh), Image.LANCZOS)
    screen = Image.new("RGB", (WIDTH, HEIGHT), (0, 0, 0))
    screen.paste(img, ((WIDTH - nw) // 2, (HEIGHT - nh) // 2))
    return screen


def yjk_to_rgb(y, j, k):
    r = np.clip(y + j, 0, 31)
    g = np.clip(y + k, 0, 31)
    b = np.clip((5 * y - 2 * j - k) // 4, 0, 31)
    return r, g, b


def encode_screen(img):
    px = np.asarray(img, dtype=np.float64) / 255.0 * 31.0   # 0..31
    r, g, b = px[..., 0], px[..., 1], px[..., 2]
    y = b / 2 + r / 4 + g / 8
    j = r - y
    k = g - y
    # J and K shared every 4 pixels
    jg = np.clip(np.round(j.reshape(HEIGHT, WIDTH // 4, 4).mean(axis=2)), -32, 31).astype(int)
    kg = np.clip(np.round(k.reshape(HEIGHT, WIDTH // 4, 4).mean(axis=2)), -32, 31).astype(int)
    jj = np.repeat(jg, 4, axis=1)
    kk = np.repeat(kg, 4, axis=1)
    # for each pixel, pick the Y (0..31) that gives the closest color
    cand = np.arange(32).reshape(32, 1, 1)
    cr, cg, cb = yjk_to_rgb(cand, jj[None], kk[None])
    err = (cr - r) ** 2 * 0.30 + (cg - g) ** 2 * 0.59 + (cb - b) ** 2 * 0.11
    yy = err.argmin(axis=0)
    # build the bytes
    out = np.zeros((HEIGHT, WIDTH), dtype=np.uint8)
    ju = jg & 0x3F
    ku = kg & 0x3F
    low = [ku & 7, ku >> 3, ju & 7, ju >> 3]
    for i in range(4):
        out[:, i::4] = (yy[:, i::4] << 3) | low[i]
    return out.tobytes(), (yy, jj, kk)


def preview(yy, jj, kk):
    r, g, b = yjk_to_rgb(yy, jj, kk)
    rgb = np.stack([r, g, b], axis=-1) * 255 // 31
    return Image.fromarray(rgb.astype(np.uint8), "RGB")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input_file")
    ap.add_argument("output")
    ap.add_argument("--mode", choices=["crop", "fit", "stretch"], default="crop")
    ap.add_argument("--preview", help="writes a PNG showing how it will look on the MSX")
    a = ap.parse_args()
    img = prepare(Image.open(a.input_file), a.mode)
    fdata, comp = encode_screen(img)
    end = len(fdata) - 1
    header = bytes([0xFE, 0, 0, end & 255, end >> 8, 0, 0])
    with open(a.output, "wb") as f:
        f.write(header + fdata)
    if a.preview:
        preview(*comp).resize((WIDTH * 2, HEIGHT * 2), Image.NEAREST).save(a.preview)
    print(f"{a.output}: {len(header) + len(fdata)} bytes (SCREEN 12)")


if __name__ == "__main__":
    main()
