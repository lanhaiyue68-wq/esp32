"""Print the OCR rows of the left half of the iPad screen (Echo's test channel GET /ocr).
Usage: ocr_left.py <tools/ipad dir> [max_x]"""
import asyncio
import json
import sys

sys.path.insert(0, sys.argv[1])
import lan_usb_ipad as m  # noqa: E402

max_x = float(sys.argv[2]) if len(sys.argv) > 2 else 0.48


async def go():
    status, body = await m.call("GET", "/ocr")
    d = json.loads(body)
    for row in d.get("rows", []):
        left = [p for p in row if float(p.rsplit("@", 1)[1].split(",")[0]) < max_x]
        if left:
            print(" | ".join(left)[:220])


asyncio.run(go())
