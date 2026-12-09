"""draft_send.py <order script> <ssh host> <cycles> [sides, e.g. wechat,wechat,wecom]: the clearing keys' race asked
in the watch's own send (Echo 239, 12-09: a message lost its last letter only when the field held a draft). Each cycle:
the watch off; the test chat opened by hand, a two-line draft typed into its field (no return), back to the list;
the watch on; one order through the kernel to that chat (the order script, run on the server over ssh, prints the
result's line). What went out is read afterwards off the pictures kept meanwhile (framepoll.py, sentstrips.py).
Only the test chats are touched: WeChat's 文件传输助手, WeCom's 企微测试群. The back arrow is clicked only with no
banner over the window's top.
"""
import asyncio, io, json, os, re, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path = [p for p in sys.path if os.path.abspath(p or ".") != HERE]
sys.path.insert(0, os.path.dirname(HERE))
import lan_usb_ipad as L  # noqa: E402
from PIL import Image  # noqa: E402

ORDER, HOST, CYCLES = sys.argv[1], sys.argv[2], int(sys.argv[3])
SIDES = (sys.argv[4] if len(sys.argv) > 4 else "wechat").split(",")
DRAFT = "草稿甲乙丙丁戊己庚辛壬癸，草稿子丑寅卯辰巳午未！"
SIDE = {  # the chat, its row's side, where its row is tapped, the back arrow, the field (keyboard down), the banner's band
    "wechat": dict(chat="文件传输助手", left=True, tapx=0.25, back=(0.026, 0.053), field=(0.19, 0.870), band=(0.05, 0.42), list=r"微信(（\d+）)?"),
    "wecom": dict(chat="企微测试群", left=False, tapx=0.75, back=(0.507, 0.053), field=(0.63, 0.867), band=(0.52, 0.95), list=r"消息(（\d+）)?"),
}


def say(*a):
    print(time.strftime("%H:%M:%SZ", time.gmtime()), *a, flush=True)


async def g(body, timeout=40):
    s, p = await L.call("POST", "/gesture", body, timeout=timeout)
    return json.loads(p) if s == 200 else {"http": s}


async def status():
    s, p = await L.call("GET", "/status", timeout=10)
    return json.loads(p) if s == 200 else {}


async def pieces():
    s, p = await L.call("GET", "/ocr", timeout=30)
    out = []
    for r in json.loads(p)["rows"]:
        for x in r:
            m = re.match(r"(.*) @([\d.]+),([\d.]+) ([\d.]+)x([\d.]+)$", x)
            if m: out.append((m.group(1).replace(" ", ""), float(m.group(2)), float(m.group(3))))
    return out


def mine(side, x):
    return x < 0.47 if SIDE[side]["left"] else x > 0.50


async def title(side):
    return [t for t, x, y in await pieces() if 0.04 < y < 0.07 and mine(side, x)]


async def banner(side):
    s, f = await L.call("GET", "/frame", timeout=10)
    im = Image.open(io.BytesIO(f)).convert("RGB"); w, h = im.size; px = im.load()
    a, b = SIDE[side]["band"]
    xs = range(int(a * w), int(b * w), 4); ys = range(int(0.070 * h), int(0.115 * h), 3)
    return sum(1 for x in xs for y in ys if min(px[x, y]) >= 252) / (len(xs) * len(ys))


async def back(side):
    for _ in range(8):
        if await banner(side) < 0.25:
            x, y = SIDE[side]["back"]
            await g({"do": "tap", "x": x, "y": y, "aim": True}); await asyncio.sleep(1.8)
            return True
        await asyncio.sleep(2.5)
    return False


async def to_list(side):
    for _ in range(4):
        t = await title(side)
        if any(re.fullmatch(SIDE[side]["list"], x) for x in t): return True
        if not await back(side): return False
    return False


async def draft(side):
    d = SIDE[side]
    if not await to_list(side): return "its list not reached"
    row = next((y for t, x, y in await pieces() if mine(side, x) and 0.09 < y < 0.92 and t == d["chat"]), None)
    if row is None: return "its row not on the list"
    await g({"do": "tap", "x": d["tapx"], "y": row, "aim": True}); await asyncio.sleep(1.6)
    if not any(x.startswith(d["chat"]) for x in await title(side)):
        await to_list(side); return "the row's click did not open it"
    if not (await status()).get("keyboard"):
        x, y = d["field"]
        await g({"do": "tap", "x": x, "y": y, "aim": True})
        for _ in range(25):
            if (await status()).get("keyboard"): break
            await asyncio.sleep(0.1)
        else:
            await to_list(side); return "no keyboard at its field"
    await asyncio.sleep(0.4)
    await g({"do": "type", "text": DRAFT})
    await asyncio.sleep(0.8)
    seen = any("草稿" in t and mine(side, x) and y > 0.40 for t, x, y in await pieces())
    if not await to_list(side): return "the draft typed, its list not reached"
    for _ in range(20):  # the keyboard gone before the other side is touched
        if not (await status()).get("keyboard"): break
        await asyncio.sleep(0.15)
    return "" if seen else "the draft not seen in the field"


def order(n, side):
    r = subprocess.run(["C:/Windows/System32/OpenSSH/ssh.exe", "-o", "BatchMode=yes", HOST,
                        "cd /home/admin/lan-kernel-busyfix && python3 - %d %s" % (n, side)],
                       stdin=open(ORDER, "rb"), capture_output=True, timeout=200)
    for line in r.stdout.decode("utf-8", "replace").splitlines():
        if '"part": "D"' in line:
            d = json.loads(line); return d.get("ok"), d.get("s"), d.get("why")
    return None, None, (r.stderr.decode("utf-8", "replace") or "no result line")[-120:]


async def main():
    tally = []
    for n in range(1, CYCLES + 1):
        side = SIDES[(n - 1) % len(SIDES)]
        await L.call("POST", "/watch", {"on": False}); await asyncio.sleep(3.0)
        why = await draft(side)
        await L.call("POST", "/watch", {"on": True}); await asyncio.sleep(1.5)
        if why:
            say("cycle %d %s: no draft (%s); no order" % (n, side, why)); tally.append("no draft"); continue
        ok, s, w = await asyncio.get_event_loop().run_in_executor(None, order, n, side)
        say("cycle %d %s: draft in the field; order %s in %s s %s" % (n, side, "ok" if ok else "FAILED", s, w or ""))
        tally.append("ok" if ok else "failed")
        await asyncio.sleep(4.0)
    say("done:", {k: tally.count(k) for k in sorted(set(tally))})

asyncio.run(main())
