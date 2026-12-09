"""send_phases.py [from HH:MM:SS] [to HH:MM:SS]: where each send's seconds went, from 小藍's debug log (ipadlog/, pulled
by wave_report.py --pull). Per send that ended in 「typed into …; sent」: the pointer's way to the field (first hop →
last arrive), the wait for a keyboard (last arrive → text queued; with or without a second click on the field), the
typing (queued → typed). And, per ten minutes, how the pointer's arrivals went. No chat names are printed.
"""
import os, re, statistics, sys

HERE = os.path.dirname(os.path.abspath(__file__))
lo = sys.argv[1] if len(sys.argv) > 1 else "00:00:00"
hi = sys.argv[2] if len(sys.argv) > 2 else "23:59:59"
rows = []
for name in ("debug.1.log", "debug.log"):
    p = os.path.join(HERE, "ipadlog", name)
    if os.path.exists(p):
        for line in open(p, encoding="utf-8", errors="replace"):
            m = re.match(r"\d{4}-\d\d-\d\dT(\d\d):(\d\d):(\d\d)\.(\d+)Z (.*)", line)
            if m and lo <= line[11:19] <= hi:
                rows.append((int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3]) + int(m[4]) / 1000, line[11:19], m[5]))


def med(xs):
    return round(statistics.median(xs), 1) if xs else None


sends = []
for i, (t, at, text) in enumerate(rows):
    if "; sent (the field emptied after the return)" not in text:
        continue
    q = next((j for j in range(i, max(i - 40, -1), -1) if "keyboard bridge: queued" in rows[j][2]), None)
    if q is None:
        continue
    typed = next((rows[j][0] for j in range(q, i + 1) if "typed by the keyboard" in rows[j][2]), t)
    hop = arrive = None
    more = own = late = False
    for j in range(q, max(q - 60, -1), -1):
        s = rows[j][2]
        if "no keyboard after the field's tap; once more" in s:
            more = True
        if "a keyboard came up late after the field's tap" in s:
            late = True
        if "the keyboard came up with" in s and "its field not tapped" in s:
            own = True
            break
        if s.startswith("arrive (") and arrive is None:
            arrive = rows[j][0]
        if s.startswith("tap (") and ": hop " in s:
            hop = rows[j][0]
            break
        if "; sent (the field emptied" in s or "chattool: 发消息" in s:
            break
    sends.append({"at": at, "kind": "came up by itself" if own else "second click" if more else "late keyboard" if late else "first click",
                  "travel": round(arrive - hop, 1) if hop and arrive else None,
                  "kbwait": round(rows[q][0] - arrive, 1) if arrive and not own else None, "typing": round(typed - rows[q][0], 1)})

print(f"sends that ended sent: {len(sends)}")
for kind in ("first click", "second click", "late keyboard", "came up by itself"):
    g = [s for s in sends if s["kind"] == kind]
    if g:
        print(f"  {kind}: {len(g)} | pointer to the field median {med([s['travel'] for s in g if s['travel'] is not None])} s"
              f" | wait for the keyboard median {med([s['kbwait'] for s in g if s['kbwait'] is not None])} s | typing median {med([s['typing'] for s in g])} s")
print("  each (time kind travel/kbwait/typing):", " ".join(f"{s['at'][3:]}{s['kind'][0]}:{s['travel']}/{s['kbwait']}/{s['typing']}" for s in sends))

print("pointer arrivals per ten minutes (clean = no correction needed):")
buckets = {}
for t, at, s in rows:
    b = buckets.setdefault(at[:4] + "0", {"clean": 0, "corrected": 0, "unseen": 0, "edge": 0, "drawn": 0, "refit": 0})
    if s.startswith("arrive ("):
        if "no correction" in s:
            b["clean"] += 1
        elif "correcting by" in s:
            b["corrected"] += 1
            m = re.search(r"seen at \(([\d.]+), ([\d.]+)\)", s)
            if m and (float(m[1]) < 0.01 or float(m[1]) > 0.985 or float(m[2]) < 0.01 or float(m[2]) > 0.985):
                b["edge"] += 1
        elif "pointer not seen" in s:
            b["unseen"] += 1
    if "drawn back toward the screen's middle" in s:
        b["drawn"] += 1
    if "ipad plan:" in s and "the table ×" in s:
        b["refit"] += 1
for k in sorted(buckets):
    b = buckets[k]
    if sum(b.values()):
        print(f"  {k}: clean {b['clean']} | corrected {b['corrected']} (seen at a screen edge {b['edge']}) | not seen {b['unseen']} | drawn back {b['drawn']} | table re-fits {b['refit']}")
