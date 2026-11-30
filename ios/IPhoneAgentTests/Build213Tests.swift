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

    /// Each side's app after a look at the windows (XiaoLanPanes.tell): 181's rules as they were, a WeCom chat by its
    /// grey, and a window with no sign of its app taken for the app its side held when both were last told.
    func testEachSidesAppIsTold() {
        typealias S = XiaoLanPanes.SideSign
        let kept: [Int: XiaoLanOrders.App] = [0: .wechat, 1: .wework]
        func tell(_ signs: [S], known: [Int: XiaoLanOrders.App] = [:], hint: [Int: XiaoLanOrders.App] = [:])
            -> (apps: [Int: XiaoLanOrders.App], by: [Int: String]) { XiaoLanPanes.tell(signs, known: known, hint: hint) }
        // 181: both told by their own signs; one told and the other a chat — the other app's
        var r = tell([S(side: 0, told: .wechat), S(side: 1, told: .wework)])
        XCTAssertEqual(r.apps, [0: .wechat, 1: .wework])
        XCTAssertTrue(r.by.isEmpty)
        XCTAssertEqual(tell([S(side: 0, told: .wechat), S(side: 1, chat: true)]).apps, [0: .wechat, 1: .wework])
        XCTAssertEqual(tell([S(side: 0, chat: true), S(side: 1, told: .wechat)]).apps, [0: .wework, 1: .wechat])
        // 181: a window that is no chat beside a told one stays nobody's (Settings, 180) — with no sides kept
        XCTAssertEqual(tell([S(side: 0, told: .wechat), S(side: 1)]).apps, [0: .wechat])
        // what is known stays; a told window's telling wins over it
        XCTAssertEqual(tell([S(side: 0, chat: true), S(side: 1, chat: true)], known: [0: .wechat, 1: .wework]).apps, [0: .wechat, 1: .wework])
        XCTAssertEqual(tell([S(side: 0, told: .wework), S(side: 1, chat: true)], known: [0: .wechat, 1: .wework]).apps, [0: .wework, 1: .wechat])
        // 212, 15:32: both in chats as the watch starts, WeCom's quick bar under a quote bar — both nobody's then
        // (「屏幕上没有企业微信的窗口」), a second later the two swapped. Its grey tells WeCom's, whichever side it is on
        r = tell([S(side: 0, chat: true), S(side: 1, chat: true, blue: true)])
        XCTAssertEqual(r.apps, [0: .wechat, 1: .wework])
        XCTAssertEqual(r.by, [1: "grey"])
        XCTAssertEqual(tell([S(side: 0, chat: true, blue: true), S(side: 1, chat: true)]).apps, [0: .wework, 1: .wechat])
        // two chats of WeChat's grey and nothing kept: nobody's, as before
        XCTAssertTrue(tell([S(side: 0, chat: true), S(side: 1, chat: true)]).apps.isEmpty)
        // 16:06: WeCom left on a file's preview, WeChat on its list; 16:18: WeChat on 聊天详情, WeCom on its list; both on
        // pages — the sides as kept
        r = tell([S(side: 0, told: .wechat), S(side: 1)], hint: kept)
        XCTAssertEqual(r.apps, [0: .wechat, 1: .wework])
        XCTAssertEqual(r.by, [1: "hint"])
        r = tell([S(side: 0), S(side: 1, told: .wework)], hint: kept)
        XCTAssertEqual(r.apps, [0: .wechat, 1: .wework])
        XCTAssertEqual(r.by, [0: "hint"])
        XCTAssertEqual(tell([S(side: 0), S(side: 1)], hint: kept).apps, [0: .wechat, 1: .wework])
        // told once, not said again on the next look
        XCTAssertTrue(tell([S(side: 0, told: .wechat), S(side: 1)], known: [0: .wechat, 1: .wework], hint: kept).by.isEmpty)
        // the windows the other way round since: the kept app is the other window's now — not taken
        XCTAssertEqual(tell([S(side: 0, told: .wework), S(side: 1)], hint: kept).apps, [0: .wework])
        XCTAssertEqual(tell([S(side: 0), S(side: 1, told: .wechat)], hint: kept).apps, [1: .wechat])
        // kept as WeCom's, but a chat of WeChat's grey; kept as WeChat's, but of WeCom's: not taken by what was kept
        XCTAssertNil(tell([S(side: 0, echo: true), S(side: 1, chat: true)], hint: kept).apps[1])
        XCTAssertEqual(tell([S(side: 0, chat: true, blue: true), S(side: 1, echo: true)], hint: kept).apps, [0: .wework])
        // Echo's own window is nobody's; the whole screen (side 2) has no side kept
        XCTAssertNil(tell([S(side: 0, echo: true), S(side: 1, told: .wework)], hint: kept).apps[0])
        XCTAssertTrue(tell([S(side: 2)], hint: [2: .wechat]).apps.isEmpty)
    }

    /// The sides kept between watches; and the quick bar: its buttons as read on the iPad, not a line that says one of
    /// its words (a WeChat chat was WeCom's by 「客户转账」 in a sentence).
    func testTheSidesAreKeptAndTheQuickBarIsItsButtons() throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "Build213Tests.sides"))
        store.removePersistentDomain(forName: "Build213Tests.sides")
        XCTAssertTrue(XiaoLanPanes.savedSides(store).isEmpty)
        XiaoLanPanes.saveSides([0: .wechat, 1: .wework], store)
        XCTAssertEqual(XiaoLanPanes.savedSides(store), [0: .wechat, 1: .wework])
        XiaoLanPanes.saveSides([:], store)
        XCTAssertTrue(XiaoLanPanes.savedSides(store).isEmpty)
        store.removePersistentDomain(forName: "Build213Tests.sides")

        func rows(_ words: [String]) -> [[CandidatePicker.Piece]] {
            [words.enumerated().map { i, w in CandidatePicker.Piece(text: w, box: CGRect(x: 0.1 + 0.2 * Double(i), y: 0.9, width: 0.15, height: 0.02)) }]
        }
        XCTAssertTrue(XiaoLanPanes.weworkBar(rows(["时服务总结", "山企业名片", "¥发起收款", "台客户转账"])), "11-30 15:29, as read")
        XCTAssertTrue(XiaoLanPanes.weworkBar(rows(["：服务总结", "口企业名片"])))
        XCTAssertTrue(XiaoLanPanes.weworkBar(rows(["企业名片 ¥发起收款 •推荐客服"])), "two of its words in one piece")
        XCTAssertTrue(XiaoLanPanes.weworkBar(rows(["快捷回复"])))
        XCTAssertFalse(XiaoLanPanes.weworkBar(rows(["问一下客户转账到了没有"])), "a message")
        XCTAssertFalse(XiaoLanPanes.weworkBar(rows(["把你的企业名片发我一下", "好的"])))
        XCTAssertFalse(XiaoLanPanes.weworkBar(rows(["你好", "在吗"])))
    }

    /// 发送前核对 · 渠道: a message for WeChat is not typed into a chat of WeCom's grey, nor one for WeCom into a chat of
    /// WeChat's grey with no quick bar read; a grey that tells nothing holds nothing up.
    func testAMessageIsNotTypedIntoTheOtherAppsChat() throws {
        XCTAssertTrue(XiaoLanPanes.otherAppsChat(.wechat, grey: .wework, bar: false))
        XCTAssertTrue(XiaoLanPanes.otherAppsChat(.wework, grey: .wechat, bar: false))
        XCTAssertFalse(XiaoLanPanes.otherAppsChat(.wework, grey: .wechat, bar: true), "its quick bar read: WeCom's")
        XCTAssertFalse(XiaoLanPanes.otherAppsChat(.wechat, grey: .wechat, bar: false))
        XCTAssertFalse(XiaoLanPanes.otherAppsChat(.wework, grey: .wework, bar: false))
        XCTAssertFalse(XiaoLanPanes.otherAppsChat(.wechat, grey: nil, bar: false))
        XCTAssertFalse(XiaoLanPanes.otherAppsChat(.wework, grey: nil, bar: false))
        // the iPad's two chats, 15:36
        let frame = try Data(contentsOf: fixture("echo212-quotebar-both"))
        let left = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0, y: 0, width: 0.487, height: 0.881)))
        let right = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0.5, y: 0, width: 0.5, height: 0.876)))
        XCTAssertEqual(XiaoLanPanes.chatGrey(try XCTUnwrap(WatchOCR.Pixels(left))), .wechat)
        XCTAssertEqual(XiaoLanPanes.chatGrey(try XCTUnwrap(WatchOCR.Pixels(right))), .wework)
        XCTAssertNil(XiaoLanPanes.chatGrey(try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: fixture("echo212-album-wechat"))))))
        // a line that is just 「企业名片」 in WeChat's chat is no quick bar; in WeCom's window it is its bar
        let button = [[CandidatePicker.Piece(text: "企业名片", box: CGRect(x: 0.3, y: 0.5, width: 0.2, height: 0.02))]]
        XCTAssertTrue(XiaoLanPanes.weworkBar(button))
        XCTAssertFalse(XiaoLanPanes.weworkBar(button, crop: left))
        XCTAssertTrue(XiaoLanPanes.weworkBar(button, crop: right))
        XCTAssertNil(XiaoLanPanes.toldApp(button, crop: left))
        XCTAssertEqual(XiaoLanPanes.toldApp(button, crop: right), .wework)
    }

    /// A chat's last line that says a tab's word is no tab bar (16:26: 「请到工作台看一下审批」 made WeChat's chat WeCom's
    /// list); the tab bars as read are.
    func testAChatsLastLineIsNoTabBar() {
        func rows(_ title: String, _ foot: [String]) -> [[CandidatePicker.Piece]] {
            [[CandidatePicker.Piece(text: title, box: CGRect(x: 0.4, y: 0.05, width: 0.2, height: 0.02))],
             foot.enumerated().map { i, w in CandidatePicker.Piece(text: w, box: CGRect(x: 0.05 + 0.2 * Double(i), y: 0.88, width: 0.18, height: 0.02)) }]
        }
        XCTAssertEqual(XiaoLanPanes.app(rows("消息", ["消息", "邮件", "文档", "工作台", "通讯录"])), .wework)
        XCTAssertEqual(XiaoLanPanes.app(rows("", ["消息 12", "邮件", "文档", "口工作台"])), .wework, "a count, a stray character")
        XCTAssertEqual(XiaoLanPanes.app(rows("", ["邮件 文档"])), .wework, "two labels read as one piece")
        XCTAssertEqual(XiaoLanPanes.app(rows("微信", ["微信", "通讯录", "发现", "我"])), .wechat)
        XCTAssertEqual(XiaoLanPanes.app(rows("", ["微信 通讯录 发现 我"])), .wechat)
        for line in ["栏1726请到工作台看一下审批", "把邮件里的文档发我一下", "通讯录里发现一个人", "工作台打不开了"] {
            let chat = rows("蓝海乐", [line])
            XCTAssertNil(XiaoLanPanes.app(chat), line)
            XCTAssertEqual(XiaoLanPanes.view(chat), .chat("蓝海乐"), line)
            XCTAssertFalse(XiaoLanPanes.tabPiece(line), line)
        }
        XCTAssertTrue(XiaoLanPanes.tabPiece("工作台"))
        XCTAssertTrue(XiaoLanPanes.tabPiece("发现 99+"))
        XCTAssertFalse(XiaoLanPanes.tabPiece("你好"))
    }

    /// The ＋ menu over a full list is closed by a click on the search box's left end, under the title bar (a click on
    /// the title bar never closed it: 50 of 50 on the iPad).
    func testThePlusMenuIsClosedByTheSearchBoxsLeftEnd() {
        func piece(_ t: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.05, y: y - 0.01, width: 0.1, height: 0.02))
        }
        let read = XiaoLanPanes.menuCloseAt([[piece("微信", 0.5, 0.06)], [piece("Q搜索", 0.5, 0.113)], [piece("发起群聊", 0.8, 0.12)]])
        XCTAssertEqual(Double(read.x), 0.205, accuracy: 0.001)
        XCTAssertEqual(Double(read.y), 0.113, accuracy: 0.001)
        let unread = XiaoLanPanes.menuCloseAt([[piece("微信", 0.5, 0.06)]])
        XCTAssertEqual(Double(unread.y), 0.110, accuracy: 0.001)
        XCTAssertGreaterThan(Double(unread.y), XiaoLanPanes.topBand, "an ordinary click, under the title bar")
        XCTAssertLessThan(Double(read.x), 0.4, "clear of the menu's rows")
        // the menu as read on the iPad (WeChat's 16:11, WeCom's 16:14); a chat that says two of its words is none
        XCTAssertTrue(XiaoLanPanes.plusMenu([[piece("微信", 0.5, 0.06)], [piece("•发起群聊", 0.8, 0.12)], [piece("2+添加朋友", 0.8, 0.18)],
                                             [piece("扫一扫", 0.78, 0.24)], [piece("收付款", 0.78, 0.30)]]))
        XCTAssertTrue(XiaoLanPanes.plusMenu([[piece("•发起群聊", 0.74, 0.11)], [piece("添加客户", 0.78, 0.24)], [piece("日扫一扫", 0.72, 0.36)]]))
        XCTAssertFalse(XiaoLanPanes.plusMenu([[piece("蓝海乐", 0.5, 0.06)], [piece("你扫一扫添加朋友就行", 0.6, 0.3)]]), "one line of a chat")
        XCTAssertFalse(XiaoLanPanes.plusMenu([[piece("扫一扫", 0.25, 0.3)], [piece("收付款", 0.25, 0.4)]]), "two short lines of theirs, at the left")
        XCTAssertFalse(XiaoLanPanes.plusMenu([[piece("扫一扫", 0.8, 0.7)], [piece("收付款", 0.8, 0.8)]]), "low in the window")
    }

    /// Both windows left on 通讯录 (the iPad, 16:37; all between the title bars and the tab bars painted out), their
    /// bars as read there: each is on another tab of its bar, and its first tab is where to click. On their chat lists
    /// (16:20) neither is — by the title, and, the title not read, by the first tab's colour.
    func testAWindowLeftOnAnotherTabGoesBackToItsFirst() throws {
        func piece(_ t: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.04, y: y - 0.008, width: 0.08, height: 0.016))
        }
        func pixels(_ name: String, _ r: CGRect) throws -> WatchOCR.Pixels {
            try XCTUnwrap(WatchOCR.Pixels(try XCTUnwrap(XiaoLanPanes.crop(try Data(contentsOf: fixture(name)), r))))
        }
        let left = CGRect(x: 0, y: 0, width: 0.487, height: 0.881), right = CGRect(x: 0.5, y: 0, width: 0.5, height: 0.878)
        func wechat(_ title: String) -> [[CandidatePicker.Piece]] {
            [[piece(title, 0.49, 0.057)], [piece("微信", 0.125, 0.981), piece("通讯录", 0.376, 0.981), piece("发现", 0.626, 0.981), piece("我", 0.877, 0.981)]]
        }
        func wecom(_ title: String) -> [[CandidatePicker.Piece]] {
            [[piece(title, 0.5, 0.057)], [piece("消息", 0.10, 0.98), piece("邮件", 0.30, 0.98), piece("文档", 0.50, 0.98),
                                          piece("工作台", 0.70, 0.98), piece("通讯录", 0.90, 0.98)]]
        }
        let spot = try XCTUnwrap(XiaoLanPanes.otherTab(wechat("通讯录"), try pixels("echo212-tabs-contacts", left)), "WeChat on 通讯录")
        XCTAssertEqual(Double(spot.x), 0.125, accuracy: 0.001, "its first tab, 微信")
        XCTAssertEqual(Double(spot.y), 0.967, accuracy: 0.001)
        let spot2 = try XCTUnwrap(XiaoLanPanes.otherTab(wecom("青石信息咨询"), try pixels("echo212-tabs-contacts", right)), "WeCom on 通讯录")
        XCTAssertEqual(Double(spot2.x), 0.10, accuracy: 0.001, "its first tab, 消息")
        // 我 has no title at all
        XCTAssertNotNil(XiaoLanPanes.otherTab(wechat(""), try pixels("echo212-tabs-contacts", left)))
        // on their chat lists: the title says so; the title not read (or read as something else), the first tab's colour does
        XCTAssertNil(XiaoLanPanes.otherTab(wechat("微信"), try pixels("echo212-tabs-lists", left)))
        XCTAssertNil(XiaoLanPanes.otherTab(wecom("消息"), try pixels("echo212-tabs-lists", right)))
        XCTAssertNil(XiaoLanPanes.otherTab(wechat(""), try pixels("echo212-tabs-lists", left)), "56 green points in its first tab")
        XCTAssertNil(XiaoLanPanes.otherTab(wecom("青石信息咨询"), try pixels("echo212-tabs-lists", right)), "34 blue points in its first tab")
        // a chat (no tab bar read), and a bar whose first label is not read: nothing to click
        XCTAssertNil(XiaoLanPanes.otherTab([[piece("蓝海乐", 0.5, 0.057)], [piece("你好", 0.3, 0.9)]], try pixels("echo212-tabs-contacts", left)))
        XCTAssertNil(XiaoLanPanes.otherTab([[piece("通讯录", 0.49, 0.057)], [piece("通讯录", 0.376, 0.981), piece("发现", 0.626, 0.981)]],
                                           try pixels("echo212-tabs-contacts", left)))
    }

    /// 小藍's keyboards say which one they are, and a job goes to the one last shown (on the iPad, 16:42–18:15, another
    /// keyboard of 小藍's — not on the screen — took most of what was typed for WeChat's field).
    func testAJobGoesToTheKeyboardLastShown() async throws {
        // the lines: a name after HELLO's flag and after NEXT; an older keyboard's lines as they were
        XCTAssertEqual(KeyboardLink.line(.hello(fullAccess: true), who: "ab12cd34"), "HELLO 1 ab12cd34\n")
        XCTAssertEqual(KeyboardLink.line(.next, who: "ab12cd34"), "NEXT ab12cd34\n")
        XCTAssertEqual(KeyboardLink.line(.done(id: "j1", ok: true), who: "ab12cd34"), "DONE j1 1\n")
        XCTAssertEqual(KeyboardLink.request("HELLO 1 ab12cd34"), .hello(fullAccess: true))
        XCTAssertEqual(KeyboardLink.request("NEXT ab12cd34"), .next)
        XCTAssertEqual(KeyboardLink.request("NEXT"), .next)
        XCTAssertNil(KeyboardLink.request("NEXT a b"))
        XCTAssertEqual(KeyboardLink.who("NEXT ab12cd34\n"), "ab12cd34")
        XCTAssertEqual(KeyboardLink.who("HELLO 1 ab12cd34"), "ab12cd34")
        XCTAssertNil(KeyboardLink.who("NEXT"))
        XCTAssertNil(KeyboardLink.who("HELLO 1"))
        XCTAssertNil(KeyboardLink.who("DONE ab12 1"))

        // the turns
        var turns = KeyboardLink.Turns()
        XCTAssertTrue(turns.mayTake("a", waited: 0), "no keyboard shown yet: whoever asks")
        turns.hello("a")
        XCTAssertTrue(turns.mayTake("a", waited: 0))
        XCTAssertFalse(turns.mayTake("b", waited: 0.3), "another keyboard: not while the one shown may still ask")
        XCTAssertTrue(turns.mayTake("b", waited: 0.7), "the one shown did not ask: as before")
        XCTAssertTrue(turns.mayTake(nil, waited: 0), "an older keyboard, as before")
        turns.hello("b")
        XCTAssertFalse(turns.mayTake("a", waited: 0))
        XCTAssertTrue(turns.mayTake("b", waited: 0))
        turns.hello(nil)
        XCTAssertEqual(turns.shown, "b")
        turns.done(by: "a", sent: false)
        XCTAssertEqual(turns.shown, "b")
        turns.done(by: "a", sent: true)
        XCTAssertEqual(turns.shown, "a", "it typed and saw the text sent: it is the one on a live field")

        // the bridge over a real loopback connection, two keyboards asking
        let port: UInt16 = 47_834
        let bridge = KeyboardBridge(port: port)
        bridge.start()
        try await Task.sleep(nanoseconds: 300_000_000)
        _ = await KeyboardLinkTests.exchange(KeyboardLink.line(.hello(fullAccess: true), who: "behind00"), port: port)
        _ = await KeyboardLinkTests.exchange(KeyboardLink.line(.hello(fullAccess: true), who: "shown000"), port: port)
        async let typed = bridge.type("给屏幕上那个键盘", enter: true, within: 5)
        try await Task.sleep(nanoseconds: 200_000_000)
        let behind = await KeyboardLinkTests.exchange(KeyboardLink.line(.next, who: "behind00"), port: port)
        XCTAssertNil(behind.flatMap(KeyboardLink.job), "the keyboard behind asks first and is given nothing")
        let shown = await KeyboardLinkTests.exchange(KeyboardLink.line(.next, who: "shown000"), port: port)
        let job = try XCTUnwrap(shown.flatMap(KeyboardLink.job))
        XCTAssertEqual(job.text, "给屏幕上那个键盘")
        _ = await KeyboardLinkTests.exchange(KeyboardLink.line(.done(id: job.id, ok: true)), port: port)
        let ok = await typed
        XCTAssertTrue(ok)

        // the one shown has gone and does not ask: after 0.7 s the other is given the job, as before names were said
        async let late = bridge.type("没人领的", enter: false, within: 5)
        try await Task.sleep(nanoseconds: 200_000_000)
        let early = await KeyboardLinkTests.exchange(KeyboardLink.line(.next, who: "behind00"), port: port)
        XCTAssertNil(early.flatMap(KeyboardLink.job))
        try await Task.sleep(nanoseconds: 700_000_000)
        let then = await KeyboardLinkTests.exchange(KeyboardLink.line(.next, who: "behind00"), port: port)
        let job2 = try XCTUnwrap(then.flatMap(KeyboardLink.job))
        XCTAssertEqual(job2.text, "没人领的")
        _ = await KeyboardLinkTests.exchange(KeyboardLink.line(.done(id: job2.id, ok: true)), port: port)
        let ok2 = await late
        XCTAssertTrue(ok2)
    }

    /// An order whose type is written as a string is that order (the iPad, 18:22: 「"type": "203"」 was dropped without
    /// a word, its sender left waiting); a type that is no number is no order, as before.
    func testAnOrdersTypeWrittenAsAStringIsRead() {
        let asString = ChatToolLink.incoming(#"{"socketType":2,"messageId":"m1","list":[{"type":"203","titleList":["蓝海乐"],"receivedContent":"你好"}]}"#,
                                             app: .wework)
        XCTAssertEqual(asString.orders.count, 1)
        guard case .send(let command)? = asString.orders.first else { return XCTFail("\(asString.orders)") }
        XCTAssertEqual(command.chat, "蓝海乐")
        XCTAssertEqual(command.text, "你好")
        XCTAssertEqual(command.type, 203)
        let asNumber = ChatToolLink.incoming(#"{"socketType":2,"messageId":"m1","list":[{"type":203,"titleList":["蓝海乐"],"receivedContent":"你好"}]}"#,
                                             app: .wework)
        XCTAssertEqual(asNumber.orders.count, 1)
        let noNumber = ChatToolLink.incoming(#"{"socketType":2,"messageId":"m2","list":[{"type":"abc","titleList":["蓝海乐"]}]}"#, app: .wework)
        XCTAssertTrue(noNumber.orders.isEmpty)
    }

    /// The album as it was at 18:37 (WeChat's window: a part of a row at its top, eight whole rows, the newest picture —
    /// the blue test picture, twenty-six copies of it on the window — the second cell of the last row). At 18:25 212
    /// took cell 28 for it, clicked its ring twice, 「the window did not show what should follow」, and nothing was sent
    /// (「相册里没选上刚存的那张」). The last of the cells like the saved picture is that second cell; the two empty
    /// cells after it are none.
    func testTheNewestOfManyCopiesIsTheLastCellLikeIt() async throws {
        let saved = await XiaoLanMedia.photoLook(try fixture("echo212-picture"), video: false)
        let want = try XCTUnwrap(saved)
        let px = try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: fixture("echo212-album-full"))))
        let header = 0.0626
        let rows = try XCTUnwrap(XiaoLanMediaFind.albumRows(px, header: header), "no grid told")
        XCTAssertEqual(rows.tops.count, 8, "\(rows.tops)")
        let cells = XiaoLanMediaFind.albumCells(px, header: header)
        let looks = cells.map { XiaoLanMediaFind.squareLook(px, in: $0) }
        let gaps = looks.map { Int(XiaoLanMediaFind.lookGap($0, want)) }
        let near = cells.indices.filter { XiaoLanMediaFind.lookGap(looks[$0], want) <= XiaoLanMediaFind.lookSame && !XiaoLanMediaFind.emptyCell(looks[$0]) }
        XCTAssertEqual(near.last, 29, "row 8, the second cell: gaps \(gaps)")
        XCTAssertFalse(near.contains(30) || near.contains(31), "the empty cells after it: gaps \(gaps)")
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
