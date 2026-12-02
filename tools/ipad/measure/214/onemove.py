"""One move to a back arrow from where the pointer rests, with a fixed gain: where does it land? (214 on the iPad, 12-02;
the watch off; nothing is clicked by the arrow unless `click` is given, and then only with the tip in the box.)
Each trial: Echo's own tap on a blank place (sets where Echo reckons the pointer) -> a move to a start place -> the place
seen at rest -> ONE move to the arrow's aim, its units from the place seen and the gain -> the place seen at rest.
Usage: onemove.py <out.json> <gain x> <gain y> <n per arrow> [click]"""
import asyncio, io, json, os, sys, time
sys.path.insert(0, "E:/AgentStorage/esp32/iphone-agent-build13/tools/ipad")
sys.path.insert(0, "E:/AgentStorage/esp32/iphone-agent-build13/tools/ipad/measure")
import lan_usb_ipad as m
from echo_eye import seen_pointer
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8")
OUT, GX, GY, N = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), int(sys.argv[4])
CLICK = len(sys.argv) > 5 and sys.argv[5] == "click"
K, D0 = (float(sys.argv[6]), float(sys.argv[7])) if len(sys.argv) > 7 else (0.0, 0.0)


def units(d, span, g):
    """A move of d (screen fraction) in board units: the gain, and K more per unit past D0 (long moves fall short)."""
    u = d * span * g
    return round(u * (1 + min(0.015, K * max(0.0, abs(u) - D0))))
SW, SH = 5854, 7626
OFF = (0.0115, 0.0075)
ARROW = {"wx": (0.030, 0.050), "wk": (0.531, 0.051)}
BLANK = {"wx": (0.25, 0.79), "wk": (0.25, 0.79)}          # WeChat's list under its last row: a click there does nothing
ROW = {"wx": (0.25, 0.170), "wk": (0.76, 0.202)}
STARTS = {"wx": [(0.24, 0.90), (0.64, 0.83), (0.30, 0.55), (0.70, 0.40)],   # its own field, WeCom's field, mid screen
          "wk": [(0.64, 0.83), (0.24, 0.90), (0.72, 0.55), (0.30, 0.40)]}
BOX = (0.028, 0.014, 0.0085, 0.010)


def aim_of(side):
    ax, ay = ARROW[side]
    return (max(ax + 0.003 - OFF[0], 0.02), ay + 0.004 - OFF[1])


def in_box(side, tip):
    ax, ay = ARROW[side]
    return -BOX[0] <= tip[0] - ax <= BOX[1] and -BOX[2] <= tip[1] - ay <= BOX[3]


async def frame():
    st, jpg = await m.call("GET", "/frame", None, timeout=20)
    return Image.open(io.BytesIO(jpg)).convert("RGB") if st == 200 else None


async def board(cmd):
    st, body = await m.call("POST", "/board", {"cmd": cmd}, timeout=30)
    if st != 200: raise SystemExit(f"board {cmd}: HTTP {st}")


async def gesture(d):
    st, body = await m.call("POST", "/gesture", d, timeout=60)
    return body.decode("utf-8", "replace")[:80] if st == 200 else f"HTTP {st}"


async def at_rest(wait=0.45):
    """The tip seen at one place in two frames 0.3 s apart (None when not seen)."""
    await asyncio.sleep(wait)
    last = None
    for _ in range(6):
        im = await frame()
        p = seen_pointer(im, top=0.0) if im else None
        tip = p[0] if p else None
        if tip and last and abs(tip[0] - last[0]) <= 0.004 and abs(tip[1] - last[1]) <= 0.004:
            return tip
        last = tip
        await asyncio.sleep(0.3)
    return None


def on_list(side, im):
    W, H = im.size
    x0, x1 = (0.040, 0.080) if side == "wx" else (0.530, 0.570)
    n = 0
    for x in range(int(x0 * W), int(x1 * W)):
        for y in range(int(0.822 * H), int(0.852 * H)):
            r, g, b = im.getpixel((x, y))
            if side == "wx" and g > 150 and r < 90 and b < 140: n += 1
            if side == "wk" and b > 200 and r < 90 and g < 170: n += 1
    return n > 200


