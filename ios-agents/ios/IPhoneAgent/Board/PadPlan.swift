import Foundation

/// 223 (user 12-03, the iPad's 跟踪速度 at its fastest: 「先維持拉滿」, 「這個自己學也要寫進去…以后電腦不在了，自己跑的時候也能夠
/// 邊跑邊學…哪怕以后真的有人拖動那個速度，我們也能盡最快的速度把它學會」): an iPad move planned to land where it is aimed
/// at any tracking speed, and what it learns from where each move really went.
///
/// Measured on the owner's iPad 9 that night (221, raw strokes from the computer, each looked at before and after —
/// docs/pointer-self-learning.md, tools/ipad/measure/222): the same stroke goes the same way every time, to the pixel.
/// - The board (hid_bridge.ino v38–v41, `round on`) sends a stroke as reports `step` counts long, `step` the lesser of
///   the one set and a quarter of the stroke's length, and what is left over as a last, shorter report.
/// - iPadOS moves the pointer, for each report, by its counts times a gain that grows with the report's size: at the
///   fastest speed 0.46 px a count at 8 counts a report, 1.41 at 32, 2.85 at 62 (of a 960 px wide picture of the
///   screen), nearly alike every way. The first report goes as if `kick` counts longer; the short last one barely counts.
/// So with the step left to the board (a quarter of the length) a move goes as the square of its length — no one gain
/// fits (221's first landings were 20–35 % off) — and where it can stop jumps 12–23 px with every count more a report.
///
/// Here the app names the step: `step c`, then one curve whose chord is the distance over the gain at c (less the
/// kick) and whose bow is made just so deep that its arc is a whole number of reports of c — no short last report.
/// The stroke is chopped here as the board will chop it, where it lands is reckoned report by report, and its end is
/// moved till that is the target. From the computer, on the iPad: of 57 moves the fit had not seen, 50–700 px, 52
/// first landed within 7.7 px (0.008 of the screen), 4.5 px the middle one; of 29 of 9–110 px, all; 5–8 reports
/// (0.15–0.24 s) a move. Still one Bezier curve in one go, its bow, side and bulge random.
enum PadPlan {
    struct Piece: Equatable { var x: Int; var y: Int }
    struct Report: Equatable {
        var x: Int, y: Int
        var length: Double { (Double(x) * Double(x) + Double(y) * Double(y)).squareRoot() }
    }
    /// What the board sends for a stroke: its reports in counts, the step it used, how many of them were whole.
    struct Chop: Equatable { var reports: [Report]; var step: Int; var full: Int }

    // MARK: The board's chopping

    /// A stroke's pieces (app units, four to a count) chopped as hid_bridge.ino chops them with `round on`: the step is
    /// the lesser of `limit` and a quarter of the stroke's length (its pieces' longer sides, in counts), 2 at the least;
    /// the counts pile up piece by piece and leave as reports `step` long along what is piled up; the rest goes last.
    static func chop(_ pieces: [Piece], step limit: Int) -> Chop {
        let length = pieces.reduce(0) { $0 + max(abs($1.x), abs($1.y)) } / 4
        let step = max(2, min(limit, length / 4))
        var rx = 0, ry = 0, bx = 0, by = 0, full = 0
        var out: [Report] = []
        for p in pieces {
            let tx = p.x + bx, ty = p.y + by
            let cx = tx / 4, cy = ty / 4  // toward zero, as the board's C
            (bx, by) = (tx - cx * 4, ty - cy * 4)
            rx += cx
            ry += cy
            while rx * rx + ry * ry >= step * step {
                let len = (Double(rx) * Double(rx) + Double(ry) * Double(ry)).squareRoot()
                var sx = rx, sy = ry
                if len > Double(step) {
                    sx = Int((Double(rx) * Double(step) / len).rounded())
                    sy = Int((Double(ry) * Double(step) / len).rounded())
                }
                if sx == 0 && sy == 0 { break }
                out.append(Report(x: sx, y: sy))
                full += 1
                rx -= sx
                ry -= sy
            }
        }
        if rx != 0 || ry != 0 { out.append(Report(x: rx, y: ry)) }
        return Chop(reports: out, step: step, full: full)
    }

    // MARK: The iPad's gain

