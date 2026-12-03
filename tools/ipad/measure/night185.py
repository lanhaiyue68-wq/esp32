"""185 regression (WeChat sends only: WeCom sends wait for the B25 fix): 203 to 测试群 / 企微测试群 from the WeChat
side, >=180 s apart. After each send: the reply, a frame, and the list preview read by Echo's /ocr, so a send that
went out but was reported failed (B24) is told apart from one that did not go out. Never stops on reported failures.
usage: py -3.12 night185.py <out dir> <first n> <sends>"""
import asyncio, json, os, subprocess, sys, time, urllib.request

OUT, N0, COUNT = os.path.abspath(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3])
os.makedirs(OUT, exist_ok=True)
TOOLS = r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad"
sys.path.insert(0, TOOLS)
import lan_usb_ipad as L  # noqa: E402

PY = os.path.expandvars(r"%APPDATA%\uv\tools\pymobiledevice3\Scripts\python.exe")
GAP = 180
LONG = "这一条故意写得比较长，用来看守候会不会把自己发的长泡泡第二行当成别人的新消息"
PLAN = [("测试群", "short"), ("企微测试群", "short"), ("测试群", "double"), ("测试群", "long"),
        ("企微测试群", "long"), ("测试群", "at"), ("测试群", "short"), ("企微测试群", "short")]


def log(s):
    line = f"{time.strftime('%H:%M:%S')} {s}"
    print(line, flush=True)
    with open(os.path.join(OUT, "results.txt"), "a", encoding="utf-8") as f:
        f.write(line + "\n")


def order(item, wait):
    t = time.time()
    req = urllib.request.Request(f"http://127.0.0.1:18971/send?wait={wait}",
                                 data=json.dumps(item, ensure_ascii=False).encode(),
                                 headers={"Content-Type": "application/json; charset=utf-8"}, method="POST")
    try:
        r = json.loads(urllib.request.urlopen(req, timeout=wait + 30).read().decode())
    except Exception as e:
        r = {"ok": False, "error": str(e)}
    res = r.get("result") or {}
    first = (res.get("list") or [None])[0] if isinstance(res, dict) else res
    return round(time.time() - t, 1), first


def channel(*args):
    try:
        p = subprocess.run([PY, "lan_usb_ipad.py", *args], cwd=TOOLS, capture_output=True, timeout=40,
                           env={**os.environ, "PYTHONIOENCODING": "utf-8"})
        return p.stdout.decode("utf-8", "replace").strip()
    except Exception as e:
        return f"ERR {e}"


def screen_rows():
    async def go():
        r = await L.call("GET", "/ocr")
        body = r[-1] if isinstance(r, tuple) else r
        return json.loads(body) if isinstance(body, (str, bytes)) else body
    try:
        d = asyncio.run(go())
        return ["".join(p.split(" @")[0] for p in row).replace(" ", "") for row in d.get("rows", [])]
    except Exception as e:
        return [f"ERR {e}"]


def shown(mark):
    for _ in range(3):
        if any(mark in r for r in screen_rows()):
            return True
        time.sleep(4)
    return False


for i in range(COUNT):
    n = N0 + i
    target, kind = PLAN[n % len(PLAN)]
    text = f"【小蓝测试】185 个微 {n:04d}"
    item = {"type": 203, "titleList": [target], "receivedContent": text}
    if kind == "long":
        item["receivedContent"] = f"【小蓝测试】185 个微 {n:04d} 长消息：{LONG}"
    elif kind == "at":
        item["atList"] = ["主人蓝海乐"]
    secs, first = order(item, 120)
    ok = isinstance(first, dict) and first.get("errorCode") == 0 and target in (first.get("successList") or [])
    why = "" if ok else (first.get("errorReason") if isinstance(first, dict) else str(first)[:160])
    time.sleep(1.5)
    channel("frame", os.path.join(OUT, f"{n:04d}.jpg"))
    on = shown(f"185个微{n:04d}")
    log(f"SEND n={n:04d} {target} {kind} {secs}s reported_ok={ok} on_screen={on} {why}")
    if kind == "double":
        item2 = dict(item, receivedContent=text + " 连发2")
        s2, f2 = order(item2, 120)
        ok2 = isinstance(f2, dict) and f2.get("errorCode") == 0
        log(f"SEND2 n={n:04d} {target} double-2 {s2}s reported_ok={ok2} "
            f"{'' if ok2 else (f2.get('errorReason') if isinstance(f2, dict) else '')}")
    if i < COUNT - 1:
        time.sleep(max(5, GAP - secs))
log("CHUNK DONE")