async def main():
    rows = []
    for i in range(N):
        for side in ("wx", "wk"):
            if CLICK:                         # the chat open first, so the arrow is there to click
                await gesture({"do": "tap", "x": ROW[side][0], "y": ROW[side][1], "aim": True})
                await asyncio.sleep(2.2)
            else:
                await gesture({"do": "tap", "x": BLANK[side][0], "y": BLANK[side][1], "aim": True})
            p0 = await at_rest(0.2)
            if not p0:
                await board("move 40 40"); p0 = await at_rest(0.3)
            if not p0:
                print(side, i, "pointer not seen after Echo's tap; skipped"); continue
            sx, sy = STARTS[side][i % len(STARTS[side])]
            await board(f"move {round((sx - p0[0]) * SW * GX)} {round((sy - p0[1]) * SH * GY)}")
            s = await at_rest()
            if not s:
                print(side, i, "pointer not seen at the start; skipped"); continue
            ax, ay = aim_of(side)
            ux, uy = units(ax - s[0], SW, GX), units(ay - s[1], SH, GY)
            t = time.time()
            await board(f"move {ux} {uy}")
            e = await at_rest(0.35)
            took = time.time() - t
            rec = {"side": side, "start": s, "aim": (ax, ay), "units": (ux, uy), "end": e}
            if e:
                moved = (e[0] - s[0], e[1] - s[1])
                rec["err"] = (e[0] - ax, e[1] - ay)
                rec["gain"] = (ux / (SW * moved[0]) if abs(moved[0]) > 0.1 else None, uy / (SH * moved[1]) if abs(moved[1]) > 0.1 else None)
                rec["in_box"] = in_box(side, e)
                line = (f"{side} from ({s[0]:.3f}, {s[1]:.3f}) one move {ux} {uy} -> ({e[0]:.4f}, {e[1]:.4f}), off the aim ({rec['err'][0]:+.4f}, {rec['err'][1]:+.4f}), "
                        f"{'IN the box' if rec['in_box'] else 'out of the box'}, true gain " + " / ".join(f"{g:.3f}" if g else "-" for g in rec["gain"]))
                if CLICK and rec["in_box"]:
                    await board("click"); await asyncio.sleep(1.4)
                    im = await frame(); rec["back"] = bool(im and on_list(side, im))
                    line += " | clicked -> " + ("BACK" if rec["back"] else "still in the chat")
                print(line, flush=True)
            else:
                print(f"{side} from ({s[0]:.3f}, {s[1]:.3f}) one move {ux} {uy} -> NOT SEEN at rest", flush=True)
            if CLICK:
                im = await frame()
                if im and not on_list(side, im):
                    a = ARROW[side]
                    await gesture({"do": "tap", "x": a[0] + 0.003, "y": a[1] + 0.004, "aim": True}); await asyncio.sleep(1.5)
            rows.append(rec)
            json.dump(rows, open(OUT, "w"))
    done = [r for r in rows if r.get("end")]
    print(f"moves {len(rows)}, seen at rest {len(done)}, in the box {sum(r['in_box'] for r in done)}" + (f", clicked {sum('back' in r for r in done)}, back {sum(bool(r.get('back')) for r in done)}" if CLICK else ""))
    for k, name in ((0, "x"), (1, "y")):
        v = sorted(r["err"][k] for r in done)
        gs = sorted(r["gain"][k] for r in done if r["gain"][k])
        if v: print(f"  {name}: off the aim {v[0]:+.4f} … {v[-1]:+.4f} (median {v[len(v)//2]:+.4f}); true gain {gs[0]:.3f} … {gs[-1]:.3f} (median {gs[len(gs)//2]:.3f})" if gs else f"  {name}: off the aim {v[0]:+.4f} … {v[-1]:+.4f}")

asyncio.run(main())
