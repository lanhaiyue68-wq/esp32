# run4.py <hops> <seed> <table factor or "flat">: planned hops from a table made wrong on purpose, learning as it goes.
import sys, time, json, math, random, os
import m2, plan, learn
W, H = 960, 1280
spots = [(0.72, 0.62), (0.55, 0.86), (0.84, 0.84), (0.50, 0.56), (0.70, 0.75), (0.48, 0.90), (0.86, 0.56), (0.60, 0.64),
         (0.62, 0.70), (0.50, 0.72), (0.82, 0.90), (0.47, 0.52), (0.75, 0.54), (0.74, 0.90), (0.49, 0.78), (0.56, 0.80)]
n = int(sys.argv[1]); random.seed(int(sys.argv[2])); how = sys.argv[3]
if len(sys.argv) > 4:   # short hops about the pane's middle: a move gone half too far still ends on the pane
    spots = [(0.62, 0.66), (0.72, 0.74), (0.60, 0.78), (0.70, 0.64), (0.64, 0.72), (0.74, 0.68), (0.58, 0.70), (0.68, 0.80)]
true = list(plan._G["tab"])
if how == "flat": plan._G["tab"] = [sum(true) / len(true) * 1.3] * len(true)
else: plan._G["tab"] = [v * float(how) for v in true]
L = learn.Learner(plan._G["K"], plan._G["tab"])
try:
    at = m2.locate(); print("start", at, "table x", how)
    errs = []
    for k in range(n):
        tx, ty = spots[k % len(spots)]
        D = ((tx - at[0]) * W, (ty - at[1]) * H)
        plans = plan.plan(D)
        if not plans: print("no plan for %.0f %.0f" % D); continue
        p = random.choice(plans[:3])
        m2.board("step %d" % p[2]); m2.board("stroke " + " ".join("%d %d" % q for q in p[3])); time.sleep(0.9)
        now = m2.seen()
        if now is None: print("pointer not seen; stopped"); break
        got = ((now[0] - at[0]) * W, (now[1] - at[1]) * H)
        e = math.hypot(got[0] - D[0], got[1] - D[1]); errs.append(e)
        note = L.learn(p[2], p[4], got); plan._G["tab"] = L.tab
        print("%2d |%4.0f| step %2d x%d -> off %5.1f px (%+.0f%%)  %s" % (k + 1, math.hypot(*D), p[2], p[0], e, 100 * (math.hypot(*got) / math.hypot(*D) - 1), note or ""))
        at = now
        if not (0.40 <= now[0] <= 0.95 and 0.42 <= now[1] <= 0.96): print("left the blank pane; stopped"); break
    last = errs[-10:]
    print("last %d: within 7.7 px %d, median %.1f | table now/true: %s" % (len(last), sum(x <= 7.7 for x in last), sorted(last)[len(last) // 2], " ".join("%.2f" % (a / b) for a, b in zip(L.tab, true))))
finally:
    m2.board("step 60")
