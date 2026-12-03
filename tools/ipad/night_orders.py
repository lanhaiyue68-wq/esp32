import json, sys, time, urllib.request
LOG = sys.argv[1]
def order(port, body):
    t = time.time()
    try:
        req = urllib.request.Request(f"http://127.0.0.1:{port}/send?wait=240", data=json.dumps(body, ensure_ascii=False).encode("utf-8"),
                                     headers={"Content-Type": "application/json; charset=utf-8"})
        d = json.load(urllib.request.urlopen(req, timeout=260))
        r = (d.get("result") or {}).get("list", [{}])[0] if d.get("result") else {}
        res = {"ok": bool(r.get("successList")), "why": r.get("errorReason"), "cost": r.get("timeCost")}
    except Exception as e:
        res = {"ok": False, "why": f"runner: {e}"}
    line = {"at": time.strftime("%H:%M:%S"), "port": port, "type": body["type"], "body": body, **res, "wall": round(time.time() - t, 1)}
    with open(LOG, "a", encoding="utf-8") as f: f.write(json.dumps(line, ensure_ascii=False) + "\n")
    print(json.dumps(line, ensure_ascii=False)[:220], flush=True)
    time.sleep(4)
    return res
WX, WK = 18971, 18970
for r in range(1, 3):
    order(WX, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo夜测{r}-1：微信私聊发消息"})
    order(WX, {"type": 203, "titleList": ["测试群"], "receivedContent": f"Echo夜测{r}-2：微信群发消息"})
    order(WK, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo夜测{r}-3：企微私聊发消息"})
    order(WK, {"type": 203, "titleList": ["企微测试群"], "receivedContent": f"Echo夜测{r}-4：企微群发消息"})
for port, app in ((WK, "企微"), (WX, "微信")):
    g = f"Echo夜测群{app}"
    if order(port, {"type": 206, "selectList": ["蓝海乐", "主人蓝海乐"], "groupName": g, "groupAnnouncement": "Echo夜测公告"})["ok"]:
        renamed = order(port, {"type": 207, "groupName": g, "newGroupName": g + "2", "newGroupAnnouncement": "Echo夜测公告2"})["ok"]
        name = g + "2" if renamed else g
        if not order(port, {"type": 219, "groupName": name})["ok"] and renamed:
            name = g; order(port, {"type": 219, "groupName": name})
        order(port, {"type": 290, "titleList": [name]})
print("DONE", flush=True)
