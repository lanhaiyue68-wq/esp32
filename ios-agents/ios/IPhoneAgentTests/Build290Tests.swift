import XCTest
@testable import IPhoneAgent

/// 290: the iPad's pointer speed changed while nobody looked; the numbers are those of 01-02.
@MainActor final class Build290Tests: XCTestCase {
    func testCalibrationsFirstMoveTellsTheSpeed() {
        let was = PadPlan.learner
        defer { PadPlan.put(was) }
        for f in [1.80, 1.76, 1.77] {  // the three of that day, each at step 27, the table the middle's
            PadPlan.put(PadPlan.Learner(table: PadPlan.middle))
            PadPlan.startFrom(f, step: 27)
            XCTAssertEqual(PadPlan.learner.table, PadPlan.fastest, "\(f)")
        }
        PadPlan.startFrom(0.53, step: 27)
        XCTAssertEqual(PadPlan.learner.table, PadPlan.middle, "and back")
        PadPlan.startFrom(1.3, step: 5)
        XCTAssertEqual(PadPlan.learner.table[7], PadPlan.middle[7] * 1.3, accuracy: 1e-9, "short reports tell the speeds apart by nothing")
    }

    /// As it was, the long move to the check by the top went a third too far; now it lands.
    func testTheLongMoveLands() throws {
        for (believed, real) in [(PadPlan.middle, PadPlan.fastest), (PadPlan.fastest, PadPlan.middle)] {
            let f = PadPlan.gain(27, real) / PadPlan.gain(27, believed)
            let table = try XCTUnwrap(PadPlan.at(speed: PadPlan.gain(27, believed) * f, step: 27)).table
            for c in [16.0, 27, 41, 59] {
                XCTAssertEqual(PadPlan.gain(c, real) / PadPlan.gain(c, table), 1, accuracy: 0.02, "\(c)")
            }
            XCTAssertGreaterThan(abs(PadPlan.gain(59, real) / (PadPlan.gain(59, believed) * f) - 1), 0.2, "the whole table times f")
        }
    }

    func testBetweenTheTwoAndALittleBeyond() throws {
        let half = zip(PadPlan.middle, PadPlan.fastest).map { ($0 * $1).squareRoot() }
        let got = try XCTUnwrap(PadPlan.at(speed: PadPlan.gain(40, half), step: 40))
        XCTAssertEqual(got.along, 0.5, accuracy: 0.02)
        XCTAssertEqual(got.times, 1, accuracy: 0.001)
        for i in half.indices { XCTAssertEqual(got.table[i], half[i], accuracy: half[i] * 0.03) }
        let slower = try XCTUnwrap(PadPlan.at(speed: PadPlan.gain(40, PadPlan.middle) * 0.75, step: 40))
        XCTAssertEqual(slower.table[7], PadPlan.middle[7] * 0.75, accuracy: 0.001)
        XCTAssertNil(PadPlan.at(speed: 40, step: 40), "no speed of an iPad's")
        XCTAssertNil(PadPlan.at(speed: 0.5, step: 6))
        XCTAssertNotNil(PadPlan.at(speed: 0.6, step: 16))
        XCTAssertNil(PadPlan.at(speed: 0.6, step: 16, apart: 1.6), "everyday short moves do not say")
    }

    func testEverydayMovesFindItInTwo() {
        var l = PadPlan.Learner(table: PadPlan.middle)
        XCTAssertNotNil(l.learn(step: 59, predicted: (0, -300), observed: (0, -729)))
        XCTAssertEqual(l.table, PadPlan.middle, "one odd reading changes nothing")
        let said = l.learn(step: 27, predicted: (200, 0), observed: (378, 0))
        XCTAssertEqual(l.table, PadPlan.fastest, said ?? "nothing")
        XCTAssertTrue(l.unsure, "not trusted near an edge until four have landed")
        var k = PadPlan.Learner(table: PadPlan.middle)
        _ = k.learn(step: 59, predicted: (0, -300), observed: (0, -729))
        _ = k.learn(step: 40, predicted: (300, 0), observed: (302, 0))  // it lands as reckoned: that one was nothing
        _ = k.learn(step: 27, predicted: (200, 0), observed: (378, 0))
        XCTAssertEqual(k.table, PadPlan.middle)
    }

    /// Faster, slower, a little or a lot: two moves of any two steps, from either table.
    func testAnySpeedIsFoundInTwo() {
        let speeds: [[Double]] = [PadPlan.fastest, PadPlan.middle, PadPlan.middle.map { $0 * 0.75 }, PadPlan.fastest.map { $0 * 1.15 },
                                  zip(PadPlan.middle, PadPlan.fastest).map { ($0 * $1).squareRoot() }]
        for believed in [PadPlan.middle, PadPlan.fastest] {
            for real in speeds where real != believed {
                for (a, b) in [(59, 27), (30, 48), (41, 41)] {
                    let ra = PadPlan.gain(Double(a), real) / PadPlan.gain(Double(a), believed), rb = PadPlan.gain(Double(b), real) / PadPlan.gain(Double(b), believed)
                    guard abs(ra - 1) > 0.28, abs(rb - 1) > 0.28 else { continue }
                    var l = PadPlan.Learner(table: believed)
                    _ = l.learn(step: a, predicted: (300, 0), observed: (300 * ra, 0))
                    _ = l.learn(step: b, predicted: (0, 250), observed: (0, 250 * rb))
                    for c in [27.0, 41, 59] { XCTAssertEqual(PadPlan.gain(c, l.table) / PadPlan.gain(c, real), 1, accuracy: 0.17, "\(a) \(b) at \(c)") }
                }
            }
        }
    }

    func testAMoveStoppedByTheEdgeTeachesToo() throws {
        // up and to the right, held by the top: across it was free, and says how far it would have gone
        let free = try XCTUnwrap(PadPlan.edgeWord(predicted: (200, -400), observed: (480, -600), stopped: (false, true)))
        XCTAssertEqual(free.ratio, 2.4, accuracy: 0.01)
        XCTAssertFalse(free.least)
        // into the corner: at least so far
        let held = try XCTUnwrap(PadPlan.edgeWord(predicted: (200, -400), observed: (300, -600), stopped: (true, true)))
        XCTAssertEqual(held.ratio, 1.5, accuracy: 0.01)
        XCTAssertTrue(held.least)
        XCTAssertNil(PadPlan.edgeWord(predicted: (0, -400), observed: (0, -380), stopped: (false, true)), "as far as it was sent, near enough")
        var l = PadPlan.Learner(table: PadPlan.middle)
        XCTAssertNil(l.says(step: 59, ratio: 1.5, atLeast: true))
        XCTAssertNotNil(l.says(step: 41, ratio: 2.03))
        XCTAssertEqual(l.table, PadPlan.fastest, "at least half the way there, then all of it: the one that was free")
        var k = PadPlan.Learner(table: PadPlan.fastest)
        XCTAssertNil(k.says(step: 59, ratio: 0.42))
        XCTAssertNil(k.says(step: 59, ratio: 2, atLeast: true), "slower, then faster still: not one speed")
        XCTAssertEqual(k.table, PadPlan.fastest)
        XCTAssertNil(k.says(step: 12, ratio: 1.9), "a short move says nothing")
    }
}
