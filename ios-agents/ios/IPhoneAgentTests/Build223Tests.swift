import XCTest
@testable import IPhoneAgent

/// 223: iPad moves planned to land where they are aimed at any tracking speed (PadPlan), and what each move teaches.
/// The numbers are the owner's iPad 9's of 12-03, its 跟踪速度 at its fastest (tools/ipad/measure/222: the same sums in
/// Python, tried on the iPad from the computer).
@MainActor final class Build223Tests: XCTestCase {
    private let t = PadPlan.fastest

    /// A random that repeats: the same curves every run.
    private func seeded(_ seed: UInt64) -> (ClosedRange<Double>) -> Double {
        var s = seed
        return { r in
            s = s &* 6364136223846793005 &+ 1442695040888963407
            return r.lowerBound + (r.upperBound - r.lowerBound) * (Double(s >> 11) / 9007199254740992.0)
        }
    }
    private func reports(_ c: PadPlan.Chop) -> [[Int]] { c.reports.map { [$0.x, $0.y] } }

    /// The board's chopping, as hid_bridge.ino does it: the step the lesser of the one set and a quarter of the length.
    func testAStrokeIsChoppedAsTheBoardChopsIt() {
        // 1,100 units up: 275 counts, a quarter over 60 — four reports of 60 and the 35 left over
        let a = PadPlan.chop([.init(x: 0, y: -1100)], step: 60)
        XCTAssertEqual(a.step, 60)
        XCTAssertEqual(a.full, 4)
        XCTAssertEqual(reports(a), [[0, -60], [0, -60], [0, -60], [0, -60], [0, -35]])
        // a slant: its length is its longer side (95 counts), so the step is 23 though its path is 134 counts
        let b = PadPlan.chop([.init(x: 380, y: -380)], step: 60)
        XCTAssertEqual(b.step, 23)
        XCTAssertEqual(b.full, 5)
        XCTAssertEqual(reports(b), [[16, -16], [16, -16], [16, -16], [16, -16], [16, -16], [15, -15]])
        // the step named: six whole reports, one count left
        let c = PadPlan.chop([.init(x: 509, y: -509)], step: 30)
        XCTAssertEqual(c.step, 30)
        XCTAssertEqual(c.full, 6)
        XCTAssertEqual(reports(c).last, [1, -1])
        XCTAssertEqual(reports(PadPlan.chop([.init(x: 720, y: 0)], step: 30)), Array(repeating: [30, 0], count: 6))
        // a short one: 15 counts, a step of 3
        XCTAssertEqual(reports(PadPlan.chop([.init(x: 60, y: 0)], step: 60)), Array(repeating: [3, 0], count: 5))
        // pieces pile up: a report leaves along what is piled up, not along the piece
        let f = PadPlan.chop([.init(x: 100, y: 40), .init(x: 120, y: -30), .init(x: 90, y: 60), .init(x: 150, y: 0)], step: 60)
        XCTAssertEqual(f.step, 28)
        XCTAssertEqual(reports(f), [[28, 2], [27, 8], [28, 3], [28, 3], [4, 1]])
    }

    /// The gain grows with a report's size; where a stroke lands is its reports' sum by it, the first as if longer.
    func testWhereAStrokeLandsIsReckonedReportByReport() {
        XCTAssertEqual(PadPlan.gain(4, t), 0.2322, accuracy: 0.0001, "under the first knot: straight to nothing")
        XCTAssertEqual(PadPlan.gain(12, t), 0.60565, accuracy: 0.0001)
        XCTAssertEqual(PadPlan.gain(60, t), 2.74073, accuracy: 0.0001)
        XCTAssertEqual(PadPlan.gain(90, t), t[t.count - 1], accuracy: 0.0001)
        XCTAssertEqual(PadPlan.gain(20, []), 0)
        // measured 12-03: 1,100 units up went 714 px (the reckoning 728), 720 units at a step of 30 went 272 (269)
        let up = PadPlan.predict(PadPlan.chop([.init(x: 0, y: -1100)], step: 60), t)
        XCTAssertEqual(up.y, -727.613, accuracy: 0.05)
        XCTAssertEqual(up.x, 0, accuracy: 0.001)
        XCTAssertEqual(PadPlan.predict(PadPlan.chop([.init(x: 720, y: 0)], step: 30), t).x, 268.910, accuracy: 0.05)
        let slant = PadPlan.predict(PadPlan.chop([.init(x: 509, y: -509)], step: 30), t)
        XCTAssertEqual(slant.x, 188.937, accuracy: 0.05)
        XCTAssertEqual(slant.y, -188.937, accuracy: 0.05)
        let bent = PadPlan.predict(PadPlan.chop([.init(x: 100, y: 40), .init(x: 120, y: -30), .init(x: 90, y: 60), .init(x: 150, y: 0)], step: 60), t)
        XCTAssertEqual(bent.x, 168.413, accuracy: 0.05)
        XCTAssertEqual(bent.y, 22.448, accuracy: 0.05)
        // 60 units went 6 px on the iPad
        XCTAssertEqual(PadPlan.predict(PadPlan.chop([.init(x: 60, y: 0)], step: 60), t).x, 6.383, accuracy: 0.05)
    }

