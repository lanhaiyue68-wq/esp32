# meas.py: raw pointer moves on the iPad through Echo's test channel, each looked at before and after.
# usage: python meas.py <label> "<cmd> dx dy" ...   (cmd: stroke = raw straight counts; move = Echo's own path)
# Stops when the pointer is not seen or a move's reckoned end leaves the box (never by an edge or a corner).
import subprocess, sys, os, time, json
from PIL import Image

P = os.path.expandvars(r"%APPDATA%\uv\tools\pymobiledevice3\Scripts\python.exe")
TOOL = r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad\lan_usb_ipad.py"
T = os.path.expandvars(r"%TEMP%\t218")
BOX = (0.36, 0.42, 0.93, 0.94)       # x0, y0, x1, y1: the blank right pane of Settings
PER = (1 / 1080.0, 1 / 1441.0)       # rough screen fraction a count, for the reckoned end only


def run(*a):
    return subprocess.run([P, TOOL, *a], capture_output=True, text=True, encoding="utf-8", errors="replace").stdout.strip()


def seen():
    f = os.path.join(T, "meas.jpg")
    run("frame", f)
    im = Image.open(f).convert("RGB"); w, h = im.size; px = im.load()
    pts = [(x, y) for y in range(0, h, 2) for x in range(0, w, 2)
           if px[x, y][0] > 200 and px[x, y][1] < 80 and px[x, y][2] < 80 and not (x > w * 0.8 and y < h * 0.04)]
    if len(pts) < 20: return None
    xs = sorted(p[0] for p in pts); ys = sorted(p[1] for p in pts)
    return xs[len(xs) // 2] / w, ys[len(ys) // 2] / h


def main():
    label, cmds = sys.argv[1], sys.argv[2:]
    box = BOX if "--anywhere" not in cmds else (0.05, 0.05, 0.95, 0.95)
    cmds = [c for c in cmds if c != "--anywhere"]
    at = None
    for _ in range(3):           # the pointer hides itself after ~3 s at rest; any report shows it again
        run("board", "stroke 60 0"); run("board", "stroke -60 0")
        time.sleep(0.6)
        at = seen()
        if at: break
    if at is None: print("pointer not seen; nothing sent"); return
    print("start %.3f %.3f" % at)
    out = open(os.path.join(T, "meas.jsonl"), "a", encoding="utf-8")
    prev = None
    for c in cmds:
        verb, dx, dy = c.split()[0], int(c.split()[1]), int(c.split()[2])
        n = (dx * dx + dy * dy) ** 0.5
        tb = [(0, 0), (60, 6), (80, 10), (100, 14), (130, 20), (160, 28), (200, 40), (250, 56), (320, 88), (400, 132), (500, 202)]
        px = next((a[1] + (b[1] - a[1]) * (n - a[0]) / (b[0] - a[0]) for a, b in zip(tb, tb[1:]) if n <= b[0]), 202 + 0.9 * (n - 500)) * 1.08
        end = (at[0] + (dx / n) * px / 960, at[1] + (dy / n) * px / 1280)
        back = prev is not None and (dx, dy) == (-prev[0], -prev[1])   # a move back the way it came ends where it began
        prev = (dx, dy)
        if not back and not (box[0] <= end[0] <= box[2] and box[1] <= end[1] <= box[3]):
            print("%s: would end near (%.3f, %.3f), outside the box; stopped" % (c, end[0], end[1])); break
        r = run("board", c)
        time.sleep(0.9)
        now = seen()
        if now is None: print("%s: pointer not seen after it; stopped (%s)" % (c, r[-80:])); break
        mx, my = now[0] - at[0], now[1] - at[1]
        print("%-18s moved %+.4f %+.4f  -> %.3f %.3f" % (c, mx, my, now[0], now[1]))
        out.write(json.dumps({"label": label, "cmd": c, "from": at, "to": now, "moved": [mx, my], "t": time.time()}) + "\n"); out.flush()
        at = now


main()
