"""Ask Echo (over the USB test channel) to open and read one media message; print what it saw, then save a frame.
Usage: media_try.py <tools/ipad dir> <side> <kind> <text> <frame.jpg>"""
import asyncio
import json
import sys
import time

sys.path.insert(0, sys.argv[1])
import lan_usb_ipad as m  # noqa: E402

side, kind, text, frame = int(sys.argv[2]), sys.argv[3], sys.argv[4], sys.argv[5]


async def go():
    t = time.time()
    r = await m.call("POST", "/media", {"do": "read", "side": side, "kind": kind, "text": text}, timeout=300)
    status, body = r if isinstance(r, tuple) else (None, r)
    d = json.loads(body) if isinstance(body, (str, bytes)) else body
    print(f"{time.time() - t:.0f} s", json.dumps(d, ensure_ascii=False)[:1500])


asyncio.run(go())
