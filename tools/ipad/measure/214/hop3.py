"""566488f's short hop to the back arrow, done from outside on build 213, in the test chats: Echo opens the chat (its own
tap, which also sets where it reckons the pointer), the pointer is put on a start spot, the hop is sent as moveBy sends
it, the frame at rest is looked at with a copy of Echo's Vision.seenPointer, and the click is sent only with the tip in
the box where the arrow is known to take a click. Everything is kept (frames, numbers) for the record."""
import asyncio, io, json, os, random, sys, time
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, "E:/AgentStorage/esp32/iphone-agent-build13/tools/ipad/measure")
import lan_usb_ipad as m
from echo_eye import seen_pointer
from PIL import Image, ImageChops, ImageDraw, ImageStat
sys.stdout.reconfigure(encoding="utf-8")
SW, SH = 5854, 7626
GX, GY = 0.967, 0.992
OFF = (0.0115, 0.0075)
ARROW = {"wechat": (0.030, 0.051), "wework": (0.531, 0.051)}
XR = {"wechat": (0.0, 0.487), "wework": (0.5, 1.0)}
CHAT = {"wechat": "测试群", "wework": "企微测试群"}
TABS = {"wechat": {"微信", "通讯录", "发现", "我"}, "wework": {"消息", "邮件", "文档", "工作台", "通讯录"}}
STARTS = {"wework": [(0.580, 0.123), (0.542, 0.081), (0.604, 0.109), (0.515, 0.058)],
          "wechat": [(0.048, 0.097), (0.085, 0.077), (0.048, 0.058), (0.023, 0.081), (0.078, 0.123), (0.060, 0.090), (0.015, 0.036), (0.035, 0.110)]}
OUT = sys.argv[1]
N = int(sys.argv[2]) if len(sys.argv) > 2 else 2
SIDES = sys.argv[3].split(",") if len(sys.argv) > 3 else ["wework", "wechat"]
PROBE = len(sys.argv) > 4 and sys.argv[4] == "probe"


def aim_of(side):
    ax, ay = ARROW[side]
    ax, ay = ax + 0.003, ay + 0.004  # 215: the click aimed where the straight tap's is
    return (min(max(ax - OFF[0], 0.02), 0.98), min(max(ay - OFF[1], 0.02), 0.98))


def boxes(side, tip):
    ax, ay = ARROW[side]
    aim = aim_of(side)
    tight = abs(tip[0] - aim[0]) <= 0.012 and abs(tip[1] - aim[1]) <= 0.005
    wide = ax - 0.0205 <= tip[0] <= ax + 0.014 and ay - 0.0085 <= tip[1] <= ay + 0.010
    return tight, wide


async def call(method, path, body=None):
    return await m.call(method, path, body, timeout=60)


async def frame():
    st, jpg = await call("GET", "/frame")
    return Image.open(io.BytesIO(jpg)).convert("RGB") if st == 200 else None


async def board(cmd):
    st, body = await call("POST", "/board", {"cmd": cmd})
    if st != 200:
        raise SystemExit(f"board {cmd}: HTTP {st} {body[:200]!r}")


async def pieces():
    st, body = await call("GET", "/ocr")
    if st != 200:
        return []
    out = []
    for row in json.loads(body.decode("utf-8"))["rows"]:
        for p in row:
            text, _, rest = p.rpartition(" @")
            xy, _, wh = rest.partition(" ")
            x, y = (float(v) for v in xy.split(","))
            out.append((text, x, y))
    return out


LIST_TITLE = {"wechat": ("微信", "徽信"), "wework": ("消息",)}
LIST_TABS = {"wechat": {"通讯录", "发现"}, "wework": {"邮件", "文档", "工作台"}}


def in_chat(side, ps):
    lo, hi = XR[side]
    return any(CHAT[side] in t.replace(" ", "") for t, x, y in ps if lo <= x <= hi and 0.035 < y < 0.075)


def on_list(side, ps):
    lo, hi = XR[side]
    if in_chat(side, ps):
        return False
    title = any(t.startswith(LIST_TITLE[side]) for t, x, y in ps if lo <= x <= hi and 0.035 < y < 0.075)
    tabs = sum(1 for t, x, y in ps if lo <= x <= hi and y > 0.82 and t in LIST_TABS[side]) >= 2
    return title or tabs


def row_of(side, ps):
    lo, hi = XR[side]
    hits = [(x, y) for t, x, y in ps if lo <= x <= hi and 0.09 < y < 0.80 and t.replace(" ", "") == CHAT[side]]
    return hits[0] if len(hits) == 1 else None


async def tap(x, y):
    st, body = await call("POST", "/gesture", {"do": "tap", "x": x, "y": y, "aim": True})
    return st == 200 and b"onTarget" in body, body.decode("utf-8", "replace")[:120]


def strip_change(a, b, side, spots):
    lo, hi = XR[side]
    w, h = a.size
    box = (int(lo * w), int(0.03 * h), int(hi * w), int(0.085 * h))
    ca, cb = a.crop(box).convert("L"), b.crop(box).convert("L")
    for im in (ca, cb):
        d = ImageDraw.Draw(im)
        for sx, sy in spots:
            d.rectangle(((sx - 0.05) * w - box[0], (sy - 0.04) * h - box[1], (sx + 0.06) * w - box[0], (sy + 0.05) * h - box[1]), fill=0)
    return ImageStat.Stat(ImageChops.difference(ca, cb)).mean[0]