    /// Counts a report at which the gain is kept (between them it runs straight; under the first, straight to nothing).
    static let knots: [Double] = [8, 16, 24, 32, 40, 48, 56, 62]
    /// Px a count (of a 960 px wide screen) at the knots, fitted to 108 moves on the owner's iPad 9, 12-03, its 跟踪速度
    /// at its fastest: where learning starts from.
    static let fastest: [Double] = [0.4644, 0.7469, 1.0979, 1.4121, 1.7611, 2.1089, 2.5190, 2.8516]
    /// The first report of a move goes as if this many counts longer.
    static let kick = 21.65
    /// Off the axes a report goes this much differently at 45° (measured: 1 % further).
    static let skew = -0.010
    /// Px a count of the short last report (measured: 10 to 35 counts after reports of 60 went 6–8 px).
    static let tailGain = 0.3
    /// The picture's width the gain is in.
    static let width = 960.0

    static func gain(_ c: Double, _ t: [Double]) -> Double {
        guard t.count == knots.count, c > 0 else { return 0 }
        if c <= knots[0] { return t[0] * c / knots[0] }
        for i in 1..<knots.count where c <= knots[i] {
            return t[i - 1] + (t[i] - t[i - 1]) * (c - knots[i - 1]) / (knots[i] - knots[i - 1])
        }
        return t[t.count - 1]
    }

    /// 290 (小藍 288, 01-02 03:55Z, three calibrations, each lost at the check by the top: the table was the middle speed's,
    /// the iPad's had gone to the fastest. The first move went 1.80 of what was reckoned, and the whole table was made
    /// 1.80 as large; but the fastest goes as far as the middle with reports of 8 counts, 1.9 times at 27, 2.4 at 59: the
    /// long move to the check went 1.35 of its way, into the status bar, where no app is told of a click). The table of the
    /// speed at which a report of `c` counts goes `want` px a count: the two measured, or what lies between them (and a
    /// little beyond, the nearer one's shape); and how far it is from the middle (0) to the fastest (1). nil where the two
    /// go alike (short reports) or the speed is like neither.
    static func at(speed want: Double, step c: Double, apart: Double = 1.25) -> Speed? {
        let slow = gain(c, middle), fast = gain(c, fastest)
        guard want > 0, slow > 0, fast / slow >= apart else { return nil }
        let s = log(want / slow) / log(fast / slow)
        let k: Double = abs(s) <= 0.15 ? 0 : abs(s - 1) <= 0.15 ? 1 : min(1, max(0, s))
        let t = zip(middle, fastest).map { pow($0, 1 - k) * pow($1, k) }
        let rest = abs(k - s) <= 0.15 ? 1 : want / gain(c, t)
        guard rest >= 0.35, rest <= 2.5 else { return nil }
        return Speed(table: t.map { $0 * rest }, along: k, times: rest)
    }
    /// A pointer speed: its table, how far it lies from the middle (0) to the fastest (1), and how many times the nearer
    /// one's when it is beyond them. `least`: the screen's edge stopped the move, it is at least so fast.
    struct Speed {
        var table: [Double], along: Double, times: Double
        var least = false
        var pace: Double { PadPlan.gain(40, table) }
        /// What two moves in a row say together; nil when they speak for different speeds.
        static func agreed(_ a: Speed, _ b: Speed) -> Speed? {
            switch (a.least, b.least) {
            case (false, false):
                return abs(a.along - b.along) <= 0.25 && max(a.times, b.times) / min(a.times, b.times) <= 1.25 ? b : nil
            case (true, true): return a.pace > b.pace ? a : b
            case (true, false): return a.pace <= 1.25 * b.pace ? b : nil
            case (false, true): return b.pace <= 1.25 * a.pace ? a : nil
            }
        }
    }

    /// Where the pointer is after each report of a chopped stroke (px from where it began), by the gain.
    static func path(_ c: Chop, _ t: [Double]) -> [(x: Double, y: Double)] {
        var x = 0.0, y = 0.0
        var out: [(x: Double, y: Double)] = []
        for (i, r) in c.reports.enumerated() {
            let len = r.length
            guard len > 0 else { continue }
            var g = tailGain
            if i < c.full {
                let s = sin(2 * atan2(abs(Double(r.y)), abs(Double(r.x))))
                g = gain(len, t) * (1 - skew * s * s)
            }
            let k = i == 0 ? 1 + kick / len : 1
            x += Double(r.x) * g * k
            y += Double(r.y) * g * k
            out.append((x, y))
        }
        return out
    }
    /// Where a chopped stroke lands (px from where it began).
    static func predict(_ c: Chop, _ t: [Double]) -> (x: Double, y: Double) { path(c, t).last ?? (0, 0) }

