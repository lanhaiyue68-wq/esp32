"""Frames as fast as the USB channel gives them, each kept with the computer's time, for looking at where the pointer
really is while Echo's own watch clicks a back arrow (214, 12-02). Usage: poll.py <out dir> <seconds>"""
import asyncio, json, os, sys, time
sys.path.insert(0, "E:/AgentStorage/esp32/iphone-agent-build13/tools/ipad")
import lan_usb_ipad as m

OUT, SECS = sys.argv[1], float(sys.argv[2])
os.makedirs(OUT, exist_ok=True)


async def main():
    a0 = time.time(); await m.call('POST', '/watch', {'on': True}, timeout=10); a1 = time.time()
    json.dump({'watch_on': [a0, a1]}, open(OUT + '_mark.json', 'w'))
    t_end = time.time() + SECS
    n = 0
    idx = []
    last = None
    while time.time() < t_end:
        t0 = time.time()
        try:
            st, jpg = await m.call("GET", "/frame", None, timeout=10)
        except Exception as e:
            print("ERR", e, flush=True)
            await asyncio.sleep(0.3)
            continue
        t1 = time.time()
        if st == 200 and jpg != last:
            last = jpg
            name = f"{int(t0 * 1000)}.jpg"
            open(os.path.join(OUT, name), "wb").write(jpg)
            idx.append((name, t0, t1))
            n += 1
        await asyncio.sleep(0.04)
    json.dump(idx, open(os.path.join(OUT, "index.json"), "w"))
    print("frames", n, "fps", round(n / SECS, 2), flush=True)

asyncio.run(main())
