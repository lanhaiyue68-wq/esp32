import asyncio, sys, inspect
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as L
async def get(svc, p):
    r = svc.get_file_contents(p)
    return await r if inspect.isawaitable(r) else r
async def main():
    svc = await L.afc()
    for n in sys.argv[1:]:
        try:
            b = await get(svc, "/Documents/" + n)
            open(n.replace("/", "_"), "wb").write(b); print(n, len(b))
        except Exception as e:
            print(n, "ERR", e)
asyncio.run(main())
