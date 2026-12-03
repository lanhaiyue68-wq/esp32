"""Stop Echo's watch the moment it clicks blind near a window's top (its ••• / close sit there), before a second click.
usage: <pymobiledevice3 python> watchdog.py <out dir>   (stop: create <out dir>/watchdog.stop)"""
import asyncio, os, re, sys, time
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as L

OUT = sys.argv[1]
BLIND = re.compile(r"arrive \((\d\.\d+), (\d\.\d+)\): pointer not seen.*clicking|tap \((\d\.\d+), (\d\.\d+)\): same spot as the last click")

async def aw(x):
    return await x if asyncio.iscoroutine(x) else x

async def lines():
    a = await aw(L.afc())
    return (await aw(a.get_file_contents("/Documents/debug.log"))).decode("utf-8", "replace").splitlines()

def note(s):
    with open(os.path.join(OUT, "watchdog.txt"), "a", encoding="utf-8") as f:
        f.write(time.strftime("%H:%M:%S ") + s + "\n")

async def main():
    seen = len(await lines())
    note(f"start at line {seen}")
    n = 0
    while not os.path.exists(os.path.join(OUT, "watchdog.stop")):
        await asyncio.sleep(0.8)
        try:
            ls = await lines()
        except Exception as e:
            note(f"read failed: {e}"); continue
        new, seen = ls[seen:], len(ls)
        for l in new:
            m = BLIND.search(l)
            if not m:
                continue
            y = float(m.group(2) or m.group(4))
            if y < 0.08 or "same spot" in l:
                st = await aw(L.call("POST", "/watch", {"on": False}))
                n += 1
                shot = os.path.join(OUT, f"wd{n}.jpg")
                s, p = await aw(L.call("GET", "/frame"))
                if s == 200:
                    open(shot, "wb").write(p)
                note(f"STOPPED watch ({st[0]}): {l[11:23]} {l[25:160]} -> {shot}")
                open(os.path.join(OUT, "watchdog.tripped"), "w").write(l)
    note("stop file seen; bye")

asyncio.run(main())
