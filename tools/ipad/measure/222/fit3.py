# fit3.py: the gain as a table over the step (knots), fitted to every hop kept in run2.jsonl; writes gain.json for plan.py
import json, math
import plan
def minimize(f, x0, args=(), method=None, options=None):
    # a small Nelder-Mead
    n = len(x0); pts = [list(x0)]
    for i in range(n):
        p = list(x0); p[i] = p[i] * 1.15 + (0.01 if p[i] == 0 else 0); pts.append(p)
    vals = [f(p, *args) for p in pts]
    for it in range((options or {}).get("maxiter", 3000)):
        order = sorted(range(n + 1), key=lambda i: vals[i]); pts = [pts[i] for i in order]; vals = [vals[i] for i in order]
        if abs(vals[-1] - vals[0]) < 1e-4: break
        c = [sum(p[j] for p in pts[:-1]) / n for j in range(n)]
        xr = [c[j] + (c[j] - pts[-1][j]) for j in range(n)]; fr = f(xr, *args)
        if fr < vals[0]:
            xe = [c[j] + 2 * (c[j] - pts[-1][j]) for j in range(n)]; fe = f(xe, *args)
            pts[-1], vals[-1] = (xe, fe) if fe < fr else (xr, fr)
        elif fr < vals[-2]: pts[-1], vals[-1] = xr, fr
        else:
            xc = [c[j] + 0.5 * (pts[-1][j] - c[j]) for j in range(n)]; fc = f(xc, *args)
            if fc < vals[-1]: pts[-1], vals[-1] = xc, fc
            else:
                for i in range(1, n + 1):
                    pts[i] = [pts[0][j] + 0.5 * (pts[i][j] - pts[0][j]) for j in range(n)]; vals[i] = f(pts[i], *args)
    class R: pass
    r = R(); r.x = pts[0]; r.fun = vals[0]; return r

rows = [json.loads(l) for l in open("run2.jsonl", encoding="utf-8")]
data = [(plan.chop([tuple(p) for p in r["pieces"]], STEP=r["step"]), r["got"]) for r in rows]
K = [8, 16, 24, 32, 40, 48, 56, 62]
def g_at(tab, v):
    if v <= K[0]: return tab[0] * v / K[0]
    for i in range(1, len(K)):
        if v <= K[i]: return tab[i - 1] + (tab[i] - tab[i - 1]) * (v - K[i - 1]) / (K[i] - K[i - 1])
    return tab[-1]
def model(p, reps, full):
    tab, delta, sk = p[:len(K)], p[len(K)], p[len(K) + 1]
    x = y = 0.0
    for i, (sx, sy) in enumerate(reps):
        ln = math.hypot(sx, sy)
        if ln == 0: continue
        t = math.atan2(abs(sy), abs(sx))
        g = g_at(tab, ln) * (1 - sk * math.sin(2 * t) ** 2) if i < full else 0.3
        k = 1 + (delta / ln if i == 0 else 0)
        x += sx * g * k; y += sy * g * k
    return x, y
def cost(p):
    return sum((model(p, reps, full)[0] - got[0]) ** 2 + (model(p, reps, full)[1] - got[1]) ** 2 for (reps, step, full), got in data)
p0 = [0.0103 + 0.0438 * k for k in K] + [21.6, -0.0155]
r = minimize(cost, p0, options={"maxiter": 20000})
p = r.x
errs = sorted(math.hypot(model(p, reps, full)[0] - got[0], model(p, reps, full)[1] - got[1]) for (reps, step, full), got in data)
print(len(data), "hops; table", " ".join("%d:%.3f" % (k, v) for k, v in zip(K, p)), "delta %.1f skew %.4f" % (p[len(K)], p[len(K) + 1]))
print("rms %.1f median %.1f within 7.7: %d/%d worst %.1f" % ((sum(e * e for e in errs) / len(errs)) ** 0.5, errs[len(errs) // 2], sum(e <= 7.7 for e in errs), len(errs), errs[-1]))
json.dump({"K": K, "tab": list(p[:len(K)]), "delta": p[len(K)], "skew": p[len(K) + 1]}, open("gain.json", "w"))
