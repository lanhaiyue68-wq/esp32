import asyncio, inspect, sys
sys.path.insert(0, r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad")
import lan_usb_ipad as L
async def call(f, *a):
    r = f(*a); return await r if inspect.isawaitable(r) else r
async def main():
    svc = await L.afc()
    try: await call(svc.makedirs, "/Documents/orders")
    except Exception as e: print("mkdir", e)
    await call(svc.set_file_contents, "/Documents/orders/" + sys.argv[2], open(sys.argv[1], "rb").read())
    print(await call(svc.listdir, "/Documents/orders"))
asyncio.run(main())
