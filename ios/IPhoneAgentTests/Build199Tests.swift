import XCTest
import UIKit
@testable import IPhoneAgent

/// 199: the hand's side of a customer's friend's kernel (「从来话到回执」) — an order heard twice not done twice, the same
/// risky order not done again blind, results done / failed / half done / not known, risky orders paced, a hand by the
/// test channel first, an app's QR page told.
@MainActor final class Build199Tests: XCTestCase {
    override func setUp() async throws {
        OrderLedger.writes = false
        OrderLedger.entries = []
        RiskPace.began = [:]
        RiskPace.nextAt = [:]
        DeviceLock.handUntil = 0
    }

    override func tearDown() async throws {
        RiskPace.began = [:]
        RiskPace.nextAt = [:]
        OrderLedger.entries = []
        OrderLedger.writes = true
    }

    func testOutcomeByItsReason() {
        XCTAssertEqual(OrderOutcome.of(ok: true, reason: ""), .done)
        XCTAssertEqual(OrderOutcome.of(ok: false, reason: "没找到输入栏"), .failed)
        XCTAssertEqual(OrderOutcome.of(ok: false, reason: OrderOutcome.partialMark + "群建好了，但群公告没设"), .partial)
        XCTAssertEqual(OrderOutcome.of(ok: false, reason: OrderOutcome.unknownMark + "点了「发送」，确认框没有消失"), .unknown)
    }

    /// Risky orders of an app a random gap apart and at most 8 an hour; a message is never held.
    func testRiskyOrdersPaced() {
        let group = ChatToolLink.Command(chat: "Echo测试群", text: "", type: 206, app: .wechat)
        let say = ChatToolLink.Command(chat: "测试群", text: "收到", type: 203, app: .wechat)
        let other = ChatToolLink.Command(chat: "Echo测试群", text: "", type: 206, app: .wework)
        XCTAssertTrue(RiskPace.due(group, at: 1000))
        RiskPace.start(group, at: 1000, random: { _ in 60 })
        XCTAssertFalse(RiskPace.due(group, at: 1030), "its gap not gone by")
        XCTAssertTrue(RiskPace.due(say, at: 1030), "a message is never held")
        XCTAssertTrue(RiskPace.due(other, at: 1030), "each app its own pace")
        XCTAssertTrue(RiskPace.due(group, at: 1061))
        for k in 1..<8 { RiskPace.start(group, at: 1061 + Double(k), random: { _ in 0 }) }
        XCTAssertFalse(RiskPace.due(group, at: 2000), "eight in the hour")
        XCTAssertTrue(RiskPace.due(group, at: 1000 + 3601))
    }

    /// An order heard again gets its result again, nothing done twice; the same risky order under another number is
    /// answered at once from the ledger, not done again.
    func testAnOrderHeardTwiceIsNotDoneTwice() throws {
        let link = ChatToolLink()
        func packet(_ id: String) -> String {
            #"{"socketType":2,"messageId":""# + id + #"","list":[{"type":206,"selectList":["蓝海乐","主人蓝海乐"],"groupName":"Echo测试群"}]}"#
        }
        _ = link.accept(packet("m1"), now: Date())
        XCTAssertEqual(link.pending.count, 1)
        _ = link.accept(packet("m1"), now: Date())
        XCTAssertEqual(link.pending.count, 1, "heard again while queued: not queued twice")
        let c = try XCTUnwrap(link.nextCommand())
        let result = try XCTUnwrap(link.finish(c, ok: true, sending: false))
        XCTAssertEqual(OrderLedger.entries.last?.outcome, .done)
        let again = link.accept(packet("m1"), now: Date())
        XCTAssertTrue(again.contains(result), "its result sent once more")
        XCTAssertTrue(link.pending.isEmpty, "not done again")
        let alike = link.accept(packet("m2"), now: Date())
        XCTAssertTrue(link.pending.isEmpty, "the same group under another number: not made again")
        XCTAssertEqual(alike.count, 2, "its receipt and its result at once")
        XCTAssertEqual(OrderLedger.entries.last?.messageId, "m2")
        XCTAssertTrue(OrderLedger.entries.last?.reason.contains("已经做过") ?? false)
    }

    /// Half done before: the same risky order is not done again blind, and says so (not known how it ended).
    func testHalfDoneIsNotDoneAgainBlind() throws {
        let link = ChatToolLink(app: .wework)
        func packet(_ id: String) -> String {
            #"{"socketType":2,"messageId":""# + id + #"","list":[{"type":206,"selectList":["蓝海乐"],"groupName":"Echo半成群"}]}"#
        }
        _ = link.accept(packet("h1"), now: Date())
        let c = try XCTUnwrap(link.nextCommand())
        link.finish(c, ok: false, reason: OrderOutcome.partialMark + "群建好了，但群公告没设", sending: false)
        XCTAssertEqual(OrderLedger.entries.last?.outcome, .partial)
        _ = link.accept(packet("h2"), now: Date())
        XCTAssertTrue(link.pending.isEmpty)
        XCTAssertEqual(OrderLedger.entries.last?.outcome, .unknown)
        XCTAssertTrue(OrderLedger.entries.last?.reason.contains("只做了一部分") ?? false)
        XCTAssertTrue(OrderLedger.lines(5).first?.hasPrefix("?") ?? false, "the ledger's line marks it")
    }

    /// User 11-28 on 199: 「一開始不是貝塞爾曲綫」 — the share check's nudge (move 8 0, sent as 80) and the search's 141 bowed
    /// 3–5 units; now a bow that shows, 25 units and more off the line, landing where it did.
    func testTinyMovesBowVisibly() throws {
        let mid: (ClosedRange<Double>) -> Double = { ($0.lowerBound + $0.upperBound) / 2 }
        func path(_ s: String) -> [(Int, Int)] {
            let v = s.split(separator: " ").dropFirst().compactMap { Int($0) }
            var p = (0, 0), out: [(Int, Int)] = []
            for i in stride(from: 0, to: v.count - 1, by: 2) { p = (p.0 + v[i], p.1 + v[i + 1]); out.append(p) }
            return out
        }
        let nudge = path(try XCTUnwrap(CommandChannel.padCurved("move 8 0", from: (3000, 3000), span: (5854, 7626), held: false,
                                                                step: 60, pace: 30, random: mid)))
        XCTAssertGreaterThan(nudge.map { abs($0.1) }.max() ?? 0, 25, "the share check's nudge bows visibly")
        XCTAssertEqual(Double(nudge.last!.0), 80, accuracy: 2, "and goes as far as before")
        let search = path(try XCTUnwrap(PadCurve.strokeAnywhere(by: (141, 0), span: (5854, 7626), random: mid)))
        XCTAssertGreaterThan(search.map { abs($0.1) }.max() ?? 0, 25, "the search's nudge bows visibly")
        XCTAssertEqual(Double(search.last!.0), 141, accuracy: 2)
    }

    /// 201 (user 11-28: 「一定要每一步都要用貝塞爾曲綫！！！」): a short swipe or drag bends too (under 640 units it went
    /// straight), up and down toward its side, sideways down toward the hand.
    func testShortSwipesBend() throws {
        let span = (w: 3700, h: 5200)
        let mid: (ClosedRange<Double>) -> Double = { ($0.lowerBound + $0.upperBound) / 2 }
        let side = try XCTUnwrap(PadCurve.thumbEnd(from: (0.8, 0.5), to: (0.7, 0.5), span: span, random: mid))
        XCTAssertGreaterThanOrEqual((side.y - 0.5) * Double(span.h), 40, "a short sideways drag bends down")
        // 202 (Echo 201 11-28 20:44: the ＋ panel's drag, 0.390 → 0.122 across, bent 0.021 down to 红包's row): a long
        // sideways drag bends 40–70 units, its row kept
        let panel = try XCTUnwrap(PadCurve.thumbEnd(from: (0.8, 0.747), to: (0.25, 0.747), span: (5854, 7626), random: mid))
        XCTAssertLessThanOrEqual((panel.y - 0.747) * 7626, 70.5)
        XCTAssertGreaterThanOrEqual((panel.y - 0.747) * 7626, 39.5)
        let up = try XCTUnwrap(PadCurve.thumbEnd(from: (0.3, 0.55), to: (0.3, 0.45), span: span, random: mid))
        XCTAssertGreaterThanOrEqual((0.3 - up.x) * Double(span.w), 40, "a short one on the left bends left")
    }

