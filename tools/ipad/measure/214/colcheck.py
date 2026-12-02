"""218: WeCom full screen is two columns, white to grey at one column all the way down. The rule (a step of 8-30 darker
on 80% of the rows between 0.10 and 0.70, the left of it white) on every whole frame kept: where does it fire?"""
import sys, os, glob, collections
from PIL import Image
def split(path):
    im = Image.open(path).convert("RGB"); w, h = im.size
    if (w, h) != (960, 1280): return "skip"
    px = im.load()
    def luma(x, y):
        r, g, b = px[x, y]; return (r * 3 + g * 6 + b) // 10
    ys = [int((0.10 + 0.01 * i) * h) for i in range(61)]
    best = None
    for x in range(int(0.30 * w), int(0.50 * w)):
        n = sum(1 for y in ys if 8 <= luma(x - 2, y) - luma(x + 1, y) <= 30 and luma(x - 2, y) >= 240)
        if n / len(ys) >= 0.8 and (best is None or n > best[1]): best = (x, n)
    return best[0] if best else None
c = collections.Counter(); hits = []
files = []
for r in sys.argv[1:]: files += glob.glob(os.path.join(r, "**", "*.jpg"), recursive=True)
for f in sorted(set(files)):
    try: s = split(f)
    except Exception: continue
    if s == "skip": continue
    c[s] += 1
    if s is not None: hits.append((os.path.basename(f), s))
print(c.most_common(6))
print(hits[:40])
