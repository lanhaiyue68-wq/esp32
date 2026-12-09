"""field_context.py <out.jpg> <field x> <field y> <crop x0> <crop x1> [crop y0 y1]: does 小藍's keyboard see a field's words when
they end with a sign? (12-09, before 238's strict sends.) With a chat open and nothing in its field: the field is
clicked; for each ending a text with that ending is typed (no return), then 「甲」 typed with `clear` — the keyboard
takes out what it sees around its caret first. The field showing 「甲」 alone: the keyboard saw the text. The text and
「甲」 after it: it saw nothing there. The field's strip of each picture is stacked into <out.jpg>; the field is left
empty. Nothing is sent. Screen fractions; the watch must be off.
"""
import asyncio, io, json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path = [p for p in sys.path if os.path.abspath(p or ".") != HERE]
sys.path.insert(0, os.path.dirname(HERE))
import lan_usb_ipad as L  # noqa: E402
from PIL import Image  # noqa: E402

out, fx, fy, cx0, cx1 = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4]), float(sys.argv[5])
cy0, cy1 = (float(sys.argv[6]), float(sys.argv[7])) if len(sys.argv) > 7 else (0.695, 0.745)
ENDS = ["！", "。", "？", "", "…", "）", ".", "!", "呢 "]


async def g(body, timeout=30):
    s, p = await L.call("POST", "/gesture", body, timeout=timeout)
    return json.loads(p) if s == 200 else {"http": s, "said": p.decode("utf-8", "replace")[:80]}


async def keyboard_up(seconds):
    for _ in range(int(seconds / 0.3)):
        s, p = await L.call("GET", "/status", timeout=10)
        if s == 200 and json.loads(p).get("keyboard"):
            return True
        await asyncio.sleep(0.3)
    return False


async def main():
    print("field tap:", await g({"do": "tap", "x": fx, "y": fy, "aim": True}))
    up = await keyboard_up(3)
    if not up:
        print("no keyboard; the field once more:", await g({"do": "tap", "x": fx, "y": fy, "aim": True}))
        up = await keyboard_up(3)
    print("keyboard up:", up)
    if not up:
        return
    strips = []
    for end in ENDS:
        a = await g({"do": "type", "text": "标点测试一二三" + end, "clear": True})
        b = await g({"do": "type", "text": "甲", "clear": True})
        await asyncio.sleep(0.5)
        s, p = await L.call("GET", "/frame", timeout=10)
        im = Image.open(io.BytesIO(p)).convert("RGB")
        w, h = im.size
        strips.append(im.crop((int(cx0 * w), int(cy0 * h), int(cx1 * w), int(cy1 * h))))
        print(repr(end), "typed", a.get("typed"), "then", b.get("typed"))
    print("emptied:", await g({"do": "key", "combo": "cmd+a"}), await g({"do": "key", "combo": "backspace"}))
    sheet = Image.new("RGB", (strips[0].width, sum(s.height for s in strips)), (255, 255, 255))
    y = 0
    for s in strips:
        sheet.paste(s, (0, y)); y += s.height
    sheet.save(out, quality=80)
    print(out, sheet.size)

asyncio.run(main())
