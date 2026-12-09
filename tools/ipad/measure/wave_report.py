"""wave_report.py <driver output .jsonl> [--pull]: what one round through the live kernel showed.

The driver (agent-toolbox/lan-kernel/server/wave237.py) writes one JSON line per finished job (大藍) or send (小藍).
This adds, from 小藍's debug.log over USB (kept beside this script in ipadlog/ with --pull), where each send's seconds
went, and how often the watch did the things worth a look for speed (same chat opened again and again, the keyboard
put down before the field's tap, a chat searched for, a correction that started over). Chat names inside the log are
not printed; the three test chats are.
"""
import asyncio, inspect, json, os, re, statistics, sys

HERE = os.path.dirname(os.path.abspath(__file__))
LOGDIR = os.path.join(HERE, "ipadlog")
TEST = {"文件传输助手", "测试群", "企微测试群"}


def pull():
    # this folder's arrow.py must not be taken for the `arrow` package the USB tools import
    sys.path[:] = [p for p in sys.path if os.path.abspath(p or ".") != HERE]
    sys.path.insert(0, os.path.dirname(HERE))
    import lan_usb_ipad as L

    async def go():
        svc = await L.afc()
        os.makedirs(LOGDIR, exist_ok=True)
        for name in ("debug.log", "debug.1.log"):
            try:
                r = svc.get_file_contents("/Documents/" + name)
                b = await r if inspect.isawaitable(r) else r
                open(os.path.join(LOGDIR, name), "wb").write(b)
            except Exception:
                pass
    asyncio.run(go())


def secs(stamp):  # 2026-12-09T03:08:01.123Z -> seconds of the day
    h, m, s = stamp[11:13], stamp[14:16], stamp[17:23]
    return int(h) * 3600 + int(m) * 60 + float(s)


def med(v):
    return round(statistics.median(v), 1) if v else None


def main():
    if "--pull" in sys.argv:
        pull()
    rows = []
    for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
        line = line.strip()
        if line.startswith("{"):
            try:
                rows.append(json.loads(line))
            except ValueError:
                pass
    start = next((r["at"] for r in rows if r.get("start")), None)
    jobs = [r for r in rows if r.get("who") == "dalan" and "n" in r and "status" in r]
    sends = [r for r in rows if r.get("who") == "xiaolan" and "n" in r and "ok" in r]

    print(f"== 大藍 {sum(1 for j in jobs if j['status'] == 'succeeded')}/{len(jobs)} succeeded"
          f" | check passed {sum(1 for j in jobs if str(j.get('check')) in ('passed', 'pass', 'True'))}"
          f" | with picture {sum(1 for j in jobs if j.get('pictures'))}"
          f" | seconds median {med([j['s'] for j in jobs if j['status'] == 'succeeded'])}"
          f" max {max([j['s'] for j in jobs], default=None)}"
          f" | wait before start median {med([j['picked_s'] for j in jobs if j.get('picked_s') is not None])}")
    for j in jobs:
        print(f"  {j['n']:>2} {j['status']:<10} {j['s']:>6}s check={j.get('check')} pics={j.get('pictures')} steps={j.get('steps')}"
              f" {('→' + j['reply_to']) if j.get('reply_to') else ''} | {j.get('answer', '')[:90]}")

    print(f"== 小藍 {sum(1 for s in sends if s['ok'])}/{len(sends)} sent | seconds median {med([s['s'] for s in sends if s['ok']])}"
          f" max {max([s['s'] for s in sends], default=None)}")
    for chat in sorted({s["chat"] for s in sends}):
        mine = [s for s in sends if s["chat"] == chat]
        print(f"  {chat}: {sum(1 for s in mine if s['ok'])}/{len(mine)} median {med([s['s'] for s in mine if s['ok']])}"
              f" min {min([s['s'] for s in mine if s['ok']], default=None)} max {max([s['s'] for s in mine], default=None)}")
    for s in sends:
        if not s["ok"]:
            print(f"  FAILED #{s['n']} {s['chat']} after {s['s']}s: {s.get('why')}")

    # 小藍's own log for the same stretch
    path = os.path.join(LOGDIR, "debug.log")
    if not (start and os.path.exists(path)):
        return
    day = None
    lines = []
    for name in ("debug.1.log", "debug.log"):
        p = os.path.join(LOGDIR, name)
        if os.path.exists(p):
            lines += open(p, encoding="utf-8", errors="replace").read().splitlines()
    t0 = int(start[0:2]) * 3600 + int(start[3:5]) * 60 + int(start[6:8])
    today = max((l[:10] for l in lines if re.match(r"\d{4}-\d\d-\d\dT", l)), default="")
    win = [l for l in lines if l.startswith(today) and len(l) > 24 and secs(l) >= t0 - 5]
    count = lambda pat: sum(1 for l in win if re.search(pat, l))
    print(f"== 小藍 log since {start} ({len(win)} lines)")
    print("  orders taken:", count(r"chattool: \d+ message\(s\) to send"),
          "| sent:", count(r"typed into .*; sent"),
          "| searched for the chat:", count(r"is not in view on the list; searching"),
          "| keyboard put down before the field's tap:", count(r"before the field's tap; put down first"),
          "| corrections that started over:", count(r"starting over from"),
          "| still off after corrections:", count(r"still off after \d+ corrections"),
          "| pointer not seen, drawn back:", count(r"pointer not seen; drawn back"))
    print("  QA asks answered:", count(r"QA callback"), "| nothing to send:", count(r"QA callback.*nothing to send"),
          "| model looked at pictures:", count(r"media: .* looked at \d+ picture"),
          "| banner sheets enlarged:", count(r"as a sheet \(a banner clicked\); its"),
          "| line down/up:", count(r"chattool: disconnected"), "/", count(r"chattool: connected"))
    opens = {}
    for l in win:
        m = re.search(r"red mark on (.+?) \(", l)
        if m:
            opens[m.group(1)] = opens.get(m.group(1), 0) + 1
    again = sorted(opens.values(), reverse=True)
    print(f"  red-marked chats opened: {sum(again)} times over {len(again)} chats; the most for one chat: {again[:5]}")
    # each order: from taken to sent
    took = None
    spans = []
    for l in win:
        if re.search(r"chattool: \d+ message\(s\) to send", l):
            took = secs(l)
        m = re.search(r"typed into (.+?); sent", l)
        if m and took is not None:
            spans.append((m.group(1) if m.group(1) in TEST else "(other)", round(secs(l) - took, 1)))
            took = None
    if spans:
        print("  order taken → sent on the iPad, seconds: median", med([s for _, s in spans]), "| each:",
              " ".join(f"{s}" for _, s in spans))
    fails = [l[11:19] + " " + re.sub(r"「[^」]*」", "「…」", l[25:150]) for l in win if re.search(r"not sent|did not|failed|失败|could not", l) and "chattool" not in l]
    for f in fails[:12]:
        print("  !", f)


main()
