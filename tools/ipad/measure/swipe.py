"""One left swipe on the iPad from where the pointer is: press, a fast eased arc to the left, release — sent back to back
in one process so the press never sits still long enough to become a long press, and nothing moves after the release.
usage: swipe.py <total units, e.g. 900> [pace ms, default 12]"""
import asyncio, random, sys, time
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as L

total = int(sys.argv[1]) if len(sys.argv) > 1 else 900
pace = int(sys.argv[2]) if len(sys.argv) > 2 else 12
# eased weights (fast start, slow end like a flick that settles), a slight vertical arc, a little jitter
w = [0.10, 0.17, 0.20, 0.18, 0.14, 0.10, 0.07, 0.04]
arc = [1, 2, 2, 1, 0, -1, -1, -1]
pts = []
for wi, ai in zip(w, arc):
    pts += [str(-round(total * wi * random.uniform(0.92, 1.08))), str(ai + random.choice((-1, 0, 0, 1)))]


async def board(cmd):
    t = time.time()
    r = await L.call("POST", "/board", {"cmd": cmd})
    print(f"{cmd[:40]:40s} {round((time.time() - t) * 1000)} ms {r[-1] if isinstance(r, tuple) else r}")


async def main():
    await board(f"pace {pace}")
    await board("press")
    await board("stroke " + " ".join(pts))
    await board("release")
    await board("pace 30")

asyncio.run(main())
