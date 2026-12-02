import asyncio, json, sys
sys.path.insert(0, "E:/AgentStorage/esp32/iphone-agent-build13/tools/ipad")
import lan_usb_ipad as m
sys.stdout.reconfigure(encoding="utf-8")
lo, hi = float(sys.argv[1]), float(sys.argv[2])
xmax = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
async def main():
    st, body = await m.call("GET", "/ocr", None, timeout=30)
    d = json.loads(body)
    for row in d["rows"]:
        keep = []
        for s in row:
            t, rest = s.rsplit(" @", 1); x, y = rest.split(" ")[0].split(",")
            if lo <= float(y) <= hi and float(x) <= xmax: keep.append(f"{t}@{x},{y}")
        if keep: print(" | ".join(keep))
asyncio.run(main())
