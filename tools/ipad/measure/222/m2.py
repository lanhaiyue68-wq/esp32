# m2.py: raw board commands through Echo's test channel, the pointer looked for by what changed between two frames
# (a red thing that stays put — an icon — is not the pointer). Importable; as a script:
#   python m2.py <label> [--step N] [--box x0,y0,x1,y1] "<cmd> ..." ...
# cmd: "stroke dx dy [dx dy ...]" raw counts*4; "click"; anything else is sent as it is. The board's step is put back
# to 60 at the end whatever happens.
import subprocess, sys, os, time, json
from PIL import Image

P = os.path.expandvars(r"%APPDATA%\uv\tools\pymobiledevice3\Scripts\python.exe")
TOOL = r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad\lan_usb_ipad.py"
T = os.path.expandvars(r"%TEMP%\t218")
W, H = 960, 1280


def run(*a):
    return subprocess.run([P, TOOL, *a], capture_output=True, text=True, encoding="utf-8", errors="replace").stdout.strip()


_RAW = None
def board(cmd):
    # build 223 on: the app plans every move itself, so a measuring stroke is sent with `raw ` before it (as it is)
    global _RAW
    if _RAW is None:
        try: _RAW = "raw " if int(json.loads(run("status")).get("build", "0")) >= 223 else ""
        except Exception: _RAW = ""
    return run("board", (_RAW + cmd) if cmd.split()[0] in ("stroke", "move") else cmd)


def reds(name="m2.jpg"):
    f = os.path.join(T, name)
    run("frame", f)
    im = Image.open(f).convert("RGB"); w, h = im.size; px = im.load()
    return {(x, y) for y in range(0, h, 2) for x in range(0, w, 2)
            if px[x, y][0] > 200 and px[x, y][1] < 80 and px[x, y][2] < 80 and not (x > w * 0.8 and y < h * 0.04)}, (w, h)


def middle(pts, size):
    if len(pts) < 12: return None
    xs = sorted(p[0] for p in pts); ys = sorted(p[1] for p in pts)
    return xs[len(xs) // 2] / size[0], ys[len(ys) // 2] / size[1]


STILL = set()   # red that did not move over a wiggle: the screen's own


def locate():
    """The pointer by a wiggle: red that is there after it and was not part of the screen's own."""
    global STILL
    a, size = reds()
    board("stroke 120 0"); time.sleep(0.5)
    b, _ = reds()
    board("stroke -120 0"); time.sleep(0.5)
    c, _ = reds()
    STILL = a & b & c
    return middle(c - STILL, size)


def seen():
    pts, size = reds()
    return middle(pts - STILL, size)


def go(label, cmds, box=(0.03, 0.05, 0.97, 0.95), step=None, log=True):
    out = open(os.path.join(T, "m2.jsonl"), "a", encoding="utf-8")
    rows = []
    try:
        at = locate()
        if at is None: print("pointer not seen; nothing sent"); return rows
        print("start %.3f %.3f" % at)
        if step: board("step %d" % step)
        for c in cmds:
            r = board(c)
            time.sleep(0.9)
            if c.split()[0] != "stroke": print("%s -> %s" % (c, r[-60:])); continue
            now = seen()
            if now is None: print("%s: pointer not seen after it; stopped" % c[:40]); break
            v = [int(x) for x in c.split()[1:]]
            dx, dy = sum(v[0::2]), sum(v[1::2])
            mx, my = (now[0] - at[0]) * W, (now[1] - at[1]) * H
            row = {"label": label, "step": step or 60, "cmd": c, "sum": [dx, dy], "from": at, "to": now, "px": [mx, my], "t": time.time()}
            rows.append(row)
            if log: out.write(json.dumps(row) + "\n"); out.flush()
            print("%-26s sum %5d %5d  px %+7.1f %+7.1f  |px| %6.1f  -> %.3f %.3f" % (c[:26], dx, dy, mx, my, (mx * mx + my * my) ** 0.5, now[0], now[1]))
            at = now
            if not (box[0] <= now[0] <= box[2] and box[1] <= now[1] <= box[3]):
                print("outside the box; stopped"); break
    finally:
        if step or any(c.startswith("step") for c in cmds): board("step 60")
    return rows


if __name__ == "__main__":
    a = sys.argv[1:]
    label = a.pop(0); step = None; box = (0.03, 0.05, 0.97, 0.95)
    while a and a[0].startswith("--"):
        k = a.pop(0)
        if k == "--step": step = int(a.pop(0))
        if k == "--box": box = tuple(float(x) for x in a.pop(0).split(","))
    go(label, a, box=box, step=step)
