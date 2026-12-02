"""218's windowTop, second rule: light at the screen's top -> 0 for sure; else a row within 0.08 of the top where the
wallpaper (not window) turns into window (light, no colour) that stays window for 40 rows, on 70% of the columns."""
def top(px, w, h, a, b):
    span = b - a
    def window(x, y):
        r, g, bb = px[x, y]; return max(r, g, bb) - min(r, g, bb) < 40 and (r * 3 + g * 6 + bb) // 10 >= 170
    xs = list(range(a + span // 10, b - span // 10, max(1, span // 40)))
    if len(xs) < 8: return "unsure"
    need = (len(xs) * 7 + 9) // 10
    def share(y): return sum(window(x, y) for x in xs)
    if all(share(y) >= need for y in range(0, 4)): return 0
    limit, run = int(0.08 * h), max(8, h // 32)
    for y in range(2, limit):
        if share(y) >= need and share(y - 2) <= len(xs) - need and all(share(k) >= need for k in range(y, y + run, 4)):
            return y
    return "unsure"
