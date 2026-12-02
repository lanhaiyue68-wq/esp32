"""For each back arrow of Echo's own watch: the place Echo read for the first stop against where the frames kept from
outside (poll.py) show the pointer in the frames after it — was it read under way, and where did it come to rest?
Usage: stale.py <poll dir>   (debug.log pulled next to this file)"""
import calendar, io, json, os, re, sys, time
sys.path.insert(0, "E:/AgentStorage/esp32/iphone-agent-build13/tools/ipad/measure")
from echo_eye import seen_pointer
from PIL import Image

D = sys.argv[1]
idx = json.load(open(os.path.join(D, "index.json")))
mark = json.load(open(D + "_mark.json"))["watch_on"]
L = io.open("debug.log", encoding="utf-8", errors="replace").read().splitlines()


def dev(l):
    return calendar.timegm(time.strptime(l[:19], "%Y-%m-%dT%H:%M:%S")) + float("0." + l[20:23])


def hms(t):
    return time.strftime("%H:%M:%S", time.gmtime(t)) + f".{int(t % 1 * 1000):03d}"


w = [l for l in L if "test channel: /watch" in l][-1]
off = dev(w) - (mark[0] + mark[1]) / 2
t_first, t_last = idx[0][1] + off, idx[-1][2] + off
frames = []          # (device time, tip or None)
for name, t0, t1 in idx:
    im = Image.open(os.path.join(D, name)).convert("RGB")
    p = seen_pointer(im, top=0.0)
    frames.append(((t0 + t1) / 2 + off, p[0] if p else None))
ARROW = {"0.022": ("wechat", (0.030, 0.050)), "0.523": ("wework", (0.531, 0.051))}
BOX = (0.0205, 0.014, 0.0085, 0.010)


def on_arrow(p, a):
    dx, dy = p[0] - a[0], p[1] - a[1]
    return -BOX[0] <= dx <= BOX[1] and -BOX[2] <= dy <= BOX[3]


rows = []
for l in L:
    if l[:4] != "2026": continue
    t = dev(l)
    if not (t_first <= t <= t_last): continue
    m = re.search(r"aim \((0\.022|0\.523), [\d.]+\): seen at \(([\d.]+), ([\d.]+)\), near it; the caller hops", l)
    if not m: continue
    side, arrow = ARROW[m.group(1)]
    read = (float(m.group(2)), float(m.group(3)))
    # the frames from 0.45 s before the read to 0.33 s after it (the hop is sent ~0.2 s after; its first frames later)
    near = [(ft, p) for ft, p in frames if t - 0.45 <= ft <= t + 0.33 and p and abs(p[0] - arrow[0]) < 0.3 and p[1] < 0.3]
    after = [(ft, p) for ft, p in near if ft >= t - 0.03]
    rest = after[-1][1] if after else None
    stale = rest is not None and max(abs(rest[0] - read[0]), abs(rest[1] - read[1])) > 0.01
    rows.append((t, side, read, rest, stale, rest is not None and on_arrow(rest, arrow), near))
    print(hms(t), side, "read", read, "| frames:", " ".join(f"{ft - t:+.2f}s({p[0]:.3f},{p[1]:.3f})" for ft, p in near),
          "| at rest", rest, "STALE" if stale else "", "→ on the arrow, no hop needed" if rest and on_arrow(rest, arrow) else "")
n = len(rows)
print(f"first stops read near the arrow: {n}; read under way (rest > 0.01 away): {sum(r[4] for r in rows)}; "
      f"at rest already on the arrow: {sum(r[5] for r in rows)}; no frame after the read: {sum(r[3] is None for r in rows)}")
