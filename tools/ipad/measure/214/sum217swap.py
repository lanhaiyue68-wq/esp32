import json, collections
rows = [json.loads(l) for l in open("t217swap.jsonl", encoding="utf-8") if l.strip()]
bad = [x for x in rows if not x["ok"]]
print("swapped (WeCom left, WeChat right) on 217:", len(rows), "sent,", len(rows) - len(bad), "ok,", len(bad), "not sent")
c = collections.Counter((x["side"], x["type"]) for x in rows); cb = collections.Counter((x["side"], x["type"]) for x in bad)
print("  by kind:", ", ".join(f"{s}{t} {c[(s, t)] - cb[(s, t)]}/{c[(s, t)]}" for (s, t) in sorted(c)))
for x in bad: print("  NOT SENT", x["at"], x["side"], x["type"], x["to"], (x.get("say") or "")[:22], "|", (x.get("why") or "")[:70])
notes = collections.Counter((x.get("why") or "")[:26] for x in rows if x["ok"] and x.get("why"))
for k, v in notes.items(): print("  sent with a note:", v, "x", k)
