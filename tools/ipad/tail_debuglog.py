import asyncio, sys, time, inspect
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as L
async def get(svc, p):
    r = svc.get_file_contents(p)
    return await r if inspect.isawaitable(r) else r
async def main():
    svc = await L.afc()
    seen = len(await get(svc, "/Documents/debug.log"))
    print("start", seen, flush=True)
    while True:
        await asyncio.sleep(3)
        try:
            b = await get(svc, "/Documents/debug.log")
        except Exception as e:
            print("ERR", e, flush=True); svc = await L.afc(); continue
        if len(b) < seen: seen = 0
        if len(b) > seen:
            for line in b[seen:].decode("utf-8", "replace").splitlines():
                print(time.strftime("%H:%M:%S"), line[:400], flush=True)
            seen = len(b)
asyncio.run(main())
