import XCTest
@testable import IPhoneAgent

/// 215: what 214 on the iPad showed the morning it was installed (12-02).
@MainActor final class Build215Tests: XCTestCase {
    /// Echo 214, 12-02 09:00–09:03 (debug.log): WeCom's list line 「[EchoTest218.pdf]」 under 蓝海乐, no red mark, as it
    /// was read on eight looks in a row. Each was "not the last line read there" and unlike the reading before it, so
    /// the chat was opened again every 13–26 s with nothing new in it.
    private let read = ["IEcholest218.paf」", "［ECholest218.paf」", "LEcholest218.paf」", "［ECholest218.paf」",
                        "LEcholest218.paf」", "［ECholest218.paf」", "LEcholest218.paf」", "［ECholest218.paf」"]

    func testOneListLineReadThreeWaysIsOneLine() {
        for a in read { for b in read { XCTAssertTrue(XiaoLanSelf.sameReading(a, b), "\(a) / \(b)") } }
        XCTAssertFalse(XiaoLanSelf.sameReading("好的收到", "好的收到了"), "a short line is still the same only when equal")
        XCTAssertFalse(XiaoLanSelf.sameReading("［ECholest218.paf」", "Echo214测P1B：企微接着发一句"))
    }

    func testAListLineIsOpenedAgainForOnceHoweverItIsRead() {
        var opened: [String] = [], times = 0
        for body in read where !XiaoLanSelf.openedFor(body, among: opened) { opened.append(body); times += 1 }
        XCTAssertEqual(times, 1, "eight looks at one line open its chat once (214 opened it eight times)")
        // another line under the same chat is still opened for
        XCTAssertFalse(XiaoLanSelf.openedFor("Echo214测P1B：企微接着发一句", among: opened))
        XCTAssertFalse(XiaoLanSelf.openedFor(read[0], among: []))
    }

    func testThreeOpeningsWithNothingNewAreTheMost() {
        let tried = ["甲甲甲甲甲甲甲甲甲甲甲甲", "乙乙乙乙乙乙乙乙乙乙乙乙", "丙丙丙丙丙丙丙丙丙丙丙丙"]
        XCTAssertFalse(XiaoLanSelf.openedFor("丁丁丁丁丁丁丁丁丁丁丁丁", among: Array(tried.prefix(2))))
        XCTAssertTrue(XiaoLanSelf.openedFor("丁丁丁丁丁丁丁丁丁丁丁丁", among: tried), "a fourth reading unlike the three before is not opened for")
    }
}

/// 215: the back arrow's short hop started from a place read with the pointer under way (Echo 214 on the iPad, 12-02;
/// the screen's frames kept from outside every 40 ms and set against debug.log).
@MainActor final class Build215PointerTests: XCTestCase {
    private func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
    private let wecomArrow = CGPoint(x: 0.531, y: 0.051), wechatArrow = CGPoint(x: 0.030, y: 0.050)