    // MARK: The curve

    /// A cubic Bezier from nothing to `C` (app units) in `n` pieces, its two control points `a` and 1 − `a` along it
    /// and `bow` of its length off it to `side` (1 or −1).
    static func bezier(to C: (x: Double, y: Double), bow: Double, side: Double, a: Double, count n: Int) -> [Piece] {
        let len = (C.x * C.x + C.y * C.y).squareRoot()
        guard len > 0, n > 0 else { return [] }
        let ux = C.x / len, uy = C.y / len, z = 1 - a
        let off = (x: -uy * side * bow * len, y: ux * side * bow * len)
        let c1 = (x: C.x * a + off.x, y: C.y * a + off.y), c2 = (x: C.x * z + off.x, y: C.y * z + off.y)
        var out: [Piece] = []
        var last = (x: 0, y: 0)
        for i in 1...n {
            let t = Double(i) / Double(n), u = 1 - t
            var q = (x: Int((3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * C.x).rounded()),
                     y: Int((3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * C.y).rounded()))
            if i == n { q = (Int(C.x.rounded()), Int(C.y.rounded())) }
            if q.x != last.x || q.y != last.y { out.append(Piece(x: q.x - last.x, y: q.y - last.y)) }
            last = q
        }
        return out
    }
    /// How many pieces a curve to `C` goes in (the board takes 40 a stroke).
    static func pieceCount(_ C: (x: Double, y: Double)) -> Int {
        min(30, max(8, Int((C.x * C.x + C.y * C.y).squareRoot() / 80)))
    }

    /// The bow at which the curve to `C` is just `n` whole reports of `c` counts (its arc n × c): nil when no bow
    /// between 2 % and 30 % makes it so, or the board would not take that step for it.
    static func fitBow(_ C: (x: Double, y: Double), side: Double, a: Double, step c: Int, reports n: Int)
        -> (bow: Double, pieces: [Piece], chop: Chop)? {
        let count = pieceCount(C)
        func made(_ b: Double) -> (full: Int, pieces: [Piece], chop: Chop) {
            let p = bezier(to: C, bow: b, side: side, a: a, count: count)
            let ch = chop(p, step: c)
            return (ch.step == c ? ch.full : -1, p, ch)
        }
        var lo = 0.02, hi = 0.30
        if made(lo).full >= n || made(hi).full < n { return nil }
        for _ in 0..<24 {
            let mid = (lo + hi) / 2
            if made(mid).full >= n { hi = mid } else { lo = mid }
        }
        let m = made(hi)
        return m.full == n ? (hi, m.pieces, m.chop) : nil
    }

    struct Plan {
        var step: Int
        var pieces: [Piece]
        var reports: Int
        var predicted: (x: Double, y: Double)
        var bow: Double
    }

