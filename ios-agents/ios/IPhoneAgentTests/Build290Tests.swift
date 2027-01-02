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
        XCTAssertEqual(got.speed, 0.5, accuracy: 0.02)
        for i in half.indices { XCTAssertEqual(got.table[i], half[i], accuracy: half[i] * 0.03) }
        let slower = try XCTUnwrap(PadPlan.at(speed: PadPlan.gain(40, PadPlan.middle) * 0.75, step: 40))
        XCTAssertEqual(slower.table[7], PadPlan.middle[7] * 0.75, accuracy: 0.001)
        XCTAssertNil(PadPlan.at(speed: 40, step: 40), "no speed of an iPad's")
        XCTAssertNil(PadPlan.at(speed: 0.5, step: 6))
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
}
