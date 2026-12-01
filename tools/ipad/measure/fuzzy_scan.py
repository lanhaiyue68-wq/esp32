"""Do 214's three looser text matches take one real line for another? Every 「…」 line in the project's test records and
the iPad's logs, each pair tried: A the line wanted (sent / to quote / a file's name), B another line read."""
import glob, io, os, re, sys, unicodedata
hasattr(sys.stdout, "reconfigure") and sys.stdout.reconfigure(encoding="utf-8")
ROOT = r"E:\AgentStorage\esp32\iphone-agent-build13"
texts = set()
files = glob.glob(ROOT + r"\docs\*.md") + [ROOT + r"\progress.md", ROOT + r"\bugs.md"] + glob.glob(os.path.join(os.environ["TEMP"], "hopm", "debug6.txt")) + sys.argv[1:]
for f in files:
    try: s = open(f, encoding="utf-8", errors="replace").read()
    except OSError: continue
    for mt in re.finditer(r"「([^「」\n]{5,80})」", s): texts.add(mt.group(1))
texts = sorted(texts)
def alnum(c): return unicodedata.category(c)[0] in "LN" or unicodedata.category(c) == "Mn"
def plainP(s): return "".join(c for c in s if unicodedata.category(c)[0] in "LN")           # XiaoLanPanes.plain
def plainM(s): return "".join(c for c in s if not c.isspace() and unicodedata.category(c)[0] not in "PS")  # XiaoLanMediaFind.plain
def isnum(c): return unicodedata.category(c)[0] == "N"
def han(c): return 0x4E00 <= ord(c) <= 0x9FFF
def signature(t):
    p = plainP(t)
    return p[-6:] if len(p) >= 4 else None
def one_misread_sig(read, sig):
    if len(sig) < 6 or len(read) < len(sig): return False
    for i in range(len(read) - len(sig) + 1):
        d = [(a, b) for a, b in zip(read[i:i + len(sig)], sig) if a != b]
        if len(d) == 1 and not any(isnum(a) or isnum(b) for a, b in d): return True
    return False
def one_dropped(read, sig):
    if len(sig) < 6: return False
    return any(not isnum(sig[j]) and (sig[:j] + sig[j + 1:]) in read for j in range(1, len(sig) - 1))
def one_misread(a, b):
    if a == b or min(len(a), len(b)) < 5 or abs(len(a) - len(b)) > 1: return False
    if len(a) == len(b):
        d = [(x, y) for x, y in zip(a, b) if x != y]
        return len(d) == 1 and han(d[0][0]) and han(d[0][1])
    long, short = (a, b) if len(a) > len(b) else (b, a)
    i = next((k for k, (x, y) in enumerate(zip(long, short)) if x != y), len(short))
    return han(long[i]) and long[i + 1:] == short[i:]
def one_han_misread(read, want):
    w = want[:len(read)]
    if len(read) < 8 or len(read) != len(w): return False
    d = [(x, y) for x, y in zip(read, w) if x != y]
    return len(d) == 1 and han(d[0][1])
def quote_old(t, want):
    if t == want: return True
    return (min(len(t), len(want)) >= 4 and (want.startswith(t) or t.startswith(want) or t in want)) or one_misread(t, want)
print(len(texts), "distinct lines")
dropped, hanm, filem = [], [], []
PP = [(t, plainP(t), plainM(t)) for t in texts]
stems = sorted({re.sub(r"\.[A-Za-z0-9]{2,5}$", "", t).replace(" ", "").lower() for t in texts if re.search(r"\.(pdf|docx?|xlsx?|pptx?|txt|zip|jpg|png|mp4)$", t, re.I)})
for a, pa, ma in PP:
    sig = signature(a)
    for b, pb, mb in PP:
        if a == b: continue
        if sig and len(sig) == 6 and one_dropped(pb, sig) and sig not in pb and not one_misread_sig(pb, sig): dropped.append((a, b))
        if one_han_misread(mb, ma) and not quote_old(mb, ma): hanm.append((a, b))
for x in stems:
    for y in stems:
        if x != y and len(x) >= 6 and len(y) >= len(x):
            for i in range(len(y) - len(x) + 1):
                d = [(p, q) for p, q in zip(y[i:i + len(x)], x) if p != q]
                if len(d) == 1 and not any(isnum(p) or isnum(q) for p, q in d): filem.append((x, y)); break
for name, hits in (("a send's signature with a letter not read (oneDropped)", dropped), ("a quote's line with one Chinese character read wrong (oneHanMisread)", hanm), ("a file's name one letter off (findFile)", filem)):
    print(f"{name}: {len(hits)} pairs")
    for a, b in hits[:12]: print("   wanted:", a, "| taken:", b)
print("file stems:", len(stems))
