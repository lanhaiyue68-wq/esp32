import json, sys, threading, time
from lib import *
side = sys.argv[1]
port, x, y, tag = (WX, 0.25, 0.170, "V1") if side == "wx" else (WK, 0.76, 0.202, "V2")
def g(d): return usb("g", json.dumps(d))[:160]
print(usb("watch", "off")); time.sleep(5)
print("tap", g({"do": "tap", "x": x, "y": y, "aim": True})); time.sleep(3)
frame(f"u_{tag}_open.jpg")
for i in range(2):
    print("swipe", g({"do": "swipe", "x1": x, "y1": 0.30, "x2": x, "y2": 0.62})); time.sleep(1.5)
frame(f"u_{tag}_up.jpg")
if len(sys.argv) > 2: sys.exit()
m = marks()
print(usb("watch", "on")); time.sleep(1.0)
order(port, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo214测{tag}：聊天翻上去的时候来指令"})
frame(f"u_{tag}_sent.jpg"); time.sleep(15)
for r in reports(m): print("REPORT", r)