    /// A move of `D` px (of the 960 px wide screen) as a step and a curve. `inside`: whether a place on its way (px from
    /// its start) is on the screen — a curve that leaves it is not taken. nil: none found (under ~4 px, or no curve
    /// fits): the move goes the old way.
    static func plan(_ D: (x: Double, y: Double), table t: [Double],
                     random: (ClosedRange<Double>) -> Double = { Double.random(in: $0) },
                     inside: (((x: Double, y: Double)) -> Bool)? = nil) -> Plan? {
        let dist = (D.x * D.x + D.y * D.y).squareRoot()
        guard dist >= 3, t.count == knots.count else { return nil }
        func onScreen(_ c: Chop) -> Bool {
            guard let inside else { return true }
            return path(c, t).allSatisfy(inside)
        }
        func off(_ p: (x: Double, y: Double)) -> Double { ((p.x - D.x) * (p.x - D.x) + (p.y - D.y) * (p.y - D.y)).squareRoot() }
        var found: [(n: Int, err: Double, plan: Plan)] = []
        if dist < 30 {
            // a small correction: small reports, a little bow, its arc not fitted (a count there is a fraction of a px)
            for c in [6, 5, 4, 3, 2] {
                let g = gain(Double(c), t)
                guard g > 0 else { continue }
                let chord = dist / g - kick
                guard chord >= 4.2 * Double(c), chord <= 13 * Double(c) else { continue }
                for _ in 0..<6 {
                    let bow = random(0.10...0.22), side: Double = random(0...1) < 0.5 ? -1 : 1, a = random(0.25...0.38)
                    var C = (x: D.x / dist * chord * 4, y: D.y / dist * chord * 4)
                    var ok = true
                    for _ in 0..<5 {
                        let ch = chop(bezier(to: C, bow: bow, side: side, a: a, count: 8), step: c)
                        guard ch.step == c else { ok = false; break }
                        let px = predict(ch, t)
                        C = (C.x + (D.x - px.x) / g * 4, C.y + (D.y - px.y) / g * 4)
                    }
                    guard ok else { continue }
                    let pieces = bezier(to: C, bow: bow, side: side, a: a, count: 8)
                    let ch = chop(pieces, step: c)
                    guard ch.step == c, onScreen(ch) else { continue }
                    let px = predict(ch, t)
                    if off(px) <= 2.5 {
                        found.append((ch.full, off(px), Plan(step: c, pieces: pieces, reports: ch.reports.count, predicted: px, bow: bow * side)))
                    }
                }
                if !found.isEmpty { break }
            }
        } else {
            let most = dist >= 110 ? 8 : 12  // a short move may take a few more, smaller reports
            for c in stride(from: 60, through: 3, by: -1) {
                let g = gain(Double(c), t)
                guard g > 0 else { continue }
                let chord = dist / g - kick  // counts
                guard chord >= 3.5 * Double(c) else { continue }
                var n = max(5, Int((chord / Double(c)).rounded(.up)))
                while n <= most, Double(n * c) <= chord * 1.2 {
                    let first: Double = random(0...1) < 0.5 ? -1 : 1
                    for side in [first, -first, first, -first] {  // either side, two bulges each: the first that fits
                        let a = random(0.25...0.38)
                        var C = (x: D.x / dist * chord * 4, y: D.y / dist * chord * 4)
                        var fits = true
                        for _ in 0..<4 {  // the end moved till the reckoning lands on the target
                            guard let f = fitBow(C, side: side, a: a, step: c, reports: n) else { fits = false; break }
                            let px = predict(f.chop, t)
                            C = (C.x + (D.x - px.x) / g * 4, C.y + (D.y - px.y) / g * 4)
                        }
                        guard fits, let f = fitBow(C, side: side, a: a, step: c, reports: n), onScreen(f.chop) else { continue }
                        let tail = f.chop.reports.count > n ? f.chop.reports[f.chop.reports.count - 1].length : 0
                        let px = predict(f.chop, t)
                        if tail <= 2, off(px) <= 3.5 {
                            found.append((n, off(px), Plan(step: c, pieces: f.pieces, reports: f.chop.reports.count, predicted: px, bow: f.bow * side)))
                            break
                        }
                    }
                    n += 1
                }
                if found.count >= 6 { break }
            }
        }
        guard !found.isEmpty else { return nil }
        found.sort { ($0.n, $0.err) < ($1.n, $1.err) }
        // one of the three quickest: which curve it is stays random
        let pick = min(found.count - 1, Int(random(0...1) * Double(min(3, found.count))))
        return found[pick].plan
    }

    /// A held stroke (a drag, a swipe: its shape is the caller's) made as long as it takes to go `want` px along its own
    /// way, the board chopping it at `limit`: its pieces multiplied by one factor. nil: nothing to send.
    static func held(_ pieces: [Piece], want: Double, table t: [Double], step limit: Int) -> [Piece]? {
        let sum = pieces.reduce((x: 0, y: 0)) { ($0.x + $1.x, $0.y + $1.y) }
        let len = (Double(sum.x) * Double(sum.x) + Double(sum.y) * Double(sum.y)).squareRoot()
        guard len > 0, want > 0, t.count == knots.count else { return nil }
        let u = (x: Double(sum.x) / len, y: Double(sum.y) / len)
        func scaled(_ k: Double) -> [Piece] {
            var at = (x: 0, y: 0), sent = (x: 0, y: 0)
            var out: [Piece] = []
            for p in pieces {
                at = (at.x + p.x, at.y + p.y)
                let now = (x: Int((Double(at.x) * k).rounded()), y: Int((Double(at.y) * k).rounded()))
                if now.x != sent.x || now.y != sent.y { out.append(Piece(x: now.x - sent.x, y: now.y - sent.y)) }
                sent = now
            }
            return out
        }
        func went(_ k: Double) -> Double {
            let p = predict(chop(scaled(k), step: limit), t)
            return p.x * u.x + p.y * u.y
        }
        var lo = 0.01, hi = 16.0
        guard went(hi) >= want else { return scaled(hi) }
        for _ in 0..<40 {
            let mid = (lo + hi) / 2
            if went(mid) >= want { hi = mid } else { lo = mid }
        }
        // where it can stop goes in jumps (a count more a report): the nearer of the two sides of the jump
        let out = abs(went(lo) - want) < abs(went(hi) - want) ? scaled(lo) : scaled(hi)
        return out.isEmpty ? nil : out
    }

