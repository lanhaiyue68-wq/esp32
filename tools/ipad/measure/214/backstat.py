import re, sys, io, collections
from datetime import datetime
L = io.open("debug.log", encoding="utf-8", errors="replace").read().splitlines()
i0 = max(i for i, l in enumerate(L) if "app launched 1.0 (214)" in l)
L = L[i0:]
def ts(l): return datetime.strptime(l[:23], "%Y-%m-%dT%H:%M:%S.%f")
cnt = collections.Counter(); rej = []; acc = []; waits = collections.defaultdict(list); pend = {}
ARROW = {"wechat": (0.030, 0.050), "wework": (0.531, 0.051)}
for l in L:
    m = re.search(r"watch: (wechat|wework): (.*)", l)
    if not m: continue
    app, s = m.group(1), m.group(2)
    if "quiet; back to the list" in s: pend.setdefault(app, ts(l)); cnt[app, "tries"] += 1
    if s.startswith("back: straight to the arrow") and "seen on it" in s: cnt[app, "direct"] += 1
    r = re.search(r"back: after the short hop to \(([\d.]+), ([\d.]+)\) the pointer (?:is )?(?:seen at \(([\d.]+), ([\d.]+)\)|not seen)(.*)", s)
    if r:
        seen = (float(r.group(3)), float(r.group(4))) if r.group(3) else None
        ok = "on the arrow" in r.group(5)
        a = ARROW[app]
        d = None if not seen else (round(seen[0] - a[0], 3), round(seen[1] - a[1], 3))
        if ok: cnt[app, "hop ok"] += 1; acc.append((app, d))
        elif seen: cnt[app, "hop seen, off"] += 1; rej.append((l[11:19], app, seen, d))
        else: cnt[app, "hop not seen"] += 1; rej.append((l[11:19], app, None, None))
    if ("seen on it" in s or "on the arrow" in s) and s.startswith("back:") and app in pend:
        waits[app].append((ts(l) - pend.pop(app)).total_seconds())
for l in L:
    if "by a window's top: pointer not seen there; nothing clicked" in l: cnt["any", "top tap not seen"] += 1
for k in sorted(cnt): print(k, cnt[k])
for app, w in waits.items():
    w2 = sorted(w); print(app, "leave→back seconds: n", len(w), "median", w2[len(w2)//2], "max", w2[-1], "over10s", sum(x > 10 for x in w), [round(x) for x in w if x > 10])
print("rejected:"); [print("  ", r) for r in rej]
print("accepted offsets (seen - arrow):", acc)
