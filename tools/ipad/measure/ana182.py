"""Compact analysis of Echo debug.log since a UTC time: per-order timeline, back-to-list outcomes, watch notes.
usage: py -3.12 ana182.py <debug.log> <since e.g. 2026-11-25T18:53> [--orders]"""
import re, sys, collections, datetime as dt

LOG, SINCE = sys.argv[1], sys.argv[2]
SHOW = "--orders" in sys.argv


def ts(line):
    return dt.datetime.strptime(line[:23], "%Y-%m-%dT%H:%M:%S.%f").timestamp()


lines = [l.rstrip("\n") for l in open(LOG, encoding="utf-8", errors="replace") if l[:4] == "2026" and l[:len(SINCE)] >= SINCE]
noise = re.compile(r"BLE signal|cmd #\d+ move -?17 0 |chattool: (connected|disconnected)")
orders, cur = [], None
back = collections.Counter()
notes = collections.Counter()
for l in lines:
    if noise.search(l):
        continue
    m = l[25:]
    if "message(s) to send" in m:
        cur = {"t0": ts(l), "at": l[11:19], "lines": [], "first": None, "ret": None, "dismiss": None}
        orders.append(cur)
    if cur is not None:
        t = ts(l) - cur["t0"]
        if t > 40:
            cur = None
        else:
            if "cmd #" not in m:
                cur["lines"].append(f"{t:5.1f} {m[:150]}")
            if cur["first"] is None and m.startswith("tap ("):
                cur["first"] = t
            if "typed into" in m:
                cur["ret"] = t
                cur["app"] = m.split(":")[1].strip()
            if cur["ret"] is not None and cur["dismiss"] is None and "click → ok" in m and t > cur["ret"]:
                cur["dismiss"] = t
    if ": back: " in m or "back to the list" in m or "finding it first" in m:
        app = "wework" if "wework" in m else "wechat"
        if "pointer seen at" in m:
            back[app, "clicked"] += 1
        elif "not seen below the arrow" in m:
            back[app, "not seen (no click)"] += 1
        elif "not placed below the arrow" in m:
            back[app, "not placed (no click)"] += 1
        elif "finding it first" in m:
            back[app, "retry after find"] += 1
        elif "back to the list" in m:
            back[app, "quiet -> back"] += 1
        else:
            back[app, m[:60]] += 1
    for key in ("a window's app not told", "Echo in front", "no bare chat background", "left alone", "message(s) reported",
                "not reported", "learned", "did not open", "pointer not seen after a correction", "clicking at the estimate",
                "shows 按住 说话", "red mark on", "order withheld", "keyboard menu", "not confirmed", "search"):
        if key in m:
            notes[key] += 1

print(f"lines {len(lines)} since {SINCE}; orders {len(orders)}")
for o in orders:
    seg = f"first-tap {o['first']:.1f}" if o["first"] is not None else "first-tap -"
    seg += f"  return {o['ret']:.1f}" if o["ret"] is not None else "  return -"
    seg += f"  dismiss-click {o['dismiss']:.1f}" if o["dismiss"] is not None else ""
    print(f"  {o['at']} {o.get('app', '?'):7s} {seg}")
    if SHOW:
        for x in o["lines"][:40]:
            print("      " + x)
print("back:", dict(sorted(back.items())))
print("notes:", dict(notes.most_common()))
