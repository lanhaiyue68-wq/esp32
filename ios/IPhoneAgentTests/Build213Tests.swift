import XCTest
import UIKit
@testable import IPhoneAgent

/// 213: what 212 on the iPad showed with the owner away (11-30): a picture that is no copy of an older one was never
/// found in the album — its last row, where the newest photos are, was not looked at.
@MainActor final class Build213Tests: XCTestCase {
    private func fixture(_ name: String) throws -> URL {
        try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
    }

    /// The two albums as they were on the iPad (each app's window, 14:59 and 15:08), the striped jpg just saved: in
    /// WeChat's its last photo — row 8, the third cell; in WeCom's twice — row 7's third and, the newest, row 8's second.
    func testTheAlbumsLastRowIsLookedAt() async throws {
        let photo = try fixture("echo212-photo")
        let saved = await XiaoLanMedia.photoLook(photo, video: false)
        let want = try XCTUnwrap(saved)
        let header = 0.0626
        func like(_ name: String) throws -> (rows: [Double], near: [Int], old: [Int], gaps: [Int]) {
            let px = try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: fixture(name))))
            let rows = try XCTUnwrap(XiaoLanMediaFind.albumRows(px, header: header), "no grid told on \(name)")
            let cells = XiaoLanMediaFind.albumCells(px, header: header)
            let looks = cells.map { XiaoLanMediaFind.squareLook(px, in: $0) }
            let gaps = looks.map { XiaoLanMediaFind.lookGap($0, want) }
            let near = cells.indices.filter { gaps[$0] <= XiaoLanMediaFind.lookSame && !XiaoLanMediaFind.emptyCell(looks[$0]) }
            // 212's cells: rows a quarter of the width tall from the title down, those ending by 0.9
            let before = XiaoLanMediaFind.albumCells(header: header, aspect: Double(px.w) / Double(px.h))
            let old = before.indices.filter { XiaoLanMediaFind.lookGap(XiaoLanMediaFind.squareLook(px, in: before[$0]), want) <= XiaoLanMediaFind.lookSame }
            return (rows.tops, near, old, gaps.map { Int($0) })
        }
        let wechat = try like("echo212-album-wechat")
        XCTAssertEqual(wechat.rows.count, 8, "\(wechat.rows)")
        XCTAssertEqual(wechat.rows.last ?? 0, 0.850, accuracy: 0.008, "the last row, the newest photos")
        XCTAssertEqual(wechat.near, [30], "row 8, the third cell: gaps \(wechat.gaps)")
        XCTAssertTrue(wechat.old.isEmpty, "212 found none like it: 「相册里没找到刚存的那张」")
        let wecom = try like("echo212-album-wecom")
        XCTAssertEqual(wecom.rows.count, 8, "\(wecom.rows)")
        XCTAssertEqual(wecom.rows.last ?? 0, 0.838, accuracy: 0.008)
        XCTAssertEqual(wecom.near, [26, 29], "its two copies: gaps \(wecom.gaps)")
        XCTAssertEqual(wecom.near.last, 29, "the newest: row 8, the second cell")
        // 212's cells there: the older copy's read 33–39 from it (its rows 2 px too tall), the newest never looked at
        XCTAssertFalse(wecom.old.contains { $0 > 26 }, "212's 28 cells end with the seventh row")
    }

    /// WeCom's side drawer as it read on the iPad (15:41): told by 「我的名片」 with its foot's 「高级功能」 or 「创建/加入
    /// 企业」; its list, a chat, or 「我的名片」 alone are not it.
    func testWeComsSideDrawerIsTold() {
        func rows(_ words: [String]) -> [[CandidatePicker.Piece]] {
            words.enumerated().map { i, w in [CandidatePicker.Piece(text: w, box: CGRect(x: 0.2, y: 0.05 + 0.08 * Double(i), width: 0.3, height: 0.02))] }
        }
        XCTAssertTrue(XiaoLanPanes.weworkDrawer(rows(["蓝海乐＞", "智能助理", "青石信息咨询♥", "我的名片", "兰海乐文化传媒", "青石信息咨询",
                                                      "V高级功能", "0D创建/加入企业", "识设置"])))
        XCTAssertTrue(XiaoLanPanes.weworkDrawer(rows(["我的名片", "0D创建/加入企业"])), "its 高级功能 not read")
        XCTAssertFalse(XiaoLanPanes.weworkDrawer(rows(["消息", "搜索", "蓝海乐＠微信", "企微测试群", "消息", "邮件", "文档", "工作台", "通讯录"])))
        XCTAssertFalse(XiaoLanPanes.weworkDrawer(rows(["蓝海乐", "＠微信", "我的名片", "服务总结", "企业名片", "发起收款"])), "a chat that says 我的名片")
        XCTAssertFalse(XiaoLanPanes.weworkDrawer(rows(["设置", "高级功能"])), "no 我的名片")
    }

    /// The iPad's screen at 15:36 (11-30): both windows in 蓝海乐, the keyboard up, WeCom's with a quote bar over its
    /// input — its quick bar gone. 212 told neither window's app (the order failed 「屏幕上没有企业微信的窗口」), then
    /// took WeCom's chat for WeChat's. Its grey tells it; WeChat's chat, an album and a white page do not read so.
    func testWeComsChatIsToldByItsGrey() throws {
        let frame = try Data(contentsOf: fixture("echo212-quotebar-both"))
        let left = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0, y: 0, width: 0.487, height: 0.881)))
        let right = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0.5, y: 0, width: 0.5, height: 0.876)))
        let wechat = try XCTUnwrap(WatchOCR.Pixels(left)), wecom = try XCTUnwrap(WatchOCR.Pixels(right))
        XCTAssertTrue(XiaoLanPanes.chatBackground(wechat))
        XCTAssertTrue(XiaoLanPanes.chatBackground(wecom))
        XCTAssertFalse(XiaoLanPanes.weworkGrey(wechat), "WeChat's grey is flat")
        XCTAssertTrue(XiaoLanPanes.weworkGrey(wecom), "WeCom's is bluish")
        let rows = CandidatePicker.rows(in: right, top: 0, bottom: 1)
        XCTAssertFalse(XiaoLanPanes.weworkBar(rows), "its quick bar is under the quote bar: \(rows.map { $0.map(\.text) })")
        XCTAssertEqual(XiaoLanPanes.chatApp(rows), .wechat, "212's telling")
        XCTAssertEqual(XiaoLanPanes.chatApp(rows, crop: right), .wework)
        XCTAssertEqual(XiaoLanPanes.chatApp(CandidatePicker.rows(in: left, top: 0, bottom: 1), crop: left), .wechat)
        // neither app's chat: an album (WeChat's and WeCom's windows, 14:59 and 15:08)
        for name in ["echo212-album-wechat", "echo212-album-wecom"] {
            let px = try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: fixture(name))))
            XCTAssertFalse(XiaoLanPanes.weworkGrey(px), name)
        }
    }

    /// A quote bar left under WeChat's field (the iPad's screen 15:36, the keyboard up; and 14:54, none up, WeChat's
    /// window alone): its ✕ found where it was — (0.3375, 0.716) and (0.3375, 0.836) of the screen. 212 typed the next
    /// plain message with the bar there and it went out quoting that line. WeCom's bar over its field, a chat with no
    /// bar and an album have none.
    func testAQuoteBarLeftUnderWeChatsFieldIsFound() throws {
        let frame = try Data(contentsOf: fixture("echo212-quotebar-both"))
        let left = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0, y: 0, width: 0.487, height: 0.881)))
        let close = try XCTUnwrap(XiaoLanPanes.quoteBarClose(try XCTUnwrap(WatchOCR.Pixels(left))), "the bar under the field, the keyboard up")
        XCTAssertEqual(Double(close.x) * 0.487, 0.3375, accuracy: 0.006)
        XCTAssertEqual(Double(close.y) * 0.881, 0.716, accuracy: 0.006)
        let right = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0.5, y: 0, width: 0.5, height: 0.876)))
        XCTAssertNil(XiaoLanPanes.quoteBarClose(try XCTUnwrap(WatchOCR.Pixels(right))), "WeCom's bar is over its field")
        let alone = try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: fixture("echo212-quotebar-nokeys"))))
        let spot = try XCTUnwrap(XiaoLanPanes.quoteBarClose(alone), "the bar under the field, no keyboard")
        XCTAssertEqual(Double(spot.x) * 0.487, 0.3375, accuracy: 0.006)
        XCTAssertEqual(Double(spot.y) * 0.881, 0.836, accuracy: 0.006)
        for name in ["echo212-album-wechat", "echo212-album-wecom"] {
            XCTAssertNil(XiaoLanPanes.quoteBarClose(try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: fixture(name))))), name)
        }
    }

    /// An empty cell — the album's black or white after its last photo — is no photo; a dark photo is.
    func testAnEmptyCellIsNoPhoto() {
        XCTAssertTrue(XiaoLanMediaFind.emptyCell(Array(repeating: (12, 12, 14), count: 9)))
        XCTAssertTrue(XiaoLanMediaFind.emptyCell(Array(repeating: (250, 250, 250), count: 9)))
        var dark = Array(repeating: (20, 20, 22), count: 9)
        dark[4] = (90, 60, 40)
        XCTAssertFalse(XiaoLanMediaFind.emptyCell(dark), "a dark photo with something in it")
        XCTAssertFalse(XiaoLanMediaFind.emptyCell([]))
    }
}
