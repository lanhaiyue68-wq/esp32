"""Steer the iPad pointer to a frame pixel (960x1280 frame) by closed-loop moves, then optionally click.
usage: steer.py X Y [click]   — prints each step; clicks only when within 10 px."""
import subprocess, sys, os, re
TOOLS = r"E:\AgentStorage\esp32\iphone-agent-build13\tools\ipad"
PY = os.path.expandvars(r"%APPDATA%\uv\tools\pymobiledevice3\Scripts\python.exe")
JPG = os.path.join(os.environ["TEMP"], "claude", "steer.jpg")
tx, ty = float(sys.argv[1]), float(sys.argv[2])
click = len(sys.argv) > 3 and sys.argv[3] == "click"

def run(args):
    return subprocess.run([PY, os.path.join(TOOLS, "lan_usb_ipad.py")] + args, capture_output=True, text=True,
                          encoding="utf-8", errors="replace").stdout.strip()

def where():
    run(["board", "move 40 0"]); run(["board", "move -40 0"])  # the pointer hides itself when idle
    run(["frame", JPG])
    out = subprocess.run(["py", "-3.13", "-I", os.path.join(TOOLS, "measure", "ring_pointer_proto.py"), JPG],
                         capture_output=True, text=True, encoding="utf-8", errors="replace").stdout
    m = re.findall(r"\((\d+), (\d+), \d+, \d+\)", out)
    return (float(m[0][0]), float(m[0][1])) if len(m) == 1 else None

gain = 3.7  # units per frame px with AssistiveTouch on (v41, measured 11-26)
p = where()
for i in range(8):
    if p is None:
        print("pointer not found; stop"); sys.exit(1)
    dx, dy = tx - p[0], ty - p[1]
    print(f"step {i}: pointer {p}, off {dx:+.0f},{dy:+.0f}, gain {gain:.2f}")
    if abs(dx) <= 10 and abs(dy) <= 10:
        if click:
            print(run(["board", "click"]))
            print("clicked at", p)
        sys.exit(0)
    ux, uy = round(dx * gain), round(dy * gain)
    run(["board", f"move {ux} {uy}"])
    q = where()
    if q is not None:
        moved = ((q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2) ** 0.5
        want = (dx * dx + dy * dy) ** 0.5
        if moved > 20 and want > 20:
            gain = max(0.3, min(6, gain * want / moved))
    p = q
print("not within 10 px after 8 steps; no click"); sys.exit(2)
