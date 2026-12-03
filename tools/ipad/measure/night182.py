"""Overnight 182 regression: alternate WeChat / WeCom 203 sends (>=150 s apart), quick app-local commands in the gaps,
a frame + status after every send. Stops early on 3 failures in a row or Echo stuck in front.
usage: py -3.12 night.py <out dir> <first n> <sends>"""
import json, os, subprocess, sys, time, urllib.request

OUT, N0, COUNT = os.path.abspath(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3])
os.makedirs(OUT, exist_ok=True)
PORT = {"geren": 18971, "qiwei": 18970}
TOOLS = r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad"
PY = os.path.expandvars(r"%APPDATA%\uv\tools\pymobiledevice3\Scripts\python.exe")
GAP = 150
LONG = "这一条故意写得比较长，用来看守候会不会把自己发的长泡泡第二行当成别人的新消息"
# (side, target, kind)
PLAN = [("geren", "测试群", "short"), ("qiwei", "企微测试群", "short"), ("geren", "测试群", "double"),
        ("qiwei", "企微测试群", "long"), ("geren", "企微测试群", "short"), ("qiwei", "企微测试群", "short"),
        ("geren", "测试群", "long"), ("qiwei", "企微测试群", "at"), ("geren", "测试群", "at"),
        ("qiwei", "企微测试群", "short"), ("geren", "企微测试群", "short"), ("qiwei", "企微测试群", "short")]
QUICK = [("qiwei", {"type": 303}), ("geren", {"type": 509}), ("qiwei", {"type": 513}), ("qiwei", {"type": 509})]
READS = [("geren", {"type": t}) for t in (503, 505, 507, 508)] + [("qiwei", {"type": t}) for t in (503, 505, 506, 507, 508, 511)]


def log(s):
    line = f"{time.strftime('%H:%M:%S')} {s}"
    print(line, flush=True)
    with open(os.path.join(OUT, "results.txt"), "a", encoding="utf-8") as f:
        f.write(line + "\n")


def order(side, item, wait):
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
    return round(time.time() - t, 1), r, first


def channel(*args):
    try:
        p = subprocess.run([PY, "lan_usb_ipad.py", *args], cwd=TOOLS, capture_output=True, timeout=40,
                           env={**os.environ, "PYTHONIOENCODING": "utf-8"})
        return p.stdout.decode("utf-8", "replace").strip()
    except Exception as e:
        return f"ERR {e}"


fails = front = 0
for i in range(COUNT):
    n = N0 + i
    side, target, kind = PLAN[n % len(PLAN)]
    app = "个微" if side == "geren" else "企微"
    text = f"【小蓝测试】182 {app} {n:04d}"
    item = {"type": 203, "titleList": [target], "receivedContent": text}
    if kind == "long":
        item["receivedContent"] = f"【小蓝测试】182 {app} 长消息：{LONG} {n:04d}"
    elif kind == "at":
        item["atList"] = ["范兆磊" if side == "qiwei" else "蓝海乐"]
    secs, r, first = order(side, item, 120)
    ok = isinstance(first, dict) and first.get("errorCode") == 0 and target in (first.get("successList") or [])
    why = "" if ok else (first.get("errorReason") if isinstance(first, dict) else json.dumps(r, ensure_ascii=False)[:200])
    time.sleep(1.5)
    shot = os.path.join(OUT, f"{n:04d}-{side}.jpg")
    channel("frame", shot)
    st = channel("status")
    try:
        fg = json.loads(st).get("foreground")
    except Exception:
        fg = None
    log(f"SEND n={n:04d} {side} {target} {kind} {secs}s ok={ok} fg={fg} {why}")
    if kind == "double":
        item2 = dict(item, receivedContent=text + " 连发2")
        s2b, r2b, f2b = order(side, item2, 120)
        ok2 = isinstance(f2b, dict) and f2b.get("errorCode") == 0
        log(f"SEND2 n={n:04d} {side} {target} double-2 {s2b}s ok={ok2} {'' if ok2 else (f2b or {}).get('errorReason') if isinstance(f2b, dict) else ''}")
    expected_fail = target.startswith("不存在")
    fails = 0 if (ok or expected_fail) else fails + 1
    front = front + 1 if fg else 0
    if fails >= 3 or front >= 2:
        log(f"STOP fails={fails} front={front}")
        sys.exit(2)
    if i == COUNT - 1:
        break
    time.sleep(40)
    qs, qitem = QUICK[n % len(QUICK)]
    s2, r2, f2 = order(qs, qitem, 30)
    log(f"QUICK {qs} {qitem['type']} {s2}s ok={r2.get('ok')} {json.dumps(f2, ensure_ascii=False)[:160]}")
    if n % len(PLAN) == 5:
        for rs, ritem in READS:
            s3, r3, f3 = order(rs, ritem, 20)
            log(f"READ {rs} {ritem['type']} {s3}s {json.dumps(f3, ensure_ascii=False)[:120]}")
            time.sleep(2)
    time.sleep(max(5, GAP - 40 - s2))
log("CHUNK DONE")
