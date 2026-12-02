import json, sys, io
MOCK = r"E:\AIProjects\worktool-lan-watch\tests\device-tools"
since = sys.argv[1] if len(sys.argv) > 1 else "2026-12-02T08:47:15"
for f, side in (("mockgeren.jsonl", "微信"), ("mockqiwei.jsonl", "企微")):
    print("==", side)
    for l in io.open(MOCK + "\\" + f, encoding="utf-8", errors="replace"):
        try: r = json.loads(l)
        except Exception: continue
        if r.get("at", "") < since: continue
        d = r.get("data") or {}; at = r["at"][11:19]
        if r.get("kind") == "in":
            for x in d.get("list", []):
                if x.get("type") == 101:
                    print(at, "收到", "|", x.get("groupName") or x.get("receivedName"), "|", (x.get("rawSpoken") or "").replace("\n", " / ")[:150], "| atMe:", x.get("atMe"))
                elif x.get("type") not in (None, 11):
                    print(at, "結果", x.get("type"), "ok" if x.get("successList") else "FAIL", (x.get("errorReason") or "")[:60])
        elif r.get("kind") == "qa":
            q = d.get("in", {}); print(at, "  回覆", "|", (d.get("reply") or "")[:70].replace("\n", " "), "|", d.get("how"))
