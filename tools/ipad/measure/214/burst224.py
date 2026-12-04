"""Ten text orders to each side at once (217, 12-02; 223 12-04): are all sent, once each, in the order given?"""
import sys, time, threading
sys.path.insert(0, ".")
import lib
lib.OUT = lib.OUT.replace("t214.jsonl", "t224burst.jsonl")
print(lib.usb("watch", "on"))
time.sleep(4)
res = {}
def one(port, i):
    res[(port, i)] = lib.order(port, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo224连发{'微' if port == lib.WX else '企'}{i:02d}"}, wait=900)
ts = []
for i in range(1, 11):
    for port in (lib.WX, lib.WK):
        t = threading.Thread(target=one, args=(port, i)); t.start(); ts.append(t)
        time.sleep(0.15)
t0 = time.time()
for t in ts: t.join()
print("all back after", round(time.time() - t0), "s; ok", sum(r["ok"] for r in res.values()), "of", len(res))
