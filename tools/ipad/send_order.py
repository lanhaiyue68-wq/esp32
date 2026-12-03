import json, sys, urllib.request
port, body = sys.argv[1], json.loads(sys.argv[2])
req = urllib.request.Request(f"http://127.0.0.1:{port}/send?wait=150", data=json.dumps(body, ensure_ascii=False).encode("utf-8"),
                             headers={"Content-Type": "application/json; charset=utf-8"})
d = json.load(urllib.request.urlopen(req, timeout=170))
r = d.get("result") or {}
for x in r.get("list", [r]):
    print(json.dumps({k: x.get(k) for k in ("type", "successList", "failList", "errorReason", "timeCost")}, ensure_ascii=False))
