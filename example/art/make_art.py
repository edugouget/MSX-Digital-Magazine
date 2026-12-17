"""Builds the sample art (cover and illustrations) as PNG, with Pillow only."""
import math
import sys
from PIL import Image, ImageDraw, ImageFont

F = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
try:
    fnt = lambda t: ImageFont.truetype(F, t)
    fnt(10)
except OSError:
    fnt = lambda t: ImageFont.load_default()
out = sys.argv[1] if len(sys.argv) > 1 else "."

# ---------- cover 512x424 (becomes 256x212) ----------
W, H = 512, 424
img = Image.new("RGB", (W, H))
d = ImageDraw.Draw(img)
for y in range(H):                      # gradient sky
    t = y / H
    d.line([(0, y), (W, y)], fill=(int(30 + 200 * t), int(10 + 60 * t), int(90 + 60 * (1 - t))))
for r in range(90, 0, -1):              # sun
    t = r / 90
    d.ellipse([W / 2 - r, 230 - r, W / 2 + r, 230 + r], fill=(255, int(220 - 120 * t), int(60 * (1 - t))))
d.rectangle([0, 250, W, H], fill=(20, 0, 40))
for i in range(-12, 13):                # retro grid
    d.line([(W / 2 + i * 12, 250), (W / 2 + i * 70, H)], fill=(255, 40, 200), width=2)
for k in range(1, 12):
    y = 250 + (k ** 1.8) * 1.6
    d.line([(0, y), (W, y)], fill=(255, 40, 200), width=2)
d.rectangle([0, 0, W, 70], fill=(200, 20, 30))
d.text((W / 2, 36), "MSX REVISTA", font=fnt(48), fill=(255, 255, 255), anchor="mm")
d.text((W / 2, 92), "EDIÇÃO Nº 1  •  DEZEMBRO 2026", font=fnt(20), fill=(255, 240, 120), anchor="mm")
d.text((W / 2, 390), "A HISTÓRIA DO MSX  •  COMO CRIAR SUA EDIÇÃO", font=fnt(17), fill=(255, 255, 255), anchor="mm")
d.text((W / 2, 412), "pressione qualquer tecla", font=fnt(13), fill=(200, 200, 255), anchor="mm")
img.save(f"{out}/cover.png")

# ---------- illustration 1: stylized computer ----------
img = Image.new("RGB", (480, 300), (235, 235, 220))
d = ImageDraw.Draw(img)
d.rounded_rectangle([40, 150, 440, 270], 18, fill=(40, 40, 50))
for row in range(4):
    for col in range(14):
        x, y = 62 + col * 26, 165 + row * 24
        d.rectangle([x, y, x + 20, y + 18], fill=(210, 210, 200) if row else (200, 60, 60))
d.rectangle([150, 20, 330, 140], fill=(30, 30, 30))
d.rectangle([162, 30, 318, 128], fill=(30, 60, 200))
d.text((240, 64), "MSX2+", font=fnt(30), fill=(255, 255, 255), anchor="mm")
d.text((240, 104), "Ok", font=fnt(18), fill=(255, 255, 255), anchor="mm")
img.save(f"{out}/micro.png")

# ---------- illustration 2: chart of the generations ----------
img = Image.new("RGB", (480, 280), (250, 250, 235))
d = ImageDraw.Draw(img)
fdata = [("MSX1", 16, (60, 160, 60)), ("MSX2", 512, (60, 90, 220)),
         ("MSX2+", 19268, (220, 60, 60)), ("turbo R", 19268, (230, 150, 30))]
for i, (n, colors, c) in enumerate(fdata):
    h = 30 + 170 * math.log10(colors) / math.log10(19268)
    x = 40 + i * 110
    d.rectangle([x, 240 - h, x + 80, 240], fill=c)
    d.text((x + 40, 255), n, font=fnt(18), fill=(20, 20, 20), anchor="mm")
    d.text((x + 40, 228 - h), str(colors), font=fnt(16), fill=(20, 20, 20), anchor="mm")
d.text((240, 16), "Cores na tela", font=fnt(20), fill=(20, 20, 60), anchor="mm")
img.save(f"{out}/colors.png")

# ---------- menu picture: disk and magazine ----------
img = Image.new("RGB", (300, 300), (235, 235, 220))
d = ImageDraw.Draw(img)
d.rectangle([110, 40, 280, 270], fill=(200, 20, 30))          # magazine in the background
d.rectangle([110, 40, 280, 80], fill=(255, 255, 255))
d.text((195, 60), "MSX", font=fnt(28), fill=(200, 20, 30), anchor="mm")
for k in range(5):
    d.rectangle([125, 100 + k * 22, 265, 110 + k * 22], fill=(255, 210, 120))
d.rectangle([20, 120, 190, 290], fill=(30, 30, 40))           # 3.5" disk

d.rectangle([60, 120, 150, 175], fill=(180, 180, 190))
d.rectangle([120, 128, 140, 168], fill=(30, 30, 40))
d.rectangle([45, 200, 165, 290], fill=(245, 245, 245))
d.text((105, 225), "REVISTA", font=fnt(18), fill=(30, 60, 200), anchor="mm")
d.text((105, 255), "720 KB", font=fnt(18), fill=(30, 30, 40), anchor="mm")
img.save(f"{out}/menu.png")
