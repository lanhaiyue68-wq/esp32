import asyncio, sys, inspect
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as L
async def aw(r): return await r if inspect.isawaitable(r) else r
async def main():
    svc = await L.afc()
    names = sorted(await aw(svc.listdir("/Documents/ledger")))
    jpgs = [n for n in names if n.endswith(".jpg")]
    print(len(names), "files; newest:", jpgs[-int(sys.argv[1]):])
    for n in jpgs[-int(sys.argv[1]):]:
        b = await aw(svc.get_file_contents("/Documents/ledger/" + n)); open("ledger_" + n, "wb").write(b)
asyncio.run(main())