    /// The bow that makes a curve a whole number of reports.
    func testTheBowMakesWholeReports() throws {
        let f = try XCTUnwrap(PadPlan.fitBow((800, 200), side: 1, a: 0.3, step: 30, reports: 7))
        XCTAssertEqual(f.bow, 0.1125, accuracy: 0.01)
        XCTAssertEqual(f.chop.step, 30)
        XCTAssertEqual(f.chop.full, 7)
        XCTAssertLessThanOrEqual(f.chop.reports.count > 7 ? f.chop.reports[7].length : 0, 2, "next to nothing left over")
        XCTAssertEqual(f.pieces.reduce(0) { $0 + $1.x }, 800, "the curve ends where it was to")
        XCTAssertEqual(f.pieces.reduce(0) { $0 + $1.y }, 200)
        XCTAssertNil(PadPlan.fitBow((800, 200), side: 1, a: 0.3, step: 30, reports: 12), "no bow makes its arc half as long again")
        XCTAssertNil(PadPlan.fitBow((800, 200), side: 1, a: 0.3, step: 58, reports: 4), "too short a stroke for that step: the board would lower it")
    }

    /// A move planned: the board takes the step named, the stroke is whole reports, and it is reckoned to land on its target.
    func testAMoveIsPlannedToLandWhereItIsAimed() throws {
        let moves: [(Double, Double)] = [(200, 0), (300, -150), (-250, 250), (450, -300), (-6, 540), (640, 380), (-90, -40),
                                         (60, 20), (26, 0), (-12, 8), (0, -9), (5, 0), (1100, -200)]
        for (i, m) in moves.enumerated() {
            let D = (x: m.0, y: m.1), dist = (m.0 * m.0 + m.1 * m.1).squareRoot()
            // which curve is random; a draw that finds none goes the old way in the app — here another draw is tried
            let p = try XCTUnwrap((0..<5).lazy.compactMap { PadPlan.plan(D, table: self.t, random: self.seeded(UInt64(i * 10 + $0) + 11)) }.first, "\(m)")
            let c = PadPlan.chop(p.pieces, step: p.step)
            XCTAssertEqual(c.step, p.step, "\(m): the board takes the step named")
            XCTAssertLessThanOrEqual(p.pieces.count, 30, "\(m)")
            let px = PadPlan.predict(c, t)
            XCTAssertEqual(px.x, D.x, accuracy: 3.6, "\(m)")
            XCTAssertEqual(px.y, D.y, accuracy: 3.6, "\(m)")
            if dist >= 30 {
                XCTAssertLessThanOrEqual(c.reports.count > c.full ? c.reports[c.reports.count - 1].length : 0, 2.0, "\(m): no short last report")
                XCTAssertGreaterThanOrEqual(c.full, 5, "\(m)")
                XCTAssertLessThanOrEqual(c.full, dist >= 110 ? 8 : 12, "\(m): 0.24 s at the most")
                XCTAssertGreaterThan(abs(p.bow), 0.02, "\(m): a curve, never a straight line")
            }
        }
        XCTAssertNil(PadPlan.plan((x: 1, y: 1), table: t), "too small to plan: the old way")
        XCTAssertNil(PadPlan.plan((x: 300, y: 0), table: t, random: seeded(3), inside: { _ in false }), "a curve that would leave the screen is not taken")
        // a curve kept on one side of a line: a bow to the other side is taken
        let kept = try XCTUnwrap((0..<5).lazy.compactMap { PadPlan.plan((x: 300, y: 0), table: self.t, random: self.seeded(UInt64($0) + 4), inside: { $0.y <= 6 }) }.first)
        XCTAssertTrue(PadPlan.path(PadPlan.chop(kept.pieces, step: kept.step), t).allSatisfy { $0.y <= 6 })
    }

