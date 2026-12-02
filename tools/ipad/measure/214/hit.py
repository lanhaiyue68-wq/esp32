import json, sys, time
from lib import *
from PIL import Image
ROW = {"wx": (0.25, 0.170), "wk": (0.76, 0.202)}
def g(d): return usb("g", json.dumps(d))[:120]
def on_list(side, path):
    im = Image.open(path).convert("RGB"); W, H = im.size
    x0, x1 = (0.040, 0.080) if side == "wx" else (0.530, 0.570)
    n = 0
    for x in range(int(x0 * W), int(x1 * W)):
        for y in range(int(0.822 * H), int(0.852 * H)):
            r, gg, b = im.getpixel((x, y))
            if side == "wx" and gg > 150 and r < 90 and b < 140: n += 1
            if side == "wk" and b > 200 and r < 90 and gg < 170: n += 1
    return n
pts = {"wx": [(0.0135, 0.050), (0.020, 0.050), (0.045, 0.050), (0.055, 0.050), (0.065, 0.050), (0.030, 0.038), (0.030, 0.064)],
       "wk": [(0.5125, 0.051), (0.520, 0.051), (0.546, 0.051), (0.556, 0.051), (0.566, 0.051), (0.531, 0.039), (0.531, 0.064), (0.531, 0.046), (0.531, 0.043), (0.566, 0.051)]}
side = sys.argv[1]
base = on_list(side, frame(f"h_{side}_base.jpg")); print(side, "list marker pixels on the list:", base, flush=True)
for i, (x, y) in enumerate(pts[side]):
    if len(sys.argv) > 2 and str(i) not in sys.argv[2].split(","): continue
    a = g({"do": "tap", "x": ROW[side][0], "y": ROW[side][1], "aim": True}); time.sleep(2.5)
    n0 = on_list(side, frame(f"h_{side}_{i}a.jpg"))
    b = g({"do": "tap", "x": x, "y": y, "aim": True}); time.sleep(2.2)
    n1 = on_list(side, frame(f"h_{side}_{i}b.jpg"))
    print(json.dumps({"side": side, "click": (x, y), "open": a, "opened": n0 < base / 2, "tap": b, "back": n1 >= base / 2, "px": (n0, n1)}, ensure_ascii=False), flush=True)
    if n1 < base / 2:  # still in the chat: leave it by the arrow itself before the next point
        ax = (0.030, 0.050) if side == "wx" else (0.531, 0.051)
        print("  leave:", g({"do": "tap", "x": ax[0], "y": ax[1], "aim": True})); time.sleep(2.2)
