"""217, 12-02: ten text orders to each side, one a second, none waited for (the mock gives one result to every waiter of
a type, so the results are counted from its log and the iPad's). The screen's frames are kept (poll.py, watch on)."""
import json, subprocess, sys, time, urllib.request
sys.path.insert(0, ".")
import lib
SECS = int(sys.argv[1]) if len(sys.argv) > 1 else 330
poll = subprocess.Popen([lib.PY, "poll.py", "pollburst", str(SECS)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
time.sleep(9)
marks = lib.marks()
t0 = time.time()
for i in range(1, 11):
    for port in (lib.WX, lib.WK):
        body = {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo217连发二{'微' if port == lib.WX else '企'}{i:02d}"}
        req = urllib.request.Request(f"http://127.0.0.1:{port}/send?wait=1", data=json.dumps(body, ensure_ascii=False).encode("utf-8"), headers={"Content-Type": "application/json; charset=utf-8"})
        try: urllib.request.urlopen(req, timeout=10).read()
        except Exception as e: print("post", port, i, e)
print("posted 20 in", round(time.time() - t0), "s", flush=True)
json.dump({"marks": {str(k): v for k, v in marks.items()}, "t0": t0}, open("burst2_mark.json", "w"))
print(poll.communicate()[0][-120:])