    /// A drag's stroke is made as long as the table says it takes; its shape stays the caller's.
    func testAHeldStrokeGoesAsFarAsAsked() throws {
        let pieces = Array(repeating: PadPlan.Piece(x: 0, y: -200), count: 6)
        for want in [80.0, 300, 700] {
            let out = try XCTUnwrap(PadPlan.held(pieces, want: want, table: t, step: 60))
            let went = PadPlan.predict(PadPlan.chop(out, step: 60), t)
            XCTAssertEqual(-went.y, want, accuracy: max(6, want * 0.03), "\(want)")
            XCTAssertEqual(went.x, 0, accuracy: 0.001)
        }
        XCTAssertNil(PadPlan.held([.init(x: 50, y: 0), .init(x: -50, y: 0)], want: 100, table: t, step: 60), "a stroke that ends where it began: as it is")
    }

    /// What moves teach. 12-03 on the iPad, the table made half too much on purpose: two moves went 0.66 and 0.64 of
    /// what was reckoned, the table was re-fit at the second, and the third landed 4 px off.
    func testTwoMovesThatAgreeReFitTheTable() {
        var l = PadPlan.Learner(table: t.map { $0 * 1.5 })
        XCTAssertFalse(l.unsure)
        XCTAssertNotNil(l.learn(step: 32, predicted: (373, 0), observed: (246, 2)))
        XCTAssertEqual(l.table[3], t[3] * 1.5, accuracy: 0.0001, "one far reading changes nothing")
        XCTAssertFalse(l.unsure, "274: it fell short, no edge is in danger")
        XCTAssertNotNil(l.learn(step: 25, predicted: (0, -247), observed: (1, -158)))
        for i in t.indices { XCTAssertEqual(l.table[i], t[i] * 1.5 * 0.65, accuracy: t[i] * 0.02, "knot \(i): the whole table with them") }
        // four moves landing as reckoned: sure again
        for _ in 0..<4 { _ = l.learn(step: 30, predicted: (300, 0), observed: (301, 1)) }
        XCTAssertFalse(l.unsure)
    }

    func testAnOddReadingTeachesNothing() {
        var l = PadPlan.Learner(table: t)
        XCTAssertNotNil(l.learn(step: 40, predicted: (300, 0), observed: (2400, 0)), "eight times as far: not the pointer")
        XCTAssertNotNil(l.learn(step: 40, predicted: (300, 0), observed: (150, 260)), "far to the side: not the pointer")
        XCTAssertNil(l.learn(step: 40, predicted: (12, 0), observed: (30, 0)), "too small a move to learn from")
        XCTAssertEqual(l.table, t)
        XCTAssertFalse(l.unsure)
        // one far reading, then a move at another step that lands: nothing re-fit yet
        _ = l.learn(step: 40, predicted: (300, 0), observed: (210, 0))
        _ = l.learn(step: 24, predicted: (200, 0), observed: (201, 0))
        XCTAssertEqual(l.table, t)
        // a second at the first one's step that agrees with it: that knot is off — re-fit; the knot that landed stays
        _ = l.learn(step: 40, predicted: (300, 0), observed: (215, 0))
        XCTAssertEqual(l.table[4], t[4] * 0.7083, accuracy: 0.005)
        XCTAssertEqual(l.table[2], t[2], accuracy: 0.0001)
    }

