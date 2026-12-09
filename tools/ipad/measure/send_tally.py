"""send_tally.py <from HH:MM:SS> <to HH:MM:SS> [...more pairs]: 小藍's own count of the server's send orders in a time
span, from its debug log (ipadlog/, pulled by wave_report.py --pull): orders heard, how many it reported failed and
why. For each 「没有发出去」 it also prints what the list's preview read after the send, the text's own number beside
it: a preview that begins with this order's number is a message that went out and was reported failed.
Only the test chats' names are printed.
"""
import collections, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TEST = ("文件传输助手", "测试群", "企微测试群")
rows = []
for name in ("debug.1.log", "debug.log"):
    p = os.path.join(HERE, "ipadlog", name)
    if os.path.exists(p):
        for line in open(p, encoding="utf-8", errors="replace"):
            if re.match(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d", line):
                rows.append((line[11:19], line[25:].rstrip("\n")))

for lo, hi in zip(sys.argv[1::2], sys.argv[2::2]):
    part = [(at, s) for at, s in rows if lo <= at <= hi]
    heard = sum(1 for _, s in part if re.match(r"chattool: \d+ message\(s\) to send", s))
    fails = collections.Counter()
    notes = []
    wanted = preview = ""
    for at, s in part:
        m = re.search(r"the new line not read on the screen \(wanted …(.*?); read", s)
        if m:
            wanted = m[1]
        m = re.search(r"not counted as sent: the list's preview (.*)", s)
        if m:
            preview = m[1]
        m = re.match(r"chattool: 发消息 to (.+?) failed: (.*)", s)
        if m:
            chat = m[1] if m[1] in TEST else "（其他）"
            fails[(chat, re.sub(r"「[^」]*」", "「…」", m[2])[:44])] += 1
            if "里没有发出去" in m[2] and m[1] in TEST:
                notes.append(f"{at} {chat}: wanted …{wanted} | the list's preview {preview}")
            wanted = preview = ""
    print(f"{lo}–{hi}: orders heard {heard} | reported failed {sum(fails.values())}")
    for (chat, why), n in sorted(fails.items(), key=lambda kv: -kv[1]):
        print(f"    {n} × {chat}: {why}")
    for n in notes:
        print("      " + n)
