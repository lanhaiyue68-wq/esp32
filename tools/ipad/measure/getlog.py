"""getlog.py <out file> [name]: 小藍's Documents/<name> (debug.log when not named) copied off the iPad over USB."""
import asyncio, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path = [p for p in sys.path if os.path.abspath(p or ".") != HERE]  # arrow.py here is not the arrow package
sys.path.insert(0, os.path.dirname(HERE))
import lan_usb_ipad as L
async def main():
    a = L.afc()
    if asyncio.iscoroutine(a): a = await a
    data = a.get_file_contents("/Documents/" + (sys.argv[2] if len(sys.argv) > 2 else "debug.log"))
    if asyncio.iscoroutine(data): data = await data
    open(sys.argv[1], "wb").write(data)
    print(len(data))
asyncio.run(main())
