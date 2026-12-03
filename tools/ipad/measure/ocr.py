"""Print Echo's own OCR rows of the current frame (test channel GET /ocr), optionally only rows below a y fraction.
usage: <pymobiledevice3 python> ocr.py [min_y]"""
import asyncio, json, sys
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as L

async def main():
    status, payload = await L.call("GET", "/ocr")
    data = json.loads(payload) if isinstance(payload, (str, bytes)) else payload
    lo = float(sys.argv[1]) if len(sys.argv) > 1 else 0
    for row in data.get("rows", []):
        keep = [p for p in row if float(p.rsplit(" @", 1)[1].split(",")[1].split()[0]) >= lo]
        if keep:
            print(" | ".join(keep))
    print("keyboard:", data.get("keyboard"))

asyncio.run(main())
