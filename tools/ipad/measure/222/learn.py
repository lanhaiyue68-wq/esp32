# learn.py: the gain table learning from where each planned move really went (what the app will do by itself).
import math
FAR, AGREE = 0.12, 1.10
class Learner:
    def __init__(self, K, tab):
        self.K, self.tab = list(K), list(tab)
        n = len(K); self.far = [[] for _ in range(n)]; self.near = [[] for _ in range(n)]; self.own = [False] * n
        self.calm = 4; self.last = None      # the last far word: (knot, ratio)
    def knot(self, c): return min(range(len(self.K)), key=lambda i: abs(self.K[i] - c))
    def unsure(self): return self.calm < 4
    def _take(self, at, f):
        """The knots `at` re-fit by f; every knot with no word of its own goes along, less the farther it is."""
        took = 0
        for j in range(len(self.K)):
            if j in at: self.tab[j] *= f; self.own[j] = True
            elif not self.own[j]:
                self.tab[j] *= f; took += 1
            else: continue
            self.far[j] = []; self.near[j] = []
        return took
    def learn(self, c, pred, obs):
        pl = math.hypot(*pred)
        if pl < 20: return None
        along = (obs[0] * pred[0] + obs[1] * pred[1]) / pl
        across = abs(obs[0] * pred[1] - obs[1] * pred[0]) / pl
        r = along / pl
        if not (0.15 <= r <= 6) or across > max(12, 0.25 * pl): return "not taken (%.2f, across %.0f)" % (r, across)
        k = self.knot(c)
        if abs(r - 1) > FAR:
            self.calm = 0; self.recent = []
            last, self.last = self.last, (k, r)
            # two moves in a row, of different steps, far off by the same ratio: the pointer's speed changed
            if last is not None and last[0] != k and max(last[1], r) / min(last[1], r) <= AGREE:
                f = (last[1] + r) / 2; self.wide = abs(last[0] - k) >= 2
                took = self._take((last[0], k), f); self.last = None
                return "RE-FIT knots %d, %d x%.2f (%d taken along%s)" % (self.K[last[0]], self.K[k], f, took, ", all the way" if self.wide else "")
            self.far[k] = (self.far[k] + [r])[-2:]
            if len(self.far[k]) == 2 and max(self.far[k]) / min(self.far[k]) <= AGREE:
                f = sum(self.far[k]) / 2; self.wide = False
                took = self._take((k,), f); self.last = None
                return "RE-FIT knot %d x%.2f (%d taken along)" % (self.K[k], f, took)
            return "far %.2f" % r
        self.far[k] = []; self.last = None; self.calm += 1; self.own[k] = True
        if self.calm >= 12: self.own = [False] * len(self.K)
        # three near words in a row on one side, whatever their steps: the whole table a little
        self.recent = (getattr(self, "recent", []) + [r])[-3:]
        if len(self.recent) == 3 and (all(x > 1.015 for x in self.recent) or all(x < 0.985 for x in self.recent)):
            m = sorted(self.recent)[1]; f = 1 + (0.8 if abs(m - 1) >= 0.03 else 0.5) * (m - 1)
            self.tab = [v * f for v in self.tab]; self.recent = []; self.near = [[] for _ in self.K]
            return "the whole table x%.3f" % f
        self.near[k] = (self.near[k] + [r])[-3:]
        if len(self.near[k]) >= 3:
            m = sorted(self.near[k])[1]; self.near[k] = []
            if abs(m - 1) > 0.015:
                self.tab[k] *= 1 + 0.8 * (m - 1)
                return "knot %d x%.3f" % (self.K[k], 1 + 0.8 * (m - 1))
        return None
