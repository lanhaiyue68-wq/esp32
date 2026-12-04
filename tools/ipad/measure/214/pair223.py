"""217, 12-02: the two orders that began the twenty at once — WeChat's, then WeCom's right behind it — sent three times
while the screen's frames are kept (poll.py turns the watch on). Did the move to WeCom's field arrive?"""
import subprocess, sys, threading, time
sys.path.insert(0, ".")
import lib
lib.OUT = lib.OUT.replace("t214.jsonl", "t223pair.jsonl")
poll = subprocess.Popen([lib.PY, "poll.py", "pollpair223", "165"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
time.sleep(9)
for n in range(1, 4):
    ts = []
    for port in (lib.WX, lib.WK):
        t = threading.Thread(target=lib.order, args=(port, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo223成对{'微' if port == lib.WX else '企'}{n}"}, 120))
        t.start(); ts.append(t); time.sleep(0.15)
    for t in ts: t.join()
    time.sleep(14)
print(poll.communicate()[0][-200:])
