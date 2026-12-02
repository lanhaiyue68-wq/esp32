import io, json, os, re, sys, calendar, time
sys.path.insert(0, "E:/AgentStorage/esp32/iphone-agent-build13/tools/ipad/measure")
from echo_eye import seen_pointer
from PIL import Image
D = sys.argv[1]
idx = json.load(open(os.path.join(D, "index.json")))
mark = json.load(open(D + "_mark.json"))["watch_on"]
L = io.open("debug.log", encoding="utf-8", errors="replace").read().splitlines()
def dev(l):
    return calendar.timegm(time.strptime(l[:19], "%Y-%m-%dT%H:%M:%S")) + float("0." + l[20:23])
w = [l for l in L if "test channel: /watch" in l][-1]
off = dev(w) - (mark[0] + mark[1]) / 2          # device clock minus this computer's
print("clock offset", round(off, 2), "s (±", round((mark[1] - mark[0]) / 2, 2), ")")
ev = []
for l in L:
    if l[:4] != "2026": continue
    t = dev(l)
    if t < dev(w): continue
    if re.search(r"(wechat|wework): (back|.*quiet; back)|aim \(0\.[05]2|stroke|click|by a window's top|ipad home", l) and "BLE" not in l:
        ev.append((t, "LOG " + l[24:150]))
for name, t0, t1 in idx:
    t = (t0 + t1) / 2 + off
    im = Image.open(os.path.join(D, name)).convert("RGB")
    p = seen_pointer(im, top=0.0)
    if p and p[0][1] < 0.30:
        ev.append((t, f"FRAME tip ({p[0][0]:.3f}, {p[0][1]:.3f}) {p[1]} {name}"))
    elif not p:
        ev.append((t, f"FRAME no pointer {name}"))
ev.sort()
# only the stretches around a back
keep = [i for i, e in enumerate(ev) if "nothing clicked" in e[1]]
show = set()
for i in keep:
    for j in range(len(ev)):
        if ev[i][0] - 3.2 <= ev[j][0] <= ev[i][0] + 2.5: show.add(j)
last = None
for j in sorted(show):
    t, s = ev[j]
    if last is not None and t - last > 3: print("  ...")
    last = t
    print(time.strftime("%H:%M:%S", time.gmtime(t)) + f".{int(t % 1 * 1000):03d}", s)
