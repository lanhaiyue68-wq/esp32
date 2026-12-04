import XCTest
@testable import IPhoneAgent

/// 228: what 227's long run on the iPad (12-04, 104 orders, 95 done) showed — a result lost on a link that had dropped,
/// a ＋ panel left open on its page 2, backs given up after one round.
@MainActor final class Build228Tests: XCTestCase {
    /// The results kept to send again when the link is back: those of the last 90 s, the newest 50.
    func testResultsOfTheLast90SecondsAreKept() {
        let kept = ChatToolLink.recent([("a", 100), ("b", 150), ("c", 185)], now: 185)
        XCTAssertEqual(kept.map(\.packet), ["a", "b", "c"], "85 s, 35 s and 0 s old")
        XCTAssertEqual(ChatToolLink.recent([("a", 100), ("b", 150), ("c", 185)], now: 250).map(\.packet), ["c"], "a 150 s old, b 100 s, c 65 s")
        XCTAssertTrue(ChatToolLink.recent([("a", 100)], now: 191).isEmpty)
        let many = (0..<80).map { ("p\($0)", 1000.0 + Double($0) / 10) }
        XCTAssertEqual(ChatToolLink.recent(many, now: 1010).count, 50)
        XCTAssertEqual(ChatToolLink.recent(many, now: 1010).last?.packet, "p79")
    }

    /// WeChat's ＋ panel on its page 2 (12-04 16:10 KST: 个人名片 文件 音乐) is told as the panel, so a file's order that
    /// failed there closes it.
    func testThePanelsSecondPageIsThePanel() {
        func piece(_ t: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.04, y: y - 0.01, width: 0.08, height: 0.02))
        }
        let page2 = [[piece("个人名片", 0.14, 0.80), piece("文件", 0.38, 0.80), piece("音乐", 0.61, 0.80)]]
        XCTAssertTrue(XiaoLanGroups.plusPanel(page2))
        XCTAssertNotNil(XiaoLanGroups.plusPanelTop(page2))
        let chat = [[piece("Echo227测12甲：微信私聊发字", 0.5, 0.6)]]
        XCTAssertFalse(XiaoLanGroups.plusPanel(chat))
    }
}
