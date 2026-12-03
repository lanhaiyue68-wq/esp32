"""Send orders one by one through the local mocks; stop when the watchdog tripped. Appends to <out>/results.txt.
usage: py -3.12 runbatch.py <out dir> <batch json file>   (batch: [["geren"|"qiwei", {order}, wait], ...])"""
import json, os, sys, time, urllib.request

OUT, BATCH = sys.argv[1], sys.argv[2]
PORT = {"geren": 18971, "qiwei": 18970}

def say(s):
    print(s, flush=True)
    with open(os.path.join(OUT, "results.txt"), "a", encoding="utf-8") as f:
        f.write(s + "\n")

for side, item, wait in json.load(open(BATCH, encoding="utf-8")):
    if os.path.exists(os.path.join(OUT, "watchdog.tripped")):
        say("!! watchdog tripped; batch stopped"); break
    t = time.time()
    req = urllib.request.Request(f"http://127.0.0.1:{PORT[side]}/send?wait={wait}",
                                 data=json.dumps(item, ensure_ascii=False).encode(),
                                 headers={"Content-Type": "application/json; charset=utf-8"}, method="POST")
    try:
        r = json.loads(urllib.request.urlopen(req, timeout=wait + 30).read().decode())
    except Exception as e:
        r = {"ok": False, "error": str(e)}
    res = r.get("result") or {}
    first = (res.get("list") or [None])[0] if isinstance(res, dict) else res
    if isinstance(first, dict):
        first = {k: v for k, v in first.items() if k not in ("rawMsg", "runTime")}
    s = json.dumps(first if first is not None else r, ensure_ascii=False)
    say(f"{time.strftime('%H:%M:%S')} [{side} {item.get('type')}] {round(time.time() - t)}s ok={r.get('ok')} {s[:600]}")
    time.sleep(150 if item.get("type") in (203, 290) else 2)  # 183: screen-touching orders >=150 s apart