    // MARK: What each move teaches

    /// The gain's table and what the last moves said of it. A move planned to go `p` and seen to go `o`: the ratio of
    /// the two along `p` is what the table is off by at that move's step.
    /// - More than 12 % off (`far`): two such in a row, of different steps, within 10 % of each other — or two at one
    ///   step — and the pointer's speed has changed: those knots are re-fit at once, and every knot with no word of
    ///   its own goes with them (one 跟踪速度 moves the whole table). A knot borne out by its own moves stays.
    /// - Within 12 %: three in a row on one side move the whole table a little; three at one knot move that knot.
    /// One odd reading (another red thing taken for the pointer, the pointer read on its way) changes nothing.
    struct Learner {
        var table: [Double]
        var far: [[Double]]
        var near: [[Double]]
        var own: [Bool]
        var calm = 4
        var lastKnot: Int?
        var lastRatio = 1.0
        var recent: [Double] = []
        var hops: [[Double]]  // 274: what the last short hops at each knot said
        var lastSpeed: Speed?  // 290: the pointer speed the last move far off spoke for

        init(table: [Double]) {
            self.table = table
            hops = Array(repeating: [], count: table.count)
            far = Array(repeating: [], count: table.count)
            near = Array(repeating: [], count: table.count)
            own = Array(repeating: false, count: table.count)
        }

        static let farFrom = 0.12, agree = 1.10
        static func knot(_ c: Int) -> Int {
            var best = 0
            for i in PadPlan.knots.indices where abs(PadPlan.knots[i] - Double(c)) < abs(PadPlan.knots[best] - Double(c)) { best = i }
            return best
        }
        /// After a far reading and until four moves have landed as reckoned: the table is not to be trusted near an edge.
        var unsure: Bool { calm < 4 }

        /// 274 (小藍 273, 12-28 08:55: two corrections at steps by 13–16 went 1.30 of what was reckoned, five other knots were
        /// taken along ×1.30, and the next long move went 0.78; 6 of the 13 such re-fits of that day came from the two
        /// slowest knots, whose readings run from 0.3 to 1.7): the other knots go along only when the pointer's speed itself
        /// has changed (under 0.6 or over 1.6, as `correctionScale`), and never on the word of the slow knots alone.
        static let slowKnots = 2
        static func speedChanged(_ f: Double) -> Bool { f < 0.6 || f > 1.6 }

        private mutating func take(_ at: [Int], _ f: Double, others: Bool) -> Int {
            var took = 0
            for j in table.indices {
                if at.contains(j) {
                    own[j] = true
                } else if own[j] || !others {
                    continue
                } else {
                    took += 1
                }
                table[j] = min(12, max(0.02, table[j] * f))
                far[j] = []
                near[j] = []
            }
            return took
        }

        /// 274 (小藍 268 and 273, 12-28): the short hop onto the back arrow, a slow one (steps by 8–16), taught nothing, as it
        /// ends by the screen's edge. Up to 04:18 all of 38 were on the arrow (0.84–1.05 of the way wanted); then the table
        /// was put back to its start (two backs failed), the long moves re-fit it for themselves and took the slow knots
        /// along, and 12 of the next 41 hops went past the arrow (steps by 8: 1.4–2.3 times too far), each a round lost.
        /// Two hops at one knot that agree put that knot right, and no other: a hop says nothing of the long moves.
        mutating func learnHop(step c: Int, predicted p: (x: Double, y: Double), observed o: (x: Double, y: Double)) -> String? {
            let pl = (p.x * p.x + p.y * p.y).squareRoot()
            guard pl >= 20, table.count == PadPlan.knots.count else { return nil }
            let along = (o.x * p.x + o.y * p.y) / pl, across = abs(o.x * p.y - o.y * p.x) / pl
            let r = along / pl
            guard (0.3...4).contains(r), across <= max(12, 0.35 * pl) else { return nil }
            let k = Self.knot(c)
            hops[k] = Array((hops[k] + [r]).suffix(2))
            guard hops[k].count == 2, let lo = hops[k].min(), let hi = hops[k].max(), hi / lo <= 1.25 else { return nil }
            let f = (lo * hi).squareRoot()
            guard abs(f - 1) > Self.farFrom else { return nil }
            hops[k] = []
            table[k] = min(12, max(0.02, table[k] * f))
            own[k] = true
            return String(format: "two short hops at steps by %.0f went %.2f of what was reckoned: that knot ×%.2f", PadPlan.knots[k], f, f)
        }

