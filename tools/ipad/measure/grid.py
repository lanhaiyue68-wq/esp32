"""grid.py <frames dir> <HHMMSS.mmm from> <to> <out.jpg> <x0> <x1> <y0> <y1> [cols] [scale]: the frames of the span as tiles in a grid."""
import sys, os
from PIL import Image, ImageDraw
d, a, b, out = sys.argv[1:5]; x0, x1, y0, y1 = (float(v) for v in sys.argv[5:9])
cols = int(sys.argv[9]) if len(sys.argv) > 9 else 5; sc = float(sys.argv[10]) if len(sys.argv) > 10 else 0.6
fs = sorted(f for f in os.listdir(d) if f.endswith(".jpg") and a <= f[:6] + "." + f[7:10] <= b)
tiles = []
for f in fs:
    im = Image.open(os.path.join(d, f)).convert("RGB"); w, h = im.size
    c = im.crop((int(x0 * w), int(y0 * h), int(x1 * w), int(y1 * h))); c = c.resize((int(c.width * sc), int(c.height * sc)))
    ImageDraw.Draw(c).rectangle((0, 0, 62, 12), fill=(255, 255, 0)); ImageDraw.Draw(c).text((2, 1), f[:2] + ":" + f[2:4] + ":" + f[4:6] + "." + f[7:8], fill=(0, 0, 0))
    tiles.append(c)
tw, th = tiles[0].size; rows = (len(tiles) + cols - 1) // cols
sheet = Image.new("RGB", (tw * cols, th * rows), (40, 40, 40))
for i, c in enumerate(tiles): sheet.paste(c, ((i % cols) * tw, (i // cols) * th))
sheet.save(out, quality=82); print(len(tiles), "frames", sheet.size)
