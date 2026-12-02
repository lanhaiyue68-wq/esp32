import json, os, subprocess, sys, time, urllib.request
ROOT = r"E:\AgentStorage\esp32\iphone-agent-build13"
PY = os.path.expandvars(r"%APPDATA%\uv\tools\pymobiledevice3\Scripts\python.exe")
MOCK = r"E:\AIProjects\worktool-lan-watch\tests\device-tools"
WX, WK = 18971, 18970
LOGS = {WX: os.path.join(MOCK, "mockgeren.jsonl"), WK: os.path.join(MOCK, "mockqiwei.jsonl")}
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "t214.jsonl")
def usb(*a, timeout=40):
    e = dict(os.environ, PYTHONIOENCODING="utf-8")
    return subprocess.run([PY, "tools/ipad/lan_usb_ipad.py", *a], cwd=ROOT, env=e, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout).stdout.strip()
def frame(name):
    p = os.path.join(os.path.dirname(OUT), name)
    usb("frame", p); return p
def order(port, body, wait=240):
    t = time.time()
    try:
        req = urllib.request.Request(f"http://127.0.0.1:{port}/send?wait={wait}", data=json.dumps(body, ensure_ascii=False).encode("utf-8"), headers={"Content-Type": "application/json; charset=utf-8"})
        d = json.load(urllib.request.urlopen(req, timeout=wait + 20))
        r = (d.get("result") or {}).get("list", [{}])[0] if d.get("result") else {}
        res = {"ok": bool(r.get("successList")), "why": r.get("errorReason"), "cost": r.get("timeCost")}
    except Exception as e:
        res = {"ok": False, "why": f"runner: {e}"}
    line = {"at": time.strftime("%H:%M:%S"), "side": "微信" if port == WX else "企微", "type": body["type"], "to": body.get("titleList"), "say": body.get("receivedContent") or body.get("fileUrl", "")[-22:], **res, "wall": round(time.time() - t, 1)}
    with open(OUT, "a", encoding="utf-8") as f: f.write(json.dumps(line, ensure_ascii=False) + "\n")
    print(json.dumps(line, ensure_ascii=False), flush=True)
    return res
def marks(): return {p: os.path.getsize(f) for p, f in LOGS.items()}
def reports(since):
    """101 reports and qa calls that arrived on either mock after `since` (from marks())."""
    out = []
    for p, f in LOGS.items():
        with open(f, "rb") as h:
            h.seek(since[p]); tail = h.read().decode("utf-8", "replace")
        for l in tail.splitlines():
            try: r = json.loads(l)
            except Exception: continue
            d = r.get("data") or {}
            if r.get("kind") == "in":
                for x in d.get("list", []):
                    if x.get("type") == 101: out.append(("微信" if p == WX else "企微", "101", x.get("receivedName"), x.get("groupName"), (x.get("rawSpoken") or "")[:80]))
            elif r.get("kind") == "qa":
                q = d.get("in", {}); out.append(("微信" if p == WX else "企微", "qa", q.get("receivedName"), q.get("groupName"), (q.get("spoken") or "")[:60] + " => " + (d.get("reply") or "")[:30]))
    return out
