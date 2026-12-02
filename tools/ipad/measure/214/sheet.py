"""A copy of XiaoLanPanes.sheetClose run on frames kept by poll.py: which frames make it say "a sheet", and why.
Usage: sheet.py <poll dir> [all]   (debug.log pulled next to this file)"""
import calendar, io, json, os, re, sys, time
from PIL import Image

D = sys.argv[1]
ALL = len(sys.argv) > 2
RECT = {"wk": (0.5, 1.0), "wx": (0.0, 0.487)}
BOTTOM = 0.881


def crop(im, side):
    W, H = im.size
    x0, x1 = RECT[side]
    return im.crop((int(x0 * W), 0, int(x1 * W), int(BOTTOM * H)))


def sheet_close(c, xs=(0.02, 0.5, 0.98)):
    w, h = c.size
    def lum(x, y):
        r, g, b = c.getpixel((min(w - 1, int(x * w)), min(h - 1, int(y * h))))
        return (r + g + b) / 3
    y = 0.15
    while y < 0.85:
        if all(lum(x, y) < 170 for x in xs) and all(lum(x, y + 0.03) > 200 for x in (0.05, 0.95)):
            return round(y, 3), [round(lum(x, y)) for x in (0.02, 0.25, 0.5, 0.75, 0.98)]
        y += 0.005
    return None


def sheet_strict(c):
    """215's sheetClose as mended: dim at five places across, there and 0.04 and 0.08 over it (a chat dimmed under a sheet is dim all the way up)."""
    w, h = c.size
    def lum(x, y):
        r, g, b = c.getpixel((min(w - 1, int(x * w)), min(h - 1, max(0, int(y * h)))))
        return (r + g + b) / 3
    def dim(y): return all(lum(x, y) < 170 for x in (0.02, 0.25, 0.5, 0.75, 0.98))
    y = 0.15
    while y < 0.85:
        if dim(y) and dim(y - 0.06) and dim(y - 0.12) and all(lum(x, y + 0.03) > 200 for x in (0.05, 0.95)):
            return round(y, 3)
        y += 0.005
    return None


def dev(l):
    return calendar.timegm(time.strptime(l[:19], "%Y-%m-%dT%H:%M:%S")) + float("0." + l[20:23])


idx = json.load(open(os.path.join(D, "index.json")))
mark = json.load(open(D + "_mark.json"))["watch_on"]
L = io.open("debug.log", encoding="utf-8", errors="replace").read().splitlines()
w = [l for l in L if "test channel: /watch" in l][-1]
off = dev(w) - (mark[0] + mark[1]) / 2
t0, t1 = idx[0][1] + off, idx[-1][2] + off
fails = [dev(l) for l in L if l[:4] == "2026" and "another chat open over" in l and t0 <= dev(l) <= t1]
print("frames", len(idx), "| false alarms in this stretch:", len(fails))
hits = 0
for name, a, b in idx:
    t = (a + b) / 2 + off
    near = [f for f in fails if f - 2.5 <= t <= f + 0.3]
    if not (ALL or near): continue
    im = Image.open(os.path.join(D, name)).convert("RGB")
    for side in ("wk", "wx"):
        r = sheet_close(crop(im, side))
        r5 = sheet_close(crop(im, side), xs=(0.02, 0.25, 0.5, 0.75, 0.98))
        rs = sheet_strict(crop(im, side))
        if rs is not None: print("   STRICT still says a sheet at", rs, side, name)
        if r:
            hits += 1
            print(time.strftime("%H:%M:%S", time.gmtime(t)) + f".{int(t % 1 * 1000):03d}", side, "SHEET at y", r[0], "lum at 0.02/0.25/0.5/0.75/0.98:", r[1],
                  "| with five points:", "still a sheet" if r5 else "no sheet", "|", name, "| before a false alarm" if near else "")
print("frames that say a sheet:", hits)