    /// A knot borne out by its own moves is not taken along by another's re-fit.
    func testAKnotWithItsOwnWordStays() {
        var l = PadPlan.Learner(table: t)
        _ = l.learn(step: 40, predicted: (400, 0), observed: (402, 0))  // the knot by 40 lands as reckoned
        _ = l.learn(step: 16, predicted: (100, 0), observed: (70, 0))
        _ = l.learn(step: 16, predicted: (110, 0), observed: (78, 0))   // two at the knot by 16 agree: 0.70
        XCTAssertEqual(l.table[1], t[1] * 0.7045, accuracy: 0.01)
        XCTAssertEqual(l.table[4], t[4], accuracy: 0.0001, "the knot by 40 had its own word")
        XCTAssertEqual(l.table[6], t[6], accuracy: 0.0001, "274: a slow step takes none along")
        _ = l.learn(step: 32, predicted: (300, 0), observed: (150, 0))
        _ = l.learn(step: 32, predicted: (310, 0), observed: (158, 0))  // half as fast: the speed itself has changed
        XCTAssertEqual(l.table[4], t[4], accuracy: 0.0001, "the knot by 40 had its own word")
        XCTAssertEqual(l.table[6], t[6] * 0.505, accuracy: 0.02, "one with none goes along")
    }

    func testSmallDriftIsFollowed() {
        var l = PadPlan.Learner(table: t)
        // three in a row 4 % over, at different steps: the whole table a little
        _ = l.learn(step: 30, predicted: (300, 0), observed: (312, 0))
        _ = l.learn(step: 44, predicted: (0, 480), observed: (0, 499))
        XCTAssertEqual(l.table, t)
        XCTAssertNotNil(l.learn(step: 20, predicted: (120, 0), observed: (125, 0)))
        for i in t.indices { XCTAssertEqual(l.table[i], t[i] * 1.032, accuracy: t[i] * 0.003) }
        // three at one knot 2 % under, others between landing right: that knot alone
        var k = PadPlan.Learner(table: t)
        for _ in 0..<3 {
            _ = k.learn(step: 48, predicted: (500, 0), observed: (490, 0))
            _ = k.learn(step: 24, predicted: (200, 0), observed: (201, 0))
        }
        XCTAssertEqual(k.table[5], t[5] * (1 - 0.8 * 0.02), accuracy: 0.002)
        XCTAssertEqual(k.table[2], t[2], accuracy: 0.0001)
    }

    /// The gain the unplanned moves go by is the table's own; a move's px; the planned move from a place on the screen.
    func testTheChannelPlansAMove() throws {
        let (span, aspect) = (CommandChannel.padSpan, CommandChannel.padAspect)
        defer { (CommandChannel.padSpan, CommandChannel.padAspect) = (span, aspect) }
        (CommandChannel.padSpan, CommandChannel.padAspect) = ((5854, 7626), 0.75)
        let px = CommandChannel.padPx((x: 2927, y: 3813))
        XCTAssertEqual(px.x, 480, accuracy: 0.01)
        XCTAssertEqual(px.y, 640, accuracy: 0.01)
        let p = try XCTUnwrap((0..<5).lazy.compactMap { CommandChannel.padPlan("move 1756 -600", from: (x: 2000, y: 4000), random: self.seeded(UInt64($0) + 9)) }.first)
        let went = PadPlan.predict(PadPlan.chop(p.pieces, step: p.step), PadPlan.learner.table)
        XCTAssertEqual(went.x, 1756.0 / 5854 * 960, accuracy: 3.6)
        XCTAssertEqual(went.y, -600.0 / 7626 * 1280, accuracy: 3.6)
        XCTAssertNil(CommandChannel.padPlan("click", from: (x: 2000, y: 4000)))
        XCTAssertNil(CommandChannel.padPlan("stroke 10 10 20 20", from: (x: 2000, y: 4000)))
        XCTAssertNil(CommandChannel.padPlan("move 0 0", from: (x: 2000, y: 4000)))
        // a drag's stroke of 0.3 of the screen's height: made to go 384 px by the table
        let held = try XCTUnwrap(CommandChannel.padHeldStroke("stroke 0 -572 0 -572 0 -572 0 -572"))
        let v = held.split(separator: " ").dropFirst().compactMap { Int($0) }
        let pieces = stride(from: 0, to: v.count, by: 2).map { PadPlan.Piece(x: v[$0], y: v[$0 + 1]) }
        // 224: at the held step (padHeldStep), not the board's own
        XCTAssertEqual(-PadPlan.predict(PadPlan.chop(pieces, step: CommandChannel.padHeldStep), PadPlan.learner.table).y, 2288.0 / 7626 * 1280, accuracy: 12)
        XCTAssertNil(CommandChannel.padHeldStroke("move 100 0"))
    }
}
