"""framepoll.py <out dir> <seconds> [every]: the iPad's screen kept as fast as the test channel gives it (one file per
new picture, named by the computer's UTC time HHMMSS_mmm.jpg), with a line per picture in frames.txt saying whether
小藍's keyboard was asking then. For looking, afterwards, at what the screen showed at a moment a debug-log line names.
Stops by itself after <seconds>, or when <out dir>/stop exists.
"""
import asyncio, datetime, hashlib, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path = [p for p in sys.path if os.path.abspath(p or ".") != HERE]  # arrow.py here is not the arrow package
sys.path.insert(0, os.path.dirname(HERE))
import lan_usb_ipad as L  # noqa: E402

out, seconds = sys.argv[1], float(sys.argv[2])
every = float(sys.argv[3]) if len(sys.argv) > 3 else 0.25
os.makedirs(out, exist_ok=True)


async def main():
    end, last, n = time.time() + seconds, "", 0
    with open(os.path.join(out, "frames.txt"), "a", encoding="utf-8") as idx:
        while time.time() < end and not os.path.exists(os.path.join(out, "stop")):
            t0 = time.time()
            try:
                status, payload = await L.call("GET", "/frame", timeout=5)
                if status == 200 and payload:
                    h = hashlib.md5(payload).hexdigest()
                    if h != last:
                        last = h
                        name = datetime.datetime.utcnow().strftime("%H%M%S_%f")[:10] + ".jpg"
                        open(os.path.join(out, name), "wb").write(payload)
                        s, p = await L.call("GET", "/status", timeout=5)
                        kb = json.loads(p).get("keyboard") if s == 200 else None
                        idx.write(f"{name} keyboard={kb}\n"); idx.flush()
                        n += 1
            except Exception as e:  # the cable's hiccups: on with the next one
                idx.write(f"# {datetime.datetime.utcnow().strftime('%H%M%S')} {type(e).__name__}\n"); idx.flush()
            await asyncio.sleep(max(0.0, every - (time.time() - t0)))
    print(f"{n} pictures in {out}")

asyncio.run(main())
