import sys, threading, time
from lib import *
n = sys.argv[1]
m = marks()
order(WX, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo214测P{n}A：微信先发一句"})
frame(f"p{n}_a.jpg")
res = {}
t = threading.Thread(target=lambda: res.update(order(WK, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo214测P{n}B：企微接着发一句"})))
t.start(); i = 0
while t.is_alive() and i < 12:
    time.sleep(2.5); i += 1; frame(f"p{n}_b{i}.jpg")
t.join()
for k, w in enumerate((2, 8, 20, 30)):
    time.sleep(w); frame(f"p{n}_c{k}.jpg")
print("frames b:", i)
for r in reports(m): print("REPORT", r)
print("status", usb("status")[:200])
