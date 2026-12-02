import re, io, collections, sys
from datetime import datetime
L = io.open("debug.log", encoding="utf-8", errors="replace").read().splitlines()
i0 = max(i for i, l in enumerate(L) if "app launched 1.0 (215)" in l)
L = L[i0:]
def ts(l): return datetime.strptime(l[:23], "%Y-%m-%dT%H:%M:%S.%f")
cnt = collections.Counter(); notes = []; waits = collections.defaultdict(list); pend = {}
for l in L:
    m = re.search(r"watch: (wechat|wework): (.*)", l)
    if "by a window's top: pointer not seen there; nothing clicked" in l: cnt["any", "5 straight tap: pointer not seen, not clicked"] += 1
    if not m: continue
    app, s = m.group(1), m.group(2)
    if "quiet; back to the list" in s: pend.setdefault(app, ts(l)); cnt[app, "0 tries"] += 1
    if not s.startswith("back:"): continue
    if "straight to the arrow" in s and "seen on it" in s: cnt[app, "1 one move: on the arrow at the first look"] += 1
    elif "at rest at" in s and "clicked there" in s: cnt[app, "2 one move: at rest on the arrow, clicked there"] += 1; notes.append((l[11:19], app, s[6:90]))
    elif "after the short hop" in s and "on the arrow" in s: cnt[app, "3 a second move, then clicked"] += 1
    elif "then up to the arrow" in s: cnt[app, "3b from under the arrow (counted in 3)"] += 1
    elif "nothing clicked this round" in s: cnt[app, "4 not clicked this round"] += 1; notes.append((l[11:19], app, s[6:120]))
    if ("seen on it" in s or "on the arrow" in s) and app in pend:
        waits[app].append((ts(l) - pend.pop(app)).total_seconds())
for k in sorted(cnt): print(k[0], "|", k[1], "|", cnt[k])
for app, w in waits.items():
    w2 = sorted(w); print(app, "leave→back seconds: n", len(w), "median %.1f" % w2[len(w2)//2], "max %.1f" % w2[-1], "| over 10 s:", [round(x) for x in w if x > 10])
g = [re.search(r"ipad gain ([\d.]+) / ([\d.]+)", l) for l in L]; g = [(float(m.group(1)), float(m.group(2))) for m in g if m]
if g: print("gain changes:", len(g), "| x %.3f–%.3f" % (min(a for a, b in g), max(a for a, b in g)), "| y %.3f–%.3f" % (min(b for a, b in g), max(b for a, b in g)), "| last", g[-1], "| first", g[0])
else: print("gain changes: 0")
if "-v" in sys.argv:
    for n in notes: print("  ", n)
