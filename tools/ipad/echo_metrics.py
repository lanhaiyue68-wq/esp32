"""Echo (小藍 on the iPad): one night's numbers off its debug.log — the same yardstick every time (245, 12-10).

    python tools/ipad/echo_metrics.py <debug.log> [from-ISO] [to-ISO]

Prints, with no chat's name or message (they are masked): sends done and not done (by reason), chats opened by their
red mark and what for, 245's own counters, and each part of a reply's time (mark → read → reply ready → typing → sent)
as p50 / p90. Pull the log with lan_usb_ipad.py (Documents/debug.log, debug.1.log before it).
"""
import collections
import datetime as dt
import re
import sys

LINE = re.compile(r"^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?)Z (.*)$")


def rows(path, since=None, until=None):
    out = []
    for raw in open(path, encoding="utf-8", errors="replace"):
        m = LINE.match(raw.rstrip("\n"))
        if not m:
            continue
        t = dt.datetime.fromisoformat(m.group(1))
        if (since and t < since) or (until and t > until):
            continue
        out.append((t, m.group(2)))
    return out


def masked(s):
    return re.sub(r"「[^」]*」", "「…」", s)


def pct(v, p):
    v = sorted(v)
    return v[min(len(v) - 1, int(len(v) * p))]


def main():
    since = dt.datetime.fromisoformat(sys.argv[2]) if len(sys.argv) > 2 else None
    until = dt.datetime.fromisoformat(sys.argv[3]) if len(sys.argv) > 3 else None
    R = rows(sys.argv[1], since, until)
    if not R:
        print("no lines")
        return
    hours = (R[-1][0] - R[0][0]).total_seconds() / 3600
    print(f"span {R[0][0]:%m-%d %H:%M} → {R[-1][0]:%H:%M}Z ({hours:.1f} h, {len(R)} lines)")

    count = collections.Counter()
    why = collections.Counter()
    for _, s in R:
        if re.search(r"typed into .+; sent", s):
            count["sent"] += 1
        m = re.search(r"the message to .+ not sent: (.*)$", s)
        if m:
            count["not sent"] += 1
            why[masked(m.group(1))[:60]] += 1
        m = re.search(r"watch: (\w+): red mark on ", s)
        if m:
            count[f"opened by its mark ({m.group(1)})"] += 1
        if "is a WeCom group, WeCom done with it: opened to clear its mark" in s:
            count["WeChat opened a WeCom group to clear its mark"] += 1
        if "is not the last line read there (no red mark): opened again" in s:
            count["opened again for a list line"] += 1
        if "was asked of the QA callback moments ago; not asked again" in s:
            count["the same line not asked twice"] += 1
        if "the ones looked at, read another way; none new" in s:
            count["245 media read again, not reported again"] += 1
        if "its field clicked and 小藍's keyboard up meanwhile" in s:
            count["245 field made ready while the reply came"] += 1
        if "made ready while the reply came, 小藍's keyboard up on it; not clicked again" in s:
            count["245 send used the field made ready"] += 1
        if "no reply came for the field made ready" in s:
            count["245 field made ready, no reply came"] += 1
        if "the aim corrected" in s or "aimed again" in s:
            count["pointer corrections"] += 1
    for k in sorted(count):
        print(f"  {k:<48} {count[k]}")
    done = count["sent"] + count["not sent"]
    if done:
        print(f"  send success {count['sent'] / done:.1%}")
    for w, n in why.most_common(8):
        print(f"    not sent ×{n}: {w}")

    # one cycle: a chat opened by its red mark, up to the send into it
    cyc, cur = [], None
    for t, s in R:
        m = re.search(r"watch: (\w+): red mark on (.+?) \(", s)
        if m:
            cur = {"app": m.group(1), "chat": m.group(2), "open": t, "media": 0}
            continue
        if not cur:
            continue
        c = re.escape(cur["chat"])
        if "new" not in cur and re.search(c + r": \d+ new \(", s):
            cur["new"] = t
        if re.search(c + r": (image|voice|video|link|file).* to open and look at", s):
            cur["media"] += 1
        if "q" not in cur and re.search(r"QA reply for " + c + r" queued", s):
            cur["q"] = t
        if "kb" not in cur and "q" in cur and "keyboard bridge: queued" in s and not s.split("queued ")[-1].startswith("0 "):
            cur["kb"] = t
        if re.search(r"typed into " + c + r"; sent", s):
            cur["sent"] = t
            cyc.append(cur)
            cur = None
        elif (t - cur["open"]).total_seconds() > 300:
            cur = None
    seg = collections.defaultdict(list)
    for c in cyc:
        o, n, q, k, s = c["open"], c.get("new", c["open"]), c.get("q"), c.get("kb"), c["sent"]
        kind = "media" if c["media"] else "text"
        seg["1 mark → read"].append((n - o).total_seconds())
        if q:
            seg[f"2 read → reply ready ({kind})"].append((q - n).total_seconds())
        if q and k:
            seg["3 reply ready → typing"].append((k - q).total_seconds())
        if k:
            seg["4 typing → sent"].append((s - k).total_seconds())
        seg[f"T mark → sent ({kind})"].append((s - o).total_seconds())
    for k in sorted(seg):
        v = seg[k]
        print(f"  {k:<34} n={len(v):<4} p50 {pct(v, .5):5.1f} s   p90 {pct(v, .9):5.1f} s")


if __name__ == "__main__":
    main()
