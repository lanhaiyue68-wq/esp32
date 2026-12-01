"""A Python copy of Echo's Vision.seenPointer (redPointer, then ringPointer), Vision.swift 350-515, for a PIL image."""
import math

def _grid(img):
    w, h = img.size
    return w, h, img.load()

def red_pointer(img, near=None, window=1.0, top=0.03):
    w, h, px = _grid(img)
    s = 2; gw, gh = w // s, h // s
    if gw <= 10 or gh <= 10: return None
    mask = bytearray(gw * gh)
    for gy in range(int(top * gh), gh):
        row = gy * gw
        y = gy * s
        for gx in range(gw):
            r, g, b = px[gx * s, y][:3]
            if r > 180 and g < 120 and b < 130 and r - g > 90: mask[row + gx] = 1
    k = w / 960
    seen = bytearray(gw * gh)
    best = None
    for start in range(gw * gh):
        if not mask[start] or seen[start]: continue
        stack = [start]; seen[start] = 1
        count = 0; minX = 10**9; maxX = 0; minY = 10**9; maxY = 0; tip = start; tipSum = 10**9
        while stack:
            c = stack.pop(); count += 1
            cx, cy = c % gw, c // gw
            minX = min(minX, cx); maxX = max(maxX, cx); minY = min(minY, cy); maxY = max(maxY, cy)
            if cx + cy < tipSum: tipSum, tip = cx + cy, c
            for n in (c - 1 if cx > 0 else -1, c + 1 if cx < gw - 1 else -1, c - gw, c + gw):
                if 0 <= n < gw * gh and mask[n] and not seen[n]:
                    seen[n] = 1; stack.append(n)
        bw, bh, n = (maxX - minX + 1) * s, (maxY - minY + 1) * s, count * s * s
        cut = minX == 0 or maxX == gw - 1
        if not ((12 if cut else 22) * k <= bw <= 80 * k and 28 * k <= bh <= 95 * k
                and (150 if cut else 250) * k * k <= n <= 2000 * k * k and n <= 0.6 * bw * bh
                and not mask[((minY + maxY) // 2) * gw + (minX + maxX) // 2]): continue
        p = (((tip % gw) * s + 2 * k) / w, ((tip // gw) * s + 2 * k) / h)
        d = math.hypot(p[0] - near[0], p[1] - near[1]) if near else 0
        if near and (abs(p[0] - near[0]) > window or abs(p[1] - near[1]) > window): continue
        if best is None or d < best[1]: best = (p, d, ((minX + maxX + 1) * s / 2 / w, (minY + maxY + 1) * s / 2 / h))
    return best

def _hue(r, g, b):
    mx, mn = max(r, g, b), min(r, g, b); d = mx - mn
    if d <= 0: return 0.0
    if mx == r: hh = math.fmod((g - b) / d, 6)
    elif mx == g: hh = (b - r) / d + 2
    else: hh = (r - g) / d + 4
    return math.fmod(hh * 60 + 360, 360)

def ring_pointer(img, near=None, window=1.0, top=0.03):
    w, h, px = _grid(img)
    s = 2; gw, gh = w // s, h // s
    if gw <= 10 or gh <= 10: return None
    k = w / 960
    sat = bytearray(gw * gh); strong = bytearray(gw * gh); hues = [0.0] * (gw * gh)
    for gy in range(int(top * gh), gh):
        y = gy * s
        for gx in range(gw):
            r, g, b = px[gx * s, y][:3]
            mx, mn = max(r, g, b), min(r, g, b)
            if mx > 120 and mx - mn > 100:
                i = gy * gw + gx
                sat[i] = 1; hues[i] = _hue(r, g, b); strong[i] = 1 if mx - mn > 150 else 0
    def apart(a, b):
        d = math.fmod(abs(a - b), 360); return min(d, 360 - d)
    def lum(x, y):
        r, g, b = px[min(w - 1, max(0, int(x))), min(h - 1, max(0, int(y)))][:3]
        return 0.299 * r + 0.587 * g + 0.114 * b
    seen = bytearray(gw * gh)
    best = None
    for start in range(gw * gh):
        if not strong[start] or seen[start]: continue
        seed = hues[start]
        stack = [start]; cells = []; seen[start] = 1
        minX = 10**9; maxX = 0; minY = 10**9; maxY = 0
        while stack:
            c = stack.pop(); cells.append(c)
            cx, cy = c % gw, c // gw
            minX = min(minX, cx); maxX = max(maxX, cx); minY = min(minY, cy); maxY = max(maxY, cy)
            for n in (c - 1 if cx > 0 else -1, c + 1 if cx < gw - 1 else -1, c - gw, c + gw):
                if 0 <= n < gw * gh and sat[n] and not seen[n] and apart(hues[n], seed) < 25:
                    seen[n] = 1; stack.append(n)
        bw, bh = (maxX - minX + 1) * s, (maxY - minY + 1) * s
        if not (24 * k <= bw <= 48 * k and 24 * k <= bh <= 48 * k and abs(bw - bh) <= 0.15 * max(bw, bh)): continue
        cx, cy, r = (minX + maxX + 1) / 2 * s, (minY + maxY + 1) / 2 * s, max(bw, bh) / 2
        band = 0; eighths = set()
        for c in cells:
            dx, dy = (c % gw) * s + 1 - cx, (c // gw) * s + 1 - cy; d = math.hypot(dx, dy)
            if 0.5 * r <= d <= 1.15 * r: band += 1
            eighths.add(int((math.atan2(dy, dx) + math.pi) / (2 * math.pi) * 8) % 8)
        n, area = len(cells) * s * s, math.pi * r * r
        if not (band >= 0.97 * len(cells) and len(eighths) == 8 and 0.15 * area <= n <= 0.7 * area): continue
        inner = innerOfIt = 0; r4 = 0.4 * r
        for gy in range(max(0, int((cy - r4) / s)), min(gh - 1, int((cy + r4) / s)) + 1):
            for gx in range(max(0, int((cx - r4) / s)), min(gw - 1, int((cx + r4) / s)) + 1):
                if math.hypot(gx * s + 1 - cx, gy * s + 1 - cy) < r4:
                    inner += 1
                    if sat[gy * gw + gx] and apart(hues[gy * gw + gx], seed) < 25: innerOfIt += 1
        if not (inner > 0 and innerOfIt < 0.1 * inner): continue
        inside = []; ri = int(r4)
        for dx in range(-ri, ri + 1, 2):
            for dy in range(-ri, ri + 1, 2):
                if dx * dx + dy * dy < r4 * r4: inside.append(lum(cx + dx, cy + dy))
        around = [lum(cx + 1.4 * r * math.cos(a / 16 * 2 * math.pi), cy + 1.4 * r * math.sin(a / 16 * 2 * math.pi)) for a in range(16)]
        if not inside: continue
        li, lo = sum(inside) / len(inside), sum(around) / len(around)
        if not (li < 190 or li < 0.85 * lo): continue
        p = (cx / w, cy / h)
        if near and (abs(p[0] - near[0]) > window or abs(p[1] - near[1]) > window): continue
        d = math.hypot(p[0] - near[0], p[1] - near[1]) if near else 0
        if best is None or d < best[1]: best = (p, d, p)
    return best

def seen_pointer(img, near=None, window=1.0, top=0.03):
    """(point Echo takes, which finder, the patch's centre) or None."""
    b = red_pointer(img, near, window, top)
    if b: return b[0], "red", b[2]
    b = ring_pointer(img, near, window, top)
    if b: return b[0], "ring", b[2]
    return None