    /// 202 (Echo 201 11-28 20:48: X2's second line 「发到测试群」 not read, and the newest line at 0.90 of the window over the
    /// input bar left out by 0.86): my message found by its start read, the line to quote found that low.
    func testShortReadAndLowLineFound() {
        func row(_ t: String, _ cx: Double, _ cy: Double, _ w: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: cx - w / 2, y: cy - 0.009, width: w, height: 0.018))]
        }
        let rows = [row("Echo201测试X1：这句等一", 0.49, 0.47, 0.6), row("下会撤回", 0.29, 0.494, 0.19),
                    row("Echo201测试X2：这句要转", 0.49, 0.90, 0.6)]
        let want = "Echo201测试X2：这句要转发到测试群"
        XCTAssertEqual(XiaoLanGroups.mineLine(rows, want).map { Double($0.y) } ?? 0, 0.90, accuracy: 0.002, "its start read is enough")
        XCTAssertNil(XiaoLanGroups.mineLine([row("Echo201", 0.49, 0.90, 0.6)], want), "too short a start is not it")
        XCTAssertEqual(XiaoLanMediaFind.quoteSpot(rows, quote: want).map { Double($0.y) } ?? 0, 0.90, accuracy: 0.002, "found that low")
    }

    /// 202 (Echo 201 11-28: the ＋ panel's sideways drag narrowed WeChat's window, twice): its pages turned by its dots —
    /// two grey dots on the panel's 246 at the window's foot (h03c: 0.477 and 0.520 across, 0.985 down).
    func testPanelPageDots() throws {
        let size = CGSize(width: 400, height: 800)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(white: 246 / 255, alpha: 1).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 120 / 255, alpha: 1).setFill(); ctx.cgContext.fillEllipse(in: CGRect(x: 0.477 * 400 - 4, y: 0.985 * 800 - 4, width: 8, height: 8))
            UIColor(white: 190 / 255, alpha: 1).setFill(); ctx.cgContext.fillEllipse(in: CGRect(x: 0.520 * 400 - 4, y: 0.985 * 800 - 4, width: 8, height: 8))
        }
        let dots = XiaoLanGroups.pageDots(try XCTUnwrap(WatchOCR.Pixels(try XCTUnwrap(image.pngData()))))
        XCTAssertEqual(dots.count, 2)
        XCTAssertEqual(Double(dots.first?.x ?? 0), 0.477, accuracy: 0.008)
        XCTAssertEqual(Double(dots.last?.x ?? 0), 0.520, accuracy: 0.008)
        let blank = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(white: 246 / 255, alpha: 1).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
        }
        XCTAssertTrue(XiaoLanGroups.pageDots(try XCTUnwrap(WatchOCR.Pixels(try XCTUnwrap(blank.pngData())))).isEmpty, "no dots, no page turned")
    }

    /// 202 (user 11-28: 「你要能記住你爬的東西」): what 爬樓 and 跟圈 read is kept, each line once.
    func testReadsKeptOnce() {
        ReadStore.writes = false
        ReadStore.items = []
        defer { ReadStore.items = []; ReadStore.writes = true }
        let one = ReadItem(kind: "爬楼", app: "wechat", place: "测试群", key: "蓝海乐\u{2}1\u{2}", readAt: 1, time: "", sender: "蓝海乐", text: "1")
        XCTAssertEqual(ReadStore.add([one, one]), 1)
        XCTAssertEqual(ReadStore.add([one]), 0, "read again, not kept twice")
        var two = one
        two.key = "蓝海乐\u{2}2\u{2}"
        two.text = "2"
        XCTAssertEqual(ReadStore.add([two]), 1)
        XCTAssertEqual(ReadStore.lines(5).first, "爬楼 · 测试群｜蓝海乐：2")
    }

    /// 202 (Echo 201 11-28 21:00): a 公众号 link card — summary only a little smaller, a colour picture at its right — is a
    /// card by its picture; WeCom's 名片 read 「•微信 方舱科技」 is 方舱科技's.
    func testLinkCardByItsPictureAndWeComCardName() {
        let card: [(text: String, height: Double)] = [("加拿大KiniMobile黑五套", 0.018), ("餐优惠来了！换个好套…", 0.018),
                                                      ("黑五来了每月CA$25起", 0.015), ("易博通eSender", 0.012)]
        XCTAssertEqual(XiaoLanMediaFind.cardLine(card, spanHeight: 0.12, quoted: false, picture: true),
                       "[链接] 加拿大KiniMobile黑五套餐优惠来了！换个好套…")
        XCTAssertNil(XiaoLanMediaFind.cardLine(card, spanHeight: 0.12, quoted: false), "no picture, sizes too close: no card")
        XCTAssertEqual(XiaoLanMediaFind.cardLine([("•微信", 0.014), ("方舱科技", 0.020), ("个人名片", 0.014)], spanHeight: 0.1, quoted: false),
                       "[名片] 方舱科技")
        // 203 (Echo 202 11-29 01:05): the tag read 「●微信」 and 「喝微信」
        XCTAssertEqual(XiaoLanMediaFind.cardLine([("●微信 A001太和", 0.018), ("个人名片", 0.014)], spanHeight: 0.1, quoted: false),
                       "[名片] A001太和")
        XCTAssertEqual(XiaoLanMediaFind.cardLine([("喝微信 A001太和", 0.018), ("个人名片", 0.014)], spanHeight: 0.1, quoted: false),
                       "[名片] A001太和")
    }

    /// 202 (Echo 201 11-28 21:14): the line to forward or quote is never a grey quote box's words under a later reply.
    func testQuoteSpotSkipsQuoteBoxes() throws {
        let size = CGSize(width: 400, height: 800)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(red: 237 / 255, green: 237 / 255, blue: 237 / 255, alpha: 1).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(red: 149 / 255, green: 236 / 255, blue: 105 / 255, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0.3 * 400, y: 0.28 * 800, width: 0.5 * 400, height: 0.05 * 800))  // my bubble
        }
        let px = try XCTUnwrap(WatchOCR.Pixels(try XCTUnwrap(image.pngData())))
        func row(_ t: String, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: 0.35, y: y - 0.009, width: 0.3, height: 0.018))]
        }
        let rows = [row("Echo转发和引用用这句", 0.30), row("转发和引用用这句", 0.60)]  // the second on the grey: a quote box's
        XCTAssertEqual(XiaoLanMediaFind.quoteSpot(rows, quote: "Echo转发和引用用这句", px: px).map { Double($0.y) } ?? 0, 0.30, accuracy: 0.002)
        XCTAssertEqual(XiaoLanMediaFind.quoteSpot(rows, quote: "Echo转发和引用用这句").map { Double($0.y) } ?? 0, 0.60, accuracy: 0.002,
                       "without the pixels the lowest words, as before")
    }

    func testTheSameOrderReadsTheSame() {
        XCTAssertEqual(OrderLedger.canonical(#"{"type":206,"groupName":"G","selectList":["a","b"]}"#),
                       OrderLedger.canonical(#"{"selectList":["a","b"],"groupName":"G","type":206}"#))
        XCTAssertNotEqual(OrderLedger.canonical(#"{"type":206,"groupName":"G"}"#), OrderLedger.canonical(#"{"type":206,"groupName":"H"}"#))
        // 202: the messageId inside an order (as the server sends it) is no part of it
        XCTAssertEqual(OrderLedger.canonical(#"{"type":206,"groupName":"G","messageId":"m1"}"#),
                       OrderLedger.canonical(#"{"messageId":"m2","groupName":"G","type":206}"#))
    }

    /// 200 (user 11-28: 「你怎麽還是亂動個微啊」): WeChat's watch can be paused; off by default, both watched as before.
    func testWeChatWatchPausedBySwitch() {
        let d = UserDefaults.standard, kept = d.object(forKey: WatchSettings.wechatOffKey)
        defer { if let kept { d.set(kept, forKey: WatchSettings.wechatOffKey) } else { d.removeObject(forKey: WatchSettings.wechatOffKey) } }
        d.removeObject(forKey: WatchSettings.wechatOffKey)
        XCTAssertFalse(WatchSettings.wechatOff, "both watched unless the owner pauses WeChat")
        d.set(true, forKey: WatchSettings.wechatOffKey)
        XCTAssertTrue(WatchSettings.wechatOff)
    }

    func testAHandFirst() {
        XCTAssertFalse(DeviceLock.heldByHand)
        DeviceLock.hand(5)
        XCTAssertTrue(DeviceLock.heldByHand)
        DeviceLock.handUntil = 0
        XCTAssertFalse(DeviceLock.heldByHand)
    }

    /// Echo 198 11-28 18:36: WeChat's window on 「用手机微信扫码登录」.
    func testQRPageIsLoggedOut() {
        func row(_ t: String) -> [CandidatePicker.Piece] { [CandidatePicker.Piece(text: t, box: CGRect(x: 0.3, y: 0.5, width: 0.4, height: 0.02))] }
        XCTAssertTrue(XiaoLanPanes.loggedOut([row("用手机微信扫码登录"), row("在 iPad 看直播")]))
        XCTAssertFalse(XiaoLanPanes.loggedOut([row("微信"), row("蓝海乐")]))
    }

    /// 202 (Echo 201 11-28 21:27: the ＋ panel's lower tiles taken for the input field; 收藏, 礼物, 永恒玫瑰 pressed): the
    /// panel's top lies between the bar and its first row of tiles (11-28 20:47, window fractions: bar 0.689–0.737,
    /// tiles 0.765–0.832, labels 0.851 and 0.951), so the field is looked for above the tiles only.
    /// 202 (Echo 201 11-28 20:55): WeCom's notice after a 撤回 — its 「我知道了」 across the middle — is found; a 「知道了」
    /// bubble at a chat's side is not.
    func testGotItIsANoticeButton() {
        func p(_ t: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.06, y: y - 0.01, width: 0.12, height: 0.02))
        }
        let notice = [[p("和微信联系人聊天，你可以撤", 0.5, 0.25)], [p("回2分钟内发送的消息", 0.5, 0.28)], [p("我知道了", 0.5, 0.34)]]
        XCTAssertEqual(XiaoLanGroups.gotIt(notice)?.y ?? 0, 0.34, accuracy: 0.001)
        XCTAssertNil(XiaoLanGroups.gotIt([[p("知道了", 0.85, 0.6)], [p("知道了", 0.18, 0.7)]]))
    }

    /// 202 (Echo 201 11-28 20:52, WeChat): the long-press menu over my own lines naming its words — 「…转发和引用用这句」
    /// high up, 「…引用回复」 lower — is still a menu, and its 撤回 found.
    func testMenuOverLinesNamingItsWords() throws {
        func p(_ t: String, _ x: Double, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.05, y: y - 0.01, width: 0.1, height: 0.02))]
        }
        let rows = [p("Echo201全测A4：转发和引用用这句", 0.5, 0.25), p("复制", 0.13, 0.80), p("转发", 0.33, 0.80),
                    p("收藏", 0.52, 0.80), p("撤回", 0.70, 0.80), p("多选", 0.88, 0.80), p("Echo201全测A6：引用回复", 0.5, 0.83),
                    p("引用", 0.13, 0.86), p("提醒", 0.33, 0.86)]
        let band = try XCTUnwrap(XiaoLanMediaFind.menuBand(rows))
        XCTAssertTrue(band.contains(0.80) && band.contains(0.86))
        XCTAssertFalse(band.contains(0.25))
        XCTAssertNil(XiaoLanMediaFind.menuBand([p("Echo201全测A4：转发和引用用这句", 0.5, 0.25), p("Echo201全测A6：引用回复", 0.5, 0.6)]))
    }

    /// 202 (follow, Echo 201 11-28 22:05): the friend's name under the avatar on 聊天详情, read whole or a mark off.
    func testMemberNameOnChatDetails() {
        func p(_ t: String, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: 0.1, y: y - 0.008, width: 0.1, height: 0.016))]
        }
        XCTAssertNotNil(XiaoLanGroups.memberName([p("聊天详情", 0.05), p("蓝海乐", 0.183), p("查找聊天内容", 0.25)], "蓝海乐"))
        XCTAssertNotNil(XiaoLanGroups.memberName([p("蓝海乐.", 0.183)], "蓝海乐"))
        XCTAssertNil(XiaoLanGroups.memberName([p("查找聊天内容", 0.25), p("蓝海乐", 0.05)], "蓝海乐"))
        XCTAssertNil(XiaoLanGroups.memberName([p("主人蓝海乐", 0.183)], "蓝海乐"), "two marks more: another")
    }

    /// 202 (Echo 201 11-28 22:13, WeCom): the sheet asking to delete a message is cancelled by its 取消; a chat with a
    /// 「取消」 line and no such question is left alone.
    func testActionSheetIsCancelled() {
        func p(_ t: String, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: 0.3, y: y - 0.01, width: 0.4, height: 0.02))]
        }
        let sheet = [p("Echo201补测D1：企微私聊，等一下撤回", 0.3), p("此消息删除后将无法撤回，聊天成员依旧可见。", 0.80),
                     p("删除消息", 0.85), p("撤回消息", 0.90), p("取消", 0.96)]
        XCTAssertEqual(XiaoLanPanes.actionSheetCancel(sheet)?.y ?? 0, 0.96, accuracy: 0.001)
        XCTAssertNil(XiaoLanPanes.actionSheetCancel([p("好的", 0.6), p("取消", 0.7)]))
    }

    /// 202 (Echo 201 11-28 22:16): a WeCom group's title with its logo and a 「…」 after the head count is the group's;
    /// (182's rule — one mark after the head count is the logo — stays as it was.)
    func testTitleWithMarksAfterTheHeadCount() {
        XCTAssertEqual(WatchOCR.titled("Echo201测试群企微（3）◎…").name, "Echo201测试群企微")
        XCTAssertTrue(WatchOCR.titled("Echo201测试群企微（3）◎…").group)
        XCTAssertEqual(WatchOCR.titled("企微测试群（7）Q").name, "企微测试群")
    }

    /// 202 (Echo 201 11-28 22:53, WeCom): a PDF card whose 「.pdf」 was read 「.paf」 is still a file card.
    func testPdfReadAsPaf() {
        XCTAssertEqual(XiaoLanMediaFind.fileExtension("paf"), "pdf")
        XCTAssertTrue(XiaoLanMediaFind.cardText("研判.paf"))
        XCTAssertEqual(XiaoLanMediaFind.fileKey("研判.paf"), XiaoLanMediaFind.fileKey("研判.pdf"))
    }

    /// 202 (Echo 201 11-28 23:45): a video's 「[视频] 0:03」 line — on its thumbnail, no avatar beside it, in no bubble — is
    /// kept as theirs; other words there (a photo's) are still none.
    func testVideoLineOnItsThumbnailIsKept() throws {
        let size = CGSize(width: 400, height: 800)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(white: 237 / 255, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 0.25, alpha: 1).setFill()
            ctx.fill(CGRect(x: 80, y: 300, width: 140, height: 240))  // the thumbnail
        }
        let px = try XCTUnwrap(image.jpegData(compressionQuality: 0.9).flatMap { WatchOCR.Pixels($0) })
        let box = CGRect(x: 0.45, y: 0.64, width: 0.08, height: 0.012)  // its length label, on the thumbnail
        let out = WatchOCR.bySide([WatchOCR.Piece(text: "[视频] 0:03", box: box, kind: .theirs),
                                   WatchOCR.Piece(text: "9Wet", box: box.offsetBy(dx: -0.1, dy: -0.1), kind: .theirs)], px)
        XCTAssertEqual(out.first { $0.text.hasPrefix("[视频]") }?.kind, .theirs)
        XCTAssertEqual(out.first { $0.text == "9Wet" }?.kind, .other)
    }

    /// 203 (Echo 202 11-29 00:48): WeCom's PDF icon — a red square with a white glyph in it — is no pointer; the pointer's
    /// hollow outline still is.
    func testPdfIconIsNoPointer() throws {
        let size = CGSize(width: 960, height: 1280)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        func shot(_ draw: (CGContext) -> Void) throws -> Data {
            let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                draw(ctx.cgContext)
            }
            return try XCTUnwrap(image.jpegData(compressionQuality: 0.9))
        }
        let red = UIColor(red: 236 / 255, green: 67 / 255, blue: 60 / 255, alpha: 1).cgColor
        let pdf = try shot { c in
            c.setFillColor(red)
            c.fill(CGRect(x: 780, y: 90, width: 44, height: 46))   // ~1700 red px: inside the size bounds, hollow in its middle
            c.setFillColor(UIColor.white.cgColor)
            c.fill(CGRect(x: 798, y: 100, width: 8, height: 26))   // its glyph's strokes, over the middle
            c.fill(CGRect(x: 790, y: 116, width: 24, height: 6))
        }
        XCTAssertNil(Vision.redPointer(pdf))
        let pointer = try shot { c in
            c.setFillColor(red)
            c.fill(CGRect(x: 300, y: 600, width: 40, height: 52))
            c.setFillColor(UIColor(white: 0.6, alpha: 1).cgColor)
            c.fill(CGRect(x: 306, y: 606, width: 28, height: 40))
        }
        XCTAssertNotNil(Vision.redPointer(pointer))
        // 203: a red ring on the same spot in the frame before is the screen's own (a wallpaper's), not the pointer that moved
        XCTAssertNil(Vision.movedPointer(pointer, pointer, near: CGPoint(x: 0.33, y: 0.49), window: 0.5))
        let blank = try shot { _ in }
        XCTAssertNotNil(Vision.movedPointer(blank, pointer, near: CGPoint(x: 0.33, y: 0.49), window: 0.5))
        XCTAssertLessThan(Vision.redCover(pointer), 0.03)
        let wallpaper = try shot { c in c.setFillColor(red); c.fill(CGRect(x: 0, y: 870, width: 960, height: 410)) }
        XCTAssertGreaterThan(Vision.redCover(wallpaper), 0.2)
        // the ring cut by the screen's right side (a move to WeCom's ••• ran on to 0.983)
        let cut = try shot { c in
            c.setFillColor(red)
            c.fill(CGRect(x: 944, y: 60, width: 16, height: 40))
            c.setFillColor(UIColor(white: 0.6, alpha: 1).cgColor)
            c.fill(CGRect(x: 950, y: 66, width: 10, height: 28))
        }
        XCTAssertNotNil(Vision.redPointer(cut))
    }

    /// 203 (Echo 202 11-29): 「蓝海乐」 read 「监海乐」 is still 蓝海乐 (聊天详情, WeCom's list and search); a short name with any
    /// other character off is not.
    func testShortNameWithBlueReadAsWatch() {
        XCTAssertTrue(WatchReport.sameName("监海乐", "蓝海乐"))
        XCTAssertNotNil(XiaoLanGroups.memberName([[CandidatePicker.Piece(text: "监海乐", box: CGRect(x: 0.1, y: 0.175, width: 0.1, height: 0.016))]], "蓝海乐"))
        XCTAssertFalse(WatchReport.sameName("测验群", "测试群"))
        XCTAssertFalse(WatchReport.sameName("监海", "蓝山"))
    }

    /// 203 (Echo 202 11-29 00:37): a new video's 「[视频] 0:03」, the same words as an older one's, is not 「read before」;
    /// with no place to go on from, an old one at the bottom still marks where reading ended.
    func testMediaLineNotReadBeforeByItsWords() {
        typealias L = WatchReport.Line
        let known: Set<String> = [XiaoLanSelf.plain("[视频] 0:03"), XiaoLanSelf.plain("你好你好")]
        XCTAssertFalse(XiaoLanSelf.readBefore("[视频] 0:03", known: known))
        XCTAssertTrue(XiaoLanSelf.readBefore("你好你好", known: known))
        XCTAssertTrue(XiaoLanSelf.unseen([L(sender: "蓝海乐", text: "你好你好", mine: false),
                                          L(sender: "蓝海乐", text: "[视频] 0:03", mine: false)], known: known).isEmpty)
    }

    /// 203 (Echo 202 11-29 00:37): a card's dark picture at the bubble's right is a picture; lines of words there are not.
    func testDarkPictureBlockInACard() throws {
        let size = CGSize(width: 400, height: 800)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        func px(_ draw: (CGContext) -> Void) throws -> WatchOCR.Pixels {
            let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                draw(ctx.cgContext)
            }
            return try XCTUnwrap(image.jpegData(compressionQuality: 0.9).flatMap { WatchOCR.Pixels($0) })
        }
        let span = 0.30...0.42
        let card = try px { c in
            c.setFillColor(UIColor(white: 0.15, alpha: 1).cgColor)
            c.fill(CGRect(x: 268, y: 250, width: 52, height: 60))   // the picture: 0.67–0.80 across
        }
        XCTAssertTrue(XiaoLanMediaFind.pictureBlock(card, in: span, from: 0.2))
        let words = try px { c in
            c.setFillColor(UIColor(white: 0.45, alpha: 1).cgColor)
            for row in 0..<4 { for k in 0..<14 { c.fill(CGRect(x: 200 + k * 9, y: 248 + row * 22, width: 6, height: 5)) } }
        }
        XCTAssertFalse(XiaoLanMediaFind.pictureBlock(words, in: span, from: 0.2))
    }

    func testPlusPanelTopIsOverItsTiles() throws {
        func p(_ t: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.03, y: y - 0.009, width: 0.06, height: 0.018))
        }
        let rows = [[p("照片", 0.15, 0.851), p("拍摄", 0.38, 0.851), p("视频通话", 0.62, 0.851), p("位置", 0.86, 0.851)],
                    [p("红包", 0.15, 0.951), p("礼物", 0.38, 0.951), p("转账", 0.62, 0.951), p("收藏", 0.86, 0.951)]]
        let top = try XCTUnwrap(XiaoLanGroups.plusPanelTop(rows))
        XCTAssertGreaterThan(top, 0.737)
        XCTAssertLessThan(top, 0.765)
        XCTAssertNil(XiaoLanGroups.plusPanelTop([[p("蓝海乐", 0.3, 0.9)], [p("Echo201全测A6：引用回复", 0.5, 0.8)]]))
    }

    // MARK: 204

    /// 204 (Echo 203 11-29 12:38): WeChat's voice menu up while a quote's second line 「引用用这句」 sat at the window's
    /// top — its 引用 no part of the menu, the menu's band still found.
    func testMenuBandIgnoresAStrayQuoteLine() throws {
        func p(_ t: String, _ x: Double, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.04, y: y - 0.009, width: 0.08, height: 0.018))]
        }
        let rows = [p("引用用这句", 0.25, 0.135), p("收藏", 0.13, 0.69), p("背景", 0.31, 0.69), p("播放", 0.31, 0.71),
                    p("转文字", 0.5, 0.69), p("删除", 0.68, 0.69), p("多选", 0.87, 0.69), p("引用", 0.13, 0.795),
                    p("提醒", 0.31, 0.795), p("连续", 0.5, 0.795), p("朗读", 0.5, 0.815), p("5\"", 0.27, 0.9)]
        let band = try XCTUnwrap(XiaoLanMediaFind.menuBand(rows), "203 took the stray 引用 in: spread 0.66, no menu")
        XCTAssertEqual(band.lowerBound, 0.65, accuracy: 0.001)
        XCTAssertEqual(band.upperBound, 0.835, accuracy: 0.001)
        XCTAssertNotNil(XiaoLanMediaFind.menuItem(rows, "转文字", in: band))
        XCTAssertNil(XiaoLanMediaFind.menuBand([p("引用用这句", 0.25, 0.135), p("蓝海乐", 0.5, 0.05)]), "a quote line alone is no menu")
    }

    /// 204 (Echo 203 11-29 12:41: WeChat's 「•)) 5"」 read 「1）5%」 while a menu was up).
    func testVoiceSecondsReadAsPercent() {
        XCTAssertEqual(XiaoLanMediaFind.voiceSeconds("1）5%"), 5)
        XCTAssertEqual(XiaoLanMediaFind.voiceSeconds("•)12%"), 12)
        XCTAssertNil(XiaoLanMediaFind.voiceSeconds("5%"), "no speaker before it: a number")
        XCTAssertNil(XiaoLanMediaFind.voiceSeconds("涨了5%"))
    }

    /// 204 (Echo 203 11-29 02:18): a 个人名片 card's 「个人名片」 in the chat's lower half, over the open ＋ panel, is no
    /// row of the panel — the panel's top from its own rows (two labels or more side by side).
    func testPanelTopIgnoresALoneCardLabel() throws {
        func p(_ t: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.03, y: y - 0.009, width: 0.06, height: 0.018))
        }
        let panel = [[p("照片", 0.15, 0.851), p("拍摄", 0.38, 0.851), p("视频通话", 0.62, 0.851), p("位置", 0.86, 0.851)],
                     [p("红包", 0.15, 0.951), p("礼物", 0.38, 0.951), p("转账", 0.62, 0.951), p("收藏", 0.86, 0.951)]]
        let rows = [[p("个人名片", 0.2, 0.56)]] + panel
        let top = try XCTUnwrap(XiaoLanGroups.plusPanelTop(rows))
        XCTAssertEqual(top, 0.741, accuracy: 0.002, "203 put it 0.11 over the card's words: 0.45")
        let levels = XiaoLanGroups.panelLabelRows(rows)
        XCTAssertEqual(levels.count, 2)
        XCTAssertEqual(levels.first ?? 0, 0.851, accuracy: 0.001)
        XCTAssertTrue(XiaoLanGroups.plusPanel(rows))
        XCTAssertFalse(XiaoLanGroups.plusPanel([[p("个人名片", 0.2, 0.56)], [p("收藏", 0.5, 0.75)]]), "two lone words in the chat")
    }

    /// 204 (Echo 203 11-29 12:50): WeCom's album — a photo of the owner's first, the saved test picture's copies after
    /// it, the newest last — the cell chosen by its look, never the first by place; WeCom's 「发送 · 1」 read.
    func testAlbumCellFoundByItsLook() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        func px(_ size: CGSize, _ draw: (CGContext) -> Void) throws -> WatchOCR.Pixels {
            let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                draw(ctx.cgContext)
            }
            return try XCTUnwrap(image.jpegData(compressionQuality: 0.8).flatMap { WatchOCR.Pixels($0) })
        }
        let blue = UIColor(red: 0.16, green: 0.42, blue: 0.78, alpha: 1).cgColor
        func picture(_ c: CGContext, _ r: CGRect) {
            c.setFillColor(blue)
            c.fill(r)
            c.setFillColor(UIColor.white.cgColor)
            c.fill(CGRect(x: r.minX + r.width * 0.1, y: r.midY - r.height * 0.06, width: r.width * 0.8, height: r.height * 0.12))
        }
        let saved = try px(CGSize(width: 240, height: 240)) { picture($0, CGRect(x: 0, y: 0, width: 240, height: 240)) }
        let want = XiaoLanMediaFind.squareLook(saved, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let cells = XiaoLanMediaFind.albumCells(header: 0.06, aspect: 480.0 / 1125.0)
        XCTAssertEqual(cells.count, 28)
        let ring = XiaoLanMediaFind.cellRing(cells[0])
        XCTAssertEqual(Double(ring.x), 0.199, accuracy: 0.001)
        XCTAssertEqual(Double(ring.y), 0.112, accuracy: 0.002, "11-28 WeChat: title + 0.052")
        let album = try px(CGSize(width: 480, height: 1125)) { c in
            for (i, cell) in cells.prefix(10).enumerated() {
                let r = CGRect(x: Double(cell.minX) * 480 + 1, y: Double(cell.minY) * 1125 + 1, width: Double(cell.width) * 480 - 2,
                               height: Double(cell.height) * 1125 - 2)
                if i == 0 {  // the owner's photo: a dark keyboard
                    c.setFillColor(UIColor(white: 0.22, alpha: 1).cgColor)
                    c.fill(r)
                    c.setFillColor(UIColor(white: 0.55, alpha: 1).cgColor)
                    for k in 0..<5 { c.fill(CGRect(x: r.minX + 8 + Double(k) * 22, y: r.minY + 30, width: 14, height: 10)) }
                } else {
                    picture(c, r)
                }
            }
        }
        let gaps = cells.map { XiaoLanMediaFind.lookGap(XiaoLanMediaFind.squareLook(album, in: $0), want) }
        XCTAssertGreaterThan(gaps[0], XiaoLanMediaFind.lookSame, "the owner's photo is not it")
        for i in 1..<10 { XCTAssertLessThanOrEqual(gaps[i], XiaoLanMediaFind.lookSame, "copy \(i)") }
        XCTAssertGreaterThan(gaps[10], XiaoLanMediaFind.lookSame, "an empty cell is not it")
        let near = cells.indices.filter { gaps[$0] <= XiaoLanMediaFind.lookSame }
        XCTAssertEqual(near.last, 9, "WeCom's newest: the last like it")
        // 205 (Echo 205 11-29 17:37: WeChat's album too shows the newest last): the album's last photo, not its first copy
        let filled = cells.indices.filter { !XiaoLanMediaFind.blankLook(XiaoLanMediaFind.squareLook(album, in: cells[$0])) }
        XCTAssertEqual(filled.last, 9, "the last photo in the album")
        XCTAssertTrue(near.contains(filled.last ?? -1), "the one just saved")
        XCTAssertNotEqual(near.first, filled.last, "204's WeChat rule took the first copy, the oldest")

        func foot(_ t: String) -> [[CandidatePicker.Piece]] { [[CandidatePicker.Piece(text: t, box: CGRect(x: 0.8, y: 0.94, width: 0.12, height: 0.02))]] }
        XCTAssertNotNil(XiaoLanGroups.photoSend(foot("发送 · 1")))
        XCTAssertNotNil(XiaoLanGroups.photoSend(foot("发送(1)")))
        XCTAssertNil(XiaoLanGroups.photoSend(foot("发送 · 2")))
        XCTAssertNil(XiaoLanGroups.photoSend(foot("发送")))
    }

    /// 204 (Echo 204 11-29 14:25): the file picker's title tells a folder that opened from one only chosen.
    func testPickerTitle() {
        func p(_ t: String, _ x: Double, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.05, y: y - 0.01, width: 0.1, height: 0.02))]
        }
        let mine = [p("X", 0.79, 0.06), p("我的 iPad", 0.5, 0.06), p("Echo", 0.17, 0.25), p("11项", 0.17, 0.27)]
        XCTAssertEqual(XiaoLanGroups.pickerTitle(mine), "我的iPad")
        XCTAssertEqual(XiaoLanGroups.pickerTitle([p("Echo", 0.5, 0.06), p("orders", 0.17, 0.55)]), "Echo")
        XCTAssertEqual(XiaoLanGroups.pickerNext(mine)?.what, "Echo")
    }

    /// 204 (Echo 204 11-29 14:37): the job's 3" note, not the older 5" one in view; a menu closed on the chat's bare grey,
    /// never on an avatar or a picture.
    func testVoiceBySecondsAndBareSpot() throws {
        func p(_ t: String, _ x: Double, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.04, y: y - 0.01, width: 0.08, height: 0.02))]
        }
        let rows = [p("•)5\"", 0.2, 0.1), p("123123123。", 0.25, 0.14), p("3\"", 0.2, 0.9)]
        XCTAssertEqual(XiaoLanMediaFind.voiceSpots(rows, seconds: 3).count, 1)
        XCTAssertEqual(Double(try XCTUnwrap(XiaoLanMediaFind.voiceSpots(rows, seconds: 3).first).y), 0.9, accuracy: 0.001)
        XCTAssertTrue(XiaoLanMediaFind.voiceSpots([p("•)5\"", 0.2, 0.1)], seconds: 3).isEmpty, "the older note is not the job's")
        XCTAssertEqual(XiaoLanMediaFind.voiceSpots(rows).count, 2)
        XCTAssertEqual(XiaoLanMediaFind.noteSeconds("[语音] 1）3%"), 3)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 800), format: format).image { ctx in
            UIColor(white: 237 / 255, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 800))
            UIColor.systemBlue.setFill()
            ctx.fill(CGRect(x: 100, y: 300, width: 220, height: 200))  // a picture in the middle
            UIColor.systemTeal.setFill()
            ctx.fill(CGRect(x: 340, y: 300, width: 50, height: 50))  // my avatar by it
        }
        let px = try XCTUnwrap(image.jpegData(compressionQuality: 0.9).flatMap { WatchOCR.Pixels($0) })
        let spot = try XCTUnwrap(XiaoLanMediaFind.blankSpot([p("早", 0.5, 0.05)], px: px))
        XCTAssertTrue(XiaoLanMediaFind.bareGrey(px, Double(spot.x), Double(spot.y)))
        XCTAssertFalse(XiaoLanMediaFind.bareGrey(px, 0.9, 0.39), "my avatar")
        XCTAssertFalse(XiaoLanMediaFind.bareGrey(px, 0.5, 0.5), "the picture")
    }

    /// 204 (Echo 204 11-29 15:07): one PDF card the same line as it comes in and once it has come; words naming a file
    /// stay words.
    func testFileCardLineTheSameAsItComes() {
        let F = XiaoLanMediaFind.self
        XCTAssertEqual(F.fileCardLine("神撩术（简单版）.pdfPDF2MB对方上传中"), "神撩术（简单版）.pdf")
        XCTAssertEqual(F.fileCardLine("神撩术（简单版）.pdf2MB未下载"), "神撩术（简单版）.pdf")
        XCTAssertEqual(F.fileCardLine("6原生家庭创伤治愈.docx 12KB未下载"), "6原生家庭创伤治愈.docx")
        // 208: a folded share with no address known by its words, however its fold is read
        let k1 = F.foldKey("8.99复制打开抖音，看看【静子的作品】现在多"), k2 = F.foldKey("8.99复制打开抖音，看看【静静子的作品】现在.更乡")
        let k3 = F.foldKey("8.99复制打开抖音，看看【静静子的作品】现在.更多")
        XCTAssertNotNil(k1)
        XCTAssertTrue(F.sameLink(k1!, k2!) && F.sameLink(k2!, k3!))
        XCTAssertFalse(F.sameLink(k1!, F.foldKey("3.00复制打开抖音，看看【李富饶求关注作品】冬天了送条红围脖")!))
        // 208: a size misread, and a name wrapped over two lines
        XCTAssertEqual(F.fileCardLine("全新樱花树热水器(1).doc172Vロ土下歩"), "全新樱花树热水器(1).doc")
        XCTAssertEqual(F.fileCardLine("全新樱花树热水器(1).doc173KB未下载"), "全新樱花树热水器(1).doc")
        XCTAssertTrue(F.fileSizeLine("172Vロ土下歩"))
        // 198's misreading of the same line: its icon and size as capitals, 「未下载」 as 「土下キ」
        XCTAssertTrue(F.fileSizeLine("O1VD土下キ"))
        XCTAssertEqual(F.fileCardLine("账户交易明细（1）.xIsO1VD土下キ"), "账户交易明细（1）.xIs")
        XCTAssertFalse(F.fileSizeLine("2026年就要来了"))
        XCTAssertFalse(F.fileSizeLine("12点见"))
        XCTAssertNil(F.fileCardLine("看看a.pdf"), "no size or state: someone's words")
        XCTAssertNil(F.fileCardLine("【模拟服务器】收到：6原生家庭创伤治愈.docx13K"))
    }

    /// 204 (user 11-29: 「往下滑著看」): screens of a page joined by the lines they share, a line cut at the window's foot
    /// read whole on the next.
    func testScrollJoin() {
        let F = XiaoLanMediaFind.self
        let one = ["神撩术", "（初级版）", "第一章把妹片段", "第二章把妹心"]
        let two = ["第一章把妹片段", "第二章把妹心得", "第三章 结语", "全书完"]
        XCTAssertEqual(F.scrollJoin(one, two), ["神撩术", "（初级版）", "第一章把妹片段", "第二章把妹心得", "第三章 结语", "全书完"])
        XCTAssertEqual(F.scrollJoin(["甲乙丙丁戊"], ["子丑寅卯辰"]), ["甲乙丙丁戊", "子丑寅卯辰"], "nothing shared: all follow")
    }

    /// 205 (Echo 204 11-29 14:26: 「测试群204」 typed, 「测试群20」 in the field and saved): a field read cut short at its end
    /// is told; a glyph misread, a wrapped text, a text too short are not. WeCom's picker: an item's icon over its name.
    func testTypedShortAndPickerIcon() {
        func p(_ t: String, _ x: Double, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.05, y: y - 0.01, width: 0.1, height: 0.02))]
        }
        XCTAssertEqual(XiaoLanGroups.typedShort([p("修改群聊名称", 0.5, 0.12), p("测试群20", 0.3, 0.25)], "测试群204"), "测试群20")
        XCTAssertNil(XiaoLanGroups.typedShort([p("测试群204）", 0.3, 0.25)], "测试群204"), "whole (its ⊗ read as a mark)")
        XCTAssertNil(XiaoLanGroups.typedShort([p("测试群2O4", 0.3, 0.25)], "测试群204"), "a glyph misread is no cut")
        XCTAssertNil(XiaoLanGroups.typedShort([p("今天下午三点开会请大家准时参", 0.5, 0.2), p("加", 0.1, 0.23)], "今天下午三点开会请大家准时参加"),
                     "its last character on a line of its own: wrapped")
        XCTAssertNil(XiaoLanGroups.typedShort([p("好", 0.3, 0.25)], "好的"), "too short to tell")
        XCTAssertEqual(Double(XiaoLanGroups.pickerIcon(CGPoint(x: 0.18, y: 0.611)).y), 0.551, accuracy: 0.001)
    }

    /// 205 (Echo 204 11-29 14:39): a 公众号 card with a pale picture is told by its ink — a black title over grey lines;
    /// the same words all in black are someone's message.
    func testPaleCardByItsInk() {
        let card: [(text: String, height: Double)] = [("10句含金量贼高的提示词：", 0.018), ("把Agent从执行者变成…", 0.018), ("10句含金量贼高的提", 0.014),
                                                      ("示词：把Agent从执行", 0.014), ("者变成能顶回去的同…", 0.014), ("布焦绿的人生指南", 0.013)]
        XCTAssertEqual(XiaoLanMediaFind.cardLine(card, spanHeight: 0.16, quoted: false, inks: [0, 0, 1, 1, 1, 1]),
                       "[链接] 10句含金量贼高的提示词：把Agent从执行者变成…")
        XCTAssertNil(XiaoLanMediaFind.cardLine(card, spanHeight: 0.16, quoted: false, inks: [0, 0, 0, 0, 0, 0]), "all black: words")
        XCTAssertNil(XiaoLanMediaFind.cardLine(card, spanHeight: 0.16, quoted: false, inks: [0, 0, 1, 2, 2, 2]), "one grey line is no card")
        XCTAssertNil(XiaoLanMediaFind.cardLine(card, spanHeight: 0.16, quoted: true, inks: [0, 0, 1, 1, 1, 1]), "a quote box")
    }

    /// 205: two screens joined by a line read a character apart; lines of unlike lengths are not the same line.
    func testScrollJoinNearlyAlike() {
        let one = ["第一段的内容到这里结束了，下面是第二段的开头部分", "第二段的内容也到这里结束了"]
        let two = ["第一段的内容到这里结束了，下面是第二段的开头部分", "第二段的内容也到这里结柬了", "第三段是新的一屏才看到的"]
        XCTAssertEqual(XiaoLanMediaFind.scrollJoin(one, two).count, 3)
        XCTAssertEqual(XiaoLanMediaFind.scrollJoin(one, two).last, "第三段是新的一屏才看到的")
    }

    /// 205 (user 11-29: 「除了左滑出刪除不變，翻頁也要用貝塞爾曲綫」): the ＋ panel's drag — 0.29 of the screen sideways — is
    /// the curve every move is made of: it bows off its line, ten times and each time, and goes about as far as asked.
    func testPanelDragIsACurve() throws {
        for _ in 0..<10 {
            let stroke = try XCTUnwrap(PadCurve.stroke(from: (x: 5000, y: 5400), by: (x: -1700, y: 0), span: (w: 5854, h: 7626)))
            let v = stroke.split(separator: " ").dropFirst().compactMap { Int($0) }
            XCTAssertGreaterThanOrEqual(v.count, 16, "eight pieces or more")
            var x = 0, y = 0, bow = 0
            for i in stride(from: 0, to: v.count - 1, by: 2) {
                x += v[i]
                y += v[i + 1]
                bow = max(bow, abs(y))
            }
            XCTAssertGreaterThanOrEqual(bow, 60, "no straight line: \(stroke)")
            XCTAssertEqual(Double(x), -1700, accuracy: 300)
        }
    }

    /// 205 (user 11-29: 「起點隨機…長度隨機」): a drag sets off from another spot each time, as long as asked give or
    /// take a twelfth, straight up and down staying so, inside the window.
    func testDragEndsVary() {
        var starts = Set<String>()
        for _ in 0..<40 {
            let e = XiaoLanPanes.dragEnds(CGPoint(x: 0.5, y: 0.75), CGPoint(x: 0.5, y: 0.3))
            XCTAssertEqual(Double(e.a.x), 0.5, accuracy: 0.0601)
            XCTAssertEqual(Double(e.a.y), 0.75, accuracy: 0.0301)
            XCTAssertEqual(Double(e.b.x), Double(e.a.x), accuracy: 0.0001, "up and down stays up and down")
            XCTAssertEqual(Double(e.a.y - e.b.y), 0.45, accuracy: 0.45 * 0.0801)
            for p in [e.a, e.b] { XCTAssertTrue((0.08...0.92).contains(Double(p.x)) && (0.12...0.9).contains(Double(p.y))) }
            starts.insert(String(format: "%.3f,%.3f", Double(e.a.x), Double(e.a.y)))
        }
        XCTAssertGreaterThan(starts.count, 30, "never the one spot")
        let fixed = XiaoLanPanes.dragEnds(CGPoint(x: 0.85, y: 0.5), CGPoint(x: 0.15, y: 0.5), random: { $0.upperBound })
        XCTAssertEqual(Double(fixed.a.x), 0.91, accuracy: 0.0001)
        XCTAssertEqual(Double(fixed.b.x), 0.154, accuracy: 0.0001, "0.91 − 0.7 × 1.08")
    }

    /// 208 (Echo 207 11-29: a long article read by drags at the estimate alone, the pointer drifting to the screen's
    /// edge and a window made smaller): an iPad drag inside the screen starts only where the pointer is seen.
    func testSeenBeforeDrag() {
        XCTAssertTrue(Pointer.seenBeforeDrag(CGPoint(x: 0.3, y: 0.6), drawing: false, quick: false, pad: true))
        XCTAssertFalse(Pointer.seenBeforeDrag(CGPoint(x: 0.98, y: 0.5), drawing: false, quick: false, pad: true), "an edge gesture")
        XCTAssertFalse(Pointer.seenBeforeDrag(CGPoint(x: 0.5, y: 0.99), drawing: false, quick: false, pad: true), "home")
        XCTAssertFalse(Pointer.seenBeforeDrag(CGPoint(x: 0.3, y: 0.6), drawing: true, quick: false, pad: true), "a drawing")
        XCTAssertFalse(Pointer.seenBeforeDrag(CGPoint(x: 0.3, y: 0.6), drawing: false, quick: true, pad: true), "the quick flick")
        XCTAssertFalse(Pointer.seenBeforeDrag(CGPoint(x: 0.3, y: 0.6), drawing: false, quick: false, pad: false), "the phone")
        // 209: a line of text is aimed at as any spot is (every iPad click corrected in Pointer.padAim)
        let aimed = XiaoLanPanes.onText(CGPoint(x: 0.5, y: 0.5), in: CGRect(x: 0, y: 0, width: 0.49, height: 0.9))
        XCTAssertEqual(Double(aimed.y), 0.5, accuracy: 0.0001)
        // 209: an iPad click aimed over and left of its spot by the offset measured; kept off the edges; the phone's not
        let a = Pointer.padAim(0.5, 0.5, pad: true, on: true)
        XCTAssertEqual(a.0, 0.4885, accuracy: 0.0001)
        XCTAssertEqual(a.1, 0.4925, accuracy: 0.0001)
        let corner = Pointer.padAim(0.025, 0.021, pad: true, on: true)
        XCTAssertEqual(corner.0, 0.02, accuracy: 0.0001)
        XCTAssertEqual(corner.1, 0.048, accuracy: 0.0001, "211: never over 0.048, where the pointer is seen")
        XCTAssertEqual(Pointer.padAim(0.950, 0.044, pad: true, on: true).1, 0.048, accuracy: 0.0001, "a title bar's •••")
        XCTAssertEqual(Pointer.padAim(0.531, 0.060, pad: true, on: true).1, 0.0525, accuracy: 0.0001)
        XCTAssertEqual(Pointer.padAim(0.5, 0.5, pad: false, on: true).0, 0.5, accuracy: 0.0001)
        XCTAssertEqual(Pointer.padAim(0.5, 0.5, pad: true, on: false).1, 0.5, accuracy: 0.0001)
    }

    /// 208: WeCom refusing a page's jump; a page still loading; WeChat's dialog to go on.
    func testJumpRefusedLoadingAndDialog() {
        func rows(_ ts: [String]) -> [[CandidatePicker.Piece]] {
            ts.enumerated().map { i, t in [CandidatePicker.Piece(text: t, box: CGRect(x: 0.1, y: 0.2 + Double(i) * 0.04, width: 0.6, height: 0.02))] }
        }
        XCTAssertTrue(XiaoLanMediaFind.jumpRefused(rows(["不支持跳转外部应用", "该网页请求跳转到外部应用，不支持此操作"])))
        XCTAssertFalse(XiaoLanMediaFind.jumpRefused(rows(["打开抖音看精彩视频"])))
        XCTAssertTrue(XiaoLanMediaFind.pageStillLoading(rows(["在看", "问大圆"])), "hardly any words")
        XCTAssertTrue(XiaoLanMediaFind.pageStillLoading(rows(["正在加载…"] + (1...6).map { "第\($0)段：这是一段足够长的正文内容用来凑够字数" })))
        XCTAssertFalse(XiaoLanMediaFind.pageStillLoading(rows((1...6).map { "第\($0)段：这是一段足够长的正文内容用来凑够字数" })))
        XCTAssertTrue(XiaoLanMediaFind.goOnDialog(rows(["即将打开公众号“翔哥AI实", "战日记”的内容", "取消", "允许"])))
        XCTAssertFalse(XiaoLanMediaFind.goOnDialog(rows(["关于翔哥", "我是"])))
        // 209: a file's own page (its 预览 and 下载 in its lower part) is no picture's viewer
        let page = [[CandidatePicker.Piece(text: "全新行车记录仪.docx", box: CGRect(x: 0.2, y: 0.3, width: 0.5, height: 0.02))],
                    [CandidatePicker.Piece(text: "预览", box: CGRect(x: 0.2, y: 0.6, width: 0.1, height: 0.02)),
                     CandidatePicker.Piece(text: "下载", box: CGRect(x: 0.6, y: 0.6, width: 0.1, height: 0.02))]]
        XCTAssertTrue(XiaoLanMediaFind.filePage(page))
        XCTAssertFalse(XiaoLanMediaFind.filePage(rows(["14天内可以预览和下载"])), "the words in a sentence")
        XCTAssertFalse(XiaoLanMediaFind.goOnDialog(rows(["一张截图里的字", "取消", "别的字", "允许"])), "the two words anywhere in a picture")
        let sideBySide = [[CandidatePicker.Piece(text: "取消", box: CGRect(x: 0.2, y: 0.5, width: 0.08, height: 0.02)),
                           CandidatePicker.Piece(text: "允许", box: CGRect(x: 0.6, y: 0.5, width: 0.08, height: 0.02))]]
        XCTAssertTrue(XiaoLanMediaFind.goOnDialog(sideBySide))
        // 208: WeCom's 「引用」 read 「5用」 / 「51用」 in its menu's row is the item; a word ending so elsewhere is not
        func item(_ t: String, _ x: Double, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.03, y: y - 0.008, width: 0.06, height: 0.016))]
        }
        let menu = [item("转发", 0.117, 0.322), item("5用", 0.254, 0.323), item("导入全", 0.396, 0.322), item("多选", 0.808, 0.322), item("很好用", 0.3, 0.6)]
        XCTAssertEqual(Double(XiaoLanMediaFind.quoteItemLoose(menu, in: 0.30...0.35)?.x ?? 0), 0.254, accuracy: 0.001)
        XCTAssertNil(XiaoLanMediaFind.quoteItemLoose([item("转发", 0.117, 0.322), item("很好用", 0.3, 0.6)], in: 0.30...0.35))
    }

    /// 209 (Echo 208 11-29 20:59, WeChat, read off the iPad: the card's lines and its icon's 「W」, the W's light blue taken
    /// for a bubble of mine): one line, the card's name.
    func testAFileCardsIconLetterSplitsNothing() {
        func w(_ t: String, _ cx: Double, _ cy: Double, _ bw: Double, _ bh: Double, _ k: WatchOCR.Kind) -> WatchOCR.Piece {
            WatchOCR.Piece(text: t, box: CGRect(x: cx - bw / 2, y: cy - bh / 2, width: bw, height: bh), kind: k)
        }
        let card = [w("全新行车", 0.295, 0.328, 0.197, 0.023, .theirs), w("记录仪.docx", 0.330, 0.355, 0.269, 0.022, .theirs),
                    w("W", 0.700, 0.358, 0.055, 0.022, .mine), w("305KB未下载", 0.336, 0.381, 0.277, 0.018, .theirs)]
        let lines = WatchOCR.lines(card, title: "蓝海乐").lines
        XCTAssertEqual(lines.map(\.text), ["全新行车记录仪.docx"])
        XCTAssertTrue(XiaoLanMediaFind.fileIconLetters("W"))
        XCTAssertTrue(XiaoLanMediaFind.appShareLink("https://v.douyin.com/M5h32iiTJ9"))
        // 211: a card's 「.」 read 「-」; WeCom's chip with its arrow read as a character; a card's quote
        XCTAssertEqual(XiaoLanMediaFind.dotMisread("闲钱投资大管家-同业存…金（1）-paf202KB未下载"), "闲钱投资大管家-同业存…金（1）.paf202KB未下载")
        XCTAssertEqual(XiaoLanMediaFind.dotMisread("三个标准快速识别真假理财（1）-pdf222K"), "三个标准快速识别真假理财（1）.pdf222K")
        XCTAssertEqual(XiaoLanMediaFind.dotMisread("闲钱投资大管家-同业存"), "闲钱投资大管家-同业存", "a name's own dash")
        XCTAssertNotNil(XiaoLanMediaFind.fileName(XiaoLanMediaFind.dotMisread("三个标准快速识别真假理财（1）-pdf222K")))
        XCTAssertTrue(WatchOCR.newMessagesChip("会7条新消息"))
        XCTAssertTrue(WatchOCR.newMessagesChip("↓1条新消息"))
        XCTAssertFalse(WatchOCR.newMessagesChip("明天会有7条新消息吗"))
        XCTAssertEqual(XiaoLanMediaFind.cardQuoteTitle("♪不用敲一行代码！手把手教你用WorkBuddy…."), "不用敲一行代码！手把手教你用WorkBuddy….")
        XCTAssertEqual(XiaoLanMediaFind.quotedKind("♪不用敲一行代码！手把手教你用WorkBuddy…."), .link)
        XCTAssertNil(XiaoLanMediaFind.cardQuoteTitle("今天吃什么"))
        // 211: WeCom's 「关闭」 read joined to the file's name, clicked on its own two characters
        let joined = [[CandidatePicker.Piece(text: "关闭三个标准快速识别真假理财（1）.pdf", box: CGRect(x: 0.0475, y: 0.05, width: 0.774, height: 0.034))]]
        XCTAssertNil(XiaoLanMediaFind.button(joined, "关闭", bottom: 0.12))
        XCTAssertEqual(XiaoLanMediaFind.leadButton(joined, "关闭", bottom: 0.12).map { Double($0.x) } ?? -1,
                       0.0475 + 0.774 * (2.0 / 21.0) / 2, accuracy: 0.001)
        XCTAssertNil(XiaoLanMediaFind.leadButton([[CandidatePicker.Piece(text: "关闭", box: CGRect(x: 0.4, y: 0.5, width: 0.1, height: 0.03))]], "关闭", bottom: 0.12))
        // 211: WeChat's file page is no file's content
        XCTAssertTrue(XiaoLanMediaFind.filePageWords("PDF\n闲钱投资大管家-同业存单指数\n基金（1）.pdf\n文件大小：202KB\n预览\n下载\n14天内可以预览和下载"))
        XCTAssertFalse(XiaoLanMediaFind.filePageWords("基金名称\n南方中证同业存单AAA指数7天持有\n华富中证同业存单"))
        // 210: an article's foot (its green 「+关注」 where WeChat's chosen tab is) is no list's tab bar
        func foot(_ ts: [String]) -> [[CandidatePicker.Piece]] {
            ts.enumerated().map { i, t in [CandidatePicker.Piece(text: t, box: CGRect(x: 0.1 + Double(i) * 0.2, y: 0.97, width: 0.08, height: 0.015))] }
        }
        XCTAssertTrue(XiaoLanPanes.footWordsNoTabs(foot(["+关注", "96", "470"])))
        XCTAssertFalse(XiaoLanPanes.footWordsNoTabs(foot(["微信", "通讯录", "发现", "我"])))
        XCTAssertFalse(XiaoLanPanes.footWordsNoTabs([]), "a list whose tab bar was not read at all")
        XCTAssertFalse(XiaoLanPanes.footWordsNoTabs(foot(["徽信", "12", "99+"])), "a misread tab and its unread counts")
        XCTAssertFalse(XiaoLanMediaFind.appShareLink("https://mp.weixin.qq.com/s/abc"))
        // 210: a banner with no colon — Echo's own, a private chat's — known by its own 「现在」 at the window's top right
        let banner = [CandidatePicker.Piece(text: "去。请看一下这个聊天，需要的话", box: CGRect(x: 0.05, y: 0.02, width: 0.6, height: 0.02)),
                      CandidatePicker.Piece(text: "现在", box: CGRect(x: 0.86, y: 0.015, width: 0.06, height: 0.015))]
        XCTAssertTrue(WatchOCR.bannerShown(banner))
        XCTAssertFalse(WatchOCR.bannerShown([CandidatePicker.Piece(text: "现在", box: CGRect(x: 0.45, y: 0.3, width: 0.06, height: 0.015))]), "a chat's own time line")
        // 210: a sent file's card found whatever case its name was read in (WeCom read 「EChoTest218.docx」)
        let sent = [[CandidatePicker.Piece(text: "EChoTest218.docx", box: CGRect(x: 0.6, y: 0.5, width: 0.2, height: 0.02))]]
        XCTAssertNotNil(XiaoLanGroups.findFile(sent, "EchoTest218", band: 0.1...0.95))
        XCTAssertNil(XiaoLanGroups.find(sent, ["EchoTest218"], band: 0.1...0.95), "as before: by its letters' case")
        XCTAssertFalse(XiaoLanMediaFind.fileIconLetters("Wow"))
    }

    /// 209 (Echo 208 11-29 21:02–21:03): WeChat's quote of a picture — its writer alone, a thumbnail beside — is a
    /// picture's, clicked on the thumbnail; WeCom's writer joined to the question is taken off it, and its quote found over it.
    func testAPicturesQuoteAndAWriterJoinedToTheQuestion() throws {
        let F = XiaoLanMediaFind.self
        func p(_ t: String, _ x: Double, _ y: Double, _ w: Double = 0.3) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y, width: w, height: 0.02))]
        }
        // WeChat: the question, the grey box under it with the writer only
        let weChat = [p("1.53复制打开抖音，看看【江", 0.17, 0.6), p("这里面是什么", 0.17, 0.75, 0.2), p("蓝海乐：", 0.17, 0.8, 0.1)]
        let picture = try XCTUnwrap(F.quoteUnder(weChat, line: "这里面是什么", isBox: { $0.minY > 0.78 }))
        XCTAssertEqual(F.quotedKind(picture.text), .image)
        XCTAssertEqual(Double(picture.at.x), 0.30, accuracy: 0.001, "its thumbnail, right of the writer")
        // WeCom: 「蓝海乐：」 / the file / the question, the first two on the box
        XCTAssertEqual(F.questionAfterHead("蓝海乐： 这里面是什么"), "这里面是什么")
        XCTAssertNil(F.questionAfterHead("这里面是什么"))
        XCTAssertNil(F.questionAfterHead("https://v.douyin.com/x"))
        let weCom = [p("蓝海乐：", 0.17, 0.52, 0.1), p("全新樱花树热水器（1）.doc", 0.18, 0.55), p("这里面是什么", 0.17, 0.6, 0.2)]
        let isBox: (CGRect) -> Bool = { $0.minY < 0.57 }
        XCTAssertNil(F.quoteUnder(weCom, line: "蓝海乐： 这里面是什么", isBox: isBox), "as read, joined: not found")
        let doc = try XCTUnwrap(F.quoteUnder(weCom, line: "这里面是什么", isBox: isBox))
        XCTAssertEqual(F.quotedKind(doc.text), .file)
        // 211 (Echo 210 11-30 01:00, WeCom): 「蓝海乐：」 on the box, the picture's thumbnail under it, the question 0.087 under
        // the name — a picture's quote, its thumbnail clicked; only for WeCom's
        let wkPicture = [p("1.53复制打开抖音，看看【江", 0.17, 0.55), p("蓝海乐：", 0.205, 0.728, 0.12), p("这是什么东西", 0.18, 0.815, 0.25)]
        let onBox: (CGRect) -> Bool = { $0.minY > 0.7 && $0.minY < 0.75 }
        let pic = try XCTUnwrap(F.quoteUnder(wkPicture, line: "这是什么东西", pictureHead: true, isBox: onBox))
        XCTAssertEqual(F.quotedKind(pic.text), .image)
        XCTAssertEqual(Double(pic.at.x), 0.245, accuracy: 0.001)
        XCTAssertEqual(Double(pic.at.y), 0.7815, accuracy: 0.001, "between the name and the question")
        XCTAssertNil(F.quoteUnder(wkPicture, line: "这是什么东西", isBox: onBox), "WeChat's: no picture over its line")
        XCTAssertNil(F.quoteUnder([p("蓝海乐：在吗", 0.205, 0.728, 0.12), p("这是什么东西", 0.18, 0.815, 0.25)], line: "这是什么东西",
                                  pictureHead: true, isBox: onBox), "a name with words after it, that far over: no quote")
        XCTAssertNil(F.quoteUnder([p("蓝海乐：", 0.205, 0.65, 0.12), p("这是什么东西", 0.18, 0.815, 0.25)], line: "这是什么东西",
                                  pictureHead: true, isBox: { $0.minY < 0.7 }), "too far over")
        // the quoted picture, brought to the chat's middle, the one nearest it
        let blocks = [CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.12), CGRect(x: 0.1, y: 0.4, width: 0.3, height: 0.15),
                      CGRect(x: 0.1, y: 0.7, width: 0.3, height: 0.1)]
        XCTAssertEqual(F.nearest(blocks, y: 0.48), blocks[1])
        XCTAssertNil(F.nearest([], y: 0.48))
        // 211: a note found by its own 「转文字」 when its length is not read; a converted note (no button) is none
        func r1(_ t: String, _ x: Double, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.03, y: y - 0.01, width: 0.06, height: 0.02))]
        }
        let notes = [r1("小）2", 0.263, 0.6), r1("转文字", 0.506, 0.6)]
        XCTAssertTrue(F.voiceSpots(notes, seconds: 2).isEmpty, "its 「\"」 not read")
        let byButton = try XCTUnwrap(F.voiceByButton(notes, rank: 0))
        XCTAssertEqual(Double(byButton.x), 0.26, accuracy: 0.001)
        XCTAssertEqual(Double(byButton.y), 0.6, accuracy: 0.001)
        XCTAssertNil(F.voiceByButton([r1("小）2\"", 0.263, 0.6), r1("哈嘍哈嘍。", 0.3, 0.65)], rank: 0))
    }

    /// 208 (Echo 208 11-29 20:43, WeCom: the album's photo opened whole by a missed ring; the owner: 「直接點右下角的發送」):
    /// the photo's own page told from the album by its foot, and its look taken off the viewer's dark.
    func testThePhotoOpenedWholeAndItsLook() throws {
        func p(_ t: String, _ x: Double, _ y: Double) -> [CandidatePicker.Piece] {
            [CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.04, y: y - 0.01, width: 0.08, height: 0.02))]
        }
        let opened = [p("Echo198测试图片218", 0.47, 0.5), p("原图", 0.1, 0.98), p("标注", 0.5, 0.98), p("发送", 0.88, 0.98)]
        XCTAssertEqual(Double(XiaoLanGroups.photoPreviewSend(opened)?.x ?? 0), 0.88, accuracy: 0.001)
        let album = [p("最近项目", 0.5, 0.05), p("预览", 0.1, 0.98), p("原图", 0.5, 0.98), p("发送", 0.88, 0.98)]
        XCTAssertNil(XiaoLanGroups.photoPreviewSend(album), "the album's own foot (预览 there)")
        XCTAssertTrue(XiaoLanGroups.photoAlbum(album))
        XCTAssertFalse(XiaoLanGroups.photoAlbum(opened))

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        func viewer(_ colour: UIColor) -> UIImage {
            UIGraphicsImageRenderer(size: CGSize(width: 480, height: 1100), format: format).image { ctx in
                UIColor.black.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 480, height: 1100))
                colour.setFill(); ctx.fill(CGRect(x: 0, y: 400, width: 480, height: 320))  // a wide photo across the window
            }
        }
        let blue = try XCTUnwrap(viewer(.systemBlue).jpegData(compressionQuality: 0.9).flatMap { WatchOCR.Pixels($0) })
        let red = try XCTUnwrap(viewer(.systemRed).jpegData(compressionQuality: 0.9).flatMap { WatchOCR.Pixels($0) })
        let look = try XCTUnwrap(XiaoLanMediaFind.previewLook(blue))
        let whole = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 300), format: format).image { ctx in
            UIColor.systemBlue.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 300, height: 300))
        }
        let saved = XiaoLanMediaFind.squareLook(try XCTUnwrap(whole.pngData().flatMap { WatchOCR.Pixels($0) }), in: CGRect(x: 0, y: 0, width: 1, height: 1))
        XCTAssertLessThanOrEqual(XiaoLanMediaFind.lookGap(look, saved), XiaoLanMediaFind.lookSame)
        XCTAssertGreaterThan(XiaoLanMediaFind.lookGap(try XCTUnwrap(XiaoLanMediaFind.previewLook(red)), saved), XiaoLanMediaFind.lookSame)
        let black = UIGraphicsImageRenderer(size: CGSize(width: 480, height: 1100), format: format).image { ctx in
            UIColor.black.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 480, height: 1100))
        }
        XCTAssertNil(XiaoLanMediaFind.previewLook(try XCTUnwrap(black.jpegData(compressionQuality: 0.9).flatMap { WatchOCR.Pixels($0) })), "no picture")
    }

    /// 208 (Echo 207 11-29 17:49, WeChat: a phone's screenshot with a grey top found 0.1 inside it, too narrow, and a card
    /// clicked for it): a block's edges across two rows; chat-sized words over a quarter of a block, and it is no picture.
    func testBlockEdgesAndWordsNoPicture() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 800), format: format).image { ctx in
            UIColor(white: 237 / 255, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 800))
            UIColor.systemTeal.setFill()
            ctx.fill(CGRect(x: 6, y: 200, width: 44, height: 40))  // their avatar
            UIColor.systemBlue.setFill()
            ctx.fill(CGRect(x: 70, y: 200, width: 180, height: 200))  // the picture
            UIColor(white: 237 / 255, alpha: 1).setFill()
            ctx.fill(CGRect(x: 70, y: 200, width: 60, height: 18))  // its top-left as grey as the chat
        }
        let px = try XCTUnwrap(image.jpegData(compressionQuality: 0.9).flatMap { WatchOCR.Pixels($0) })
        let r = try XCTUnwrap(XiaoLanMediaFind.block(px, from: 0.25, bottom: 0.93))
        XCTAssertEqual(Double(r.minX), 0.175, accuracy: 0.011, "its left edge, not 0.325 inside it")
        XCTAssertGreaterThan(Double(r.width), 0.4)
        XCTAssertTrue(XiaoLanMediaFind.isPicture(px, r, pieces: []))
        func lines(_ kind: WatchOCR.Kind, x: Double, w: Double) -> [WatchOCR.Piece] {
            (0..<4).map { i in WatchOCR.Piece(text: "他只用了Codex4个多月", box: CGRect(x: x, y: 0.27 + Double(i) * 0.04, width: w, height: 0.022), kind: kind) }
        }
        XCTAssertTrue(XiaoLanMediaFind.isPicture(px, r, pieces: lines(.other, x: 0.2, w: 0.3)), "a poster's big letters sit on its picture")
        XCTAssertFalse(XiaoLanMediaFind.isPicture(px, r, pieces: lines(.theirs, x: 0.2, w: 0.3)), "a card's words, on its white")
        // a strip cut down a card by a row through its title: the lines reach into it, their middles (0.47) outside it
        let strip = CGRect(x: 0.175, y: 0.25, width: 0.125, height: 0.25)
        XCTAssertGreaterThan(XiaoLanMediaFind.chatWordsShare(lines(.theirs, x: 0.195, w: 0.55), in: strip), 0.3)
        XCTAssertFalse(XiaoLanMediaFind.isPicture(px, strip, pieces: lines(.theirs, x: 0.195, w: 0.55)))
        XCTAssertFalse(XiaoLanMediaFind.isPicture(px, strip, pieces: lines(.theirs, x: 0.195, w: 0.55), lenient: true), "a card leniently too")
        // a video's thumbnail (its length on it) is a picture block, and none an image's job may open
        let length = WatchOCR.Piece(text: "0:06", box: CGRect(x: 0.55, y: 0.45, width: 0.06, height: 0.012), kind: .other)
        XCTAssertEqual(XiaoLanMediaFind.pictureBlocks(px, pieces: [length], top: 0.09, bottom: 0.93).count, 1)
        XCTAssertTrue(XiaoLanMediaFind.photoBlocks(px, pieces: [length], top: 0.09, bottom: 0.93).isEmpty)
        XCTAssertEqual(XiaoLanMediaFind.photoBlocks(px, pieces: [], top: 0.09, bottom: 0.93).count, 1)
    }
}
