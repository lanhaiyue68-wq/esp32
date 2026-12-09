"""odd_lines.py <log files...> [--from HH:MM:SS] [--to HH:MM:SS] [--day YYYY-MM-DD]: the lines of a debug log that say something went
wrong or was done again, grouped by their wording (names, numbers and quoted words taken out), most frequent first,
with the first and last time each was seen. For a look over a whole test for what nobody has looked at yet.
"""
import collections, re, sys

args = sys.argv[1:]
lo, hi, day = "00:00:00", "23:59:59", ""
files = []
i = 0
while i < len(args):
    if args[i] == "--from":
        lo = args[i + 1]; i += 2
    elif args[i] == "--to":
        hi = args[i + 1]; i += 2
    elif args[i] == "--day":
        day = args[i + 1]; i += 2
    else:
        files.append(args[i]); i += 1

WORDS = re.compile(r"fail|not |no |never|error|wrong|lost|gave up|given up|again|once more|retry|timed out|timeout|refus|"
                   r"denied|crash|restart|stuck|left alone|unknown|cannot|could not|did not|didn't|too |stale|dropped|"
                   r"disconnect|未连接|失败|没有|超时|不到", re.I)
SKIP = re.compile(r"BLE signal|cmd #|ipad gain|no correction|not counted as sent|nothing to send|no number|"
                  r"0 new \(nothing|its field not tapped|not tapped")
groups = collections.OrderedDict()
for f in files:
    for line in open(f, encoding="utf-8", errors="replace"):
        m = re.match(r"\d{4}-\d\d-\d\dT(\d\d:\d\d:\d\d)\.\d+Z (.*)", line)
        if not m or not (lo <= m[1] <= hi) or (day and not line.startswith(day)):
            continue
        s = m[2]
        if not WORDS.search(s) or SKIP.search(s):
            continue
        k = re.sub(r"「[^」]*」", "「…」", s)
        k = re.sub(r"(watch: (?:wechat|wework): )[^:]{1,40}: ", r"\1▢: ", k)
        k = re.sub(r"\([^)]*\)", "(…)", k)
        k = re.sub(r"\d+(\.\d+)?", "N", k)
        k = re.sub(r"to [^ ]+ failed", "to ▢ failed", k)[:150]
        g = groups.setdefault(k, [0, m[1], m[1]])
        g[0] += 1
        g[2] = m[1]
for k, (n, a, b) in sorted(groups.items(), key=lambda kv: -kv[1][0]):
    print(f"{n:4d}  {a}–{b}  {k}")