    /// 10:42:55, WeCom's back. 55.495: the pointer at (0.450, 0.033), under way; 55.703: Echo read (0.452, 0.031) and
    /// hopped from there; 55.725: the pointer at rest at (0.527, 0.045), on the arrow; after the hop it passed
    /// (0.592, 0.053) and rested at (0.585, 0.058), 0.065 past, nothing clicked.
    func testAPlaceReadUnderWayIsNotWhereThePointerRests() {
        let read = p(0.452, 0.031), rest = p(0.527, 0.045)
        XCTAssertEqual(Pointer.stillVerdict([read], ended: false), .more, "one look says nothing")
        XCTAssertEqual(Pointer.stillVerdict([read, rest], ended: false), .more, "it moved between the two")
        XCTAssertEqual(Pointer.stillVerdict([read, rest, rest], ended: false), .rest(rest))
        // where it rested was on the arrow: clicked there, no hop (214 hopped from the place read, 0.065 past)
        XCTAssertTrue(XiaoLanPanes.hopOnArrow(rest, arrow: wecomArrow))
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(read, arrow: wecomArrow))
        // and after a hop: passing (0.592, 0.053) is not where it rests
        let passing = p(0.592, 0.053), past = p(0.585, 0.058)
        XCTAssertEqual(Pointer.stillVerdict([passing, past], ended: false), .more)
        XCTAssertEqual(Pointer.stillVerdict([passing, past, past], ended: false), .rest(past))
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(past, arrow: wecomArrow))
    }

    /// The pointer already at rest (10:42:53, WeChat: (0.017, 0.045) frame after frame; the ring's tip read 0.002–0.004
    /// apart from one frame to the next): taken at the second look; with no newer frame, at the first.
    func testAPointerAtRestIsTakenWhereItIs() {
        XCTAssertEqual(Pointer.stillVerdict([p(0.019, 0.047), p(0.017, 0.045)], ended: false), .rest(CGPoint(x: 0.017, y: 0.045)))
        XCTAssertEqual(Pointer.stillVerdict([p(0.017, 0.045)], ended: true), .rest(CGPoint(x: 0.017, y: 0.045)), "nothing on the screen moves")
        XCTAssertTrue(XiaoLanPanes.hopOnArrow(p(0.017, 0.045), arrow: wechatArrow))
        XCTAssertEqual(Pointer.stillVerdict([p(0.452, 0.031), p(0.527, 0.045)], ended: true), .rest(CGPoint(x: 0.527, y: 0.045)), "the last look stands")
    }

    /// Not seen (off the screen's edge, as WeChat's four that morning), or under way through every look: no place.
    func testNoPlaceIsTakenForAPointerNotSeenOrNeverAtRest() {
        XCTAssertEqual(Pointer.stillVerdict([nil], ended: false), .more)
        XCTAssertEqual(Pointer.stillVerdict([nil, nil], ended: false), .unseen)
        XCTAssertEqual(Pointer.stillVerdict([nil], ended: true), .unseen)
        XCTAssertEqual(Pointer.stillVerdict([p(0.048, 0.097), nil], ended: false), .more, "seen, then not: one look more")
        XCTAssertEqual(Pointer.stillVerdict([p(0.048, 0.097), nil, nil], ended: false), .unseen)
        XCTAssertEqual(Pointer.stillVerdict([nil, p(0.020, 0.044), p(0.021, 0.044)], ended: false), .rest(CGPoint(x: 0.021, y: 0.044)))
        let moving: [CGPoint?] = (0..<5).map { p(0.10 + 0.05 * Double($0), 0.30) }
        XCTAssertEqual(Pointer.stillVerdict(Array(moving.prefix(4)), ended: false), .more)
        XCTAssertEqual(Pointer.stillVerdict(moving, ended: false), .unseen, "under way through every look")
    }

    /// The hop's aim against the box it is judged by (the pointer's tip; the click lands Pointer.padClickOffset right
    /// of and under it). 214 aimed the click at the arrow's middle, the tip 0.001 inside the box's upper edge: hops of
    /// 12-02 at rest 0.002 over their aim were not clicked. 215's aim has 0.004 and more of the box every way.
    func testTheHopIsAimedInsideItsBox() {
        for arrow in [wechatArrow, wecomArrow] {
            let click = XiaoLanPanes.backClick(arrow)
            let tipX = Double(click.x) - Pointer.padClickOffset.x, tipY = Double(click.y) - Pointer.padClickOffset.y
            for (dx, dy) in [(0.0, 0.0), (-0.004, -0.004), (0.004, -0.004), (-0.004, 0.004), (0.004, 0.004), (0.0, 0.010), (0.011, 0.0), (-0.010, 0.0)] {
                XCTAssertTrue(XiaoLanPanes.hopOnArrow(CGPoint(x: tipX + dx, y: tipY + dy), arrow: arrow), "\(arrow) \(dx) \(dy)")
            }
        }
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.023, y: 0.041), arrow: wechatArrow), "0.002 over 214's aim")
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.013, y: 0.041), arrow: wechatArrow))
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.519, y: 0.041), arrow: wecomArrow))
    }

    /// One move from rest to each arrow's aim, sent from outside on the iPad (12-02, 32 moves): where the pointer rested.
    /// Left of the arrow as far as a click was tried and went back, it is on the arrow; under it by 0.016 and more (the
    /// longest moves before they were sent longer), or 0.03 over it (one in 32), it is not.
    func testWhereOneMoveRestedIsOnTheArrowOrNot() {
        for (x, y) in [(0.0187, 0.0547), (0.0396, 0.0578), (0.0354, 0.0437), (0.0146, 0.0469), (0.0083, 0.0437), (0.0229, 0.0453)] {
            XCTAssertTrue(XiaoLanPanes.hopOnArrow(CGPoint(x: x, y: y), arrow: wechatArrow), "\(x), \(y)")
        }
        for (x, y) in [(0.5250, 0.0469), (0.5062, 0.0578), (0.5167, 0.0594), (0.5271, 0.0437), (0.5062, 0.0547)] {
            XCTAssertTrue(XiaoLanPanes.hopOnArrow(CGPoint(x: x, y: y), arrow: wecomArrow), "\(x), \(y)")
        }
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.5208, y: 0.0688), arrow: wecomArrow), "0.018 under")
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.5250, y: 0.0187), arrow: wecomArrow), "0.03 over")
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.500, y: 0.0469), arrow: wecomArrow), "0.031 left: not tried")
        // 202's spot stays off it
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.015, y: 0.041), arrow: CGPoint(x: 0.030, y: 0.051)))
    }

    /// The gain is the middle one of what the last hops said: a place read under way (the hop seems to have gone less
    /// far, the gain more) does not move it, as it did 128 times on 12-02 (0.936–0.999 across, 0.954–1.027 down).
    func testAPlaceReadUnderWayDoesNotMoveTheGain() {
        XCTAssertEqual(Pointer.padGainMiddle([0.990, 0.991, 0.989, 0.992], kept: 0.97), 0.97, "fewer than five: as it was")
        XCTAssertEqual(Pointer.padGainMiddle([0.990, 0.991, 1.050, 0.989, 0.992, 1.060, 0.990], kept: 0.97), 0.991, accuracy: 1e-9)
        XCTAssertEqual(Pointer.padGainMiddle([0.990, 0.992, 0.989, 0.991, 0.993, 0.988], kept: 1), 0.9905, accuracy: 1e-9)
        // what one hop says: as learnedPadGain's guards
        XCTAssertEqual(try XCTUnwrap(Pointer.padGainSample(1, units: 3003, span: 5854, moved: 0.509)), 3003 / (5854 * 0.509), accuracy: 1e-9)
        XCTAssertNil(Pointer.padGainSample(1, units: 300, span: 5854, moved: 0.05), "short")
        XCTAssertNil(Pointer.padGainSample(1, units: 3003, span: 5854, moved: 0.2), "2.6 times: not the pointer")
        XCTAssertNil(Pointer.padGainSample(1, units: 3003, span: 5854, moved: -0.5), "the wrong way")
    }

    /// A long move is sent a little longer (12-02: 5,900–6,500 units rested 0.008–0.021 short); what it teaches the gain
    /// is reckoned without that.
    func testALongMoveIsSentALittleLonger() {
        XCTAssertEqual(Pointer.padLong(2000), 2000)
        XCTAssertEqual(Pointer.padLong(-3000), -3000)
        XCTAssertEqual(Pointer.padLong(6000), 6000 * 1.012, accuracy: 1e-6)
        XCTAssertEqual(Pointer.padLong(-6000), -6000 * 1.012, accuracy: 1e-6)
        XCTAssertEqual(Pointer.padLong(7500), 7500 * 1.015, accuracy: 1e-6, "no more than 1.5 %")
        for u in [-7400, -6000, -4200, -3000, -500, 900, 3100, 5916, 7000] {
            XCTAssertEqual(Double(Pointer.padLongLess(Int(Pointer.padLong(Double(u)).rounded()))), Double(u), accuracy: 1.5, "\(u)")
        }
    }
}
