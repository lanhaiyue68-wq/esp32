import asyncio, sys, inspect
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as L
async def aw(r): return await r if inspect.isawaitable(r) else r
async def main():
    svc = await L.afc()
    names = sorted(n for n in await aw(svc.listdir("/Documents/ledger")) if n.endswith(".jpg") and n >= sys.argv[1])
    print(len(names), " ".join(n[:10] for n in names))
    for n in names[:int(sys.argv[2])]:
        b = await aw(svc.get_file_contents("/Documents/ledger/" + n)); open("ledger_" + n, "wb").write(b); print("got", n, len(b))
asyncio.run(main())
