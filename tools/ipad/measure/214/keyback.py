import json, sys, time
from lib import *
from PIL import Image
ROW = {"wx": (0.25, 0.170), "wk": (0.76, 0.202)}
def g(d): return usb("g", json.dumps(d))[:90]
def on_list(side, path):
    im = Image.open(path).convert("RGB"); W, H = im.size
    x0, x1 = (0.040, 0.080) if side == "wx" else (0.530, 0.570); n = 0
    for x in range(int(x0 * W), int(x1 * W)):
        for y in range(int(0.822 * H), int(0.852 * H)):
            r, gg, b = im.getpixel((x, y))
            if side == "wx" and gg > 150 and r < 90 and b < 140: n += 1
            if side == "wk" and b > 200 and r < 90 and gg < 170: n += 1
    return n > 200
side = sys.argv[1]
for combo in sys.argv[2:]:
    if on_list(side, frame(f"kb_{side}_0.jpg")):
        print("open:", g({"do": "tap", "x": ROW[side][0], "y": ROW[side][1], "aim": True})); time.sleep(2.5)
    opened = not on_list(side, frame(f"kb_{side}_a.jpg"))
    r = g({"do": "key", "combo": combo}); time.sleep(1.5)
    back = on_list(side, frame(f"kb_{side}_{combo.replace('+','_').replace('[','lb')}.jpg"))
    print(side, "chat open:", opened, "| key", combo, "->", r, "| back on the list:", back, flush=True)
    if not back:
        r2 = g({"do": "key", "combo": combo}); time.sleep(1.5)
        back2 = on_list(side, frame(f"kb_{side}_again.jpg"))
        print("   pressed once more ->", r2, "| back on the list:", back2, flush=True)
