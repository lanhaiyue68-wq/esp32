"""mlog.py <log> <HH:MM:SS from> <to> [grep words...]: the lines of a span with every run of Chinese masked but the
test chats' names; board commands, signal lines left out. With words: only lines holding one of them."""
import sys, re
SAFE = ("文件传输助手", "企微测试群", "修后", "同时", "收到请忽略", "各回各的")
log, a, b, words = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
def mask(m):
    s = m.group(0)
    for k in SAFE:
        if k in s: return s if len(s) <= len(k) + 6 else k + "▢"
    return "▢"
for line in open(log, encoding="utf-8", errors="replace"):
    if not line.startswith("2026-12-09T"): continue
    t = line[11:19]
    if not (a <= t <= b): continue
    if any(k in line for k in ("BLE signal", "ipad plan", " arrive ", "cmd #", "idle nudge")): continue
    if words and not any(w in line for w in words): continue
    print(line[11:23] + " " + re.sub(r"[\u3400-\u9fff][\u3400-\u9fff\w（）()·、&，。！？：；\-]*", mask, line[24:].rstrip())[:210])
