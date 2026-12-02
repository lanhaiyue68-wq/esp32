"""snap.py <name> [L|R|LR]: save the iPad frame to shots/<name>.jpg and print OCR rows per window (full-screen fractions)."""
import asyncio, json, os, sys
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as m  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
name = sys.argv[1] if len(sys.argv) > 1 else "snap"
which = sys.argv[2] if len(sys.argv) > 2 else "LR"
sys.stdout.reconfigure(encoding="utf-8")


async def go():
    os.makedirs(os.path.join(HERE, "shots"), exist_ok=True)
    st, jpg = await m.call("GET", "/frame")
    if st == 200:
        open(os.path.join(HERE, "shots", name + ".jpg"), "wb").write(jpg)
    st, body = await m.call("GET", "/ocr")
    d = json.loads(body)
    for side in which:
        print(f"--- {side}")
        for row in d.get("rows", []):
            ps = []
            for p in row:
                t, xy = p.rsplit("@", 1)
                xs, rest = xy.split(",", 1); x = float(xs); y = float(rest.split()[0])
                if (side == "L") == (x < 0.49):
                    ps.append(f"{t}@{x:.3f},{y:.3f}")
            if ps:
                print(" | ".join(ps)[:240])


asyncio.run(go())
