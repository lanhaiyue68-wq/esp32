"""key_race_open.py <trials> <wait ms> [chat name]: key_race.py's question asked the way a send meets it — the chat
just opened. (12-09, Echo 238: 「…收到请忽略」 was in the field as 「…收到请忽」 from the first picture after it was
typed, 0.3 s after the board's backspace was answered; with the chat long open, 56 tries of key_race.py lost
nothing.) WeChat's window on its list, the watch off. Each try: the chat's row is clicked; as soon as 小藍's keyboard
is up with it, cmd+a and backspace go out, `wait` ms pass, a text is typed (no return: nothing is sent); 0.9 s later
the field is read off the screen: whole, short of its end, empty, other. The field is emptied and the chat left.
"""
import asyncio, json, os, re, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path = [p for p in sys.path if os.path.abspath(p or ".") != HERE]
sys.path.insert(0, os.path.dirname(HERE))
import lan_usb_ipad as L  # noqa: E402

TRIALS, WAIT = int(sys.argv[1]), int(sys.argv[2])
CHAT = sys.argv[3] if len(sys.argv) > 3 else "文件传输助手"
WORDS = "甲乙丙丁戊己庚"


async def g(body, timeout=40):
    s, p = await L.call("POST", "/gesture", body, timeout=timeout)
    return json.loads(p) if s == 200 else {"http": s}


async def pieces():
    s, p = await L.call("GET", "/ocr", timeout=30)
    out = []
    for r in json.loads(p)["rows"]:
        for x in r:
            m = re.match(r"(.*) @([\d.]+),([\d.]+) ([\d.]+)x([\d.]+)$", x)
            if m:
                out.append((m.group(1), float(m.group(2)), float(m.group(3))))
    return out


async def keyboard_up(seconds):
    end = time.time() + seconds
    while time.time() < end:
        s, p = await L.call("GET", "/status", timeout=10)
        if s == 200 and json.loads(p).get("keyboard"):
            return True
        await asyncio.sleep(0.1)
    return False


async def main():
    kinds = []
    for n in range(1, TRIALS + 1):
        row = None
        for _ in range(8):  # the list is back a moment after the arrow's click
            got = await pieces()
            if any(t.startswith("微信") and y < 0.07 and x < 0.47 for t, x, y in got):
                row = next(((x, y) for t, x, y in got if x < 0.47 and 0.10 < y < 0.86 and t.replace(" ", "").startswith(CHAT)), None)
                if row: break
            await asyncio.sleep(0.8)
        if not row:
            print("try %d: %s's row not on the list" % (n, CHAT)); break
        tap = await g({"do": "tap", "x": 0.25, "y": row[1], "aim": True})
        if not await keyboard_up(2.5):
            print("try %d: no keyboard with the chat (tap %s); left" % (n, tap.get("eye")))
            await g({"do": "tap", "x": 0.026, "y": 0.053, "aim": True}); await asyncio.sleep(1.5)
            kinds.append("no keyboard"); continue
        text = "竞%02d%s" % (n, WORDS)
        t0 = time.time()
        await g({"do": "key", "combo": "cmd+a"})
        await g({"do": "key", "combo": "backspace"})
        t1 = time.time()
        if WAIT: await asyncio.sleep(WAIT / 1000)
        await g({"do": "type", "text": text})
        await asyncio.sleep(0.9)
        got = "".join(t for t, x, y in sorted(((t, x, y) for t, x, y in await pieces() if 0.700 <= y <= 0.740 and 0.05 <= x <= 0.36),
                                               key=lambda v: v[1])).replace(" ", "")
        kind = "whole" if got == text else "empty" if got == "" else "short" if text.startswith(got) and len(got) >= 3 else "other"
        kinds.append(kind)
        print("try %2d: keys %3d ms -> %s%s" % (n, (t1 - t0) * 1000, kind, "" if kind == "whole" else " (" + got + ")"))
        await g({"do": "key", "combo": "cmd+a"}); await g({"do": "key", "combo": "backspace"})
        await asyncio.sleep(0.4)
        await g({"do": "tap", "x": 0.026, "y": 0.053, "aim": True})
        await asyncio.sleep(1.6)
    print("wait %d ms:" % WAIT, {k: kinds.count(k) for k in sorted(set(kinds))})

asyncio.run(main())
