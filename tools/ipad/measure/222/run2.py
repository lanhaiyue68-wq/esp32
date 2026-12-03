# run2.py: hops between spots in the blank pane, each a planned curve with its own step; first landing against the aim.
import sys, time, json, math, random, os
import m2, plan
W, H = 960, 1280
spots = [(0.80, 0.60), (0.55, 0.90), (0.88, 0.88), (0.47, 0.50), (0.70, 0.75), (0.45, 0.92), (0.90, 0.52), (0.60, 0.62),
         (0.62, 0.66), (0.50, 0.70), (0.86, 0.93), (0.44, 0.48), (0.75, 0.50), (0.74, 0.92), (0.46, 0.78), (0.52, 0.80)]
random.seed(int(sys.argv[2]) if len(sys.argv) > 2 else 7)
n = int(sys.argv[1]) if len(sys.argv) > 1 else 8
out = open(os.path.join(m2.T, "run2.jsonl"), "a", encoding="utf-8")
try:
    at = m2.locate()
    print("start", at)
    errs = []
    for k in range(n):
        tx, ty = spots[k % len(spots)]
        D = ((tx - at[0]) * W, (ty - at[1]) * H)
        plans = plan.plan(D)
        if not plans: print("no plan for", D); continue
        p = random.choice(plans[:3])
        cmd = "stroke " + " ".join("%d %d" % q for q in p[3])
        m2.board("step %d" % p[2]); m2.board(cmd); time.sleep(0.9)
        now = m2.seen()
        if now is None: print("pointer not seen; stopped"); break
        got = ((now[0] - at[0]) * W, (now[1] - at[1]) * H)
        ex, ey = got[0] - D[0], got[1] - D[1]
        along = (ex * D[0] + ey * D[1]) / math.hypot(*D)
        errs.append(math.hypot(ex, ey))
        print("hop %6.0f %6.0f |%4.0f| step %2d x%d bow %+.2f -> err %+5.1f %+5.1f (|%4.1f| px, along %+5.1f = %+.1f%%)" % (
            D[0], D[1], math.hypot(*D), p[2], p[0], p[6], ex, ey, errs[-1], along, 100 * along / math.hypot(*D)))
        out.write(json.dumps({"D": D, "step": p[2], "n": p[0], "bow": p[6], "pieces": p[3], "got": got, "from": at, "to": now, "t": time.time()}) + "\n"); out.flush()
        at = now
    if errs:
        errs.sort(); print("first landing: median %.1f px, within 7.7 px: %d of %d, worst %.1f" % (errs[len(errs) // 2], sum(e <= 7.7 for e in errs), len(errs), errs[-1]))
finally:
    m2.board("step 60")
