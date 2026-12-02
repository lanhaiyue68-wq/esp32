import XCTest
@testable import IPhoneAgent

/// 215: what 214 on the iPad showed the morning it was installed (12-02).
final class Build215Tests: XCTestCase {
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
