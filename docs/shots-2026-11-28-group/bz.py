"""bz.py tap <x> <y> [tolx toly] | find   (screen fractions)
Every move is one cubic Bezier from where the pointer is seen (red ring) straight to the target: random bow (8-16 %),
random side, random bulge point, random piece count; sent as one `stroke` through Echo's /board (Echo tracks padPos).
Short moves are lengthened like CommandChannel.padShort (iPadOS acceleration). The click only when the pointer is seen
within the tolerance; otherwise one more (curved) move from where it is seen, then nothing blind."""
import asyncio, io, json, math, os, random, sys, time
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as m  # noqa: E402
from PIL import Image  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
STATE = os.path.join(HERE, "bzstate.json")
W, H = 6000, 7900  # app units per screen (from 195's log: move -472 428 / -301 559 against seen starts)
SHORT = [(0, 0), (1, 80), (36, 80), (52, 95), (60, 105), (78, 126), (118, 166), (142, 196), (166, 240), (202, 284),
         (268, 359), (347, 445), (455, 526), (564, 594), (657, 667)]
sys.stdout.reconfigure(encoding="utf-8")


def state():
    try:
        return json.load(open(STATE))
    except Exception:
        return {"kx": 0.962, "ky": 1.0}


def save(s):
    json.dump(s, open(STATE, "w"))


async def frame():
    st, jpg = await m.call("GET", "/frame")
    return Image.open(io.BytesIO(jpg)).convert("RGB") if st == 200 else None


def ring(img):
    """The pointer: a hollow red ring ~30-48 px across with a grey middle."""
    w, h = img.size
    px = img.load()
    step = 2
    red = set()
    for y in range(int(h * 0.03), int(h * 0.90), step):
        for x in range(0, w, step):
            r, g, b = px[x, y]
            if r > 185 and g < 95 and b < 95:
                red.add((x, y))
    seen, best = set(), None
    for p in red:
        if p in seen:
            continue
        comp, todo = [], [p]
        seen.add(p)
        while todo:
            q = todo.pop()
            comp.append(q)
            for dx in (-step, 0, step):
                for dy in (-step, 0, step):
                    n = (q[0] + dx, q[1] + dy)
                    if n in red and n not in seen:
                        seen.add(n)
                        todo.append(n)
        xs, ys = [c[0] for c in comp], [c[1] for c in comp]
        bw, bh = max(xs) - min(xs), max(ys) - min(ys)
        if not (24 <= bw <= 56 and 24 <= bh <= 56):
            continue
        cx, cy = (max(xs) + min(xs)) // 2, (max(ys) + min(ys)) // 2
        r, g, b = px[cx, cy]
        if r > 185 and g < 95:  # filled: a badge
            continue
        best = (cx / w, cy / h)
    return best


def lengthened(L):
    if L >= SHORT[-1][0]:
        return 1.0
    for (a, sa), (b, sb) in zip(SHORT, SHORT[1:]):
        if b >= L:
            return (sa + (sb - sa) * (L - a) / (b - a)) / L if L > 0 else 1.0
    return 1.0


def stroke(dx, dy):
    L = math.hypot(dx, dy)
    k = lengthened(L)
    ex, ey = dx * k, dy * k
    ux, uy = ex / math.hypot(ex, ey), ey / math.hypot(ex, ey)
    a = random.uniform(0.22, 0.40)
    z = 1 - random.uniform(0.22, 0.40)
    bow = math.hypot(ex, ey) * random.uniform(0.08, 0.16) * random.choice((-1, 1))
    off = (-uy * bow, ux * bow)
    # 188: a bowed move lands ~0.10 of the bow toward it; aim against that
    tx, ty = ex - 0.10 * off[0], ey - 0.10 * off[1]
    c1 = (tx * a + off[0], ty * a + off[1])
    c2 = (tx * z + off[0], ty * z + off[1])
    n = max(6, min(30, int(math.hypot(ex, ey) / 70 * random.uniform(0.85, 1.15))))
    pts, last, pieces = [], (0, 0), []
    for i in range(1, n + 1):
        t = i / n
        u = 1 - t
        bx = 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t ** 3 * tx
        by = 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t ** 3 * ty
        q = (round(bx), round(by))
        if q != last:
            pieces.append(f"{q[0] - last[0]} {q[1] - last[1]}")
        last = q
    return "stroke " + " ".join(pieces), abs(bow) / math.hypot(ex, ey)


async def board(cmd):
    st, body = await m.call("POST", "/board", {"cmd": cmd})
    return st, body.decode("utf-8", "replace")


async def go():
    what = sys.argv[1]
    img = await frame()
    at = ring(img)
    if what == "find":
        print("pointer", at)
        return
    tx, ty = float(sys.argv[2]), float(sys.argv[3])
    tol = (float(sys.argv[4]), float(sys.argv[5])) if len(sys.argv) > 5 else (0.02, 0.010)
    s = state()
    seen = at is not None  # only a pointer seen in this frame may be clicked in place
    if at is None and s.get("last"):
        at = tuple(s["last"])
        print(f"pointer faded: starting from where it was last seen ({at[0]:.3f},{at[1]:.3f})")
    if at is None:
        print("pointer not seen: nothing moved")
        return 1
    for attempt in range(2):
        dx, dy = (tx - at[0]) * W * s["kx"], (ty - at[1]) * H * s["ky"]
        if seen and abs(tx - at[0]) <= tol[0] and abs(ty - at[1]) <= tol[1]:
            break
        if abs(dx) < 8 and abs(dy) < 8:  # faded on the spot: a small curve brings it back into sight
            dx = 8 if dx >= 0 else -8
        cmd, bowf = stroke(round(dx), round(dy))
        st, rep = await board(cmd)
        print(f"curve {attempt + 1}: from ({at[0]:.3f},{at[1]:.3f}) bow {bowf:.0%} pieces {cmd.count(' ') // 2} -> {rep[:60]}")
        time.sleep(0.5)
        was = at
        at = ring(await frame())
        if at is None:
            print("pointer not seen after the move: no click")
            return 1
        # learn the gain per axis from long enough hops
        for ax, i, span in (("kx", 0, tx - was[0]), ("ky", 1, ty - was[1])):
            moved = at[i] - was[i]
            if abs(span) >= 0.05 and abs(moved) >= 0.04 and 0.8 < span / moved < 1.25:
                s[ax] = max(0.8, min(1.25, 0.7 * s[ax] + 0.3 * s[ax] * span / moved))
        s["last"] = at
        seen = True
        save(s)
        print(f"  seen at ({at[0]:.3f},{at[1]:.3f}); off ({at[0] - tx:+.3f},{at[1] - ty:+.3f})")
    if seen and abs(tx - at[0]) <= tol[0] and abs(ty - at[1]) <= tol[1]:
        st, rep = await board("click")
        print("click", rep[:40])
        return 0
    print("not on the target after two curves: no click")
    return 1


sys.exit(asyncio.run(go()) or 0)