        /// 290 (owner 01-02: 「不管這個速度變快變慢，他都能夠自適應」): another speed is another curve. Two moves in a row that
        /// speak for the same one, whatever their steps, and the table is that speed's (their ratios differ — 1.4 at 16
        /// counts a report, 2.4 at 56 — so the two-in-a-row of `learn` seldom agreed: rehearsed by numbers, eleven taps till
        /// it was right again, now two). Reports under ~20 counts go too much alike at every speed to say. In the iPad's
        /// logs of 12-20 to 01-01, 1,400 aims, two such moves came once, on a day the speed had been changed.
        /// `atLeast`: the edge stopped the move, where it taught nothing before and was corrected as far again too far.
        mutating func says(step c: Int, ratio r: Double, atLeast: Bool = false) -> String? {
            guard table.count == PadPlan.knots.count, r < 0.78 || r > 1.28 else { return nil }
            var word = PadPlan.at(speed: PadPlan.gain(Double(c), table) * r, step: Double(c), apart: 1.6)
            if word == nil, atLeast, r > 1.28, c >= 20 { word = Speed(table: PadPlan.fastest, along: 1, times: 1) }
            word?.least = atLeast
            guard let now = word else { return nil }
            guard let was = lastSpeed, let both = Speed.agreed(was, now) else {
                lastSpeed = now
                return nil
            }
            self = Learner(table: both.table)
            calm = 0
            return String(format: "two moves in a row say the iPad's pointer speed is %.2f of the way from the middle to the fastest, ×%.2f: the table of that speed", both.along, both.times)
        }

        /// What a move teaches; a line for the log when something was said.
        mutating func learn(step c: Int, predicted p: (x: Double, y: Double), observed o: (x: Double, y: Double)) -> String? {
            let pl = (p.x * p.x + p.y * p.y).squareRoot()
            guard pl >= 20, table.count == PadPlan.knots.count else { return nil }
            let along = (o.x * p.x + o.y * p.y) / pl, across = abs(o.x * p.y - o.y * p.x) / pl
            let r = along / pl
            guard (0.15...6).contains(r), across <= max(12, 0.25 * pl) else {
                return String(format: "a move reckoned to go %.0f px went %.2f of it, %.0f px to the side: not taken for the pointer", pl, r, across)
            }
            let k = Self.knot(c)
            if abs(r - 1) > Self.farFrom {
                if let said = says(step: c, ratio: r) { return said }  // 290
                // 274: a slow step's odd reading says nothing of the long moves; and one that fell short is no reason to aim
                // the next four shorter still (each then needs the short hop, the one that misses)
                if k >= Self.slowKnots, r > 1 || Self.speedChanged(r) { calm = 0 }
                recent = []
                var before: (knot: Int, ratio: Double)?
                if let was = lastKnot { before = (was, lastRatio) }
                lastKnot = k
                lastRatio = r
                if let b = before, b.knot != k, max(b.ratio, r) / min(b.ratio, r) <= Self.agree {
                    let f = (b.ratio + r) / 2
                    let took = take([b.knot, k], f, others: min(b.knot, k) >= Self.slowKnots || Self.speedChanged(f))
                    lastKnot = nil
                    return String(format: "two moves in a row went %.2f and %.2f of what was reckoned (steps by %.0f and %.0f): the pointer's speed changed — the table ×%.2f there, %ld knots taken along",
                                  b.ratio, r, PadPlan.knots[b.knot], PadPlan.knots[k], f, took)
                }
                far[k] = Array((far[k] + [r]).suffix(2))
                if far[k].count == 2, let lo = far[k].min(), let hi = far[k].max(), hi / lo <= Self.agree {
                    let f = (far[k][0] + far[k][1]) / 2
                    let took = take([k], f, others: k >= Self.slowKnots && Self.speedChanged(f))
                    lastKnot = nil
                    return String(format: "two moves at steps by %.0f went %.2f of what was reckoned: the table ×%.2f there, %ld knots taken along",
                                  PadPlan.knots[k], f, f, took)
                }
                return String(format: "a move at step %ld went %.2f of what was reckoned (far; one more that agrees re-fits)", c, r)
            }
            far[k] = []
            lastKnot = nil
            lastSpeed = nil
            calm += 1
            own[k] = true
            if calm >= 12 { own = Array(repeating: false, count: table.count) }
            recent = Array((recent + [r]).suffix(3))
            if recent.count == 3, recent.allSatisfy({ $0 > 1.015 }) || recent.allSatisfy({ $0 < 0.985 }) {
                let m = recent.sorted()[1]
                let f = 1 + (abs(m - 1) >= 0.03 ? 0.8 : 0.5) * (m - 1)
                table = table.map { min(12, max(0.02, $0 * f)) }
                recent = []
                near = Array(repeating: [], count: table.count)
                return String(format: "three moves in a row went %.3f of what was reckoned: the whole table ×%.3f", m, f)
            }
            near[k] = Array((near[k] + [r]).suffix(3))
            if near[k].count >= 3 {
                let m = near[k].sorted()[1]
                near[k] = []
                if abs(m - 1) > 0.015 {
                    let f = 1 + 0.8 * (m - 1)
                    table[k] = min(12, max(0.02, table[k] * f))
                    return String(format: "three moves at steps by %.0f went %.3f of what was reckoned: that knot ×%.3f", PadPlan.knots[k], m, f)
                }
            }
            return nil
        }
    }

