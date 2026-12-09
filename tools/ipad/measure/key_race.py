"""key_race.py <trials per gap> <gap ms>...: does a board key (cmd+a, backspace) sent right before 小藍's keyboard
types land after the typed text? (12-09, Echo 238: a message went out without its last letter.) With a chat open,
小藍's keyboard up and its field empty; the watch off. For each gap: cmd+a, then backspace is sent and, `gap` ms
after the backspace's request started, a text is typed (no return: nothing is sent). 0.9 s later the field is read
off the screen: whole, short of its end, empty, or something else. The field is emptied after each. `field y0 y1`
and `x0 x1` (screen fractions) by --band y0 y1 x0 x1; WeChat's field with the keyboard up by default.
"""
import asyncio, json, os, re, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path = [p for p in sys.path if os.path.abspath(p or ".") != HERE]
sys.path.insert(0, os.path.dirname(HERE))
import lan_usb_ipad as L  # noqa: E402

args = sys.argv[1:]
band = (0.700, 0.740, 0.05, 0.36)
if "--band" in args:
    i = args.index("--band")
    band = tuple(float(x) for x in args[i + 1:i + 5])
    args = args[:i] + args[i + 5:]
DRAFT = "--draft" in args  # a draft of two lines is in the field first, as after a send that failed
args = [x for x in args if x != "--draft"]
TRIALS = int(args[0])
GAPS = [int(x) for x in args[1:]]
WORDS = "甲乙丙丁戊己庚"


async def g(body, timeout=30):
    t = time.time()
    s, p = await L.call("POST", "/gesture", body, timeout=timeout)
    return (json.loads(p) if s == 200 else {"http": s}), t, time.time()


async def field():
    s, p = await L.call("GET", "/ocr", timeout=30)
    out = []
    for r in json.loads(p)["rows"]:
        for x in r:
            m = re.match(r"(.*) @([\d.]+),([\d.]+) ([\d.]+)x([\d.]+)$", x)
            if m and band[0] <= float(m.group(3)) <= band[1] and band[2] <= float(m.group(2)) <= band[3]:
                out.append((float(m.group(2)), m.group(1)))
    return "".join(t for _, t in sorted(out)).replace(" ", "")


async def main():
    tally = {}
    n = 0
    for gap in GAPS:
        for _ in range(TRIALS):
            n += 1
            text = "竞%02d%s" % (n % 100, WORDS)
            if DRAFT:
                await g({"do": "type", "text": "草稿甲乙丙丁戊己庚辛壬癸，草稿子丑寅卯辰巳午未！"})
                await asyncio.sleep(0.3)
            await g({"do": "key", "combo": "cmd+a"})

            async def later():
                await asyncio.sleep(gap / 1000)
                return await g({"do": "type", "text": text})
            (kb, k0, k1), (ty, t0, t1) = await asyncio.gather(g({"do": "key", "combo": "backspace"}), later())
            await asyncio.sleep(0.9)
            got = await field()
            kind = "whole" if got == text else "empty" if got == "" else "short" if text.startswith(got) and len(got) >= 3 else "other"
            tally.setdefault(gap, []).append(kind)
            print("gap %3d ms: backspace %3d ms, type asked %+4d ms after it was answered, took %4d ms -> %s%s"
                  % (gap, (k1 - k0) * 1000, (t0 - k1) * 1000, (t1 - t0) * 1000, kind, "" if kind == "whole" else " (" + got + ")"))
            await g({"do": "key", "combo": "cmd+a"})
            await g({"do": "key", "combo": "backspace"})
            await asyncio.sleep(0.5)
    for gap, kinds in tally.items():
        print("gap %3d ms:" % gap, {k: kinds.count(k) for k in sorted(set(kinds))})

asyncio.run(main())
