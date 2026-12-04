"""223, 12-04: four text orders to each side at once with the frames kept (poll.py): what WeCom's field looked like
when its tap was aimed at 0.845 in the burst (0.857 when opened from the list)."""
import sys, time, threading, subprocess
sys.path.insert(0, ".")
import lib
lib.OUT = lib.OUT.replace("t214.jsonl", "t223burstp.jsonl")
poll = subprocess.Popen([lib.PY, "poll.py", "pollburst223", "100"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
time.sleep(6)
def one(port, i):
    try: lib.order(port, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo223连发录{'微' if port == lib.WX else '企'}{i}"}, wait=600)
    except Exception: pass
ts = []
for i in range(1, 5):
    for port in (lib.WX, lib.WK):
        t = threading.Thread(target=one, args=(port, i)); t.start(); ts.append(t); time.sleep(0.15)
for t in ts: t.join()
print(poll.communicate()[0][-120:])