    static let tableKey = "padPlanTableV1"
    /// 282: the table as 小藍 had learned it on the owner's iPad 9 by 12-31, its 跟踪速度 about the middle: the shape is not
    /// the fastest's made smaller (0.98 of it at 8 counts a report, 0.42 at 62).
    static let middle: [Double] = [0.4528, 0.5347, 0.5837, 0.7413, 0.8688, 0.9649, 1.0219, 1.1894]
    /// The table in use and what the last moves said (kept across launches: the table only; 282: and across an update that
    /// empties the app's settings, in SettingsKeep's file).
    @MainActor static var learner: Learner = {
        func good(_ v: [Double]?) -> [Double]? { v.flatMap { $0.count == PadPlan.knots.count && $0.allSatisfy { $0 > 0 } ? $0 : nil } }
        return Learner(table: good(UserDefaults.standard.array(forKey: PadPlan.tableKey) as? [Double]) ?? PadPlan.fastest)
    }()
    /// 282 (小藍 277, 12-30 09:09Z: the update emptied the settings, the table with them; calibration found the pointer at
    /// 0.55 of the fastest's and made the whole of that table 0.55 as large — a third too much for the long moves, too
    /// little for the short. 27 of the next hour's 49 long moves fell short, 2 of the 690 in the twenty hours before):
    /// what calibration's first move says of a table nothing was ever learned on. About half the fastest: the middle's own.
    /// 290: with the step the move was made at, the table of the speed it speaks for (at).
    @MainActor static func startFrom(_ f: Double, step c: Int? = nil) {
        if let c, let known = at(speed: gain(Double(c), learner.table) * f, step: Double(c)) {
            put(Learner(table: known.table))
        } else if learner.table == fastest, (0.38...0.66).contains(f) { put(Learner(table: middle)) } else { rescale(f) }
    }
    /// What a planned move, seen where it stopped, teaches; the table kept when it changed. A line for the log, or nil.
    @MainActor static func learn(step: Int, predicted: (x: Double, y: Double), observed: (x: Double, y: Double)) -> String? {
        let before = learner.table
        let said = learner.learn(step: step, predicted: predicted, observed: observed)
        if learner.table != before { UserDefaults.standard.set(learner.table, forKey: tableKey) }
        return said
    }
    /// 290: a planned move stopped by the screen's edge: how far it went of what was reckoned, by the way it was free to
    /// go; `least` when neither was. nil when it says nothing.
    static func edgeWord(predicted p: (x: Double, y: Double), observed o: (x: Double, y: Double),
                         stopped: (x: Bool, y: Bool)) -> (ratio: Double, least: Bool)? {
        guard let f = homeSpeed(predicted: p, observed: o, stopped: stopped) else { return nil }
        func says(_ p: Double, _ o: Double) -> Bool { abs(p) >= 40 && o / p >= 0.1 }
        return (f, !(says(p.x, o.x) && !stopped.x || says(p.y, o.y) && !stopped.y))
    }
    /// 290: what such a move teaches (Learner.says).
    @MainActor static func learnAtEdge(step: Int, word: (ratio: Double, least: Bool)) -> String? {
        let said = learner.says(step: step, ratio: word.ratio, atLeast: word.least)
        if said != nil { UserDefaults.standard.set(learner.table, forKey: tableKey) }
        return said
    }
    /// 274: the same for a short hop (Learner.learnHop).
    @MainActor static func learnHop(step: Int, predicted: (x: Double, y: Double), observed: (x: Double, y: Double)) -> String? {
        let before = learner.table
        let said = learner.learnHop(step: step, predicted: predicted, observed: observed)
        if learner.table != before { UserDefaults.standard.set(learner.table, forKey: tableKey) }
        return said
    }
    /// 224 (Echo 223 12-04 01:53Z, the tracking speed put back to its fastest under a table learned at the middle: a move
    /// went 2.83 times what was reckoned and the correction after it, reckoned by the same table, sent the pointer to the
    /// screen's edges and corners — (0.991, 0.980), (0.002, 0.675) — unseen there): how far a move went against how far
    /// it was reckoned, along its way; nil for a move too short to say (under 40 px).
    static func along(predicted p: (x: Double, y: Double), observed o: (x: Double, y: Double)) -> Double? {
        let pp = p.x * p.x + p.y * p.y
        guard pp >= 40 * 40 else { return nil }
        return (o.x * p.x + o.y * p.y) / pp
    }
    /// 224: what this arrival's corrections are multiplied by after its move went `ratio` of what was reckoned — the iPad
    /// that moved so a second ago moves so now: a speed changed (under 0.6 or over 1.6: 12-04 saw 0.43–0.50 put to the
    /// middle, 2.04–2.83 put back; a move's own noise is within ±0.2), by its inverse (kept within 0.3…3); else 1.
    static func correctionScale(_ ratio: Double?) -> Double {
        guard let r = ratio, r > 0, r < 0.6 || r > 1.6 else { return 1 }
        return min(max(1 / r, 0.3), 3)
    }
    /// 260: what one of calibration's moves toward the middle says of the pointer's speed against the table: the whole
    /// table's factor when it is off by more than a quarter (somebody drew the 跟踪速度), else nil — the everyday
    /// learning takes the rest. An axis stopped by the screen's edge would have gone further still: at least as far as
    /// it went, so it says something only when that is already too far.
    static func homeSpeed(predicted p: (x: Double, y: Double), observed o: (x: Double, y: Double),
                          stopped: (x: Bool, y: Bool)) -> Double? {
        func ratio(_ p: Double, _ o: Double) -> Double? { abs(p) >= 40 && o / p >= 0.1 ? o / p : nil }
        let x = ratio(p.x, o.x), y = ratio(p.y, o.y)
        let free = [stopped.x ? nil : x, stopped.y ? nil : y].compactMap { $0 }
        let least = [stopped.x ? x : nil, stopped.y ? y : nil].compactMap { $0 }.filter { $0 > 1 }
        let said: Double? = free.isEmpty ? least.max() : free.reduce(0, +) / Double(free.count)
        guard let r = said else { return nil }
        return r < 0.75 || r > 1.25 ? min(r, 6) : nil
    }
    /// 260: the whole table by `f`, what was learned beside it started over; or a table put back as it was.
    @MainActor static func rescale(_ f: Double) {
        put(Learner(table: learner.table.map { min(12, max(0.02, $0 * f)) }))
    }
    @MainActor static func put(_ l: Learner) {
        learner = l
        UserDefaults.standard.set(l.table, forKey: tableKey)
    }
    /// The table back to where learning starts from (the test channel's /padplan).
    @MainActor static func reset() {
        learner = Learner(table: fastest)
        UserDefaults.standard.removeObject(forKey: tableKey)
    }
}
