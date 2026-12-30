import XCTest
import UIKit
@testable import IPhoneAgent

@MainActor final class Build279Tests: XCTestCase {
    private func word(_ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat = 0.1) -> CandidatePicker.Piece {
        .init(text: text, box: CGRect(x: x, y: y - 0.01, width: w, height: 0.02))
    }

    func testFragmentedHeaderAndUnrelatedWords() throws {
        let split = [[word("选择", 0.38, 0.217), word("提醒", 0.46, 0.218)], [word("的人", 0.54, 0.216)]]
        let controls = [[word("多选", 0.86, 0.218)], [word("搜索", 0.44, 0.277)]]
        let sheet = try XCTUnwrap(XiaoLanPanes.mentionSheet(split + controls))
        XCTAssertEqual(sheet.search.y, 0.277, accuracy: 0.003)
        XCTAssertNil(XiaoLanPanes.mentionSheet(split))
        XCTAssertNil(XiaoLanPanes.mentionSheet([[word("选择提醒的人", 0.10, 0.217)]] + controls))
        XCTAssertNil(XiaoLanPanes.mentionSheet([[word("选择提醒的人", 0.40, 0.217)], [word("搜索", 0.45, 0.42)]]))
        XCTAssertNil(XiaoLanPanes.mentionSheet(controls))
    }

    // A synthetic window with no real conversations or names. A pointer can cover the search label.
    private func panel(search: Bool, button: Bool, shade: Bool) throws -> WatchOCR.Pixels {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 452, height: 1154), format: format).image { ctx in
            func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ gray: CGFloat) {
                UIColor(white: gray, alpha: 1).setFill()
                ctx.fill(CGRect(x: x, y: y, width: w, height: h))
            }
            fill(0, 0, 452, 1154, 1)
            if shade { fill(0, 0, 452, 213, 0.46) }
            fill(29, 249, 8, 5, 0.1)
            fill(174, 244, 104, 14, 0.1)
            if button { fill(394, 244, 34, 14, 0.1) }
            if search { fill(10, 293, 432, 55, 0.93) }
            fill(207, 295, 32, 32, 0.3)
        }
        return try XCTUnwrap(WatchOCR.Pixels(try XCTUnwrap(image.pngData())))
    }

    func testPickerWithUnreadableHeader() throws {
        let px = try panel(search: true, button: true, shade: true)
        let spot = try XCTUnwrap(XiaoLanPanes.mentionSheet([], pixels: px))
        XCTAssertEqual(spot.title, 0.217, accuracy: 0.006)
        XCTAssertEqual(spot.search.y, 0.277, accuracy: 0.006)
        for (s, b, d) in [(false,true,true), (true,false,true), (true,true,false)] {
            XCTAssertNil(XiaoLanPanes.mentionSheet([], pixels: try panel(search: s, button: b, shade: d)))
        }
    }

    func testAmbiguousNicknameAndBody() {
        let both = [[word("甲乙", 0.2, 0.34)], [word("昵称：甲乙", 0.2, 0.52)]]
        XCTAssertNil(XiaoLanPanes.mentionRow("甲乙", both, under: 0.217))
        XCTAssertEqual(XiaoLanPanes.withoutMentions("@甲乙", ["甲乙"]), "")
        XCTAssertEqual(XiaoLanPanes.withoutMentions("＠甲乙\u{2005}你好", ["甲乙"]), "你好")
        XCTAssertEqual(XiaoLanPanes.withoutMentions("@甲乙丙 你好", ["甲乙"]), "@甲乙丙 你好")
    }

    func testOnlyVerifiedMentionsCanSendWithoutBody() {
        XCTAssertTrue(KeyboardLink.hasPickedMentions(1, before: "@甲乙\u{2005}", after: nil))
        XCTAssertFalse(KeyboardLink.hasPickedMentions(1, before: "@甲乙", after: nil))
        XCTAssertFalse(KeyboardLink.hasPickedMentions(1, before: nil, after: nil))
        XCTAssertFalse(KeyboardLink.hasPickedMentions(1, before: "@甲乙\u{2005}", after: "草稿"))
        XCTAssertFalse(KeyboardLink.hasPickedMentions(2, before: "@甲乙\u{2005}", after: nil))
    }
}
