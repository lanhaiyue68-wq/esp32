import XCTest
import UIKit
@testable import IPhoneAgent

/// 242: what Echo 241 got wrong on the iPad, 12-10, and the owner's own lines by hand.
/// - echo241-wecom-long-bubble-assistive: WeCom's window (企微测试群) at 05:26:27, 辅助触控's grey button over the right
///   end of 【阴影测试长3】's white bubble — taken for a card's picture (the group owner's name in the subtitle painted over);
/// - echo241-wechat-miniprogram-halfsheet: WeChat's window at 05:55, a mini-program (an advertisement) open as a sheet
///   over a private chat, its ⊙ at the sheet's top right.
@MainActor final class Build242Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    private func drawn(_ size: CGSize, _ draw: (CGContext) -> Void) throws -> WatchOCR.Pixels {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            draw(ctx.cgContext)
        }
        return try XCTUnwrap(image.jpegData(compressionQuality: 0.9).flatMap { WatchOCR.Pixels($0) })
    }

    // MARK: 辅助触控's button over a bubble is no card's picture

    func testAssistiveTouchOverALongBubbleIsNoPicture() throws {
        let px = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo241-wecom-long-bubble-assistive")))
        // 长3's bubble, the button over its right end; 长4's, clear of it (both read as words before 242 too: 长4)
        XCTAssertFalse(XiaoLanMediaFind.pictureBlock(px, in: (370.0 / 1280)...(570.0 / 1280), from: 0.15), "长3 under the button")
        XCTAssertFalse(XiaoLanMediaFind.pictureBlock(px, in: (705.0 / 1280)...(905.0 / 1280), from: 0.15), "长4")
    }

    func testARunToTheWindowsEdgeIsNoPictureButACardsIs() throws {
        let size = CGSize(width: 400, height: 800)
        let span = 0.30...0.42
        let edge = try drawn(size) { c in
            c.setFillColor(UIColor(white: 0.55, alpha: 1).cgColor)
            c.fill(CGRect(x: 328, y: 250, width: 72, height: 60))  // 0.82 to the window's right edge
        }
        XCTAssertFalse(XiaoLanMediaFind.pictureBlock(edge, in: span, from: 0.2))
        let card = try drawn(size) { c in
            c.setFillColor(UIColor(white: 0.15, alpha: 1).cgColor)
            c.fill(CGRect(x: 268, y: 250, width: 52, height: 60))  // 0.67–0.80, white after it
        }
        XCTAssertTrue(XiaoLanMediaFind.pictureBlock(card, in: span, from: 0.2))
        let both = try drawn(size) { c in
            c.setFillColor(UIColor(white: 0.15, alpha: 1).cgColor)
            c.fill(CGRect(x: 268, y: 250, width: 52, height: 60))
            c.setFillColor(UIColor(white: 0.55, alpha: 1).cgColor)
            c.fill(CGRect(x: 340, y: 250, width: 60, height: 60))
        }
        XCTAssertTrue(XiaoLanMediaFind.pictureBlock(both, in: span, from: 0.2), "a card's picture with the button beside it")
    }

    // MARK: a long line read again a little differently

    private func line(_ text: String, mine: Bool = false, sender: String = "蓝") -> WatchReport.Line {
        WatchReport.Line(sender: mine ? "" : sender, text: text, mine: mine)
    }

    func testALongLineReadAgainALittleDifferentlyIsTheSame() {
        let first = "【阴影测试长2】这是一条比较长的测试消息，用来看小蓝在企微那边被微信窗口的阴影压着时，能不能把字读成文字而不是图片"
        let again = "【阴影测试长2】这是一条比较长的测试消息，用来看小蓝在企微那边被微信窗口的阴影压看时，能不能把字读成文字而不是图片："
        let history = [line("【阴影测试短1】收到请忽略"), line(first)]
        let window = [line("【阴影测试短1】收到请忽略"), line(again), line("【阴影测试短2】收到请忽略")]
        XCTAssertNil(XiaoLanBatch.readEnd(window, history: history), "as before: only as it was read")
        XCTAssertEqual(XiaoLanBatch.readEnd(window, history: history, readAgain: true), 2)
        let pick = XiaoLanBatch.pick(window, history: history, opened: .live, justRead: true)
        XCTAssertEqual(pick.lines.map(\.text), ["【阴影测试短2】收到请忽略"])
    }

    func testNumberedOrShortLinesAreNeverTakenForEachOther() {
        let two = line("【阴影测试长2】这是一条比较长的测试消息，用来看小蓝在企微那边")
        let three = line("【阴影测试长3】这是一条比较长的测试消息，用来看小蓝在企微那边")
        XCTAssertFalse(XiaoLanBatch.readAlike(two, three))
        XCTAssertFalse(XiaoLanBatch.readAlike(line("收到请忽略"), line("收到请忽咯")))
        XCTAssertFalse(XiaoLanBatch.readAlike(line("这是一条比较长的测试消息用来看小蓝"), line("这是一条比较长的测试消息用来看小蓝", mine: true)))
        XCTAssertTrue(XiaoLanBatch.readAlike(line("这是一条比较长的测试消息用来看小蓝"), line("这是一条比较长的测试消息用来看小篮")))
        // 一 read as a dash is one character read another way, not a number
        XCTAssertTrue(XiaoLanBatch.readAlike(line("一二三四五六七八九十，甲乙丙丁戊己庚辛壬癸"), line("—二三四五六七八九十，甲乙丙丁戊己庚辛壬癸")))
    }

    // MARK: the owner's own lines by hand

    private let friend = "测试好友甲"

    private func sent(_ text: String, _ at: Double, app: XiaoLanOrders.App = .wechat, chat: String? = nil) -> XiaoLanSelf.Sent {
        XiaoLanSelf.Sent(app: app, chat: chat ?? friend, text: text, at: at)
    }

    private func byHand(_ text: String, typed: [XiaoLanSelf.Sent] = [], other: [XiaoLanSelf.Sent] = [], theirs: [String] = [],
                        now: Double = 1000) -> Bool {
        XiaoLanSelf.handTyped(text, chat: friend, app: .wechat, typed: typed, otherOrders: other, theirs: theirs, now: now)
    }

    func testWhat小藍TypedIsNotTheOwners() {
        let typed = [sent("好的，我晚点回你", 900), sent("嗯", 950)]
        XCTAssertFalse(byHand("好的，我晚点回你", typed: typed))
        XCTAssertFalse(byHand("好的,我晚点回你", typed: typed), "punctuation read another way")
        XCTAssertFalse(byHand("好旳，我晚点回你", typed: typed), "a character read another way")
        XCTAssertFalse(byHand("嗯", typed: typed))
    }

    func testALineOfMineNotTypedBy小藍IsTheOwners() {
        let typed = [sent("好的，我晚点回你", 900)]
        XCTAssertTrue(byHand("今晚七点老地方见", typed: typed))
        XCTAssertTrue(byHand("好", typed: typed))
        XCTAssertTrue(byHand("好的，我晚点回你", typed: [sent("好的，我晚点回你", 900, app: .wework)]), "typed in the other app")
        XCTAssertTrue(byHand("好的，我晚点回你", typed: [sent("好的，我晚点回你", 900, chat: "周末爬山群")]), "typed to someone else (a name one character off is the same chat: OCR)")
        XCTAssertTrue(byHand("好的，我晚点回你", typed: [sent("好的，我晚点回你", 1000 - XiaoLanSelf.typedWindow - 1)]), "typed long ago")
    }

    func testNoWordsTheirWordsOrAnotherOrderAreNotTheOwners() {
        XCTAssertFalse(byHand("[图片]"))
        XCTAssertFalse(byHand("[文件] 报价单.pdf"))
        XCTAssertFalse(byHand("明天几点开会", theirs: ["明天几点开会"]), "their quote under my line")
        XCTAssertFalse(byHand("主人：明天几点开会", theirs: ["明天几点开会"]))
        XCTAssertFalse(byHand("这个你看一下", other: [sent("", 900)]), "a forward 100 s ago")
        XCTAssertTrue(byHand("这个你看一下", other: [sent("", 700)]), "a forward 300 s ago")
    }

    func testTheOwnersLineGoesToTheKernelAsTheOwners() {
        var dm = ReadMessage(chat: friend, group: false, sender: "me", text: "今晚七点老地方见")
        dm.ownerManual = true
        dm.preceding = ["\(friend): 今晚有空吗"]
        let b = ChatToolLink.qaBody(dm)
        XCTAssertEqual(b["receivedName"] as? String, friend, "the kernel's chat with that person")
        XCTAssertEqual(b["isOwnerManual"] as? String, "1")
        XCTAssertEqual(b["preceding"] as? [String], ["\(friend): 今晚有空吗"])
        XCTAssertNil(b["ownerHere"])
        var group = ReadMessage(chat: "测试群", group: true, sender: "me", text: "这个方案我晚点细看")
        group.ownerManual = true
        XCTAssertEqual(ChatToolLink.qaBody(group)["receivedName"] as? String, "我")
        XCTAssertNil(ChatToolLink.qaBody(group)["preceding"])
        var theirs = ReadMessage(chat: "测试群", group: true, sender: "路人丙", text: "大家觉得呢")
        theirs.ownerHere = true
        XCTAssertEqual(ChatToolLink.qaBody(theirs)["ownerHere"] as? String, "1")
        XCTAssertEqual(ChatToolLink.qaBody(theirs)["receivedName"] as? String, "路人丙")
        let plain = ChatToolLink.qaBody(ReadMessage(chat: "测试群", group: true, sender: "路人丙", text: "大家觉得呢"))
        XCTAssertNil(plain["isOwnerManual"])
        XCTAssertNil(plain["ownerHere"])
        XCTAssertTrue(JSONSerialization.isValidJSONObject(b))
    }

    // MARK: WeChat's words for a voice note of mine are mine

    /// Echo 241 on the iPad, 12-10 15:13, a private chat (the geometry measured on that window, 454 wide): the owner's
    /// 6" voice note, sent by hand, its words in a white box under it — no avatar beside them — read as the friend's line
    /// and answered. Drawn here without the words: the owner's avatar right, the green note, the white box under it; then
    /// a friend's bubble with an avatar left, and a friend's voice note with its words.
    func testTheWordsUnderAVoiceNoteOfMineAreMine() throws {
        let W = 454.0, H = 1280.0
        func r(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> CGRect {
            CGRect(x: x0 / W, y: y0 / H, width: (x1 - x0) / W, height: (y1 - y0) / H)
        }
        let px = try drawn(CGSize(width: W, height: H)) { c in
            func fill(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ v: (CGFloat, CGFloat, CGFloat)) {
                c.setFillColor(red: v.0 / 255, green: v.1 / 255, blue: v.2 / 255, alpha: 1)
                c.fill(CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
            }
            fill(0, 0, W, H, (237, 237, 237))
            fill(388, 172, 438, 222, (60, 160, 80))      // the owner's avatar
            fill(232, 170, 372, 223, (149, 230, 109))    // his 6" voice note
            fill(70, 228, 372, 341, (255, 255, 255))     // WeChat's words for it, no avatar beside
            fill(15, 538, 65, 590, (210, 80, 40))        // the friend's avatar
            fill(82, 538, 393, 627, (255, 255, 255))     // the friend's bubble
            fill(15, 700, 65, 750, (210, 80, 40))        // the friend's avatar again
            fill(82, 700, 200, 750, (255, 255, 255))     // the friend's voice note
            fill(82, 756, 380, 800, (255, 255, 255))     // its words
        }
        let pieces: [WatchOCR.Piece] = [
            .init(text: "[语音] 6\"", box: r(300, 187, 322, 208), kind: .mine),
            .init(text: "我的语音转出来的第一行字", box: r(85, 243, 357, 262), kind: .theirs),
            .init(text: "我的语音转出来的第二行字", box: r(85, 273, 357, 292), kind: .theirs),
            .init(text: "第三行", box: r(85, 305, 200, 324), kind: .theirs),
            .init(text: "朋友打的第一行字", box: r(97, 553, 375, 572), kind: .theirs),
            .init(text: "朋友打的第二行", box: r(97, 585, 300, 604), kind: .theirs),
            .init(text: "[语音] 4\"", box: r(150, 715, 170, 735), kind: .theirs),
            .init(text: "朋友的语音转出来的字", box: r(97, 768, 360, 787), kind: .theirs),
        ]
        let kinds = WatchOCR.bySide(pieces, px).map { ($0.text, $0.kind) }
        func kind(_ t: String) -> WatchOCR.Kind? { kinds.first { $0.0 == t }?.1 }
        XCTAssertEqual(kind("我的语音转出来的第一行字"), .mine, "\(kinds)")
        XCTAssertEqual(kind("我的语音转出来的第二行字"), .mine)
        XCTAssertEqual(kind("第三行"), .mine)
        XCTAssertEqual(kind("朋友打的第一行字"), .theirs, "an avatar beside it")
        XCTAssertEqual(kind("朋友打的第二行"), .theirs)
        XCTAssertEqual(kind("朋友的语音转出来的字"), .theirs, "under a voice note of theirs")
    }

    func testAVoiceNoteOfMineNot小藍sIsTheOwnersByHand() {
        XCTAssertTrue(byHand("[语音] 6\""), "小藍 never sends a voice note")
        XCTAssertFalse(byHand("[图片]"), "a picture may be a forward of 小藍's")
        XCTAssertFalse(byHand("[语音] 6\"", other: [sent("[文件] 报价单.pdf", 950)]), "an order of another kind just carried out here")
    }

    // MARK: 243 a line asked while the server restarts is asked again, not lost

    func testALineAskedWhileTheServerRestartsIsAskedAgain() {
        XCTAssertTrue(ChatToolLink.serverRestarting(502))
        XCTAssertTrue(ChatToolLink.serverRestarting(503))
        XCTAssertFalse(ChatToolLink.serverRestarting(504), "may have been answered late: never asked twice")
        XCTAssertFalse(ChatToolLink.serverRestarting(200))
        XCTAssertFalse(ChatToolLink.serverRestarting(400))
        let m = ReadMessage(chat: friend, group: false, sender: friend, text: "在吗", atMe: false, replied: "")
        var old = m
        old.text = "十分钟前的话"
        let kept = ChatToolLink.freshAsks([(m, 1000), (old, 1000 - 700)], now: 1100)
        XCTAssertEqual(kept.map(\.text), ["在吗"], "over 10 minutes old: not answered after the link is back")
    }

    // MARK: 243 a picture's own red is no mark

    /// Echo 241 on the iPad, 12-10: a friend's picture with a red background, its top-right corner where a mark sits,
    /// opened again and again for 「a red mark, no number」. A WeChat list drawn 456 × 1280 as the iPad's window is: five
    /// rows, the pictures 65 px, the marks as measured (a disc 20 px, a muted chat's dot 10, 「99+」 56 × 22).
    func testAPicturesOwnRedIsNoMark() throws {
        let W = 456.0, H = 1280.0
        let names = ["红底头像好友", "有数字的好友", "静音的群", "很多未读的群", "红底头像有未读"]
        let tops = [0.125, 0.205, 0.285, 0.365, 0.445]  // each title's middle
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let jpeg = UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: format).jpegData(withCompressionQuality: 0.9) { ctx in
            let c = ctx.cgContext
            func fill(_ r: CGRect, _ v: (CGFloat, CGFloat, CGFloat), round: CGFloat = 0) {
                c.setFillColor(red: v.0 / 255, green: v.1 / 255, blue: v.2 / 255, alpha: 1)
                c.addPath(UIBezierPath(roundedRect: r, cornerRadius: round).cgPath)
                c.fillPath()
            }
            let red: (CGFloat, CGFloat, CGFloat) = (243, 84, 81)
            fill(CGRect(x: 0, y: 0, width: W, height: H), (255, 255, 255))
            for (k, t) in tops.enumerated() {
                let avatar = CGRect(x: 19, y: (t - 0.03) * H, width: 67, height: 65)
                let corner = CGPoint(x: avatar.maxX, y: avatar.minY)
                let redPicture = k == 0 || k == 4
                // 248: use same-coral red (243, 84, 81) to exercise the hardest case where avatar and badge share exact #FA5151
                fill(avatar, redPicture ? red : (160, 160, 160), round: 6)
                if redPicture { c.setFillColor(red: 240 / 255, green: 200 / 255, blue: 170 / 255, alpha: 1); c.fillEllipse(in: avatar.insetBy(dx: 16, dy: 12)) }
                func disc(_ w: CGFloat, _ h: CGFloat) {
                    fill(CGRect(x: corner.x - w / 2, y: corner.y - h / 2, width: w, height: h), red, round: h / 2)
                    if h > 12 { fill(CGRect(x: corner.x - 2, y: corner.y - 5, width: 4, height: 10), (255, 255, 255)) }  // a digit
                }
                switch k {
                case 1, 4: disc(20, 20)
                case 2: disc(10, 10)
                case 3: disc(56, 22)
                default: break
                }
            }
        }
        let image = try XCTUnwrap(Vision.image(jpeg))
        typealias P = CandidatePicker.Piece
        func rows(numberRead: Bool) -> [[P]] {
            var out: [[P]] = []
            for (k, t) in tops.enumerated() {
                out.append([P(text: names[k], box: CGRect(x: 0.22, y: t - 0.01, width: 0.3, height: 0.02))])
                out.append([P(text: "你好呀", box: CGRect(x: 0.22, y: t + 0.015, width: 0.2, height: 0.02))])
            }
            if numberRead {  // the 1 on the last row's mark, read
                out.append([P(text: "1", box: CGRect(x: 0.175, y: tops[4] - 0.04, width: 0.015, height: 0.02))])
            }
            return out
        }
        // as before: every red corner is a mark (the red pictures' too)
        XCTAssertEqual(XiaoLanPanes.marked(rows(numberRead: false), red: { Vision.redShare(image, in: $0) }).map(\.name), names)
        let shape: (CGRect) -> Double = { Vision.markRedShare(image, in: $0) }
        XCTAssertEqual(XiaoLanPanes.marked(rows(numberRead: false), red: { Vision.redShare(image, in: $0) }, shape: shape).map(\.name),
                       ["有数字的好友", "静音的群", "很多未读的群"], "a red picture is no mark; a disc, a dot and 「99+」 are")
        XCTAssertEqual(XiaoLanPanes.marked(rows(numberRead: true), red: { Vision.redShare(image, in: $0) }, shape: shape).map(\.name),
                       ["有数字的好友", "静音的群", "很多未读的群", "红底头像有未读"], "a mark on a red picture: its number read")
        // 244 (243 on the iPad, 12-10 09:43Z: 「3」 on a red picture, its number not read, 「微信 (3)」 over the list, the
        // friend's lines not read): only the red pictures' rows in view — the title saying some are unread, their red
        // corners count, as before 243; the title saying none (or no number on it), they do not
        let redRows = rows(numberRead: false).filter { r in r.contains { ["红底头像好友", "红底头像有未读"].contains($0.text) }
            || r.contains { $0.text == "你好呀" && (abs(Double($0.box.minY) - (tops[0] + 0.015)) < 0.001 || abs(Double($0.box.minY) - (tops[4] + 0.015)) < 0.001) } }
        let title = [P(text: "微信 (3)", box: CGRect(x: 0.42, y: 0.043, width: 0.16, height: 0.02))]
        XCTAssertEqual(XiaoLanPanes.marked(redRows + [title], red: { Vision.redShare(image, in: $0) }, shape: shape).map(\.name),
                       ["红底头像好友", "红底头像有未读"], "unread by the title, no mark's shape in view: the red corners")
        XCTAssertEqual(XiaoLanPanes.marked(redRows, red: { Vision.redShare(image, in: $0) }, shape: shape).map(\.name), [],
                       "no count on the title: a picture's red is no mark")
        let none = [P(text: "微信", box: CGRect(x: 0.46, y: 0.043, width: 0.08, height: 0.02))]
        XCTAssertEqual(XiaoLanPanes.marked(redRows + [none], red: { Vision.redShare(image, in: $0) }, shape: shape).map(\.name), [])
        XCTAssertEqual(XiaoLanPanes.marked(rows(numberRead: false) + [title], red: { Vision.redShare(image, in: $0) }, shape: shape).map(\.name),
                       ["有数字的好友", "静音的群", "很多未读的群"], "marks of a mark's shape in view: those first")
    }

    // MARK: 243 a 「banner」 that stays is the chat's own line

    /// Echo 241 on the iPad, 12-10 05:26, WeCom's 企微测试群: the lower half of a long white bubble under the title bar,
    /// 「…：一」 under its line before from the same place, taken for a banner for 22 s.
    func testABannerThatStaysIsTheChatsOwnLine() {
        typealias P = CandidatePicker.Piece
        var t = 1000.0
        WatchOCR.bannerClock = { t }
        WatchOCR.bannersSeen = []
        defer { WatchOCR.bannerClock = nil; WatchOCR.bannersSeen = [] }
        let bubble = [P(text: "阴影测试长三这是一条很长的消息要", box: CGRect(x: 0.2, y: 0.085, width: 0.6, height: 0.022)),
                      P(text: "把字读成文字而不是图片：一", box: CGRect(x: 0.2, y: 0.111, width: 0.55, height: 0.022))]
        XCTAssertNotNil(WatchOCR.bannerPiece(bubble), "the first look: it may be a banner")
        t += 3
        XCTAssertNotNil(WatchOCR.bannerPiece(bubble), "3 s: a banner may still be there")
        t += 4
        XCTAssertNil(WatchOCR.bannerPiece(bubble), "7 s at the same place: the chat's own line")
        let banner = [P(text: "测试好友甲", box: CGRect(x: 0.06, y: 0.06, width: 0.2, height: 0.022)),
                      P(text: "测试好友甲：明天几点见", box: CGRect(x: 0.06, y: 0.088, width: 0.4, height: 0.022))]
        XCTAssertNotNil(WatchOCR.bannerPiece(banner), "another banner is one")
        t += 20
        XCTAssertNotNil(WatchOCR.bannerPiece(bubble), "not seen for 20 s: looked at anew")
        WatchOCR.bannerClock = nil
        t += 30
        XCTAssertNotNil(WatchOCR.bannerPiece(bubble), "no clock (the tests, the watch off): no memory")
    }

    // MARK: the list's preview is no one's new line when it shows a line of mine

    func testAPreviewOfMyOwnLineIsNoOnesNewLine() {
        // 06:03:44: nothing new on the window; the preview, 小藍's own reply sent seconds before
        let window = [line("我又没去", sender: friend), line("[语音] 5\"", mine: true), line("我哪知道你要去啊", mine: true)]
        XCTAssertNil(WatchReport.markedLine(window, fresh: [], preview: "我哪知道你要去啊", sender: nil))
        // as before: a preview of the friend's that the window does not show is the friend's line
        let theirs = WatchReport.markedLine(window, fresh: [], preview: "那你下次早点说", sender: nil)
        XCTAssertEqual(theirs?.text, "那你下次早点说")
        XCTAssertEqual(theirs?.mine, false)
        // a short line of mine holds back no one's; a long preview cut with 「…」 is still mine
        XCTAssertEqual(WatchReport.markedLine(window + [line("好", mine: true)], fresh: [], preview: "好的明天见", sender: nil)?.text, "好的明天见")
        XCTAssertNil(WatchReport.markedLine(window + [line("我临时决定的，走得急没来得及说", mine: true)], fresh: [], preview: "我临时决定的，走得急没…", sender: nil))
        // and one the window shows is that line
        XCTAssertEqual(WatchReport.markedLine(window, fresh: [], preview: "我又没去", sender: nil)?.sender, friend)
    }

    // MARK: a mini-program's ⊙

    func testAMiniProgramsCloseIsFound() throws {
        let px = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo241-wechat-miniprogram-halfsheet")))
        let p = try XCTUnwrap(XiaoLanPanes.miniClose(px, frameWidth: 960))
        XCTAssertEqual(Double(p.x), 412.0 / 456, accuracy: 0.012)
        XCTAssertEqual(Double(p.y), 224.0 / 1150, accuracy: 0.008)
    }

    func testNoCloseOnWeComsChatOrAnyKeptFrame() throws {
        let wecom = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo241-wecom-long-bubble-assistive")))
        XCTAssertNil(XiaoLanPanes.miniClose(wecom, frameWidth: 960), "WeCom's ring at its chat's top right")
        let urls = Bundle(for: Self.self).urls(forResourcesWithExtension: "jpg", subdirectory: nil) ?? []
        var looked = 0
        for url in urls where !url.lastPathComponent.contains("miniprogram") {
            let frame = try Data(contentsOf: url)
            guard let px = WatchOCR.Pixels(frame), px.w == 960, px.h == 1280 else { continue }
            for r in XiaoLanPanes.windows(px) {
                guard let crop = XiaoLanPanes.crop(frame, r), let w = WatchOCR.Pixels(crop) else { continue }
                looked += 1
                XCTAssertNil(XiaoLanPanes.miniClose(w, frameWidth: 960), "\(url.lastPathComponent) window at \(r.minX)")
            }
        }
        XCTAssertGreaterThan(looked, 20)
    }

    /// 244 (243 on the iPad, 12-10 09:54–09:55): one picture read 「[视频号] DEYKWS」, then 「[视频号] OAXNNC」, then 「[图片]」
    /// — taken for new each time, looked at and answered three times. A picture block's line is one line, whatever was
    /// read on it; a picture after it is still new.
    func testAPictureReadWithOtherWordsOnItIsTheSameLine() {
        let first = [line("你好呀今天怎么样"), line("我很好谢谢你", mine: true), line("[视频号] DEYKWS")]
        let second = [line("你好呀今天怎么样"), line("我很好谢谢你", mine: true), line("[视频号] OAXNNC")]
        let third = [line("你好呀今天怎么样"), line("我很好谢谢你", mine: true), line("[图片]")]
        XCTAssertEqual(XiaoLanBatch.pick(second, history: first, opened: .live).lines.map(\.text), [])
        XCTAssertEqual(XiaoLanBatch.pick(third, history: second, opened: .live).lines.map(\.text), [])
        XCTAssertEqual(XiaoLanBatch.pick(third + [line("[图片]")], history: first, opened: .live).lines.map(\.text), ["[图片]"],
                       "a picture after the one read is new")
        XCTAssertEqual(XiaoLanBatch.pick(second + [line("第二句新话来了")], history: first, opened: .live).lines.map(\.text), ["第二句新话来了"])
        XCTAssertEqual(XiaoLanSelf.plain("[视频号] OAXNNC"), XiaoLanSelf.plain("[图片]"))
        XCTAssertTrue(WatchOCR.mediaLine("[视频号] 凶露露Iulu0517"))
        XCTAssertFalse(XiaoLanSelf.readBefore("[视频号] OAXNNC", known: ["图片", "视频号DEYKWS"]),
                       "whether a picture is new is told by its place, never by its words")
        XCTAssertEqual(XiaoLanSelf.plain("视频号的名字很好听"), "视频号的名字很好听", "words that only name 视频号 stay words")
    }
}
