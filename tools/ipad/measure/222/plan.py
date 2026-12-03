# plan.py: the board's stroke chopped as its firmware chops it (hid_bridge.ino v41, `round on`), the iPad's pointer
# gain at the fastest tracking speed as measured 12-03, and a curve planned to land where it is aimed.
import math, random

import json, os
_G = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gain.json")))
DELTA, SKEW = _G["delta"], _G["skew"]   # a move goes as if DELTA counts longer; off the axes a report goes a little differently
def gamma(c):                           # px a count at c counts a report: a table over the step, fitted to the hops kept
    K, tab = _G["K"], _G["tab"]
    if c <= K[0]: return tab[0] * c / K[0]
    for i in range(1, len(K)):
        if c <= K[i]: return tab[i - 1] + (tab[i] - tab[i - 1]) * (c - K[i - 1]) / (K[i] - K[i - 1])
    return tab[-1]
def skew(dx, dy):
    if dx == 0 and dy == 0: return 1.0
    t = math.atan2(abs(dy), abs(dx))
    return 1 - SKEW * math.sin(2 * t) ** 2

def chop(pieces, STEP=60, rem=(0, 0)):
    """pieces: [(dx, dy)] in app units. Returns (reports [(sx, sy)] in counts, step used, how many were full)."""
    length = sum(max(abs(x), abs(y)) for x, y in pieces) // 4
    step = max(2, min(STEP, length // 4))
    rx = ry = 0; bx, by = rem; out = []; full = 0
    for dx, dy in pieces:
        tx, ty = dx + bx, dy + by
        cx, cy = int(tx / 4), int(ty / 4)
        bx, by = tx - cx * 4, ty - cy * 4
        rx += cx; ry += cy
        while rx * rx + ry * ry >= step * step:
            ln = math.hypot(rx, ry)
            if ln > step: sx, sy = int(math.floor(rx * step / ln + 0.5)), int(math.floor(ry * step / ln + 0.5))
            else: sx, sy = rx, ry
            out.append((sx, sy)); full += 1; rx -= sx; ry -= sy
    if rx or ry: out.append((rx, ry))
    return out, step, full

def predict(reports, full):
    """Where the pointer goes (px), by the measured gain: each full report by its own length; the first as if DELTA longer."""
    x = y = 0.0
    for i, (sx, sy) in enumerate(reports):
        ln = math.hypot(sx, sy)
        g = gamma(ln) * skew(sx, sy) if i < full else 0.3      # the last, short one barely counts
        k = 1 + (DELTA / ln if i == 0 and ln > 0 else 0)
        x += sx * g * k; y += sy * g * k
    return x, y

def bezier(C, bow, side, a, n):
    """Pieces (app units, integers) of a cubic from 0 to C bowed `bow` of its length to `side`."""
    ln = math.hypot(*C); ux, uy = C[0] / ln, C[1] / ln
    off = (-uy * side * bow * ln, ux * side * bow * ln); z = 1 - a
    c1 = (C[0] * a + off[0], C[1] * a + off[1]); c2 = (C[0] * z + off[0], C[1] * z + off[1])
    out = []; last = (0, 0)
    for i in range(1, n + 1):
        t = i / n; u = 1 - t
        q = (3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t ** 3 * C[0], 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t ** 3 * C[1])
        q = (int(round(q[0])), int(round(q[1]))) if i < n else (int(round(C[0])), int(round(C[1])))
        if q != last: out.append((q[0] - last[0], q[1] - last[1]))
        last = q
    return out

def fit_bow(C, side, a, c, n, lo=0.02, hi=0.30):
    """The bow at which the stroke is just n full reports of c (its arc n * c counts); None when no bow in range is."""
    def full(b):
        pieces = bezier(C, b, side, a, max(8, int(math.hypot(*C) / 80)))
        reps, step, f = chop(pieces, STEP=c)
        return (f if step == c else -1), pieces, reps
    if full(lo)[0] >= n or full(hi)[0] < n: return None
    for _ in range(24):
        mid = (lo + hi) / 2
        if full(mid)[0] >= n: hi = mid
        else: lo = mid
    f, pieces, reps = full(hi)
    return (hi, pieces, reps) if f == n else None

def plan(D, rnd=random, most=None):
    """Curves for a move of D px (x, y): [(reports, err, step, pieces, predicted, tail, bow)], fastest first."""
    dist = math.hypot(*D); found = []
    if most is None: most = 8 if dist >= 110 else 12      # a short move may take a few more, smaller reports
    if dist < 30:                                          # a small correction: small reports, a little bow, no fitting of its arc
        for c in (6, 5, 4, 3, 2):
            chord = dist / gamma(c) - DELTA
            if chord < 4.2 * c or chord > 13 * c: continue
            for _ in range(6):
                bow = rnd.uniform(0.10, 0.22); side = rnd.choice((-1, 1)); a = rnd.uniform(0.25, 0.38)
                C = (D[0] / dist * chord * 4, D[1] / dist * chord * 4); ok = True
                for _ in range(5):
                    pieces = bezier(C, bow, side, a, 8)
                    reps, step, full = chop(pieces, STEP=c)
                    if step != c: ok = False; break
                    px = predict(reps, full)
                    C = (C[0] + (D[0] - px[0]) / gamma(c) * 4, C[1] + (D[1] - px[1]) / gamma(c) * 4)
                if not ok: continue
                pieces = bezier(C, bow, side, a, 8)
                reps, step, full = chop(pieces, STEP=c)
                if step != c: continue
                px = predict(reps, full); err = math.hypot(px[0] - D[0], px[1] - D[1])
                tail = math.hypot(*reps[-1]) if len(reps) > full else 0.0
                if err <= 2.5: found.append((full, err, c, pieces, px, tail, bow * side))
            if found: break
        found.sort(key=lambda b: (b[0], b[1]))
        return found
    for c in range(60, 2, -1):
        chord = dist / gamma(c) - DELTA                     # counts
        if chord < 3.5 * c: continue
        for n in range(max(5, math.ceil(chord / c)), most + 1):
            if n * c > chord * 1.2: break
            first = rnd.choice((-1, 1))
            for side in (first, -first, first, -first):      # either side, two bulges each: the first that fits
                a = rnd.uniform(0.25, 0.38)
                C = (D[0] / dist * chord * 4, D[1] / dist * chord * 4)
                got = None
                for _ in range(4):                          # the aim moved till the prediction lands on D
                    got = fit_bow(C, side, a, c, n)
                    if got is None: break
                    bow, pieces, reps = got
                    px = predict(reps, n)
                    C = (C[0] + (D[0] - px[0]) / gamma(c) * 4, C[1] + (D[1] - px[1]) / gamma(c) * 4)
                if got is None: continue
                got = fit_bow(C, side, a, c, n)
                if got is None: continue
                bow, pieces, reps = got
                tail = math.hypot(*reps[-1]) if len(reps) > n else 0.0
                px = predict(reps, n)
                err = math.hypot(px[0] - D[0], px[1] - D[1])
                if tail <= 2.0 and err <= 3.5:
                    found.append((n, err, c, pieces, px, tail, bow * side)); break
        if len(found) >= 6: break
    found.sort(key=lambda b: (b[0], b[1]))
    return found

if __name__ == "__main__":
    random.seed(1)
    for D in [(200, 0), (300, -150), (-250, 250), (60, 20), (450, -300)]:
        f = plan(D)
        if not f: print(D, "no plan"); continue
        b = f[0]
        print(D, "plans", len(f), "| reports", b[0], "step", b[2], "tail %.1f" % b[5], "bow %+.2f" % b[6], "pred %.1f %.1f" % b[4], "pieces", len(b[3]))