async def back_by_echo(side):
    ax, ay = ARROW[side]
    for _ in range(2):
        await tap(ax + 0.003, ay + 0.004)
        await asyncio.sleep(1.3)
        if on_list(side, await pieces()):
            return True
    return False


async def main():
    rows = []
    if PROBE:
        ps = await pieces()
        for side in SIDES:
            print(side, "on list:", on_list(side, ps), "row:", row_of(side, ps))
        print([p for p in ps if p[2] > 0.82 or "测试群" in p[0]])
        return rows
    for i in range(N):
        for side in SIDES:
            tag = f"{side}{i}"
            ps = await pieces()
            if in_chat(side, ps):
                print(tag, "already in its test chat; the hop from here")
            else:
                if not on_list(side, ps):
                    print(tag, "neither on its list nor in its test chat; stopped")
                    return rows
                row = row_of(side, ps)
                if not row:
                    print(tag, f"row {CHAT[side]} not found once on the list; stopped")
                    return rows
                ok, why = await tap(*row)
                await asyncio.sleep(2.6)
                if not in_chat(side, await pieces()):
                    print(tag, f"the test chat did not open ({why}); stopped")
                    return rows
            await board("move 30 40"); await asyncio.sleep(0.4)  # the pointer hides at rest: woken before the look
            img = await frame()
            now = seen_pointer(img)
            if not now:
                print(tag, "pointer not seen in the chat; back by Echo, stopped")
                await back_by_echo(side)
                return rows
            sx, sy = STARTS[side][i % len(STARTS[side])]
            sx += random.uniform(-0.006, 0.006)
            sy += random.uniform(-0.006, 0.006)
            ux, uy = round((sx - now[0][0]) * SW * GX), round((sy - now[0][1]) * SH * GY)
            await board(f"move {ux} {uy}")
            await asyncio.sleep(0.5)
            a = await frame()
            s = seen_pointer(a, near=(sx, sy), window=0.5)
            if not s:
                print(tag, "pointer not seen at the start spot; back by Echo")
                a.save(f"{OUT}/{tag}_a_unseen.jpg")
                rows.append({"tag": tag, "side": side, "s": None})
                if not await back_by_echo(side):
                    print("not back on the list; stopped")
                    return rows
                continue
            s = s[0]
            reck = (now[0][0] + ux / SW, now[0][1] + uy / SH)  # where Echo reckons it (it adds what was asked)
            drift = (s[0] - reck[0], s[1] - reck[1])
            aim = aim_of(side)
            mx, my = round((aim[0] - s[0]) * SW), round((aim[1] - s[1]) * SH)
            if aim[1] - drift[1] < 0.03:
                print(tag, f"start seen ({s[0]:.4f}, {s[1]:.4f}), Echo reckons {drift[1]:+.4f} off: the hop would be cut short; back by Echo, not counted")
                rows.append({"tag": tag, "side": side, "s": s, "clipped": True})
                if not await back_by_echo(side):
                    print("not back on the list; stopped")
                    return rows
                continue
            await board(f"move {mx} {my}")
            await asyncio.sleep(0.35)
            b = await frame()
            p = seen_pointer(b, near=aim, window=0.08)
            a.save(f"{OUT}/{tag}_a.jpg")
            b.save(f"{OUT}/{tag}_b.jpg")
            rec = {"tag": tag, "side": side, "s": s, "units": (mx, my), "aim": aim, "drift": drift}
            if not p:
                anyp = seen_pointer(b, top=0.0)
                print(tag, f"from ({s[0]:.4f}, {s[1]:.4f}) move {mx} {my}: NOT SEEN within 0.08 of the aim (anywhere: {anyp and anyp[0]}); no click")
                rec.update(p=None, clicked=False)
            else:
                tip, how = p[0], p[1]
                tight, wide = boxes(side, tip)
                change = strip_change(a, b, side, [s, tip])
                rec.update(p=tip, how=how, tight=tight, wide=wide, off=(tip[0] - aim[0], tip[1] - aim[1]), change=change)
                line = (f"from ({s[0]:.4f}, {s[1]:.4f}) move {mx} {my} -> tip ({tip[0]:.4f}, {tip[1]:.4f}) {how}, "
                        f"off aim ({tip[0]-aim[0]:+.4f}, {tip[1]-aim[1]:+.4f}), tight {'IN' if tight else 'out'}, wide {'IN' if wide else 'out'}, strip {change:.1f}")
                if wide and change < 8:
                    await board("click")
                    await asyncio.sleep(1.3)
                    went = on_list(side, await pieces())
                    rec.update(clicked=True, back=went)
                    print(tag, line, "| clicked ->", "BACK" if went else "still in the chat")
                else:
                    rec.update(clicked=False)
                    print(tag, line, "| no click")
            rows.append(rec)
            json.dump(rows, open(f"{OUT}/emulate_{int(T0)}.json", "w"), ensure_ascii=False)
            if not on_list(side, await pieces()):
                if not await back_by_echo(side):
                    print("not back on the list; stopped")
                    return rows
    return rows


T0 = time.time()
rows = asyncio.run(main())
done = [r for r in rows if r.get("p")]
print(f"hops seen {len(done)}/{len([r for r in rows if 'units' in r])}; tight {sum(r['tight'] for r in done)}, wide {sum(r['wide'] for r in done)}; "
      f"clicked {sum(1 for r in done if r.get('clicked'))}, back {sum(1 for r in done if r.get('back'))}")
