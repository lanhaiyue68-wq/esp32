import XCTest
@testable import IPhoneAgent

/// 274 (小藍 268 and 273, 12-28): the short hop onto the back arrow teaches its own pace, and nothing else.
@MainActor final class Build274Tests: XCTestCase {
    /// The table as it stood on the iPad at 08:43Z, its slow end dragged down by the long moves.
    private let that = [0.2252, 0.5427, 0.5325, 0.7961, 0.8994, 1.0071, 1.0606, 1.3830]

    func testTwoHopsThatWentTooFarPutTheirOwnKnotRight() {
        var l = PadPlan.Learner(table: that)
        XCTAssertNil(l.learnHop(step: 11, predicted: (-30, -33), observed: (-48, -52)), "one says nothing")
        XCTAssertEqual(l.table, that)
        let said = l.learnHop(step: 10, predicted: (-28, -22), observed: (-46, -36))
        XCTAssertTrue(said?.contains("that knot ×1.6") == true, said ?? "nothing")
        XCTAssertEqual(l.table[0], that[0] * 1.61, accuracy: 0.01)
        XCTAssertEqual(Array(l.table.dropFirst()), Array(that.dropFirst()), "no other knot is touched")
        XCTAssertFalse(l.unsure, "the long moves are aimed as before")
    }

    func testHopsAsReckonedOrOddOnesChangeNothing() {
        var l = PadPlan.Learner(table: that)
        for _ in 0..<4 { XCTAssertNil(l.learnHop(step: 11, predicted: (-30, -33), observed: (-29, -34))) }
        XCTAssertNil(l.learnHop(step: 11, predicted: (-30, -33), observed: (-60, -66)))
        XCTAssertNil(l.learnHop(step: 11, predicted: (-30, -33), observed: (-33, -36)), "they do not agree")
        XCTAssertNil(l.learnHop(step: 11, predicted: (-30, -33), observed: (40, -40)), "sideways: something else was seen")
        XCTAssertNil(l.learnHop(step: 11, predicted: (-8, -9), observed: (-20, -20)), "too short to say")
        XCTAssertEqual(l.table, that)
    }

    /// 12-28 08:55:04 and :05 on the iPad: the two corrections, and the long move after them.
    func testASlowStepsReFitLeavesTheLongMovesAlone() {
        var l = PadPlan.Learner(table: that)
        _ = l.learn(step: 13, predicted: (25, 60), observed: (32, 78))
        XCTAssertFalse(l.unsure, "the long moves are not aimed short for it")
        let said = l.learn(step: 13, predicted: (24, 58), observed: (31, 76))
        XCTAssertTrue(said?.contains("0 knots taken along") == true, said ?? "nothing")
        XCTAssertEqual(l.table[1], that[1] * 1.30, accuracy: 0.01)
        XCTAssertEqual(Array(l.table.dropFirst(2)), Array(that.dropFirst(2)))
        // a long step off by a fifth: itself, no other
        _ = l.learn(step: 48, predicted: (400, 0), observed: (320, 0)); _ = l.learn(step: 48, predicted: (400, 0), observed: (324, 0))
        XCTAssertFalse(l.unsure, "short of the mark: the next is not aimed shorter still")
        _ = l.learn(step: 48, predicted: (400, 0), observed: (480, 0))
        XCTAssertTrue(l.unsure, "past the mark: not trusted near an edge")
        XCTAssertEqual(l.table[5], that[5] * 0.805, accuracy: 0.01); XCTAssertEqual(l.table[6], that[6], accuracy: 0.0001)
    }

    func testAHopStoppedByTheEdgeSaysOnlyThatItWentTooFar() {
        let p = (x: -30.0, y: -33.0)
        XCTAssertTrue(Pointer.hopCounts(predicted: p, went: (-48, -52), at: CGPoint(x: 0.002, y: 0.034)))
        XCTAssertFalse(Pointer.hopCounts(predicted: p, went: (-20, -22), at: CGPoint(x: 0.002, y: 0.034)))
        XCTAssertTrue(Pointer.hopCounts(predicted: p, went: (-20, -22), at: CGPoint(x: 0.03, y: 0.06)))
    }
}
