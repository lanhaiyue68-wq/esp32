import io, re, statistics as st
L = io.open("debug.log", encoding="utf-8", errors="replace").read().splitlines()
i0 = max(i for i, l in enumerate(L) if "app launched 1.0 (214)" in l)
L = L[i0:]
rows = []
for i, l in enumerate(L):
    m = re.search(r"aim \((0\.022|0\.523), (0\.04[78])\): (seen at|verified at) \(([\d.]+), ([\d.]+)\)", l)
    if not m: continue
    T = (float(m.group(1)), float(m.group(2))); E = (float(m.group(4)), float(m.group(5)))
    S = None
    for k in range(i - 1, max(i - 12, 0), -1):
        h = re.search(r"tap \(([\d.]+), ([\d.]+)\): hop \d from \(([\d.]+), ([\d.]+)\)", L[k])
        if h and abs(float(h.group(1)) - T[0]) < 0.01 and abs(float(h.group(2)) - T[1]) < 0.01:
            S = (float(h.group(3)), float(h.group(4))); break
    rows.append((l[11:19], "wx" if T[0] < 0.1 else "wk", m.group(3)[:4], S, T, E))
for side in ("wx", "wk"):
    R = [r for r in rows if r[1] == side and r[3]]
    fx = [(r[5][0] - r[3][0]) / (r[4][0] - r[3][0]) for r in R if abs(r[4][0] - r[3][0]) > 0.15]
    fy = [(r[5][1] - r[3][1]) / (r[4][1] - r[3][1]) for r in R if abs(r[4][1] - r[3][1]) > 0.15]
    ex = [r[5][0] - r[4][0] for r in R]; ey = [r[5][1] - r[4][1] for r in R]
    print(side, "first moves with a known start:", len(R), "| read as on target:", sum(r[2] == "veri" for r in R))
    if fx: print("   share of the way gone, x: median %.3f (%.3f–%.3f) n=%d" % (st.median(fx), min(fx), max(fx), len(fx)))
    if fy: print("   share of the way gone, y: median %.3f (%.3f–%.3f) n=%d" % (st.median(fy), min(fy), max(fy), len(fy)))
    print("   end minus aim: x median %+.3f (%+.3f…%+.3f), y median %+.3f (%+.3f…%+.3f)" % (st.median(ex), min(ex), max(ex), st.median(ey), min(ey), max(ey)))
print("no start line found for", sum(1 for r in rows if not r[3]), "of", len(rows))
for r in rows[-6:]: print(r)
