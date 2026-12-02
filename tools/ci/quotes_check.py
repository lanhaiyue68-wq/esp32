"""Lines added since 7a35c15 whose string quotes do not pair up (a literal the shell broke over two lines)."""
import subprocess, sys
d = subprocess.run(["git", "diff", "7a35c15", "--unified=0", "--", "ios/IPhoneAgent", "ios/IPhoneAgentTests"],
                   capture_output=True, cwd="E:/AgentStorage/esp32/iphone-agent-build13").stdout.decode("utf-8", "replace")
cur, bad = None, []
for l in d.splitlines():
    if l.startswith("+++ "):
        cur = l[6:]
    elif l.startswith("+") and not l.startswith("+++"):
        t = l[1:]
        if t.strip().startswith("//"):
            continue
        n, i, esc = 0, 0, False
        for ch in t:
            if esc:
                esc = False
            elif ch == chr(92):
                esc = True
            elif ch == '"':
                n += 1
        if n % 2 == 1 and '"""' not in t:
            bad.append((cur, t.strip()[:120]))
sys.stdout.reconfigure(encoding="utf-8")
print(len(bad))
for b in bad[:15]:
    print(b)
