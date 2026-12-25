import XCTest
import UIKit
@testable import IPhoneAgent

/// 236 (user 12-08: 「彈出窗…點到那個彈窗…把主人那個給他點掉了，我只能再重新發…該回回嘛，半屏就半屏的回」; Echo 235 on the
/// iPad, 12-08 09:09Z: the back's click in 测试群 fell on the owner's banner twice, OWNER_WECHAT_REMARK opened as a sheet each time
/// and was closed by its ✕ unread — its red mark gone with the opening, two messages never answered): a sheet whose
/// header names a chat is made the window's page by its ⤢ and read as a chat its mark opened.
@MainActor final class Build236Tests: XCTestCase {
    private func piece(_ text: String, x: Double, width: Double, y: Double) -> CandidatePicker.Piece {
        CandidatePicker.Piece(text: text, box: CGRect(x: x, y: y - 0.01, width: width, height: 0.02))
    }

    private func pixels(_ name: String) throws -> WatchOCR.Pixels {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: url)), name)
    }

    /// echo216-sheet-wechat-1 as its words lie: 测试群(6) dimmed at the window's top, its lines under it, then the sheet's
    /// header a quarter down — ✕ (no words), 「企微测试群 (7)」 across the middle, two buttons (no words) at the right.
    private func sheetRows(header: [CandidatePicker.Piece]) -> [[CandidatePicker.Piece]] {
        [[piece("测试群(6)", x: 0.40, width: 0.20, y: 0.060)],
         [piece("你將群組名稱改為「测试群 20」", x: 0.21, width: 0.57, y: 0.102)],
         [piece("12:01", x: 0.45, width: 0.10, y: 0.240)],
         header]
    }

    func testTheSheetsChatIsNamedInItsHeader() {
        let close = CGPoint(x: 0.077, y: 0.283)
        let group = sheetRows(header: [piece("企微测试群 (7)", x: 0.36, width: 0.28, y: 0.283)])
        XCTAssertEqual(XiaoLanPanes.sheetTitle(group, close: close), "企微测试群 (7)")
        XCTAssertTrue(WatchOCR.titled(XiaoLanPanes.sheetTitle(group, close: close) ?? "").name.hasPrefix("企微测试群"))
        let owner = sheetRows(header: [piece("OWNER_WECHAT_REMARK", x: 0.39, width: 0.22, y: 0.285)])
        XCTAssertEqual(XiaoLanPanes.sheetTitle(owner, close: close), "OWNER_WECHAT_REMARK")
        // the chat under the sheet is no part of it, however near its lines come to the sheet's top
        XCTAssertNil(XiaoLanPanes.sheetTitle(sheetRows(header: []), close: close), "a header with no words read")
        // words only at the header's ends are no chat's name: a page that is no chat's sheet is not clicked at its right
        let ends = sheetRows(header: [piece("取消", x: 0.03, width: 0.08, y: 0.283), piece("完成", x: 0.88, width: 0.08, y: 0.283)])
        XCTAssertNil(XiaoLanPanes.sheetTitle(ends, close: close))
        let left = sheetRows(header: [piece("消息免打扰", x: 0.13, width: 0.22, y: 0.283)])
        XCTAssertNil(XiaoLanPanes.sheetTitle(left, close: close), "a settings row's label at the left")
    }

    /// 12-08 17:41 首爾, on the iPad by the test channel with the watch off: WeChat in 测试群, the owner's banner clicked —
    /// OWNER_WECHAT_REMARK open as a sheet (this picture: its ✕ 36 of 453 across and 325 of 1152 down, its name across the middle,
    /// its ⤢ 421 across). The ⤢ clicked there made it the window's whole page — titled OWNER_WECHAT_REMARK, a back arrow, its field
    /// at the bottom, no sheet — and that page's back went straight to the list, OWNER_WECHAT_REMARK's row with no red mark.
    func testTheSheetSeenLiveIsFoundAndItsExpandIsWhereItWasClicked() throws {
        let close = try XCTUnwrap(XiaoLanPanes.sheetClose(try pixels("echo235-sheet-owner")))
        XCTAssertEqual(Double(close.x), 36.0 / 453, accuracy: 0.004)
        XCTAssertEqual(Double(close.y), 325.0 / 1152, accuracy: 0.012)
        let expand = try XCTUnwrap(XiaoLanPanes.sheetExpand(try pixels("echo235-sheet-owner"), close: close))
        XCTAssertEqual(Double(expand.x), 421.0 / 453, accuracy: 0.015)  // inside the click's half-width
        XCTAssertEqual(Double(expand.y), 325.0 / 1152, accuracy: 0.012)
    }

    /// 236 (user 12-08: 「插嘴模式…灰的點不了…暗號也沒法改」): the page's mode and passphrase are the server's when it
    /// writes the replies. Its answers as the server gave them 12-08 (GET /api/v1/kernel/policy and /codewords).
    func testTheServersModeAndCodewordAreReadFromItsAnswers() {
        let policy: [String: Any] = ["ok": true, "policy": ["chime_in_enabled": false, "friend_dm_auto_reply": true] as [String: Any]]
        let config: [String: Any] = ["default_engine": "doubao", "default_codewords": ["CHANGE_ME_YOUR_CODEWORD", " 芝麻开门 ", ""], "engines": [String: Any]()]
        let words: [String: Any] = ["ok": true, "config": config]
        XCTAssertEqual(ServerReplyRules.rules(policy: policy, codewords: words),
                       ServerReplyRules.Rules(interject: false, codewords: ["CHANGE_ME_YOUR_CODEWORD", "芝麻开门"]))
        // a server that names no codeword uses YOUR_CODEWORD (persona_engine.load_default_codewords)
        let none: [String: Any] = ["ok": true, "config": ["engines": [String: Any]()] as [String: Any]]
        XCTAssertEqual(ServerReplyRules.rules(policy: policy, codewords: none)?.codewords, ["CHANGE_ME_YOUR_CODEWORD"])
        XCTAssertEqual(ServerReplyRules.rules(policy: ["ok": true, "policy": [String: Any]()], codewords: none)?.interject, true)
        XCTAssertNil(ServerReplyRules.rules(policy: nil, codewords: words), "the server not reached")
        XCTAssertNil(ServerReplyRules.rules(policy: ["error": "unauthorized"], codewords: words), "the key refused")
    }

    /// The ⤢ is on the ✕'s line, at the window's right (echo216-sheet-wechat-1: 435 of 467 across, 319 of 1127 down).
    func testTheSheetsExpandIsOnItsCloseLine() throws {
        for name in ["echo216-sheet-wechat-1", "echo216-sheet-wechat-2"] {
            let close = try XCTUnwrap(XiaoLanPanes.sheetClose(try pixels(name)), name)
            let expand = try XCTUnwrap(XiaoLanPanes.sheetExpand(try pixels(name), close: close), name)
            XCTAssertEqual(Double(expand.x), 0.932, accuracy: 0.001, name)
            XCTAssertEqual(Double(expand.y), Double(close.y), accuracy: 0.0001, name)
        }
    }

    /// Only a header with both marks — the ✕'s strokes at its left, the ⤢'s at its right — is clicked at its right:
    /// 聊天信息's switches sit at that edge, and Echo 235 (12-08 09:14Z) took something over that page for a sheet. Two
    /// windows that are no sheet (a list's row just clicked, WeCom's chat sliding in), at the height a sheet's header
    /// has: an avatar's dark at the left, nothing dark at the right.
    func testAPageWithoutTheSheetsTwoMarksIsNotClickedAtItsRight() throws {
        let line = CGPoint(x: 0.077, y: 0.283)
        XCTAssertNil(XiaoLanPanes.sheetExpand(try pixels("echo215-open-wechat-row"), close: line))
        XCTAssertNil(XiaoLanPanes.sheetExpand(try pixels("echo215-open-wework-push"), close: line))
        // and words read at the header's ends are another kind of sheet's (「取消 … 完成」), whatever is in its middle
        let picker = sheetRows(header: [piece("取消", x: 0.03, width: 0.08, y: 0.283), piece("选择联系人", x: 0.38, width: 0.24, y: 0.283),
                                        piece("完成", x: 0.88, width: 0.08, y: 0.283)])
        XCTAssertNil(XiaoLanPanes.sheetTitle(picker, close: line))
        // a lone mark read for the ✕ is no word: the chat's name is still its
        let marked = sheetRows(header: [piece("X", x: 0.06, width: 0.03, y: 0.283), piece("OWNER_WECHAT_REMARK", x: 0.39, width: 0.22, y: 0.283)])
        XCTAssertEqual(XiaoLanPanes.sheetTitle(marked, close: line), "OWNER_WECHAT_REMARK")
    }
}
