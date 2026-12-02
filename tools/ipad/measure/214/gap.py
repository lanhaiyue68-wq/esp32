"""XiaoLanPanes.windows' edge score on a frame: the columns that read as a window's side edge, and (new) the same over the title band."""
import sys
from PIL import Image
def scores(path):
    im = Image.open(path).convert("RGB"); w, h = im.size; px = im.load()
    def luma(x, y):
        r, g, b = px[x, y]; return (r * 3 + g * 6 + b) // 10
    ys = [int((0.12 + 0.01 * i) * h) for i in range(74)]
    ts = [int((0.04 + 0.01 * i) * h) for i in range(8)]
    def edge(x, rows): return sum(abs(luma(x, y) - luma(x - 1, y)) >= 30 for y in rows) / len(rows)
    out = [(x, edge(x, ys), edge(x, ts)) for x in range(int(0.12 * w), int(0.88 * w))]
    return w, [(x, s, t) for x, s, t in out if s >= 0.7]
if __name__ == "__main__":
    for p in sys.argv[1:]:
        w, sc = scores(p)
        print(p[-28:], " ".join(f"{x / w:.3f}:{s:.2f}/{t:.2f}" for x, s, t in sc))
