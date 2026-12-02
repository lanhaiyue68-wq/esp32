"""XiaoLanPanes.windows' gap, as it is (stateless) and with 218's rule (a pair counts only when one of its edges is sharp
across the title bar too), on every whole frame kept: where do they differ?"""
import sys, os, glob, collections
from PIL import Image
def gaps(path):
    im = Image.open(path).convert("RGB"); w, h = im.size
    if (w, h) != (960, 1280): return None
    px = im.load()
    def luma(x, y):
        r, g, b = px[x, y]; return (r * 3 + g * 6 + b) // 10
    ys = [int((0.12 + 0.01 * i) * h) for i in range(74)]
    ts = [int((0.035 + 0.005 * i) * h) for i in range(8)]
    def edge(x, rows): return sum(abs(luma(x, y) - luma(x - 1, y)) >= 30 for y in rows) / len(rows)
    sc = [(x, edge(x, ys)) for x in range(int(0.12 * w), int(0.88 * w))]
    sc = [(x, s) for x, s in sc if s >= 0.7]
    title = {x: edge(x, ts) for x, _ in sc}
    def best(rule):
        b = None
        for ex, es in sc:
            for fx, fs in sc:
                if fx - ex >= (max(6, w * 6 // 1000) if rule else max(2, w * 3 // 1000)) and fx - ex <= w // 10:
                    if b is None or es + fs > b[2]: b = (ex, fx, es + fs)
        return b
    return best(False), best(True)
roots = sys.argv[1:]
files = []
for r in roots: files += glob.glob(os.path.join(r, "**", "*.jpg"), recursive=True)
n = same = 0; diff = []; lost = []
kinds = collections.Counter()
for f in sorted(set(files)):
    try: g = gaps(f)
    except Exception: continue
    if g is None: continue
    n += 1
    old, new = g
    if old and new and (old[0], old[1]) == (new[0], new[1]): same += 1; kinds[(round(old[0] / 960, 3), round(old[1] / 960, 3))] += 1
    elif old is None and new is None: same += 1; kinds["none"] += 1
    elif old and new is None: lost.append((f, old))
    else: diff.append((f, old, new))
print("frames", n, "same", same, "| the gap lost by the rule:", len(lost), "| a different gap:", len(diff))
print("gaps seen (same):", kinds.most_common(8))
for f, o in lost[:12]: print("  LOST", f[-46:], (round(o[0] / 960, 3), round(o[1] / 960, 3), round(o[2], 2)))
for f, o, nw in diff[:14]: print("  DIFF", f[-46:], "old", (round(o[0] / 960, 3), round(o[1] / 960, 3), round(o[2], 2)) if o else None, "new", (round(nw[0] / 960, 3), round(nw[1] / 960, 3), round(nw[2], 2)))
