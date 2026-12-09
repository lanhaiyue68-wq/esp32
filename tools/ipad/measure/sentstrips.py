"""sentstrips.py <log> <frames dir> <from HH:MM:SS> <to> <chat> <x0> <x1> <out.jpg> [cols]: for every 「typed into <chat>;
sent」 of the span, the picture ~0.7 s later (that window's lower chat part), side by side with its time: to read
what really went out. The frames' names are the computer's UTC time (the iPad's clock − ~0.3 s)."""
import os, re, sys
from PIL import Image, ImageDraw
log, frames, a, b, chat, x0, x1, out = sys.argv[1:9]
cols = int(sys.argv[9]) if len(sys.argv) > 9 else 6
x0, x1 = float(x0), float(x1)
def secs(t): return int(t[0:2]) * 3600 + int(t[3:5]) * 60 + float(t[6:])
names = sorted(f for f in os.listdir(frames) if re.fullmatch(r"\d{6}_\d{3}\.jpg", f))
ft = [(int(f[0:2]) * 3600 + int(f[2:4]) * 60 + int(f[4:6]) + int(f[7:10]) / 1000, f) for f in names]
sent = []
for line in open(log, encoding="utf-8", errors="replace"):
    if not line.startswith("2026-12-09T"): continue
    t = line[11:23]
    if a <= t[:8] <= b and ("typed into " + chat) in line and "; sent" in line: sent.append(t)
tiles = []
for t in sent:
    want = secs(t) - 0.3 + 0.7
    later = [(ft_, f) for ft_, f in ft if ft_ >= want]
    if not later: continue
    ft_, f = later[0]
    im = Image.open(os.path.join(frames, f)).convert("RGB"); w, h = im.size
    c = im.crop((int(x0 * w), int(0.42 * h), int(x1 * w), int(0.90 * h)))
    c = c.resize((int(c.width * 0.62), int(c.height * 0.62)))
    ImageDraw.Draw(c).rectangle((0, 0, 86, 13), fill=(255, 255, 0)); ImageDraw.Draw(c).text((2, 1), t[:8] + " +%.1f" % (ft_ - secs(t) + 0.3), fill=(0, 0, 0))
    tiles.append(c)
if not tiles: print("no sends of", chat, "in the span"); sys.exit()
tw, th = tiles[0].size; rows = (len(tiles) + cols - 1) // cols
sheet = Image.new("RGB", (tw * cols, th * rows), (40, 40, 40))
for i, c in enumerate(tiles): sheet.paste(c, ((i % cols) * tw, (i // cols) * th))
sheet.save(out, quality=80); print(len(tiles), "sends ->", out.replace("\\", "/").split("/")[-1], sheet.size)
